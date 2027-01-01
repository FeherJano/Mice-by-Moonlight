class_name LaboratoryTheme
extends SchoolTheme
## A secret laboratory under the ground, after the plan of the Underground Complex: three columns of rooms
## with their corners cut off (LaboratoryRooms) between wide corridors. In the middle of the north side a
## block with two metal stairs beside it and the rooms for questioning above it; at the south end the hall
## of the rift, a gallery along its far wall. From the edges of the upper floor one can drop: into the two
## halls below the block, and off the gallery. The half towards the rift is burnt and dark, ash is in the air.
## All of it lies underground: the ways out are steel doors in chambers at both sides.
##
## Planned as in the preset, on the hospital's grid (a module: SIDE cells, PITCH from one to the next), and put
## on the map through the school's Frame: a random one has more or fewer rows, other rooms, and is turned and
## mirrored any way.

const COLUMNS := [9, 41, 73] ## Where the columns of rooms begin.
const WIDE := 106
const CUT := 4 ## Cells a corner loses.
const PASSAGE := 4 ## Of a way out: how long and
const CHAMBER := Vector2i(9, 15) ## the chamber behind it, deep and across.
const OUT := PASSAGE + CHAMBER.x + 2
const HALL := Vector2i(42, 34) ## Of the rift, with its walls.
const DECK := 24 ## Where the gallery begins in it.
const DROP := 8 ## Of the halls beside the middle: how far one sees down into them from above.
const SINGLE := ["chemistry", "servers", "medical", "animals", "hazard"]
const LONG := ["computers", "biology", "physics"]

var _south := 0 ## The south wall of the rooms (y on the plan).


