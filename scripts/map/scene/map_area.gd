@tool
class_name MapArea
extends Node2D
## A block of terrain in a MapScene: its top left corner at the node's position,
## `size` cells big. On cell corners and not turned it becomes cells; anywhere
## else, or turned, it stands exactly as it is here (not an exit gate). For terrain
## of any shape use MapTerrain. A hill (MapHill) has its ramp on its south side; turn it
## by quarters.

@export_enum("rock", "low rock", "water", "bush", "thicket", "log pile", "shed", "furniture", "car", "tree", "hill", "exit gate",
	"empty") var kind := "rock":
	set(value):
		kind = value
		queue_redraw()
@export var size := Vector2i(2, 2):
	set(value):
		size = value
		queue_redraw()

## A hill's ways up: 1, or 2 on opposite sides.
@export_range(1, 2) var ramps := 1:
	set(value):
		ramps = value
		queue_redraw()


func wall_kind() -> int:
	return MapScene.KINDS[kind]


## Whether it is placed freely, not as cells.
func is_free() -> bool:
	var from_grid := position / Rules.CELL_SIZE
	return kind == "hill" or kind not in ["exit gate", "empty"] and (not is_zero_approx(angle_difference(rotation, 0.0))
		or from_grid.distance_to(from_grid.round()) > 0.01)


## The cells it covers, from the scene's top left.
func cells() -> Array[Vector2i]:
	var first := Vector2i((position / Rules.CELL_SIZE).round())
	var result: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			result.append(first + Vector2i(x, y))
	return result


func _draw() -> void:
	if not (Engine.is_editor_hint() or MapScene.preview):
		return
	var rect := Rect2(Vector2.ZERO, Vector2(size) * Rules.CELL_SIZE)
	if kind == "hill":
		MapHill.draw(self, MapPieces.free_piece(WallKind.HILL, rect.get_center(), 0.0, size, ramps))
		return
	var texture := SpriteBank.fill(wall_kind())
	if texture:
		draw_texture_rect(texture, rect, true)
	else:
		draw_rect(rect, WallKind.color(wall_kind()))
	draw_rect(rect, Color(0, 0, 0, 0.6), false, 1.0)
