extends Node2D
## The map editor (main menu "Map Editor", or the dev menu with the map in play):
## only the map, no characters, fog or rules, so painting is instant. It draws the
## cells on screen itself; MapEditor does the tools, EditorPanel the panel.
## WASD / arrows or the middle mouse button move the view, the wheel zooms.
## "Play test" starts a dev test run on the map (Network.custom_map); Esc goes back
## to the main menu.

const PAN_SPEED := 900.0 ## Pixels per second at zoom 1.
const ZOOMS := [0.25, 0.35, 0.5, 0.7, 1.0, 1.4, 2.0, 2.8]
const GROUND := Color(0.15, 0.17, 0.15)
const AIR := Color(0.1, 0.13, 0.2)
const OUTSIDE := Color(0.06, 0.06, 0.07)
const HELP := "WASD / arrows / middle mouse: move   Wheel: zoom   Left: paint, place   Right: erase   Q / E: turn   Ctrl+Z: undo   Esc: menu"

var editor: MapEditor
var _data := {} ## The map (MapFile).
## The free things as they are drawn: [polygon, uvs, texture, its outline under it].
var _shapes: Array = []
var _tiles: Array = [] ## Rocks, ponds and bushes: [rect, atlas, region] per block (MapBlocks).
var _steps: Array = [] ## The free staircases' steps: [from, to] lines, on both levels.
var _camera: Camera2D
var _zoom := 4
var _dragging := false


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	editor = MapEditor.new()
	editor.game = self
	editor.standalone = true
	add_child(editor)
	var hud := CanvasLayer.new()
	add_child(hud)
	hud.add_child(editor.make_panel())
	var help_panel := PanelContainer.new()
	help_panel.theme_type_variation = &"HudPanel"
	help_panel.position = Vector2(12, 8)
	help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var help := Label.new()
	help.text = HELP
	help.add_theme_font_size_override("font_size", 14)
	help_panel.add_child(help)
	hud.add_child(help_panel)
	load_map(MapFile.empty(Vector2i(120, 100)) if Network.custom_map.is_empty() else MapEditor.copy_of(Network.custom_map))


# --- What MapEditor asks of its host ----------------------------------------------

func map_data() -> Dictionary:
	return _data


func map_grid() -> PackedByteArray:
	return _data["grid"]


## Something on the map changed: `free` if it may be more than cells.
func map_changed(free := true) -> void:
	if free:
		_prepare_shapes()
	queue_redraw()


func new_empty_map(size: Vector2i) -> void:
	editor.forget_undo()
	load_map(MapFile.empty(size))


## Opens `data`, with the ground floor in the middle of the view.
func load_map(data: Dictionary) -> void:
	show_map(data)
	go_to_level(0)


func show_map(data: Dictionary) -> void:
	_data = data
	MapFile.use(data)
	map_changed()
	editor.refresh_panel()


func go_to_level(index: int) -> void:
	var area: Rect2i = _data["levels"][index]["area"]
	_camera.position = Vector2(area.get_center()) * Rules.CELL_SIZE
	queue_redraw()


## A dev test run on this map (the characters, the rules, the bots).
func play_test() -> void:
	Network.custom_map = MapEditor.copy_of(_data)
	Network.start_test_match(Rules.Role.MOUSE)


func _prepare_shapes() -> void:
	_shapes.clear()
	_tiles.clear()
	_steps.clear()
	var openings := MapFile.openings_of(_data["pieces"])
	var segments: Array = []
	for wall: Dictionary in _data["walls"]:
		if wall.has("outline"):
			segments.append(MapWalls.free_area(wall["kind"], wall["outline"]))
			continue
		for part: Array in MapCanvas._around_openings(wall["a"], wall["b"], WallKind.thickness(wall["kind"]), openings):
			segments.append(MapWalls.free_wall(wall["kind"], part[0], part[1]))
	var bodies: Array = []
	for piece: Dictionary in _data["pieces"]:
		bodies.append(MapWalls.body_of(piece["position"], piece["rotation"], MapPieces.HALF.get(piece["kind"], Vector2(piece["size"]) * Rules.CELL_SIZE / 2.0)))
	MapWalls.join(segments, bodies)
	for segment: Dictionary in segments:
		if segment.has("blocks"):
			for tile: Array in MapBlocks.tiles(segment["blocks"]):
				_tiles.append([tile[0], SpriteBank.tiles(segment["kind"]), tile[1]])
			continue
		var polygon := MapWalls.polygon(segment)
		_shapes.append([polygon, MapWalls.uvs(segment, polygon), SpriteBank.fill(segment["kind"]), MapWalls.polygon(segment, 1.0)])
	for stairs: Dictionary in _data["stairs"]:
		if stairs.has("shape"):
			continue # (in the cells)
		for box: Array in editor.stairs_boxes(stairs):
			var side: Vector2 = box[1].orthogonal() * box[2].y
			var count := maxi(roundi(box[2].x * 2.0 / Rules.CELL_SIZE), 1)
			for k in count + 1:
				var middle: Vector2 = box[0] + box[1] * box[2].x * (2.0 * k / count - 1.0)
				_steps.append([middle - side, middle + side])
			_steps.append([box[0] - box[1] * box[2].x - side, box[0] + box[1] * box[2].x - side])
			_steps.append([box[0] - box[1] * box[2].x + side, box[0] + box[1] * box[2].x + side])


