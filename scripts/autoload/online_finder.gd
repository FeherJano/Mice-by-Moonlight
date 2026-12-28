class_name OnlineFinder
extends Node
## Brings two players on different networks together with nothing but a code.
##
## Home routers let nobody in from outside, so both players tell a third machine where they
## are: a noray server (https://github.com/foxssake/noray, MIT). The host gets a code from it
## (host()); a player who has the code asks for the host (join()). Then both send each other
## a few packets at the same moment, and both routers take the other for somebody they have
## called: from there on the game goes straight from one to the other.
##
## That fails behind a strict router, one that uses another outside port for every address it
## talks to ("symmetric NAT": many providers, mobile, company and guest networks): the port the
## server saw is not the one the other player has to call. Two more ways are tried then:
## - The door: the host asks its router to open a port (RouterScout), which the code tells.
## - Guessing: the strict side opens FAN ports towards the other one, whose port is known, and
##   the other calls GUESSES ports of the strict side at random. One hit is enough, and to miss
##   with all of them has a chance of 1 in 10000. If the host is the strict side, the game goes
##   through a socket that is not its own: UdpBridge.
## At the same time the server is asked to pass the packets on (a relay), a little slower.
## Between two strict routers without a door there is no way.
##
## The talk with the server is lines of text over TCP ("register-host", "connect CODE",
## "connect-relay CODE"); with a packet over UDP it learns the outside address of a player.
## The server sees the addresses of both and, on the relay, the packets of the game.

## Host: others can join with this code now ("": no longer, or the server can't be reached).
signal code_changed(code: String)
## The game with the code is at `address` ("ip:port"); it must be called from `local_port`.
signal found(address: String, local_port: int)
signal not_found(reason: String)

## The free public server of the makers of noray, meant for trying it out. Anyone can run one
## of their own: put its address here, or start the game with -- --noray=HOST[:PORT[:REGISTRAR]].
const SERVER := "foxssake.studio"
const PORT := 8890
const REGISTRAR := 8809
const PREFIX := "MICE-" ## Shows that a text is a code of ours (the rest is the server's).
const HELLO := "mice-by-moonlight" ## What the two players say to each other to open the way.
const ANSWER_TIME := 8.0 ## Seconds the server has for an answer.
const RETRY_AFTER := 20.0 ## Host: then it tries again.
const HELLO_EVERY := 0.1
const HELLO_TIME := 6.0 ## How long a host says hello to somebody who wants to join.
const DIRECT_TIME := 4.0 ## How long the straight way is tried before the relay.
const GUESS_TIME := 13.0 ## Guessing, and the relay.
const FAN := 256
const FAN_EVERY := 4.0 ## Seconds between two packets that keep a port of the fan open.
const GUESSES := 2400
const GUESSES_PER_SECOND := 200.0
const MOST_AT_ONCE := 3 ## Players a host guesses for at the same time.
const SCOUT_TIME := 7.0 ## How long a code waits for the RouterScout.
const RENEW_EVERY := 3000.0 ## Seconds; the door stays open for RouterScout.LEASE.
const UNREACHABLE := "The host could not be reached: no way through the routers was found. Try it once more, then with somebody else as the host."
const BOTH_STRICT := "These two networks can't be joined directly: both routers are too strict. It works if one of you uses another network (another home Wi-Fi, not a phone's)."
## A router forgets a way nobody uses, some after half a minute.
const STAY_OPEN_EVERY := 15.0

enum Step { IDLE, RESOLVE, CONNECT, REGISTER, READY, DIRECT, GUESS, WAIT }

