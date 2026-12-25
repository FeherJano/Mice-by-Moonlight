class_name Tutorial
extends Node
## The tutorial of a side (Network.tutorial): lessons one after the other on a map of its own
## (TutorialTheme), each with what to do, where, and how it knows that it is done. What the
## lessons are is in TutorialMouse and TutorialCat; here is what runs them, and the three others
## that take part: a cat (or the mouse one hunts) and a second mouse, moved by the lessons
## (go()) or, for a chase, by an easy bot. Long jobs go faster (Rules.TUTORIAL_HURRY).
##
## A lesson is a Dictionary:
## - title, text: what the panel says; {run} becomes the key of the input action "run"
## - start: Callable, sets the scene
## - tick: Callable(delta), every physics step (moves the others)
## - done: Callable -> bool, asked every physics step. Without it Enter goes on.
## - at: Callable -> Vector2 or a Vector2: where to go, shown by an arrow
## - keep: true if what the last lesson left goes on (else the others leave first)

signal changed

const PRAISE_TIME := 1.3 ## Seconds between a lesson done and the next.
const AGAIN_TIME := 1.6 ## And before one that went wrong starts again.
const REACHED := 1.6 ## Cells from a place that count as there.

enum State { LESSON, PRAISE, AGAIN, FINISHED }

var game: Node
var objects: MatchObjects
var characters: Node
var rules: MatchRules
var world: WorldMap
var ground_items: GroundItems

var me: PlayerCharacter
var cat: PlayerCharacter ## Who hunts in the mouse's lessons (null in the cat's).
var pal: PlayerCharacter ## The mouse that takes part.
var pip: PlayerCharacter ## One more mouse.

var lessons: Array = []
var index := -1
var state := State.LESSON
## For the lessons: anything they want to remember until the next one starts.
var note := {}

var _left := 0.0
var _held := 0.0
var _step := 0.0 # length of this physics step
var _ways := {} # character id -> EightWays
var _walks := {} # character id -> {"to", "points", "at", "age"}


func _ready() -> void:
	rules.skill_check_answered.connect(func(id: int, kind: String, result: int) -> void:
		if id == Network.local_character_id():
			note["check"] = [kind, result])


## Once everyone is there.
func _begin() -> void:
	me = characters.get_node("1")
	for id in [2, 3]:
		var other: PlayerCharacter = characters.get_node(str(id))
		_let_play(other, false)
		if other.role == Rules.Role.CAT:
			cat = other
		elif pal == null:
			pal = other
		else:
			pip = other
	lessons = TutorialMouse.new(self).lessons() if me.role == Rules.Role.MOUSE else TutorialCat.new(self).lessons()
	objects.set_required_generators(objects.generators.size())
	me.position = cell(12, 17)
	me._fit_camera()
	open(0)


func _physics_process(delta: float) -> void:
	if me == null:
		if characters.get_child_count() >= 3:
			_begin()
		return
	_step = delta
	match state:
		State.LESSON:
			var lesson: Dictionary = lessons[index]
			if lesson.has("tick"):
				lesson["tick"].call(delta)
			if lesson.has("done") and lesson["done"].call():
				_praise()
			elif not me.is_in_play():
				state = State.AGAIN
				_left = AGAIN_TIME
				changed.emit()
		State.PRAISE:
			_left -= delta
			if _left <= 0.0:
				open(index + 1)
		State.AGAIN:
			_left -= delta
			if _left <= 0.0:
				open(index)


func _praise() -> void:
	SoundBoard.ui_from(self, "skill_great", -4.0)
	for other: PlayerCharacter in [cat, pal, pip]:
		if other:
			_let_play(other, false)
	state = State.PRAISE
	_left = PRAISE_TIME
	changed.emit()


