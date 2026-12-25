extends SceneTree
## Turns an ASCII plan (rows as for MapCanvas.stamp()) into a map scene
## (MapScene, .tscn) to keep editing in the Godot editor:
##   godot --headless --path . --script tools/plan_to_scene.gd -- SCRIPT CONST OUT.tscn
##       [--upper=CONST] [--indoor=x,y,w,h] [--upper-indoor=x,y,w,h] [--stairs=upper|basement]
## SCRIPT is the script holding the plan constant CONST (e.g.
## res://scripts/map/themes/test_theme.gd GROUND). --upper adds the floor above
## (another constant of the same script) as a child scene. Walls become one
## MapWall per straight or diagonal run, pieces one MapPiece per cell (a generator
## per 2 x 2), '%' and '^' a MapMarker, terrain one MapArea per block, 'Z'/'z' a MapStairs.
## Characters beside MapCanvas.STAMP_KINDS: k hook, K four-sided hook, E exit gate,
## e its switch, O hatch, d diagonal brick wall, F diagonal wooden fence.

const EXTRA := {"k": WallKind.HOOK, "K": WallKind.HOOK_QUAD, "E": WallKind.GATE, "e": WallKind.GATE_SWITCH,
	"O": WallKind.HATCH, "d": WallKind.BRICK, "F": WallKind.WOOD_FENCE}
