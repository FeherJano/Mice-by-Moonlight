class_name TutorialMouse
extends RefCounted
## The lessons of the mouse (see Tutorial), in the order of the yards of its map.

const WINDOW := Vector2(44, 10.5)
const PALLET := Vector2(66, 13)
const LOCKER := Vector2(54.5, 29)
const GENERATOR := Vector2(65.5, 38.5)
const CHEST := Vector2(63, 29)
const HOOK := Vector2(9, 55)
const EDGE := Vector2(32.5, 44) ## Upstairs in the house (TutorialTheme.EDGE).
const HATCH := Vector2(66, 68)

var t: Tutorial


func _init(tutorial: Tutorial) -> void:
	t = tutorial


func _at(cells: Vector2) -> Vector2:
	return Tutorial.cell(cells.x, cells.y)


func lessons() -> Array:
	return _moving() + _objectives() + _items() + _together() + _floors() + _endgame()


# --- Moving about -----------------------------------------------------------------------

func _moving() -> Array:
	return [
		{"title": "Walking", "text": "You are a mouse, and a cat is after you and your friends. Walk with {move_up} {move_left} {move_down} {move_right}.\nGo to the arrow.",
			"at": _at(Vector2(20, 12)), "done": func() -> bool: return t.reached(_at(Vector2(20, 12)))},
		{"title": "Running", "text": "Hold {run} to run. It is faster, but you leave [b]tracks[/b] on the ground that the cat sees for a few seconds.\nRun through the opening in the fence.",
			"at": _at(Vector2(31, 13)), "done": func() -> bool:
				return t.for_time(t.me.running, 1.0) and t.reached(_at(Vector2(31, 13)), 3.0)},
		{"title": "Crouching", "text": "Hold {crouch} to crouch. You are slow, but the cat can't see you behind [b]low things[/b] like these rocks.\nGo round the rocks and crouch close behind them, where the cat in the yard can't see you.",
			"start": func() -> void: t.put(t.cat, _at(Vector2(34, 16)), Rules.Health.HEALTHY, _at(Vector2(34, 5))),
			"tick": func(_delta: float) -> void:
				t.stand(t.cat)
				t.look(t.cat, _at(Vector2(34, 5))),
			"at": _at(Vector2(34, 5)), "done": func() -> bool:
				return t.for_time(t.me.posture == Rules.Posture.CROUCH and t.reached(_at(Vector2(34, 5)), 4.5) and not Sight.can_see(t.cat, t.me, t.world), 1.5)},
		{"title": "Climbing through a window", "text": "Go to the window in the brick wall and press {vault}. There are three speeds:\n[b]Slow[/b], if you don't run: nobody hears it.\n[b]Medium[/b], if you hold {run}: the cat hears it.\n[b]Fast[/b], if you run [b]straight at the window[/b] from at least three steps away: loud as well, but the best in a chase. Press just before you reach it, or right as you run into it.\nAny of them will do here.",
			"at": _at(WINDOW), "start": _note_vault, "done": func() -> bool: return _vaulted("slow") or _vaulted("medium") or _vaulted("fast")},
		{"title": "Dropping a pallet", "text": "A pallet leans in the gap of the next wall. Stand beside it and press {vault} to pull it down behind you.",
			"at": _at(PALLET), "start": func() -> void: t.renew("pallet", _at(PALLET)),
			"done": func() -> bool: return _pallet()["state"] == MatchObjects.PalletState.DOWN},
		{"title": "Stunning the cat", "text": "Best of all, drop it [b]on the cat[/b]: that stuns it. Stay by the pallet, the cat is coming. Press {vault} when it is in the gap.",
			"at": _at(PALLET), "start": _send_cat_to_pallet, "tick": _cat_to_pallet, "done": func() -> bool: return t.cat._stun_left > 0.0},
		{"title": "Over a dropped pallet", "text": "Mice climb over a dropped pallet: {vault} again. The cat can't, it has to go round or [b]break it[/b], which takes time.",
			"at": _at(PALLET), "start": func() -> void:
				if _pallet()["state"] != MatchObjects.PalletState.DOWN:
					t.objects.set_pallet(Tutorial.nearest(t.objects.pallets, _at(PALLET)), MatchObjects.PalletState.DOWN)
				_note_vault(),
			"done": func() -> bool: return _vaulted("slow") or _vaulted("medium") or _vaulted("fast")},
		{"title": "Hiding in a locker", "text": "Stand at the doors of a locker and press {vault} to hide. Holding {run} you rush in: quick, but loud. The cat may look inside, so don't stay for long.",
			"at": _at(LOCKER) + Vector2(0, 20), "done": func() -> bool: return t.for_time(t.me.is_in_locker(), 1.0)},
		{"title": "Listening", "text": "Now a cat walks by. The [b]heartbeat[/b] and the red edges tell that it is near: the faster, the closer. The [b]red light[/b] on the ground shows where it looks.\nWait inside until it has gone, then get out with {vault}.",
			"keep": true, "start": func() -> void: t.put(t.cat, _at(Vector2(72, 34)), Rules.Health.HEALTHY, _at(Vector2(50, 34))),
			"tick": func(_delta: float) -> void:
				if t.note.has("gone") or t.go(t.cat, _at(Vector2(48, 36)), false, 0.8):
					if not t.note.has("gone"):
						t.put_away(t.cat)
					t.note["gone"] = true,
			"done": func() -> bool: return t.note.has("gone") and t.me.locker_index < 0},
	]


