class_name MapEditor
extends Node2D
## The map editor's tools, in its own scene (scenes/map_editor.tscn, see
## map_editor_scene.gd): a palette of every wall kind and object, and tools of two
## sorts. Those that paint cells (brush, line, rectangle outline, filled rectangle;
## brush size, diagonal walls): the left mouse button paints, the right one erases.
## Those that place things freely, at any spot, facing one of the 8 compass
## directions (as everything on the maps does): a wall from here to there, terrain with its corners
## clicked one by one, an object, a staircase;
## "Select / move" drags them, Q / E turn, Delete or the right button takes away.
## Two more add an upper floor or a basement over or under a rectangle. Ctrl+Z
## undoes. Maps are saved in user://maps/ (MapFile). Its host (`game`) holds the
## map: map_data(), map_grid(), map_changed(), new_empty_map(), load_map().

signal said(text: String) ## Something for the panel's status line.

const SAVE_DIR := "user://maps"
enum Tool { BRUSH, LINE, RECT, FILL, SELECT, WALL, AREA, PLACE, STAIRS, UPPER, BASEMENT }
const TOOL_NAMES := ["Brush", "Line", "Rectangle", "Filled rectangle", "Select / move (free)", "Wall (free)",
	"Terrain (free)", "Object (free)", "Stairs (free)", "New upper floor", "New basement"]
const TOOL_HINTS := {
	Tool.SELECT: "Click a free thing, drag it. Q / E: turn, Delete: remove.",
	Tool.WALL: "Drag from end to end, in one of 8 directions.",
	Tool.AREA: "Click the corners, Enter or the first corner closes it.",
	Tool.PLACE: "Click to place. Q / E: turn. Windows and pallets settle into a free wall.",
	Tool.STAIRS: "Click where they start, under or over another level. Q / E: turn.",
	Tool.UPPER: "Drag the building's outline on the ground floor.",
	Tool.BASEMENT: "Drag the basement's outline on the ground floor.",
}
const AREA_KINDS := [WallKind.WATER, WallKind.SHED, WallKind.FURNITURE, WallKind.ROCK, WallKind.LOW_ROCK,
	WallKind.LOG_PILE, WallKind.BUSH, WallKind.THICKET]
const PLACE_KINDS := [WallKind.GENERATOR, WallKind.HOOK, WallKind.HOOK_QUAD, WallKind.LOCKER, WallKind.CHEST,
	WallKind.POLE, WallKind.CAR, WallKind.TREE, WallKind.HILL, WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.PALLET]
const OPENING_KINDS := [WallKind.WINDOW, WallKind.FENCE_VAULT, WallKind.PALLET]
const CAR_SIZE := Vector2i(3, 6)
const MIN_LEVEL := Vector2i(8, 8)
const UNDO_STEPS := 40
const EIGHTH := PI / 4.0 ## Everything faces a multiple of this.
## Palette entries that are not wall kinds.
const INDOOR_FLOOR := -2
const OUTDOOR_FLOOR := -3
const PREVIEW_COLOR := Color(1.0, 1.0, 1.0, 0.35)
const SELECT_COLOR := Color(1.0, 0.85, 0.2)

## The scene holding the map (map_editor_scene.gd).
var game: Node
## Always open (its own scene).
var standalone := true
var world: WorldMap

var paint := WallKind.BRICK ## What the left button puts down (a kind, or INDOOR_FLOOR / OUTDOOR_FLOOR).
var tool := Tool.BRUSH:
	set(value):
		tool = value
		corners.clear()
		selected = {}
		said.emit(TOOL_HINTS.get(value, ""))
var brush := 1
var diagonal := false
var angle := 0.0 ## How the next object or staircase is turned (radians).
var stairs_length := 6
var corners := PackedVector2Array() ## Of the terrain being drawn.
var selected := {} ## The free thing picked: {list: "pieces" / "walls" / "stairs", index}, or {}.

var _drag_from := Vector2i(-1, -1)
var _drag_button := 0
var _drag_point := Vector2.ZERO
var _moved := false
var _undo: Array = []
var _panel: EditorPanel


