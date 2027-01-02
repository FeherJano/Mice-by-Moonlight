class_name LevelWindow
extends Node2D
## The live ground under one upper floor. The levels lie side by side in the grid
## (MapGenerator.levels), but in the game an upper floor is above the ground: around
## the building is open air (WallKind.AIR), and through its windows and holes one
## sees down. A second viewport films the ground below, as much of it as the
## screen shows, as it happens (characters, pallets, marks), without the fog, and shows it under the upper floor, a little darker. The fog of the character
## upstairs then decides what of it is seen (through the windows). It only films while
## this peer's character is on that floor.
##
## Whoever falls off that floor is on the ground at once. So that one sees it fall, the floor it
## left (as much as it saw of it) is filmed once more and stays before the ground: as the fall
## gets faster it grows, passes by and fades, and the camera glides to where it belongs.

const SCALE := 2.0 ## Filmed at twice the resolution: sharp at the game's zoom.
const SHADE := Color(0.78, 0.78, 0.84)
## Visibility layer of the fog (FogOfWar.visibility_layer): not filmed.
const FOG_LAYER := 1 << 1
const BARE_LAYER := 1 << 2 ## And of the bare ground under everything: not on the floor that passes by, or its holes were green.
## Cells filmed at once across and down (at most: a smaller floor whole).
const FILMED := 56
## More than the screen shows: the camera moves on after this is placed, by a frame's way.
const MARGIN := 4

const PASSING := 1.1 ## How much bigger the floor gets as one falls away from it.
const PASSING_Z := 13 ## Over the fog, the characters and what hangs over them.
const RECENT := 0.4 ## Seconds: the news that somebody falls may come after its new position.
const STREAKS := 18
const SHAKE := 3.0 ## Pixels, as one hits the ground,
const SHAKE_TIME := 0.28 ## and for how long.

var characters: Node
var fog: FogOfWar
var _area := Rect2i()
var _filmed := Vector2i.ZERO # in cells
var _down := Vector2.ZERO # from a spot upstairs to the ground under it (pixels)
var _viewport: SubViewport
var _camera: Camera2D
var _sprite: Sprite2D
var _passing := Node2D.new()
var _falls := false # the floor passes by now
var _faller: PlayerCharacter
var _left := INF # seconds since the viewer was last up here
var _screen := Vector2.ZERO # the middle of its screen then,
var _outline := PackedVector2Array() # and what it saw
var _aside := Vector2.ZERO # how far the camera was from where it is after the fall


func setup(level: Dictionary, world_2d: World2D) -> void:
	_area = level["area"]
	_filmed = _area.size.min(Vector2i.ONE * FILMED)
	_down = Vector2(level["anchor"] - _area.position) * Rules.CELL_SIZE
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(Vector2(_filmed) * Rules.CELL_SIZE * SCALE)
	_viewport.world_2d = world_2d
	_viewport.canvas_cull_mask = 0xFFFFFFFF & ~FOG_LAYER
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera2D.new()
	_camera.zoom = Vector2.ONE * SCALE
	_viewport.add_child(_camera)
	_camera.make_current()
	_sprite = Sprite2D.new()
	_sprite.texture = _viewport.get_texture()
	_sprite.scale = Vector2.ONE / SCALE
	_sprite.modulate = SHADE
	_sprite.visible = false
	add_child(_sprite)
	_passing.name = "PassingFloor"
	_passing.z_as_relative = false
	_passing.z_index = PASSING_Z
	_passing.visible = false
	_passing.draw.connect(_draw_passing)
	add_child(_passing)


func _process(delta: float) -> void:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	var here := me != null and _area.has_point(NavGrid.cell_of(me.position))
	_sprite.visible = here
	if not here:
		_left += delta
		_pass_by(me)
		return
	_let_go()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.transparent_bg = false
	_viewport.canvas_cull_mask = 0xFFFFFFFF & ~FOG_LAYER
	# Only what the screen shows: all of it would be drawn a second time for nothing.
	var shown := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	var size := Vector2i((shown.size / Rules.CELL_SIZE).ceil()) + Vector2i.ONE * MARGIN
	size = Vector2i(ceili(size.x / 4.0), ceili(size.y / 4.0)) * 4 # (in steps: a new size is a new picture)
	size = size.min(_area.size.min(Vector2i.ONE * maxi(FILMED, ceili(me.view_range() * 2.0) + MARGIN))) # (through binoculars one sees more)
	if size != _filmed:
		_filmed = size
		_viewport.size = Vector2i(Vector2(_filmed) * Rules.CELL_SIZE * SCALE)
	_faller = me
	_left = 0.0
	_screen = shown.get_center()
	_outline = fog.view_outline().duplicate() if fog else PackedVector2Array() # (the fog goes on using its own)
	# Around the middle of the screen, on whole cells, inside the floor's area.
	# (just come up the stairs, or the whole map is on the screen: around the character)
	var middle := NavGrid.cell_of(shown.get_center())
	var mine := NavGrid.cell_of(me.position)
	if absi(middle.x - mine.x) > _filmed.x / 2 + _spied(me) or absi(middle.y - mine.y) > _filmed.y / 2 + _spied(me):
		middle = mine
	var first := (middle - _filmed / 2).clamp(_area.position, _area.end - _filmed)
	_sprite.position = (Vector2(first) + Vector2(_filmed) / 2.0) * Rules.CELL_SIZE
	_camera.position = _sprite.position + _down
	_camera.force_update_scroll()