func build(c: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	_litter = LaboratoryRooms.LITTER
	_blocks = ["gurney", "gurney"]
	_plan = LaboratoryRooms.PRESET if layout.has("plan") else _made_up(c)
	_south = 32 * _plan["rows"]
	_size = Vector2i(WIDE, _south + 14 + HALL.y)
	_frame_it(c)
	for level in 2:
		_plan_rooms(level)
	_plan_flights()
	_floor(c, 0)
	for level_drop: Rect2i in _drops(): # (whoever falls lands on free ground)
		_reserve(c, _map.rect(level_drop).grow(1))
	_stairs_down(c)
	_equip(c)
	_ways_out(c)
	MapGenerator.decor.append(["ash", Vector2.ZERO, _map.rect(Rect2i(0, _burnt_from(), WIDE, _size.y - _burnt_from()))])
	var whole := _ground.rect(Rect2i(Vector2i.ZERO, _size))
	c.level_requests.push_front({"kind": "upper", "building": whole, "stairs": _flights[0], "more_stairs": _flights.slice(1), "footprint": whole, "plan": []})
	place_by_match(c)
	_objectives(c)


## (The gallery is a floor of its own, reached by its own stairs: it stays.)
func _fill_up(_c: MapCanvas, _area: Rect2i) -> void:
	pass


# --- The plan ----------------------------------------------------------------------------------------

func _made_up(c: MapCanvas) -> Dictionary:
	var rows: int = [3, 4, 5][option("size", 1)]
	var plan := {"rows": rows, "turns": c.rng.randi_range(0, 3), "mirror": c.chance(0.5)}
	var single: Array = []
	var long: Array = []
	for name: String in ["west", "middle", "east"]:
		var left: int = rows - 1 if name == "middle" else rows
		var column: Array = []
		var tank := name == "middle"
		while left > 0:
			var deep := 2 if left >= 2 and c.chance(0.55) or tank and left == 2 else 1
			if single.is_empty():
				single = SINGLE.duplicate()
				c.shuffle(single)
			if long.is_empty():
				long = LONG.duplicate()
				c.shuffle(long)
			if deep == 2 and tank:
				column.append(["isolation_tank", 2])
				tank = false
			elif deep == 2:
				column.append([long.pop_back(), 2])
			else:
				column.append(["offices" if name == "middle" and column.is_empty() else single.pop_back(), 1])
			left -= deep
		plan[name] = column
	plan["gates"] = [c.rng.randi_range(14, 16 * rows), c.rng.randi_range(16 * rows + 8, 32 * rows - 4)]
	return plan


func _frame_it(c: MapCanvas) -> void:
	var all := _size + Vector2i(2 * OUT, 0)
	var turns: int = _plan.get("turns", 0)
	c.extend(all if turns % 2 == 0 else Vector2i(all.y, all.x))
	c.fill(Rect2i(0, 0, MapGenerator.width, MapGenerator.height), WallKind.BORDER)
	_ground = Frame.new(Vector2i.ZERO, all, turns, _plan.get("mirror", false)).inside(Vector2i(OUT, 0), _size)
	_map = _ground


func _plan_rooms(level: int) -> void:
	var hall := Rect2i(COLUMNS[1] - 9, _south + 14, HALL.x, HALL.y)
	if level == 1:
		_add(1, "interrogation", Rect2i(COLUMNS[1], 0, SIDE, 17), 0)
		_add(1, "isolation", Rect2i(COLUMNS[1], 16, 13, 17), 0)
		_add(1, "archive", Rect2i(COLUMNS[1] + 12, 16, 12, 17), 0)
		_add(1, "gallery", Rect2i(hall.position.x, hall.position.y + DECK, hall.size.x, hall.size.y - DECK), 0)
		return
	for k in 3:
		var y := 9
		var column: Array = _plan[["west", "middle", "east"][k]]
		if k == 1:
			_add(0, "observation", Rect2i(COLUMNS[1], 0, SIDE, SIDE + 9), 0)
			y += PITCH
		for room: Array in column:
			var deep: int = room[1] * PITCH - CORRIDOR
			_add(0, room[0], Rect2i(COLUMNS[k], y, SIDE, deep), 0)
			var first := y == 9 + (PITCH if k == 1 else 0)
			var last := y + deep > _south
			# Clockwise from the top left. (Straight where another wall goes on from it.)
			_all[0][-1]["cut"] = [not (k == 1 and first or k == 2 and y < 9 + 2 * PITCH), not (k == 1 and first or k == 0 and y < 9 + 2 * PITCH),
				not (k == 1 and last or k == 0 and (last or first)), not (k == 1 and last or k == 2 and (last or first))]
			y += deep + CORRIDOR
	_add(0, "control", Rect2i(COLUMNS[1], _south, SIDE, 15), 0)
	_add(0, "portal", hall, 0)


func _add(level: int, kind: String, canon: Rect2i, turns: int, mirrored := false) -> void:
	_all[level].append({"kind": kind, "plan": LaboratoryRooms.ROOMS[kind], "canon": canon, "turns": turns, "mirrored": mirrored, "box": _map.rect(canon), "frame": _sub(canon, turns, mirrored)})


## Metal stairs: in both halls beside the block, their backs to the laboratories, and in the hall of the rift.
func _plan_flights() -> void:
	var foot := _south + 14 + HALL.y - 4
	for flight: Array in [[Vector2i(33, 18), Vector2.UP, Vector2.RIGHT], [Vector2i(72, 14), Vector2.DOWN, Vector2.LEFT], [Vector2i(63, foot), Vector2.RIGHT, Vector2.DOWN]]:
		var shape := MapCanvas.stairs_of("wide", _map.cell(flight[0]), _map.way(flight[1]), _map.way(flight[2]))
		shape["material"] = "metal"
		_flights.append(shape)


## Where the floor above ends and one sees down, on the plan: the two halls, and the hall of the rift.
func _open_air() -> Array[Rect2i]:
	var hall := Rect2i(33, _south + 15, HALL.x - 2, DECK - 1)
	return [Rect2i(33, 42, CORRIDOR, DROP), Rect2i(65, 42, CORRIDOR, DROP), hall]


## The gaps in the railings there: [first cell, how many].
func _gaps() -> Array:
	var deck := _south + 14 + DECK
	return [[Vector2i(35, 41), 4], [Vector2i(67, 41), 4], [Vector2i(37, deck), 4], [Vector2i(52, deck), 4]]


## Where one comes down.
func _drops() -> Array:
	return _gaps().map(func(gap: Array) -> Rect2i: return Rect2i(gap[0] + (Vector2i.DOWN if gap[0].y == 41 else Vector2i(0, -3)), Vector2i(gap[1], 3)))


## From here on (y on the plan) the rift has burnt everything.
func _burnt_from() -> int:
	return 32 * ceili(_plan["rows"] / 2.0) + 5


# --- A floor ------------------------------------------------------------------------------------------

func _ways() -> Array:
	if _level == 1:
		return [Rect2i(33, 1, CORRIDOR, 41), Rect2i(65, 1, CORRIDOR, 41), Rect2i(33, 33, 40, CORRIDOR)]
	var ways: Array = [Rect2i(1, 1, 40, CORRIDOR), Rect2i(65, 1, 40, CORRIDOR), Rect2i(1, _south + 1, 40, CORRIDOR), Rect2i(65, _south + 1, 40, CORRIDOR)]
	var middle := _burnt_from()
	for x in [1, 33, 65, 97]: # (in two parts, each with its floor)
		var end := _south + (14 if x in [33, 65] else 9)
		ways.append(Rect2i(x, 1, CORRIDOR, middle - 1))
		ways.append(Rect2i(x, middle, CORRIDOR, end - middle))
	for k in 3:
		var y := 1 + (PITCH if k == 1 else 0)
		if k == 1:
			ways.append(Rect2i(33, 33, 40, CORRIDOR))
		for room: Array in _plan[["west", "middle", "east"][k]]:
			y += room[1] * PITCH
			if y < _south:
				ways.append(Rect2i([1, 33, 65][k], y, 40, CORRIDOR))
	return ways


func _floor_way(rect: Rect2i) -> void:
	MapGenerator.floors.append({"rect": rect, "kind": "lab_grate" if _level == 1 else "lab_hall_burnt" if _is_burnt(rect) else "lab_hall"})


func _is_burnt(rect: Rect2i) -> bool:
	var from := _map.rect(Rect2i(0, _burnt_from(), WIDE, _size.y - _burnt_from()))
	return from.has_point(rect.get_center())


func _floor_of(room: Dictionary) -> String:
	var kind: String = room["plan"]["floor"]
	return kind + "_burnt" if kind == "lab_white" and _is_burnt(room["box"]) else kind


func _face_walls() -> void:
	for room: Dictionary in _rooms:
		if room["plan"].has("look"):
			for kind: int in [WallKind.BRICK, WallKind.INTERIOR]:
				MapGenerator.wall_looks.append([room["box"], kind, room["plan"]["look"]])
	var burnt := _map.rect(Rect2i(-OUT, _burnt_from(), WIDE + 2 * OUT, _size.y - _burnt_from()))
	for kind: int in [WallKind.BRICK, WallKind.INTERIOR]:
		if _level == 0:
			MapGenerator.wall_looks.append([burnt, kind, "wall_lab_burnt"])
		MapGenerator.wall_looks.append([_map.rect(Rect2i(-OUT, 0, WIDE + 2 * OUT, _size.y)), kind, "wall_lab"])


## Below: the corners of the laboratories, the walls across the ends of the two halls. Above: air and railings.
func _court(c: MapCanvas) -> void:
	if _level == 0:
		for room: Dictionary in _rooms:
			for k in 4:
				if room.has("cut") and room["cut"][k]:
					_cut_corner(c, room["canon"], k)
		for x in [32, 73]:
			for y in [1, 33]:
				var wall := _map.rect(Rect2i(x, y, 1, CORRIDOR))
				if MapPieces.rect_cells(wall).any(func(cell: Vector2i) -> bool: return c.get_kind(cell) != WallKind.EMPTY):
					continue
				c.fill(wall, WallKind.BRICK)
				_open(c, _map, "D", Rect2i(x, y + 2, 1, 4))
		c.fill(_map.rect(Rect2i(COLUMNS[1] + 4, 32, 5, 1)), WallKind.GLASS) # (before those who watch)
		return
	for air in _open_air():
		var rect := _map.rect(air)
		var roof := rect.grow(1)
		c.mark_indoor(roof)
		for cell in MapPieces.rect_cells(roof):
			if c.get_kind(cell) == WallKind.BORDER:
				c.set_kind(cell, WallKind.BRICK)
		c.fill(rect, WallKind.AIR)
	var deck := _south + 14 + DECK
	c.fill(_map.rect(Rect2i(33, deck, HALL.x - 2, 1)), WallKind.RAILING)
	for x in [33, 65]:
		c.fill(_map.rect(Rect2i(x, 41, CORRIDOR, 1)), WallKind.RAILING)
	for gap: Array in _gaps():
		var cells := _map.rect(Rect2i(gap[0], Vector2i(gap[1], 1)))
		c.fill(cells, WallKind.EMPTY)
		_keep_off(c, _map.rect(Rect2i(gap[0] - Vector2i(0, 4 if gap[0].y == 41 else 0), Vector2i(gap[1], 5))))
	_mark_edges(c, deck)


## Shows where the floor ends: its side and the dark below it, and warning stripes where one can drop.
func _mark_edges(c: MapCanvas, deck: int) -> void:
	for x in [33, 65]:
		MapGenerator.add_thing(c, "drop_shaft", _map.point(Vector2(x + CORRIDOR / 2.0, 42 + DROP / 2.0)) * Rules.CELL_SIZE, _map.turned(0.0))
	for x in range(33, 33 + HALL.x - 2, 8):
		MapGenerator.add_thing(c, "drop_side", _map.point(Vector2(x + 4, deck - 2)) * Rules.CELL_SIZE, _map.turned(PI))
	for gap: Array in _gaps():
		MapGenerator.add_thing(c, "drop_lip", _map.point(Vector2(gap[0]) + Vector2(gap[1] / 2.0, 0.5)) * Rules.CELL_SIZE, _map.turned(0.0 if gap[0].y == 41 else PI))


## The corner `k` (clockwise from the top left) of the room `canon` becomes a slanting wall, the corridor bends round it.
func _cut_corner(c: MapCanvas, canon: Rect2i, k: int) -> void:
	var at := func(p: Vector2) -> Vector2: # (as if it were the one at the top left)
		var far := Vector2(canon.size)
		return Vector2(canon.position) + [p, Vector2(far.x - p.x, p.y), far - p, Vector2(p.x, far.y - p.y)][k]
	for row in CUT:
		var a: Vector2 = at.call(Vector2(0, row))
		var b: Vector2 = at.call(Vector2(CUT - row, row + 1))
		var rect := _map.rect(Rect2i(Vector2i(a.min(b)), Vector2i((b - a).abs())))
		c.fill(rect, WallKind.EMPTY)
		_floor_way(rect)
	var size := float(Rules.CELL_SIZE)
	MapGenerator.add_free_wall(c, WallKind.BRICK, _map.point(at.call(Vector2(CUT + 0.5, 0.5))) * size, _map.point(at.call(Vector2(0.5, CUT + 0.5))) * size)
	var c0: Vector2 = at.call(Vector2.ZERO)
	var c1: Vector2 = at.call(Vector2.ONE * CUT)
	_reserve(c, _map.rect(Rect2i(Vector2i(c0.min(c1)), Vector2i((c1 - c0).abs()))).grow(1))


func _ways_between(_c: MapCanvas) -> void:
	pass


## The way to the basement: under the big laboratory in the middle, or wherever there is room near it.
func _stairs_down(c: MapCanvas) -> void:
	var middle := Vector2(_map.rect(Rect2i(COLUMNS[1], 41, SIDE, _south - 40)).get_center())
	var rooms := _rooms.filter(func(room: Dictionary) -> bool: return room.has("cut"))
	rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return middle.distance_to(a["box"].get_center()) < middle.distance_to(b["box"].get_center()))
	for room: Dictionary in rooms:
		var shape := c.place_corner_stairs(room["box"], [0, 1, 2, 3], layout.has("plan"), true, middle)
		if shape.is_empty():
			continue
		var taken := MapCanvas._stairs_room(shape, false).merge(MapCanvas._bounds(MapCanvas.landing(shape, false)))
		_reserve(c, taken.grow(1))
		for cell in MapPieces.rect_cells(taken.grow(3)):
			_off[cell] = true
		c.request_level("basement", room["box"], shape, MapCanvas.basement_footprint(shape))
		return


