class_name SchoolTheme
extends HospitalTheme
## An abandoned school: two floors round a court under the open sky. A corridor runs all round the court on
## both floors, the rooms (SchoolRooms) lie outside it. In three corners there is a staircase, in the fourth
## the hall, whose ceiling came down: one walks up on it into the library. Upstairs the floor has holes, and
## the wall to the court is broken in places: whoever walks out there falls into the court. At the foot of
## one of the staircases another one leads on down to the basement.
##
## Everything is planned as in the preset (the hall in the north east) and put on the map through one Frame:
## a random school is turned and mirrored any way, its court has another size, its rooms are dealt out anew.
## A side is a row of units of about 18 cells (_cuts()); a room takes one or two.

const ROWS := ["tttt", "tttt", "tttt", "tttt"] ## (Only a size to begin with: _frame_it().)
const DEEP := 24 ## Of a side with its walls,
const RING := DEEP + CORRIDOR ## and to the wall round the court.
const COURTS := [[Vector2i(34, 34), Vector2i(52, 34)], [Vector2i(52, 52), Vector2i(70, 34)], [Vector2i(70, 52), Vector2i(70, 70)]]
const UNIT := 17.7
const WELL := 8 ## How far the staircase beside the toilets juts out.
const SLOPE := Rect2i(9, 6, 8, 4) ## The steps of the fallen ceiling in the hall, and what is missing round
const FALLEN := Rect2i(9, 3, 11, 10) ## them in the floor above.
const BALCONY := Vector2i(12, 7)
const TURNS := {"north": 0, "east": 1, "south": 2, "west": 3}
const BIG := [["class_a", "class_d", "staff", "class_c", "office"], ["class_b", "class_c", "class_a", "class_d"]]
const SMALL := [["storage", "infirmary", "reception"], ["music", "reserve", "lockers"]]

var _plan := {} ## As SchoolRooms.PRESET, "turns" and "mirror" too.
var _size := Vector2i.ZERO ## Of the building as planned.
var _map: Frame ## From the plan to the map, on the floor being built.
var _ground: Frame
var _level := 0
var _all := [[], []] ## The rooms of each floor (as _rooms, "canon": their box on the plan).
var _flights: Array[Dictionary] = []
var _holes: Array[Rect2i] = [] ## In the upper floor, on the lower one's cells.


