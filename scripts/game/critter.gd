class_name Critter
extends RefCounted
## One little thing that only lives on the map (Ambience): a bird that pecks and hops, a
## frog at the water, leaves coming down from a tree. It minds the characters this peer
## sees, but nothing in the game minds it: it has no body, hides nothing and is not told to anyone.

## The first ones are the rows of ambient/critters.png (tools/ambient_sprites.py).
enum Kind { BIRD, FROG, GRASSHOPPER, MOTHS, LEAVES, BEETLE, SPIDER, PAPER, OWL, HEN, BATS, FIREFLIES, ANTS, FLIES, DRIP, RIPPLES }
## These are up in the air, over the characters.
const AIRBORNE := [Kind.MOTHS, Kind.LEAVES, Kind.FIREFLIES, Kind.FLIES, Kind.BATS]
const SIDE := 12.0 ## Pixels of a frame of the sheet.
## How near somebody may come (pixels) before it gets away; half as near when crouching.
const SHY := {Kind.BIRD: 60.0, Kind.FROG: 42.0, Kind.GRASSHOPPER: 30.0, Kind.BEETLE: 18.0, Kind.SPIDER: 34.0, Kind.HEN: 34.0}
## How long it stays away then, seconds: at least, at most.
const AWAY := {Kind.BIRD: [14.0, 30.0], Kind.FROG: [10.0, 20.0], Kind.GRASSHOPPER: [5.0, 10.0], Kind.SPIDER: [6.0, 12.0]}
const FLIGHT := 1.1 ## Seconds a bird is seen flying off, or coming back.
const PAPER_SLIDE := 34.0 ## Pixels a gust carries a sheet of paper.
const ANT_COLOR := Color(0.09, 0.06, 0.06)
const FLY_COLOR := Color(0.05, 0.05, 0.07)
const GLOW := Color(0.82, 1.0, 0.42)
const WATER_RING := Color(0.75, 0.86, 1.0)

var kind := Kind.BIRD
var home := Vector2.ZERO
var way := Vector2.RIGHT ## Where the water, the wall or the end of the ants' road is.
var piece := -1 ## The tree the owl sits in (index of WorldMap's pieces).
var at := Vector2.ZERO
var solid := Callable() ## (at) -> true if a thing stands there; those on foot go round it.
var sound := "" ## What it has just begun to say; Ambience plays it and clears it.

var _rng := RandomNumberGenerator.new()
var _age := 0.0
var _next := 0.0 # seconds until it does something else
var _call := 0.0 # seconds until its next sound
var _frame := 0
var _doing := "" # "" is at rest
var _left := 0.0 # seconds left of what it does
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _left_side := false
var _angle := 0.0


func _init(what: Kind, where: Vector2, toward := Vector2.RIGHT, number := 0) -> void:
	kind = what
	home = where
	at = where
	way = toward
	_rng.seed = hash([what, where, number])
	_age = _rng.randf() * 20.0
	_next = _rng.randf_range(0.3, 3.0)
	_call = _rng.randf_range(2.0, 12.0)
	_angle = toward.angle()
	_left_side = _rng.randf() < 0.5


## True while it is not there to be seen.
func is_away() -> bool:
	return _doing == "away"


