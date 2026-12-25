class_name OnlineFinder
extends Node
## Brings two players on different networks together with nothing but a code.
##
## Home routers let nobody in from outside, so both players tell a third machine where they
## are: a noray server (https://github.com/foxssake/noray, MIT). The host gets a code from it
## (host()); a player who has the code asks for the host (join()). Then both send each other
## a few packets at the same moment, and both routers take the other for somebody they have
## called: from there on the game goes straight from one to the other. Where the routers do
## not play along, the server passes the packets on (a relay), a little slower. Neither works
## behind a router that uses another outside port for every address it talks to ("symmetric
## NAT": many mobile, company and guest networks): the server's relay only knows the one it was called from.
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
const RELAY_TIME := 6.0
const UNREACHABLE := "The host could not be reached: a router on the way lets nobody through. Try it with somebody else as the host."
## A router forgets a way nobody uses, some after half a minute.
const STAY_OPEN_EVERY := 15.0

enum Step { IDLE, RESOLVE, CONNECT, REGISTER, READY, DIRECT, RELAY, WAIT }

var server := SERVER
var port := PORT
var registrar := REGISTRAR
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
	_begin()


## Looks for the game with `code`; found or not_found follows.
func join(code: String) -> void:
	stop()
	_wanted = code.substr(PREFIX.length())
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
	_step = Step.IDLE


## Still on the way to a code or to a game.
func is_busy() -> bool:
	return _step != Step.IDLE and _step != Step.READY and _step != Step.WAIT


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
				_set_code(PREFIX + _wanted)
			elif _enet and data != _own_address:
				_greeted[data] = HELLO_TIME
			elif _step == Step.DIRECT:
				_target = data
		"connect-relay":
			if not data.is_valid_int():
				if _step == Step.RELAY:
					_give_up(UNREACHABLE)
			elif _enet:
				_greeted["%s:%s" % [_server_ip, data]] = HELLO_TIME
			elif _step == Step.RELAY:
				_target = "%s:%s" % [_server_ip, data]


static func _is_address(text: String) -> bool:
	return text.get_slice_count(":") == 2 and text.get_slice(":", 0).is_valid_ip_address() and text.get_slice(":", 1).is_valid_int()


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
	if _next_check <= 0.0:
		_next_check = STAY_OPEN_EVERY
		_enet.host.socket_send(_server_ip, registrar, _secret.to_utf8_buffer())
		_ask("connect " + _wanted)
	if _next_packet > 0.0:
		return
	_next_packet = HELLO_EVERY
	for address: String in _greeted.keys():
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
		elif said == HELLO and _step in [Step.DIRECT, Step.RELAY]:
			var local_port := _udp.get_local_port() # (the host may answer from another port than we were told)
			stop()
			found.emit(from, local_port)
			return
	match _step:
		Step.REGISTER:
			if _secret != "" and _next_packet <= 0.0:
				_next_packet = 0.2
				_send(_server_ip, registrar, _secret)
			if _waited > ANSWER_TIME:
				_fail()
		Step.DIRECT, Step.RELAY:
			if _target != "" and _next_packet <= 0.0:
				_next_packet = HELLO_EVERY
				_send(_target.get_slice(":", 0), _target.get_slice(":", 1).to_int(), HELLO)
			if _step == Step.DIRECT and _waited > DIRECT_TIME:
				_target = ""
				_go(Step.RELAY)
				_ask("connect-relay " + _wanted)
			elif _step == Step.RELAY and _waited > RELAY_TIME:
				_give_up(UNREACHABLE)


func _send(ip: String, to_port: int, text: String) -> void:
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
