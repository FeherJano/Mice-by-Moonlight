class_name UITheme
extends RefCounted
## The game's look for every window, button and field: light brown wood and
## beige paper in pixel art (assets/ui, made by tools/make_ui.py). Saved as the
## project's default theme, assets/ui/theme.tres (tools/save_ui_theme.gd), so
## every Control in every scene uses it.
##
## Type variations for special places:
## - HeaderLabel: a window's title (bold, large).
## - SectionLabel: a heading inside a window (bold, brown).
## - HintLabel: small, muted text (help lines, status).
## - HudPanel: a see-through window over the game (HUD, dev menu, editor).
## - HudLabel: light text with a dark outline, straight over the map.
## - TitleRibbon: the dark wooden band behind a window's title.

const ROOT := "res://assets/ui/"
const SCALE := 2 # the pieces are drawn twice as large as their pixel art

const INK := Color8(52, 36, 24)
const DARK := Color8(96, 66, 42)
const BROWN := Color8(138, 98, 62)
const MUTED := Color8(130, 108, 84)
const CREAM := Color8(246, 236, 212)
const GOLD := Color8(232, 184, 92)

static var _theme: Theme
static var _compact: Theme


static func build() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	var regular: Font = load("res://assets/fonts/Raleway-Regular.ttf")
	var bold: Font = load("res://assets/fonts/Raleway-Bold.ttf")
	t.default_font = regular
	t.default_font_size = 16
	_style_windows(t)
	_style_text(t, bold)
	_style_buttons(t, bold)
	_style_check_boxes(t)
	_style_fields(t)
	_style_popups(t)
	_style_bars(t)
	_theme = t
	return t


## Windows.
static func _style_windows(t: Theme) -> void:
	var window := _box("window", 8, Vector4(14, 12, 14, 14))
	var hud := _box("window_hud", 8, Vector4(12, 10, 12, 12))
	for type in ["PanelContainer", "Panel"]:
		t.set_stylebox("panel", type, window)
	t.set_type_variation("HudPanel", "PanelContainer")
	t.set_stylebox("panel", "HudPanel", hud)
	t.set_type_variation("TitleRibbon", "PanelContainer")
	t.set_stylebox("panel", "TitleRibbon", _box("ribbon", Vector4(8, 4, 8, 4), Vector4(18, 4, 18, 6)))


## Text.
static func _style_text(t: Theme, bold: Font) -> void:
	t.set_color("font_color", "Label", INK)
	t.set_type_variation("HeaderLabel", "Label")
	t.set_font("font", "HeaderLabel", bold)
	t.set_font_size("font_size", "HeaderLabel", 30)
	t.set_color("font_color", "HeaderLabel", CREAM)
	t.set_color("font_shadow_color", "HeaderLabel", Color(INK, 0.9))
	t.set_constant("shadow_offset_x", "HeaderLabel", 2)
	t.set_constant("shadow_offset_y", "HeaderLabel", 2)
	t.set_type_variation("SectionLabel", "Label")
	t.set_font("font", "SectionLabel", bold)
	t.set_color("font_color", "SectionLabel", BROWN)
	t.set_type_variation("HintLabel", "Label")
	t.set_font_size("font_size", "HintLabel", 13)
	t.set_color("font_color", "HintLabel", MUTED)
	t.set_type_variation("HudLabel", "Label")
	t.set_color("font_color", "HudLabel", CREAM)
	t.set_color("font_outline_color", "HudLabel", INK)
	t.set_constant("outline_size", "HudLabel", 5)


## Buttons (and the buttons that open a list).
static func _style_buttons(t: Theme, bold: Font) -> void:
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, _box("button_normal", 5, Vector4(12, 6, 12, 8)))
		t.set_stylebox("hover", type, _box("button_hover", 5, Vector4(12, 6, 12, 8)))
		t.set_stylebox("pressed", type, _box("button_pressed", 5, Vector4(12, 8, 12, 6)))
		t.set_stylebox("hover_pressed", type, _box("button_pressed", 5, Vector4(12, 8, 12, 6)))
		t.set_stylebox("disabled", type, _box("button_disabled", 5, Vector4(12, 6, 12, 8)))
		t.set_stylebox("focus", type, _box("focus", 5, Vector4.ZERO))
		t.set_color("font_color", type, INK)
		t.set_color("font_hover_color", type, INK)
		t.set_color("font_pressed_color", type, INK)
		t.set_color("font_hover_pressed_color", type, INK)
		t.set_color("font_focus_color", type, INK)
		t.set_color("font_disabled_color", type, MUTED)
		t.set_font("font", type, bold)
	t.set_icon("arrow", "OptionButton", _texture("arrow_down"))
	# Number fields: the brown arrows.
	for state in ["", "_hover", "_pressed", "_disabled"]:
		t.set_icon("up" + state, "SpinBox", _texture("arrow_up"))
		t.set_icon("down" + state, "SpinBox", _texture("arrow_down"))
	t.set_constant("buttons_width", "SpinBox", 20)
	t.set_constant("field_and_buttons_separation", "SpinBox", 4)
	t.set_constant("arrow_margin", "OptionButton", 10)


