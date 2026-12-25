class_name StartCountdown
extends Control
## The countdown before a match (PlayerCharacter.start_wait): 3, 2, 1, GO! in the middle
## of the screen. In a chase the cat starts later: its own countdown is longer, and the
## mouse sees how long its head start still lasts.

const GO_TIME := 0.8 ## Seconds GO! stays.

var characters: Node

var _bold: Font
var _number := 0 # shown last, 0: none
var _go_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bold = get_theme_font("font", "SectionLabel")


func _process(delta: float) -> void:
	_go_left = maxf(_go_left - delta, 0.0)
	var me := _me()
	var number := ceili(me.start_wait) if me else 0
	if number != _number:
		if number > 0:
			SoundBoard.ui_from(self, "skill_warning", -8.0)
		elif me:
			SoundBoard.ui_from(self, "skill_great", -4.0)
			_go_left = GO_TIME
		_number = number
	queue_redraw()


func _me() -> PlayerCharacter:
	return characters.get_node_or_null(str(Network.local_character_id())) as PlayerCharacter if characters else null


## The line under the number, or alone while one's own countdown is over.
func caption() -> String:
	var me := _me()
	if me == null:
		return ""
	if me.start_wait > 0.0:
		if Network.is_infection():
			return "The mice get a head start" if me.role == Rules.Role.CAT else "Run and hide!"
		if not Network.is_chase():
			return "Get ready!"
		return "The mouse gets a head start" if me.role == Rules.Role.CAT else "Run when it starts!"
	if me.role == Rules.Role.MOUSE:
		for node in characters.get_children():
			var other := node as PlayerCharacter
			if other.role == Rules.Role.CAT and other.start_wait > 0.0:
				return "The cat starts in %d" % ceili(other.start_wait)
	return ""


func _draw() -> void:
	var middle := size / 2.0 - Vector2(0, size.y * 0.2)
	var big := str(_number) if _number > 0 else "GO!" if _go_left > 0.0 else ""
	if big != "":
		_line(big, middle, 96, UITheme.CREAM if _number > 0 else Color(0.65, 0.9, 0.6))
	var small := caption()
	if small != "":
		_line(small, middle + Vector2(0, 44), 24, UITheme.CREAM)


func _line(text: String, at: Vector2, font_size: int, color: Color) -> void:
	var wide := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from := (at - Vector2(wide / 2.0, 0)).round()
	draw_string_outline(_bold, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(font_size / 8, 6), Color(0.08, 0.05, 0.04, 0.9))
	draw_string(_bold, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
