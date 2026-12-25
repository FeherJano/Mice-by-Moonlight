class_name ChatBox
extends VBoxContainer
## The conversation of this session (Network.chat): in the lobby and beside the scores. Every
## box shows the same lines, and what is half written stays when the screen changes under it.

static var _draft := ""
static var _typing := false # the keyboard is (or was, when the screen changed) in the box

var _lines := RichTextLabel.new()
var _line := LineEdit.new()


## Only where there may be somebody to talk to.
static func has_company() -> bool:
	return not Network.training and not Network.test_mode


## True while something is being written on the screen of `node`: the keys are not the game's.
static func has_keyboard(node: Node) -> bool:
	return node.get_viewport().gui_get_focus_owner() is LineEdit


## A match begins: nobody is writing any more.
static func let_go() -> void:
	_typing = false


func _ready() -> void:
	var title := Label.new()
	title.text = "Chat"
	title.theme_type_variation = &"SectionLabel"
	add_child(title)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "ItemList"))
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(paper)
	_lines.scroll_following = true
	_lines.selection_enabled = true
	_lines.focus_mode = Control.FOCUS_NONE
	_lines.add_theme_color_override("default_color", UITheme.INK)
	paper.add_child(_lines)
	_line.placeholder_text = "Write to the others, Enter sends"
	_line.max_length = Network.CHAT_LENGTH
	_line.keep_editing_on_text_submit = true
	_line.text_changed.connect(func(text: String) -> void: _draft = text)
	_line.text_submitted.connect(_send)
	add_child(_line)
	Network.chat_changed.connect(_refresh)
	visibility_changed.connect(_take_over)
	_refresh()
	_take_over()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_typing = _line.has_focus()


## This box is the one to write in now: go on where the last one was left.
func _take_over() -> void:
	if not is_visible_in_tree():
		return
	_line.text = _draft
	_line.caret_column = _draft.length()
	if _typing:
		_line.grab_focus.call_deferred()


func _send(text: String) -> void:
	Network.say(text)
	_line.clear()
	_draft = ""


func _refresh() -> void:
	_lines.clear()
	for entry: Dictionary in Network.chat:
		if _lines.get_total_character_count() > 0:
			_lines.newline()
		if entry["name"] == "": # (what happened, not said by anyone)
			_lines.push_color(UITheme.MUTED)
			_lines.add_text(entry["text"])
			_lines.pop()
			continue
		_lines.push_color(UITheme.BROWN)
		_lines.add_text(entry["name"] + ": ")
		_lines.pop()
		_lines.add_text(entry["text"]) # (as it is: no formatting codes)