func _pallet() -> Dictionary:
	return t.objects.pallets[Tutorial.nearest(t.objects.pallets, _at(PALLET))]


func _note_vault() -> void:
	t.me._last_vault = ""


func _vaulted(how: String) -> bool:
	return t.me._last_vault.begins_with(how) and t.me.posture != Rules.Posture.VAULT


func _send_cat_to_pallet() -> void:
	t.renew("pallet", _at(PALLET))
	t.put(t.cat, _at(Vector2(66, 22)))


## Up to the gap from the south, where it stops; back a little if the pallet missed it.
func _cat_to_pallet(_delta: float) -> void:
	if _pallet()["state"] == MatchObjects.PalletState.UP:
		if t.go(t.cat, _at(PALLET + Vector2(0, 1)), false, 0.7):
			t.look(t.cat, t.me.position)
	elif t.cat._stun_left <= 0.0:
		_send_cat_to_pallet()


# --- The work ---------------------------------------------------------------------------

func _objectives() -> Array:
	return [
		{"title": "Repairing a generator", "text": "The mice have to repair generators to power the exit gates. Hold {interact} beside one. (Here it goes much faster than in a match.)\nNow and then a [b]skill check[/b] comes: %s. If you fail it, it bangs and the cat hears it." % _skill_check(),
			"at": _at(GENERATOR), "start": func() -> void: t.renew("generator", _at(GENERATOR)),
			"done": func() -> bool: return t.generator(_at(GENERATOR))["done"]},
		{"title": "Searching a chest", "text": "There is an item in every chest. Hold {interact} at its lock until it opens.",
			"at": _at(CHEST) + Vector2(0, 16), "start": func() -> void:
				t.renew("chest", _at(CHEST))
				t.give(t.me, Rules.Item.NONE)
				t.rules.next_find = Rules.Item.MEDKIT,
			"done": func() -> bool: return t.objects.chests[Tutorial.nearest(t.objects.chests, _at(CHEST))]["opened"]},
		{"title": "Taking an item", "text": "A medkit! Press {interact} to take it. You can carry one item. The colour tells its [b]quality[/b]: grey, green, blue and red, the best.",
			"at": _at(CHEST) + Vector2(0, 16), "start": func() -> void:
				if t.ground_items.near(_at(CHEST) + Vector2(0, 16)).is_empty():
					t.ground_items.put(Rules.Item.MEDKIT, Rules.Quality.COMMON, 1.0, t.me.position),
			"done": func() -> bool: return t.me.item == Rules.Item.MEDKIT},
	]


