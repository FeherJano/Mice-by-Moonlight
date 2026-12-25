class_name InteractionHints
extends Control
## What this peer's character can do right here, on the thing or character it would do it
## to: the key and what it does ("Space: hook"), one below the other if there are more.
## The server works it out with the very checks the keys go through (MatchRules.hints()),
## so a hint that shows always works, and without one the key does nothing. One for healing
## also shows how far that is already: a bar and percents.
## Can be switched off in the settings.

const FONT_SIZE := 15
const ROW := 24.0
const PAD := 7.0
const GAP := 3.0 ## Pixels between two hints.
const ABOVE := 15.0 ## World pixels from the middle of a thing to its hints.
const ABOVE_CHARACTER := 24.0 ## The same for a character (its name is there too).
const EDGE := 8.0
const BAR := 70.0 ## Pixels: the bar of a heal.
const BACKING := Color(0.13, 0.09, 0.06, 0.82)

## Characters node of the game scene, set by game.gd.
var characters: Node
## Character id -> its hints: [actions, what they do, where, whose id (0: a thing), and for
## healing how far it is (0..1)] each.
var hints := {}

static var _names := {} # actions -> what is written on the key

var _bold: Font
var _drawn := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bold = get_theme_font("font", "SectionLabel")


func _process(_delta: float) -> void:
	var any := Settings.interaction_hints and not shown().is_empty()
	if any or _drawn:
		queue_redraw()
	_drawn = any


## The hints of the character this peer plays.
func shown() -> Array:
	return hints.get(Network.local_character_id(), [])


## The player has changed the keys.
static func forget_names() -> void:
	_names.clear()


## The keys of input actions as they are written: "interact+use_item" -> "E + Right mouse".
static func key_name(actions: String) -> String:
	if not _names.has(actions):
		var between := "+" if "+" in actions else "/"
		var keys: Array[String] = []
		for action in actions.split(between):
			var codes := KeyBinds.codes(action)
			keys.append(KeyBinds.code_name(codes[0] if codes[0] != "" else codes[1]))
		_names[actions] = (" %s " % between).join(keys)
	return _names[actions]


func _draw() -> void:
	if not Settings.interaction_hints or characters == null:
		return
	var view := get_viewport().get_canvas_transform()
	var groups := {} # where on the screen -> rows
	for hint: Array in shown():
		var at: Vector2 = hint[2]
		var above := ABOVE
		if hint[3] != 0:
			var character := characters.get_node_or_null(str(hint[3])) as PlayerCharacter
			if character == null:
				continue
			at = character.global_position
			above = ABOVE_CHARACTER
		groups.get_or_add((view * (at - Vector2(0.0, above))).round(), []).append(hint)
	var taken: Array[Rect2] = []
	for point: Vector2 in groups:
		var rows: Array = groups[point]
		var wide := 0.0
		for hint: Array in rows:
			wide = maxf(wide, _width(hint))
		var area := Rect2(point - Vector2(wide / 2.0, rows.size() * (ROW + GAP)), Vector2(wide, rows.size() * (ROW + GAP)))
		area.position = area.position.clamp(Vector2.ONE * EDGE, (size - area.size - Vector2.ONE * EDGE).max(Vector2.ONE * EDGE))
		for other in taken: # (two things side by side)
			if other.intersects(area):
				area.position.y = other.end.y
		taken.append(area)
		for k in rows.size():
			_draw_hint(rows[k], Vector2(area.get_center().x - _width(rows[k]) / 2.0, area.position.y + k * (ROW + GAP)).round())


func _text_width(text: String) -> float:
	return _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _width(hint: Array) -> float:
	return _text_width(key_name(hint[0])) + _text_width(": " + _label(hint)) + PAD * 3.5 + (BAR + PAD if hint.size() > 4 else 0.0)


static func _label(hint: Array) -> String:
	return "%s  %d%%" % [hint[1], roundi(hint[4] * 100.0)] if hint.size() > 4 else String(hint[1])


func _draw_hint(hint: Array, at: Vector2) -> void:
	var key := key_name(hint[0])
	var cap := Rect2(at + Vector2(2, 2), Vector2(_text_width(key) + PAD * 2.0, ROW - 4.0))
	draw_rect(Rect2(at, Vector2(_width(hint), ROW)), BACKING)
	draw_rect(cap, UITheme.DARK)
	draw_rect(Rect2(cap.position, cap.size - Vector2(0, 3)), UITheme.CREAM) # a key, seen from the front
	var line := at + Vector2(PAD + 2.0, ROW - 8.0)
	draw_string(_bold, line, key, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, UITheme.INK)
	draw_string(_bold, Vector2(cap.end.x + 4.0, line.y), ": " + _label(hint), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, UITheme.CREAM)
	if hint.size() > 4:
		var bar := Rect2(at + Vector2(_width(hint) - BAR - PAD, ROW / 2.0 - 4.0), Vector2(BAR, 8))
		draw_rect(bar, Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bar.position, Vector2(BAR * clampf(hint[4], 0.0, 1.0), bar.size.y)), UITheme.GOLD)
