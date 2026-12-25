@tool
class_name MapMarker
extends Node2D
## A place in a MapScene where a generator or a hook may spawn: a match uses only
## some of them, picked at random but spread over the map (MapTheme). A generator's
## marker is at the corner its four cells share, a hook's at the middle of its cell.
## Off the cells, turned, or with `exact` ticked the thing stands exactly like the
## marker (0 faces the bottom of the screen), as for a MapPiece.

@export_enum("generator", "hook") var kind := "generator":
	set(value):
		kind = value
		queue_redraw()
@export var exact := false


func is_free() -> bool:
	return _as_piece(func(piece: MapPiece) -> bool: return piece.is_free())


## The cells it marks, from the scene's top left.
func cells() -> Array[Vector2i]:
	return _as_piece(func(piece: MapPiece) -> Array[Vector2i]: return piece.cells())


func _as_piece(ask: Callable) -> Variant:
	var piece := MapPiece.new()
	piece.kind = kind
	piece.exact = exact
	piece.transform = transform
	var answer: Variant = ask.call(piece)
	piece.free()
	return answer


func _draw() -> void:
	if not (Engine.is_editor_hint() or MapScene.preview):
		return
	SpriteBank.draw_object(self, kind, Vector2.ZERO, Vector2i.DOWN, Color(1, 1, 1, 0.45))
	draw_arc(Vector2.ZERO, 20.0 if kind == "generator" else 11.0, 0.0, TAU, 24, Color(1, 0.85, 0.2, 0.9), 1.0)
