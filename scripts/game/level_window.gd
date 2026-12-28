class_name LevelWindow
extends Node2D
## The live ground under one upper floor. The levels lie side by side in the grid
## (MapGenerator.levels), but in the game an upper floor is above the ground: around
## the building is open air (WallKind.AIR), and through its windows and holes one
## sees down. A second viewport films the ground below, as much of it as the
## screen shows, as it happens (characters, pallets, marks), without the fog, and shows it under the upper floor, a little darker. The fog of the character
## upstairs then decides what of it is seen (through the windows). It only films while
## this peer's character is on that floor.

const SCALE := 2.0 ## Filmed at twice the resolution: sharp at the game's zoom.
const SHADE := Color(0.78, 0.78, 0.84)
## Visibility layer of the fog (FogOfWar.visibility_layer): not filmed.
const FOG_LAYER := 1 << 1
## Cells filmed at once across and down (at most: a smaller floor whole).
const FILMED := 56
## More than the screen shows: the camera moves on after this is placed, by a frame's way.
const MARGIN := 4

var characters: Node
var _area := Rect2i()
var _filmed := Vector2i.ZERO # in cells
var _down := Vector2.ZERO # from a spot upstairs to the ground under it (pixels)
var _viewport: SubViewport
var _camera: Camera2D
var _sprite: Sprite2D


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


func _process(_delta: float) -> void:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	var here := me != null and _area.has_point(NavGrid.cell_of(me.position))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if here else SubViewport.UPDATE_DISABLED
	_sprite.visible = here
	if not here:
		return
	# Only what the screen shows: all of it would be drawn a second time for nothing.
	var shown := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	var size := Vector2i((shown.size / Rules.CELL_SIZE).ceil()) + Vector2i.ONE * MARGIN
	size = Vector2i(ceili(size.x / 4.0), ceili(size.y / 4.0)) * 4 # (in steps: a new size is a new picture)
	size = size.min(_area.size.min(Vector2i.ONE * FILMED))
	if size != _filmed:
		_filmed = size
		_viewport.size = Vector2i(Vector2(_filmed) * Rules.CELL_SIZE * SCALE)
	# Around the middle of the screen, on whole cells, inside the floor's area.
	# (just come up the stairs, or the whole map is on the screen: around the character)
	var middle := NavGrid.cell_of(shown.get_center())
	var mine := NavGrid.cell_of(me.position)
	if absi(middle.x - mine.x) > _filmed.x / 2 or absi(middle.y - mine.y) > _filmed.y / 2:
		middle = mine
	var first := (middle - _filmed / 2).clamp(_area.position, _area.end - _filmed)
	_sprite.position = (Vector2(first) + Vector2(_filmed) / 2.0) * Rules.CELL_SIZE
	_camera.position = _sprite.position + _down
	_camera.force_update_scroll()
