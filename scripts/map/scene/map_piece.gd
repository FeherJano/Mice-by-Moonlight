@tool
class_name MapPiece
extends Node2D
## A thing in a MapScene. At the middle of a cell (a generator: at the corner its
## four cells share) and not turned, it is placed by cells: which way it faces is
## worked out on the map (toward the open floor; see MapPieces). Anywhere else, or
## turned (any angle, 0 faces the bottom of the screen), or with `exact` ticked, it
## stands exactly as it is here. By cells a window or a fence gap goes on a cell of
## a wall, a pallet on each cell of a gap. Placed freely, one piece is the whole
## opening (a window two cells long, a pallet three): it settles onto the line of the
## wall it is on, at the wall's angle, and the wall leaves room for it. Gate switches
## and the hatch always go by cells.

@export_enum("generator", "locker", "chest", "hook", "four-sided hook", "pole", "window", "fence gap", "pallet",
	"gate switch", "hatch") var kind := "locker":
	set(value):
		kind = value
		queue_redraw()

## Keep the exact spot and facing even where it lies on the cells and is not turned.
@export var exact := false:
	set(value):
		exact = value
		queue_redraw()

const FREE_KINDS := ["generator", "locker", "chest", "hook", "four-sided hook", "pole",
	"window", "fence gap", "pallet"]
const OPENINGS := ["window", "fence gap", "pallet"]
const SPRITES := {"generator": "generator", "locker": "locker_single", "chest": "chest", "hook": "hook",
	"four-sided hook": "hook_quad", "pole": "pole", "window": "window_1", "fence gap": "fence_gap_1",
	"pallet": "pallet", "gate switch": "gate_switch", "hatch": "hatch_closed"}


func wall_kind() -> int:
	return MapScene.KINDS[kind]


## Whether it is placed freely, not by cells.
func is_free() -> bool:
	if kind not in FREE_KINDS:
		return false
	var size := float(Rules.CELL_SIZE)
	var from_grid := position / size - (Vector2.ZERO if kind == "generator" else Vector2(0.5, 0.5))
	return exact or not is_zero_approx(angle_difference(rotation, 0.0)) or from_grid.distance_to(from_grid.round()) > 0.01


## Whether it is an opening in a wall (a window, a fence gap, a pallet).
func is_opening() -> bool:
	return kind in OPENINGS


## The cells it stands on, from the scene's top left.
func cells() -> Array[Vector2i]:
	var size := float(Rules.CELL_SIZE)
	if kind == "generator":
		var first := Vector2i(((position - Vector2(size, size) / 2.0) / size).floor())
		return [first, first + Vector2i.RIGHT, first + Vector2i.DOWN, first + Vector2i.ONE]
	return [Vector2i((position / size).floor())]


func _draw() -> void:
	if Engine.is_editor_hint() or MapScene.preview:
		var sprite: String = SPRITES.get(kind, "locker_single")
		if is_free(): # whole, not one cell of it
			sprite = {"locker": "locker", "window": "window", "fence gap": "fence_gap", "pallet": "pallet_down"}.get(kind, sprite)
		SpriteBank.draw_object(self, sprite, Vector2.ZERO, Vector2i.DOWN)
