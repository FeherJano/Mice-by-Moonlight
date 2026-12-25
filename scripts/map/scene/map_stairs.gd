@tool
class_name MapStairs
extends Node2D
## A straight staircase in a MapScene, two cells wide, `length` cells long. The
## node sits at the middle of its bottom end (between its two bottom cells); turned
## 0 it goes up toward the top of the screen. Its railings are added around it,
## so leave a free cell all round (one along a wall slides against the wall; see
## MapCanvas.place_stairs()). `leads_to`: where it goes ("upper": the floor above,
## a child MapScene; "basement").

@export var length := 6:
	set(value):
		length = value
		queue_redraw()
@export_enum("upper", "basement") var leads_to := "upper"


## True if it stands off the cells or at an angle: then it is built exactly so
## (MapCanvas.free_stairs()), without sliding against a wall.
func is_free() -> bool:
	var size := float(Rules.CELL_SIZE)
	var side := Vector2.RIGHT.rotated(rotation)
	var cell := (position - side * size / 2.0) / size - Vector2(0.5, 0.5)
	return not MapPieces.is_square(rotation) or not cell.is_equal_approx(cell.round())


## Its two bottom cells (in reading order) and the way up, from the scene's top left.
func bottom_and_way() -> Array:
	var size := float(Rules.CELL_SIZE)
	var up := Vector2.UP.rotated(rotation)
	var side := Vector2.RIGHT.rotated(rotation)
	var a := Vector2i(((position - side * size / 2.0) / size).floor())
	var b := Vector2i(((position + side * size / 2.0) / size).floor())
	var cells := [a, b]
	cells.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return p.y < q.y or (p.y == q.y and p.x < q.x))
	return [cells, Vector2i(up.round())]


func _draw() -> void:
	if not (Engine.is_editor_hint() or MapScene.preview):
		return
	var size := float(Rules.CELL_SIZE)
	var rect := Rect2(Vector2(-size, size / 2.0 - length * size), Vector2(size * 2.0, length * size))
	var texture := SpriteBank.fill(WallKind.STAIRS)
	if texture:
		draw_texture_rect(texture, rect, true)
	draw_rect(rect, Color(0.3, 0.3, 0.35), false, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -size), Vector2(-5, -size + 8), Vector2(5, -size + 8)]),
		Color(1, 1, 1, 0.8))
