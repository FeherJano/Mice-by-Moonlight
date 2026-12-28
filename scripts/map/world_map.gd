class_name WorldMap
extends Node2D
## Draws the generated grid and builds its collision.
##
## Every wall cell is made of boxes (see cell_boxes()). A straight cell is one
## rectangle as thick as its kind of wall is (WallKind.thickness()): on sides without a
## wall neighbour it is inset, so a fence is a thin bar, a brick wall fills its cell, and blobs
## (cars, ponds) stay solid. A diagonal cell (WallKind.DIAGONAL) is
## a small square turned by 45 degrees plus an arm toward every diagonal neighbour
## that is a diagonal wall too, so diagonal lines join up corner to corner.
## The same boxes are used for drawing, for movement and for line of sight, so what
## you see is exactly what stops you:
## - layer 1 "walls": everything that blocks movement;
## - layers 3, 4, 5 "sight_low/medium/high": opaque walls of height 1, 2, 3.
## Line of sight checks pick the layers by height (see sight_mask()).
## Neighbouring straight rectangles are merged to keep the number of shapes down.
## Kinds that change during a match (WallKind.DYNAMIC: pallets, gates) are left to
## MatchObjects, which draws them and asks dynamic_body() for their collision;
## set_cells() keeps this map's data (vaults, sight) up to date when they change.

const GROUP := &"world_map"
const INDOOR_FLOOR := Color(0.24, 0.2, 0.17)
const MOVEMENT_LAYER := 1
const FIRST_SIGHT_LAYER := 3
## The edges of the hills: they stop whoever is not up there.
const CLIFF_LAYER := 6
## The sides of a staircase without railings, where its steps are too high to step onto from the
## floor beside it: they stop those who are not on it ...
const STAIR_FOOT_LAYER := 7
## ... and, on the upper floor, where it goes too deep: they stop those who are on it.
const STAIR_RIM_LAYER := 8
## Half the length of a cell's diagonal, in pixels: from its centre to a corner.
const HALF_DIAGONAL := Rules.CELL_SIZE * 0.70710678

var grid := PackedByteArray()

var _draw_list: Array = [] # [Rect2 or PackedVector2Array polygon, kind]
var _straight_by_kind := {} # kind -> straight rectangles in row order, merged for drawing
## What hides things, as its real shapes (for the low walls one looks over and the
## seen tops). Terrain cells and gates change with set_cells(), pallets with
## set_sight_shape(): cell index or name -> shape id.
var _sight: SightShapes
var _cell_shape := {}
var _named_shape := {}
var _bodies: Array[StaticBody2D] = []
var _locker_bodies: Array = [] # [middle (pixels), the RID of its sight body]
## Each staircase blocks sight with a body of its own, so that whoever stands on
## it (and whoever looks at them) can leave it out: cell index -> the body's RID.
var _stairs_bodies: Array = []
## The hills (MapHill): [shape, the RID of its sight body, its sight shape's id, piece index].
var hills: Array = []
var _hill_shapes: Array = [] # (known before anything is built)
## Pixel-art drawing, made in build(): [Rect2, atlas, region] per tiled cell;
## [polygon, uvs, fill texture] per diagonal box; the objects (_objects) as they are.
var _tile_draws: Array = []
var _diagonal_draws: Array = []
## Ground decals under the objects, the signs of where a thing is used from: a
## blood pool around every hook, worn ground in front of each usable side of a
## generator, locker, chest, gate switch, window, fence gap and pallet gap, and
## splinters across every pallet gap.
## [texture, rect, region] each. Made in build().
var _decal_draws: Array = []
## The same by squares of the map (a cell each), for drawing seen tops above the fog
## (draw_tops()), with the height of each that hides things (0 if it does not):
## cell index -> [[0, height, rect, atlas, region, modulate] | [1, height, polygon,
## uvs, texture] | [2, height, object index]]. What reaches into several squares has
## its part in each.
var _cell_draws := {}
## Stairs cells: their tint (the building's colour, lighter toward the end that
## goes up, darker toward the end that goes down). Cell index -> Color.
var _stairs_made_of := {} ## Cell index of a step or a railing -> "wood", "stone" or "metal".
## The flower beds: cell -> the flat thing (MapGenerator.flats) it is part of; those trampled down.
var _beds := {}
var _trampled := {}
var _trampled_layer: Node2D
var _step_draws: Array = [] ## Each step of each staircase on each level: what to draw of it ([polygon, uvs, texture, colour] ...).
## The pieces on the map (MapPieces: generators, hooks, lockers, chests, windows,
## cars, trees ...), each placed freely; the drawn sprite changes with its state
## (an opened chest, a running generator; see set_object_sprite()). Their boxes
## (hitbox, line of sight, shadows): piece index -> boxes. The cells each stands
## on: cell index -> piece index. Made at the start of build().
var _objects: Array = []
var _screens: Array[int] = [] ## The pieces one sees past, but badly (SoftWalls.SCREENS).
var _object_boxes := {}
var _object_first := {} # cell index -> index of the piece standing there
## The walls as lines (MapWalls segments), and the segments over each cell:
## cell index -> Array of segment indices. Made in build().
var _walls: Array = []
var _wall_of := {}
## The walls one pushes through, and how badly one sees through them. Made in build().
var soft := SoftWalls.new()
## Drawing the walls: [outline polygon, strip polygon, uvs, texture, tint] per
## segment (per tuft of a soft one).
var _wall_draws: Array = []
## The nodes that draw the map (_make_layers()), and of those the ones with pieces, by chunk.
const CHUNK := 32 ## cells
var _layers: Array[Node2D] = []
var _piece_layers := {}
## Goes up when a piece starts to look different (what is drawn above the fog has to follow).
var drawn_version := 0
var _pieces_near := {} # cell index -> the pieces in and around it (see pieces_to_show())
## The openings placed freely (at any angle) in walls: windows, fence gaps and pallet
## gaps, as {key: Vector2i (the cell its middle is in), center: Vector2 (pixels),
## across: Vector2 (unit, the way through), half: float (half its length), kind}.
## Made in build().
var openings: Array = []
## Everything that stops movement, as polygons (pixels), for the bots' navmesh
## (NavGrid): the walls, pieces and terrain, not pallets or gates. Made in build().
var nav_obstacles: Array[PackedVector2Array] = []
## Terrain kinds that fill their cells (their sprites do); walls are bars.
const AREA_KINDS := [WallKind.BORDER, WallKind.WATER, WallKind.SHED, WallKind.FURNITURE, WallKind.ROCK,
	WallKind.LOW_ROCK, WallKind.LOG_PILE, WallKind.PALLET_DOWN, WallKind.AIR, WallKind.THICKET]
## Half the size (pixels) of each piece's body facing south; see MapPieces.HALF.
const OBJECT_HALF := MapPieces.HALF
## Kinds that are always pieces, not wall tiles (see MapPieces).
const OBJECT_KINDS := MapPieces.KINDS
## Kinds a wall does not join (floors and things one walks over).
const NOT_JOINING := [WallKind.EMPTY, WallKind.AIR, WallKind.STAIRS, WallKind.EXIT, WallKind.HATCH, WallKind.PALLET, WallKind.BUSH, WallKind.THICKET]


## Cells that changed during a match (set_cells()), for the bots' path finding.
signal cells_changed(cells: Array)


func _ready() -> void:
	add_to_group(GROUP)


func _exit_tree() -> void:
	NavGrid.forget(self)


## Collision mask of the walls at least `min_height` high that block the view.
static func sight_mask(min_height: int) -> int:
	var mask := 0
	for height in range(maxi(min_height, 1), 4):
		mask |= 1 << (FIRST_SIGHT_LAYER + height - 2)
	return mask


func build(new_grid: PackedByteArray) -> void:
	grid = new_grid
	for body in _bodies:
		body.queue_free()
	_bodies.clear()
	_locker_bodies.clear()
	_draw_list.clear()
	_straight_by_kind.clear()
	_sight = SightShapes.new(MapGenerator.width, MapGenerator.height)
	_cell_shape.clear()
	_named_shape.clear()

	_hill_shapes = MapGenerator.free_pieces.filter(func(piece: Dictionary) -> bool: return piece["kind"] == WallKind.HILL) \
		.map(MapHill.shape)
	_prepare_objects()
	_prepare_walls()
	LoadTick.tick()
	_prepare_decals()
	LoadTick.tick()
	var movement: Array = [] # straight rectangles, merged later
	var sight: Array = [[], [], [], []] # by height
	var turned_movement: Array = [] # diagonal boxes, one shape each
	var turned_sight: Array = [[], [], [], []]
	for y in MapGenerator.height:
		LoadTick.tick()
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var kind := kind_at(cell)
			if kind == WallKind.EMPTY:
				continue
			var i := MapGenerator.index(x, y)
			if _wall_of.has(i) or _object_first.has(i):
				continue # (walls and pieces are added once each, below)
			if kind == WallKind.BORDER and _deep_in_border(cell): # (the void between the levels: no detail)
				_add_box(_rect_box(Rect2(Vector2(cell) * Rules.CELL_SIZE, Vector2.ONE * Rules.CELL_SIZE)), kind,
					movement, sight, turned_movement, turned_sight)
				continue
			if kind == WallKind.STAIRS or MapGenerator.free_stairs_cells.has(cell):
				continue # (hides as its steps do, see _add_stairs_bodies())
			_refresh_cell_shape(cell)
			if WallKind.is_soft(kind):
				soft.add_cell(cell, kind)
			if WallKind.is_dynamic(kind):
				continue
			for box: Array in cell_boxes(cell):
				_add_box(box, kind, movement, sight, turned_movement, turned_sight)

	for segment: Dictionary in _walls:
		for box: Array in MapWalls.boxes(segment):
			_add_box(box, segment["kind"], movement, sight, turned_movement, turned_sight, _tall(segment))
	for k in _objects.size():
		if _objects[k]["kind"] == WallKind.HILL:
			continue # (its own bodies, see _add_hills())
		var hides := [sight, turned_sight]
		if _objects[k]["kind"] == WallKind.LOCKER: # (a sight body of its own: a mouse in it sees out)
			hides = [[[], [], [], []], [[], [], [], []]]
		if _is_screen(k):
			var axis := Vector2.RIGHT.rotated(_objects[k]["rotation"])
			soft.add_screen([_objects[k]["position"], axis, _objects[k]["half"]], _object_height(k))
			hides = [[[], [], [], []], [[], [], [], []]]
		for box: Array in _object_boxes[k]:
			_add_box(box, _objects[k]["kind"], movement, hides[0], turned_movement, hides[1], _object_height(k))
		if _objects[k]["kind"] == WallKind.LOCKER:
			var tall := _object_height(k)
			_add_body(hides[0][tall], hides[1][tall], 1 << (FIRST_SIGHT_LAYER + tall - 2))
			_locker_bodies.append([_objects[k]["position"], _bodies[-1].get_rid(), _object_boxes[k]])

	# Solid border one cell outside the map, so nobody can walk or look off the edge.
	var size := Vector2(MapGenerator.width, MapGenerator.height) * Rules.CELL_SIZE
	var cell_size := float(Rules.CELL_SIZE)
	for rect: Rect2 in [
		Rect2(-cell_size, -cell_size, size.x + cell_size * 2, cell_size),
		Rect2(-cell_size, size.y, size.x + cell_size * 2, cell_size),
		Rect2(-cell_size, 0, cell_size, size.y),
		Rect2(size.x, 0, cell_size, size.y)]:
		_add_box(_rect_box(rect), WallKind.BORDER, movement, sight, turned_movement, turned_sight)

	nav_obstacles.clear()
	for rect: Rect2 in _merge(movement):
		nav_obstacles.append(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)]))
	for box: Array in turned_movement:
		nav_obstacles.append(box_polygon(box))
	_add_hills()
	_add_indoor_floors()
	for kind: int in _straight_by_kind:
		for rect in _merge(_straight_by_kind[kind]):
			_draw_list.append([rect, kind])
	_prepare_sprites()
	_add_stairs_bodies()
	_add_body(movement, turned_movement, 1 << (MOVEMENT_LAYER - 1))
	for height in range(1, 4):
		_add_body(sight[height], turned_sight[height], 1 << (FIRST_SIGHT_LAYER + height - 2))
	_make_layers()