## In the west and in the east wall: a neck as wide as a corridor, a chamber, the steel door at its end.
func _ways_out(c: MapCanvas) -> void:
	for side in 2:
		var y: int = _plan["gates"][side]
		var out := Vector2i.LEFT if side == 0 else Vector2i.RIGHT
		var from := 0 if side == 0 else WIDE - 1
		var strip := func(near: int, far: int, across: int) -> Rect2i: # (cells from the outer wall on)
			var a := from + out.x * near
			var b := from + out.x * far
			return Rect2i(mini(a, b), y - across / 2, absi(b - a) + 1, across)
		var neck: Rect2i = strip.call(0, PASSAGE, CORRIDOR - 1)
		var room: Rect2i = strip.call(PASSAGE + 1, PASSAGE + CHAMBER.x, CHAMBER.y)
		for rect: Rect2i in [neck, room]:
			var walls := _map.rect(rect.grow(1))
			for cell in MapPieces.rect_cells(walls):
				if c.get_kind(cell) == WallKind.BORDER:
					c.set_kind(cell, WallKind.BRICK)
			c.mark_indoor(walls)
		for rect: Rect2i in [neck, room]:
			c.fill(_map.rect(rect), WallKind.EMPTY)
			MapGenerator.floors.append({"rect": _map.rect(rect), "kind": "lab_concrete"})
		var line: Rect2i = strip.call(PASSAGE + CHAMBER.x + 1, PASSAGE + CHAMBER.x + 1, Rules.GATE_WIDTH)
		MapGenerator.floors.append({"rect": _map.rect(line), "kind": "lab_concrete"})
		c.fill(_map.rect(line), WallKind.GATE)
		c.set_kind(_map.cell(line.position - Vector2i(0, 1)), WallKind.GATE_SWITCH)
		_reserve(c, _map.rect(strip.call(-4, PASSAGE + CHAMBER.x, CORRIDOR - 1)))
		var corner := func(near: int, row: int, size: Vector2i) -> Rect2i:
			var x := from + out.x * near
			return _map.rect(Rect2i(x if out.x > 0 else x - size.x + 1, row, size.x, size.y))
		_set_down(c, "lab_barrels", corner.call(PASSAGE + 1, room.position.y, Vector2i(3, 1)), _map.turned(0.0))
		_set_down(c, "cooling_crate", corner.call(PASSAGE + 1, room.end.y - 2, Vector2i(2, 2)), _map.turned(0.0))
		_strew(c, "cables", _map.rect(room))
		MapGenerator.add_thing(c, "hazard_line", _map.point(Vector2(from + 0.5 + out.x * (PASSAGE + CHAMBER.x - 1), y + 0.5)) * Rules.CELL_SIZE, _map.turned(PI / 2.0))
		_light(_map.point(Vector2(from + 0.5 + out.x * (PASSAGE + 5), y + 0.5)), LaboratoryRooms.COLD, "tube", c)
		for k: int in [-1, 1]:
			_light(_map.point(Vector2(from + 0.5 + out.x * (PASSAGE + CHAMBER.x), y + 0.5 + 5 * k)), RED, "candle", c)