## `near` is how far the closest character this peer sees is (pixels; doubled when it
## crouches), from `nearest`; `wind` 0..1 how hard a gust blows.
func step(delta: float, near: float, nearest: Vector2, wind: float) -> void:
	_age += delta
	_next -= delta
	_left -= delta
	if near < SHY.get(kind, 0.0) and _doing in ["", "hop"]:
		_get_away(nearest)
	_call -= delta * (0.0 if is_away() or _doing != "" else 1.0)
	match kind:
		Kind.BIRD:
			_bird()
		Kind.FROG, Kind.GRASSHOPPER:
			_hopper()
		Kind.BEETLE, Kind.SPIDER:
			_crawler(delta)
		Kind.HEN:
			_hen(delta)
		Kind.PAPER:
			_paper(wind)
		Kind.OWL:
			_owl()
		Kind.DRIP:
			if _next <= 0.0:
				_next = _rng.randf_range(1.8, 4.5)
				_age = 0.0
				sound = "drip"
		Kind.RIPPLES:
			if _next <= 0.0:
				_next = _rng.randf_range(4.0, 11.0)
				_age = 0.0
				at = home + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
				if _rng.randf() < 0.35:
					sound = "plop"
		Kind.FLIES:
			_say("buzz", 7.0, 16.0)
		Kind.LEAVES:
			if _next <= 0.0: # one more comes down
				_next = _rng.randf_range(5.0, 9.0) * (0.5 if wind > 0.3 else 1.0)
				_age = 0.0
				_left = 4.5
				at = home + Vector2.from_angle(_rng.randf() * TAU) * way.length()


func _say(what: String, least: float, most: float) -> bool:
	if _call > 0.0:
		return false
	_call = _rng.randf_range(least, most)
	sound = what
	return true


func _do(what: String, seconds: float) -> void:
	_doing = what
	_left = seconds


func _get_away(from: Vector2) -> void:
	var off := (at - from).normalized() if at != from else Vector2.UP
	match kind:
		Kind.BIRD:
			_from = at
			_to = at + off.rotated(_rng.randf_range(-0.5, 0.5)) * 190.0
			_left_side = _to.x < at.x
			_do("off", FLIGHT)
			sound = "flutter"
		Kind.FROG: # into the water
			_from = at
			_to = home + way * 20.0
			_do("off", 0.35)
		Kind.GRASSHOPPER:
			_from = at
			_to = at + off * 22.0
			_do("off", 0.25)
		Kind.SPIDER: # back to its corner
			_from = at
			_to = home
			_do("off", 0.4)
		Kind.HEN: # runs a little way, always near its place
			_to = home + (off * 40.0).limit_length(26.0)
			_left_side = _to.x < at.x
			_do("run", 0.9)
			sound = "cluck"
		Kind.BEETLE: # plays dead
			_do("still", 2.5)


func _stay_away() -> void:
	_do("away", _rng.randf_range(AWAY[kind][0], AWAY[kind][1]))


func _bird() -> void:
	match _doing:
		"off":
			at = _from.lerp(_to, pow(1.0 - _left / FLIGHT, 1.4))
			_frame = 3 + int(_age * 14.0) % 2
			if _left <= 0.0:
				_stay_away()
		"away":
			if _left <= 0.0:
				_from = home + Vector2.from_angle(_rng.randf() * TAU) * 170.0
				_to = home
				_left_side = _to.x < _from.x
				_do("back", FLIGHT)
		"back":
			at = _to.lerp(_from, pow(clampf(_left / FLIGHT, 0.0, 1.0), 1.4))
			_frame = 3 + int(_age * 14.0) % 2
			if _left <= 0.0:
				_do("", 0.0)
				_frame = 0
		"hop":
			at = _from.lerp(_to, 1.0 - maxf(_left, 0.0) / 0.18)
			_frame = 2
			if _left <= 0.0:
				_do("", 0.0)
				_frame = 0
		"":
			_say("chirp", 6.0, 15.0)
			if _next <= 0.0:
				_next = _rng.randf_range(0.12, 0.9)
				if _frame == 0 and _rng.randf() < 0.55:
					_frame = 1
				elif _frame == 0 and _rng.randf() < 0.7:
					_from = at
					_to = home + Vector2(_rng.randf_range(-16, 16), _rng.randf_range(-12, 12))
					_to = at + (_to - at).limit_length(9.0)
					_left_side = _to.x < at.x
					_do("hop", 0.18)
				else:
					_frame = 0


