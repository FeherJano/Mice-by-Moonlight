extends Node
## Both tutorials played through lesson by lesson, with the player's own input: every lesson
## must be done by what it says, and only then. `-- --only=mouse|cat` plays one of them, with
## `--shot=PATH.png` (not headless) there is a picture of every lesson, `--lessons=6,31` only those.

const LIMIT := 45.0 ## Seconds a lesson may take.

var _failed := 0
var _tutorial: Tutorial
var _me: PlayerCharacter
var _input: PlayerInput


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root) # (the scenes change under it)
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	var menu := await _scene("MainMenu")
	menu.get_node("%TutorialButton").pressed.emit()
	_check("a page to choose the side", menu.get_node("%TutorialPage").visible)
	await _shot("menu")
	var only := _argument("only")
	if only != "cat":
		menu.get_node("%TutorialMouseButton").pressed.emit()
		await _play("mouse")
	if only != "mouse":
		Network.start_tutorial(Rules.Role.CAT)
		await get_tree().process_frame
		await _play("cat")
	Network.leave()
	await _scene("MainMenu")
	_check("the tutorial is over", not Network.tutorial and not Network.training)
	print("%d checks failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


func _play(side: String) -> void:
	for k in 600:
		await get_tree().process_frame
		var scene := get_tree().current_scene
		_tutorial = scene.get_node_or_null("Tutorial") if scene else null
		if _tutorial and _tutorial.me and _tutorial.me.role == (Rules.Role.CAT if side == "cat" else Rules.Role.MOUSE):
			break
	_check("the %s's tutorial opens" % side, _tutorial != null and _tutorial.me != null)
	_me = _tutorial.me
	_input = _me._input
	_input.set_process(false) # (played from here)
	Engine.time_scale = 1.0 if _argument("shot") != "" else 3.0
	var some := _argument("lessons")
	for number in some.split(",", false):
		_tutorial.open(number.to_int() - 1)
		await get_tree().physics_frame
		await _lesson(side)
	if some != "":
		Engine.time_scale = 1.0
		return
	while _tutorial.state != Tutorial.State.FINISHED:
		await _lesson(side)
		if _failed > 3:
			break
	Engine.time_scale = 1.0
	_check("the %s's tutorial is finished" % side, _tutorial.state == Tutorial.State.FINISHED)
	await _shot("%s_end" % side)


func _lesson(side: String) -> void:
	var number := _tutorial.index
	var title: String = _tutorial.lessons[number]["title"]
	_let_go()
	await _frames(20)
	await _shot("%s_%02d" % [side, number + 1])
	_check("%s: not done by itself" % title, _tutorial.index == number and _tutorial.state == Tutorial.State.LESSON)
	var limit := LIMIT * 2.0 if title == "The chase" else LIMIT # (that takes as long as the bot holds out)
	var waited := 0.0
	var again := false
	while _tutorial.index == number and _tutorial.state != Tutorial.State.FINISHED and waited < limit:
		if _tutorial.state == Tutorial.State.LESSON:
			_act(title, waited)
		else:
			_let_go()
			again = again or _tutorial.state == Tutorial.State.AGAIN
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	_check("%s %d %s (%.0f s)%s" % [side, number + 1, title, waited, ", at the second try" if again else ""], waited < limit)
	if waited >= limit:
		print("   at cell %s, %s, target %s" % [NavGrid.cell_of(_me.position), _me.describe(), NavGrid.cell_of(_tutorial.target())])
		_tutorial.open(number + 1)
		await get_tree().physics_frame


func _let_go() -> void:
	_tutorial.stand(_me)
	_input.interact = false
	_input.use_item = false
	_input.attack_held = false


## One physics step of a player who does what the lesson says.
func _act(title: String, time: float) -> void:
	_let_go()
	if SkillCheckUI.active:
		var check: SkillCheckUI = _tutorial.rules.skill_checks
		if check._time > 0.2:
			check._finish(SkillCheckUI.Result.GOOD)
	var target := _tutorial.target()
	var there := target == Vector2.INF or _tutorial.apart(_me.position, target) < 1.2
	var press := Engine.get_physics_frames() % 20 == 0
	if title != "The chase" or not _tutorial.note.has("on"):
		var at: Variant = _tutorial.lessons[_tutorial.index].get("at", Vector2.INF)
		var spot: Vector2 = at.call() if at is Callable else at
		if spot != Vector2.INF and Tutorial.level_of(spot)["area"] != Tutorial.level_of(_me.position)["area"]:
			_climb(target)
			return
		_tutorial.note.erase("up")
	match title:
		"Running":
			_tutorial.go(_me, target, true)
		"Crouching":
			_tutorial.go(_me, target)
			_input.crouch = there
		"Climbing through a window", "Over a dropped pallet", "Vaulting", "Dropping a pallet", "Hiding in a locker", "And down the short way", \
				"And down after them", "The hatch", "Breaking the pallet", "Kicking a generator", "Noises and lockers", "Hooking", "Picking up":
			_approach(target, press, Vector2(0, 16) if title == "Hooking" else Vector2.ZERO)
		"Stunning the cat":
			_tutorial.go(_me, TutorialMouse.new(_tutorial)._at(TutorialMouse.PALLET - Vector2(0, 1)))
			if press and _tutorial.apart(_tutorial.cat.position, target) < 1.6:
				_input.vault_presses += 1
		"Listening":
			if press and _tutorial.note.has("gone"):
				_input.vault_presses += 1
		"Repairing a generator", "Searching a chest", "Taking an item", "The toolbox":
			_work(target)
			_input.use_item = title == "The toolbox"
			if title == "Taking an item":
				_input.interact = press
		"Healing a friend", "Saving a friend":
			_work(target)
		"The medkit", "The map", "The binoculars":
			_input.use_item = true
		"Putting an item down":
			if press:
				_input.drop_presses += 1
		"Off the edge":
			if there or _tutorial.note.has("off"):
				_tutorial.note["off"] = true
				_input.direction = Vector2.DOWN
			else:
				_tutorial.go(_me, target)
		"The toy mouse":
			_input.use_item = press
		"The flashlight":
			if _me.role == Rules.Role.MOUSE:
				_input.use_item = true
				_input.aim = _me.position.direction_to(target)
				_me.facing = _input.aim
				_input.light_on = _me.light_target
				_input.light_at = _me.light_spot
			else:
				_input.aim = _me.position.direction_to(target)
		"Breaking away":
			_input.run = _me.heal_progress > 0.3
		"On the ground":
			_input.direction = _me.position.direction_to(target) if _me.position.distance_to(target) > 20.0 else Vector2.ZERO
		"Wiggling free":
			_input.direction = Vector2.LEFT if fmod(time, 0.4) < 0.2 else Vector2.RIGHT
		"On the hook":
			_input.interact = true
		"The chase", "Following tracks", "A swipe", "A lunge", "The last mouse":
			if _me.role == Rules.Role.CAT:
				_hunt(title == "A lunge")
			else:
				_flee(target)
		"The exit gates":
			_work(target)
		"The collapse":
			_tutorial.go(_me, target, true)
		"What hooks do", "Perks":
			var event := InputEventKey.new()
			event.physical_keycode = KEY_ENTER
			event.pressed = true
			if press:
				Input.parse_input_event(event)
		"Being healed", "The struggle":
			pass
		_: # (only to get there)
			_tutorial.go(_me, target)


## There, and Space.
func _approach(target: Vector2, press: bool, before: Vector2) -> void:
	if _tutorial.apart(_me.position, target + before) > (1.3 if before == Vector2.ZERO else 0.6):
		_tutorial.go(_me, target + before)
	elif not _me.is_free_to_act():
		return
	elif press:
		_input.aim = _me.position.direction_to(target)
		_me.facing = _input.aim
		_input.vault_presses += 1
	else:
		_input.aim = _me.position.direction_to(target)
		_input.direction = _input.aim * 0.3


## Onto the stairs, and along them.
func _climb(target: Vector2) -> void:
	if not _tutorial.note.has("up"):
		if _tutorial.go(_me, target):
			for stairs: Dictionary in MapGenerator.staircases:
				var offset := Vector2(stairs["offset"]) * Rules.CELL_SIZE
				if stairs["mouth_a"].distance_to(target) < 1.0:
					_tutorial.note["up"] = target.direction_to(stairs["box_a"][0])
				elif (stairs["mouth_b"] + offset).distance_to(target) < 1.0:
					_tutorial.note["up"] = target.direction_to(stairs["box_b"][0] + offset)
		return
	_input.direction = _tutorial.note["up"]


func _work(target: Vector2) -> void:
	if _tutorial.apart(_me.position, target) > 1.9:
		_tutorial.go(_me, target)
	elif _me.action_name == "" and _tutorial.rules._interact_use(_me).is_empty():
		_input.direction = _me.position.direction_to(target)
	else: # (let go now and then while nothing happens: after taking an item one has to press again)
		_input.interact = _me.action_name != "" or Engine.get_physics_frames() % 30 > 3


func _hunt(lunge: bool) -> void:
	var prey := _tutorial.pal.position
	_tutorial.go(_me, prey)
	_input.aim = _me.position.direction_to(prey)
	var distance := _tutorial.apart(_me.position, prey)
	if lunge:
		if distance < 3.8 and not _me.attacking and _me.can_hit():
			_input.attack_presses += 1
		_input.attack_held = distance < 5.0
	elif distance < 1.5 and Engine.get_physics_frames() % 10 == 0:
		_input.attack_presses += 1


## Round and round, away from the cat.
func _flee(target: Vector2) -> void:
	if target != Vector2.INF:
		_tutorial.go(_me, target, true)
		return
	if not _tutorial.note.has("bot"): # (a bot is good at it)
		_tutorial.note["bot"] = true
		_input.mouse_brain = MouseBrain.new(_me, _input)
		_input.mouse_brain.skill = BotSkill.TRAITS[BotSkill.Level.HARD]
	_input.run = true
	_input.mouse_brain.think(get_physics_process_delta_time())


# --- Helpers --------------------------------------------------------------------------

func _scene(scene_name: String) -> Node:
	for k in 3000:
		await get_tree().process_frame
		var scene := get_tree().current_scene
		if scene and scene.name == scene_name and scene.is_node_ready():
			return scene
	_check("scene %s opens" % scene_name, false)
	return null


func _frames(count: int) -> void:
	for k in count:
		await get_tree().physics_frame


static func _argument(wanted: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % wanted):
			return arg.trim_prefix("--%s=" % wanted)
	return ""


func _shot(part: String) -> void:
	var path := _argument("shot")
	if path != "":
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path.replace(".png", "_%s.png" % part))


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
