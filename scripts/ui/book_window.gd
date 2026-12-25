class_name BookWindow
extends Control
## A large window to read in, with the chapters on the left: the rule book (RuleBook) and the
## statistics (StatsPage).

var _text := RichTextLabel.new()
var _chapters := VBoxContainer.new()
var _buttons := HBoxContainer.new() ## Under it all: "Close", and what an heir adds.


## (An heir says these.)
func _title() -> String:
	return ""


## title -> text
func _pages() -> Dictionary:
	return {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var window := PanelContainer.new()
	window.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 28)
	add_child(window)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	window.add_child(box)
	box.add_child(UITheme.title(_title()))
	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	box.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x = 230
	body.add_child(scroll)
	_chapters.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_chapters)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "ItemList"))
	paper.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(paper)
	_text.bbcode_enabled = true
	_text.add_theme_color_override("default_color", UITheme.INK)
	_text.add_theme_font_size_override("normal_font_size", 18)
	_text.add_theme_font_size_override("bold_font_size", 18)
	_text.add_theme_constant_override("line_separation", 4)
	_text.add_theme_font_override("bold_font", get_theme_font("font", "SectionLabel"))
	var margin := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	margin.add_child(_text)
	paper.add_child(margin)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size.x = 170
	close.pressed.connect(queue_free)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 12)
	_buttons.add_child(close)
	box.add_child(_buttons)
	_fill()


## Lists the chapters and opens the first.
func _fill() -> void:
	for old in _chapters.get_children():
		_chapters.remove_child(old)
		old.queue_free()
	var group := ButtonGroup.new()
	var pages := _pages()
	for title: String in pages:
		var button := Button.new()
		button.text = title
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_show.bind(title, pages[title]))
		_chapters.add_child(button)
	(_chapters.get_child(0) as Button).button_pressed = true
	_show(pages.keys()[0], pages.values()[0])


func _show(title: String, text: String) -> void:
	_text.text = "[font_size=28][b]%s[/b][/font_size]\n\n%s" % [title, text]
	_text.scroll_to_line(0)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