func _hopper() -> void:
	var frog := kind == Kind.FROG
	match _doing:
		"off", "hop":
			var time := 0.35 if _doing == "off" and frog else 0.25
			at = _from.lerp(_to, 1.0 - maxf(_left, 0.0) / time)
			_angle = (_to - _from).angle()
			_frame = 2 if frog else 1
			if _left <= 0.0:
				_frame = 0
				if _doing == "off" and frog:
					sound = "plop"
				if _doing == "off":
					_stay_away()
				else:
					_do("", 0.0)
		"away":
			if _left <= 0.0:
				_from = home + way * (18.0 if frog else 0.0)
				_to = home
				_do("hop", 0.25)
		"call":
			_frame = int(_age * 7.0) % 2
			if _left <= 0.0:
				_frame = 0
				_do("", 0.0)
		"":
			if _say("croak" if frog else "cricket", 5.0 if frog else 2.5, 13.0 if frog else 7.0):
				if frog:
					_do("call", 0.8)
			elif _next <= 0.0:
				_next = _rng.randf_range(4.0, 11.0)
				_from = at
				_to = home + Vector2(_rng.randf_range(-7, 7), _rng.randf_range(-7, 7))
				_do("hop", 0.25)


## A beetle on its way round, a spider darting about its web.
func _crawler(delta: float) -> void:
	var spider := kind == Kind.SPIDER
	match _doing:
		"still":
			_frame = 2
			if _left <= 0.0:
				_do("", 0.0)
		"off":
			at = _to.lerp(_from, maxf(_left, 0.0) / 0.4)
			_frame = int(_age * 16.0) % 2
			if _left <= 0.0:
				_stay_away()
		"away":
			if _left <= 0.0:
				_do("", 0.0)
		"":
			if _next <= 0.0:
				_next = _rng.randf_range(1.5, 5.0) if spider else _rng.randf_range(1.0, 3.0)
				_to = home + (way * 7.0 + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6)) if spider \
					else Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-18, 18)))
				_angle = (_to - at).angle()
			var before := at
			at = at.move_toward(_to, (34.0 if spider else 7.0) * delta) if _to != Vector2.ZERO else at
			_frame = int(_age * (16.0 if spider else 7.0)) % 2 if at != before else 0


func _is_solid(where: Vector2) -> bool:
	return solid.is_valid() and solid.call(where)


## The nearest place to `where` that is free, in rings round it.
func _free_near(where: Vector2) -> Vector2:
	for ring in 16:
		for k in 8 if ring > 0 else 1:
			var there := where + Vector2.from_angle(k * TAU / 8.0) * ring * 5.0
			if not _is_solid(there):
				return there
	return where


## A step towards `_to`; along whatever stands in the way, or no further.
func _walk(far: float) -> void:
	var step_on := at.move_toward(_to, far) - at
	for way_on: Vector2 in [step_on, Vector2(signf(step_on.x) * far, 0), Vector2(0, signf(step_on.y) * far)]:
		if absf(way_on.x) + absf(way_on.y) > 0.01 and not _is_solid(at + way_on) and (at + way_on).distance_to(_to) < at.distance_to(_to):
			at += way_on
			return
	_to = at


## Struts about, pecks, and runs from whom it sees.
func _hen(delta: float) -> void:
	_say("cluck", 6.0, 16.0)
	if _is_solid(at): # (its place may be under the coop, or a pallet fell on it)
		at = _free_near(at)
		_to = at
	var before := at
	if _to != Vector2.ZERO:
		_walk((55.0 if _doing == "run" else 9.0) * delta)
	if at != before:
		_frame = int(_age * (14.0 if _doing == "run" else 6.0)) % 2 * 2
	elif _next > 0.0:
		_frame = 1 if fmod(_age, 0.8) < 0.3 else 0
	if _doing == "run" and _left <= 0.0:
		_do("", 0.0)
	elif _doing == "" and _next <= 0.0:
		_next = _rng.randf_range(2.0, 5.0)
		_to = home + Vector2(_rng.randf_range(-22, 22), _rng.randf_range(-16, 16))
		_left_side = _to.x < at.x