func _deep_in_border(cell: Vector2i) -> bool:
	for direction in MapCanvas.DIRECTIONS + MapCanvas.DIAGONALS:
		if kind_at(cell + direction) != WallKind.BORDER:
			return false
	return true


## Changes cells during a match (a pallet dropped or broken, a gate opened) and
## updates the data used by vaults and line of sight. Collision and drawing of
## these cells belong to MatchObjects.
func set_cells(cells: Array, kind: int) -> void:
	for cell: Vector2i in cells:
		var i := MapGenerator.index(cell.x, cell.y)
		grid[i] = kind | (grid[i] & WallKind.DIAGONAL if kind != WallKind.EMPTY else 0) | (grid[i] & WallKind.INDOOR)
	for cell: Vector2i in cells:
		_refresh_cell_shape(cell)
	cells_changed.emit(cells)


## A railing beside a staircase is drawn (and stands) against the steps, not in
## the middle of its cell: moved toward the stairs next to it (both ways at a corner).
func rail_offset(cell: Vector2i) -> Vector2:
	return _rail_offset(cell, kind_at(cell))


## A wall a railing's line may run into (and touch).
func is_wall_for_rail(cell: Vector2i) -> bool:
	var kind := kind_at(cell)
	return WallKind.blocks_movement(kind) and kind not in OBJECT_KINDS and kind != WallKind.RAILING \
		and not WallKind.is_vault(kind) and not WallKind.is_dynamic(kind)


func _rail_offset(cell: Vector2i, kind: int) -> Vector2:
	if kind != WallKind.RAILING:
		return Vector2.ZERO
	var shift := (Rules.CELL_SIZE - WallKind.thickness(kind)) / 2.0
	var toward := Vector2i.ZERO
	for step: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		if kind_at(cell + step) == WallKind.STAIRS:
			toward += step
	if toward == Vector2i.ZERO: # a corner: the stairs are diagonally next to it
		for step: Vector2i in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			if kind_at(cell + step) == WallKind.STAIRS:
				toward = step
				break
	return Vector2(toward.sign()) * shift


## What hides behind the staircases, on the lower of their floors: the steps as high as a low, a
## medium and a high wall (StairShapes.bands()), a body for each height. On the upper floor they
## are a hole, nothing hides behind that. And the sides of those without railings.
func _add_stairs_bodies() -> void:
	_stairs_bodies.clear()
	var foot: Array = []
	var rim: Array = []
	var size := float(Rules.CELL_SIZE)
	for stairs: Dictionary in MapGenerator.staircases:
		var by_height := {}
		var low_offset := Vector2.ZERO if stairs["up"] else Vector2(stairs["offset"]) * size
		for band: Array in stairs["bands"]:
			by_height.get_or_add(band[1], []).append([Transform2D(0.0, low_offset) * (band[0] as PackedVector2Array)])
		var bodies: Array[RID] = []
		var shapes: Array[int] = []
		for tall: int in by_height:
			_add_body([], by_height[tall], 1 << (FIRST_SIGHT_LAYER + tall - 2))
			bodies.append(_bodies[-1].get_rid())
			shapes.append(_sight.add(by_height[tall], tall))
		_stairs_bodies.append([stairs, low_offset, bodies, shapes])
		var high_offset := Vector2(stairs["offset"]) * size - low_offset
		if stairs["shape"].has("spiral"): # (its post)
			var post := Vector2(stairs["shape"]["spiral"][0]) * size
			for offset: Vector2 in [low_offset, high_offset]:
				var round := PackedVector2Array()
				for k in 8:
					round.append(post + offset + Vector2.from_angle(TAU * (k + 0.5) / 8.0) * StairShapes.POST)
				_add_body([], [[round]], 1 << (MOVEMENT_LAYER - 1))
				nav_obstacles.append(round)
		if not stairs["shape"].get("open", false):
			continue
		var edges: Dictionary = stairs["edges"]
		var top: Array = edges["end_b" if stairs["up"] else "end_a"]
		var bottom: Array = edges["end_a" if stairs["up"] else "end_b"]
		foot.append(_edge_box(top[0], top[1], low_offset))
		nav_obstacles.append(box_polygon(_edge_box(bottom[0], bottom[1], high_offset))) # (nobody plans a fall)
		for side: Array in edges["sides"]:
			var high: float = (side[2] + side[3]) / 2.0
			if not stairs["up"]:
				high = 1.0 - high
			if high > StairShapes.LOW:
				foot.append(_edge_box(side[0], side[1], low_offset))
			if 1.0 - high > StairShapes.LOW:
				rim.append(_edge_box(side[0], side[1], high_offset))
	for box: Array in foot + rim:
		nav_obstacles.append(box_polygon(box))
	if not foot.is_empty():
		_add_body([], foot, 1 << (STAIR_FOOT_LAYER - 1))
		_add_body([], rim, 1 << (STAIR_RIM_LAYER - 1))


static func _edge_box(a: Vector2, b: Vector2, offset: Vector2) -> Array:
	return [(a + b) / 2.0 + offset, a.direction_to(b), Vector2(a.distance_to(b) / 2.0, 1.0)]


## Where on a staircase `point` (pixels) is: {"high" (over the lower floor, 0 to 1), "lower" (as
## it stands on its lower floor), "open" (without railings)}; empty if on none.
func stairs_at(point: Vector2) -> Dictionary:
	for stairs: Dictionary in MapGenerator.staircases:
		for on_b: bool in [false, true]:
			var at := point - (Vector2(stairs["offset"]) * Rules.CELL_SIZE if on_b else Vector2.ZERO)
			if not stairs["bounds"].has_point(at):
				continue
			for step: Dictionary in stairs["steps"]:
				if Geometry2D.is_point_in_polygon(at, step["outline"]):
					return {"high": StairShapes.height_of(step, stairs["up"]), "lower": stairs["up"] != on_b,
						"open": stairs["shape"].get("open", false)}
	return {}


## The staircase at `point` (pixels) as it hides things there, if one stands on one (its entry in
## _stairs_bodies): a character on the stairs sees out of them and is seen on them; only what is
## behind them is hidden.
func _stairs_under(point: Vector2) -> Array:
	for entry: Array in _stairs_bodies:
		if entry[0]["bounds"].has_point(point - entry[1]) and (MapGenerator.in_half(point - entry[1], entry[0], "a") \
				or MapGenerator.in_half(point - entry[1], entry[0], "b")):
			return entry
	return []


## The hills' bodies: the ramp's stones stop everyone, the edge those who are not up
## there; each hides what is behind it with a sight body of its own, so that whoever
## stands on it can leave it out.
func _add_hills() -> void:
	hills.clear()
	var stones: Array = []
	var edges: Array = []
	for k in _objects.size():
		var piece: Dictionary = _objects[k]
		if piece["kind"] != WallKind.HILL or not piece["free"]:
			continue
		var form := MapHill.shape(piece)
		var body := StaticBody2D.new()
		body.collision_mask = 0
		body.collision_layer = 1 << (FIRST_SIGHT_LAYER + WallKind.height(WallKind.HILL) - 2)
		for rect: Rect2 in form["solid"]:
			_add_shape(body, rect.get_center(), 0.0, rect.size)
		add_child(body)
		_bodies.append(body)
		var tops: Array = form["solid"].map(_rect_box)
		hills.append([form, body.get_rid(), _sight.add(tops, WallKind.height(WallKind.HILL)), k])
		stones.append_array(form["rails"].map(_rect_box))
		edges.append_array(form["cliff"].map(_rect_box))
	for box: Array in stones + edges:
		nav_obstacles.append(box_polygon(box))
	if not hills.is_empty():
		_add_body([], stones, 1 << (MOVEMENT_LAYER - 1))
		_add_body([], edges, 1 << (CLIFF_LAYER - 1))


## How much higher a thing at `point` counts for standing on a hill (while building, too).
func lift_at(point: Vector2) -> int:
	return MapHill.LIFT if _hill_shapes.any(func(form: Dictionary) -> bool:
		return form["bounds"].has_point(point) and MapHill.is_on_top(form, point)) else 0


## How high the wall or terrain `segment` stands (MapWalls).
func _tall(segment: Dictionary) -> int:
	var middle: Vector2 = (segment["a"] + segment["b"]) / 2.0 if not segment.has("outline") else Vector2.ZERO
	if segment.has("outline"):
		for point: Vector2 in segment["outline"]:
			middle += point / segment["outline"].size()
	return mini(WallKind.height(segment["kind"]) + lift_at(middle), 3)


## Which hill (index in hills) `point` (pixels) is on top of, -1 if none; with
## `or_ramp` its ramp counts too.
func hill_at(point: Vector2, or_ramp := false) -> int:
	for k in hills.size():
		var form: Dictionary = hills[k][0]
		if form["bounds"].has_point(point) and (MapHill.is_on_top(form, point) or or_ramp and MapHill.is_on_ramp(form, point)):
			return k
	return -1


## What does not hide anything between `points` though it is in the way, for a sight
## ray: the staircases and hills they are on, the locker a mouse is in or halfway into.
func bodies_under(points: Array) -> Array[RID]:
	var found: Array[RID] = []
	for point: Vector2 in points:
		var stairs := _stairs_under(point)
		if not stairs.is_empty():
			found.append_array(stairs[2])
		var hill := hill_at(point)
		if hill >= 0:
			found.append(hills[hill][1])
		for locker: Array in _locker_bodies:
			if point.distance_squared_to(locker[0]) < 900.0 and _in_boxes(point, locker[2]):
				found.append(locker[1])
	return found


static func _in_boxes(point: Vector2, boxes: Array) -> bool:
	for box: Array in boxes:
		var axis: Vector2 = box[1]
		var from: Vector2 = point - box[0]
		if absf(from.dot(axis)) <= box[2].x and absf(from.dot(axis.orthogonal())) <= box[2].y:
			return true
	return false