## Starts lesson `which`; after the last one the tutorial is over.
func open(which: int) -> void:
	if which >= lessons.size():
		state = State.FINISHED
		changed.emit()
		return
	index = maxi(which, 0)
	state = State.LESSON
	note = {}
	_held = 0.0
	var lesson: Dictionary = lessons[index]
	if not lesson.get("keep", false):
		for other: PlayerCharacter in [cat, pal, pip]:
			if other:
				put_away(other)
		if me.health != Rules.Health.HEALTHY or me.carried_by or me.carrying or me.locker_index >= 0:
			me.dev_reset(Rules.Health.HEALTHY)
		me.hook_count = 0
	if lesson.has("start"):
		lesson["start"].call()
	changed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo or me == null or state == State.FINISHED:
		return
	if event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		open(index + 1)
	elif event.physical_keycode == KEY_BACKSPACE:
		open(index - 1)
	else:
		return
	get_viewport().set_input_as_handled()


## Where the lesson leads, on the level this player is on (to the stairs if it is on another),
## or Vector2.INF.
func target() -> Vector2:
	if state != State.LESSON or index < 0:
		return Vector2.INF
	var at: Variant = lessons[index].get("at", Vector2.INF)
	var spot: Vector2 = at.call() if at is Callable else at
	return Vector2.INF if spot == Vector2.INF else lead(spot)


## The way from here to a place on another level: the stairs.
func lead(spot: Vector2) -> Vector2:
	var here: Rect2i = level_of(me.position)["area"]
	var there: Rect2i = level_of(spot)["area"]
	if here == there:
		return spot
	for stairs: Dictionary in MapGenerator.staircases:
		if stairs["b_area"] == here:
			return stairs["mouth_b"] + Vector2(stairs["offset"]) * Rules.CELL_SIZE
		if stairs["a_area"] == here and stairs["b_area"] == there:
			return stairs["mouth_a"]
	return spot


# --- For the lessons ------------------------------------------------------------------