func _paper(wind: float) -> void:
	if _doing == "" and wind > 0.5 and _next <= 0.0:
		_next = 6.0
		_from = at
		_to = home + (way * PAPER_SLIDE if at.distance_to(home) < 4.0 else Vector2.ZERO)
		_do("slide", 1.6)
		sound = "rustle"
	if _doing == "slide":
		var done := 1.0 - maxf(_left, 0.0) / 1.6
		at = _from.lerp(_to, smoothstep(0.0, 1.0, done)) + Vector2(0, -4.0 * absf(sin(done * PI * 3.0)))
		_frame = 1 + int(_age * 8.0) % 2
		if _left <= 0.0:
			_frame = 0
			_do("", 0.0)
	elif wind > 0.15:
		_frame = int(_age * 6.0) % 2
	else:
		_frame = 0


func _owl() -> void:
	_say("owl", 18.0, 40.0)
	if _next <= 0.0:
		_frame = [0, 0, 1, 2, 3][_rng.randi() % 5] if _frame == 0 else 0
		_next = 0.14 if _frame in [1, 2] else _rng.randf_range(0.8, 3.5)
		_left_side = _rng.randf() < 0.5 if _frame == 3 else _left_side


## Draws it on `canvas`, off its position by nothing but its own moves.
func draw(canvas: CanvasItem, sheet: Texture2D) -> void:
	if kind == Kind.SPIDER:
		_draw_web(canvas)
	if is_away():
		if kind == Kind.FROG:
			_ring(canvas, _to, AWAY[kind][1] - _left, 0.9)
		return
	match kind:
		Kind.BIRD:
			var flown := clampf(_left / FLIGHT, 0.0, 1.0)
			var high := 1.0 - flown if _doing == "off" else (flown if _doing == "back" else 0.0)
			_draw_frame(canvas, sheet, at + Vector2(0, -30.0 * high), minf((1.0 - high) * 2.5, 1.0), 1.0 + 0.6 * high)
		Kind.BATS:
			for k in 3:
				var t := _age * (1.1 + 0.2 * k) + k * 2.4
				_draw_part(canvas, sheet, int(_age * 11.0 + k) % 2, home + Vector2(sin(t) * 34.0, sin(t * 1.9 + k) * 20.0), 0.9)
		Kind.OWL, Kind.PAPER, Kind.HEN:
			_draw_frame(canvas, sheet, at)
		Kind.FROG, Kind.GRASSHOPPER, Kind.BEETLE, Kind.SPIDER:
			var up := sin(PI * clampf(_left / 0.3, 0.0, 1.0)) * 5.0 if _doing in ["off", "hop"] and kind != Kind.SPIDER else 0.0
			canvas.draw_set_transform((at - Vector2(0, up)).round(), snappedf(_angle, PI / 4.0))
			_draw_frame(canvas, sheet, Vector2.ZERO)
			canvas.draw_set_transform(Vector2.ZERO)
		Kind.MOTHS:
			for k in 3:
				var t := _age * (1.9 + 0.5 * k) + k * 2.1
				var off := Vector2(cos(t) * (9.0 + 3.0 * sin(t * 1.7)), sin(t * 1.3) * 10.0)
				_draw_part(canvas, sheet, [0, 1, 2, 1][int(_age * 18.0 + k) % 4], home + off, 1.0)
		Kind.LEAVES:
			if _left > 0.0:
				var fall := clampf(_age / 2.8, 0.0, 1.0)
				var where := at + Vector2(sin(_age * 3.0) * 5.0 * (1.0 - fall) + fall * 12.0, fall * 16.0)
				_draw_part(canvas, sheet, int(_age * 5.0) % 4 if fall < 1.0 else 0, where, minf(_left, 1.0))
		Kind.FIREFLIES:
			for k in 3:
				var t := _age * 0.45 + k * 2.4
				var where := (home + Vector2(sin(t) * 13.0 + sin(t * 2.3) * 5.0, cos(t * 0.8 + k) * 12.0)).round()
				var light := pow(maxf(sin(_age * 1.6 + k * 1.9), 0.0), 2.0)
				if light > 0.02:
					canvas.draw_rect(Rect2(where - Vector2(2, 2), Vector2(5, 5)), Color(GLOW, 0.12 * light))
					canvas.draw_rect(Rect2(where - Vector2(1, 1), Vector2(3, 3)), Color(GLOW, 0.25 * light))
				canvas.draw_rect(Rect2(where, Vector2.ONE), Color(GLOW, 0.2 + 0.8 * light))
		Kind.ANTS: # out on one side of the road, home on the other
			var across := way.normalized().orthogonal()
			for k in 9:
				var t := fposmod(_age * 0.09 + k / 9.0, 1.0)
				var there := t * 2.0 if t < 0.5 else 2.0 - t * 2.0
				var where := home + way * there + across * (sin(there * 9.0) * 2.0 + (1.5 if t < 0.5 else -1.5))
				canvas.draw_rect(Rect2(where.round(), Vector2(2, 1) if absf(way.x) > absf(way.y) else Vector2(1, 2)), ANT_COLOR)
		Kind.FLIES:
			for k in 4:
				var t := _age * (3.1 + 0.7 * k) + k * 1.7
				var where := home + Vector2(sin(t) * 8.0 + sin(t * 2.7) * 4.0, cos(t * 1.4) * 7.0)
				canvas.draw_rect(Rect2(where.round(), Vector2.ONE * (2.0 if k == 0 else 1.0)), FLY_COLOR)
		Kind.DRIP:
			canvas.draw_rect(Rect2(home - Vector2(5, 3), Vector2(10, 6)), Color(0.05, 0.08, 0.12, 0.3))
			canvas.draw_rect(Rect2(home - Vector2(3, 4), Vector2(7, 8)), Color(0.05, 0.08, 0.12, 0.3))
			_ring(canvas, home, _age, 0.7)
		Kind.RIPPLES:
			_ring(canvas, at, _age, 1.4)
			_ring(canvas, at, _age - 0.35, 1.4)