var server := SERVER
var port := PORT
var registrar := REGISTRAR
## Tests: how strict the router is said to be (a RouterScout.Strict), -1: it is asked.
var pretend := -1
## Tests: as if no router let a straight call through, and only answers from where one called.
var only_guessing := false
var _called := {}
var _scout: RouterScout
var _leaving: Array[RouterScout] = [] # those that still close their port
var _bridge: UdpBridge # host
var _door_port := 0 # host: the socket of the bridge that an open port of the router leads to
var _renew_in := 0.0
var _host_is_strict := false # joining: what the code tells of the host
var _host_door := 0
var _host_ip := ""
var _guessing: Array = [] # {address, time, ports: PackedInt32Array, due, fan: Array[PacketPeerUDP], next_fan}
var _heard_at := {} # host: address -> when somebody there first asked for us
var _step := Step.IDLE
var _enet: ENetMultiplayerPeer # host: the game's own socket has to be the one the router knows
var _udp: PacketPeerUDP # joining: a socket on the port the game will use
var _wanted := "" # the code asked for, without PREFIX
var _tcp := StreamPeerTCP.new()
var _lookup := -1
var _server_ip := ""
var _text := ""
var _code := ""
var _secret := ""
var _own_address := ""
var _waited := 0.0
var _next_packet := 0.0
var _next_check := 0.0
var _target := "" # joining: "ip:port" to say hello to
var _greeted := {} # host: "ip:port" -> seconds it still says hello there


static func is_code(text: String) -> bool:
	return text.to_upper().begins_with(PREFIX) and text.length() > PREFIX.length() + 5


## Host: gets a code for the game that runs on `enet`, and keeps it alive until stop().
func host(enet: ENetMultiplayerPeer) -> void:
	stop()
	_enet = enet
	_bridge = UdpBridge.new(HELLO, enet.host.get_local_port())
	var door := PacketPeerUDP.new()
	if door.bind(0, "0.0.0.0") == OK:
		_door_port = door.get_local_port()
		_bridge.add(door)
	_send_scout(_door_port)
	_begin()


## Looks for the game with `code`; found or not_found follows.
func join(code: String) -> void:
	stop()
	_wanted = code.substr(PREFIX.length())
	var note := _wanted.get_slice(".", 1) if _wanted.contains(".") else ""
	_wanted = _wanted.get_slice(".", 0)
	_host_is_strict = note.begins_with("s")
	_host_door = note.trim_prefix("s").to_int()
	_send_scout()
	_host_ip = ""
	_udp = PacketPeerUDP.new()
	_udp.bind(0)
	_begin()


func stop() -> void:
	_close()
	_enet = null
	if _udp:
		_udp.close()
	_udp = null
	_wanted = ""
	_greeted.clear()
	_heard_at.clear()
	for guess: Dictionary in _guessing:
		_close_fan(guess)
	_guessing.clear()
	if _scout:
		_scout.finish()
		_leaving.append(_scout)
	_scout = null
	for scout: RouterScout in _leaving.duplicate():
		if scout.is_finished():
			scout.wait()
			_leaving.erase(scout)
	if _bridge:
		_bridge.stop()
	_bridge = null
	_door_port = 0
	_step = Step.IDLE


func _exit_tree() -> void:
	_code = "" # (nobody is told: the lobby is half gone by now)
	stop()
	for scout in _leaving:
		scout.wait()
	_leaving.clear()


## (Not for a server on this machine: a test.)
func _send_scout(door := 0) -> void:
	_scout = RouterScout.new()
	_renew_in = RENEW_EVERY
	if pretend >= 0 or server.begins_with("127."):
		_scout.strict = maxi(pretend, 0) as RouterScout.Strict
		return
	_scout.start(door)


## Still on the way to a code or to a game.
func is_busy() -> bool:
	return _step not in [Step.IDLE, Step.READY, Step.WAIT] or _step == Step.READY and _code == ""


func _begin() -> void:
	_close()
	_lookup = IP.resolve_hostname_queue_item(server, IP.TYPE_IPV4)
	_go(Step.RESOLVE)


func _close() -> void:
	if _lookup >= 0:
		IP.erase_resolve_item(_lookup)
	_lookup = -1
	_tcp.disconnect_from_host()
	_tcp = StreamPeerTCP.new()
	_text = ""
	_secret = ""
	_own_address = ""
	_target = ""
	_set_code("")


func _go(step: Step) -> void:
	_step = step
	_waited = 0.0
	_next_packet = 0.0
	_next_check = 0.0