func build(c: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	_litter = SchoolRooms.LITTER
	_blocks = ["lockers_tipped", "desk_heap"]
	_outside = ["school_bus", "bike_rack"]
	_plan = SchoolRooms.PRESET if layout.has("plan") else _made_up(c)
	_size = _plan["court"] + Vector2i.ONE * 2 * (RING + 1)
	_frame_it(c)
	for level in 2:
		_plan_rooms(level)
	_plan_holes()
	_floor(c, 0)
	for hole in _holes: # (whoever falls lands on free ground)
		_reserve(c, hole.grow(1))
	_basement(c)
	_equip(c)
	for exit: Array in _exits:
		_entrance(c, exit[0], exit[1], exit == _exits[0])
	var whole := _bounds_of_floor()
	c.level_requests.push_front({"kind": "upper", "building": whole, "stairs": _flights[0], "more_stairs": _flights.slice(1), "footprint": whole, "plan": []})
	place_by_match(c)
	_objectives(c)


func build_level(c: MapCanvas, request: Dictionary, area: Rect2i, offset: Vector2i) -> void:
	if request["kind"] == "basement":
		super(c, request, area, offset)
		return
	_level = 1
	_map = Frame.new(_ground.origin + offset, _ground.size, _ground.turns, _ground.mirror)
	for room: Dictionary in _all[1]:
		room["box"] = Rect2i(room["box"].position + offset, room["box"].size)
		room["frame"] = _sub(room["canon"], room["turns"], room["mirrored"])
	c.fill(area, WallKind.BORDER)
	_floor(c, 1)
	_equip(c)
	c._drop_broken_vaults()
	_fill_up(c, area)
	place_by_match(c)
	_objectives(c)


func _fill_up(c: MapCanvas, area: Rect2i) -> void:
	WarehouseTheme._fill_pockets(c, area)


# --- The plan ----------------------------------------------------------------------------------------

## Where the units of a side `length` cells long begin (each with the wall after it), and its end.
static func _cuts(length: int) -> Array:
	var count := roundi((length + 1) / UNIT)
	return range(count + 1).map(func(k: int) -> int: return roundi(k * (length + 1.0) / count))


## Another school: a court of some size, an entrance in the north and one elsewhere, the rest of the rooms
## as they come, the floor missing over the second entrance.
func _made_up(c: MapCanvas) -> Dictionary:
	var courts: Array = COURTS[option("size", 1)]
	var court: Vector2i = c.pick(courts)
	if c.chance(0.5):
		court = Vector2i(court.y, court.x)
	var units := {"north": _cuts(court.x).size() - 2, "south": _cuts(court.x).size() - 1, "west": _cuts(court.y + 2 * CORRIDOR + 2).size() - 1}
	units["east"] = units["west"]
	var second: String = c.pick(["south", "south", "west"])
	var doors := {"north": c.rng.randi_range(0, units["north"] - 1), second: c.rng.randi_range(0, units[second] - 1)}
	var sides: Array = []
	for level in 2:
		var big: Array = []
		var small: Array = []
		var side := {}
		if level == 1:
			big = ["lab"]
		for name: String in units:
			var row: Array = []
			var at := 0
			while at < units[name]:
				if doors.get(name, -1) == at and (level == 0 or name == second):
					row.append(["lobby" if level == 0 else "gap", 1])
					at += 1
					continue
				var room: int = units[name] - at
				if doors.get(name, -1) > at and (level == 0 or name == second):
					room = doors[name] - at
				if big.is_empty():
					big = BIG[level].duplicate()
					c.shuffle(big)
				if small.is_empty():
					small = SMALL[level].duplicate()
					c.shuffle(small)
				var wide := 2 if room == 2 or room > 2 and c.chance(0.7) else 1
				row.append([big.pop_back() if wide == 2 else small.pop_back(), wide])
				at += wide
			side[name] = row
		sides.append(side)
	var corners := {"nw": "stairs", "sw": "toilets", "se": "stairs"}
	if c.chance(0.4): # (a corner less: the building is no rectangle)
		corners["se"] = ""
	var pieces: Array = []
	var pool: Array = []
	for k in _pieces_in(court).x * _pieces_in(court).y:
		if pool.is_empty():
			pool = ["hedges", "walls", "tree", "bikes", "beds", "tower", "fountain"]
			c.shuffle(pool)
		pieces.append(pool.pop_back())
	return {"court": court, "corners": corners, "sides": sides, "pieces": pieces, "turns": c.rng.randi_range(0, 3), "mirror": c.chance(0.5)}


static func _pieces_in(court: Vector2i) -> Vector2i:
	return Vector2i(_cuts(court.x).size(), _cuts(court.y).size()) - Vector2i.ONE


## The way from the plan to the map, with room for the yards before the gates and the staircase that juts out.
func _frame_it(c: MapCanvas) -> void:
	var before := Vector2i.ZERO
	var after := Vector2i(0, WELL + 1)
	for name: String in TURNS:
		if _plan["sides"][0][name].any(func(room: Array) -> bool: return room[0] == "lobby"):
			match name:
				"north": before.y = YARD.y + 1
				"west": before.x = YARD.y + 1
				"south": after.y = YARD.y + 1
				"east": after.x = YARD.y + 1
	var all := _size + before + after
	var turns: int = _plan.get("turns", 0)
	c.extend(all if turns % 2 == 0 else Vector2i(all.y, all.x))
	c.fill(Rect2i(0, 0, MapGenerator.width, MapGenerator.height), WallKind.BORDER)
	_ground = Frame.new(Vector2i.ZERO, all, turns, _plan.get("mirror", false)).inside(before, _size)
	_map = _ground


## A frame of its own for the box `canon` of the plan, turned there by `turns` quarters.
func _sub(canon: Rect2i, turns: int, mirrored := false) -> Frame:
	return Frame.new(_map.rect(canon).position, canon.size if turns % 2 == 0 else Vector2i(canon.size.y, canon.size.x),
		posmod(_map.turns + (-turns if _map.mirror else turns), 4), _map.mirror != mirrored)


## What the building covers, on the map's lower floor.
func _bounds_of_floor() -> Rect2i:
	return _ground.rect(Rect2i(Vector2i.ZERO, _size + Vector2i(0, WELL + 1)))


func _plan_rooms(level: int) -> void:
	var far := _size - Vector2i.ONE * DEEP
	for name: String in TURNS:
		var upright := name in ["west", "east"]
		var cuts := _cuts(_plan["court"].y + 2 * CORRIDOR + 2 if upright else _plan["court"].x)
		var at := 0
		for room: Array in _plan["sides"][level][name]:
			var from: int = (DEEP - 1 if upright else RING) + cuts[at]
			var long: int = cuts[at + room[1]] - cuts[at] + 1
			at += room[1]
			_add(level, room[0], Rect2i(far.x if name == "east" else 0, from, DEEP, long) if upright else Rect2i(from, far.y if name == "south" else 0, long, DEEP), TURNS[name])
		if name == "north":
			var from: int = RING + cuts[at]
			_add(level, "aula" if level == 0 else "library", Rect2i(from, 0, _size.x - from, DEEP), 0, true)
	for corner: String in _plan["corners"]:
		var kind: String = _plan["corners"][corner]
		if kind != "":
			_add(level, kind + ("_up" if level == 1 else ""), Rect2i(Vector2i(0 if corner[1] == "w" else far.x, 0 if corner[0] == "n" else far.y), Vector2i.ONE * DEEP), TURNS["west" if corner[1] == "w" else "east"])


func _add(level: int, kind: String, canon: Rect2i, turns: int, mirrored := false) -> void:
	_all[level].append({"kind": kind, "plan": SchoolRooms.ROOMS[kind], "canon": canon, "turns": turns, "mirrored": mirrored, "box": _map.rect(canon), "frame": _sub(canon, turns, mirrored)})
	var frame: Frame = _all[level][-1]["frame"]
	if kind == "lobby": # (its main entrance is in the middle of its outer wall)
		_exits.append([frame.cell(Vector2i(frame.size.x / 2, 0)), frame.way(Vector2.UP)])
	if level == 1:
		return
	if kind == "stairs":
		_flights.append(_steps(frame, "wide double", Vector2i(14, 0), Vector2.RIGHT, Vector2.DOWN, "stone"))
	elif kind == "aula":
		var slope := _steps(frame, "broad", Vector2i(SLOPE.end.x - 1, SLOPE.position.y), Vector2.LEFT, Vector2.DOWN, "rubble")
		slope["open"] = true
		_flights.append(slope)
	elif kind == "toilets": # (the staircase beside them juts out at the end of the corridor)
		var well := Frame.new(_map.rect(Rect2i(DEEP, _size.y - 1, 6, WELL + 1)).position, Vector2i(6, WELL + 1), _map.turns, _map.mirror)
		_flights.append(_steps(well, "wide double", Vector2i(0, 0), Vector2.DOWN, Vector2.RIGHT, "stone"))


## A staircase in a room's frame: its first cell, the way up and to its other side as seen there.
static func _steps(frame: Frame, kind: String, from: Vector2i, along: Vector2, side: Vector2, made_of: String) -> Dictionary:
	var shape := MapCanvas.stairs_of(kind, frame.cell(from + Vector2i(1, 1) if frame.size.y == DEEP else from + Vector2i(0, 1)), frame.way(along), frame.way(side))
	shape["material"] = made_of
	return shape


## The holes of the upper floor; none over a wall of the lower one.
func _plan_holes() -> void:
	for room: Dictionary in _all[1]:
		var kept: Array = []
		for entry: Array in room["plan"]["plan"]:
			if entry[0] == "O":
				var hole := _place(room, entry)
				if _all[0].any(func(under: Dictionary) -> bool: return (under["box"] as Rect2i).grow(-1).encloses(hole)):
					_holes.append(hole)
				else:
					continue
			kept.append(entry)
		if kept.size() < room["plan"]["plan"].size():
			room["plan"] = room["plan"].duplicate()
			room["plan"]["plan"] = kept
		if room["kind"] == "library":
			_holes.append((room["frame"] as Frame).rect(Rect2i(FALLEN.position + Vector2i.ONE, FALLEN.size)))
	for hole in _holes:
		for cell in MapPieces.rect_cells(hole):
			_off[cell] = true


# --- A floor ------------------------------------------------------------------------------------------

## The corridors on the plan: round the court, on to the outer wall in the corners, the staircase that juts out.
func _ways() -> Array:
	var far := _size - Vector2i.ONE * RING
	var ways: Array = [Rect2i(DEEP, DEEP, _size.x - 2 * DEEP, CORRIDOR), Rect2i(DEEP, far.y, _size.x - 2 * DEEP, CORRIDOR), Rect2i(DEEP, RING, CORRIDOR, far.y - RING), Rect2i(far.x, RING, CORRIDOR, far.y - RING),
		Rect2i(DEEP, 1, CORRIDOR, DEEP - 1), Rect2i(DEEP, _size.y - DEEP, CORRIDOR, DEEP - 1), Rect2i(DEEP, _size.y - 1, 6, WELL + 1)]
	if _plan["corners"]["se"] != "":
		ways.append(Rect2i(far.x, _size.y - DEEP, CORRIDOR, DEEP - 1))
	return ways


## Walls, floors, doors, stairs and holes of the floor `level`.
func _floor(c: MapCanvas, level: int) -> void:
	_level = level
	_rooms = _all[level]
	var ways := _ways().map(func(way: Rect2i) -> Rect2i: return _map.rect(way))
	var offset := _map.origin - _ground.origin
	var holes: Array[Rect2i] = []
	if level == 1:
		for hole in _holes:
			holes.append(Rect2i(hole.position + offset, hole.size))
	var gone: Array[Rect2i] = [] # (the steps in a hole keep their floor)
	for hole in holes:
		var steps: Array[Rect2i] = []
		for shape in _flights:
			var under := MapCanvas._bounds(shape["cells"])
			steps.append(Rect2i(under.position + offset, under.size))
		gone.append_array(MapPieces.without(hole, steps))
	for rect: Rect2i in ways + _rooms.map(func(room: Dictionary) -> Rect2i: return (room["box"] as Rect2i).grow(-1)):
		c.fill(rect.grow(1), WallKind.BRICK)
		c.mark_indoor(rect.grow(1))
	for rect: Rect2i in ways:
		c.fill(rect, WallKind.EMPTY)
		_floor_way(rect.grow(1))
	_face_walls()
	for room: Dictionary in _rooms:
		c.outline(room["box"], WallKind.BRICK)
		c.fill((room["box"] as Rect2i).grow(-1), WallKind.EMPTY)
		for part in MapPieces.without(room["box"], gone):
			MapGenerator.floors.append({"rect": part, "kind": _floor_of(room)})
	_court(c)
	_cut_doors(c)
	_ways_between(c)
	for shape in _flights:
		c.draw_stairs(shape, offset, level == 1)
		var room := MapCanvas._stairs_room(shape, false)
		_keep_off(c, Rect2i(room.position + offset, room.size))
		_keep_off(c, Rect2i(MapCanvas._bounds(MapCanvas.landing(shape, level == 1)).position + offset, MapCanvas._bounds(MapCanvas.landing(shape, level == 1)).size))
	for hole in holes:
		for cell in MapPieces.rect_cells(hole):
			if c.get_kind(cell) != WallKind.STAIRS:
				c.set_kind(cell, WallKind.AIR)
		_keep_off(c, hole.grow(1))
		var lying := SpriteBank.thing("hole_%dx%d" % [hole.size.x, hole.size.y]).is_empty()
		var size := Vector2i(hole.size.y, hole.size.x) if lying else hole.size
		MapGenerator.add_thing(c, "hole_%dx%d" % [size.x, size.y], (Vector2(hole.position) + Vector2(hole.size) / 2.0) * Rules.CELL_SIZE, PI / 2.0 if lying else 0.0)


## The floor of the corridor `rect`.
func _floor_way(rect: Rect2i) -> void:
	MapGenerator.floors.append({"rect": rect, "kind": "school_tiles"})


func _floor_of(room: Dictionary) -> String:
	return room["plan"]["floor"]


## What the walls look like. (The first look that is noted for a place counts.)
func _face_walls() -> void:
	for kind: int in [WallKind.BRICK, WallKind.INTERIOR]:
		MapGenerator.wall_looks.append([_map.rect(Rect2i(Vector2i.ZERO, _size)).grow(YARD.y + 2), kind, "wall_school"])
	for room: Dictionary in _rooms:
		if room["plan"].has("look"):
			for kind: int in [WallKind.BRICK, WallKind.INTERIOR]:
				MapGenerator.wall_looks.append([room["box"], kind, room["plan"]["look"]])


## Nothing is put there.
func _keep_off(c: MapCanvas, rect: Rect2i) -> void:
	_reserve(c, rect)
	for cell in MapPieces.rect_cells(rect):
		_off[cell] = true


## From each room into the one beside it (the rows 9 to 12): a doorway, a pallet in it, a wall broken through, and
## once on a floor a window.
func _ways_between(c: MapCanvas) -> void:
	var kinds: Array = []
	var windows := 1
	for room: Dictionary in _rooms:
		var frame: Frame = room["frame"]
		for x in [0, frame.size.x - 1]:
			var wall := frame.rect(Rect2i(x, 9, 1, 6))
			var other := _rooms.filter(func(next: Dictionary) -> bool: return next != room and (next["box"] as Rect2i).encloses(wall))
			if other.is_empty() or c.get_kind(frame.cell(Vector2i(x, 11))) != WallKind.BRICK:
				continue
			if kinds.is_empty():
				kinds = ["P", "B", "P", "D"]
				c.shuffle(kinds)
				if windows > 0:
					kinds.insert(c.rng.randi_range(1, 3), "w")
					windows -= 1
			var kind: String = "B" if "gap" in [room["kind"], other[0]["kind"]] else kinds.pop_back()
			_open(c, frame, kind, Rect2i(x, {"B": 9, "D": 10, "P": 10, "w": 11}[kind], 1, {"B": 5, "D": 4, "P": 3, "w": 2}[kind]))


## Opens the wall at `cells` (in `frame`): "D", "P", "w" or "B" as in the rooms.
func _open(c: MapCanvas, frame: Frame, kind: String, cells: Rect2i) -> void:
	var rect := frame.rect(cells)
	c.fill(rect, {"D": WallKind.EMPTY, "B": WallKind.EMPTY, "P": WallKind.PALLET, "w": WallKind.WINDOW}[kind])
	var across := Vector2i(1, 0) if rect.size.x == 1 else Vector2i(0, 1)
	_reserve(c, Rect2i(rect.position - across * 4 - (Vector2i.ONE - across), rect.size + across * 8 + (Vector2i.ONE - across) * 2))
	if kind == "P":
		_no_hiding_near(c, rect)
	elif kind == "B":
		_crumble(c, rect)


## Bits of the wall lie before a broken place.
func _crumble(c: MapCanvas, rect: Rect2i) -> void:
	var middle := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Rules.CELL_SIZE
	MapGenerator.add_thing(c, "wall_crumbs", middle, PI / 2.0 if rect.size.x == 1 else 0.0)


# --- The court -------------------------------------------------------------------------------------------

## The middles of the balconies over the court, along its north and its south wall.
func _balconies() -> Array:
	var cuts := _cuts(_plan["court"].x)
	var k: int = (cuts.size() - 1) / 2
	return [[k, RING + (cuts[k] + cuts[k + 1]) / 2], [k, RING + (cuts[k] + cuts[k + 1]) / 2]]


## The wall round the court and the ways through it; below what is in it, above only air and two balconies.
func _court(c: MapCanvas) -> void:
	var court: Vector2i = _plan["court"]
	var wall := Rect2i(Vector2i.ONE * RING, court + Vector2i.ONE * 2)
	var inside := _map.rect(wall.grow(-1))
	c.outline(_map.rect(wall), WallKind.BRICK)
	c.fill(inside, WallKind.EMPTY if _level == 0 else WallKind.AIR)
	c.mark_outdoor(inside)
	if _level == 0:
		MapGenerator.floors.append({"rect": inside, "kind": "school_yard"})
		MapGenerator.decor.append(["yard", Vector2(inside.get_center()) * Rules.CELL_SIZE])
	var rows := _cuts(court.y)
	var quarter: int = RING + (rows[0] + rows[1]) / 2
	var last: int = RING + (rows[-2] + rows[-1]) / 2
	var plan := Frame.new(_map.origin, _size, _map.turns, _map.mirror)
	var west := RING
	var east := RING + court.x + 1
	for side in 2: # (north, south)
		var at: int = _balconies()[side][1]
		var out := 1 if side == 0 else -1
		var line := RING if side == 0 else RING + court.y + 1
		var deck := Rect2i(at - BALCONY.x / 2, line + 1 if side == 0 else line - BALCONY.y, BALCONY.x, BALCONY.y)
		var edge := Rect2i(deck.position - Vector2i(1, 1 if side == 1 else 0), deck.size + Vector2i(2, 1))
		var front := line + out * (BALCONY.y + 1)
		c.mark_indoor(_map.rect(edge))
		if _level == 0:
			_open(c, plan, "D", Rect2i(at - 3, line, 7, 1))
			for x in [edge.position.x, edge.end.x - 1]: # (what holds it up)
				c.set_kind(_map.cell(Vector2i(x, front)), WallKind.BRICK)
				_reserve(c, _map.rect(Rect2i(x, front, 1, 1)).grow(1))
			_reserve(c, _map.rect(Rect2i(at - 2, line - 4 if side == 0 else line - 12, 5, 17)))
			MapGenerator.floors.append({"rect": _map.rect(edge), "kind": "school_yard"})
		else:
			c.fill(_map.rect(edge), WallKind.BRICK)
			c.fill(_map.rect(deck), WallKind.EMPTY)
			MapGenerator.floors.append({"rect": _map.rect(edge), "kind": "school_tiles"})
			_open(c, plan, "B", Rect2i(at - 5, line, 10, 1))
			_open(c, plan, "B", Rect2i(at - 4 + side * 4, front, 4, 1))
			if side == 0:
				_open(c, plan, "w", Rect2i(edge.end.x - 1, deck.position.y + 3, 1, 2))
			else:
				_open(c, plan, "B", Rect2i(edge.position.x, deck.position.y + 2, 1, 3))
	if _level == 0:
		_open(c, plan, "w", Rect2i(west, last - 1, 1, 2))
		_open(c, plan, "B", Rect2i(west, quarter - 2, 1, 4))
		_open(c, plan, "P", Rect2i(east, last - 1, 1, 3))
		_fill_court(c)
	else:
		for gap: Rect2i in _breaches():
			_open(c, plan, "B", gap)
		_open(c, plan, "w", Rect2i(east, quarter - 1, 1, 2))


## Where the upper floor's wall to the court is gone.
func _breaches() -> Array[Rect2i]:
	var rows := _cuts(_plan["court"].y)
	var gaps: Array[Rect2i] = [Rect2i(RING, RING + (rows[-2] + rows[-1]) / 2 - 2, 1, 4), Rect2i(RING + _plan["court"].x + 1, RING + (rows[-2] + rows[-1]) / 2 - 3, 1, 5)]
	return gaps


func _fill_court(c: MapCanvas) -> void:
	var court: Vector2i = _plan["court"]
	for gap in _breaches(): # (whoever walks out lands on free ground)
		_reserve(c, _map.rect(gap).grow(3))
	var pieces := _pieces_in(court)
	var columns := _cuts(court.x)
	var rows := _cuts(court.y)
	for y in pieces.y:
		for x in pieces.x:
			var name: String = _plan["pieces"][y * pieces.x + x]
			var turns := 0
			if x == _balconies()[0][0] and (y == 0 or y == pieces.y - 1): # (under a balcony)
				name = "porch"
				turns = 0 if y == 0 else 2
			elif _plan.has("turns"):
				turns = c.rng.randi_range(0, 3)
			var box := Rect2i(RING + columns[x], RING + rows[y], DEEP - 5, DEEP - 5)
			_build_plan(c, {"kind": name, "plan": {"plan": SchoolRooms.COURT[name]}, "box": _map.rect(box), "frame": _sub(box, turns)})
	for look: String in SchoolRooms.COURT_FLATS + SchoolRooms.COURT_FLATS.slice(0, pieces.x * pieces.y - 4):
		_strew(c, look, _map.rect(Rect2i(Vector2i.ONE * (RING + 1), court)))
	for corner: Vector2i in [Vector2i(3, 3), Vector2i(court.x - 4, court.y - 4), Vector2i(court.x - 4, 3), Vector2i(3, court.y - 4)]:
		_light(_map.point(Vector2(corner + Vector2i.ONE * (RING + 1)) + Vector2(0.5, 0.5)), Color(0.62, 0.72, 0.95), "street", c)


# --- What stands in it ------------------------------------------------------------------------------------

## The way to the basement goes on from the foot of the first staircase.
func _basement(c: MapCanvas) -> void:
	var room: Dictionary = _rooms.filter(func(other: Dictionary) -> bool: return other["kind"] == "stairs")[0]
	var frame: Frame = room["frame"]
	var shape := MapCanvas.straight_stairs(frame.cell(Vector2i(9, 1)), frame.way(Vector2.LEFT), frame.way(Vector2.DOWN))
	shape["material"] = "stone"
	c.draw_stairs(shape, Vector2i.ZERO, false)
	_keep_off(c, MapCanvas._stairs_room(shape, false))
	c.request_level("basement", room["box"], shape, MapCanvas.basement_footprint(shape))


func _equip(c: MapCanvas) -> void:
	for room: Dictionary in _rooms:
		_furnish_room(c, room)
	_dress_corridors(c)
	_signs(c)


## The corridors in pieces as long as a unit, the rooms' side up.
func _corridors() -> Array:
	var found: Array = []
	for name: String in TURNS:
		var upright := name in ["west", "east"]
		var cuts := _cuts(_plan["court"].y if upright else _plan["court"].x)
		var line: int = {"north": DEEP, "west": DEEP, "south": _size.y - RING, "east": _size.x - RING}[name]
		for k in cuts.size() - 1:
			var from: int = RING + 1 + cuts[k]
			var long: int = cuts[k + 1] - cuts[k]
			found.append(_sub(Rect2i(line, from, CORRIDOR, long) if upright else Rect2i(from, line, long, CORRIDOR), TURNS[name]))
	return found


func _dress_corridors(c: MapCanvas) -> void:
	var ways := _corridors()
	c.shuffle(ways)
	var left := roundi(ways.size() * BARRIERS)
	var pool: Array = []
	for frame: Frame in ways:
		if left > 0 and _barrier(c, frame):
			left -= 1
		if c.chance(0.5):
			var area := frame.rect(Rect2i(Vector2i.ZERO, frame.size))
			c.place_against_wall(area, WallKind.LOCKER, 2)
			for cell in MapPieces.rect_cells(area):
				if c.get_kind(cell) == WallKind.LOCKER:
					_things[cell] = true
	for frame: Frame in ways:
		var area := frame.rect(Rect2i(Vector2i.ZERO, frame.size))
		for k in 2:
			if pool.is_empty():
				pool = SchoolRooms.LEFT.duplicate()
				c.shuffle(pool)
			_leave(c, frame, pool.pop_back())
		for k in 2:
			_strew(c, c.pick(_litter), area)
		_hang_lamps(c, area, SchoolRooms.DIM if c.chance(0.6) else SchoolRooms.RUST, "tube")
	for way: Rect2i in _ways().slice(4):
		_strew(c, c.pick(_litter), _map.rect(way))
		_hang_lamps(c, _map.rect(way), SchoolRooms.DULL, "tube")


## What is behind the wall is written on it, on the north side of a corridor.
func _signs(c: MapCanvas) -> void:
	for room: Dictionary in _rooms:
		var name: String = room["plan"]["sign"] if room["kind"] != "lobby" else "exit"
		if name == "":
			continue
		var box: Rect2i = room["box"]
		for x in range(1, box.size.x - 4):
			var cells := Rect2i(box.position.x + x, box.end.y, 3, 1)
			if MapPieces.rect_cells(cells).all(func(cell: Vector2i) -> bool: return c.is_free(cell) and c.get_kind(cell - Vector2i(0, 1)) == WallKind.BRICK and _is_corridor(cell)):
				MapGenerator.add_thing(c, "sign_" + name, (Vector2(cells.position) + Vector2(1.5, 0.42)) * Rules.CELL_SIZE)
				break


func _is_corridor(cell: Vector2i) -> bool:
	return _ways().any(func(way: Rect2i) -> bool: return _map.rect(way).has_point(cell))


# --- What a match needs --------------------------------------------------------------------------------------

func _objectives(c: MapCanvas) -> void:
	var places: Array = [] # rectangles of about a unit each
	for room: Dictionary in _rooms:
		var frame: Frame = room["frame"]
		var count := maxi(1, frame.size.x / 17)
		for k in count:
			places.append([room["kind"], frame.rect(Rect2i(1 + k * (frame.size.x - 2) / count, 1, (frame.size.x - 2) / count, DEEP - 2))])
	if _level == 0:
		places.append(["court", _map.rect(Rect2i(Vector2i.ONE * (RING + 3), _plan["court"] - Vector2i.ONE * 4))])
	var wanted := ceili(Rules.GENERATOR_COUNT / 2.0) if _level == 0 else Rules.GENERATOR_COUNT - MapGenerator.count_generators(c.grid)
	var fit := places.filter(func(place: Array) -> bool: return place[0] not in ["lobby", "gap", "stairs", "stairs_up"])
	for area in _far_apart(c, fit):
		for attempt in 3:
			if wanted > 0 and _place_generator(c, area):
				wanted -= 1
				break
	var hooks := maxi(5, places.size() / 2)
	for area in _far_apart(c, places):
		if hooks > 0 and (c.chance(0.6) and against_wall(c, area, WallKind.HOOK) or c.place_rect(Vector2i.ONE, area, WallKind.HOOK, 2).has_area() or against_wall(c, area, WallKind.HOOK)):
			hooks -= 1
	var count := option("chests", Rules.CHEST_COUNT)
	var chests := (count + 1) / 2 if _level == 0 else count - (count + 1) / 2
	for grown in [0, 0, CORRIDOR + 1]:
		for area in _far_apart(c, places):
			if chests > 0 and against_wall(c, area.grow(grown), WallKind.CHEST):
				chests -= 1
	if _level == 0:
		for area in _far_apart(c, places):
			if c.place_rect(Vector2i.ONE, area, WallKind.HATCH, 2).has_area():
				break


## The areas of `places`, each as far as may be from those before it.
func _far_apart(c: MapCanvas, places: Array) -> Array[Rect2i]:
	var by_middle := {}
	for place: Array in places:
		by_middle[(place[1] as Rect2i).get_center()] = place[1]
	var middles: Array[Vector2i] = []
	middles.assign(by_middle.keys())
	c.shuffle(middles)
	var areas: Array[Rect2i] = []
	for middle in _spread(middles, middles.size()):
		areas.append(by_middle[middle])
	return areas
