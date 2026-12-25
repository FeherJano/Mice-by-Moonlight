class_name LanFinder
extends Node
## Finds a game on the same network by its code, so nobody has to know an IP address.
##
## The host listens on a UDP port (announce()); a player who types the code asks the
## whole network for it (find()), and the host with that code answers with the port
## of its game. The address is the one the answer came from. Nothing leaves the
## local network, and only the code and the port are sent.

## The game with the code is at `address` ("ip:port").
signal found(address: String)
## Nobody answered, or the game with that code has already begun.
signal not_found(reason: String)

const FIRST_PORT := 8086
const PORTS := 4 ## Tried one after the other, so several hosts fit on one machine.
const MAGIC := "mice-by-moonlight"
const ASK_EVERY := 0.4
const GIVE_UP_AFTER := 3.0

## Host: whether the game can't be joined now (a match is running).
var busy := false

var _socket: PacketPeerUDP
var _code := ""
var _other_code := "" # (the one of the same game for the internet: OnlineFinder)
var _patience := GIVE_UP_AFTER
var _game_port := 0
var _searching := false
var _waited := 0.0
var _next_ask := 0.0


## A new four digit code.
static func random_code() -> String:
	return str(randi_range(1000, 9999))


## Whether what a player typed is a code, not an address.
static func is_code(text: String) -> bool:
	return text.length() in [3, 4] and text.is_valid_int() and text.to_int() >= 0 and not text.begins_with("+")


## Host: answer whoever asks for `code`, the game runs on `game_port`.
func announce(code: String, game_port: int) -> Error:
	stop()
	_socket = PacketPeerUDP.new()
	for k in PORTS:
		if _socket.bind(FIRST_PORT + k) == OK:
			_code = code
			_other_code = ""
			_game_port = game_port
			return OK
	_socket = null
	return ERR_ALREADY_IN_USE


## Host: whoever asks for `code` gets an answer, too ("": no longer).
func answer_to(code: String) -> void:
	_other_code = code


## Asks the network for the game with `code`; found or not_found follows, not_found after
## `patience` seconds.
func find(code: String, patience := GIVE_UP_AFTER) -> void:
	stop()
	_patience = patience
	_socket = PacketPeerUDP.new()
	_socket.bind(0)
	_socket.set_broadcast_enabled(true)
	_code = code
	_searching = true
	_waited = 0.0
	_next_ask = 0.0


func stop() -> void:
	if _socket:
		_socket.close()
	_socket = null
	_searching = false
	busy = false


func _process(delta: float) -> void:
	if _socket == null:
		return
	if _searching:
		_next_ask -= delta
		if _next_ask <= 0.0:
			_next_ask = ASK_EVERY
			_ask()
	while _socket and _socket.get_available_packet_count() > 0:
		var words := _socket.get_packet().get_string_from_utf8().split(" ")
		if words.size() >= 3 and words[0] == MAGIC and words[2] != "" and words[2] in [_code, _other_code]:
			_heard(words, _socket.get_packet_ip(), _socket.get_packet_port())
	if _searching:
		_waited += delta
		if _waited >= _patience:
			var code := _code
			stop()
			not_found.emit("No game found with code %s on this network." % code)


func _heard(words: PackedStringArray, ip: String, port: int) -> void:
	if not _searching:
		if words[1] == "find":
			_socket.set_dest_address(ip, port)
			_socket.put_packet(("%s %s %s %d" % [MAGIC, "busy" if busy else "here", words[2], _game_port]).to_utf8_buffer())
	elif words[1] == "busy":
		stop()
		not_found.emit("That game has already started.")
	elif words[1] == "here" and words.size() == 4 and words[3].is_valid_int():
		stop()
		found.emit("%s:%s" % [ip, words[3]])


## To this machine, and to every network it is on: the general broadcast address
## only reaches one of them when there are several.
func _ask() -> void:
	var targets := {"127.0.0.1": true, "255.255.255.255": true}
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127."):
			targets[address.get_slice(".", 0) + "." + address.get_slice(".", 1) + "." + address.get_slice(".", 2) + ".255"] = true
	var question := ("%s find %s" % [MAGIC, _code]).to_utf8_buffer()
	for target: String in targets:
		for k in PORTS:
			_socket.set_dest_address(target, FIRST_PORT + k)
			_socket.put_packet(question) # (a network that does not take it is no trouble)
