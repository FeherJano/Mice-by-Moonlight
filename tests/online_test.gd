extends SceneTree
## Joining over the internet with a code (OnlineFinder), with a small server of our own in
## the place of noray: straight from one player to the other, by guessing ports if either
## has a strict router, by a door the router opened, over the relay where that is not possible, and what is said when there is no such game or no server.
## Run: godot --headless --path . --script tests/online_test.gd
## With `-- --serve` it is only the server, for two games started with
## --noray=127.0.0.1:18890:18891. With `-- --real` it goes to the real server instead (needs the internet; not in the suite).

const PORT := 18890

var _failed := 0
var _server: FakeNoray


## As much of noray as the game uses.
class FakeNoray extends Node:
	var tcp := TCPServer.new()
	var udp := PacketPeerUDP.new()
	var players: Array = [] # {line: StreamPeerTCP, text, oid, pid, address, relay: PacketPeerUDP}
	var no_way := false # the addresses it gives out lead nowhere
	var no_relay := false
	var relayed := 0

	func _init() -> void:
		tcp.listen(PORT, "127.0.0.1")
		udp.bind(PORT + 1, "127.0.0.1")

	func _process(_delta: float) -> void:
		while tcp.is_connection_available():
			players.append({"line": tcp.take_connection(), "text": "", "oid": "", "pid": "", "address": "", "relay": null})
		while udp.get_available_packet_count() > 0:
			var pid := udp.get_packet().get_string_from_utf8()
			for player: Dictionary in players:
				if player["pid"] == pid:
					player["address"] = "127.0.0.1:%d" % udp.get_packet_port()
					udp.set_dest_address("127.0.0.1", udp.get_packet_port())
					udp.put_packet("OK".to_utf8_buffer())
		for player: Dictionary in players:
			_listen(player)
			_pass_on(player)

	func _listen(player: Dictionary) -> void:
		var line: StreamPeerTCP = player["line"]
		line.poll()
		if line.get_status() != StreamPeerTCP.STATUS_CONNECTED or line.get_available_bytes() <= 0:
			return
		player["text"] += line.get_utf8_string(line.get_available_bytes())
		while player["text"].contains("\n"):
			var said: String = player["text"].get_slice("\n", 0)
			player["text"] = player["text"].substr(said.length() + 1)
			_answer(player, said.get_slice(" ", 0), said.get_slice(" ", 1))

	func _answer(player: Dictionary, command: String, oid: String) -> void:
		if command == "register-host":
			player["oid"] = "code_-%d-of-player" % players.find(player)
			player["pid"] = "secret-%d" % players.find(player)
			_say(player, "set-oid " + player["oid"])
			_say(player, "set-pid " + player["pid"])
			return
		var found := players.filter(func(other: Dictionary) -> bool: return other["oid"] == oid)
		if found.is_empty() or found[0]["address"] == "":
			_say(player, "%s Error: Unknown host oid: %s" % [command, oid])
		elif command == "connect":
			for pair: Array in [[player, found[0]], [found[0], player]]:
				_say(pair[0], "connect " + ("127.0.0.1:9" if no_way and pair[0] != pair[1] else pair[1]["address"]))
		elif not no_relay:
			for one: Dictionary in [player, found[0]]:
				if one["relay"] == null:
					one["relay"] = PacketPeerUDP.new()
					one["relay"].bind(0, "127.0.0.1")
			_say(player, "connect-relay %d" % found[0]["relay"].get_local_port())
			_say(found[0], "connect-relay %d" % player["relay"].get_local_port())

	func _say(player: Dictionary, line: String) -> void:
		player["line"].put_data((line + "\n").to_utf8_buffer())

	## What comes to the relay of a player goes on to that player, from the sender's relay.
	func _pass_on(player: Dictionary) -> void:
		while player["relay"] and player["relay"].get_available_packet_count() > 0:
			var packet: PackedByteArray = player["relay"].get_packet()
			var from := "127.0.0.1:%d" % player["relay"].get_packet_port()
			for other: Dictionary in players:
				if other["address"] == from and other["relay"]:
					other["relay"].set_dest_address("127.0.0.1", player["address"].get_slice(":", 1).to_int())
					other["relay"].put_packet(packet)
					relayed += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var real := "--real" in OS.get_cmdline_user_args()
	if "--serve" in OS.get_cmdline_user_args(): # only the server, for two real games with --noray=127.0.0.1:18890:18891
		root.add_child(FakeNoray.new())
		return
	_check("a code is a code", OnlineFinder.is_code("MICE-abc_-123def") and not OnlineFinder.is_code("1234")
		and not OnlineFinder.is_code("192.168.0.12:8085") and not OnlineFinder.is_code("mice.example.com"))
	if not real:
		_server = FakeNoray.new()
		root.add_child(_server)
	await _join("straight")
	if not real:
		_server.no_way = true
		await _join("over the relay")
		_check("the relay had something to do (%d packets)" % _server.relayed, _server.relayed >= 4)
		_server.no_way = false
		_server.no_relay = true
		await _join("the player is strict", RouterScout.Strict.NO, RouterScout.Strict.YES)
		await _join("the host is strict", RouterScout.Strict.YES, RouterScout.Strict.NO)
		await _join("the host is strict, the player's router easy", RouterScout.Strict.YES, -1)
		await _join("by the door, both strict", RouterScout.Strict.YES, RouterScout.Strict.YES, true)
		await _both_strict()
		await _two_ports_hit()
		await _own_echo()
	await _no_such_game()
	if not real:
		_server.tcp.stop()
		var finder := _finder()
		var said := [""]
		finder.not_found.connect(func(reason: String) -> void: said[0] = reason)
		finder.join("MICE-whatever-it-is")
		await _until(func() -> bool: return said[0] != "", 10.0)
		_check("no server: it says so (%s)" % said[0], said[0].contains("can't be reached"))
	print("%d checks failed" % _failed)
	quit(1 if _failed > 0 else 0)


