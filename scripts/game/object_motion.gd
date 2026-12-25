class_name ObjectMotion
extends Node2D
## The moving parts of the things characters use: a locker's doors, a chest's lid, a
## pallet tipping over or cracking, a generator jolted by a kick, the exit gate's lever,
## lamps and wings, the hatch's lid; and what flies about when they do (dust, splinters).
##
## Nothing is sent for it: every peer works it out from what the characters are doing
## (PlayerCharacter.action_name and action_progress, see ActionMotion) and from the
## objects' state. What this peer does not see stays as it was. Drawn over the map's own
## picture of the thing in two layers: this node under the characters (the open inside),
## `_above` over them (doors, a locker's top, a falling pallet).

const CLOSING := 2.4 ## How fast doors and lids nobody holds fall shut, a second.
const SLAMMING := 7.0 ## The same for doors left behind in a hurry.
const SHAKE_TIME := 0.25
const GATE_TIME := 1.1 ## The exit gate's wings slide into the walls.
const DUST_TIME := 0.5
const SPLINTER_TIME := 0.7
const STREAK_TIME := 0.3
const USE_REACH := 26.0 ## Pixels from the middle of a thing to who uses it, at most.

var objects: MatchObjects
var characters: Node
var fog: FogOfWar
var highlights: ObjectHighlights

var _above := Node2D.new()
var _doors := {} # locker index -> how far its two doors are open (Vector2, 0..1)
var _hurried := {} # locker index -> its doors slam
var _lids := {} # chest index -> how far open
var _falling := {} # pallet index -> how far it has tipped
var _cracks := {} # pallet index -> blows it took
var _hatch := 0.0 # how far its lid is down
var _levers := {} # gate index -> pulled right now
var _gates := {} # gate index -> how far its wings are in the walls
var _shakes := {} # "locker 3" -> seconds left
var _leaps := {} # character -> how far its hasty vault has thrown things about (1, 2)
var _bursts: Array = [] # {kind, at, way, half, age, seed}
var _states := {} # "pallet 3" -> its last known state
var _time := 0.0
var _drew := false


func _ready() -> void:
	_above.name = "Above"
	_above.z_index = 3 # (relative: over the characters and who they carry)
	add_child(_above)
	_above.draw.connect(_draw_above)


func _process(delta: float) -> void:
	if objects == null or objects.world == null or characters == null:
		return
	_time += delta
	z_index = 11 if fog and fog.enabled else 0 # (like the characters, which come after this node)
	var used := {} # what somebody works on in this frame: "locker 3" -> true
	_levers.clear()
	for node in characters.get_children():
		var c := node as PlayerCharacter
		if c and c.action_name != "":
			_follow(c, used, delta)
	for c in _leaps.keys():
		if not used.has(c):
			_leaps.erase(c)
	_let_go(used, delta)
	_watch_states()
	for k in range(_bursts.size() - 1, -1, -1):
		_bursts[k]["age"] += delta
		if _bursts[k]["age"] > _bursts[k]["until"]:
			_bursts.remove_at(k)
	for key: String in _shakes.keys():
		_shakes[key] -= delta
		if _shakes[key] <= 0.0:
			_shakes.erase(key)
	var busy := not (_doors.is_empty() and _lids.is_empty() and _falling.is_empty() and _cracks.is_empty() and _gates.is_empty() \
		and _bursts.is_empty() and _shakes.is_empty()) or _hatch > 0.0 \
		or objects.gates.any(func(gate: Dictionary) -> bool: return gate["progress"] > 0.0)
	if busy or _drew:
		queue_redraw()
		_above.queue_redraw()
	_drew = busy


## How far a locker is open now (0..1): the wider one of its doors.
func door_open(index: int) -> float:
	var doors := doors_open(index)
	return maxf(doors.x, doors.y)


func doors_open(index: int) -> Vector2:
	return _doors.get(index, Vector2.ZERO)


func lid_open(index: int) -> float:
	return _lids.get(index, 0.0)