## Check boxes and radio items: no box behind, the icon is the box.
static func _style_check_boxes(t: Theme) -> void:
	for type in ["CheckBox", "CheckButton"]:
		var empty := StyleBoxEmpty.new()
		empty.set_content_margin_all(3)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			t.set_stylebox(state, type, empty)
		t.set_color("font_color", type, INK)
		t.set_color("font_hover_color", type, DARK)
		t.set_color("font_pressed_color", type, INK)
		t.set_color("font_hover_pressed_color", type, DARK)
		t.set_color("font_focus_color", type, INK)
		t.set_color("font_disabled_color", type, MUTED)
		t.set_constant("h_separation", type, 8)
	t.set_icon("checked", "CheckBox", _texture("check_on"))
	t.set_icon("unchecked", "CheckBox", _texture("check_off"))
	t.set_icon("radio_checked", "CheckBox", _texture("radio_on"))
	t.set_icon("radio_unchecked", "CheckBox", _texture("radio_off"))
	t.set_icon("checked_disabled", "CheckBox", _texture("check_on"))
	t.set_icon("unchecked_disabled", "CheckBox", _texture("check_off"))


## Fields.
static func _style_fields(t: Theme) -> void:
	t.set_stylebox("normal", "LineEdit", _box("field", 4, Vector4(10, 6, 10, 6)))
	t.set_stylebox("focus", "LineEdit", _box("field_focus", 4, Vector4(10, 6, 10, 6)))
	t.set_stylebox("read_only", "LineEdit", _box("field", 4, Vector4(10, 6, 10, 6)))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", MUTED)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_color("selection_color", "LineEdit", Color(GOLD, 0.6))
	t.set_stylebox("panel", "ItemList", _box("field", 4, Vector4(6, 6, 6, 6)))
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("selected", "ItemList", _box("item_selected", 3, Vector4(4, 2, 4, 2)))
	t.set_stylebox("selected_focus", "ItemList", _box("item_selected", 3, Vector4(4, 2, 4, 2)))
	t.set_stylebox("hovered", "ItemList", _box("item_hover", 3, Vector4(4, 2, 4, 2)))
	t.set_stylebox("cursor", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "ItemList", StyleBoxEmpty.new())
	t.set_color("font_color", "ItemList", INK)
	t.set_color("font_hovered_color", "ItemList", INK)
	t.set_color("font_selected_color", "ItemList", INK)
	t.set_color("guide_color", "ItemList", Color(0, 0, 0, 0))


## Lists that pop up (option buttons), tooltips.
static func _style_popups(t: Theme) -> void:
	t.set_stylebox("panel", "PopupMenu", _box("popup", 4, Vector4(6, 6, 6, 6)))
	t.set_stylebox("hover", "PopupMenu", _box("item_hover", 3, Vector4(6, 2, 6, 2)))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_color("font_disabled_color", "PopupMenu", MUTED)
	t.set_icon("radio_checked", "PopupMenu", _texture("radio_on"))
	t.set_icon("radio_unchecked", "PopupMenu", _texture("radio_off"))
	t.set_icon("checked", "PopupMenu", _texture("check_on"))
	t.set_icon("unchecked", "PopupMenu", _texture("check_off"))
	t.set_constant("v_separation", "PopupMenu", 6)
	var line := StyleBoxLine.new() # (headings in a list: a small word in a thin line)
	line.color = Color(MUTED, 0.6)
	line.thickness = 1
	for side in ["labeled_separator_left", "labeled_separator_right", "separator"]:
		t.set_stylebox(side, "PopupMenu", line)
	t.set_font_size("font_separator_size", "PopupMenu", 13)
	t.set_color("font_separator_color", "PopupMenu", MUTED)
	t.set_stylebox("panel", "TooltipPanel", _box("tooltip", 4, Vector4(8, 5, 8, 5)))
	t.set_color("font_color", "TooltipLabel", INK)