## The same for low_walls_between() and low_walls_around(): the ids of the hills' and staircases' shapes.
func shapes_under(points: Array) -> Array[int]:
	var found: Array[int] = []
	for point: Vector2 in points:
		var hill := hill_at(point)
		if hill >= 0:
			found.append(hills[hill][2])
		var stairs := _stairs_under(point)
		if not stairs.is_empty():
			found.append_array(stairs[3])
	return found


## Sets what hides things under the name `key` (a dropped pallet: the boxes of its
## sprite, at any angle) to `boxes`, `tall` high; none if empty.
func set_sight_shape(key: String, boxes: Array, tall: int) -> void:
	if _named_shape.has(key):
		_sight.remove(_named_shape[key])
		_named_shape.erase(key)
	if not boxes.is_empty():
		_named_shape[key] = _sight.add(boxes, tall)


## True if the way through `opening` (see openings) is over it: a window, a fence
## gap, or a pallet gap with its pallet down.
func is_vault_now(opening: Dictionary) -> bool:
	return opening["kind"] != WallKind.PALLET or kind_at(opening["key"]) == WallKind.PALLET_DOWN


## True if a character has room at `point` (pixels): no wall touches it; with `cliffs`
## no edge of a hill or of a staircase's high steps either (someone on the ground).
func has_room(point: Vector2, cliffs := false) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = Rules.PLAYER_RADIUS * Rules.CELL_SIZE - 0.5
	query.shape = circle
	query.transform = Transform2D(0.0, point)
	query.collision_mask = 1 << (MOVEMENT_LAYER - 1) | (1 << (CLIFF_LAYER - 1) | 1 << (STAIR_FOOT_LAYER - 1) if cliffs else 0)
	return kind_at(Vector2i((point / Rules.CELL_SIZE).floor())) != WallKind.AIR \
		and get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## A body for some dynamic cells: blocks movement and sight like their kind does.
func dynamic_body(cells: Array) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_mask = 0
	for cell: Vector2i in cells:
		var kind := kind_at(cell)
		var layers := 0
		if WallKind.blocks_movement(kind):
			layers |= 1 << (MOVEMENT_LAYER - 1)
		if WallKind.blocks_sight(kind):
			layers |= 1 << (FIRST_SIGHT_LAYER + WallKind.height(kind) - 2)
		if layers == 0:
			continue
		body.collision_layer |= layers
		for box: Array in cell_boxes(cell):
			_add_shape(body, box[0], box[1].angle(), box[2] * 2.0)
	return body


## The shape of a terrain cell or a gate, as it is now (walls and pieces have
## shapes of their own, dropped pallets set_sight_shape()).
func _refresh_cell_shape(cell: Vector2i) -> void:
	var i := MapGenerator.index(cell.x, cell.y)
	if _cell_shape.has(i):
		_sight.remove(_cell_shape[i])
		_cell_shape.erase(i)
	var kind := kind_at(cell)
	if WallKind.blocks_sight(kind) and kind != WallKind.PALLET_DOWN:
		_cell_shape[i] = _sight.add(cell_boxes(cell), WallKind.height(kind), PackedInt32Array([i]))


## Indoor floors, drawn first (under everything): runs of indoor cells in each row.
func _add_indoor_floors() -> void:
	var size := float(Rules.CELL_SIZE)
	for y in MapGenerator.height:
		LoadTick.tick()
		var start := -1
		for x in MapGenerator.width + 1:
			var indoor := x < MapGenerator.width and WallKind.is_indoor(grid[MapGenerator.index(x, y)])
			if indoor and start < 0:
				start = x
			elif not indoor and start >= 0:
				_draw_list.push_front([Rect2(Vector2(start, y) * size, Vector2(x - start, 1) * size), -1])
				start = -1


func kind_at(cell: Vector2i) -> int:
	return MapGenerator.kind_in(grid, cell)


func is_diagonal(cell: Vector2i) -> bool:
	return MapGenerator.is_diagonal_in(grid, cell)


func is_indoor(cell: Vector2i) -> bool:
	return MapGenerator.is_inside(cell) and WallKind.is_indoor(grid[MapGenerator.index(cell.x, cell.y)])


func blocks_movement(cell: Vector2i) -> bool:
	return WallKind.blocks_movement(kind_at(cell))


## Whether `cell` is open floor to stand on and use something from: passable,
## not a hedge or a curtain, not open air.
func is_open_floor(cell: Vector2i) -> bool:
	var kind := kind_at(cell) if MapGenerator.is_inside(cell) else WallKind.BORDER
	return WallKind.is_passable(kind) and not WallKind.is_soft(kind) and kind != WallKind.AIR


## See MapGenerator.vault_axis().
func vault_axis(cell: Vector2i) -> Vector2i:
	return MapGenerator.vault_axis(grid, cell)


