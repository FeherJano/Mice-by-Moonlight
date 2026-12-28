class_name UdpBridge
extends RefCounted
## Host: lets players into the game who come in at another socket than the game's own (see
## OnlineFinder). What such a socket hears goes on to the game on this machine, from a
## little socket for each player, and the game's answers go back the same way. On a thread,
## so it costs the players no frame.

const MOST := 16 ## Players at once, and those who only said hello.
const FORGET_AFTER := 60000 ## Milliseconds without a word (the game says something twice a second).
const GREETINGS := 20 ## To somebody new, GREET_EVERY apart, until the game itself is heard.
const GREET_EVERY := 150
const PLAYING := 3000 ## Milliseconds since the last word of a player who is in.

var hello: PackedByteArray
var _game_port := 0
var _thread: Thread
var _lock := Mutex.new()
var _new: Array = [] # [socket, address] handed over by add()
var _ending := false
var _playing := {} # "ip:port" -> when the game of somebody there was last heard (under _lock)
var _sockets: Array[PacketPeerUDP] = []
var _guests := {} # "ip:port" -> {socket, ip, port, game: PacketPeerUDP or null, heard, greet, next, hit: sockets opened for it alone}


func _init(greeting: String, game_port: int) -> void:
	hello = greeting.to_utf8_buffer()
	_game_port = game_port


## `address` ("ip:port"): somebody already heard at `socket`, who gets an answer. The socket is
## the bridge's from now on.
func add(socket: PacketPeerUDP, address := "") -> void:
	_lock.lock()
	_new.append([socket, address])
	_lock.unlock()
	if _thread == null:
		_thread = Thread.new()
		_thread.start(_run)


## Whether the game of somebody at `address` ("ip:port") is heard: it has settled on a socket.
func is_playing(address: String) -> bool:
	_lock.lock()
	var heard: int = _playing.get(address, -PLAYING)
	_lock.unlock()
	return Time.get_ticks_msec() - heard < PLAYING


func stop() -> void:
	if _thread:
		_lock.lock()
		_ending = true
		_lock.unlock()
		_thread.wait_to_finish()
		_thread = null


func _run() -> void:
	while true:
		_lock.lock()
		var ending := _ending
		var come := _new
		_new = []
		_lock.unlock()
		for one: Array in come:
			_sockets.append(one[0])
			if one[1] != "":
				_welcome(one[0], one[1])
				if _guests.has(one[1]): # (not at the door, which is for everybody)
					_guests[one[1]]["hit"].append(one[0])
		if ending:
			break
		for socket: PacketPeerUDP in _sockets.duplicate(): # (_from_outside() may close some)
			while socket.is_bound() and socket.get_available_packet_count() > 0:
				_from_outside(socket, socket.get_packet())
		_from_the_game()
		OS.delay_msec(1)
	for socket in _sockets:
		socket.close()
	for guest: Dictionary in _guests.values():
		if guest["game"]:
			guest["game"].close()


## (One already known may be heard at a second socket: which of them it uses shows when its game
## speaks, see _from_outside().)
func _welcome(socket: PacketPeerUDP, address: String) -> void:
	if not _guests.has(address) and _guests.size() < MOST:
		_guests[address] = {"socket": socket, "ip": address.get_slice(":", 0), "port": address.get_slice(":", 1).to_int(),
			"game": null, "heard": Time.get_ticks_msec(), "greet": GREETINGS, "next": 0, "hit": []}


func _from_outside(socket: PacketPeerUDP, packet: PackedByteArray) -> void:
	var address := "%s:%d" % [socket.get_packet_ip().trim_prefix("::ffff:"), socket.get_packet_port()]
	if packet == hello:
		if not _guests.has(address):
			_welcome(socket, address)
		return
	if not _guests.has(address): # (only who said hello first)
		return
	var guest: Dictionary = _guests[address]
	guest["heard"] = Time.get_ticks_msec()
	guest["socket"] = socket # (it hears answers only from where it calls)
	_lock.lock()
	_playing[address] = guest["heard"]
	_lock.unlock()
	if guest["game"] == null:
		guest["greet"] = 0
		for other: PacketPeerUDP in guest["hit"]:
			if other != socket:
				other.close()
				_sockets.erase(other)
		guest["hit"] = []
		guest["game"] = PacketPeerUDP.new()
		guest["game"].bind(0, "127.0.0.1")
		guest["game"].set_dest_address("127.0.0.1", _game_port)
	guest["game"].put_packet(packet)


func _from_the_game() -> void:
	var now := Time.get_ticks_msec()
	for address: String in _guests.keys():
		var guest: Dictionary = _guests[address]
		if now - guest["heard"] > FORGET_AFTER:
			if guest["game"]:
				guest["game"].close()
			_guests.erase(address)
			_lock.lock()
			_playing.erase(address)
			_lock.unlock()
			continue
		var socket: PacketPeerUDP = guest["socket"]
		if guest["greet"] > 0 and now >= guest["next"]:
			guest["greet"] -= 1
			guest["next"] = now + GREET_EVERY
			socket.set_dest_address(guest["ip"], guest["port"])
			socket.put_packet(hello)
		while guest["game"] and guest["game"].get_available_packet_count() > 0:
			var packet: PackedByteArray = guest["game"].get_packet()
			socket.set_dest_address(guest["ip"], guest["port"])
			socket.put_packet(packet)