# --- What stands in it ------------------------------------------------------------------------------------

func _set_down(c: MapCanvas, look: String, rect: Rect2i, turn: float) -> void:
	super(c, look, rect, turn)
	var middle := Vector2(rect.position) + Vector2(rect.size) / 2.0
	match look:
		"rift_gate":
			for x: float in [-3.4, 0.0, 3.4]:
				for side: float in [-1.0, 1.0]:
					_light(middle + Vector2(x, 3.2 * side).rotated(turn), Color(1.0, 0.3, 0.12), "candle", c)
			for k: int in [-1, 1]:
				MapGenerator.decor.append(["wire", (middle + Vector2(5.6 * k, 0).rotated(turn)) * Rules.CELL_SIZE, Vector2(k, 0).rotated(turn)])
		"iso_tank":
			for way in MapCanvas.DIRECTIONS:
				_light(middle + Vector2(way) * 3.8, Color(0.3, 0.8, 1.0), "candle", c)
		"floodlight":
			_light(middle + Vector2.DOWN.rotated(turn) * 1.4, Color(0.86, 0.94, 1.0), "candle", c)
		"server_bank", "mainframe", "server_rack", "console_long":
			MapGenerator.decor.append(["leds", middle * Rules.CELL_SIZE])


## The pieces of corridor along the modules, SIDE long.
func _corridors() -> Array:
	if _level == 1:
		return [_sub(Rect2i(41, 33, SIDE, CORRIDOR), 0)]
	var found: Array = []
	for row: int in _plan["rows"]:
		for x in [1, 33, 65, 97]:
			if row > 0 or x in [1, 97]:
				found.append(_sub(Rect2i(x, 9 + PITCH * row, CORRIDOR, SIDE), 1))
	for way: Rect2i in _ways():
		if way.size.x == 40:
			found.append(_sub(Rect2i(way.position.x + (8 if way.position.x < 60 else 8), way.position.y, SIDE, CORRIDOR), 0))
	return found