static func _skill_check() -> String:
	match Settings.skill_check_kind():
		SkillCheckUI.Kind.ARROWS:
			return "type the arrows shown, quickly and without a mistake"
		SkillCheckUI.Kind.SLIDER:
			return "press {vault} while the marker is in the zone"
	return "press {vault} while the needle is in the white part of the ring"


# --- The items --------------------------------------------------------------------------

func _items() -> Array:
	return [
		{"title": "The medkit", "text": "You are injured: you moan and leave blood, and the next hit brings you down. Hold {use_item} to heal yourself. The percents beside your item show what is left in it.",
			"start": func() -> void:
				t.give(t.me, Rules.Item.MEDKIT)
				t.me.health = Rules.Health.INJURED,
			"done": func() -> bool: return t.me.health == Rules.Health.HEALTHY},
		{"title": "Putting an item down", "text": "Press {drop_item} to put down what you have, for a friend perhaps. If you take another one, you swap them.",
			"start": func() -> void:
				if t.me.item == Rules.Item.NONE or t.me.item_charge <= 0.0:
					t.give(t.me, Rules.Item.MEDKIT),
			"done": func() -> bool: return t.me.item == Rules.Item.NONE},
		{"title": "The toolbox", "text": "With a toolbox you repair faster. Hold {interact} at the generator [b]and[/b] {use_item} too.",
			"at": _at(GENERATOR), "start": func() -> void:
				t.renew("generator", _at(GENERATOR))
				t.objects.add_generator_progress(Tutorial.nearest(t.objects.generators, _at(GENERATOR)), 0.5)
				t.give(t.me, Rules.Item.TOOLBOX, Rules.Quality.RARE),
			"done": func() -> bool:
				if t.me.item == Rules.Item.TOOLBOX and t.me.item_charge < 0.2:
					t.me.item_charge = 1.0
				return t.for_time(t.me.action_name == "repair" and t.me._input.use_item, 2.0)},
		{"title": "The map", "text": "Hold {use_item} to look at the map: generators, chests, hooks and exits far around show. It is used up in a few seconds, so only take short looks.",
			"start": func() -> void: t.give(t.me, Rules.Item.MAP, Rules.Quality.EPIC),
			"done": func() -> bool: return t.for_time(t.me.using_item, 1.5)},
		{"title": "The binoculars", "text": "Hold {use_item} to look through them: you see [b]much farther[/b], but only in a narrow strip toward the mouse pointer. Move the pointer away from you to look farther out, and turn the wheel to see more of it at once. You can only walk meanwhile. Good to look up from a generator when your heart begins to beat.",
			"start": func() -> void: t.give(t.me, Rules.Item.BINOCULARS, Rules.Quality.EPIC),
			"done": func() -> bool: return t.for_time(t.me.is_looking_far(), 1.5)},
		{"title": "The toy mouse", "text": "Press {use_item} to wind it up and let it go. It runs on the way you look and leaves tracks like yours: the cat may follow it instead of you.",
			"start": func() -> void: t.give(t.me, Rules.Item.TOY, Rules.Quality.EPIC),
			"done": func() -> bool: return t.me.item == Rules.Item.NONE},
		{"title": "The flashlight", "text": "A cat that looks at you can be blinded. Hold {use_item} and keep the light on the [b]bright spot[/b] that wanders over its face, with the mouse pointer, until it can't see.",
			"at": func() -> Vector2: return t.cat.position, "start": func() -> void:
				t.give(t.me, Rules.Item.FLASHLIGHT, Rules.Quality.EPIC)
				t.put(t.cat, t.beside(7.0)),
			"tick": func(_delta: float) -> void:
				if t.me.item_charge < 0.05:
					t.me.item_charge = 1.0
				if Tutorial.apart(t.cat.position, t.me.position) > 7.0 or not Sight.can_see(t.me, t.cat, t.world):
					t.go(t.cat, t.me.position, false, 0.6)
				else:
					t.stand(t.cat)
				t.look(t.cat, t.me.position),
			"done": func() -> bool: return t.cat.blind},
		{"title": "Perks", "text": "In a match you can also choose a [b]perk[/b], in the lobby. Like items, perks help you and change how you play, but they are [b]passive[/b]: you need not hold or press anything, they work by themselves. What each does you can read there.\nPress [color=#8a2d12][b]Enter[/b][/color] to go on."},
	]


