class_name HospitalTheme
extends NeighborhoodTheme
## An abandoned hospital on one floor. Rooms stand on a coarse grid (a module: SIDE cells with its walls,
## PITCH from one to the next) with wide corridors between them and all round, along the outer wall; that
## wall is the edge of the map (MapEdge). In the middle an open hall with its corners cut off, somewhere a
## library with four rooms bent round it, wards over two modules, and the rest one module each
## (HospitalRooms). Beds, stretchers and rubble were left in the corridors.
##
## Both exit gates are outside: from a waiting room one gets through a main entrance into a tiny yard
## that juts out of the building, the gate at its end.
##
## A preset says which room is where ("rooms": [kind, module, quarter turns]) and where one gets out
## ("exits": [module, way]); a random map makes that up (_random_plan()).

const SIDE := 24
const CORRIDOR := 8
const PITCH := SIDE + CORRIDOR
const EDGE := CORRIDOR + 1 ## From the outer wall to the first room.
const YARD := Vector2i(15, 10) ## Across and deep, without its walls.
const ENTRANCE := 7
const SHAPES := [11, 16, 21] ## Modules, by the size chosen.
const SINGLES := ["surgery", "lab", "xray", "wash", "ward", "therapy", "kitchen"]
const BARRIERS := 0.45 ## Of the corridors that have a pallet across them.
const RED := Color(1.0, 0.16, 0.1)
const ASKEW := 0.5 ## Of the corridors: seats standing askew, if there is room.
const PANES := 2 ## Walls of glass at most.

var _modules := {} ## Those the building has.
var _rooms: Array = [] ## {kind, plan: Dictionary (HospitalRooms), box: Rect2i with its walls, frame: Frame, at: Vector2i, modules: Rect2i}
var _exits: Array = [] ## [module, way]
var _origin := Vector2i.ZERO ## The first cell of module (0, 0).
var _hall := Rect2i() ## Its cells.
var _things := {} ## Cells something stands on.
var _off := {} ## Cells kept for the stairs down.
var _panes := 0 ## Of glass, so far.
var _litter: Array = HospitalRooms.LITTER ## What lies about everywhere,
var _blocks := ["hospital_bed", "gurney"] ## what blocks a corridor beside a pallet (2 x 4),
var _outside := ["van_white", "gurney"] ## and what was left in the two yards (3 x 7 and 2 x 4).


func build(c: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	var size := MapLayouts.size_in_tiles(layout)
	for tile in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, size)):
		if layout["rows"][tile.y][tile.x] != ".":
			_modules[tile] = true
	var planned: Array = layout["rooms"] if layout.has("rooms") else _random_plan(c)
	if layout.has("exits"):
		_exits = layout["exits"]
	_lay_out(c, size)
	for room: Array in planned:
		_add_room(room[0], room[1], room[2])
	_walls(c)
	_cut_doors(c)
	_stairs_down(c)
	for room: Dictionary in _rooms:
		_furnish_room(c, room)
	for exit: Array in _exits:
		_way_out(c, exit)
	_dress_corridors(c)
	_signs(c)
	place_by_match(c)
	_objectives(c)


func ensure_basement(_canvas: MapCanvas, _tiles: Dictionary) -> void:
	pass


# --- The plan ----------------------------------------------------------------------------------------