## Sliders, bars, scroll bars, separators.
static func _style_bars(t: Theme) -> void:
	t.set_stylebox("slider", "HSlider", _box("track", 4, Vector4(0, 4, 0, 4)))
	t.set_stylebox("grabber_area", "HSlider", _box("track_fill", 3, Vector4(0, 4, 0, 4)))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box("track_fill", 3, Vector4(0, 4, 0, 4)))
	t.set_icon("grabber", "HSlider", _texture("grabber"))
	t.set_icon("grabber_highlight", "HSlider", _texture("grabber_hover"))
	t.set_stylebox("background", "ProgressBar", _box("track", 4, Vector4(2, 2, 2, 2)))
	t.set_stylebox("fill", "ProgressBar", _box("progress_fill", 3, Vector4(2, 2, 2, 2)))
	t.set_color("font_color", "ProgressBar", INK)
	for bar in ["VScrollBar", "HScrollBar"]: # (as thick as twice this padding)
		var padding := Vector4(8, 8, 8, 8)
		t.set_stylebox("scroll", bar, _box("track", 4, padding))
		t.set_stylebox("scroll_focus", bar, _box("track", 4, padding))
		t.set_stylebox("grabber", bar, _box("scroll_grabber", 3, padding))
		t.set_stylebox("grabber_highlight", bar, _box("scroll_grabber_hover", 3, padding))
		t.set_stylebox("grabber_pressed", bar, _box("scroll_grabber_hover", 3, padding))
	t.set_constant("scrollbar_h_separation", "ScrollContainer", 8)
	var line := StyleBoxTexture.new()
	line.texture = _texture("separator")
	line.texture_margin_top = 2
	line.texture_margin_bottom = 2
	line.content_margin_top = 4
	line.content_margin_bottom = 4
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)


## A nine-patch style box from piece `name`: `margin` art pixels kept at each
## edge (a number, or left, top, right, bottom), `content` the padding inside.
static func _box(name: String, margin: Variant, content: Vector4) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = _texture(name)
	var m: Vector4 = margin if margin is Vector4 else Vector4(margin, margin, margin, margin)
	box.texture_margin_left = m.x * SCALE
	box.texture_margin_top = m.y * SCALE
	box.texture_margin_right = m.z * SCALE
	box.texture_margin_bottom = m.w * SCALE
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return box


static func _texture(name: String) -> Texture2D:
	return load(ROOT + name + ".png")


## For dense windows (dev menu, map editor): smaller text and icons. Set it as
## the window's theme; everything else comes from the project's theme.
static func compact() -> Theme:
	if _compact:
		return _compact
	var t := Theme.new()
	t.default_font_size = 13
	t.set_icon("checked", "CheckBox", _texture("check_on_small"))
	t.set_icon("unchecked", "CheckBox", _texture("check_off_small"))
	t.set_icon("checked_disabled", "CheckBox", _texture("check_on_small"))
	t.set_icon("unchecked_disabled", "CheckBox", _texture("check_off_small"))
	t.set_icon("radio_checked", "CheckBox", _texture("radio_on_small"))
	t.set_icon("radio_unchecked", "CheckBox", _texture("radio_off_small"))
	t.set_icon("radio_checked", "PopupMenu", _texture("radio_on_small"))
	t.set_icon("radio_unchecked", "PopupMenu", _texture("radio_off_small"))
	t.set_icon("arrow", "OptionButton", _texture("arrow_down_small"))
	t.set_icon("grabber", "HSlider", _texture("grabber_small"))
	t.set_icon("grabber_highlight", "HSlider", _texture("grabber_hover_small"))
	for state in ["", "_hover", "_pressed", "_disabled"]:
		t.set_icon("up" + state, "SpinBox", _texture("arrow_up_small"))
		t.set_icon("down" + state, "SpinBox", _texture("arrow_down_small"))
	var button_margins := Vector4(8, 4, 8, 6)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, _box("button_normal", 5, button_margins))
		t.set_stylebox("hover", type, _box("button_hover", 5, button_margins))
		t.set_stylebox("pressed", type, _box("button_pressed", 5, Vector4(8, 6, 8, 4)))
		t.set_stylebox("hover_pressed", type, _box("button_pressed", 5, Vector4(8, 6, 8, 4)))
		t.set_stylebox("disabled", type, _box("button_disabled", 5, button_margins))
	# A theme's Button boxes would win over the project theme's CheckBox ones
	# (CheckBox inherits Button): no box behind check boxes here either.
	for type in ["CheckBox", "CheckButton"]:
		var empty := StyleBoxEmpty.new()
		empty.set_content_margin_all(2)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			t.set_stylebox(state, type, empty)
	t.set_constant("separation", "VBoxContainer", 4)
	t.set_constant("separation", "HBoxContainer", 6)
	t.set_constant("h_separation", "CheckBox", 5)
	t.set_constant("v_separation", "PopupMenu", 3)
	_compact = t
	return t


## A window title: the name on a dark wooden ribbon, centred.
static func title(text: String) -> Control:
	var ribbon := PanelContainer.new()
	ribbon.theme_type_variation = &"TitleRibbon"
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := Label.new()
	label.theme_type_variation = &"HeaderLabel"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.add_child(label)
	return ribbon