## The boxes a wall cell is made of, each [centre, unit axis of its length, half size]
## in pixels (the half size's x runs along the axis).
func cell_boxes(cell: Vector2i) -> Array:
	var kind := kind_at(cell)
	if kind == WallKind.EMPTY:
		return []
	var i := MapGenerator.index(cell.x, cell.y)
	if _wall_of.has(i): # a wall: its segments' boxes
		var boxes: Array = []
		for k: int in _wall_of[i]:
			boxes.append_array(MapWalls.boxes(_walls[k]))
		return boxes
	if _object_first.has(i): # a piece: all of its boxes
		return _object_boxes.get(_object_first[i], [])
	if not is_diagonal(cell):
		# The tile's solid pixels, joined as it is drawn.
		var rects := SpriteBank.tile_rects(kind, _join_mask(cell, kind), Vector2(cell) * Rules.CELL_SIZE + _rail_offset(cell, kind))
		if rects.is_empty():
			return [_rect_box(cell_rect(cell))]
		var boxes: Array = []
		for rect in rects:
			boxes.append(_rect_box(rect))
		return boxes
	var half_thickness := WallKind.thickness(kind) / 2.0
	var center := (Vector2(cell) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	var boxes: Array = [[center, Vector2(1, 1).normalized(), Vector2(half_thickness, half_thickness)]]
	for direction in MapCanvas.DIAGONALS:
		var other := cell + direction
		if kind_at(other) != WallKind.EMPTY and is_diagonal(other):
			var axis := Vector2(direction).normalized()
			# Half way to the corner, reaching a little past it so neighbours overlap.
			boxes.append([center + axis * HALF_DIAGONAL / 2.0, axis,
				Vector2(HALF_DIAGONAL / 2.0 + half_thickness / 2.0, half_thickness)])
	return boxes


## The pieces placed freely (at any spot and angle).
func free_pieces() -> Array:
	return _objects.filter(func(piece: Dictionary) -> bool: return piece["free"])


## The piece standing on `cell` (see MapPieces); empty if none.
func piece_at(cell: Vector2i) -> Dictionary:
	if not MapGenerator.is_inside(cell):
		return {}
	var k: int = _object_first.get(MapGenerator.index(cell.x, cell.y), -1)
	return _objects[k] if k >= 0 else {}


## The rectangle a straight wall cell covers, in pixels: as its tile draws it.
## Terrain and walls fill the cell; a railing is a thin bar reaching to the sides
## it joins (the same rule as its tile, _join_mask()).
func cell_rect(cell: Vector2i) -> Rect2:
	var kind := kind_at(cell)
	var inset := 0.0 if kind in AREA_KINDS else (Rules.CELL_SIZE - WallKind.thickness(kind)) / 2.0
	var mask := _join_mask(cell, kind) if inset > 0.0 else 15
	var left := inset if not mask & 8 else 0.0
	var right := inset if not mask & 2 else 0.0
	var top := inset if not mask & 1 else 0.0
	var bottom := inset if not mask & 4 else 0.0
	var origin := Vector2(cell) * Rules.CELL_SIZE
	return Rect2(origin + Vector2(left, top),
		Vector2(Rules.CELL_SIZE - left - right, Rules.CELL_SIZE - top - bottom))


## The four corners of a box.
static func box_polygon(box: Array) -> PackedVector2Array:
	if box.size() == 1:
		return box[0]
	var center: Vector2 = box[0]
	var along: Vector2 = box[1] * box[2].x
	var across: Vector2 = Vector2(-box[1].y, box[1].x) * box[2].y
	return PackedVector2Array([center - along - across, center + along - across,
		center + along + across, center - along + across])


## The opaque walls lower than `below_height` that the segment `from` -> `to`
## crosses, nearest first, as [entry distance, exit distance, wall height] in
## pixels from `from`. Touching cells of the same height count as one wall.
## Walls at least `below_height` high block the view completely; those are found
## with physics rays on the sight layers instead.
func low_walls_between(from: Vector2, to: Vector2, below_height: int) -> Array:
	return _sight.lower_than(below_height, from, to, shapes_under([from, to]))


## The same for `rays` rays all around `origin`, `reach` pixels long: one Array each.
func low_walls_around(origin: Vector2, reach: float, below_height: int, rays: int) -> Array:
	return _sight.lower_around(below_height, origin, reach, rays, shapes_under([origin]))


## Adds to `out` the tops a viewer sees when its sight meets a wall in `cell`: what
## hides things there and in the squares joined to it (8 ways), at least
## `min_height` high, at most `radius` cells from it; as cell index -> the least
## height shown there. The
## fog draws them above itself and its shadows (FogOfWar), so what one looks at
## shows whole and only what is behind it is hidden.
func add_seen_tops(cell: Vector2i, min_height: int, radius: int, out: Dictionary) -> void:
	if not MapGenerator.is_inside(cell):
		return
	var start := MapGenerator.index(cell.x, cell.y)
	min_height = maxi(min_height, 1)
	if out.get(start, 9) <= min_height or _sight.highest[start] < min_height:
		return
	out[start] = min_height
	var stack: Array[Vector2i] = [cell]
	while not stack.is_empty():
		var here: Vector2i = stack.pop_back()
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var next := here + Vector2i(dx, dy)
				if absi(next.x - cell.x) > radius or absi(next.y - cell.y) > radius or not MapGenerator.is_inside(next):
					continue
				var i := MapGenerator.index(next.x, next.y)
				if _sight.highest[i] >= min_height and out.get(i, 9) > min_height:
					out[i] = min_height
					stack.append(next)


## True if `seen` (a point -> bool) sees the middle of `piece` or the middle of one
## of its sides.
static func _shows(piece: Dictionary, seen: Callable) -> bool:
	var half: Vector2 = piece["half"]
	return [Vector2.ZERO, Vector2(half.x, 0.0), Vector2(-half.x, 0.0), Vector2(0.0, half.y), Vector2(0.0, -half.y)].any(
		func(point: Vector2) -> bool: return seen.call(piece["position"] + point.rotated(piece["rotation"])))


const SCREEN_REACH := 700.0 ## Pixels: how far away one looks for hanging meat.
const VEILED := 2 ## See pieces_to_show().
const VEILED_BY := 3 ## The same, from its ramp: the ramp itself is seen as it is.


## The pieces to draw with the seen tops of `cells` (from add_seen_tops()), as piece
## index -> true: those of `cells`, and those next to them that `seen` (a point ->
## bool) says are in view (a hook one looks past, at the wall behind it).
## Not the hill `from` is on: what lies on it would be painted over. One whose top the
## viewer (at `from`, `height` high) does not see onto has VEILED for its value: it is
## drawn with a grey veil, and what stands on it with it.
func pieces_to_show(cells: Dictionary, seen: Callable, from := Vector2.INF, height := 9) -> Dictionary:
	var shown := {}
	var under := hill_at(from)
	var near := {}
	for i: int in cells:
		for entry: Array in _cell_draws.get(i, []):
			if entry[0] == 2 and entry[1] >= cells[i]:
				shown[entry[2]] = true
		if not _pieces_near.has(i):
			_pieces_near[i] = _find_pieces_near(i)
		for k: int in _pieces_near[i]:
			near[k] = true
	for k: int in near:
		if not shown.has(k) and _shows(_objects[k], seen):
			shown[k] = true
	for k in _screens:
		if not shown.has(k) and _faces(k, from, height, seen):
			shown[k] = true
	if under >= 0:
		shown.erase(hills[under][3])
	if height > WallKind.height(WallKind.HILL):
		return shown
	for k in hills.size():
		if k == under or not shown.has(hills[k][3]):
			continue
		shown[hills[k][3]] = VEILED_BY if hill_at(from, true) == k else VEILED
		for other: int in _things_on(k):
			shown[other] = true
	return shown


## True if the near side of screen `k` is in clear view from `from`: then it shows whole.
func _faces(k: int, from: Vector2, height: int, seen: Callable) -> bool:
	var at: Vector2 = _objects[k]["position"]
	if from == Vector2.INF or from.distance_squared_to(at) > SCREEN_REACH * SCREEN_REACH:
		return false
	var along := Vector2.RIGHT.rotated(_objects[k]["rotation"])
	var half: Vector2 = _objects[k]["half"]
	var out := along.orthogonal() * (half.y + 1.0)
	if (from - at).dot(out) < 0.0:
		out = -out
	for share: float in [0.0, -0.45, 0.45, -0.9, 0.9]:
		var point := at + out + along * half.x * share
		if seen.call(point) and soft.is_clear(from, point, height):
			return true
	return false


## True if `point` is on top of a hill that shows veiled among `shown` (pieces_to_show()).
func stands_on_shown(point: Vector2, shown: Dictionary) -> bool:
	var hill := hill_at(point)
	return hill >= 0 and shown.get(hills[hill][3]) is int


## The pieces standing on hill `k` (indices).
func _things_on(k: int) -> Array:
	if hills[k].size() < 5:
		hills[k].append(range(_objects.size()).filter(func(i: int) -> bool:
			return _objects[i]["kind"] != WallKind.HILL and hills[k][0]["bounds"].has_point(_objects[i]["position"]) \
				and MapHill.is_on_top(hills[k][0], _objects[i]["position"])))
	return hills[k][4]


func _find_pieces_near(i: int) -> PackedInt32Array:
	var found := {}
	var cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
	for direction in MapCanvas.DIRECTIONS + MapCanvas.DIAGONALS + [Vector2i.ZERO]:
		var next: Vector2i = cell + direction
		if MapGenerator.is_inside(next):
			for entry: Array in _cell_draws.get(MapGenerator.index(next.x, next.y), []):
				if entry[0] == 2:
					found[entry[2]] = true
	return PackedInt32Array(found.keys())


## Draws the walls and terrain of `cells` (from add_seen_tops()) and the pieces
## `pieces` (pieces_to_show()) on `canvas`, in its _draw(): the seen tops above the
## fog. Walls first, so a wall never covers a thing standing against it.
func draw_tops(canvas: CanvasItem, cells: Dictionary, pieces: Dictionary) -> void:
	var steps := {} # (first of all: railings stand on them)
	for i: int in cells:
		for entry: Array in _cell_draws.get(i, []):
			if entry[0] == 3 and entry[1] >= cells[i] and not steps.has(entry[2]):
				for k in range(entry[3].x, entry[3].y): # (all of the staircase: one looks up along it)
					steps[k] = true
	if not steps.is_empty():
		var stairs := DrawBatch.new()
		var order := steps.keys()
		order.sort()
		for k: int in order:
			for item: Array in _step_draws[k]:
				stairs.add(item[0], item[1], item[2], item[3])
		stairs.draw(canvas)
	var batch := DrawBatch.new()
	for k: int in pieces: # hills under everything: other things stand on them
		if _objects[k]["kind"] != WallKind.HILL:
			continue
		var veiled := pieces[k] is int
		MapHill.draw(canvas, _objects[k], Color.WHITE, not veiled or pieces[k] != VEILED_BY)
		if veiled:
			MapHill.draw_veil(canvas, _objects[k])
			cells = cells.duplicate()
			for i in _sight.squares_under(MapHill.shape(_objects[k])["inner"].map(_rect_box)):
				cells[i] = mini(cells.get(i, 9), 1)
	for i: int in cells:
		for entry: Array in _cell_draws.get(i, []):
			if entry[1] < cells[i]:
				continue # it hides nothing, or is lower than what is seen here
			match entry[0]:
				0:
					canvas.draw_texture_rect_region(entry[3], entry[2], entry[4], entry[5])
				1:
					if entry.size() < 7: # cut into triangles the first time it is seen
						if entry.size() < 6:
							entry.append(Color.WHITE)
						entry.append(DrawBatch.part(entry[2], entry[3], entry[4], entry[5]))
					batch.add_part(entry[6])
	batch.draw(canvas)
	for k: int in pieces:
		if _objects[k]["kind"] != WallKind.HILL:
			_draw_object_on(canvas, _objects[k])


## Draws the bare trees, street lamps and hooks one can walk under among the pieces `shown` (or `all` of them) on `canvas`,
## which is over the characters. Not the hooks at the cells `busy`.
func draw_branches(canvas: CanvasItem, shown: Dictionary, all: bool, busy := {}) -> void:
	for k: int in (range(_objects.size()) if all else shown.keys()):
		if k >= _objects.size():
			continue
		var piece: Dictionary = _objects[k]
		var over: bool = not busy.has(piece["cells"].position) if piece["kind"] in [WallKind.HOOK, WallKind.HOOK_QUAD] \
			else SpriteBank.thing(piece.get("look", "")).has("over")
		if over:
			_draw_object_on(canvas, piece)


## True if one sees past piece `k`, but badly.
func _is_screen(k: int) -> bool:
	return SoftWalls.is_screen(_objects[k].get("look", ""))


## How high piece `k` stands.
func _object_height(k: int) -> int:
	return mini(WallKind.height(_objects[k]["kind"]) + lift_at(_objects[k]["position"]), 3)


static func _rect_box(rect: Rect2) -> Array:
	return [rect.get_center(), Vector2.RIGHT, rect.size / 2.0]


func _add_box(box: Array, kind: int, movement: Array, sight: Array, turned_movement: Array, turned_sight: Array,
		tall := -1) -> void:
	var straight: bool = box.size() > 1 and box[1] == Vector2.RIGHT
	var rect := Rect2(box[0] - box[2], box[2] * 2.0) if straight else Rect2()
	if straight:
		if not _straight_by_kind.has(kind):
			_straight_by_kind[kind] = []
		_straight_by_kind[kind].append(rect)
	else:
		_draw_list.append([box_polygon(box), kind])
	if WallKind.blocks_movement(kind):
		(movement if straight else turned_movement).append(rect if straight else box)
	if WallKind.blocks_sight(kind) and not WallKind.is_soft(kind): # (soft walls: see soft)
		var height := tall if tall >= 0 else WallKind.height(kind)
		(sight[height] if straight else turned_sight[height]).append(rect if straight else box)


func _add_body(rects: Array, boxes: Array, layer: int) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	for rect: Rect2 in _merge(rects):
		_add_shape(body, rect.get_center(), 0.0, rect.size)
	for box: Array in boxes:
		if box.size() == 1:
			var shape := CollisionShape2D.new()
			var polygon := ConvexPolygonShape2D.new()
			var middle := Vector2.ZERO
			for point: Vector2 in box[0]:
				middle += point / box[0].size()
			polygon.points = PackedVector2Array(Array(box[0]).map(func(point: Vector2) -> Vector2: return point - middle))
			shape.shape = polygon
			shape.position = middle
			body.add_child(shape)
			continue
		_add_shape(body, box[0], box[1].angle(), box[2] * 2.0)
	add_child(body)
	_bodies.append(body)


static func _add_shape(body: StaticBody2D, center: Vector2, angle: float, size: Vector2) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	shape.rotation = angle
	body.add_child(shape)


## Joins rectangles (given in row order) into fewer, larger ones: first neighbours
## in a row with the same top and bottom, then neighbours in a column with the same
## left and right.
static func _merge(rects: Array) -> Array[Rect2]:
	var rows: Array[Rect2] = []
	for rect: Rect2 in rects:
		if not rows.is_empty():
			var last := rows[-1]
			if last.end.x == rect.position.x and last.position.y == rect.position.y and last.size.y == rect.size.y:
				rows[-1] = Rect2(last.position, Vector2(rect.end.x - last.position.x, last.size.y))
				continue
		rows.append(rect)

	var merged: Array[Rect2] = []
	var open := {} # Vector3(left, width, bottom) -> index in merged
	for rect in rows:
		var key := Vector3(rect.position.x, rect.size.x, rect.position.y)
		if open.has(key):
			var i: int = open[key]
			open.erase(key)
			merged[i] = merged[i].merge(rect)
			open[Vector3(rect.position.x, rect.size.x, rect.end.y)] = i
		else:
			merged.append(rect)
			open[Vector3(rect.position.x, rect.size.x, rect.end.y)] = merged.size() - 1
	return merged


## Which tiles, fills and objects draw the map (see _draw()).
func _prepare_sprites() -> void:
	_tile_draws.clear()
	_diagonal_draws.clear()
	_cell_draws.clear()
	_pieces_near.clear()
	_prepare_steps()
	for segment: Dictionary in _walls: # each wall's part in each square it reaches into, for the seen tops
		if segment.has("blocks"):
			var hides := _tall(segment) if WallKind.blocks_sight(segment["kind"]) else 0
			var atlas := _bush_atlas(segment) if segment["kind"] == WallKind.BUSH else SpriteBank.tiles(segment["kind"])
			var tint := Color(Color.WHITE, SoftWalls.BENDS) if WallKind.is_soft(segment["kind"]) else Color.WHITE
			for tile: Array in MapBlocks.tiles(segment["blocks"]):
				_tile_draws.append([tile[0], atlas, tile[1], tint])
				for i in _sight.squares_under([_rect_box(tile[0])]):
					_cell_draw(i, [0, hides, tile[0], atlas, tile[1], tint])
			if hides > 0:
				_sight.add(MapWalls.boxes(segment), hides)
			continue
		if not WallKind.blocks_sight(segment["kind"]):
			continue
		var tall := _tall(segment)
		var texture: Texture2D = segment["fill"]
		var boxes := MapWalls.boxes(segment)
		var squares := _sight.squares_under(boxes)
		_sight.add(boxes, tall, squares)
		if texture == null:
			continue
		if WallKind.is_soft(segment["kind"]) and not segment.has("outline"):
			for tuft: Array in SoftWalls.drawings(segment):
				for i in _sight.squares_under([[tuft[1]]]):
					_cell_draw(i, [1, tall, tuft[1], tuft[2], texture, tuft[4]])
			continue
		for i in squares:
			for part in MapWalls.part_in(segment, SightShapes.square_outline(i % MapGenerator.width, i / MapGenerator.width)):
				_cell_draw(i, [1, tall, part, MapWalls.uvs(segment, part), texture])
			if segment.has("band"):
				for part in Geometry2D.intersect_polygons(segment["band"][0],
						SightShapes.square_outline(i % MapGenerator.width, i / MapGenerator.width)):
					_cell_draw(i, [1, tall, part, MapWalls.uvs(segment, part), texture, segment["band"][1]])
			if segment.has("coat"):
				for part in Geometry2D.intersect_polygons(segment["coat"][0],
						SightShapes.square_outline(i % MapGenerator.width, i / MapGenerator.width)):
					_cell_draw(i, [1, tall, part, MapWalls.uvs(segment, part), SpriteBank.texture("fills/siding.png"), segment["coat"][1]])
	for k in _objects.size():
		var boxes: Array = _object_boxes[k]
		if _objects[k]["kind"] == WallKind.HILL:
			for i in _sight.squares_under(boxes): # (it hides things already, see _add_hills())
				_cell_draw(i, [2, WallKind.height(WallKind.HILL), k])
			continue
		var tall := _object_height(k) if WallKind.blocks_sight(_objects[k]["kind"]) and not _is_screen(k) else 0
		var squares := _sight.squares_under(boxes)
		if tall > 0 and not boxes.is_empty():
			_sight.add(boxes, tall, squares)
		for i in squares:
			_cell_draw(i, [2, tall, k])
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var seen := {}
	var size := float(Rules.CELL_SIZE)
	for y in MapGenerator.height:
		LoadTick.tick()
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var kind := kind_at(cell)
			if kind == WallKind.EMPTY or kind == WallKind.AIR or kind == WallKind.BORDER or WallKind.is_dynamic(kind):
				continue
			if _object_first.has(MapGenerator.index(x, y)) or _wall_of.has(MapGenerator.index(x, y)):
				continue # a piece's or a wall's cell (see _prepare_objects(), _prepare_walls())
			if kind == WallKind.STAIRS or MapGenerator.free_stairs_cells.has(cell):
				continue # (see _prepare_steps())
			if is_diagonal(cell):
				var texture := SpriteBank.fill(kind)
				var tall := WallKind.height(kind) if WallKind.blocks_sight(kind) else 0
				if texture:
					for box: Array in cell_boxes(cell):
						var polygon := box_polygon(box)
						var uvs := PackedVector2Array()
						for point in polygon:
							uvs.append(point / size)
						_diagonal_draws.append([polygon, uvs, texture])
						_cell_draw(MapGenerator.index(x, y), [1, tall, polygon, uvs, texture])
				continue
			var atlas := SpriteBank.tiles(kind)
			if kind == WallKind.RAILING:
				atlas = _made_of(cell, atlas, "tiles/%s_%%s.png" % SpriteBank.kind_file(kind))
			if atlas:
				var rect := Rect2(Vector2(cell) * size + _rail_offset(cell, kind), Vector2.ONE * size)
				var region := SpriteBank.tile_region(_join_mask(cell, kind))
				_tile_draws.append([rect, atlas, region, Color.WHITE])
				_cell_draw(MapGenerator.index(x, y), [0, WallKind.height(kind) if WallKind.blocks_sight(kind) else 0,
					rect, atlas, region, Color.WHITE])


## Bushes are of several kinds (tiles/bush_<kind>.png), each whole one of the same.
const BUSHES := {"": ["", "", "_berry"], "outdoor/forest": ["", "_berry", "_fern", "_fern", "_juniper", "_bramble"], "outdoor/camp": ["", "_berry", "_fern"]}


func _bush_atlas(segment: Dictionary) -> Texture2D:
	var kinds: Array = BUSHES.get(MapGenerator.look(), [""])
	var kind: String = kinds[hash(segment["cells"][0] if not segment["cells"].is_empty() else Vector2i.ZERO) % kinds.size()]
	return SpriteBank.texture("tiles/bush%s.png" % kind) if kind != "" else SpriteBank.tiles(WallKind.BUSH)


func _cell_draw(index: int, entry: Array) -> void:
	if not _cell_draws.has(index):
		_cell_draws[index] = []
	_cell_draws[index].append(entry)


## Light on the steps: at the foot of the stairs, how much more at their top; and how dark their
## foot is seen from the upper floor.
const STEP_LIGHT := 0.62
const STEP_CLIMB := 0.7
const STEP_DEEP := 0.3
## The parapet round open stairs (_stair_frame()): from which height on, pixels between its posts, how
## deep the barrier at the top end is; of what -> its dark, plain and lit colour.
const FRAME_FROM := 0.36
const FRAME_POSTS := 26.0
const FRAME_END := 9.0
const FRAME_TONES := {"metal": [Color(0.17, 0.19, 0.22), Color(0.33, 0.36, 0.41), Color(0.6, 0.65, 0.71)], "stone": [Color(0.3, 0.3, 0.32), Color(0.6, 0.6, 0.61), Color(0.84, 0.84, 0.83)],
	"rubble": [Color(0.17, 0.12, 0.1), Color(0.33, 0.25, 0.2), Color(0.5, 0.4, 0.32)], "wood": [Color(0.24, 0.15, 0.09), Color(0.43, 0.29, 0.18), Color(0.64, 0.46, 0.29)], "log": [Color(0.18, 0.12, 0.08), Color(0.34, 0.23, 0.15), Color(0.54, 0.39, 0.26)]}


## The steps of every staircase on both levels: each its own height, lighter the higher it is,
## with a bright front edge and the shadow of the next one behind; on the upper floor a hole
## going down into the dark, with the floor's shadow along its sides.
func _prepare_steps() -> void:
	_step_draws.clear()
	for stairs: Dictionary in MapGenerator.staircases:
		var shape: Dictionary = stairs["shape"]
		var texture := _made_of(shape["cells"][0], SpriteBank.fill(WallKind.STAIRS), "fills/stairs_%s.png")
		for on_b: bool in [false, true]:
			var offset := Vector2(stairs["offset"]) * Rules.CELL_SIZE if on_b else Vector2.ZERO
			var lower: bool = stairs["up"] != on_b
			var framed: bool = lower and shape.get("open", false)
			var whole := Vector2i(_step_draws.size(), _step_draws.size() + stairs["steps"].size() + int(framed))
			for step: Dictionary in stairs["steps"]:
				var high := StairShapes.height_of(step, stairs["up"])
				_draw_step(step, offset, lower, high, stairs["up"], texture)
				if lower and high * 4.0 >= 1.0:
					for i in _sight.squares_under([[Transform2D(0.0, offset) * (step["outline"] as PackedVector2Array)]]):
						_cell_draw(i, [3, mini(floori(high * 4.0), 3), _step_draws.size() - 1, whole])
			if framed:
				_step_draws.append(_fallen_ceiling(stairs, offset) if shape.get("material", "") == "rubble" else _stair_frame(stairs, offset))
			if not lower:
				for side: Array in stairs["edges"]["sides"]:
					var high: float = (side[2] + side[3]) / 2.0
					var deep: float = 1.0 - high if stairs["up"] else high
					var into: Vector2 = -side[4] * minf(2.0 + deep * 9.0, 7.0)
					_step_draws.append([[PackedVector2Array([side[0] + offset, side[1] + offset, side[1] + into + offset, side[0] + into + offset]),
						PackedVector2Array(), null, Color(0.0, 0.0, 0.0, 0.4)]])


## Round the higher part of stairs without railings, seen from below: a parapet along their sides
## that grows with them, with posts, and a barrier across their top end. Only drawn: they are too
## high there to get on or off anyway (see StairShapes).
func _stair_frame(stairs: Dictionary, offset: Vector2) -> Array:
	var up: bool = stairs["up"]
	var made_of: String = _stairs_made_of.get(MapGenerator.index(stairs["shape"]["cells"][0].x, stairs["shape"]["cells"][0].y), "stone")
	var tones: Array = FRAME_TONES.get(made_of, FRAME_TONES["stone"])
	var under: Array = []
	var tops: Array = []
	var posts: Array = []
	var end: Array = stairs["edges"]["end_b" if up else "end_a"]
	for side: Array in stairs["edges"]["sides"]:
		var high: float = (side[2] + side[3]) / 2.0 if up else 1.0 - (side[2] + side[3]) / 2.0
		if high < FRAME_FROM:
			continue
		var wide := lerpf(3.0, 6.0, inverse_lerp(FRAME_FROM, 1.0, high))
		_bar(under, tops, side[0] + offset, side[1] + offset, side[4], wide, tones)
		var middle: Vector2 = (side[0] + side[1]) / 2.0 + offset - side[4] * wide / 2.0
		if posts.all(func(other: Vector2) -> bool: return other.distance_to(middle) > FRAME_POSTS):
			posts.append(middle)
	var a: Vector2 = end[0] + offset
	var b: Vector2 = end[1] + offset
	var last: PackedVector2Array = stairs["steps"][-1 if up else 0]["outline"]
	var inside := Vector2.ZERO
	for point in last:
		inside += (point + offset) / last.size()
	var out := (b - a).orthogonal().normalized()
	if out.dot(a - inside) < 0.0:
		out = -out
	_bar(under, tops, a, b, out, FRAME_END, tones)
	var along := (b - a).normalized()
	var long := a.distance_to(b)
	if made_of == "metal" or made_of == "stone" and MapGenerator.building == "warehouse": # yellow and black across it
		var k := 4.0
		while k + 9.0 < long - 4.0:
			tops.append([PackedVector2Array([a + along * k - out * 2.0, a + along * (k + 5.0) - out * 2.0, a + along * (k + 9.0) - out * (FRAME_END - 2.0), a + along * (k + 4.0) - out * (FRAME_END - 2.0)]),
				PackedVector2Array(), null, Color(0.78, 0.6, 0.14)])
			k += 11.0
	else: # the joints of its blocks or planks
		var joints := maxi(roundi(long / 20.0), 1)
		for k in range(1, joints):
			var at := a + along * long * k / joints
			tops.append([PackedVector2Array([at, at + along, at + along - out * FRAME_END, at - out * FRAME_END]), PackedVector2Array(), null, tones[0]])
	for corner: Vector2 in [a + along * 4.0 - out * 4.0, b - along * 4.0 - out * 4.0]:
		posts = posts.filter(func(other: Vector2) -> bool: return other.distance_to(corner) > FRAME_POSTS * 0.6)
		posts.append(corner)
	for at: Vector2 in posts:
		var big := 5.0 if at in posts.slice(-2) else 4.0
		tops.append([_square(at, big), PackedVector2Array(), null, MapWalls.OUTLINE])
		tops.append([_square(at, big - 1.0), PackedVector2Array(), null, tones[1]])
		tops.append([_square(at - Vector2.ONE * 0.5, big - 2.5), PackedVector2Array(), null, tones[2]])
	return under + tops


## What lies on and beside the steps of a ceiling that came down (material "rubble"), seen from below:
## slabs, bricks and boards, the more the higher.
func _fallen_ceiling(stairs: Dictionary, offset: Vector2) -> Array:
	const PIECES := [Color(0.47, 0.42, 0.35), Color(0.42, 0.24, 0.18), Color(0.36, 0.25, 0.17), Color(0.56, 0.51, 0.44)]
	var draws: Array = []
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(stairs["shape"]["cells"][0])
	for side: Array in stairs["edges"]["sides"]:
		var high: float = (side[2] + side[3]) / 2.0 if stairs["up"] else 1.0 - (side[2] + side[3]) / 2.0
		for k in 5:
			var big := luck.randf_range(2.5, 4.5 + 4.0 * high)
			# (most along the edge, some across the steps)
			var at: Vector2 = (side[0] as Vector2).lerp(side[1], luck.randf()) + offset + side[4] * (luck.randf_range(-3.0, 5.0) if k < 3 else luck.randf_range(-30.0, -6.0))
			var turn := luck.randf() * PI
			var long := big * luck.randf_range(1.0, 2.2)
			var color: Color = PIECES[luck.randi() % PIECES.size()].lightened(high * 0.12)
			for part: Array in [[Vector2(1.5, 2.0), 1.0, Color(0.0, 0.0, 0.0, 0.45)], [Vector2.ZERO, 1.0, MapWalls.OUTLINE], [Vector2.ZERO, 0.0, color], [Vector2(-0.6, -0.8), -1.6, color.lightened(0.16)]]:
				var half := Vector2(long + part[1], big * 0.7 + part[1]).max(Vector2.ONE * 0.6)
				var corners := PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x * 0.8, -half.y), Vector2(half.x, half.y * 0.7), Vector2(-half.x * 0.7, half.y)])
				draws.append([Transform2D(turn, at + part[0]) * corners, PackedVector2Array(), null, part[2]])
	return draws


