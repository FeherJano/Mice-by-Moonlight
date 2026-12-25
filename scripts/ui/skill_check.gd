class_name SkillCheckUI
extends Control
## Skill check minigames, played in the middle of the screen while repairing,
## healing or struggling on the hook. Each starts with a short "!" warning.
##
## - RING: a needle sweeps once around a ring; press Space while it is in the white
##   arc. The first part of the arc (bright) is a great result.
## - ARROWS: type the four directions shown (WASD or the arrow keys) in order;
##   fast and without a mistake is great, a wrong key fails.
## - SLIDER: a marker slides back and forth twice; press Space while it is in the
##   zone. The centre of the zone is great.
## While a check runs, its keys belong to it: PlayerInput stops moving and vaulting
## (see capturing()).

enum Kind { RING, ARROWS, SLIDER }
enum Result { FAIL, GOOD, GREAT } # same values as MatchRules.Result

const WARNING_TIME := 0.45
const DROPPED_MSEC := 400
const RING_RADIUS := 46.0
const RING_PERIOD := 1.1 ## Seconds per sweep.
const RING_ZONE := 50.0 ## Degrees.
const RING_GREAT := 12.0
const ARROWS_COUNT := 4
const ARROWS_TIME := 2.6
const ARROWS_GREAT_SHARE := 0.55 ## Finished within this share of the time: great.
const SLIDER_WIDTH := 260.0
const SLIDER_PASS := 0.75 ## Seconds per pass.
const SLIDER_ZONE := 40.0
const SLIDER_GREAT := 10.0
const COLOR_FRAME := Color(1, 1, 1, 0.85)
const COLOR_GREAT := Color(1.0, 0.95, 0.45)
const COLOR_NEEDLE := Color(0.95, 0.25, 0.2)
const ARROW_VECTORS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]

## True while a check is on screen or was answered this frame.
static var active := false
## Dev: the answer bots give (a Result), or -1 for a random one.
static var bot_result := -1
static var _released_frame := -1
static var _dropped_at := -DROPPED_MSEC

var _kind := Kind.RING
var _zone := 1.0 # how much of the usual there is to hit (the arrows: time to type them)
var _answer: Callable
var _time := 0.0
var _zone_start := 0.0
var _sequence: Array[int] = []
var _typed := 0
var _flash := ""
var _flash_time := 0.0


## True while the check's keys must not reach the character (also on the frame it ended).
static func capturing() -> bool:
	return active or Engine.get_process_frames() <= _released_frame + 1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## Starts a check; `answer` is called once with a Result. `zone`: 1 as usual, less is harder.
func start(kind: int, zone: float, answer: Callable) -> void:
	if active:
		_finish(Result.FAIL) # a new check replaces an unanswered one
	_kind = kind
	_zone = zone
	_answer = answer
	_time = -WARNING_TIME
	_typed = 0
	_sequence.clear()
	match _kind:
		Kind.RING:
			_zone_start = randf_range(110.0, 290.0)
		Kind.ARROWS:
			for i in ARROWS_COUNT:
				_sequence.append(randi_range(0, 3))
		Kind.SLIDER:
			_zone_start = randf_range(SLIDER_ZONE, SLIDER_WIDTH - SLIDER_ZONE * 2.0)
	active = true
	visible = true
	SoundBoard.ui_from(self, "skill_warning")
	if Network.bot_mode or (DevSettings.active() and DevSettings.auto_skill_checks):
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if active and _answer == answer: # (not one that came after it)
				_finish(bot_result if bot_result >= 0 else [Result.FAIL, Result.GOOD, Result.GOOD, Result.GOOD, Result.GREAT].pick_random()))


## Its job is over (done by now, or given up): it goes away and counts for nothing.
func drop() -> void:
	if not active:
		return
	active = false
	visible = false
	_flash_time = 0.0
	_answer = Callable()
	_dropped_at = Time.get_ticks_msec()


## True for a moment after one went away unasked: the press meant for it is not a vault.
static func just_dropped() -> bool:
	return Time.get_ticks_msec() - _dropped_at < DROPPED_MSEC


func _process(delta: float) -> void:
	if _flash_time > 0.0:
		_flash_time -= delta
		queue_redraw()
	if not active:
		if _flash_time <= 0.0 and visible:
			visible = false
		return
	_time += delta
	if _time >= 0.0:
		match _kind:
			Kind.RING:
				if _needle_degrees() > _zone_start + RING_ZONE * _zone + 8.0:
					_finish(Result.FAIL)
			Kind.ARROWS:
				if _time > _arrows_time():
					_finish(Result.FAIL)
			Kind.SLIDER:
				if _time > SLIDER_PASS * 2.0:
					_finish(Result.FAIL)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not active or not event.is_pressed() or event.is_echo():
		return
	if _time < 0.0:
		if event.is_action("vault") or _arrow_of(event) >= 0:
			get_viewport().set_input_as_handled() # too early: ignored, not a fail
		return
	match _kind:
		Kind.RING:
			if event.is_action("vault"):
				var degrees := _needle_degrees() - _zone_start
				_finish(Result.GREAT if degrees >= 0.0 and degrees <= RING_GREAT * _zone
					else Result.GOOD if degrees >= 0.0 and degrees <= RING_ZONE * _zone else Result.FAIL)
		Kind.SLIDER:
			if event.is_action("vault"):
				var x := _slider_x() - _zone_start
				var middle := SLIDER_ZONE * _zone / 2.0
				_finish(Result.GREAT if absf(x - middle) <= SLIDER_GREAT * _zone / 2.0
					else Result.GOOD if x >= 0.0 and x <= SLIDER_ZONE * _zone else Result.FAIL)
		Kind.ARROWS:
			var arrow := _arrow_of(event)
			if arrow < 0:
				return
			if arrow != _sequence[_typed]:
				_finish(Result.FAIL)
			else:
				_typed += 1
				if _typed == _sequence.size():
					_finish(Result.GREAT if _time <= _arrows_time() * ARROWS_GREAT_SHARE else Result.GOOD)
	get_viewport().set_input_as_handled()


