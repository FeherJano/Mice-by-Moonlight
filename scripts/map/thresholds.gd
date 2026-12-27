class_name Thresholds
extends RefCounted
## Doorways: a sill across each opening in a wall of a house, with a post at either end. The floors of the
## two rooms run up to it, so it is what parts them. Only drawn; found from the finished map: a few
## open cells in a line between two wall ends, under a roof.

const WALLS := [WallKind.INTERIOR, WallKind.BRICK, WallKind.LOG_WALL]
const OPEN := [WallKind.EMPTY, WallKind.PALLET, WallKind.PALLET_DOWN, WallKind.CURTAIN]
const WIDEST := 4 ## Cells: what is wider is no door (a garage's, a corridor).
const POST := 3.0 ## Pixels.
## [edge, sill, light of the sill, post, light of the post]
const WOOD := [Color(0.16, 0.1, 0.07), Color(0.37, 0.25, 0.16), Color(0.46, 0.32, 0.21), Color(0.5, 0.36, 0.24), Color(0.62, 0.47, 0.33)]
const LOG := [Color(0.12, 0.08, 0.05), Color(0.26, 0.17, 0.11), Color(0.33, 0.22, 0.14), Color(0.34, 0.22, 0.14), Color(0.45, 0.31, 0.2)]
const METAL := [Color(0.11, 0.12, 0.13), Color(0.3, 0.31, 0.33), Color(0.4, 0.42, 0.44), Color(0.36, 0.38, 0.4), Color(0.52, 0.54, 0.57)]


## [rect, colour] or [rect, colour, picture of a floor] each, in the order they are drawn.
static func find(world: WorldMap) -> Array:
	var found: Array = []
	for y in MapGenerator.height:
		LoadTick.tick()
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			if world.kind_at(cell) not in WALLS:
				continue
			for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var wide := _opening(world, cell, along)
				if wide > 0:
					_add(world, found, cell, along, wide)
	return found


## How many cells wide the doorway is that begins after the wall cell `post`; 0: none.
static func _opening(world: WorldMap, post: Vector2i, along: Vector2i) -> int:
	var across := Vector2i(along.y, along.x)
	var wide := 0
	while wide <= WIDEST:
		var cell := post + along * (wide + 1)
		if world.kind_at(cell) in WALLS:
			break
		if world.kind_at(cell) not in OPEN or not world.is_indoor(cell) or world.kind_at(cell + across) in WALLS or world.kind_at(cell - across) in WALLS:
			return 0
		wide += 1
	if wide < 2 or wide > WIDEST:
		return 0
	# (Between two walls that run on both ways it is a corridor.)
	return wide if [post, post + along * (wide + 1)].any(func(end: Vector2i) -> bool:
		return world.kind_at(end + across) not in WALLS and world.kind_at(end - across) not in WALLS) else 0


static func _add(world: WorldMap, found: Array, post: Vector2i, along: Vector2i, wide: int) -> void:
	var size := float(Rules.CELL_SIZE)
	var across := Vector2(along.y, along.x)
	var way := Vector2(along)
	var kind := world.kind_at(post)
	var tones: Array = LOG if kind == WallKind.LOG_WALL else METAL if MapGenerator.building not in ["", "apartments", "school"] else WOOD
	var from := Vector2(post + along) * size # the opening's first corner
	var deep := minf(WallKind.thickness(kind), size)
	var margin := (size - deep) / 2.0
	var length := wide * size
	for side: int in [-1, 1]: # the floors of the rooms on both sides, up to the sill
		if margin <= 0.0:
			break
		for k in wide:
			var beside := post + along * (k + 1) + Vector2i(across) * side
			var picture := MapGenerator.floor_at(beside)
			if picture in ["", "trail"]:
				if not world.is_indoor(beside):
					continue
				picture = "wood_floor"
			var corner := from + way * k * size + across * (0.0 if side < 0 else size - margin)
			found.append([Rect2(corner, way * size + across * margin), Color.WHITE, SpriteBank.texture("ground/%s.png" % picture)])
	var sill := from + across * margin
	found.append([Rect2(sill, way * length + across * deep), tones[0]])
	found.append([Rect2(sill + across, way * length + across * (deep - 2.0)), tones[1]])
	found.append([Rect2(sill + across, way * length + across), tones[2]])
	for k in range(1, wide): # (its boards)
		found.append([Rect2(sill + across + way * (k * size), way + across * (deep - 2.0)), tones[0]])
	for end: float in [0.0, length - POST]:
		found.append([Rect2(sill - across + way * end, way * POST + across * (deep + 2.0)), tones[0]])
		found.append([Rect2(sill + way * (end + (0.0 if end == 0.0 else 1.0)), way * (POST - 1.0) + across * deep), tones[3]])
		found.append([Rect2(sill + way * (end + (0.0 if end == 0.0 else 2.0)), way + across * deep), tones[4]])