## A bar along the edge from `a` to `b`, `wide` pixels toward the steps (`out` is away from them).
static func _bar(under: Array, tops: Array, a: Vector2, b: Vector2, out: Vector2, wide: float, tones: Array) -> void:
	for part: Array in [[under, 1.5, -wide - 1.5, MapWalls.OUTLINE], [tops, 0.0, -wide, tones[1]], [tops, 0.0, -1.5, tones[2]], [tops, 1.5 - wide, -wide, tones[0]]]:
		part[0].append([PackedVector2Array([a + out * part[1], b + out * part[1], b + out * part[2], a + out * part[2]]), PackedVector2Array(), null, part[3]])


static func _square(at: Vector2, half: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(-half, -half), at + Vector2(half, -half), at + Vector2(half, half), at + Vector2(-half, half)])


func _draw_step(step: Dictionary, offset: Vector2, lower: bool, high: float, up: bool, texture: Texture2D) -> void:
	var outline: PackedVector2Array = Transform2D(0.0, offset) * (step["outline"] as PackedVector2Array)
	var light := STEP_LIGHT + STEP_CLIMB * high if lower else lerpf(STEP_DEEP, 1.0, high * high)
	var way: Vector2 = step["way"]
	var turned := Transform2D(way.angle() + PI / 2.0, Vector2.ZERO).affine_inverse().scaled(Vector2.ONE / Rules.CELL_SIZE)
	var draws: Array = [[outline, turned * outline, texture, Color(light, light, light)]]
	var last := outline.size() - 1
	# The edge on the lower side of the step is its front, the next step rises behind the other.
	var front := [outline[0], outline[1]] if up else [outline[last], outline[last - 1]]
	var back := [outline[last], outline[last - 1]] if up else [outline[0], outline[1]]
	draws.append([_strip(front, back, 0.0, 2.0), PackedVector2Array(), null, Color(1.0, 1.0, 1.0, 0.46 * minf(light, 1.0))])
	draws.append([_strip(back, front, 0.0, 2.0), PackedVector2Array(), null, Color(0.0, 0.0, 0.0, 0.36)])
	_step_draws.append(draws)