func _arrow_of(event: InputEvent) -> int:
	for i in 4:
		if event.is_action(["move_up", "move_right", "move_down", "move_left"][i]):
			return i
	return -1


func _arrows_time() -> float:
	return ARROWS_TIME * lerpf(0.45, 1.0, _zone)


func _needle_degrees() -> float:
	return maxf(_time, 0.0) / RING_PERIOD * 360.0


func _slider_x() -> float:
	var phase := fmod(maxf(_time, 0.0) / SLIDER_PASS, 2.0)
	return (phase if phase <= 1.0 else 2.0 - phase) * SLIDER_WIDTH


func _finish(result: int) -> void:
	active = false
	_released_frame = Engine.get_process_frames()
	_flash = ["Failed", "Good", "Great!"][result]
	_flash_time = 0.6
	if result == Result.GREAT:
		SoundBoard.ui_from(self, "skill_great")
	elif result == Result.FAIL:
		SoundBoard.ui_from(self, "skill_fail", -6.0)
	var answer := _answer
	_answer = Callable()
	if answer.is_valid():
		answer.call(result)
	queue_redraw()


func _draw() -> void:
	var center := size / 2.0 + Vector2(0, 110)
	var font := get_theme_default_font()
	if not active:
		if _flash_time > 0.0:
			draw_string(font, center + Vector2(-60, 6), _flash, HORIZONTAL_ALIGNMENT_CENTER, 120, 20, COLOR_FRAME)
		return
	if _time < 0.0:
		draw_string(font, center + Vector2(-60, 10), "!", HORIZONTAL_ALIGNMENT_CENTER, 120, 34, COLOR_GREAT)
		return
	match _kind:
		Kind.RING:
			var start := deg_to_rad(_zone_start) - PI / 2.0
			draw_arc(center, RING_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.3), 2.0)
			draw_arc(center, RING_RADIUS, start, start + deg_to_rad(RING_ZONE * _zone), 16, COLOR_FRAME, 6.0)
			draw_arc(center, RING_RADIUS, start, start + deg_to_rad(RING_GREAT * _zone), 8, COLOR_GREAT, 8.0)
			var needle := Vector2.from_angle(deg_to_rad(_needle_degrees()) - PI / 2.0)
			draw_line(center, center + needle * (RING_RADIUS + 8.0), COLOR_NEEDLE, 3.0)
			draw_string(font, center + Vector2(-60, RING_RADIUS + 26), "Space", HORIZONTAL_ALIGNMENT_CENTER, 120, 14, COLOR_FRAME)
		Kind.SLIDER:
			var left := center - Vector2(SLIDER_WIDTH / 2.0, 0)
			draw_rect(Rect2(left - Vector2(0, 8), Vector2(SLIDER_WIDTH, 16)), Color(1, 1, 1, 0.3), false, 2.0)
			draw_rect(Rect2(left + Vector2(_zone_start, -8), Vector2(SLIDER_ZONE * _zone, 16)), COLOR_FRAME)
			draw_rect(Rect2(left + Vector2(_zone_start + (SLIDER_ZONE - SLIDER_GREAT) * _zone / 2.0, -8), Vector2(SLIDER_GREAT * _zone, 16)), COLOR_GREAT)
			draw_line(left + Vector2(_slider_x(), -14), left + Vector2(_slider_x(), 14), COLOR_NEEDLE, 3.0)
			draw_string(font, center + Vector2(-60, 34), "Space", HORIZONTAL_ALIGNMENT_CENTER, 120, 14, COLOR_FRAME)
		Kind.ARROWS:
			var spacing := 44.0
			var first := center - Vector2(spacing * (_sequence.size() - 1) / 2.0, 0)
			for i in _sequence.size():
				var at := first + Vector2(spacing * i, 0)
				var color := COLOR_GREAT if i < _typed else COLOR_FRAME
				var direction: Vector2 = ARROW_VECTORS[_sequence[i]]
				var side := Vector2(-direction.y, direction.x)
				draw_colored_polygon(PackedVector2Array([at + direction * 14.0, at - direction * 8.0 + side * 10.0,
					at - direction * 8.0 - side * 10.0]), color)
			var share := 1.0 - _time / _arrows_time()
			draw_rect(Rect2(first + Vector2(-16, 24), Vector2((spacing * (_sequence.size() - 1) + 32) * share, 4)), COLOR_NEEDLE)
