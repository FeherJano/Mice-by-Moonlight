class_name HitboxOverlay
extends Node2D
## Dev test (DevSettings.show_hitboxes): draws every collision shape over the
## sprites: what stops movement in red, what only blocks sight in blue, the
## characters' bodies in yellow. For checking that the hitboxes match the art.

const MOVE_COLOR := Color(1.0, 0.2, 0.2, 0.9)
const SIGHT_COLOR := Color(0.3, 0.6, 1.0, 0.9)
const BODY_COLOR := Color(1.0, 0.9, 0.2, 0.9)

var characters: Node


func _process(_delta: float) -> void:
	if DevSettings.show_hitboxes:
		queue_redraw()


func _draw() -> void:
	if not DevSettings.active() or not DevSettings.show_hitboxes:
		return
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	for body in get_tree().root.find_children("*", "StaticBody2D", true, false):
		var static_body := body as StaticBody2D
		if not static_body.is_inside_tree():
			continue
		var color := MOVE_COLOR if static_body.collision_layer & 1 else SIGHT_COLOR
		for shape in static_body.get_children():
			var collision := shape as CollisionShape2D
			if collision == null or collision.shape == null or collision.disabled:
				continue
			var xform := static_body.global_transform * collision.transform
			if not view.grow(64).has_point(xform.origin):
				continue
			_draw_shape(collision.shape, xform, color)
	if characters:
		for node in characters.get_children():
			var c := node as Node2D
			draw_arc(c.global_position, Rules.PLAYER_RADIUS * Rules.CELL_SIZE, 0, TAU, 24, BODY_COLOR, 1.0)


func _draw_shape(shape: Shape2D, xform: Transform2D, color: Color) -> void:
	if shape is RectangleShape2D:
		var half: Vector2 = (shape as RectangleShape2D).size / 2.0
		var points := PackedVector2Array([xform * Vector2(-half.x, -half.y), xform * Vector2(half.x, -half.y),
			xform * Vector2(half.x, half.y), xform * Vector2(-half.x, half.y), xform * Vector2(-half.x, -half.y)])
		draw_polyline(points, color, 1.0)
	elif shape is CircleShape2D:
		draw_arc(xform.origin, (shape as CircleShape2D).radius, 0, TAU, 24, color, 1.0)
	elif shape is ConvexPolygonShape2D:
		var points := PackedVector2Array()
		for p in (shape as ConvexPolygonShape2D).points:
			points.append(xform * p)
		points.append(points[0])
		draw_polyline(points, color, 1.0)