## The strip along edge `edge` of a step, from `from` to `to` pixels toward its `other` edge.
static func _strip(edge: Array, other: Array, from: float, to: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for pair: Array in [[0, from], [1, from], [1, to], [0, to]]:
		var start: Vector2 = edge[pair[0]]
		var long: float = start.distance_to(other[pair[0]])
		points.append(start.lerp(other[pair[0]], minf(pair[1] / maxf(long, 0.01), 0.45)))
	return points


## What each staircase is made of: as its map type said (shape "material"), else as suits the
## place: metal in halls and laboratories and for fire escapes, stone in a public building or
## out in the open, dark wood in a log house, wood in any other house.
func _prepare_stairs_materials() -> void:
	_stairs_made_of.clear()
	for stairs: Dictionary in MapGenerator.staircases:
		var shape: Dictionary = stairs["shape"]
		var made_of: String = shape.get("material", "")
		if made_of == "":
			if shape.has("deck") or MapGenerator.building in ["warehouse", "garage", "laboratory", "prison"]:
				made_of = "metal"
			elif MapGenerator.building != "":
				made_of = "stone"
			elif shape["rails"].any(_beside.bind(WallKind.LOG_WALL)):
				made_of = "log"
			elif not stairs["up"] and not shape["rails"].any(_beside.bind(WallKind.BRICK)): # (a hatch in the open)
				made_of = "stone"
			else:
				made_of = "wood"
		for offset: Vector2i in [Vector2i.ZERO, stairs["offset"]]:
			for cell: Vector2i in shape["cells"] + shape["rails"]:
				_stairs_made_of[MapGenerator.index(cell.x + offset.x, cell.y + offset.y)] = made_of


## True if `cell` or one next to it is of `kind`.
func _beside(cell: Vector2i, kind: int) -> bool:
	return kind_at(cell) == kind or MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return kind_at(cell + way) == kind)


## The picture `path` for what the staircase at `cell` is made of, `otherwise` if there is none.
func _made_of(cell: Vector2i, otherwise: Texture2D, path: String) -> Texture2D:
	var made_of: String = _stairs_made_of.get(MapGenerator.index(cell.x, cell.y), "")
	return SpriteBank.texture(path % made_of) if made_of != "" else otherwise


## The painted outside of a house's wall (MapGenerator.coats): [polygon, colour], or [].
func _coat(segment: Dictionary) -> Array:
	if segment["kind"] != WallKind.BRICK or segment["cells"].is_empty():
		return []
	var cell: Vector2i = segment["cells"][segment["cells"].size() / 2]
	for coat: Array in MapGenerator.coats:
		if not coat[0].has_point(cell):
			continue
		var normal := Vector2(-segment["dir"].y, segment["dir"].x)
		var step := Vector2i(normal.round())
		if is_indoor(cell + step) == is_indoor(cell - step): # (a wall inside, or one with no inside)
			return []
		if is_indoor(cell + step):
			normal = -normal
		return [MapWalls.clip(MapWalls.polygon(segment, 0.0, true), segment["a"] + normal * (segment["thickness"] / 2.0 - 6.0), normal), coat[1]]
	return []


## The walls as lines (MapWalls), how they are drawn, and the part of each
## over each of its cells (for drawing the seen tops above the fog).
func _prepare_walls() -> void:
	_prepare_stairs_materials()
	_walls = MapWalls.from_grid(self, _objects.map(func(piece: Dictionary) -> PackedVector2Array:
		return MapWalls.body_of(piece["position"], piece["rotation"], piece["half"])))
	_wall_of.clear()
	_wall_draws.clear()
	soft = SoftWalls.new()
	_screens.assign(range(_objects.size()).filter(_is_screen))
	SoftWalls.scraps_texture(0) # (made while the map loads, not at the first hedge one meets)
	for k in _walls.size():
		var segment: Dictionary = _walls[k]
		var texture := SpriteBank.fill_of(segment)
		if segment["kind"] == WallKind.RAILING and not segment["cells"].is_empty():
			texture = _made_of(segment["cells"][0], texture, "fills/railing_%s.png")
		segment["fill"] = texture
		var strip := MapWalls.polygon(segment, 0.0, true)
		if WallKind.is_soft(segment["kind"]) and not segment.has("outline"):
			var tufts := SoftWalls.drawings(segment)
			_wall_draws.append(SoftWalls.line_drawing(segment))
			_wall_draws.append_array(tufts)
			soft.add(segment, tufts, _tall(segment))
		elif segment.has("blocks"): # (drawn as tiles, see _prepare_sprites())
			if WallKind.is_soft(segment["kind"]):
				soft.add(segment, [], _tall(segment))
		else:
			_wall_draws.append([MapWalls.polygon(segment, 1.0, true), strip, MapWalls.uvs(segment, strip), texture, Color.WHITE])
			if texture and texture == SpriteBank.texture("fills/wire.png"): # (one sees the ground between the wires)
				_wall_draws[-1].append(Color.TRANSPARENT)
			elif texture and not segment.has("outline"):
				var band := WallHeights.band(segment, _tall(segment))
				segment["band"] = band
				_wall_draws.append([band[0], band[0], MapWalls.uvs(segment, band[0]), texture, band[1]])
				var coat := _coat(segment)
				if not coat.is_empty():
					segment["coat"] = coat
					_wall_draws.append([coat[0], coat[0], MapWalls.uvs(segment, coat[0]), SpriteBank.texture("fills/siding.png"), coat[1]])
			if WallKind.is_soft(segment["kind"]):
				soft.add(segment, [], _tall(segment))
		for cell: Vector2i in segment["cells"]:
			var i := MapGenerator.index(cell.x, cell.y)
			if not _wall_of.has(i):
				_wall_of[i] = []
			_wall_of[i].append(k)


## The pieces on the map (generators, lockers, windows, cars, trees ...) and their boxes.
func _prepare_objects() -> void:
	_object_boxes.clear()
	_object_first.clear()
	_objects = MapPieces.from_grid(self)
	openings = []
	for piece: Dictionary in MapGenerator.free_pieces:
		if piece["kind"] in [WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.PALLET]:
			openings.append({"key": Vector2i((piece["position"] / Rules.CELL_SIZE).floor()), "center": piece["position"],
				"across": MapPieces.front(piece), "half": piece["half"].x, "kind": piece["kind"]})
	for k in _objects.size():
		var piece: Dictionary = _objects[k]
		_object_boxes[k] = MapPieces.boxes(piece)
		for cell: Vector2i in piece["on"]:
			_object_first[MapGenerator.index(cell.x, cell.y)] = k


## Which way a car faces (its sprite and hitbox): along its long side, alternating.
static func car_facing(rect: Rect2i) -> Vector2i:
	if rect.size.y >= rect.size.x:
		return Vector2i.DOWN if (rect.position.x / 3) % 2 == 0 else Vector2i.UP
	return Vector2i.RIGHT if (rect.position.y / 3) % 2 == 0 else Vector2i.LEFT