## Moves what `c` is using to where its action has it.
func _follow(c: PlayerCharacter, used: Dictionary, delta: float) -> void:
	var p := c.action_progress
	if ActionMotion.DOORS.has(c.action_name):
		var i := _nearest(objects.lockers, c.position)
		if i >= 0:
			_doors[i] = ActionMotion.doors(c.action_name, p)
			_hurried[i] = c.action_name in ActionMotion.HURRIED
			used["locker %d" % i] = true
			if _hurried[i]:
				_shakes["locker %d" % i] = SHAKE_TIME
		return
	match c.action_name:
		"search chest":
			var i := _nearest(objects.chests, c.position)
			if i >= 0 and not objects.chests[i]["opened"]:
				if not _lids.has(i):
					_sound("lid", objects.chests[i]["center"])
				_lids[i] = minf(_lids.get(i, 0.0) + delta * 3.0, 1.0)
				used["chest %d" % i] = true
		"drop pallet", "break pallet":
			var state := MatchObjects.PalletState.UP if c.action_name == "drop pallet" else MatchObjects.PalletState.DOWN
			var i := _nearest(objects.pallets.map(func(pallet: Dictionary) -> Dictionary:
				return pallet if pallet["state"] == state else {}), c.position)
			if i < 0:
				return
			used["pallet %d" % i] = true
			if state == MatchObjects.PalletState.UP:
				_falling[i] = smoothstep(0.3, 1.0, p)
				return
			var blows := int(p >= 0.27) + int(p >= 0.75)
			if blows > _cracks.get(i, 0):
				_shakes["pallet %d" % i] = SHAKE_TIME
				_burst("splinters", objects.pallets[i], 5)
			_cracks[i] = blows
		"cat vault":
			used[c] = true
			if p >= 0.80 and not _leaps.has(c):
				_leaps[c] = 1
				_burst("dust", {"center": c.position + c.action_way * 8.0, "across": c.action_way.orthogonal(), "half": 3.0}, 8)
		"fast vault", "medium vault":
			used[c] = true
			var fast := c.action_name == "fast vault"
			var stage: int = 1 if fast else int(p >= 0.25) + int(p >= 0.56)
			if stage > _leaps.get(c, 0):
				_leaps[c] = stage
				var here := {"center": c.position, "across": c.action_way, "half": 4.0}
				if fast:
					here["center"] += c.action_way * 10.0
					_burst("streaks", here, 7)
				elif stage == 1:
					_burst("splinters", here, 5)
				if fast or stage == 2: # (to both sides of its feet)
					_burst("dust", {"center": c.position, "across": c.action_way.orthogonal(), "half": 3.0}, 6 if fast else 12)
		"kick generator":
			var i := _nearest(objects.generators, c.position)
			if i >= 0 and p >= 0.47 and p < 0.6:
				_shakes["generator %d" % i] = SHAKE_TIME
		"open gate":
			for i in objects.gates.size():
				if NavGrid.center_of(objects.gates[i]["switch"]).distance_to(c.position) < USE_REACH:
					_levers[i] = true
		"close the hatch":
			_hatch = maxf(smoothstep(0.3, 0.9, p), 0.001)
			used["hatch"] = true