# --- View ------------------------------------------------------------------------

func _process(delta: float) -> void:
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not move.is_zero_approx() and get_viewport().gui_get_focus_owner() == null:
		_camera.position += move * PAN_SPEED * delta / _camera.zoom.x
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Network.leave()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var before := get_global_mouse_position()
		_zoom = clampi(_zoom + (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 0, ZOOMS.size() - 1)
		_camera.zoom = Vector2.ONE * ZOOMS[_zoom]
		_camera.position += before - get_global_mouse_position() # zoom toward the pointer
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_dragging = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		_camera.position -= event.relative / _camera.zoom.x
		queue_redraw()
		get_viewport().set_input_as_handled()


## Draws the cells on screen: ground, indoor floor, walls (thinner the lower),
## diagonal walls as diamonds.
func _draw() -> void:
	var cell := float(Rules.CELL_SIZE)
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	draw_rect(view, OUTSIDE)
	for level: Dictionary in _data["levels"]:
		draw_rect(Rect2(level["area"].position * Rules.CELL_SIZE, level["area"].size * Rules.CELL_SIZE), GROUND)
	var size := Vector2i(_data["width"], _data["height"])
	var grid: PackedByteArray = _data["grid"]
	var first := Vector2i((view.position / cell).floor()).max(Vector2i.ZERO)
	var last := Vector2i((view.end / cell).ceil()).min(size - Vector2i.ONE)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var value := grid[y * size.x + x]
			var origin := Vector2(x, y) * cell
			if WallKind.is_indoor(value):
				draw_rect(Rect2(origin, Vector2.ONE * cell), WorldMap.INDOOR_FLOOR)
			var kind := value & WallKind.KIND_MASK
			if kind == WallKind.AIR:
				draw_rect(Rect2(origin, Vector2.ONE * cell), AIR)
				continue
			if kind == WallKind.EMPTY or kind == WallKind.BORDER or not WallKind._DATA.has(kind):
				continue
			var color := WallKind.color(kind)
			if color.a <= 0.0:
				continue
			var inset := (cell - maxf(WallKind.thickness(kind), 6.0)) / 2.0
			if WallKind.is_diagonal(value):
				var center := origin + Vector2.ONE * cell / 2.0
				var r := cell / 2.0 - inset * 0.5
				draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, 0),
					center + Vector2(0, r), center + Vector2(-r, 0)]), color)
			elif WallKind.is_passable(kind):
				draw_rect(Rect2(origin, Vector2.ONE * cell), color)
			elif kind in [WallKind.GENERATOR, WallKind.LOCKER, WallKind.CHEST, WallKind.HOOK, WallKind.HOOK_QUAD,
					WallKind.HATCH, WallKind.PALLET]:
				draw_rect(Rect2(origin, Vector2.ONE * cell).grow(-1.0), color) # objects: a small gap shows each one
			else:
				draw_rect(Rect2(origin + Vector2.ONE * inset, Vector2.ONE * (cell - inset * 2.0)), color)
	# What stands freely, as it looks in the game.
	for step: Array in _steps:
		draw_line(step[0], step[1], WallKind.color(WallKind.STAIRS), 2.0)
	for tile: Array in _tiles:
		draw_texture_rect_region(tile[1], tile[0], tile[2])
	for shape: Array in _shapes:
		draw_colored_polygon(shape[3], MapWalls.OUTLINE)
	for shape: Array in _shapes:
		if shape[2]:
			draw_polygon(shape[0], PackedColorArray([Color.WHITE]), shape[1], shape[2])
	for piece: Dictionary in _data["pieces"]:
		MapEditor.draw_piece(self, piece)