# --- Hit, healed, hooked ----------------------------------------------------------------

func _together() -> Array:
	return [
		{"title": "Being healed", "text": "The cat got you once: you are injured. A friend comes to heal you. While they do, you are [b]held still[/b] and can't do anything else. Just wait.",
			"start": func() -> void: _bring_healer(Rules.Health.INJURED), "tick": _heal_me,
			"done": func() -> bool: return t.me.health == Rules.Health.HEALTHY},
		{"title": "Breaking away", "text": "If the cat turns up meanwhile, you need not wait: press {run} and you are free at once. What is healed already stays.\nBreak away while your friend heals you.",
			"start": func() -> void: _bring_healer(Rules.Health.INJURED), "tick": _heal_me,
			"done": func() -> bool:
				if t.me.heal_progress > 0.85:
					t.me.heal_progress = 0.1
				if t.me.is_being_healed():
					t.note["held"] = true
				return t.note.has("held") and t.me._no_heal_left > 0.0},
		{"title": "Healing a friend", "text": "Now the other way round. Stand beside your injured friend: the bar shows [b]how far they are healed[/b] already. Hold {interact} to do the rest.",
			"at": func() -> Vector2: return t.pal.position, "start": func() -> void:
				t.put(t.pal, t.beside(5.0), Rules.Health.INJURED)
				t.pal.heal_progress = 0.3,
			"done": func() -> bool: return t.pal.health == Rules.Health.HEALTHY},
		{"title": "On the ground", "text": "The second hit brings you down. You can only crawl, and you bleed out if nobody helps. While you wait, hold {interact} to recover nearly all the way: then a friend needs only a moment. Crawl to your friend, they will help you up.",
			"at": func() -> Vector2: return t.pal.position, "start": func() -> void:
				t.me.dev_reset(Rules.Health.DYING)
				t.put(t.pal, t.beside(5.0))
				t.note["from"] = t.me.position,
			"tick": func(_delta: float) -> void:
				t.look(t.pal, t.me.position)
				if t.me.position.distance_to(t.note["from"]) > 24.0:
					_heal_me(0.0),
			"done": func() -> bool: return t.me.health == Rules.Health.INJURED},
		{"title": "Wiggling free", "text": "The cat has picked you up and carries you to a hook. Press {move_left} and {move_right} [b]by turns[/b] to pull it off its way and to get free.",
			"start": func() -> void:
				t.me.dev_reset(Rules.Health.DYING)
				t.put(t.cat, t.floor_near(t.me.position))
				t.cat.pick_up(t.me),
			"tick": func(_delta: float) -> void:
				if t.me.carried_by == t.cat:
					if not t.note.has("to") or t.go(t.cat, t.note["to"], false, 0.6):
						t.note["to"] = t.floor_near(t.cat.position + Vector2.from_angle(randf() * TAU) * 9.0 * Rules.CELL_SIZE),
			"done": func() -> bool: return t.me.carried_by == null},
		{"title": "On the hook", "text": "This time it got you there. In a match you [b]wait for your friends[/b]. Pulling yourself off is the last resort, if nobody can come: it works only %d times in a hundred, and every try takes %d seconds off the time you have left.\nHere it works: hold {interact}." % [Rules.percent(Rules.SELF_UNHOOK_CHANCE), roundi(Rules.SELF_UNHOOK_COST)],
			"start": func() -> void:
				t.hang(t.me, _at(HOOK))
				t.me._fit_camera()
				t.rules.self_unhook_chance = 1.0,
			"tick": _hold_out, "done": func() -> bool: return t.me.health != Rules.Health.HOOKED},
		{"title": "The struggle", "text": "On the second hook, or if you hang for long, you have to hold out: pass the skill checks until somebody comes. They come faster and get harder, and two mistakes in a row, or three in all, kill you. A great one stops the clock for a moment. When the time on the bar is over you live for as long as you hit them. [b]The third hook is the end.[/b]",
			"start": func() -> void:
				t.hang(t.me, _at(HOOK), 2)
				t.me._fit_camera()
				t.put(t.pal, _at(Vector2(22, 62))),
			"tick": func(delta: float) -> void:
				_hold_out(delta)
				var passed: Array = t.note.get("check", [])
				if not passed.is_empty() and passed[1] != MatchRules.Result.FAIL and t.go(t.pal, t.me.position + Vector2(0, 18), true) :
					t.look(t.pal, t.me.position)
					t.pal._input.interact = true,
			"done": func() -> bool: return t.me.health == Rules.Health.INJURED},
		{"title": "Saving a friend", "text": "You see your friends' outlines through walls when they hang or lie on the ground. Go to the hook and hold {interact} to take your friend off.",
			"at": func() -> Vector2: return t.pal.position, "start": func() -> void:
				t.put(t.pal, _at(Vector2(19, 57)))
				t.hang(t.pal, _at(Vector2(19, 55))),
			"tick": func(_delta: float) -> void: t.pal._hook_left = Rules.HOOK_STAGE_TIME,
			"done": func() -> bool: return t.pal.health != Rules.Health.HOOKED},
	]