static func cell(x: float, y: float) -> Vector2:
	return (Vector2(x, y) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE


static func level_of(at: Vector2) -> Dictionary:
	return MapGenerator.level_at(NavGrid.cell_of(at))


static func apart(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) / Rules.CELL_SIZE


func reached(at: Vector2, cells := REACHED) -> bool:
	return apart(me.position, at) <= cells


## True once `now` has held for `seconds` in all since the lesson began.
func for_time(now: bool, seconds: float) -> bool:
	_held += _step if now else 0.0
	return _held >= seconds


## Which of `things` (objects.pallets and so on) is nearest to `at`.
static func nearest(things: Array, at: Vector2) -> int:
	var best := 0
	for i in things.size():
		if at.distance_to(things[i]["center"]) < at.distance_to(things[best]["center"]):
			best = i
	return best


## The spot on open floor nearest to `at`.
func floor_near(at: Vector2) -> Vector2:
	var nav := NavGrid.of(world)
	var area: Rect2i = level_of(me.position)["area"]
	var wanted := NavGrid.cell_of(at).clamp(area.position + Vector2i.ONE, area.end - Vector2i.ONE * 2)
	return NavGrid.center_of(nav.nearest_open(wanted, nav.grid_for(true)))


## A spot about `cells` from this player with nothing between, or as far as there is one.
func beside(cells: float) -> Vector2:
	while cells > 1.5:
		var first := randi() % 16
		for k in 16:
			var way := Vector2.from_angle((first + k) * TAU / 16.0)
			var free := true
			for step in range(2, ceili(cells * 2.0) + 1):
				free = free and world.has_room(me.position + way * step * 0.5 * Rules.CELL_SIZE)
			if free and level_of(me.position)["area"] == level_of(me.position + way * cells * Rules.CELL_SIZE)["area"]:
				return me.position + way * cells * Rules.CELL_SIZE
		cells -= 1.0
	return floor_near(me.position)


## One of the others comes in at `at`, as new, looking at `toward`.
func put(c: PlayerCharacter, at: Vector2, health := Rules.Health.HEALTHY, toward := Vector2.INF) -> void:
	_let_play(c, false)
	c.set_physics_process(true)
	c.dev_reset(Rules.Health.HEALTHY, true)
	c.ghost = false
	c.position = at
	c.velocity = Vector2.ZERO
	if health != Rules.Health.HEALTHY:
		c.dev_reset(health)
	look(c, toward if toward != Vector2.INF else me.position)
	c.facing = c._input.aim if c._input.aim != Vector2.ZERO else c.facing


## And leaves: it waits, touching nothing, in the open air beside the upper floor.
func put_away(c: PlayerCharacter) -> void:
	_let_play(c, false)
	c.dev_reset(Rules.Health.HEALTHY, true)
	c.ghost = true
	c.velocity = Vector2.ZERO
	c.set_physics_process(false)
	for level: Dictionary in MapGenerator.levels:
		if level["level"] == 1:
			c.position = NavGrid.center_of(level["area"].end - Vector2i(3, 3))


## A bot plays it from now on, an easy one, or the lessons do again.
func _let_play(c: PlayerCharacter, on: bool) -> void:
	var input := c._input
	input.set_process(on)
	input.bot = on
	input.bot_level = BotSkill.Level.EASY
	input.mouse_brain = null
	input.cat_brain = null
	stand(c)
	input.interact = false
	input.use_item = false
	input.attack_held = false


func let_play(c: PlayerCharacter) -> void:
	_let_play(c, true)


func stand(c: PlayerCharacter) -> void:
	c._input.direction = Vector2.ZERO
	c._input.run = false
	c._input.crouch = false


func look(c: PlayerCharacter, at: Vector2) -> void:
	c._input.aim = c.position.direction_to(at)


func press(c: PlayerCharacter) -> void:
	c._input.vault_presses += 1


## Walks `c` to `to` (round what is in the way); true once it is there. `pace`: 0..1.
func go(c: PlayerCharacter, to: Vector2, run := false, pace := 1.0) -> bool:
	if apart(c.position, to) < 0.5:
		stand(c)
		_walks.erase(c.peer_id)
		return true
	var walk: Dictionary = _walks.get(c.peer_id, {})
	if walk.is_empty() or walk["to"].distance_to(to) > Rules.CELL_SIZE or walk["age"] > 1.5:
		var still: float = walk.get("still", 0.0)
		walk = {"to": to, "points": NavGrid.of(world).path(c.position, to, c.role == Rules.Role.CAT), "at": 0, "age": 0.0, "still": still}
		_walks[c.peer_id] = walk
	walk["age"] += _step
	if c != me: # (its way may lead through a window)
		walk["still"] = walk["still"] + _step if c.get_real_velocity().length() < Rules.CELL_SIZE * 0.5 else 0.0
		if walk["still"] > 0.4 and not c.vault_here().is_empty():
			walk["still"] = 0.0
			press(c)
	var points: PackedVector2Array = walk["points"]
	while walk["at"] < points.size() and apart(c.position, points[walk["at"]]) < 0.45:
		walk["at"] += 1
	var next: Vector2 = points[walk["at"]] if walk["at"] < points.size() else to
	c._input.direction = (_ways.get_or_add(c.peer_id, EightWays.new()) as EightWays).steer(c, c.position.direction_to(next) * pace, _step)
	c._input.run = run
	look(c, next)
	return false


func generator(at: Vector2) -> Dictionary:
	return objects.generators[nearest(objects.generators, at)]


## Generator, pallet, chest at `at` as at the start of a match.
func renew(kind: String, at: Vector2) -> int:
	var things: Array = {"generator": objects.generators, "pallet": objects.pallets, "chest": objects.chests, "gate": objects.gates}[kind]
	var which := nearest(things, at) if kind != "gate" else 0
	if kind != "pallet" or things[which]["state"] != MatchObjects.PalletState.UP:
		rules.reset_thing(kind, which)
	return which


func hang(mouse: PlayerCharacter, at: Vector2, stage := 1) -> void:
	var hook := nearest(objects.hooks, at)
	mouse.hook_count = stage - 1
	mouse.hang_on_hook(hook, objects.hook_spot(hook))
	objects.set_hook(hook, mouse.peer_id)


func give(c: PlayerCharacter, item: Rules.Item, quality := Rules.Quality.COMMON) -> void:
	c.item = item
	c.item_quality = quality
	c.item_charge = 1.0 if item != Rules.Item.NONE else 0.0
