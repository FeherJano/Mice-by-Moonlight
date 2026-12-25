class_name Spectator
extends Control
## A mouse that escaped or died watches those still in the match: the camera, the fog and
## the HUD follow one of them (Network.view_id()), A and D (or a click) change to another.
## Nothing goes to the watched one, and one cannot talk during the match.

const WAIT := 2.5 ## Seconds one still looks at one's own end, and then at that of each one watched.

## Characters node of the game scene, set by game.gd.
var characters: Node
## The match is over: the view stays where it is.
var over := false

var _out := 0.0 # seconds since one's own end
var _gone := 0.0 # and since that of the one watched
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = get_theme_font("font", "SectionLabel")


func _exit_tree() -> void:
	Network.watched_id = 0


## Those `me` can watch, by id.
static func mates(me: PlayerCharacter, all: Node) -> Array[PlayerCharacter]:
	var list: Array[PlayerCharacter] = []
	for node in all.get_children():
		var other := node as PlayerCharacter
		if other != me and other.role == me.role and other.is_in_play() and not other.is_queued_for_deletion():
			list.append(other)
	list.sort_custom(func(a: PlayerCharacter, b: PlayerCharacter) -> bool: return a.peer_id < b.peer_id)
	return list


func _process(delta: float) -> void:
	queue_redraw()
	var me := characters.get_node_or_null(str(Network.local_character_id())) as PlayerCharacter if characters else null
	if over or me == null or Network.test_mode and DevSettings.overview or Cheats.overview:
		return
	if me.is_in_play():
		_out = 0.0
		if Network.watched_id != 0: # (a dev test: brought back, or another one controlled)
			_look_through(me)
		return
	_out += delta
	if _out < WAIT:
		return
	var list := mates(me, characters)
	if list.is_empty():
		return # (the match ends now)
	var at := list.find_custom(func(c: PlayerCharacter) -> bool: return c.peer_id == Network.watched_id)
	if at < 0:
		_gone += delta
		if Network.watched_id == 0 or _gone >= WAIT:
			_look_through(list[0])
		return
	_gone = 0.0
	if PauseMenu.is_open or ChatBox.has_keyboard(self):
		return
	var step := int(Input.is_action_just_pressed("move_right") or Input.is_action_just_pressed("attack")) \
		- int(Input.is_action_just_pressed("move_left"))
	if step != 0 and list.size() > 1:
		_look_through(list[posmod(at + step, list.size())])


func _look_through(who: PlayerCharacter) -> void:
	Network.watched_id = 0 if who.peer_id == Network.local_character_id() else who.peer_id
	_gone = 0.0
	for node in characters.get_children():
		(node.get_node("Camera2D") as Camera2D).enabled = node == who
	var camera: Camera2D = who.get_node("Camera2D")
	camera.make_current()
	who._fit_camera()


## The one watched, or null.
func watched() -> PlayerCharacter:
	return characters.get_node_or_null(str(Network.watched_id)) as PlayerCharacter if characters and Network.watched_id != 0 else null


func _draw() -> void:
	var who := watched()
	if who == null or over:
		return
	var me := characters.get_node_or_null(str(Network.local_character_id())) as PlayerCharacter
	var many := me != null and mates(me, characters).size() > 1
	var text := "Watching %s" % who.display_name
	var wide := maxf(_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 62.0, 230.0)
	var box := Rect2((size.x - wide) / 2.0, size.y - 206.0, wide, 58.0 if many else 40.0)
	draw_rect(box, MatchHUD.BACKING)
	draw_texture_rect(MatchHUD.icon_texture(MatchHUD.state_of(who)), Rect2(box.position + Vector2(8, 6), Vector2.ONE * 28.0), false)
	draw_string(_font, box.position + Vector2(46, 27), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UITheme.CREAM)
	if many:
		draw_string(_font, box.position + Vector2(0, 50), "%s / %s: another mouse" % [InteractionHints.key_name("move_left"), InteractionHints.key_name("move_right")],
			HORIZONTAL_ALIGNMENT_CENTER, wide, 13, UITheme.CREAM)
