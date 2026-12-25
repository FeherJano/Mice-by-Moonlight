class_name AIOverlay
extends Node2D
## Dev test (DevSettings.show_ai): draws each bot's path and what it is doing,
## above the fog, for watching and tuning the bots.

const MOUSE_COLOR := Color(0.4, 0.95, 0.6, 0.8)
const CAT_COLOR := Color(1.0, 0.4, 0.35, 0.8)

var characters: Node


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not DevSettings.active() or not DevSettings.show_ai or characters == null:
		return
	var font := ThemeDB.fallback_font
	for node in characters.get_children():
		var c := node as PlayerCharacter
		var input := c.get_node("Input") as PlayerInput
		if not input.is_ai():
			continue
		var as_cat := c.role == Rules.Role.CAT
		var color := CAT_COLOR if as_cat else MOUSE_COLOR
		var follower: PathFollower = null
		if as_cat and input.cat_brain:
			follower = input.cat_brain.follower
		elif not as_cat and input.mouse_brain:
			follower = input.mouse_brain.follower
		if follower:
			var points := follower.points()
			if points.size() > 0:
				points.insert(0, c.position)
				draw_polyline(points, color, 2.0)
				draw_circle(points[points.size() - 1], 4.0, color)
		if as_cat and input.cat_brain:
			draw_string(font, c.position + Vector2(-60, -26), "%s: %s" % [CatBrain.STYLE_NAMES[input.cat_brain.style],
				input.cat_brain.reason], HORIZONTAL_ALIGNMENT_CENTER, 120, 10, color)
		if not as_cat and input.mouse_brain:
			var label := "%s: %s" % [MouseBrain.STYLE_NAMES[input.mouse_brain.style], input.mouse_brain.reason]
			draw_string(font, c.position + Vector2(-60, -26), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 10, color)
			if input.mouse_brain._flee_spot != Vector2.INF and input.mouse_brain.reason.begins_with("evade"):
				draw_arc(input.mouse_brain._flee_spot, 8.0, 0.0, TAU, 16, Color(1, 1, 0.3, 0.9), 2.0)