## Rooms for the modules there are: the waiting rooms far from each other at the outer wall, the hall as
## far inside as it can be, the library's block, wards over two modules, then all sorts.
func _random_plan(c: MapCanvas) -> Array:
	var free := _modules.duplicate()
	var planned: Array = []
	var pairs: Array = [] # [how far apart, exit, exit]
	var outer: Array = []
	for module: Vector2i in _modules:
		for way in MapCanvas.DIRECTIONS:
			if range(1, 12).all(func(k: int) -> bool: return not _modules.has(module + way * k)):
				outer.append([module, way])
	for k in outer.size():
		for i in k:
			pairs.append([Vector2(outer[k][0]).distance_to(outer[i][0]), outer[k], outer[i]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var pair: Array = pairs[c.rng.randi_range(0, maxi(pairs.size() / 8, 1) - 1)]
	_exits = [pair[1], pair[2]]
	for exit: Array in _exits:
		planned.append(["waiting", exit[0], MapCanvas.DIRECTIONS.find(exit[1]) + 1])
		free.erase(exit[0])
	var halls := free.keys().filter(func(at: Vector2i) -> bool: return MapCanvas.DIRECTIONS.all(func(way: Vector2i) -> bool: return _modules.has(at + way)))
	if not halls.is_empty():
		var around := func(at: Vector2i) -> int: return MapCanvas.DIAGONALS.filter(func(way: Vector2i) -> bool: return _modules.has(at + way)).size()
		c.shuffle(halls)
		halls.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return around.call(a) > around.call(b))
		planned.append(["hall", halls[0], 0])
		free.erase(halls[0])
	for big: Array in [["block", Vector2i(2, 2), 1], ["long", Vector2i(1, 2), 1], ["double", Vector2i(2, 1), 1], ["long", Vector2i(1, 2), int(_modules.size() > 18)]]:
		for k: int in big[2]:
			var spots: Array = [] # [first module, turns]
			for turns in ([0] if big[1].x == big[1].y else [0, 1, 2, 3]):
				var box: Vector2i = big[1] if turns % 2 == 0 else Vector2i(big[1].y, big[1].x)
				for at: Vector2i in free:
					if MapPieces.rect_cells(Rect2i(at, box)).all(func(cell: Vector2i) -> bool: return free.has(cell)):
						spots.append([at, turns, box])
			if not spots.is_empty():
				var spot: Array = c.pick(spots)
				planned.append([big[0], spot[0], spot[1]])
				for cell in MapPieces.rect_cells(Rect2i(spot[0], spot[2])):
					free.erase(cell)
	var kinds: Array = []
	for at: Vector2i in free:
		if kinds.is_empty():
			kinds = SINGLES.duplicate()
			c.shuffle(kinds)
		planned.append([kinds.pop_back(), at, c.rng.randi_range(0, 3)])
	return planned


## Room for the whole building and its yards; all of it solid.
func _lay_out(c: MapCanvas, size: Vector2i) -> void:
	var before := Vector2i.ZERO
	var after := Vector2i.ZERO
	for exit: Array in _exits:
		var way: Vector2i = exit[1]
		before = before.max(-way * (YARD.y + 1))
		after = after.max(way * (YARD.y + 1))
	_origin = before + Vector2i.ONE * EDGE
	c.extend(size * PITCH + Vector2i.ONE * (CORRIDOR + 2) + before + after)
	c.fill(Rect2i(0, 0, MapGenerator.width, MapGenerator.height), WallKind.BORDER)


func _box(modules: Rect2i) -> Rect2i:
	return Rect2i(_origin + modules.position * PITCH, modules.size * PITCH - Vector2i.ONE * CORRIDOR)


func _add_room(kind: String, at: Vector2i, turns: int) -> void:
	if kind == "block": # the library, and an L at each corner
		var whole := _box(Rect2i(at, Vector2i(2, 2)))
		var inner := Rect2i(whole.get_center() - Vector2i.ONE * SIDE / 2, Vector2i.ONE * SIDE)
		MapGenerator.floors.append({"rect": Rect2i(whole.position + Vector2i.ONE * 10, whole.size - Vector2i.ONE * 20), "kind": "plush_carpet"})
		_rooms.append({"kind": "library", "plan": HospitalRooms.ROOMS["library"], "box": inner, "frame": Frame.new(inner.position, inner.size, 0), "modules": Rect2i(at, Vector2i(2, 2))})
		for k in 4:
			var corner := Rect2i(whole.position + Vector2i([0, 1, 1, 0][k], [0, 0, 1, 1][k]) * PITCH, Vector2i.ONE * SIDE)
			var name: String = ["pharmacy", "morgue", "study", "office"][k]
			_rooms.append({"kind": name, "plan": HospitalRooms.CORNERS[name], "box": corner, "frame": Frame.new(corner.position, corner.size, k), "bent": k, "modules": Rect2i(at, Vector2i(2, 2))})
		return
	var plan: Dictionary = HospitalRooms.HALL if kind == "hall" else HospitalRooms.ROOMS[kind]
	var size: Vector2i = plan.get("size", Vector2i.ONE)
	var modules := Rect2i(at, size if turns % 2 == 0 else Vector2i(size.y, size.x))
	var box := _box(modules)
	if kind == "hall":
		box = box.grow(CORRIDOR)
		_hall = box
	_rooms.append({"kind": kind, "plan": plan, "box": box, "frame": Frame.new(box.position, size * PITCH - Vector2i.ONE * CORRIDOR if kind != "hall" else box.size, turns % 4), "modules": modules})


## The cells of `room` its walls stand on.
static func _outline(room: Dictionary) -> Array:
	var box: Rect2i = room["box"]
	if not room.has("bent"):
		return MapPieces.rect_cells(box).filter(func(cell: Vector2i) -> bool: return not box.grow(-1).has_point(cell))
	var frame: Frame = room["frame"]
	var cells: Array = []
	for part: Rect2i in [Rect2i(0, 0, 24, 1), Rect2i(0, 1, 1, 23), Rect2i(23, 1, 1, 9), Rect2i(9, 9, 14, 1), Rect2i(9, 10, 1, 14), Rect2i(1, 23, 8, 1)]:
		cells.append_array(MapPieces.rect_cells(frame.rect(part)))
	return cells


## The floor of `room`, its walls included, as rectangles.
static func _floor_parts(room: Dictionary) -> Array:
	return [room["box"]] if not room.has("bent") else [(room["frame"] as Frame).rect(Rect2i(0, 0, 24, 10)), (room["frame"] as Frame).rect(Rect2i(0, 10, 10, 14))]


## A room's rectangle on the map for an entry of its plan.
static func _place(room: Dictionary, entry: Array) -> Rect2i:
	var look: String = (entry[0] as String).get_slice(":", 0)
	var size := Vector2i(entry[3], entry[4]) if entry.size() > 3 else SpriteBank.thing_size(look)
	if entry.size() <= 3 and _turns(entry) % 2 != 0:
		size = Vector2i(size.y, size.x)
	var from := Vector2i.ZERO if room.has("bent") or room["kind"] == "hall" else Vector2i.ONE
	return (room["frame"] as Frame).rect(Rect2i(Vector2i(entry[1], entry[2]) + from, size))


static func _turns(entry: Array) -> int:
	return int((entry[0] as String).get_slice(":", 1)) if ":" in entry[0] else 0


# --- Walls ----------------------------------------------------------------------------------------------

func _walls(c: MapCanvas) -> void:
	for module: Vector2i in _modules:
		var around := _box(Rect2i(module, Vector2i.ONE)).grow(EDGE)
		c.fill(around, WallKind.BRICK)
		c.mark_indoor(around)
	for module: Vector2i in _modules:
		c.fill(_box(Rect2i(module, Vector2i.ONE)).grow(CORRIDOR), WallKind.EMPTY)
	var known := MapGenerator.floors.duplicate()
	MapGenerator.floors.clear() # (what lies under comes first)
	for module: Vector2i in _modules:
		MapGenerator.floors.append({"rect": _box(Rect2i(module, Vector2i.ONE)).grow(EDGE), "kind": "ward_tiles"})
	MapGenerator.floors.append_array(known)
	for room: Dictionary in _rooms:
		for part: Rect2i in _floor_parts(room):
			MapGenerator.floors.append({"rect": part, "kind": room["plan"]["floor"]})
			if room["plan"].has("look"):
				for kind: int in [WallKind.BRICK, WallKind.INTERIOR]:
					MapGenerator.wall_looks.append([part, kind, room["plan"]["look"]])
		if room["kind"] != "hall":
			for cell: Vector2i in _outline(room):
				c.set_kind(cell, WallKind.BRICK)
	for kind: int in [WallKind.BRICK, WallKind.INTERIOR]:
		MapGenerator.wall_looks.append([Rect2i(0, 0, MapGenerator.width, MapGenerator.height), kind, "wall_ward"])
	if _hall.has_area():
		_cut_corners(c)


## A slanted wall across each corner of the hall, with a way through its middle; the corridor bends round it.
func _cut_corners(c: MapCanvas) -> void:
	for corner in 4:
		var frame := Frame.new(_hall.position, _hall.size, corner)
		for row in CORRIDOR:
			MapGenerator.floors.append({"rect": frame.rect(Rect2i(0, row, CORRIDOR - row, 1)), "kind": "ward_tiles"})
		var size := float(Rules.CELL_SIZE)
		var a := frame.point(Vector2(CORRIDOR + 0.5, -0.5)) * size
		var b := frame.point(Vector2(-0.5, CORRIDOR + 0.5)) * size
		var way := (b - a).normalized()
		var middle := (a + b) / 2.0
		for part: Array in [[a, middle - way * 2.2 * size], [middle + way * 2.2 * size, b]]:
			MapGenerator.add_free_wall(c, WallKind.BRICK, part[0], part[1])
		_reserve(c, Rect2i(Vector2i((middle / size).floor()), Vector2i.ONE).grow(4))


func _cut_doors(c: MapCanvas) -> void:
	for room: Dictionary in _rooms:
		for entry: Array in room["plan"]["plan"]:
			if entry[0] not in ["D", "P", "w", "B"]:
				continue
			var cells := _place(room, entry)
			var in_the_wall := MapPieces.rect_cells(cells).all(func(cell: Vector2i) -> bool: return c.get_kind(cell) == WallKind.BRICK)
			if not in_the_wall:
				continue
			c.fill(cells, {"D": WallKind.EMPTY, "P": WallKind.PALLET, "w": WallKind.WINDOW, "B": WallKind.EMPTY}[entry[0]])
			var across := Vector2i(1, 0) if cells.size.x == 1 else Vector2i(0, 1)
			_reserve(c, Rect2i(cells.position - across * 4 - (Vector2i.ONE - across), cells.size + across * 8 + (Vector2i.ONE - across) * 2))
			if entry[0] == "P":
				_no_hiding_near(c, cells)


## No locker or chest within reach of who stands at a pallet.
static func _no_hiding_near(c: MapCanvas, cells: Rect2i) -> void:
	for cell in MapPieces.rect_cells(cells.grow(3)):
		c.touched[cell] = true


## The way to the basement, along a wall of a room that has the place; what would stand there does not.
func _stairs_down(c: MapCanvas) -> void:
	var middle := Vector2(MapGenerator.width, MapGenerator.height) / 2.0
	for kind: String in [layout.get("stairs", "kitchen"), "kitchen", "therapy", "wash", "ward", "xray", "lab", "surgery", "double", "long"]:
		for room: Dictionary in _rooms.filter(func(other: Dictionary) -> bool: return other["kind"] == kind):
			var shape := c.place_corner_stairs(room["box"], [0, 1, 2, 3], false, true, middle)
			if shape.is_empty():
				continue
			var taken := MapCanvas._stairs_room(shape, false).merge(MapCanvas._bounds(MapCanvas.landing(shape, false)))
			_reserve(c, taken.grow(1))
			for cell in MapPieces.rect_cells(taken.grow(3)):
				_off[cell] = true
			c.request_level("basement", room["box"], shape, MapCanvas.basement_footprint(shape))
			return


# --- What stands in it ------------------------------------------------------------------------------------

func _furnish_room(c: MapCanvas, room: Dictionary) -> void:
	_build_plan(c, room)
	for part: Rect2i in _floor_parts(room):
		var area := part.grow(-1)
		for look: String in room["plan"]["flats"]:
			if not room.has("bent") or c.chance(0.6):
				_strew(c, look, area)
		for k in maxi(1, area.get_area() / 160):
			_strew(c, c.pick(_litter), area)
		_hang_lamps(c, area, room["plan"]["light"], room["plan"].get("sort", "tube"))
		for k in maxi(1, area.get_area() / 420):
			c.place_against_wall(area, WallKind.LOCKER, 2)


## The walls and the things drawn in the plan of `room`.
func _build_plan(c: MapCanvas, room: Dictionary) -> void:
	const WALLS := {"i": WallKind.INTERIOR, "#": WallKind.BRICK, "P": WallKind.PALLET, "g": WallKind.GLASS, "h": WallKind.HEDGE}
	var plan: Dictionary = room["plan"]
	var things: Array = [] # (after the walls, up against them)
	for entry: Array in plan["plan"]:
		var cells := _place(room, entry)
		if entry[0] in ["D", "w", "B", "O"]:
			continue
		if entry[0] == "g":
			_panes += 1
			if _panes > PANES: # (few walls one sees through)
				entry = ["i"] + entry.slice(1)
		if WALLS.has(entry[0]):
			if entry[0] == "P" and (c.get_kind(cells.position) == WallKind.PALLET or MapPieces.rect_cells(cells).any(func(cell: Vector2i) -> bool: return _off.has(cell))):
				continue
			for cell in MapPieces.rect_cells(cells):
				if c.is_free(cell) and not _off.has(cell):
					c.set_kind(cell, WALLS[entry[0]])
			if entry[0] == "P":
				_no_hiding_near(c, cells)
			for cell in MapPieces.rect_cells(cells.grow(1)):
				c.kept_clear[cell] = true
		elif not MapPieces.rect_cells(cells.grow(1)).any(func(cell: Vector2i) -> bool: return _off.has(cell)):
			things.append([entry, cells])
	for thing: Array in things:
		_set_down(c, (thing[0][0] as String).get_slice(":", 0), thing[1], (room["frame"] as Frame).turned(_turns(thing[0]) * PI / 2.0))
	for thing: Array in things:
		_reserve(c, (thing[1] as Rect2i).grow(1))


## Puts `look` onto the cells `rect`, and what lives in it.
func _set_down(c: MapCanvas, look: String, rect: Rect2i, turn: float) -> void:
	WarehouseTheme._stand_by_walls(c, look, rect, turn)
	for cell in MapPieces.rect_cells(rect):
		_things[cell] = true
	var at := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Rules.CELL_SIZE
	match look:
		"specimen_tank":
			_light(at / Rules.CELL_SIZE + Vector2.DOWN.rotated(turn) * 1.6, Color(0.5, 1.0, 0.5), "candle", c)
		"tesla_coil", "dials":
			MapGenerator.decor.append(["leds", at])
		"torture_chair": # (its coils spark)
			for corner: Vector2 in [Vector2(-38, -38), Vector2(38, -38), Vector2(38, 38), Vector2(-38, 38)]:
				MapGenerator.decor.append(["wire", at + corner, corner.normalized()])
			for way in MapCanvas.DIRECTIONS:
				_light(at / Rules.CELL_SIZE + Vector2(way) * 4.6, Color(0.72, 0.86, 1.0), "room", c)
		"still_copper":
			MapGenerator.decor.append(["fumes", at, Color(0.7, 0.95, 0.6), Vector2(20, 12)])


## Lays `look` flat somewhere in `area`.
func _strew(c: MapCanvas, look: String, area: Rect2i) -> void:
	for many: String in ["puddle_water", "dried_water", "broken_tiles", "claw_marks", "hand_prints", "blood_splash", "fallen_plaster"]:
		if look == many:
			var looks := [many, many + "_2"]
			if many in ["puddle_water", "broken_tiles"]:
				looks.append(many + "_3")
			look = c.pick(looks)
	if look == "cables":
		look = c.pick(["cables", "cables_2", "cables_3", "cables_4", "cables_5", "cables_6", "cables_7"])
	var size := SpriteBank.thing_size(look)
	var turns := c.rng.randi_range(0, 3)
	var box := size if turns % 2 == 0 else Vector2i(size.y, size.x)
	if box.x > area.size.x or box.y > area.size.y:
		return
	for attempt in 24:
		var spot := Rect2i(area.position + Vector2i(c.rng.randi_range(0, area.size.x - box.x), c.rng.randi_range(0, area.size.y - box.y)), box)
		if MapPieces.rect_cells(spot).all(func(cell: Vector2i) -> bool: return c.is_free(cell)):
			MapGenerator.add_thing(c, look, (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE, turns * PI / 2.0)
			return


## Tubes in even rows, about one to twelve cells each way.
func _hang_lamps(c: MapCanvas, area: Rect2i, color: Color, sort: String) -> void:
	var count := Vector2i((Vector2(area.size) / 12.0).round()).max(Vector2i.ONE)
	for y in count.y:
		for x in count.x:
			var at := Vector2i(Vector2(area.position) + Vector2(area.size) * (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(count))
			for step: Vector2i in [Vector2i.ZERO] + MapCanvas.DIRECTIONS + MapCanvas.DIAGONALS: # (not inside a wall)
				if c.is_free(at + step):
					_light(Vector2(at + step) + Vector2(0.5, 0.5), color, sort, c)
					break


# --- The ways out -------------------------------------------------------------------------------------------

## A main entrance in the outer wall before a waiting room, a yard behind it, the gate at the end.
func _way_out(c: MapCanvas, exit: Array) -> void:
	var out: Vector2i = exit[1]
	var box := _box(Rect2i(exit[0], Vector2i.ONE))
	var middle := box.position + Vector2i.ONE * SIDE / 2 + out * (SIDE / 2 + CORRIDOR) # (in the outer wall)
	if out.x + out.y < 0:
		middle += out
	_entrance(c, middle, out, exit == _exits[0])


## A main entrance around the cell `middle` of the outer wall, whose outer side is `out`, and its yard.
func _entrance(c: MapCanvas, middle: Vector2i, out: Vector2i, first_one: bool) -> void:
	var along := Vector2i(absi(out.y), absi(out.x))
	var yard := WarehouseTheme._before(middle + out * YARD.y, out, YARD.x, YARD.y)
	c.fill(yard.grow(1), WallKind.BRICK)
	c.fill(yard, WallKind.EMPTY)
	c.mark_outdoor(yard.grow(1))
	MapGenerator.floors.append({"rect": yard.merge(Rect2i(middle + out * (YARD.y + 1), Vector2i.ONE)), "kind": "gravel"}) # (under the gate, too)
	var door := WarehouseTheme._before(middle, out, ENTRANCE, 1)
	c.fill(door, WallKind.EMPTY)
	c.mark_indoor(door)
	_reserve(c, WarehouseTheme._before(middle + out * 5, out, ENTRANCE + 2, 11))
	MapGenerator.add_thing(c, "double_door", (Vector2(middle) + Vector2(0.5, 0.5) + Vector2(out)) * Rules.CELL_SIZE, Vector2.UP.angle_to(Vector2(out)))
	var gate := middle + out * (YARD.y + 1)
	var side := Vector2i(-out.y, out.x)
	var first := gate - side * (Rules.GATE_WIDTH / 2)
	for k in Rules.GATE_WIDTH:
		c.set_kind(first + side * k, WallKind.GATE)
	c.set_kind(first - side, WallKind.GATE_SWITCH)
	_reserve(c, WarehouseTheme._before(gate, out, Rules.GATE_WIDTH + 6, 6))
	# An ambulance that never left, or weeds; a lamp.
	var corner := middle + out + along * (YARD.x / 2)
	if first_one:
		var van := corner - along * 2 + out * 6
		_set_down(c, _outside[0], Rect2i(corner.min(van), (corner - van).abs() + Vector2i.ONE), Vector2.DOWN.angle_to(Vector2(out)))
	else:
		_set_down(c, _outside[1], Rect2i(corner.min(corner - along + out * 3), along + out.abs() * 3 + Vector2i.ONE), Vector2.UP.angle_to(Vector2(out)))
	var other := middle + out * YARD.y - along * (YARD.x / 2)
	_set_down(c, "rubble", Rect2i(other.min(other + along - out), Vector2i(2, 2)), 0.0)
	_light(Vector2(middle + out * 5) + Vector2(0.5, 0.5) + Vector2(along) * 5.0, Color(0.72, 0.82, 1.0), "street", c)
	for k: int in [-1, 1]:
		_light(Vector2(middle - out * 2) + Vector2(0.5, 0.5) + Vector2(along) * 5.0 * k, RED, "candle", c)


# --- The corridors ----------------------------------------------------------------------------------------------

## The straight pieces of corridor beside the modules: a frame each, SIDE along and CORRIDOR across.
func _corridors() -> Array:
	var found := {}
	for module: Vector2i in _modules:
		var box := _box(Rect2i(module, Vector2i.ONE))
		for way in MapCanvas.DIRECTIONS:
			var rect := Rect2i(box.position + way * PITCH, box.size)
			rect = Rect2i(box.end.x, box.position.y, CORRIDOR, SIDE) if way == Vector2i.RIGHT else Rect2i(box.position.x - CORRIDOR, box.position.y, CORRIDOR, SIDE) if way == Vector2i.LEFT \
				else Rect2i(box.position.x, box.end.y, SIDE, CORRIDOR) if way == Vector2i.DOWN else Rect2i(box.position.x, box.position.y - CORRIDOR, SIDE, CORRIDOR)
			if not found.has(rect) and not rect.intersects(_hall) and not _rooms.any(func(room: Dictionary) -> bool: return _floor_parts(room).any(func(part: Rect2i) -> bool: return part.intersects(rect))):
				found[rect] = Frame.new(rect.position, Vector2i(SIDE, CORRIDOR), 0 if rect.size.x == SIDE else 1)
	return found.values()


func _dress_corridors(c: MapCanvas) -> void:
	var ways := _corridors()
	c.shuffle(ways)
	var left := roundi(ways.size() * BARRIERS)
	var pool: Array = []
	for frame: Frame in ways:
		var area := frame.rect(Rect2i(Vector2i.ZERO, frame.size))
		if left > 0 and _barrier(c, frame):
			left -= 1
		if c.chance(ASKEW):
			_askew(c, frame)
		for k in 2:
			if pool.is_empty():
				pool = HospitalRooms.LEFT.duplicate()
				c.shuffle(pool)
			_leave(c, frame, pool.pop_back())
		for k in 3:
			_strew(c, c.pick(HospitalRooms.LITTER), area)
		_hang_lamps(c, area, Color(0.9, 0.98, 0.88), "tube")
	for room: Dictionary in _rooms: # (its beds once more, where a corridor crosses another)
		var corner: Vector2i = room["box"].end + Vector2i(1, 1)
		_strew(c, c.pick(HospitalRooms.LITTER), Rect2i(corner, Vector2i.ONE * (CORRIDOR - 2)).intersection(Rect2i(0, 0, MapGenerator.width, MapGenerator.height)))


## A bed across the corridor, a pallet beside it. False if there is no room.
func _barrier(c: MapCanvas, frame: Frame) -> bool:
	var places := range(1, frame.size.x - 2)
	c.shuffle(places)
	var flipped := c.chance(0.5)
	for x: int in places:
		var at := func(y: int, wide: int, deep: int) -> Rect2i: return frame.rect(Rect2i(x, CORRIDOR - y - deep if flipped else y, wide, deep))
		var bed: Rect2i = at.call(0, 2, 4)
		if not _is_open(c, at.call(0, 2, CORRIDOR)):
			continue
		_set_down(c, c.pick(_blocks), bed, frame.turned(PI if flipped else 0.0))
		c.fill(at.call(4, 1, 3), WallKind.PALLET)
		c.fill(at.call(7, 1, 1), WallKind.BRICK)
		_reserve(c, (at.call(0, 2, CORRIDOR) as Rect2i).grow(1))
		_no_hiding_near(c, at.call(4, 1, 3))
		_things[(at.call(7, 1, 1) as Rect2i).position] = true
		return true
	return false


## A row of seats pushed askew into the corridor, one end at a wall: one passes at the other.
func _askew(c: MapCanvas, frame: Frame) -> void:
	const LONG := 5 # cells it takes, along and across
	var places := range(0, SIDE - LONG + 1)
	c.shuffle(places)
	var below := c.chance(0.5)
	for x: int in places:
		var cells := frame.rect(Rect2i(x, CORRIDOR - LONG if below else 0, LONG, LONG))
		if not _is_open(c, cells):
			continue
		var half := (SpriteBank.thing_size("waiting_chairs").x + 1.0) / 2.0 * sqrt(0.5) # (across the corridor)
		var middle := Vector2(x + LONG / 2.0, CORRIDOR - half if below else half)
		MapGenerator.add_thing(c, "waiting_chairs", frame.point(middle) * Rules.CELL_SIZE, frame.turned(c.pick([PI / 4.0, -PI / 4.0, PI * 0.75, -PI * 0.75])))
		for cell in MapPieces.rect_cells(cells):
			_things[cell] = true
		_reserve(c, cells.grow(1))
		return


## True if nothing is on `cells` nor so near that one could not pass.
func _is_open(c: MapCanvas, cells: Rect2i) -> bool:
	return MapPieces.rect_cells(cells).all(func(cell: Vector2i) -> bool: return c.is_free(cell) and not c.kept_clear.has(cell)) \
		and MapPieces.rect_cells(cells.grow(3)).all(func(cell: Vector2i) -> bool: return not _things.has(cell) and not c.free_marks.has(cell))


func _leave(c: MapCanvas, frame: Frame, what: Array) -> void:
	var look: String = (what[0] as String).get_slice(":", 0)
	var turned: bool = ":" in what[0]
	var size := SpriteBank.thing_size(look)
	if turned:
		size = Vector2i(size.y, size.x)
	var places := range(0, frame.size.x - size.x + 1)
	c.shuffle(places)
	var below := c.chance(0.5)
	for x: int in places:
		var cells := frame.rect(Rect2i(x, 3 if what[1] == 1 else CORRIDOR - size.y if below else 0, size.x, size.y))
		if _is_open(c, cells):
			_set_down(c, look, cells, frame.turned((PI if below and what[1] == 0 else 0.0) + (PI / 2.0 if turned else 0.0)))
			_reserve(c, cells.grow(1))
			return


## What is behind the wall is written on it, where one reads it: on the north side of a corridor.
func _signs(c: MapCanvas) -> void:
	var size := float(Rules.CELL_SIZE)
	for room: Dictionary in _rooms:
		var box: Rect2i = room["box"]
		var name: String = room["plan"]["sign"]
		if name == "":
			continue
		for x in [5, 14, 2, 17]:
			var cells := Rect2i(box.position.x + x, box.end.y, 3, 1)
			var wall := Rect2i(cells.position - Vector2i(0, 1), cells.size)
			if MapPieces.rect_cells(cells).all(func(cell: Vector2i) -> bool: return c.is_free(cell)) and MapPieces.rect_cells(wall).all(func(cell: Vector2i) -> bool: return c.get_kind(cell) == WallKind.BRICK):
				MapGenerator.add_thing(c, "sign_" + name, (Vector2(cells.position) + Vector2(1.5, 0.42)) * size)
				break
	for exit: Array in _exits:
		var box := _box(Rect2i(exit[0], Vector2i.ONE))
		for x in [19, 20, 18, 1]:
			var cells := Rect2i(box.position.x + x, box.end.y, 3, 1)
			if MapPieces.rect_cells(cells).all(func(cell: Vector2i) -> bool: return c.is_free(cell) and c.get_kind(cell - Vector2i(0, 1)) == WallKind.BRICK):
				MapGenerator.add_thing(c, "sign_exit", (Vector2(cells.position) + Vector2(1.5, 0.42)) * size)
				break


# --- What a match needs --------------------------------------------------------------------------------------

func _objectives(c: MapCanvas) -> void:
	var places: Array[Vector2i] = []
	var rooms := {} # module -> its cells
	for module: Vector2i in _modules:
		var box := _box(Rect2i(module, Vector2i.ONE))
		if not _exits.any(func(exit: Array) -> bool: return exit[0] == module):
			places.append(module)
		rooms[module] = box.grow(-1)
	var wanted := Rules.GENERATOR_COUNT
	c.shuffle(places)
	for tile in _spread(places, places.size()) + places:
		if wanted <= 0:
			break
		for attempt in 3:
			var part := Rect2i(rooms[tile].position + Vector2i(c.rng.randi_range(0, 8), c.rng.randi_range(0, 8)), Vector2i(14, 14))
			if _place_generator(c, part):
				wanted -= 1
				break
	var all: Array[Vector2i] = []
	all.assign(rooms.keys())
	c.shuffle(all)
	var hooks := maxi(6, all.size() * 2 / 3)
	for tile in _spread(all, all.size()):
		if hooks > 0 and (c.chance(0.6) and against_wall(c, rooms[tile], WallKind.HOOK) or c.place_rect(Vector2i.ONE, rooms[tile], WallKind.HOOK, 2).has_area() or against_wall(c, rooms[tile].grow(6), WallKind.HOOK)):
			hooks -= 1
	c.shuffle(all)
	var chests := option("chests", Rules.CHEST_COUNT)
	for grown in [0, 0, CORRIDOR]: # (in the corridors if the rooms are full)
		for tile in _spread(all, all.size()):
			if chests > 0 and against_wall(c, rooms[tile].grow(grown), WallKind.CHEST):
				chests -= 1
	c.shuffle(all)
	for tile in all:
		if c.place_rect(Vector2i.ONE, rooms[tile], WallKind.HATCH, 2).has_area():
			break
