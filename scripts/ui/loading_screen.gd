class_name LoadingScreen
extends CanvasLayer
## Covers the change to a scene that takes a while (Network._goto()): a bar with the cat
## after the mouse along it, and a tip. It stays until there is something to see: in a match
## until everyone has loaded and this player's character is there. It also covers the wait
## for a game one joins (wait_for()).
##
## Building a map keeps the main thread busy, so no frame is drawn by itself meanwhile. The
## code that takes long calls LoadTick.tick() now and then, which draws one. Only what goes to the
## rendering server at once shows in it (places, colours; not a new text or picture), so
## every picture of the runners is a sprite of its own.

const BACKGROUND := Color(0.02, 0.02, 0.04)
const BAR := Vector2(560, 10) ## Pixels.
const FRAME_GAP := 45 ## Milliseconds between two frames drawn by _tick().
const STEP_TIME := 90 ## Milliseconds a step of the runners lasts.
const FIRST_GUESS := 3.0 ## Seconds a scene takes to load, until it is known.
const FADE_TIME := 0.3
const WAITING_AFTER := 0.4 ## Seconds loaded without a character before it says what it waits for.
const TIPS: Array[String] = [
	"Running leaves scratch marks. Walk or crouch when the cat has lost you.",
	"Look at what lies in a chest before you take it: an empty item is no use.",
	"A pallet dropped on the cat stuns it, and it hardly sees for a while.",
	"Hold a flashlight on the bright point round the cat's head to blind it.",
	"The closer the cat, the louder your heartbeat.",
	"A toy mouse leaves the same tracks as a real one.",
	"Soft socks make fast vaults silent, but that wears them out.",
	"Great skill checks get a generator done sooner. Failed ones tell the cat where you are.",
	"Crouch close behind a low wall and the cat looks right over you.",
	"A common medkit is good for one whole heal, an epic one for three.",
]

var _root: Control
var _title: Label
var _tip: Label
var _track: Node2D
var _fill: Sprite2D
var _mouse: Array[Node2D] = []
var _cat: Array[Node2D] = []
var _began := 0 # milliseconds, when it opened
var _last_drawn := 0
var _took := {} # what was loaded -> seconds it took the last time
var _what := ""
var _progress := 0.0
var _loaded_for := -1.0 # seconds since the scene is there (-1: not yet)
var _ready_frames := 0
var _give_up := Callable() # what Esc does while it waits for something other than a scene


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var back := ColorRect.new()
	back.color = BACKGROUND
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(back)
	_title = _label(&"HeaderLabel", -96.0)
	_tip = _label(&"HudLabel", 56.0)
	_track = Node2D.new()
	_root.add_child(_track)
	_track.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_strip(BAR + Vector2(8, 8), Vector2(-4, -4), UITheme.DARK)
	_strip(BAR, Vector2.ZERO, UITheme.INK)
	_fill = _strip(BAR, Vector2.ZERO, UITheme.GOLD)
	_cat = _runner("cat_run", 48)
	_mouse = _runner("mouse_run", 32)
	LoadTick.listener = _tick
	_root.resized.connect(_lay_out)
	_lay_out()
	hide()


func _label(variation: StringName, down: float) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	label.anchor_top = 0.5
	label.anchor_bottom = 0.5
	label.offset_top = down
	label.offset_bottom = down + 30.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(label)
	return label


## A bar of one colour: a white pixel, stretched.
func _strip(area: Vector2, at: Vector2, color: Color) -> Sprite2D:
	var pixel := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	var strip := Sprite2D.new()
	strip.texture = ImageTexture.create_from_image(pixel)
	strip.centered = false
	strip.position = at
	strip.scale = area
	strip.modulate = color
	_track.add_child(strip)
	return strip


## The four steps of a character running to the right, one node each.
func _runner(sheet: String, side: int) -> Array[Node2D]:
	var steps: Array[Node2D] = []
	for step in 4:
		var sprite := Sprite2D.new()
		sprite.scale = Vector2(2, 2)
		sprite.texture = SpriteBank.texture("characters/%s.png" % sheet)
		sprite.region_enabled = true
		sprite.region_rect = Rect2(side * step, 0, side, side)
		_track.add_child(sprite)
		steps.append(sprite)
	return steps


func _lay_out() -> void:
	_track.position = ((_root.size - BAR) / 2.0).round()


## Shows it, for loading `what` ("title" is what it says).
func open(what: String, title: String) -> void:
	_what = what
	_title.text = title
	_tip.text = TIPS.pick_random()
	_began = Time.get_ticks_msec()
	_last_drawn = _began
	_loaded_for = -1.0
	_ready_frames = 0
	_progress = 0.0
	_give_up = Callable()
	_root.modulate.a = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_place()
	show()


## Shows it while waiting for something of unknown length; Esc calls `give_up`. It ends with
## the next scene.
func wait_for(title: String, give_up: Callable) -> void:
	open("", title)
	_tip.text = "Esc: cancel"
	_give_up = give_up


## The next scene, which loads at once, ends the waiting.
func end_waiting() -> void:
	_give_up = Callable()


func is_open() -> bool:
	return visible


## Called by what takes long while loading: draws the screen again if it is time.
func _tick() -> void:
	if not visible or _loaded_for >= 0.0 or _give_up.is_valid() or DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec()
	if now - _last_drawn < FRAME_GAP:
		return
	_place()
	RenderingServer.force_draw()
	_last_drawn = Time.get_ticks_msec()


## How far along it is, by the time it took before.
func _place() -> void:
	var spent := (Time.get_ticks_msec() - _began) / 1000.0
	if _give_up.is_valid(): # (nobody knows how long: round and round)
		_progress = 0.0
		spent = fmod(spent, FIRST_GUESS)
	var guess: float = _took.get(_what, FIRST_GUESS)
	# (Later than expected it goes on, slower and slower.)
	_progress = maxf(_progress, 1.0 if _loaded_for >= 0.0 else minf(spent / guess, 0.9) * 0.9 + 0.19 * (1.0 - exp(-maxf(spent / guess - 0.9, 0.0))))
	_fill.scale = Vector2(maxf(BAR.x * _progress, 0.01), BAR.y)
	var step := int(Time.get_ticks_msec() / STEP_TIME) % 4
	for k in 4:
		_mouse[k].position = Vector2(BAR.x * _progress, -26.0).round()
		_cat[k].position = Vector2(BAR.x * _progress - 104.0, -30.0).round()
		_mouse[k].modulate.a = 1.0 if k == step else 0.0
		_cat[k].modulate.a = 1.0 if k == step else 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_place()
	var scene := get_tree().current_scene
	if scene == null or _give_up.is_valid():
		return
	if _loaded_for < 0.0:
		_loaded_for = 0.0
		_took[_what] = (Time.get_ticks_msec() - _began) / 1000.0
	_loaded_for += delta
	if scene.has_method("is_loaded") and not scene.is_loaded():
		if _loaded_for > WAITING_AFTER:
			_title.text = "Waiting for the other players..."
			_tip.text = "Esc: leave"
		return
	_ready_frames += 1
	if _ready_frames < 3: # (the first ones take longer)
		return
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.modulate.a -= delta / FADE_TIME
	if _root.modulate.a <= 0.0 or DisplayServer.get_name() == "headless":
		_root.mouse_filter = Control.MOUSE_FILTER_STOP
		hide()


func _input(event: InputEvent) -> void:
	if not visible or _ready_frames > 0:
		return
	if event.is_action_pressed("ui_cancel"):
		if _give_up.is_valid():
			_give_up.call()
			hide()
		elif _loaded_for > WAITING_AFTER:
			Network.leave()
	if event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
