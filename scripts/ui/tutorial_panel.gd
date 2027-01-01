class_name TutorialPanel
extends Control
## What the tutorial says (Tutorial): the lesson in a panel in the top left corner, and an
## arrow over the place it leads to, or at the edge of the screen toward it. At the end what
## to do next.

const WIDE := 440.0
const KEY_COLOR := "#8a2d12"
const ARROW := Color(1.0, 0.82, 0.3)
const ARROW_DARK := Color(0.2, 0.12, 0.05, 0.9)
const EDGE := 70.0 ## Pixels: how far the arrow stays from the edge of the screen.
const CLOSE := 1.7 ## Cells: no arrow at what one stands beside.
const HUD_LEFT := 330.0 ## Not over the HUD in the bottom left corner.

var tutorial: Tutorial

var _panel := PanelContainer.new()
var _count: Label
var _title: Label
var _text: RichTextLabel
var _keys: Label
var _after := HBoxContainer.new()
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.position = Vector2(16, 16)
	_panel.theme_type_variation = &"HudPanel"
	add_child(_panel)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = WIDE
	_panel.add_child(list)
	_count = _label(list, &"HintLabel")
	_title = _label(list, &"SectionLabel")
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.custom_minimum_size.x = WIDE
	_text.add_theme_color_override("default_color", UITheme.INK)
	_text.add_theme_font_override("bold_font", get_theme_font("font", "SectionLabel"))
	list.add_child(_text)
	_keys = _label(list, &"HintLabel")
	list.add_child(_after)
	var other := Rules.Role.CAT if _my_role() == Rules.Role.MOUSE else Rules.Role.MOUSE
	_button("%s tutorial" % Rules.role_name(other), func() -> void: Network.start_tutorial(other))
	_button("Main menu", func() -> void: Network.leave())
	tutorial.changed.connect(_refresh)
	_panel.hide()


func _exit_tree() -> void:
	DevSettings.panel_rect = Rect2()


static func _my_role() -> Rules.Role:
	return Network.players[1]["role"]


func _label(parent: Control, look: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = look
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


## No keyboard focus: the game's keys must not press it.
func _button(text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	_after.add_child(button)


## "{run}" -> the key it is on, marked.
static func with_keys(text: String) -> String:
	for action in ["move_up", "move_left", "move_down", "move_right", "run", "crouch", "vault", "interact", "attack", "use_item", "drop_item"]:
		text = text.replace("{%s}" % action, "[color=%s][b]%s[/b][/color]" % [KEY_COLOR, InteractionHints.key_name(action)])
	return text


func _refresh() -> void:
	_panel.show()
	_after.visible = tutorial.state == Tutorial.State.FINISHED
	_keys.visible = not _after.visible
	_count.visible = not _after.visible
	if _after.visible:
		_title.text = "That is all!"
		_text.text = "Now you know everything a %s has to. Try it against bots first: [b]Play, Training[/b] in the main menu. The settings and the other keys are in the menu under [color=%s][b]Esc[/b][/color]." \
			% [Rules.role_name(_my_role()).to_lower(), KEY_COLOR]
	else:
		var lesson: Dictionary = tutorial.lessons[tutorial.index]
		_count.text = "%s tutorial, %d of %d" % [Rules.role_name(_my_role()), tutorial.index + 1, tutorial.lessons.size()]
		_title.text = lesson["title"]
		_text.text = with_keys(lesson["text"])
		_keys.text = "Enter: next   Backspace: the one before"
		if tutorial.state == Tutorial.State.PRAISE:
			_title.text += "  -  well done!"
		elif tutorial.state == Tutorial.State.AGAIN:
			_title.text += "  -  once more!"
	_title.add_theme_color_override("font_color", Color8(52, 110, 40) if tutorial.state == Tutorial.State.PRAISE else UITheme.INK)
	_panel.reset_size()


func _process(delta: float) -> void:
	_panel.position.y = 66.0 if tutorial.objects.collapse_left >= 0.0 else 16.0 # (not over the bar of the collapse)
	_time += delta
	if _panel.size.y > _panel.get_combined_minimum_size().y: # (how high the text is, is known a frame late)
		_panel.reset_size()
	DevSettings.panel_rect = _panel.get_global_rect() if _after.visible and _panel.visible else Rect2()
	queue_redraw()


func _draw() -> void:
	var at := tutorial.target()
	if at == Vector2.INF or tutorial.me and Tutorial.apart(tutorial.me.position, at) < CLOSE: # (the keys show there now)
		return
	var spot := get_viewport().get_canvas_transform() * at
	var room := Rect2(Vector2.ZERO, size).grow(-EDGE)
	if room.has_point(spot):
		_arrow(spot + Vector2(0, -30.0 - 6.0 * absf(sin(_time * 4.0))), Vector2.DOWN)
		return
	var middle := size / 2.0
	var way := spot - middle
	var share := minf(room.size.x / 2.0 / maxf(absf(way.x), 1.0), room.size.y / 2.0 / maxf(absf(way.y), 1.0))
	var tip := middle + way * share
	if tip.y > size.y - 260.0 and tip.x < HUD_LEFT:
		tip.x = HUD_LEFT
	if _panel.get_rect().grow(20.0).has_point(tip):
		tip = Vector2(tip.x, _panel.get_rect().end.y + 40.0) if tip.x < tip.y * size.x / size.y else Vector2(_panel.get_rect().end.x + 40.0, tip.y)
	_arrow(tip, way.normalized())
	if tutorial.me:
		var text := "%d m" % roundi(Tutorial.apart(tutorial.me.position, at) / 2.5)
		var beside := tip - way.normalized() * (36.0 + 18.0 * absf(way.normalized().x)) + Vector2(-30, 6)
		draw_string_outline(get_theme_default_font(), beside, text, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, 5, ARROW_DARK)
		draw_string(get_theme_default_font(), beside, text, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, ARROW)


func _arrow(tip: Vector2, way: Vector2) -> void:
	for layer: Array in [[4.0, ARROW_DARK], [0.0, ARROW]]:
		var more: float = layer[0]
		var side := way.orthogonal() * (12.0 + more)
		var back := tip - way * (20.0 + more)
		draw_primitive(PackedVector2Array([tip + way * more * 1.5, back + side, back - side]),
			PackedColorArray([layer[1], layer[1], layer[1]]), PackedVector2Array())
