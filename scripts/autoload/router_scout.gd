class_name RouterScout
extends RefCounted
## What OnlineFinder has to know of the router (or routers) this machine is behind. Asking
## takes a second or two, so it is done on a thread of its own.
##
## Is it strict: does it use another outside port for every address one talks to ("symmetric
## NAT")? Two public STUN servers tell which port they see the same socket at. And, for a
## host: does it open a port for us (UPnP), and does it stand on the internet itself?

const STUN := [["stun.l.google.com", 19302], ["stun.cloudflare.com", 3478]]
const MAGIC := 0x2112A442
const STUN_TIME := 1500 ## Milliseconds the two servers have for an answer.
const UPNP_TIME := 2000
const LEASE := 7200 ## Seconds a port stays open if nobody closes it.

enum Strict { UNKNOWN, NO, YES }

var strict := Strict.UNKNOWN
## The outside port that leads to the port asked for, 0: none.
var open_port := 0
var _wanted_port := 0
var _router: UPNP
var _thread: Thread
var _closing: Thread
var _renewing: Thread
var _given_up := false
var _done := false


## `port`: the port of this machine to be opened, 0: none.
func start(port := 0) -> void:
	_wanted_port = port
	_thread = Thread.new()
	_thread.start(_look)


func is_done() -> bool:
	if _thread and not _thread.is_alive():
		_thread.wait_to_finish()
		_thread = null
		_done = true
	return _done


## Closes the port again. It takes the router a moment: done in the background, see is_finished().
func finish() -> void:
	_given_up = true
	if _thread or open_port > 0:
		_closing = Thread.new()
		_closing.start(_close)


func is_finished() -> bool:
	return _closing == null or not _closing.is_alive()


## Waits for all that still runs; nothing may be left when the game ends.
func wait() -> void:
	if _closing:
		_closing.wait_to_finish()
		_closing = null
	if _renewing: # (_close() has waited for it if it ran)
		_renewing.wait_to_finish()
		_renewing = null


func _close() -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	if _renewing:
		_renewing.wait_to_finish()
		_renewing = null
	if open_port > 0:
		_router.delete_port_mapping(open_port, "UDP")
		open_port = 0


func _look() -> void:
	var seen := _outside()
	if seen.size() == STUN.size():
		strict = Strict.NO if seen[0] == seen[1] else Strict.YES
	if not _given_up and _wanted_port > 0 and not seen.is_empty():
		_open(String(seen[0]).get_slice(":", 0))


## "ip:port" each server sees the same socket at.
func _outside() -> Array[String]:
	var socket := PacketPeerUDP.new()
	socket.bind(0, "0.0.0.0")
	var question := StreamPeerBuffer.new()
	question.big_endian = true
	question.put_u16(1)
	question.put_u16(0)
	question.put_u32(MAGIC)
	question.put_data(Crypto.new().generate_random_bytes(12))
	var servers := {} # ip -> its answer
	for server: Array in STUN:
		var ip := IP.resolve_hostname(server[0], IP.TYPE_IPV4)
		if ip != "":
			servers[ip] = ""
	var from := Time.get_ticks_msec()
	var next := from
	while not _given_up and Time.get_ticks_msec() - from < STUN_TIME and servers.values().has(""):
		if Time.get_ticks_msec() >= next:
			next += 400
			for server: Array in STUN:
				var ip := IP.resolve_hostname(server[0], IP.TYPE_IPV4) # (remembered)
				if servers.get(ip, "-") == "":
					socket.set_dest_address(ip, server[1])
					socket.put_packet(question.data_array)
		while socket.get_available_packet_count() > 0:
			var answer := socket.get_packet()
			if servers.has(socket.get_packet_ip()):
				servers[socket.get_packet_ip()] = read_answer(answer)
		OS.delay_msec(5)
	socket.close()
	var seen: Array[String] = []
	for ip: String in servers:
		if servers[ip] != "":
			seen.append(servers[ip])
	return seen


## The address in the answer of a STUN server ("ip:port"), or "".
static func read_answer(answer: PackedByteArray) -> String:
	var data := StreamPeerBuffer.new()
	data.big_endian = true
	data.data_array = answer
	var at := 20
	while at + 12 <= answer.size():
		data.seek(at)
		var kind := data.get_u16()
		var length := data.get_u16()
		if kind == 0x20 and length == 8: # (the address, mixed with MAGIC)
			data.get_u16()
			var port := data.get_u16() ^ (MAGIC >> 16)
			var ip := data.get_u32() ^ MAGIC
			return "%d.%d.%d.%d:%d" % [ip >> 24, ip >> 16 & 255, ip >> 8 & 255, ip & 255, port]
		at += 4 + length + posmod(-length, 4)
	return ""


## Opens the port at the router, if the router's own address is `address`, the one the world
## sees: else there is another router behind it, and an open port here leads nowhere.
func _open(address: String) -> void:
	_router = UPNP.new()
	if _router.discover(UPNP_TIME, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
		return
	var gateway := _router.get_gateway()
	if gateway == null or not gateway.is_valid_gateway() or _router.query_external_address() != address:
		return
	for lease: int in [LEASE, 0]: # (some routers only open a port for good)
		if _router.add_port_mapping(_wanted_port, _wanted_port, "Mice by Moonlight", "UDP", lease) == UPNP.UPNP_RESULT_SUCCESS:
			open_port = _wanted_port
			return


## Keeps the port open for another LEASE.
func renew() -> void:
	if _done and open_port > 0:
		if _renewing:
			_renewing.wait_to_finish()
		_renewing = Thread.new()
		_renewing.start(func() -> void: _router.add_port_mapping(open_port, open_port, "Mice by Moonlight", "UDP", LEASE))