## Which sides a cell joins: N 1, E 2, S 4, W 8. Walls join any wall; terrain
## (water, rocks, bushes ...) only its own kind.
func _join_mask(cell: Vector2i, kind: int) -> int:
	var line := not WallKind.is_passable(kind) and WallKind.height(kind) >= 1 and kind not in [WallKind.WATER,
		WallKind.SHED, WallKind.FURNITURE, WallKind.ROCK, WallKind.LOW_ROCK, WallKind.LOG_PILE, WallKind.THICKET] \
		or WallKind.is_soft(kind) and kind not in [WallKind.BUSH, WallKind.THICKET]
	var mask := 0
	var rail_line: Array[Vector2i] = []
	if kind == WallKind.RAILING:
		rail_line = _rail_line(cell)
	for k in 4:
		var step: Vector2i = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][k]
		var other: Vector2i = cell + step
		var next := kind_at(other) if MapGenerator.is_inside(other) else WallKind.BORDER
		if kind == WallKind.RAILING: # railing, and a wall where its own line runs into one
			if next == WallKind.RAILING or (step in rail_line and is_wall_for_rail(other)):
				mask |= 1 << k
			continue
		# Walls don't reach out to the objects by them (a locker, a hook, a car ...)
		# or to a railing.
		var joins := next == kind if not line else (next not in NOT_JOINING
			and next not in OBJECT_KINDS and next != WallKind.RAILING and not is_diagonal(other)
			and (not WallKind.is_passable(next) or WallKind.is_soft(next)))
		if joins:
			mask |= 1 << k
	return mask


## The directions a railing cell's line runs: along the stairs beside it, and on
## through the railing cells it joins (so at its ends it meets the wall there).
func _rail_line(cell: Vector2i) -> Array[Vector2i]:
	var line: Array[Vector2i] = []
	for step: Vector2i in MapCanvas.DIRECTIONS:
		var next := kind_at(cell + step)
		if next == WallKind.STAIRS:
			line.append_array([Vector2i(step.y, step.x), Vector2i(-step.y, -step.x)])
		elif next == WallKind.RAILING:
			line.append_array([step, -step])
	return line


## The sides of the hook at `cell` a mouse can be hung on (the cat stands there):
## all four of the basement's hook; else away from a wall it stands against, or
## two opposite sides if it stands free (the axis picked from the cell, so every
## peer gets the same). Only sides with open ground count.
func hook_sides(cell: Vector2i) -> Array[Vector2i]:
	var sides: Array[Vector2i] = []
	var candidates: Array[Vector2i] = []
	if kind_at(cell) == WallKind.HOOK_QUAD:
		candidates.assign(MapCanvas.DIRECTIONS)
	else:
		for direction in MapCanvas.DIRECTIONS:
			if not is_open_floor(cell + direction) and is_open_floor(cell - direction):
				candidates = [-direction]
				break
		if candidates.is_empty() and (cell.x + cell.y) % 2 == 0:
			candidates = [Vector2i.LEFT, Vector2i.RIGHT]
		elif candidates.is_empty():
			candidates = [Vector2i.UP, Vector2i.DOWN]
	for side in candidates:
		if is_open_floor(cell + side):
			sides.append(side)
	return sides


## The sides of `rect` (cells) one can stand at to use it: every cell along the
## side is open floor (not a wall, a hedge, open air or outside the map).
func open_sides(rect: Rect2i) -> Array:
	var sides: Array = []
	for side in MapCanvas.DIRECTIONS:
		var ok := true
		var length := rect.size.x if side.y != 0 else rect.size.y
		for k in length:
			var cell := Vector2i(rect.position.x + k, rect.end.y if side == Vector2i.DOWN else rect.position.y - 1) \
				if side.y != 0 else Vector2i(rect.end.x if side == Vector2i.RIGHT else rect.position.x - 1, rect.position.y + k)
			if not is_open_floor(cell):
				ok = false
		if ok:
			sides.append(side)
	return sides


## What is on the ground below the side of a hook (tools/hook_sprites.py): pools, smears, old dirt.
const HOOK_GROUND := ["hook_ground", "hook_ground_2", "hook_ground_3", "hook_ground_4", "hook_ground_5", "hook_ground_6", "hook_ground_7"]


## The signs on the ground of where things are used from (see _decal_draws).
func _prepare_decals() -> void:
	_decal_draws.clear()
	var pools: Array = HOOK_GROUND.map(func(name: String) -> Texture2D: return SpriteBank.texture("decals/%s.png" % name))
	var size := float(Rules.CELL_SIZE)
	if pools[0] == null:
		return
	var next := MapGenerator.width + MapGenerator.free_pieces.size()
	for piece: Dictionary in _objects:
		var rect: Rect2i = piece["cells"]
		var center: Vector2 = piece["position"]
		var facing: Vector2i = piece["facing"]
		match piece["kind"]:
			WallKind.HOOK, WallKind.HOOK_QUAD:
				for side: Vector2i in MapPieces.sides(self, piece): # (blood only where a mouse can be hung, another kind at each)
					next += 1 + hash(rect.position) % 3
					var blood: Texture2D = pools[next % pools.size()]
					var pool := Vector2(blood.get_size())
					_decal_draws.append([blood, Rect2(-pool / 2.0, pool), Rect2(Vector2.ZERO, pool), center,
						piece["turn"] + MapPieces.FACING_ROTATION[side]])
			WallKind.LOCKER, WallKind.CHEST: # one patch in front, as wide as it is
				var cells: int = 1 if piece["kind"] == WallKind.CHEST or piece["sprite"] == "locker_single" else 2
				_add_worn(center, facing, piece["reach"], cells, piece["turn"])
			WallKind.WINDOW, WallKind.FENCE_VAULT: # both sides of the opening
				for side in [facing, -facing]:
					_add_worn(center, side, Rules.CELL_SIZE / 2.0, 2 if piece["half"].x > 8.0 else 1, piece["turn"])
			WallKind.GENERATOR, WallKind.GATE_SWITCH:
				var half: Vector2 = piece["half"]
				if facing.x != 0:
					half = Vector2(half.y, half.x)
				for side: Vector2i in MapPieces.sides(self, piece):
					_add_worn(center, side, half.x if side.x != 0 else half.y,
						2 if piece["kind"] == WallKind.GENERATOR else 1, piece["turn"])
	for opening: Dictionary in openings: # a pallet gap at any angle: debris along it, worn ground beside it
		var debris := SpriteBank.texture("decals/pallet_debris_h.png")
		if opening["kind"] != WallKind.PALLET or debris == null:
			continue
		var turn: float = Vector2.DOWN.angle_to(opening["across"])
		var area := Vector2(debris.get_size())
		_decal_draws.append([debris, Rect2(-area / 2.0, area), Rect2(Vector2.ZERO, area), opening["center"], turn])
		for side in [Vector2i.DOWN, Vector2i.UP]:
			_add_worn(opening["center"], side, size / 2.0, 1, turn)
	for y in MapGenerator.height:
		LoadTick.tick()
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var kind := kind_at(cell)
			var across := Vector2i.ZERO
			if MapGenerator.free_piece_cells.has(cell):
				continue
			if WallKind.is_vault(kind) and is_diagonal(cell):
				across = vault_axis(cell) # (a straight one is a piece, above)
			elif kind == WallKind.PALLET: # the middle of a gap: debris along it, worn ground on both sides
				if kind_at(cell + Vector2i.RIGHT) == WallKind.PALLET and kind_at(cell + Vector2i.LEFT) == WallKind.PALLET:
					across = Vector2i.DOWN
				elif kind_at(cell + Vector2i.DOWN) == WallKind.PALLET and kind_at(cell + Vector2i.UP) == WallKind.PALLET:
					across = Vector2i.RIGHT
				var debris := SpriteBank.texture("decals/pallet_debris_%s.png" % ("h" if across == Vector2i.DOWN else "v"))
				if across != Vector2i.ZERO and debris:
					var debris_size := Vector2(debris.get_size())
					_decal_draws.append([debris, Rect2((Vector2(cell) + Vector2(0.5, 0.5)) * size - debris_size / 2.0,
						debris_size), Rect2(Vector2.ZERO, debris_size)])
			if across != Vector2i.ZERO:
				for side in [across, -across]:
					if is_open_floor(cell + side):
						_add_worn((Vector2(cell) + Vector2(0.5, 0.5)) * size, side, size / 2.0, 1)


## Worn ground just off side `side` of a thing whose body reaches `reach` pixels
## from `center` that way; one patch, as long as `cells` cells.
## `turn`: turned that far around `center` (a piece placed at an angle).
func _add_worn(center: Vector2, side: Vector2i, reach: float, cells: int, turn := 0.0) -> void:
	var wide := cells >= 2
	var texture := SpriteBank.texture("decals/worn_wide_%s.png" % ("h" if side.y != 0 else "v")) if wide \
		else SpriteBank.texture("decals/worn_spot.png")
	if texture == null:
		return
	var at := center + Vector2(side) * (reach + 5.0)
	var size := Vector2(texture.get_size()) if wide else Vector2(16, 16)
	var region := Rect2(Vector2.ZERO, size) if wide else Rect2((0 if side.y != 0 else 1) * 16, 0, 16, 16)
	_decal_draws.append([texture, Rect2(at - size / 2.0, size), region] if turn == 0.0
		else [texture, Rect2(at - center - size / 2.0, size), region, center, turn])


## Draws the object at `cell` with sprite `sprite` instead of its own ("" for its
## own): an opened chest, a running generator. Its hitbox stays.
func set_object_sprite(cell: Vector2i, sprite: String) -> void:
	var piece := piece_at(cell)
	if piece.is_empty():
		return
	var drawn: String = sprite if sprite != "" else piece["base_sprite"]
	if piece["sprite"] != drawn:
		piece["sprite"] = drawn
		drawn_version += 1
		var layer: Node2D = _piece_layers.get(_chunk_of(piece["position"]))
		if layer:
			layer.queue_redraw()


## The way the object at `cell` faces (MatchObjects asks for generators, chests,
## lockers ...); DOWN if there is none.
func object_facing(cell: Vector2i) -> Vector2i:
	var piece := piece_at(cell)
	return piece["facing"] if not piece.is_empty() else Vector2i.DOWN