func _dress_corridors(c: MapCanvas) -> void:
	var ways := _corridors()
	c.shuffle(ways)
	var left := roundi(ways.size() * BARRIERS)
	var pool: Array = []
	for frame: Frame in ways:
		if left > 0 and _barrier(c, frame):
			left -= 1
		if c.chance(0.4):
			var area := frame.rect(Rect2i(Vector2i.ZERO, frame.size))
			c.place_against_wall(area, WallKind.LOCKER, 2)
			for cell in MapPieces.rect_cells(area):
				if c.get_kind(cell) == WallKind.LOCKER:
					_things[cell] = true
	for frame: Frame in ways:
		var area := frame.rect(Rect2i(Vector2i.ZERO, frame.size))
		var burnt := _is_burnt(area)
		for k in 2:
			if pool.is_empty():
				pool = LaboratoryRooms.LEFT.duplicate()
				c.shuffle(pool)
			_leave(c, frame, pool.pop_back())
		for k in 4 if burnt else 2:
			_strew(c, c.pick(LaboratoryRooms.BURNT_LITTER if burnt else _litter), area)
		_hang_lamps(c, area, LaboratoryRooms.DEAD if burnt else LaboratoryRooms.COLD, "tube")
	if _level == 0: # (where the burnt half begins)
		for x in range(2, WIDE - 4, 5):
			var at := _map.point(Vector2(x + c.rng.randf_range(0.0, 2.0), _burnt_from() + c.rng.randf_range(-1.5, 1.5)))
			if c.is_free(Vector2i(at)):
				MapGenerator.add_thing(c, "scorch", at * Rules.CELL_SIZE, c.rng.randi_range(0, 3) * PI / 2.0)
	for x in [33, 65]: # (the two halls, with their stairs)
		_hang_lamps(c, _map.rect(Rect2i(x, 1, CORRIDOR, 32)), LaboratoryRooms.GREEN, "tube")