func _finder() -> OnlineFinder:
	var finder := OnlineFinder.new()
	if _server:
		finder.server = "127.0.0.1"
		finder.port = PORT
		finder.registrar = PORT + 1
	root.add_child(finder)
	return finder


## A host gets a code, a player joins with it, and the two can talk.
## `host_is`, `player_is`: how strict their routers are said to be, -1: nothing blocks them.
func _join(how: String, host_is := -1, player_is := -1, door := false) -> void:
	var game := ENetMultiplayerPeer.new()
	game.create_server(18085 + randi() % 1000, 4)
	var host := _finder()
	host.pretend = RouterScout.Strict.NO if _server and _server.no_way else host_is # (no fans: on one machine a guess would hit them, and nobody need the relay)
	host.only_guessing = host_is >= 0
	var codes: Array = []
	host.code_changed.connect(func(code: String) -> void: codes.append(code))
	host.host(game)
	await _until(func() -> bool: game.poll(); return not codes.is_empty(), 12.0)
	_check("%s: the host has a code (%s)" % [how, codes], codes.size() == 1 and OnlineFinder.is_code(codes[0]))
	if codes.is_empty() or codes[0] == "":
		return
	var code: String = codes[0]
	if door: # (as if the router had opened it)
		code = code.get_slice(".", 0) + ".s%d" % host._door_port
	var player := _finder()
	player.pretend = RouterScout.Strict.NO if _server and _server.no_way else player_is
	player.only_guessing = player_is >= 0
	var ends: Array = []
	player.found.connect(func(address: String, local_port: int) -> void: ends.append([address, local_port]))
	player.not_found.connect(func(reason: String) -> void: ends.append(reason))
	player.join(code)
	var from := Time.get_ticks_msec()
	await _until(func() -> bool: game.poll(); return not ends.is_empty(), 20.0)
	_check("%s: found (%s) after %.1f s" % [how, "at another address" if not ends.is_empty() and ends[0] is Array else ends, (Time.get_ticks_msec() - from) / 1000.0],
		not ends.is_empty() and ends[0] is Array)
	if ends.is_empty() or ends[0] is String:
		return
	var guest := ENetMultiplayerPeer.new()
	guest.create_client(ends[0][0].get_slice(":", 0), ends[0][0].get_slice(":", 1).to_int(), 0, 0, 0, ends[0][1])
	await _until(func() -> bool: game.poll(); guest.poll(); return guest.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, 8.0)
	_check("%s: connected" % how, guest.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	guest.set_target_peer(1)
	guest.put_packet("squeak".to_utf8_buffer())
	await _until(func() -> bool: game.poll(); guest.poll(); return game.get_available_packet_count() > 0, 4.0)
	_check("%s: the host hears it" % how, game.get_available_packet_count() > 0 and game.get_packet().get_string_from_utf8() == "squeak")
	game.set_target_peer(guest.get_unique_id())
	var packet := PackedByteArray()
	packet.resize(5000)
	packet.fill(7)
	for k in 20: # (much at once, as when a match begins)
		game.put_packet(packet)
	var got := [0]
	await _until(func() -> bool:
		game.poll()
		guest.poll()
		while guest.get_available_packet_count() > 0:
			got[0] += 1 if guest.get_packet() == packet else 0
		return got[0] == 20, 6.0)
	_check("%s: and the player the host (%d of 20)" % [how, got[0]], got[0] == 20)
	guest.close()
	host.stop()
	game.close()


func _both_strict() -> void:
	var game := ENetMultiplayerPeer.new()
	game.create_server(18085 + randi() % 1000, 4)
	var host := _finder()
	host.pretend = RouterScout.Strict.YES
	host.only_guessing = true
	var codes: Array = []
	host.code_changed.connect(func(code: String) -> void: codes.append(code))
	host.host(game)
	await _until(func() -> bool: game.poll(); return not codes.is_empty(), 12.0)
	_check("a strict host says so in its code", not codes.is_empty() and codes[0].ends_with(".s"))
	var player := _finder()
	player.pretend = RouterScout.Strict.YES
	player.only_guessing = true
	var said := [""]
	player.not_found.connect(func(reason: String) -> void: said[0] = reason)
	player.join(codes[0])
	await _until(func() -> bool: game.poll(); return said[0] != "", 12.0)
	_check("both strict: it says so (%s)" % said[0], said[0] == OnlineFinder.BOTH_STRICT)
	host.stop()
	game.close()


## Host with a strict router: the player settled on the first port of the fan it heard, while a
## guess it had sent before arrives at another one.
func _two_ports_hit() -> void:
	var game := ENetMultiplayerPeer.new()
	game.create_server(18085 + randi() % 1000, 4)
	var host := _finder()
	host.pretend = RouterScout.Strict.YES
	host.host(game)
	var player := PacketPeerUDP.new()
	player.bind(0, "127.0.0.1")
	var local_port := player.get_local_port()
	host._start_guessing("127.0.0.1:%d" % local_port)
	var ports: Array = []
	await _until(func() -> bool:
		game.poll()
		while player.get_available_packet_count() > 0:
			player.get_packet()
			ports.append(player.get_packet_port())
		return ports.size() >= 2, 5.0)
	_check("two ports hit: the fan is heard", ports.size() >= 2)
	if ports.size() < 2:
		return
	player.set_dest_address("127.0.0.1", host._door_port) # (everybody's: it has to stay open)
	player.put_packet(OnlineFinder.HELLO.to_utf8_buffer())
	await create_timer(0.1).timeout
	player.set_dest_address("127.0.0.1", ports[1])
	player.put_packet(OnlineFinder.HELLO.to_utf8_buffer())
	var end := Time.get_ticks_msec() + 300
	await _until(func() -> bool: game.poll(); return Time.get_ticks_msec() > end, 1.0)
	player.close()
	var guest := ENetMultiplayerPeer.new()
	guest.create_client("127.0.0.1", ports[0], 0, 0, 0, local_port)
	await _until(func() -> bool: game.poll(); guest.poll(); return guest.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, 8.0)
	_check("two ports hit: connected at the one the player heard", guest.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	await _until(func() -> bool: game.poll(); guest.poll(); return host._guessing.is_empty(), 1.0)
	_check("two ports hit: the rest is closed once the player is in", host._guessing.is_empty())
	var late := PacketPeerUDP.new()
	late.bind(0, "127.0.0.1")
	late.set_dest_address("127.0.0.1", host._door_port)
	late.put_packet(OnlineFinder.HELLO.to_utf8_buffer())
	await _until(func() -> bool: game.poll(); guest.poll(); return late.get_available_packet_count() > 0, 2.0)
	_check("two ports hit: the door is still open for others", late.get_available_packet_count() > 0)
	guest.close()
	host.stop()
	game.close()


## Two games on one machine: a guess of the player's hits a port of its own fan.
func _own_echo() -> void:
	var player := _finder()
	var ends: Array = []
	player.found.connect(func(address: String, _local_port: int) -> void: ends.append(address))
	player._send_scout()
	player._udp = PacketPeerUDP.new()
	player._udp.bind(0)
	player._go(OnlineFinder.Step.WAIT) # (only the guessing goes on)
	player._start_guessing("127.0.0.1:9")
	player._guessing[0]["ports"] = PackedInt32Array()
	player._send("127.0.0.1", player._guessing[0]["fan"][5].get_local_port(), OnlineFinder.HELLO)
	await _until(func() -> bool: return not ends.is_empty(), 0.5)
	_check("a player does not find itself", ends.is_empty())
	player.stop()


func _no_such_game() -> void:
	var finder := _finder()
	var said := [""]
	finder.not_found.connect(func(reason: String) -> void: said[0] = reason)
	finder.join("MICE-nobody-has-this-one")
	await _until(func() -> bool: return said[0] != "", 12.0)
	_check("a wrong code: it says so (%s)" % said[0], said[0].contains("No game found"))


func _until(done: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1