func _bring_healer(health: Rules.Health) -> void:
	t.me.dev_reset(health)
	t.put(t.pal, t.beside(6.0))


## The friend comes and heals, as long as it takes.
func _heal_me(_delta: float) -> void:
	var near := Tutorial.apart(t.pal.position, t.me.position) < 1.3
	if near:
		t.stand(t.pal)
		t.look(t.pal, t.me.position)
	else:
		t.go(t.pal, t.me.position, false)
	t.pal._input.interact = near


## Nobody dies of reading.
func _hold_out(_delta: float) -> void:
	t.me._hook_left = maxf(t.me._hook_left, Rules.HOOK_STAGE_TIME / 2.0)
	t.me.fails_in_row = 0
	t.me.hook_fails = mini(t.me.hook_fails, 1)


# --- Up, down, chased -------------------------------------------------------------------

func _floors() -> Array:
	return [
		{"title": "Up the stairs", "text": "Some houses have an upper floor. Stairs work by themselves: walk up. The shadows are deep and the ways out few, so know them before the cat comes.",
			"at": func() -> Vector2: return _upstairs(), "done": func() -> bool: return Tutorial.level_of(t.me.position)["level"] == 1},
		{"title": "And down the short way", "text": "Climb out of the [b]window[/b] in the east wall with {vault}. You fall to the ground and need a moment to get up, but a cat on the stairs has lost you.",
			"start": func() -> void:
				if Tutorial.level_of(t.me.position)["level"] != 1:
					t.me.position = _upstairs()
					t.me._fit_camera(),
			"at": func() -> Vector2: return _upper(Vector2(42, 42)), "done": func() -> bool: return Tutorial.level_of(t.me.position)["level"] == 0},
		{"title": "Off the edge", "text": "On some maps a floor just ends, or has a hole. [b]Yellow and black stripes[/b] show where you can drop: walk over them, no key needed. You fall, nobody can hit you on the way, and you need a moment to get up.",
			"start": func() -> void:
				if Tutorial.level_of(t.me.position)["level"] != 1:
					t.me.position = _upstairs()
					t.me._fit_camera(),
			"at": func() -> Vector2: return _upper(EDGE), "done": func() -> bool: return Tutorial.level_of(t.me.position)["level"] == 0 and t.me.is_free_to_act()},
		{"title": "The basement", "text": "Below the shack is the basement with a hook of four sides. It has only one way out: who is hooked there is hard to save. But there is a chest, too.\nHave a look.",
			"at": func() -> Vector2: return _basement(), "done": func() -> bool: return Tutorial.level_of(t.me.position)["level"] == -1},
		{"title": "The chase", "text": "Now all of it together. A clumsy cat hunts you: [b]stay on your feet for 25 seconds[/b]. Run round the walls, use the window and the pallet, get out of its sight. Close windows are blocked if you use one too often in a chase.",
			"at": func() -> Vector2: return Vector2.INF if t.note.has("on") else _at(Vector2(43, 60)),
			"start": func() -> void:
				t.renew("pallet", _at(Vector2(36, 69)))
				if t.me.item == Rules.Item.NONE and Tutorial.level_of(t.me.position)["level"] != 0:
					t.me.position = _at(Vector2(10, 50))
					t.me._fit_camera(),
			"tick": func(_delta: float) -> void:
				if not t.note.has("on") and t.reached(_at(Vector2(43, 60)), 3.0):
					t.note["on"] = true
					t.put(t.cat, _at(Vector2(43, 48)))
					t.let_play(t.cat)
				if t.me.health == Rules.Health.DYING:
					t.open(t.index),
			"done": func() -> bool: return t.for_time(t.note.has("on") and t.me.health != Rules.Health.DYING, 25.0)},
	]