func _is_corridor(cell: Vector2i) -> bool:
	return _ways().any(func(way: Rect2i) -> bool: return _map.rect(way).has_point(cell))


# --- What a match needs --------------------------------------------------------------------------------------

func _objectives(c: MapCanvas) -> void:
	var places: Array = []
	for room: Dictionary in _rooms:
		var canon: Rect2i = room["canon"].grow(-1)
		var parts := Vector2i(maxi(1, canon.size.x / 20), maxi(1, canon.size.y / 20))
		for cell in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, parts)):
			var size := canon.size / parts
			places.append([room["kind"], _map.rect(Rect2i(canon.position + cell * size, size))])
	var wanted := Rules.GENERATOR_COUNT - 2 if _level == 0 else 2
	var fit := places.filter(func(place: Array) -> bool: return place[0] != "control" and (_level == 0 or place[0] in ["isolation", "gallery"]))
	for grown in [0, 0, 0, 4]:
		for area in _far_apart(c, fit):
			if wanted > 0 and not _has_generator(c, area) and _place_generator(c, area.grow(grown)):
				wanted -= 1
	var hooks := maxi(4, places.size() * 3 / 5)
	for area in _far_apart(c, places):
		if hooks > 0 and (c.chance(0.6) and against_wall(c, area, WallKind.HOOK) or c.place_rect(Vector2i.ONE, area, WallKind.HOOK, 2).has_area() or against_wall(c, area, WallKind.HOOK)):
			hooks -= 1
	var count := option("chests", Rules.CHEST_COUNT)
	var chests := count / 3 if _level == 1 else count - count / 3
	for grown in [0, 0, CORRIDOR + 1]:
		for area in _far_apart(c, places):
			if chests > 0 and against_wall(c, area.grow(grown), WallKind.CHEST):
				chests -= 1
	if _level == 0:
		for area in _far_apart(c, places):
			if c.place_rect(Vector2i.ONE, area, WallKind.HATCH, 2).has_area():
				break


static func _has_generator(c: MapCanvas, area: Rect2i) -> bool:
	return MapPieces.rect_cells(area).any(func(cell: Vector2i) -> bool: return c.get_kind(cell) == WallKind.GENERATOR)