## Lets go of what nobody works on any more: doors and lids fall shut.
func _let_go(used: Dictionary, delta: float) -> void:
	for i: int in _doors.keys():
		if used.has("locker %d" % i):
			continue
		_doors[i] = _doors[i].move_toward(Vector2.ZERO, delta * (SLAMMING if _hurried.get(i, false) else CLOSING))
		if _doors[i] == Vector2.ZERO:
			if _hurried.get(i, false):
				_shakes["locker %d" % i] = SHAKE_TIME
				_slam_dust(objects.lockers[i])
			_doors.erase(i)
			_hurried.erase(i)
	for i: int in _lids.keys():
		if objects.chests[i]["opened"]: # (the map draws it open from now on)
			_lids.erase(i)
		elif not used.has("chest %d" % i):
			_lids[i] -= delta * CLOSING
			if _lids[i] <= 0.0:
				_lids.erase(i)
				_sound("lid", objects.chests[i]["center"])
	for i: int in _falling.keys():
		if objects.pallets[i]["state"] != MatchObjects.PalletState.UP:
			_falling.erase(i)
		elif not used.has("pallet %d" % i): # it swings back
			_falling[i] -= delta * 4.0
			if _falling[i] <= 0.0:
				_falling.erase(i)
	for i: int in _cracks.keys():
		if objects.pallets[i]["state"] != MatchObjects.PalletState.DOWN:
			_cracks.erase(i)
		elif not used.has("pallet %d" % i):
			_cracks.erase(i) # (left alone it is as good as before)
	if not used.has("hatch"):
		_hatch = 0.0 if objects.hatch_state != MatchObjects.HatchState.OPEN else maxf(_hatch - delta * 3.0, 0.0)
	for i: int in _gates.keys():
		_gates[i] += delta / GATE_TIME
		if _gates[i] >= 1.0:
			_gates.erase(i)
	var hidden := {}
	for i: int in _falling: # MatchObjects leaves these to this node
		if _sees(objects.pallets[i]["center"]):
			hidden[i] = true
	if hidden != objects.tipping:
		objects.tipping = hidden
		objects.queue_redraw()


## What changed since the last frame: a pallet hit the ground or was broken, a gate
## opened, a chest gave something up.
func _watch_states() -> void:
	for i in objects.pallets.size():
		var pallet: Dictionary = objects.pallets[i]
		match _change("pallet %d" % i, pallet["state"]):
			MatchObjects.PalletState.DOWN:
				_burst("dust", pallet, 16)
				_shakes["pallet %d" % i] = SHAKE_TIME
			MatchObjects.PalletState.BROKEN:
				_burst("splinters", pallet, 22)
	for i in objects.gates.size():
		if _change("gate %d" % i, int(objects.gates[i]["open"])) == 1:
			_gates[i] = 0.0


## The state of `key` if it has just changed to it, else -1.
func _change(key: String, state: int) -> int:
	var before: int = _states.get(key, state)
	_states[key] = state
	return state if state != before else -1


func _burst(kind: String, pallet: Dictionary, count: int) -> void:
	_bursts.append({"kind": kind, "at": pallet["center"], "way": pallet["across"], "half": pallet["half"], "count": count,
		"age": 0.0, "until": {"dust": DUST_TIME, "streaks": STREAK_TIME}.get(kind, SPLINTER_TIME), "seed": randi()})


## A puff to both sides of `locker`'s doors.
func _slam_dust(locker: Dictionary) -> void:
	var out: Vector2 = locker["center"].direction_to(MatchObjects.front_spot(locker))
	_burst("dust", {"center": locker["center"] + out * 10.0, "across": out.orthogonal(), "half": 2.0}, 8)


## The one of `things` nearest to `point`, within reach; -1 if none ({} is skipped).
static func _nearest(things: Array, point: Vector2) -> int:
	var best := -1
	var best_distance := USE_REACH + 4.0
	for i in things.size():
		if things[i].is_empty():
			continue
		var distance := point.distance_to(things[i]["center"])
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


func _sound(sound: String, at: Vector2) -> void:
	SoundBoard.event_from(self, sound, at) # (the server's; it tells everyone)


func _sees(point: Vector2) -> bool:
	return fog == null or fog.sees(point)


## Whether this peer sees the thing: its middle, or the ground its front is used from.
func _sees_thing(thing: Dictionary) -> bool:
	return _sees(thing["center"]) or thing.has("front") and _sees(MatchObjects.front_spot(thing))


## A pixel to and fro while `key` still shakes.
func _jolt(key: String) -> Vector2:
	if not _shakes.has(key):
		return Vector2.ZERO
	return Vector2(1, 0).rotated(PI / 4.0 * (int(_time * 40.0) % 8)).round()


# --- Drawing ----------------------------------------------------------------------------