## One frame without the viewer up here: it fell just now, is still falling, or never was here.
func _pass_by(me: PlayerCharacter) -> void:
	if not _falls:
		if _viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if me == null or me != _faller or _left > RECENT or not me.is_falling():
			return
		_falls = true
		_viewport.canvas_cull_mask = 0xFFFFFFFF & ~(FOG_LAYER | BARE_LAYER)
		_viewport.transparent_bg = true # (through the holes one sees the ground itself)
		_camera.position = _sprite.position
		_camera.force_update_scroll()
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		var eye := _eye()
		if eye:
			eye.offset = Vector2.ZERO
			eye.reset_smoothing()
			eye.force_update_scroll()
			_aside = _screen + _down - eye.get_screen_center_position()
	if me != _faller or not is_instance_valid(_faller) or not _faller.is_falling() and _faller.since_impact() > SHAKE_TIME:
		_let_go()
		return
	var down := _faller.fallen()
	var eye := _eye()
	if eye:
		var hit := _faller.since_impact()
		eye.offset = _aside * (1.0 - down) if _faller.is_falling() \
			else Vector2(0, SHAKE * (1.0 - hit / SHAKE_TIME) * cos(hit * 60.0)).round()
	_passing.visible = _faller.is_falling()
	if _passing.visible:
		_passing.position = _faller.fell_from()
		_passing.scale = Vector2.ONE * (1.0 + PASSING * down)
		_passing.queue_redraw()


## The camera of the one who falls, if this peer looks through it.
func _eye() -> Camera2D:
	var eye := _faller.get_node("Camera2D") as Camera2D if is_instance_valid(_faller) else null
	return eye if eye and eye.is_current() else null


func _let_go() -> void:
	if not _falls:
		return
	_falls = false
	_left = INF
	_passing.visible = false
	if is_instance_valid(_faller):
		(_faller.get_node("Camera2D") as Camera2D).offset = Vector2.ZERO


## The floor left behind, around the edge one fell from: dark where it was not in view, and the air rushing by.
func _draw_passing() -> void:
	var down := _faller.fallen()
	var seen := 1.0 - smoothstep(0.08, 0.8, down)
	var film := Rect2(_sprite.position + _down - _passing.position - Vector2(_filmed) * Rules.CELL_SIZE / 2.0, Vector2(_filmed) * Rules.CELL_SIZE)
	_passing.draw_rect(film, Color(0, 0, 0.02, (1.0 - SHADE.r) * seen)) # (the ground, as dark as it was from up there)
	if _outline.is_empty():
		_passing.draw_texture_rect(_viewport.get_texture(), film, false, Color(1, 1, 1, seen))
	else:
		_passing.draw_texture_rect(_viewport.get_texture(), film, false, Color(0.08, 0.08, 0.1, seen))
		var points := PackedVector2Array([Vector2.ZERO]) # (from the edge)
		var places := PackedVector2Array()
		var indices := PackedInt32Array()
		points.append_array(Transform2D(0.0, _down - _passing.position) * _outline)
		for k in points.size():
			places.append((points[k] - film.position) / film.size)
			if k > 0:
				indices.append_array([0, k, k % _outline.size() + 1])
		RenderingServer.canvas_item_add_triangle_array(_passing.get_canvas_item(), indices, points, PackedColorArray([Color(1, 1, 1, seen)]),
			places, PackedInt32Array(), PackedFloat32Array(), _viewport.get_texture().get_rid())
	for k in STREAKS:
		var way := Vector2.from_angle(k * 2.39996)
		var far := 26.0 + 90.0 * fposmod(k * 0.381 + down * 1.6, 1.0)
		_passing.draw_line(way * far, way * (far + 8.0 + 26.0 * down), Color(0.86, 0.9, 1.0, 0.3 * sin(PI * clampf(down * 1.1, 0.0, 1.0))), 1.0)


## Cells the camera may be away from `me`: it looks through its binoculars.
static func _spied(me: PlayerCharacter) -> int:
	return ceili(me.view_range()) if me.looking_far() > 0.0 else 0