## A ring spreading on water, `age` seconds after something fell in.
static func _ring(canvas: CanvasItem, where: Vector2, age: float, lasts: float) -> void:
	if age >= 0.0 and age < lasts:
		var share := age / lasts
		canvas.draw_arc(where, 1.0 + 7.0 * share, 0.0, TAU, 14, Color(WATER_RING, 0.55 * (1.0 - share)), 1.0)


## Its web, in the corner at `home` that opens along `way`.
func _draw_web(canvas: CanvasItem) -> void:
	var thread := Color(0.85, 0.87, 0.92, 0.3)
	var a := Vector2(signf(way.x), 0)
	var b := Vector2(0, signf(way.y))
	for far: Vector2 in [a * 13.0, b * 13.0, (a + b) * 10.0]:
		canvas.draw_line(home, home + far, thread)
	for k: float in [5.0, 9.0, 12.0]:
		canvas.draw_line(home + a * k, home + (a + b) * k * 0.62, thread)
		canvas.draw_line(home + (a + b) * k * 0.62, home + b * k, thread)


func _draw_frame(canvas: CanvasItem, sheet: Texture2D, where: Vector2, alpha := 1.0, size := 1.0) -> void:
	_draw_part(canvas, sheet, _frame, where, alpha, size)


func _draw_part(canvas: CanvasItem, sheet: Texture2D, frame: int, where: Vector2, alpha: float, size := 1.0) -> void:
	var wide := SIDE * size
	var place := Rect2((where - Vector2.ONE * wide / 2.0).round(), Vector2(-wide if _left_side else wide, wide))
	canvas.draw_texture_rect_region(sheet, place, Rect2(frame * SIDE, kind * SIDE, SIDE, SIDE), Color(1, 1, 1, alpha))