## Under the characters.
func _draw() -> void:
	if objects == null or objects.world == null:
		return
	for i: int in _doors:
		var locker: Dictionary = objects.lockers[i]
		if _sees_thing(locker):
			_part(self, locker["piece"], _locker_part(locker, "inside"), 0, _jolt("locker %d" % i))
	for i: int in _lids:
		if _sees_thing(objects.chests[i]):
			_part(self, objects.chests[i]["piece"], "chest_lid", mini(int(_lids[i] * 5.0), 4))
	for key: String in _shakes:
		var i := int(key.get_slice(" ", 1))
		if key.begins_with("generator") and _sees(objects.generators[i]["center"]):
			var piece: Dictionary = objects.generators[i]["piece"].duplicate()
			piece["position"] += _jolt(key)
			MapPieces.draw(self, piece)
			if highlights and objects.generators[i]["progress"] > 0.0:
				highlights.draw_pistons(self, objects.generators[i], i, _jolt(key))
	for i: int in _cracks:
		var pallet: Dictionary = objects.pallets[i]
		if _cracks[i] > 0 and _sees(pallet["center"]):
			_pallet_part("pallet_cracked", pallet, MatchObjects.pallet_sprite(pallet)[1], _cracks[i] - 1, self, _jolt("pallet %d" % i))
	_draw_gates()
	if _hatch > 0.0 and _sees(NavGrid.center_of(objects.hatch_cell)):
		SpriteBank.draw_part(self, "hatch_lid", mini(int(_hatch * 5.0), 4), NavGrid.center_of(objects.hatch_cell), Vector2i.DOWN)


## Over them.
func _draw_above() -> void:
	if objects == null or objects.world == null:
		return
	for i: int in _doors:
		var locker: Dictionary = objects.lockers[i]
		if not _sees_thing(locker):
			continue
		var jolt := _jolt("locker %d" % i)
		_part(_above, locker["piece"], _locker_part(locker, "top"), 0, jolt)
		if door_open(i) > 0.04:
			for side in 2: # (stage 0: shut, beside an open one)
				var open: float = _doors[i][side]
				_part(_above, locker["piece"], _locker_part(locker, ["door_a", "door_b"][side]), mini(1 + int(open * 5.0), 5) if open > 0.04 else 0, jolt)
		else:
			_shut_locker(locker, jolt)
	for key: String in _shakes: # slammed: the whole of it rattles
		var i := int(key.get_slice(" ", 1))
		if key.begins_with("locker") and not _doors.has(i) and _sees_thing(objects.lockers[i]):
			_shut_locker(objects.lockers[i], _jolt(key))
	for i: int in _falling:
		var pallet: Dictionary = objects.pallets[i]
		if _sees(pallet["center"]):
			_pallet_part("pallet_fall", pallet, pallet["lean"], mini(int(_falling[i] * 5.0), 4), _above)
	for burst: Dictionary in _bursts:
		if _sees(burst["at"]):
			_draw_burst(burst)


func _locker_part(locker: Dictionary, part: String) -> String:
	return ("locker_single_" if locker["piece"]["base_sprite"] == "locker_single" else "locker_") + part


func _shut_locker(locker: Dictionary, jolt: Vector2) -> void:
	var piece: Dictionary = locker["piece"].duplicate()
	piece["position"] += jolt
	MapPieces.draw(_above, piece)


## `part` at `stage`, lying as `piece` does (see MapPieces.draw()).
func _part(canvas: CanvasItem, piece: Dictionary, part: String, stage: int, off := Vector2.ZERO) -> void:
	if MapPieces.is_square(piece["rotation"]):
		SpriteBank.draw_part(canvas, part, stage, piece["position"] + off, piece["facing"])
		return
	canvas.draw_set_transform(piece["position"] + off, piece["rotation"])
	SpriteBank.draw_part(canvas, part, stage, Vector2.ZERO, Vector2i.DOWN)
	canvas.draw_set_transform(Vector2.ZERO)


func _pallet_part(part: String, pallet: Dictionary, facing: Vector2i, stage: int, canvas: CanvasItem, off := Vector2.ZERO) -> void:
	canvas.draw_set_transform(pallet["center"] + off, pallet["turn"])
	SpriteBank.draw_part(canvas, part, stage, Vector2.ZERO, facing)
	canvas.draw_set_transform(Vector2.ZERO)