## The editor's panel (put on the HUD by the game).
func make_panel() -> Control:
	_panel = EditorPanel.new()
	_panel.editor = self
	return _panel


## The panel follows the map (another one, or a step undone).
func refresh_panel() -> void:
	if _panel and _panel.is_node_ready():
		_panel.refresh_levels()


func _process(_delta: float) -> void:
	queue_redraw()


func _paints_cells() -> bool:
	return tool <= Tool.FILL


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if _key(event):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var point := get_global_mouse_position()
		if event.pressed:
			press(point, event.button_index)
		else:
			release(point)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag_button != 0:
		drag(get_global_mouse_position())
		get_viewport().set_input_as_handled()


func _key(event: InputEventKey) -> bool:
	match event.keycode:
		KEY_Q, KEY_E:
			turn_by(EIGHTH * (1.0 if event.keycode == KEY_E else -1.0))
		KEY_DELETE, KEY_BACKSPACE:
			remove_selected()
		KEY_ENTER, KEY_KP_ENTER:
			close_area()
		KEY_Z when event.ctrl_pressed:
			undo()
		_:
			return false
	return true


## The mouse button `button` goes down at `point` (pixels on the map).
func press(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var cell := NavGrid.cell_of(point)
	_drag_from = cell
	_drag_point = point
	_drag_button = button
	_moved = false
	if _paints_cells():
		remember()
		if tool == Tool.BRUSH or button == MOUSE_BUTTON_RIGHT:
			_apply(_brush_cells(cell), button == MOUSE_BUTTON_RIGHT)
	elif button == MOUSE_BUTTON_RIGHT:
		if not corners.is_empty():
			corners.clear()
		else:
			selected = thing_at(point)
			remove_selected()
	else:
		match tool:
			Tool.SELECT:
				selected = thing_at(point)
			Tool.AREA:
				if corners.size() >= 3 and point.distance_to(corners[0]) < Rules.CELL_SIZE * 0.6:
					close_area()
				elif paint in AREA_KINDS:
					corners.append(point if corners.is_empty() else wall_end(corners[-1], point))
				else:
					said.emit("Pick terrain for this: %s." % ", ".join(AREA_KINDS.map(WallKind.name_of)))
			Tool.PLACE:
				place(point)
			Tool.STAIRS:
				place_stairs(point)


func drag(point: Vector2) -> void:
	if _paints_cells():
		if tool == Tool.BRUSH or _drag_button == MOUSE_BUTTON_RIGHT:
			_apply(_brush_cells(NavGrid.cell_of(point)), _drag_button == MOUSE_BUTTON_RIGHT)
	elif tool == Tool.SELECT and not selected.is_empty() and _drag_button == MOUSE_BUTTON_LEFT:
		if not _moved:
			if _on_cells(_thing()):
				said.emit("These stairs stand on the cells: remove them and place new ones.")
				return
			remember()
			_moved = true
		_move(_thing(), point - _drag_point)
		_drag_point = point
		game.map_changed()


func release(point: Vector2) -> void:
	var cell := NavGrid.cell_of(point)
	if _drag_from.x >= 0 and _drag_button == MOUSE_BUTTON_LEFT:
		match tool:
			Tool.LINE, Tool.RECT, Tool.FILL:
				_apply(_shape_cells(_drag_from, cell), false)
			Tool.WALL:
				place_wall(_drag_point, wall_end(_drag_point, point))
			Tool.UPPER, Tool.BASEMENT:
				add_level(Rect2i(_drag_from.min(cell), (_drag_from - cell).abs() + Vector2i.ONE))
			Tool.SELECT:
				if _moved:
					_settle(_thing())
					game.map_changed()
	_drag_from = Vector2i(-1, -1)
	_drag_button = 0


func _cursor_cell() -> Vector2i:
	return NavGrid.cell_of(get_global_mouse_position())


# --- Things placed freely -----------------------------------------------------------

## Keeps the map as it is now, for undo().
func remember() -> void:
	_undo.append(copy_of(game.map_data()))
	if _undo.size() > UNDO_STEPS:
		_undo.pop_front()


func undo() -> void:
	if _undo.is_empty():
		said.emit("Nothing to undo.")
		return
	selected = {}
	game.show_map(_undo.pop_back())


func forget_undo() -> void:
	_undo.clear()
	selected = {}
	corners.clear()


static func copy_of(data: Dictionary) -> Dictionary:
	var copy := data.duplicate(true)
	copy["grid"] = (data["grid"] as PackedByteArray).duplicate()
	return copy


## The far end of a wall dragged from `from` toward `to`, in the nearest of the 8
## directions.
static func wall_end(from: Vector2, to: Vector2) -> Vector2:
	var way := Vector2.from_angle(snappedf((to - from).angle(), EIGHTH))
	return from + way * maxf((to - from).dot(way), 0.0)


## `outline` with one more corner if its last edge would lie between the 8 directions.
static func closed_outline(outline: PackedVector2Array) -> PackedVector2Array:
	var from := outline[-1]
	var way := outline[0] - from
	var slanted := minf(absf(way.x), absf(way.y))
	if slanted < 0.5 or absf(absf(way.x) - absf(way.y)) < 0.5:
		return outline
	var aslant := Vector2(signf(way.x), signf(way.y)) * slanted
	var best := outline
	for corner: Vector2 in [from + aslant, outline[0] - aslant]: # diagonal first, or last
		var closed := outline + PackedVector2Array([corner])
		if not Geometry2D.triangulate_polygon(closed).is_empty():
			return closed
		best = closed
	return best


func place_wall(from: Vector2, to: Vector2) -> bool:
	if paint not in MapWalls.KINDS:
		said.emit("Pick a wall for this: %s." % ", ".join(MapWalls.KINDS.map(WallKind.name_of)))
		return false
	if from.distance_to(to) < Rules.CELL_SIZE:
		return false
	remember()
	game.map_data()["walls"].append({"kind": paint, "a": from, "b": to})
	game.map_changed()
	return true


func close_area() -> bool:
	var outline := corners.duplicate()
	corners.clear()
	if outline.size() < 3:
		return false
	outline = closed_outline(outline)
	if Geometry2D.triangulate_polygon(outline).is_empty():
		said.emit("Its edges cross each other: draw it again.")
		return false
	remember()
	game.map_data()["walls"].append({"kind": paint, "outline": outline})
	game.map_changed()
	return true


func place(point: Vector2) -> bool:
	if paint not in PLACE_KINDS:
		said.emit("Pick an object for this: %s." % ", ".join(PLACE_KINDS.map(WallKind.name_of)))
		return false
	var piece := new_piece(point)
	_settle(piece)
	if paint in OPENING_KINDS and _kind_at(piece["position"]) != WallKind.EMPTY:
		said.emit("That wall is made of cells: use the brush for openings in it.")
		return false
	remember()
	game.map_data()["pieces"].append(piece)
	game.map_changed()
	return true


func new_piece(point: Vector2) -> Dictionary:
	if paint == WallKind.HILL: # (quarter turns, on the cells)
		var turn := MapHill.quarter(angle) * PI / 2.0
		return {"kind": paint, "position": MapHill.settled(point, turn, MapHill.SIZE), "rotation": turn, "size": MapHill.SIZE}
	return {"kind": paint, "position": point, "rotation": angle,
		"size": CAR_SIZE if paint == WallKind.CAR else (Vector2i.ONE * maxi(brush, 2) if paint == WallKind.TREE else Vector2i.ONE)}


## A window, a fence gap or a pallet near a free wall goes onto its line.
func _settle(thing: Dictionary) -> void:
	if thing.get("kind", -1) not in OPENING_KINDS:
		return
	var lines: Array = []
	for wall: Dictionary in game.map_data()["walls"]:
		if wall.has("a"):
			lines.append([wall["a"], wall["b"]])
	var settled := MapCanvas.settle_opening(thing["position"], thing["rotation"], lines)
	thing["position"] = settled[0]
	thing["rotation"] = settled[1]


func _kind_at(point: Vector2) -> int:
	var cell := NavGrid.cell_of(point)
	return MapGenerator.kind_in(game.map_grid(), cell) if MapGenerator.is_inside(cell) else WallKind.BORDER


## A staircase from `point` (its bottom end on the ground floor, or the same spot on
## another level) to the level over or under it.
func place_stairs(point: Vector2) -> bool:
	var data: Dictionary = game.map_data()
	var levels: Array = data["levels"]
	var here := NavGrid.cell_of(point)
	var found := -1
	for index in range(1, levels.size()):
		var level: Dictionary = levels[index]
		var offset: Vector2i = level["area"].position - level["anchor"]
		var on_it: bool = level["area"].has_point(here)
		var shape := MapCanvas.free_stairs(point - (Vector2(offset) * Rules.CELL_SIZE if on_it else Vector2.ZERO), angle, stairs_length)
		var fits: bool = (shape["cells"] + shape["open_b"]).all(func(cell: Vector2i) -> bool:
			return level["area"].has_point(cell + offset) and MapGenerator.kind_in(game.map_grid(), cell + offset) == WallKind.EMPTY) \
			and (shape["cells"] + shape["open_a"]).all(func(cell: Vector2i) -> bool:
				return Rect2i(Vector2i.ZERO, data["size"]).has_point(cell) and MapGenerator.kind_in(game.map_grid(), cell) == WallKind.EMPTY)
		if not fits:
			continue
		var has_some: bool = data["stairs"].any(func(stairs: Dictionary) -> bool: return stairs["level"] == index)
		if on_it or found < 0 or not has_some:
			found = index
			point = shape["at"]
			if on_it or not has_some:
				break
	if found < 0:
		said.emit("Stairs need free floor here on both levels: add an upper floor or a basement first.")
		return false
	remember()
	data["stairs"].append({"level": found, "at": point, "turn": angle, "length": stairs_length})
	game.map_changed()
	return true


func add_level(footprint: Rect2i) -> bool:
	var data: Dictionary = game.map_data()
	footprint = footprint.intersection(Rect2i(Vector2i.ZERO, data["size"]))
	if footprint.size.x < MIN_LEVEL.x or footprint.size.y < MIN_LEVEL.y:
		said.emit("Drag at least %d x %d cells on the ground floor." % [MIN_LEVEL.x, MIN_LEVEL.y])
		return false
	remember()
	var index := MapFile.add_level(data, "upper" if tool == Tool.UPPER else "basement", footprint)
	game.map_changed()
	said.emit("%s added, to the right of the map: pick it at Level. Add stairs to it." % data["levels"][index]["name"])
	refresh_panel()
	return true


func remove_level(index: int) -> void:
	if index < 1 or index >= game.map_data()["levels"].size():
		said.emit("The ground floor stays.")
		return
	remember()
	selected = {}
	MapFile.remove_level(game.map_data(), index)
	game.map_changed()
	refresh_panel()


## The free thing (or staircase) on top at `point`, as `selected`; {} if none.
func thing_at(point: Vector2) -> Dictionary:
	var data: Dictionary = game.map_data()
	for index in range(data["pieces"].size() - 1, -1, -1):
		var piece: Dictionary = data["pieces"][index]
		var half: Vector2 = MapPieces.HALF.get(piece["kind"], Vector2(piece["size"]) * Rules.CELL_SIZE / 2.0)
		if MapGenerator.in_box(point, [piece["position"], Vector2.RIGHT.rotated(piece["rotation"]), half + Vector2(3, 3)]):
			return {"list": "pieces", "index": index}
	for index in data["stairs"].size():
		for box: Array in stairs_boxes(data["stairs"][index]):
			if MapGenerator.in_box(point, box):
				return {"list": "stairs", "index": index}
	for index in range(data["walls"].size() - 1, -1, -1):
		var wall: Dictionary = data["walls"][index]
		if Geometry2D.is_point_in_polygon(point, wall["outline"]) if wall.has("outline") \
				else Geometry2D.get_closest_point_to_segment(point, wall["a"], wall["b"]).distance_to(point) < WallKind.thickness(wall["kind"]) / 2.0 + 3.0:
			return {"list": "walls", "index": index}
	return {}


## The halves of a staircase of the map, on both levels.
func stairs_boxes(stairs: Dictionary) -> Array:
	var built := MapGenerator.staircase(MapFile.stairs_shape(stairs), game.map_data()["levels"][stairs["level"]])
	var offset := Vector2(built["offset"]) * Rules.CELL_SIZE
	var boxes: Array = built["areas_a"] + built["areas_b"]
	for box: Array in boxes.duplicate():
		boxes.append([Transform2D(0.0, offset) * (box[0] as PackedVector2Array)] if box.size() == 1 else [box[0] + offset, box[1], box[2]])
	return boxes


func _thing() -> Dictionary:
	return {} if selected.is_empty() else game.map_data()[selected["list"]][selected["index"]]


static func _on_cells(thing: Dictionary) -> bool:
	return thing.has("shape")


static func _move(thing: Dictionary, by: Vector2) -> void:
	for key in ["position", "a", "b", "at"]:
		if thing.has(key):
			thing[key] += by
	if thing.has("outline"):
		thing["outline"] = Transform2D(0.0, by) * (thing["outline"] as PackedVector2Array)


## Turns the picked thing about its middle, or what is placed next.
func turn_by(by: float) -> void:
	var thing := _thing()
	if thing.is_empty():
		angle = wrapf(angle + by, -PI, PI)
		return
	if _on_cells(thing):
		return
	remember()
	if thing.has("position"):
		thing["rotation"] = wrapf(thing["rotation"] + by, -PI, PI)
	elif thing.has("at"):
		var middle: Vector2 = thing["at"] + Vector2.UP.rotated(thing["turn"]) * thing["length"] * Rules.CELL_SIZE / 2.0
		thing["at"] = middle + (thing["at"] - middle).rotated(by)
		thing["turn"] = wrapf(thing["turn"] + by, -PI, PI)
	else:
		var points: PackedVector2Array = thing["outline"] if thing.has("outline") else PackedVector2Array([thing["a"], thing["b"]])
		var middle := Vector2.ZERO
		for point in points:
			middle += point / points.size()
		points = Transform2D(by, middle) * (Transform2D(0.0, -middle) * points)
		if thing.has("outline"):
			thing["outline"] = points
		else:
			thing["a"] = points[0]
			thing["b"] = points[1]
	game.map_changed()


func remove_selected() -> void:
	var thing := _thing()
	if thing.is_empty():
		return
	remember()
	if _on_cells(thing):
		var level: Dictionary = game.map_data()["levels"][thing["level"]]
		var grid: PackedByteArray = game.map_grid()
		for offset: Vector2i in [Vector2i.ZERO, level["area"].position - level["anchor"]]:
			for cell: Vector2i in thing["shape"]["cells"] + thing["shape"]["rails"]:
				var i := MapGenerator.index(cell.x + offset.x, cell.y + offset.y)
				if grid[i] & WallKind.KIND_MASK in [WallKind.STAIRS, WallKind.RAILING]:
					grid[i] = grid[i] & WallKind.INDOOR
		game.map_data()["grid"] = grid
	game.map_data()[selected["list"]].remove_at(selected["index"])
	selected = {}
	game.map_changed()


# --- Cells --------------------------------------------------------------------------

## The cells the brush covers around `cell` (a square, `brush` wide).
func _brush_cells(cell: Vector2i) -> Array:
	var cells: Array = []
	var half := (brush - 1) / 2
	for dy in brush:
		for dx in brush:
			cells.append(cell + Vector2i(dx - half, dy - half))
	return cells


## The cells of the line or rectangle from `a` to `b` (the current tool).
func _shape_cells(a: Vector2i, b: Vector2i) -> Array:
	var cells: Array = []
	match tool:
		Tool.LINE:
			cells = line(a, b)
		Tool.RECT:
			var low := a.min(b)
			var high := a.max(b)
			for x in range(low.x, high.x + 1):
				cells.append(Vector2i(x, low.y))
				cells.append(Vector2i(x, high.y))
			for y in range(low.y + 1, high.y):
				cells.append(Vector2i(low.x, y))
				cells.append(Vector2i(high.x, y))
		Tool.FILL:
			var low := a.min(b)
			var high := a.max(b)
			for y in range(low.y, high.y + 1):
				for x in range(low.x, high.x + 1):
					cells.append(Vector2i(x, y))
		_:
			cells = _brush_cells(b)
	return cells


## The cells of a straight line from `a` to `b` (Bresenham).
static func line(a: Vector2i, b: Vector2i) -> Array:
	var cells: Array = []
	var delta := (b - a).abs()
	var step := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
	var error := delta.x - delta.y
	var cell := a
	while true:
		cells.append(cell)
		if cell == b:
			break
		var twice := error * 2
		if twice > -delta.y:
			error -= delta.y
			cell.x += step.x
		if twice < delta.x:
			error += delta.x
			cell.y += step.y
	return cells


## Paints `cells` (or erases them). A generator is always 2 x 2, at the first cell.
func _apply(cells: Array, erase: bool) -> void:
	var grid: PackedByteArray = game.map_grid()
	var what := WallKind.EMPTY if erase else paint
	if what == WallKind.GENERATOR and not cells.is_empty():
		var corner: Vector2i = cells[0]
		cells = [corner, corner + Vector2i.RIGHT, corner + Vector2i.DOWN, corner + Vector2i.ONE]
	var changed := false
	for cell: Vector2i in cells:
		if not MapGenerator.is_inside(cell):
			continue
		var i := MapGenerator.index(cell.x, cell.y)
		var old := grid[i]
		if old & WallKind.KIND_MASK == WallKind.STAIRS:
			continue # (a staircase goes as a whole: Select, Delete)
		var value := old
		if what == INDOOR_FLOOR:
			value = old | WallKind.INDOOR
		elif what == OUTDOOR_FLOOR:
			value = old & ~WallKind.INDOOR
		else:
			value = what | (old & WallKind.INDOOR)
			if diagonal and what != WallKind.EMPTY and not WallKind.is_passable(what):
				value |= WallKind.DIAGONAL
		if value != old:
			grid[i] = value
			changed = true
	if changed:
		game.map_changed(false)


func _draw() -> void:
	var cell_size := float(Rules.CELL_SIZE)
	var cells: Array = []
	var cursor := _cursor_cell()
	var point := get_global_mouse_position()
	var dragging := _drag_from.x >= 0 and _drag_button == MOUSE_BUTTON_LEFT
	var color := PREVIEW_COLOR
	if paint >= 0 and paint != WallKind.EMPTY:
		color = Color(WallKind.color(paint), 0.55)
	if _paints_cells():
		if dragging and tool != Tool.BRUSH:
			cells = _shape_cells(_drag_from, cursor)
		else:
			cells = _brush_cells(cursor)
			if paint == WallKind.GENERATOR:
				cells = [cursor, cursor + Vector2i.RIGHT, cursor + Vector2i.DOWN, cursor + Vector2i.ONE]
	for cell: Vector2i in cells:
		draw_rect(Rect2(Vector2(cell) * cell_size, Vector2.ONE * cell_size), color)
	match tool:
		Tool.WALL when dragging and paint in MapWalls.KINDS:
			draw_line(_drag_point, wall_end(_drag_point, point), color, WallKind.thickness(paint))
		Tool.AREA when not corners.is_empty():
			draw_polyline(corners + PackedVector2Array([wall_end(corners[-1], point)]), SELECT_COLOR, 1.5)
			draw_circle(corners[0], 4.0, SELECT_COLOR)
		Tool.PLACE when paint in PLACE_KINDS:
			var ghost := new_piece(point)
			_settle(ghost)
			draw_piece(self, ghost, Color(1, 1, 1, 0.6))
		Tool.STAIRS:
			var way := Vector2.UP.rotated(angle)
			var side := way.orthogonal() * cell_size
			var far := point + way * stairs_length * cell_size
			draw_colored_polygon(PackedVector2Array([point - side, point + side, far + side, far - side]), PREVIEW_COLOR)
		Tool.UPPER, Tool.BASEMENT when dragging:
			var from := _drag_from.min(cursor)
			draw_rect(Rect2(Vector2(from) * cell_size, Vector2((_drag_from - cursor).abs() + Vector2i.ONE) * cell_size),
				SELECT_COLOR, false, 3.0)
	if not selected.is_empty():
		_draw_selected(_thing())
	if _paints_cells():
		draw_rect(Rect2(Vector2(cursor) * cell_size, Vector2.ONE * cell_size), Color.WHITE, false, 1.5)
	# The edge of each level.
	for level: Dictionary in MapGenerator.levels:
		draw_rect(Rect2(level["area"].position * Rules.CELL_SIZE, level["area"].size * Rules.CELL_SIZE), Color(1, 1, 1, 0.25), false, 2.0)


func _draw_selected(thing: Dictionary) -> void:
	var outlines: Array = []
	if thing.has("position"):
		var half: Vector2 = MapPieces.HALF.get(thing["kind"], Vector2(thing["size"]) * Rules.CELL_SIZE / 2.0)
		outlines.append(WorldMap.box_polygon([thing["position"], Vector2.RIGHT.rotated(thing["rotation"]), half + Vector2(3, 3)]))
	elif thing.has("outline"):
		outlines.append(thing["outline"])
	elif thing.has("a"):
		var along: Vector2 = thing["b"] - thing["a"]
		outlines.append(WorldMap.box_polygon([(thing["a"] + thing["b"]) / 2.0, along.normalized(),
			Vector2(along.length() / 2.0 + 10.0, WallKind.thickness(thing["kind"]) / 2.0 + 2.0)]))
	else:
		for box: Array in stairs_boxes(thing):
			outlines.append(WorldMap.box_polygon(box))
	for outline: PackedVector2Array in outlines:
		draw_polyline(outline + PackedVector2Array([outline[0]]), SELECT_COLOR, 2.0)


## Draws a piece of the map (MapFile) on `canvas`; a pallet as its board.
static func draw_piece(canvas: CanvasItem, piece: Dictionary, modulate := Color.WHITE) -> void:
	if piece["kind"] == WallKind.PALLET:
		canvas.draw_set_transform(piece["position"], piece["rotation"])
		canvas.draw_rect(Rect2(-24, -5, 48, 10), Color(WallKind.color(WallKind.PALLET), modulate.a))
		canvas.draw_rect(Rect2(-24, -5, 48, 10), Color(0, 0, 0, modulate.a), false, 1.0)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	MapPieces.draw(canvas, MapPieces.free_piece(piece["kind"], piece["position"], piece["rotation"], piece["size"], piece.get("ramps", 1)), modulate)


# --- Files --------------------------------------------------------------------------

static func saved_maps() -> Array:
	var names: Array = []
	var dir := DirAccess.open(SAVE_DIR)
	if dir == null:
		return names
	for file in dir.get_files():
		if file.ends_with(".json"):
			names.append(file.trim_suffix(".json"))
	names.sort()
	return names


func save_map(map_name: String) -> String:
	map_name = map_name.strip_edges().validate_filename()
	if map_name.is_empty():
		return "Give the map a name."
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var data: Dictionary = game.map_data()
	data["name"] = map_name
	var file := FileAccess.open("%s/%s.json" % [SAVE_DIR, map_name], FileAccess.WRITE)
	if file == null:
		return "Could not save: %s" % error_string(FileAccess.get_open_error())
	file.store_string(MapFile.to_text(data))
	return "Saved %s." % map_name


func load_map(map_name: String) -> String:
	var file := FileAccess.open("%s/%s.json" % [SAVE_DIR, map_name], FileAccess.READ)
	if file == null:
		return "Could not open %s." % map_name
	var data := MapFile.from_text(file.get_as_text())
	if data.is_empty():
		return "%s is not a map, or it is damaged." % map_name
	data["name"] = map_name
	forget_undo()
	game.load_map(data)
	return "Loaded %s." % map_name