## The map is drawn by child nodes: per layer (floors, signs on the ground, tiles,
## the walls' outlines, the walls, things at an angle, pieces) one for each CHUNK of
## the map, so what is off the screen costs nothing, and the many polygons of a
## chunk go as a few triangle arrays (DrawBatch).
func _make_layers() -> void:
	for node in _layers:
		node.queue_free()
	_layers.clear()
	_piece_layers.clear()
	drawn_version += 1
	var floor_texture := SpriteBank.texture("ground/wood_floor.png")
	var border := SpriteBank.fill(WallKind.BORDER)
	# What lies on water, or over its edge: a jetty, boats, lilies.
	var afloat := MapGenerator.flats.filter(func(flat: Dictionary) -> bool:
		return flat["look"] == "jetty" or kind_at(Vector2i((flat["at"] / Rules.CELL_SIZE).floor())) == WallKind.WATER)
	var sills := Thresholds.find(self)
	var draw_floors := func(node: Node2D, inside: bool) -> void:
		for item: Dictionary in MapGenerator.floors:
			if item.has("inside") == inside and item["kind"] != "trail": # (see MapGround)
				var texture := SpriteBank.texture("ground/%s.png" % item["kind"])
				var rect := Rect2(Vector2(item["rect"].position) * Rules.CELL_SIZE, Vector2(item["rect"].size) * Rules.CELL_SIZE)
				node.draw_texture_rect_region(texture, rect, rect)
	_add_layer(func(node: Node2D) -> void:
		draw_floors.call(node, false)
		for item: Array in _draw_list:
			if item[1] == -1 and MapGenerator.building != "":
				continue # (the floors above)
			if item[1] == -1 and floor_texture:
				node.draw_texture_rect_region(floor_texture, item[0], item[0])
			elif item[1] == WallKind.BORDER and border and item[0] is Rect2:
				node.draw_texture_rect_region(border, item[0], item[0])
		draw_floors.call(node, true)
		for part: Array in sills: # [rect, colour] or [rect, colour, floor picture]
			if part.size() > 2:
				node.draw_texture_rect_region(part[2], part[0], part[0])
			else:
				node.draw_rect(part[0], part[1])
		for flat: Dictionary in MapGenerator.flats:
			if flat not in afloat:
				SpriteBank.draw_thing(node, flat["look"], flat["at"], flat["turn"])
		for mark: Array in MapGenerator.floor_marks:
			node.draw_rect(mark[0], mark[1]))
	var cover := _in_chunks(GroundCover.find(self), func(item: Array) -> Vector2: return item[0].position)
	var cover_sheet := SpriteBank.texture("ground/cover.png")
	for chunk: Vector2i in cover:
		_add_layer(func(node: Node2D) -> void:
			for item: Array in cover[chunk]:
				node.draw_texture_rect_region(cover_sheet, item[0], item[1], item[2]))
	var decals := _in_chunks(_decal_draws, func(item: Array) -> Vector2: return item[3] if item.size() > 3 else item[1].position)
	for chunk: Vector2i in decals:
		_add_layer(_draw_decals.bind(decals[chunk]))
	_make_beds()
	if not hills.is_empty():
		_add_layer(func(node: Node2D) -> void:
			for hill: Array in hills:
				MapHill.draw_shadow(node, _objects[hill[3]]))
	var shadows := _shadows()
	_add_layer(func(node: Node2D) -> void:
		node.draw_texture_rect(shadows, Rect2(Vector2.ZERO, shadows.get_size() * WallHeights.GRAIN), false))
	if not hills.is_empty(): # (before the tiles and the walls: a bush or a rock may be on top)
		_add_layer(func(node: Node2D) -> void:
			for hill: Array in hills:
				_draw_object_on(node, _objects[hill[3]]))
	if not _step_draws.is_empty():
		var steps := DrawBatch.new()
		var edges := DrawBatch.new() # (over every step's picture, whichever of them came first)
		for draws: Array in _step_draws:
			for item: Array in draws:
				(steps if item[2] else edges).add(item[0], item[1], item[2], item[3])
		_add_layer(func(node: Node2D) -> void:
			steps.draw(node)
			edges.draw(node))
	var water := SpriteBank.tiles(WallKind.WATER)
	var tiles := _in_chunks(_tile_draws.filter(func(item: Array) -> bool: return item[1] != water), func(item: Array) -> Vector2: return item[0].position)
	for chunk: Vector2i in tiles:
		_add_layer(func(node: Node2D) -> void:
			for item: Array in tiles[chunk]:
				node.draw_texture_rect_region(item[1], item[0], item[2], item[3]))
	_add_edge()
	var wet := _tile_draws.filter(func(item: Array) -> bool: return item[1] == water)
	if not wet.is_empty():
		var lake := MapWater.new()
		add_child(lake)
		_layers.append(lake)
		lake.setup(self, wet)
	if not afloat.is_empty():
		_add_layer(func(node: Node2D) -> void:
			for flat: Dictionary in afloat:
				SpriteBank.draw_thing(node, flat["look"], flat["at"], flat["turn"]))
	var walls := _in_chunks(_wall_draws, func(item: Array) -> Vector2: return item[0][0])
	for outlines in [true, false]: # outlines first: they show only around all the walls together
		for chunk: Vector2i in walls:
			var batch := DrawBatch.new()
			for item: Array in walls[chunk]:
				if outlines:
					batch.add(item[0], PackedVector2Array(), null, item[5] if item.size() > 5 else MapWalls.OUTLINE)
				elif item[3]:
					batch.add(item[1], item[2], item[3], item[4])
			_add_layer(func(node: Node2D) -> void: batch.draw(node)) # (a lambda keeps the batch, its method alone does not)
	var turned := _in_chunks(_diagonal_draws, func(item: Array) -> Vector2: return item[0][0])
	for chunk: Vector2i in turned:
		var batch := DrawBatch.new()
		for item: Array in turned[chunk]:
			batch.add(item[0], item[1], item[2], item[3] if item.size() > 3 else Color.WHITE)
		_add_layer(func(node: Node2D) -> void: batch.draw(node)) # (a lambda keeps the batch, its method alone does not)
	var pieces := _in_chunks(_objects.filter(func(piece: Dictionary) -> bool: return piece["kind"] != WallKind.HILL or not piece["free"]), func(piece: Dictionary) -> Vector2: return piece["position"])
	for chunk: Vector2i in pieces:
		_piece_layers[chunk] = _add_layer(func(node: Node2D) -> void:
			for piece: Dictionary in pieces[chunk]:
				_draw_object_on(node, piece))


## The flower beds, and the layer that shows where one was walked on.
func _make_beds() -> void:
	_beds.clear()
	_trampled.clear()
	for flat: Dictionary in MapGenerator.flats:
		if not SpriteBank.thing(flat["look"]).has("tramples"):
			continue
		var half := Vector2(SpriteBank.thing_size(flat["look"])) * Rules.CELL_SIZE / 2.0
		for y in range(int(-half.y / Rules.CELL_SIZE * 2.0), int(half.y / Rules.CELL_SIZE * 2.0), 2):
			for x in range(int(-half.x / Rules.CELL_SIZE * 2.0), int(half.x / Rules.CELL_SIZE * 2.0), 2):
				var local := Vector2(x + 1, y + 1) * Rules.CELL_SIZE / 2.0
				_beds[Vector2i(((flat["at"] + local.rotated(flat["turn"])) / Rules.CELL_SIZE).floor())] = [flat, local]
	_trampled_layer = _add_layer(func(node: Node2D) -> void:
		for cell: Vector2i in _trampled:
			var flat: Dictionary = _beds[cell][0]
			var picture := SpriteBank.texture("things/%s_down.png" % flat["look"])
			var corner: Vector2 = _beds[cell][1] - Vector2.ONE * Rules.CELL_SIZE / 2.0
			node.draw_set_transform(flat["at"], flat["turn"])
			node.draw_texture_rect_region(picture, Rect2(corner, Vector2.ONE * Rules.CELL_SIZE),
				Rect2(corner + Vector2(picture.get_size()) / 2.0, Vector2.ONE * Rules.CELL_SIZE))
		node.draw_set_transform(Vector2.ZERO)) if not _beds.is_empty() else null


## Somebody walks over `cell`: flowers there are trampled down, and stay so (only for show, on
## each peer by what it sees). True if it was the first time.
func trample(cell: Vector2i) -> bool:
	if not _beds.has(cell) or _trampled.has(cell):
		return false
	_trampled[cell] = true
	_trampled_layer.queue_redraw()
	return true


## The shadows of the walls, the terrain and the things on the map, by their height.
func _shadows() -> Texture2D:
	var heights := WallHeights.new()
	for segment: Dictionary in _walls:
		if segment["kind"] != WallKind.WATER:
			for box: Array in MapWalls.boxes(segment):
				heights.add(box_polygon(box), _tall(segment))
	for k in _objects.size():
		if WallKind.blocks_sight(_objects[k]["kind"]) and _objects[k]["kind"] != WallKind.HILL: # (see MapHill.draw_shadow())
			for box: Array in _object_boxes[k]:
				heights.add(box_polygon(box), _object_height(k))
	for stairs: Dictionary in MapGenerator.staircases:
		var offset := Vector2.ZERO if stairs["up"] else Vector2(stairs["offset"]) * Rules.CELL_SIZE
		for band: Array in stairs["bands"]:
			heights.add(Transform2D(0.0, offset) * (band[0] as PackedVector2Array), band[1])
	var holes: Array[Rect2] = [] # (over open air there is nothing for a shadow to fall on)
	for i in grid.size():
		if WallKind.kind_of(grid[i]) == WallKind.AIR:
			holes.append(Rect2(Vector2(i % MapGenerator.width, i / MapGenerator.width) * Rules.CELL_SIZE,
				Vector2.ONE * Rules.CELL_SIZE))
	return heights.picture(Vector2(MapGenerator.width, MapGenerator.height) * Rules.CELL_SIZE, holes)


## The cliff around the map, over the ground and under the walls.
func _add_edge() -> void:
	var edge := MapEdge.new()
	add_child(edge)
	edge.setup(self)
	_layers.append(edge)


func _add_layer(drawn: Callable) -> Node2D:
	var node := Node2D.new()
	node.material = SoftWalls.material()
	node.draw.connect(func() -> void: drawn.call(node))
	add_child(node)
	_layers.append(node)
	return node


static func _chunk_of(point: Vector2) -> Vector2i:
	return Vector2i((point / (CHUNK * Rules.CELL_SIZE)).floor())


## `items` by the chunk of the map `place` (an item -> its point) puts them in.
static func _in_chunks(items: Array, place: Callable) -> Dictionary:
	var chunks := {}
	for item: Variant in items:
		var chunk := _chunk_of(place.call(item))
		if not chunks.has(chunk):
			chunks[chunk] = []
		chunks[chunk].append(item)
	return chunks


static func _draw_decals(node: Node2D, items: Array) -> void:
	for item: Array in items:
		if item.size() > 3:
			node.draw_set_transform(item[3], item[4])
			node.draw_texture_rect_region(item[0], item[1], item[2])
			node.draw_set_transform(Vector2.ZERO)
			continue
		node.draw_texture_rect_region(item[0], item[1], item[2])


## Draws piece `piece` (see _objects) on `canvas`, tinted by `modulate`.
func _draw_object_on(canvas: CanvasItem, piece: Dictionary, modulate := Color.WHITE) -> void:
	MapPieces.draw(canvas, piece, modulate)


## Draws the object at `cell` (if any) on `canvas`, tinted by `modulate`: for
## showing it where it is not seen (ObjectHighlights, Auras), `off` pixels off its place.
func draw_object_at(canvas: CanvasItem, cell: Vector2i, modulate := Color.WHITE, off := Vector2.ZERO) -> void:
	var piece := piece_at(cell)
	if off != Vector2.ZERO and not piece.is_empty():
		piece = piece.merged({"position": piece["position"] + off}, true)
	if not piece.is_empty():
		_draw_object_on(canvas, piece, modulate)