func _set_code(code: String) -> void:
	if code != _code:
		_code = code
		if _enet:
			code_changed.emit(_code)


func _process(delta: float) -> void:
	if _step == Step.IDLE:
		return
	_waited += delta
	_next_packet -= delta
	_next_check -= delta
	_guess(delta)
	if _step == Step.IDLE: # (found)
		return
	if _enet:
		_renew_in -= delta
		if _renew_in <= 0.0:
			_renew_in = RENEW_EVERY
			_scout.renew()
	if _step == Step.WAIT:
		if _waited >= RETRY_AFTER:
			_begin()
		return
	if _step == Step.RESOLVE:
		_resolve()
		return
	_tcp.poll()
	if _step == Step.CONNECT:
		if _tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			_tcp.set_no_delay(true)
			_ask("register-host")
			_go(Step.REGISTER)
		elif _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTING or _waited > ANSWER_TIME:
			_fail()
		return
	if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_fail()
		return
	_read()
	if _step == Step.IDLE or _step == Step.WAIT:
		return
	if _enet:
		_keep_hosting()
	else:
		_keep_joining()


func _resolve() -> void:
	match IP.get_resolve_item_status(_lookup):
		IP.RESOLVER_STATUS_DONE:
			_server_ip = IP.get_resolve_item_address(_lookup)
			IP.erase_resolve_item(_lookup)
			_lookup = -1
			if _server_ip == "" or _tcp.connect_to_host(_server_ip, port) != OK:
				_fail()
			else:
				_go(Step.CONNECT)
		IP.RESOLVER_STATUS_ERROR:
			_fail()
		_:
			if _waited > ANSWER_TIME:
				_fail()


func _ask(line: String) -> void:
	_tcp.put_data((line + "\n").to_utf8_buffer())


func _read() -> void:
	var many := _tcp.get_available_bytes()
	if many <= 0:
		return
	_text += _tcp.get_utf8_string(many)
	while _text.contains("\n"):
		var line := _text.get_slice("\n", 0).strip_edges()
		_text = _text.substr(_text.find("\n") + 1)
		_heard(line.get_slice(" ", 0), line.substr(line.find(" ") + 1))
		if _step == Step.IDLE:
			return


func _heard(command: String, data: String) -> void:
	match command:
		"set-oid":
			if _enet == null:
				return
			_wanted = data # (its own: see _keep_hosting())
		"set-pid":
			_secret = data
		"connect":
			if not _is_address(data):
				if _step == Step.DIRECT: # the server does not know the code
					_give_up("No game found with this code. Is the host still in the lobby?")
			elif _enet and _step == Step.REGISTER:
				_own_address = data
				_go(Step.READY)
			elif _enet and data != _own_address:
				_asked_for_by(data)
			elif _step == Step.DIRECT:
				_target = data
				_host_ip = data.get_slice(":", 0)
		"connect-relay":
			if not data.is_valid_int():
				pass # (the server has no relay)
			elif _enet:
				_greeted["%s:%s" % [_server_ip, data]] = HELLO_TIME
			elif _step == Step.GUESS:
				_target = "%s:%s" % [_server_ip, data]


static func _is_address(text: String) -> bool:
	return text.get_slice_count(":") == 2 and text.get_slice(":", 0).is_valid_ip_address() and text.get_slice(":", 1).is_valid_int()


# --- Guessing ports -------------------------------------------------------------