const DIAGONAL_CHARS := "dF"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var script: GDScript = load(args[0])
	var rows: Array = script.get_script_constant_map()[args[1]]
	var options := {}
	for arg in args.slice(3):
		options[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	var root := plan_scene(rows, args[1].to_lower(), _rect(options.get("indoor", "")), options.get("stairs", "upper"))
	if options.has("upper"):
		var upper := plan_scene(script.get_script_constant_map()[options["upper"]], "upper",
			_rect(options.get("upper-indoor", "")), "", false)
		upper.level = "upper"
		upper.visible = false # (shown in the editor by ticking it)
		root.add_child(upper)
		upper.owner = root
		_own(upper, root)
	var packed := PackedScene.new()
	packed.pack(root)
	var error := ResourceSaver.save(packed, args[2])
	print("%s: %s (%d nodes)" % [args[2], error_string(error), root.get_child_count()])
	root.free()
	quit()


static func _rect(text: String) -> Rect2i:
	if text == "":
		return Rect2i()
	var parts := text.split(",")
	return Rect2i(int(parts[0]), int(parts[1]), int(parts[2]), int(parts[3]))


static func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_own(child, root)


static func _kind_of(key: String) -> int:
	return EXTRA[key] if EXTRA.has(key) else MapCanvas.STAMP_KINDS.get(key, -1)


static func _name_of(kind: int) -> String:
	for name: String in MapScene.KINDS:
		if MapScene.KINDS[name] == kind:
			return name
	return ""


static func _center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE


## The scene of one plan (`stairs`: where its stairs lead; `with_stairs` false
## leaves them out, as on an upper floor, whose stairs come from below).
static func plan_scene(rows: Array, name: String, indoor: Rect2i, stairs: String, with_stairs := true) -> MapScene:
	var root := MapScene.new()
	root.name = name.capitalize().replace(" ", "")
	root.size_cells = Vector2i(rows[0].length(), rows.size())
	root.indoor = indoor
	var at := func(cell: Vector2i) -> String:
		return rows[cell.y][cell.x] if cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length() else " "
	var cells: Array[Vector2i] = []
	for y in rows.size():
		for x in rows[y].length():
			cells.append(Vector2i(x, y))
	# Terrain: runs along rows, joined into blocks down the rows.
	var open_blocks := {} # [kind, x, width] -> index in areas of the block open at its bottom
	var areas: Array = [] # [kind, Rect2i]
	for y in rows.size():
		var x := 0
		while x < rows[y].length():
			var key: String = rows[y][x]
			var kind := _kind_of(key)
			if kind not in [WallKind.WATER, WallKind.CAR, WallKind.SHED, WallKind.TREE, WallKind.FURNITURE,
					WallKind.ROCK, WallKind.LOW_ROCK, WallKind.LOG_PILE, WallKind.BUSH, WallKind.GATE]:
				x += 1
				continue
			var start := x
			while x < rows[y].length() and rows[y][x] == key:
				x += 1
			var id := [kind, start, x - start]
			var k: int = open_blocks.get(id, -1)
			if k >= 0 and (areas[k][1] as Rect2i).end.y == y:
				areas[k][1] = (areas[k][1] as Rect2i).grow_side(SIDE_BOTTOM, 1)
			else:
				areas.append([kind, Rect2i(start, y, x - start, 1)])
				open_blocks[id] = areas.size() - 1
	for entry: Array in areas:
		var rect: Rect2i = entry[1]
		var area := MapArea.new()
		area.kind = _name_of(entry[0])
		area.size = rect.size
		area.position = Vector2(rect.position) * Rules.CELL_SIZE
		_add(root, area)
	# Walls: one line per run, straight or diagonal; a cell in no run, a dot.
	var covered := {}
	for key: String in "#iWfphHCgdF":
		var kind := _kind_of(key)
		var steps: Array = [Vector2i(1, 1), Vector2i(1, -1)] if DIAGONAL_CHARS.contains(key) else [Vector2i.RIGHT, Vector2i.DOWN]
		for step: Vector2i in steps:
			for cell in cells:
				if at.call(cell) != key or at.call(cell - step) == key:
					continue
				var run: Array[Vector2i] = [cell]
				while at.call(run[-1] + step) == key:
					run.append(run[-1] + step)
				if run.size() >= 2:
					_add_wall(root, kind, [_center(run[0]), _center(run[-1])])
					for c in run:
						covered[c] = true
		for cell in cells:
			if at.call(cell) == key and not covered.has(cell):
				_add_wall(root, kind, [_center(cell)])
	# Things, one per cell (a generator per 2 x 2).
	var taken := {}
	for cell in cells:
		var key: String = at.call(cell)
		var kind := _kind_of(key)
		if taken.has(cell) or kind not in [WallKind.GENERATOR, WallKind.LOCKER, WallKind.CHEST, WallKind.HOOK,
				WallKind.HOOK_QUAD, WallKind.POLE, WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.PALLET,
				WallKind.GATE_SWITCH, WallKind.HATCH]:
			continue
		var piece := MapPiece.new()
		piece.kind = _name_of(kind)
		piece.position = _center(cell)
		if kind == WallKind.GENERATOR:
			piece.position = Vector2(cell + Vector2i.ONE) * Rules.CELL_SIZE
			for other: Vector2i in [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]:
				taken[other] = true
		_add(root, piece)
	# Places where generators (2 x 2) and hooks may spawn.
	for cell in cells:
		var key: String = at.call(cell)
		if key == "^" or key == "%" and at.call(cell + Vector2i.LEFT) != "%" and at.call(cell + Vector2i.UP) != "%":
			var marker := MapMarker.new()
			marker.kind = "hook" if key == "^" else "generator"
			marker.position = _center(cell) if key == "^" else Vector2(cell + Vector2i.ONE) * Rules.CELL_SIZE
			_add(root, marker)
	# The stairs: 'Z' its two bottom cells, 'z' the rest.
	var bottom: Array[Vector2i] = []
	var rest: Array[Vector2i] = []
	for cell in cells:
		if at.call(cell) == "Z":
			bottom.append(cell)
		elif at.call(cell) == "z":
			rest.append(cell)
	if with_stairs and bottom.size() == 2 and not rest.is_empty():
		var middle := Vector2.ZERO
		for cell in rest:
			middle += Vector2(cell)
		middle /= rest.size()
		var way := middle - (Vector2(bottom[0]) + Vector2(bottom[1])) / 2.0
		var up := Vector2(signf(way.x), 0) if absf(way.x) > absf(way.y) else Vector2(0, signf(way.y))
		var node := MapStairs.new()
		node.length = rest.size() / 2 + 1
		node.leads_to = stairs
		node.position = (_center(bottom[0]) + _center(bottom[1])) / 2.0
		node.rotation = Vector2.UP.angle_to(up)
		_add(root, node)
	_own(root, root)
	return root


## Adds `node` named after what it is ("BrickWall", "Generator2"), not "@Node2D@7".
static func _add(root: Node, node: Node) -> void:
	node.name = "Stairs" if node is MapStairs else String(node.kind).to_pascal_case()
	root.add_child(node, true)


static func _add_wall(root: Node, kind: int, points: Array) -> void:
	var wall := MapWall.new()
	wall.kind = _name_of(kind)
	wall.width = WallKind.thickness(wall.wall_kind())
	wall.points = PackedVector2Array(points)
	_add(root, wall)