## A cell of the house as seen on the ground, on its upper floor.
static func _upper(cells: Vector2) -> Vector2:
	for stairs: Dictionary in MapGenerator.staircases:
		if MapGenerator.level_at(stairs["b_area"].position)["level"] == 1:
			return Tutorial.cell(cells.x, cells.y) + Vector2(stairs["offset"]) * Rules.CELL_SIZE
	return Vector2.INF


## At the top of the stairs, and at the bottom of those down.
static func _upstairs() -> Vector2:
	return _landing(1)


static func _basement() -> Vector2:
	return _landing(-1)


static func _landing(level: int) -> Vector2:
	for stairs: Dictionary in MapGenerator.staircases:
		if MapGenerator.level_at(stairs["b_area"].position)["level"] == level:
			return stairs["mouth_b"] + (Vector2(stairs["shape"]["dir_b"]) * 1.5 + Vector2(stairs["offset"])) * Rules.CELL_SIZE
	return Vector2.INF


# --- Getting out ------------------------------------------------------------------------

func _endgame() -> Array:
	return [
		{"title": "The hatch", "text": "If you are the last mouse left, a hatch opens somewhere, and you hear the wind in it. Stand beside it and press {vault}: you are out. The cat can close it, so be quick.",
			"at": _at(HATCH), "start": func() -> void: t.objects.set_hatch(MatchObjects.HatchState.OPEN),
			"done": func() -> bool: return t.me.health == Rules.Health.ESCAPED},
		{"title": "The exit gates", "text": "Once enough generators run, the gates have power. Hold {interact} at the [b]switch[/b] beside a gate until it opens.",
			"at": func() -> Vector2:
				var gate: Dictionary = _gate()
				return NavGrid.center_of(gate["switch"]),
			"start": func() -> void:
				t.objects.set_hatch(MatchObjects.HatchState.HIDDEN)
				for i in t.objects.gates.size():
					t.rules.reset_thing("gate", i)
				t.objects.set_collapse(-1.0)
				t.objects.power_gates(),
			"done": func() -> bool: return _gate()["open"]},
		{"title": "The collapse", "text": "That [b]bell[/b] is heard by everyone, wherever they are: a gate is open, and the [b]collapse[/b] begins. The bar at the top runs out, and the clock in the music ticks faster and faster. Who is still here at the end dies.\nRun out through the gate!",
			"at": func() -> Vector2: return NavGrid.center_of(_gate()["cells"][2]),
			"start": func() -> void:
				if not _gate()["open"]:
					t.rules.fill_thing("gate", t.objects.gates.find(_gate()))
				if t.objects.collapse_left < Rules.COLLAPSE_TIME / 2.0: # (or it goes on from the last lesson)
					t.objects.set_collapse(-1.0)
					t.objects.set_collapse(Rules.COLLAPSE_TIME),
			"done": func() -> bool: return t.me.health == Rules.Health.ESCAPED},
	]


## The one in the south, near the hatch.
func _gate() -> Dictionary:
	for gate: Dictionary in t.objects.gates:
		if gate["cells"][0].y == gate["cells"][1].y:
			return gate
	return t.objects.gates[0]