## The lever where somebody hangs on it, a lamp more for every third of the way; and the
## wings of a gate that has just opened, sliding apart into the walls.
func _draw_gates() -> void:
	var size := float(Rules.CELL_SIZE)
	for i in objects.gates.size():
		var gate: Dictionary = objects.gates[i]
		var at := NavGrid.center_of(gate["switch"])
		if gate["progress"] > 0.0 and _sees(at - Vector2(objects.world.object_facing(gate["switch"])) * -size):
			var lamps := 3 if gate["open"] else int(gate["progress"] * 3.0)
			var piece := objects.world.piece_at(gate["switch"])
			if not piece.is_empty():
				_part(self, piece, "gate_lever", lamps + (4 if _levers.has(i) else 0))
		if not _gates.has(i):
			continue
		var cells: Array = gate["cells"]
		var along := Vector2(cells[-1] - cells[0]).normalized()
		var middle := (Vector2(cells[0]) + Vector2(cells[-1]) + Vector2.ONE) * size / 2.0
		var half := cells.size() * size / 2.0
		var gone := smoothstep(0.0, 1.0, _gates[i]) * half
		var tiles := SpriteBank.tiles(WallKind.GATE)
		if tiles == null or not _sees(middle):
			continue
		var mask := 10 if along.x != 0.0 else 5 # (joined on both sides)
		for side in [-1.0, 1.0]:
			var from := gone
			while from < half: # tile by tile, the last one cut off at the wall
				var long := minf(size, half - from)
				var region := SpriteBank.tile_region(mask)
				var corner := middle + along * (from if side > 0.0 else -from - long)
				if along.x != 0.0:
					region.size.x = long
					draw_texture_rect_region(tiles, Rect2(corner - Vector2(0, size / 2.0), Vector2(long, size)), region)
				else:
					region.size.y = long
					draw_texture_rect_region(tiles, Rect2(corner - Vector2(size / 2.0, 0), Vector2(size, long)), region)
				from += size


## Square pixels thrown up along a pallet: dust rolls out to both sides, splinters fly.
func _draw_burst(burst: Dictionary) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = burst["seed"]
	var way: Vector2 = burst["way"]
	var t: float = burst["age"] / burst["until"]
	for k in burst["count"]:
		if burst["kind"] == "streaks": # lines of air along its way
			var tail: Vector2 = burst["at"] + way.orthogonal() * roundf(random.randf_range(-7.0, 7.0)) + way * random.randf_range(-22.0, 6.0)
			_above.draw_line(tail + way * 16.0 * t, tail + way * (16.0 * t + random.randf_range(8.0, 16.0) * (1.0 - t)), Color(0.85, 0.88, 0.92, 0.45 * (1.0 - t)), 1.0)
			continue
		var side := 1.0 if k % 2 == 0 else -1.0
		var from: Vector2 = burst["at"] + way.orthogonal() * random.randf_range(-1.0, 1.0) * burst["half"] + way * side * 7.0
		var fly := (way * side).rotated(random.randf_range(-0.9, 0.9)) * random.randf_range(8.0, 26.0)
		var at := (from + fly * (1.0 - (1.0 - t) * (1.0 - t))).round()
		if burst["kind"] == "dust":
			var wide := roundf(lerpf(2.0, 5.0, t))
			_above.draw_rect(Rect2(at - Vector2.ONE * wide / 2.0, Vector2.ONE * wide), Color(0.62, 0.56, 0.46, 0.55 * (1.0 - t)))
		else:
			at.y -= roundf(9.0 * sin(PI * minf(t * 1.3, 1.0)))
			var long := Vector2(3, 1) if (int(t * 12.0) + k) % 2 == 0 else Vector2(1, 3) # (it tumbles)
			_above.draw_rect(Rect2(at, long), Color(0.55, 0.38, 0.22, 1.0 - smoothstep(0.7, 1.0, t)).lightened(0.15 * (k % 3)))