## Host: the first time a player asks for us, a few hellos may be enough. If the same one asks
## again they were not. (Our own name for the server, _keep_hosting(), comes back every
## STAY_OPEN_EVERY seconds, and twice at once.)
func _asked_for_by(address: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var since: float = now - _heard_at.get(address, -1000.0)
	if since > 1.0 and since < DIRECT_TIME + 5.0:
		_heard_at.erase(address)
		if _guessing.size() < MOST_AT_ONCE:
			_start_guessing(address)
	elif since > 1.0:
		_heard_at[address] = now
		_greeted[address] = HELLO_TIME


func _start_guessing(address: String) -> void:
	var guess := {"address": address, "time": GUESS_TIME, "ports": PackedInt32Array(), "due": 0.0, "fan": [], "next_fan": 0.0}
	var strict := _scout.strict
	if strict != RouterScout.Strict.YES:
		var ports := range(1024, 65536)
		ports.shuffle()
		guess["ports"] = PackedInt32Array(ports.slice(0, GUESSES))
	if strict != RouterScout.Strict.NO:
		for k in FAN:
			var socket := PacketPeerUDP.new()
			if socket.bind(0, "0.0.0.0") == OK:
				guess["fan"].append(socket)
	_guessing.append(guess)


func _guess(delta: float) -> void:
	for guess: Dictionary in _guessing.duplicate():
		var ip: String = guess["address"].get_slice(":", 0)
		var to_port: int = guess["address"].get_slice(":", 1).to_int()
		guess["time"] -= delta
		if guess["time"] <= 0.0 or _enet and (_is_in_from(ip) or _bridge.is_playing(guess["address"])):
			_close_fan(guess)
			_guessing.erase(guess)
			continue
		guess["due"] = minf(guess["due"] + delta * GUESSES_PER_SECOND, 40.0)
		while guess["due"] >= 1.0 and not guess["ports"].is_empty():
			guess["due"] -= 1.0
			var port_there: int = guess["ports"][-1]
			guess["ports"].resize(guess["ports"].size() - 1)
			if _enet:
				_enet.host.socket_send(ip, port_there, HELLO.to_utf8_buffer())
			else:
				_send(ip, port_there, HELLO)
		guess["next_fan"] -= delta
		var again: bool = guess["next_fan"] <= 0.0
		if again:
			guess["next_fan"] = FAN_EVERY
		for socket: PacketPeerUDP in guess["fan"].duplicate(): # (_hit() takes from it)
			if again:
				socket.set_dest_address(ip, to_port)
				socket.put_packet(HELLO.to_utf8_buffer())
			if socket.get_available_packet_count() > 0:
				# (Host: a player with an easy router heard the fan itself, and calls with the game's own packets.)
				var said := socket.get_packet().get_string_from_ascii()
				if (said == HELLO or _enet and socket.get_packet_ip() == ip) \
						and not _is_own(socket.get_packet_ip(), socket.get_packet_port()):
					_hit(guess, socket)
					if _enet == null: # (found)
						return


## Somebody guessed one of our ports. The host keeps the rest of the fan open: the player may
## have settled on another port by now, one it heard before its guess arrived here. _guess()
## closes the rest once the player is in or the time is over.
func _hit(guess: Dictionary, socket: PacketPeerUDP) -> void:
	var from := "%s:%d" % [socket.get_packet_ip(), socket.get_packet_port()]
	if _enet:
		guess["fan"].erase(socket)
		_bridge.add(socket, from)
		return
	var local_port := socket.get_local_port()
	stop()
	found.emit(from, local_port)


## Whether a packet is one of our own guesses: with both players on one machine they go to
## this machine, and may hit our own ports.
func _is_own(ip: String, from_port: int) -> bool:
	var own_port := _enet.host.get_local_port() if _enet else _udp.get_local_port()
	return from_port == own_port and (ip.begins_with("127.") or ip in IP.get_local_addresses())


## Host: whether somebody from `ip` is in the game already.
func _is_in_from(ip: String) -> bool:
	return _enet.host.get_peers().any(func(peer: ENetPacketPeer) -> bool:
		return peer.get_state() == ENetPacketPeer.STATE_CONNECTED and peer.get_remote_address().trim_prefix("::ffff:") == ip)


func _close_fan(guess: Dictionary) -> void:
	for socket: PacketPeerUDP in guess["fan"]:
		socket.close()
	guess["fan"].clear()


# --- Hosting --------------------------------------------------------------------

## The game's socket can send for us, but what comes in goes to the game (which ignores what
## is not its own). So the host asks for its own code to see whether the server knows where
## it is; that also keeps the line to the server open.
func _keep_hosting() -> void:
	if _enet.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		stop()
		return
	if _step == Step.REGISTER:
		if _secret != "" and _next_packet <= 0.0:
			_next_packet = 0.3
			_enet.host.socket_send(_server_ip, registrar, _secret.to_utf8_buffer())
			if _wanted != "" and _waited > 0.3:
				_ask("connect " + _wanted)
		if _waited > ANSWER_TIME:
			_fail()
		return
	if _code == "" and (_scout.is_done() or _waited > SCOUT_TIME or server.begins_with("127.")):
		var note := ("s" if _scout.strict == RouterScout.Strict.YES else "") + (str(_scout.open_port) if _scout.open_port > 0 else "")
		_set_code(PREFIX + _wanted + ("." + note if note != "" else ""))
	if _next_check <= 0.0:
		_next_check = STAY_OPEN_EVERY
		_enet.host.socket_send(_server_ip, registrar, _secret.to_utf8_buffer())
		_ask("connect " + _wanted)
	if _next_packet > 0.0:
		return
	_next_packet = HELLO_EVERY
	for address: String in _greeted.keys():
		if only_guessing:
			_greeted.erase(address)
			continue
		_enet.host.socket_send(address.get_slice(":", 0), address.get_slice(":", 1).to_int(), HELLO.to_utf8_buffer())
		_greeted[address] -= HELLO_EVERY
		if _greeted[address] <= 0.0:
			_greeted.erase(address)


# --- Joining --------------------------------------------------------------------

func _keep_joining() -> void:
	while _udp and _udp.get_available_packet_count() > 0:
		var said := _udp.get_packet().get_string_from_utf8()
		var from := "%s:%d" % [_udp.get_packet_ip().trim_prefix("::ffff:"), _udp.get_packet_port()]
		if _step == Step.REGISTER and said == "OK":
			_go(Step.DIRECT)
			_ask("connect " + _wanted)
		elif said == HELLO and (not only_guessing or _called.has(from)) and _step in [Step.DIRECT, Step.GUESS]:
			var local_port := _udp.get_local_port() # (the host may answer from another port than we were told)
			stop()
			found.emit(from, local_port)
			return
	_scout.is_done()
	match _step:
		Step.REGISTER:
			if _secret != "" and _next_packet <= 0.0:
				_next_packet = 0.2
				_send(_server_ip, registrar, _secret)
			if _waited > ANSWER_TIME:
				_fail()
		Step.DIRECT, Step.GUESS:
			if _next_packet <= 0.0 and _host_door > 0 and _host_ip != "":
				_send(_host_ip, _host_door, HELLO)
			if _next_packet <= 0.0 and _target == "":
				_next_packet = HELLO_EVERY
			if _target != "" and _next_packet <= 0.0:
				_next_packet = HELLO_EVERY
				if not only_guessing:
					_send(_target.get_slice(":", 0), _target.get_slice(":", 1).to_int(), HELLO)
			if _step == Step.DIRECT and _waited > DIRECT_TIME:
				if _host_is_strict and _scout.strict == RouterScout.Strict.YES:
					_give_up(BOTH_STRICT)
					return
				var host_address := _target
				_target = ""
				_go(Step.GUESS)
				if host_address != "":
					_ask("connect " + _wanted) # (tells the host that hellos were not enough)
					_start_guessing(host_address)
				_ask("connect-relay " + _wanted)
			elif _step == Step.GUESS and _waited > GUESS_TIME:
				_give_up(UNREACHABLE)


func _send(ip: String, to_port: int, text: String) -> void:
	if only_guessing:
		_called["%s:%d" % [ip, to_port]] = true
	_udp.set_dest_address(ip, to_port)
	_udp.put_packet(text.to_utf8_buffer())


func _give_up(reason: String) -> void:
	stop()
	not_found.emit(reason)


## The server is not there: a host goes on without a code and tries again later.
func _fail() -> void:
	if _enet:
		_close()
		_wanted = ""
		_greeted.clear()
		_go(Step.WAIT)
		code_changed.emit("")
	else:
		_give_up("The server that finds games by their code can't be reached. Are you online?")
