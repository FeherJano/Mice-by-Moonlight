class_name TutorialCat
extends RefCounted
## The lessons of the cat (see Tutorial), on the same map as the mouse's.

const PALLET := Vector2(36, 69)
const WINDOW := Vector2(42.5, 63)
const LOCKER := Vector2(70.5, 29)
const GENERATOR := Vector2(65.5, 38.5)
const HOOK := Vector2(9, 55)
const HATCH := Vector2(66, 68)

var t: Tutorial


func _init(tutorial: Tutorial) -> void:
	t = tutorial


func _at(cells: Vector2) -> Vector2:
	return Tutorial.cell(cells.x, cells.y)


func lessons() -> Array:
	return _hunting() + _hooks() + _tracking() + _obstacles() + _endgame()


func _mouse_near(cells: float, health := Rules.Health.HEALTHY) -> void:
	t.put(t.pal, t.beside(cells), health)


# --- Catching ---------------------------------------------------------------------------

func _hunting() -> Array:
	return [
		{"title": "Walking and looking", "text": "You are the cat. Walk with {move_up} {move_left} {move_down} {move_right}, and look with the [b]mouse pointer[/b]: you see only what is in front of you.\nGo to the arrow.",
			"at": _at(Vector2(20, 14)), "done": func() -> bool: return t.reached(_at(Vector2(20, 14)))},
		{"title": "A swipe", "text": "Look at the mouse, go close and click {attack} for a quick swipe. The first hit only injures it, and it gets a burst of speed. Afterwards you are slow for a moment.",
			"at": func() -> Vector2: return t.pal.position, "start": func() -> void: _mouse_near(6.0),
			"done": func() -> bool: return t.pal.health != Rules.Health.HEALTHY},
		{"title": "A lunge", "text": "[b]Hold[/b] {attack} to lunge: a leap forward that reaches farther. If you miss, you are slow for longer. Bring this injured mouse down with a lunge from two or three steps away.",
			"at": func() -> Vector2: return t.pal.position, "start": func() -> void: _mouse_near(6.0, Rules.Health.INJURED),
			"tick": func(_delta: float) -> void:
				if t.pal.health == Rules.Health.DYING and not t.me._attack_held:
					_mouse_near(6.0, Rules.Health.INJURED), # (that was a click)
			"done": func() -> bool: return t.pal.health == Rules.Health.DYING and t.me._attack_held},
	]


# --- Hooks ------------------------------------------------------------------------------

func _hooks() -> Array:
	return [
		{"title": "Picking up", "text": "The mouse is down and bleeds. Look at it and press {vault} to pick it up. Its friends may heal it, so don't leave it for long.",
			"keep": true, "at": func() -> Vector2: return t.pal.position, "start": func() -> void:
				if t.pal.ghost or t.pal.health != Rules.Health.DYING:
					_mouse_near(4.0, Rules.Health.DYING),
			"done": func() -> bool: return t.me.carrying != null},
		{"title": "Hooking", "text": "Carry it to a [b]hook[/b], look at the hook and press {vault}. In a match the mouse wiggles on your shoulder, pulls you off your way and gets free in the end, so choose a near one. Others who stand in your way you can still hit.",
			"keep": true, "at": _at(HOOK), "start": func() -> void:
				if t.me.carrying != t.pal:
					t.me.dev_reset(Rules.Health.HEALTHY)
					t.put(t.pal, t.me.position, Rules.Health.DYING)
					t.me.pick_up(t.pal),
			"done": func() -> bool: return t.pal.health == Rules.Health.HOOKED},
		{"title": "What hooks do", "text": "On the first hook a mouse waits for its friends, on the second it struggles for its life, and [b]the third kills it[/b]. If nobody comes, it dies sooner. The mice come to save it: hunt them, but don't just stand beside the hook.\nPress [color=#8a2d12][b]Enter[/b][/color] to go on.",
			"keep": true, "tick": func(_delta: float) -> void: t.pal._hook_left = Rules.HOOK_STAGE_TIME},
	]


# --- Finding ----------------------------------------------------------------------------

func _tracking() -> Array:
	return [
		{"title": "Following tracks", "text": "A running mouse leaves [b]tracks[/b], an injured one blood as well. The fresher, the brighter. Follow these and hit the mouse at their end.",
			"start": func() -> void:
				_mouse_near(6.0)
				t.note["to"] = _at(Vector2(33, 47)),
			"tick": func(_delta: float) -> void: t.go(t.pal, t.note["to"], true),
			"done": func() -> bool: return t.pal.health != Rules.Health.HEALTHY},
		{"title": "Kicking a generator", "text": "The mice were at this one. Look at it and press {vault} to kick it: it loses some of the work at once and more and more by itself, until a mouse takes hold of it again.",
			"at": _at(GENERATOR), "start": func() -> void:
				t.renew("generator", _at(GENERATOR))
				t.objects.add_generator_progress(Tutorial.nearest(t.objects.generators, _at(GENERATOR)), 0.6),
			"done": func() -> bool: return t.generator(_at(GENERATOR))["regressing"]},
		{"title": "Noises and lockers", "text": "A fast vault, a failed skill check, rushing into a locker: loud noises show you [b]where they came from[/b]. One came from that locker. Look at it and press {vault} to search it.",
			"at": _at(LOCKER) + Vector2(0, 20), "start": func() -> void:
				var which := Tutorial.nearest(t.objects.lockers, _at(LOCKER))
				var locker: Dictionary = t.objects.lockers[which]
				t.put(t.pal, MatchObjects.front_spot(locker))
				t.rules._enter_locker(t.pal, which)
				t.rules.markers.report_loud_noise(locker["center"]),
			"done": func() -> bool: return t.me.carrying != null},
	]


# --- What the mice do about it ------------------------------------------------------------

func _obstacles() -> Array:
	return [
		{"title": "Up the stairs", "text": "Mice hide on upper floors and in the basement as well. Walk up the stairs of the house.",
			"at": func() -> Vector2: return TutorialMouse._upstairs(), "done": func() -> bool: return Tutorial.level_of(t.me.position)["level"] == 1},
		{"title": "And down after them", "text": "You need not take the stairs back: climb out of the [b]window[/b] in the east wall with {vault}. You land on your feet a little later than you would like.",
			"start": func() -> void:
				if Tutorial.level_of(t.me.position)["level"] != 1:
					t.me.position = TutorialMouse._upstairs()
					t.me._fit_camera(),
			"at": func() -> Vector2: return TutorialMouse._upper(Vector2(42, 42)), "done": func() -> bool: return Tutorial.level_of(t.me.position)["level"] == 0},
		{"title": "Vaulting", "text": "You can climb through windows, too, with {vault}, but you are [b]slower than a mouse[/b]. Often it is better to go round.",
			"at": _at(WINDOW), "start": func() -> void: t.me._last_vault = "",
			"done": func() -> bool: return t.me._last_vault != "" and t.me.posture != Rules.Posture.VAULT},
		{"title": "The pallet", "text": "A mouse waits behind a pallet. Go for it, and see what it does.",
			"at": func() -> Vector2: return t.pal.position, "start": _set_trap, "tick": func(_delta: float) -> void:
				t.look(t.pal, t.me.position)
				var pallet: Dictionary = t.objects.pallets[Tutorial.nearest(t.objects.pallets, _at(PALLET))]
				if pallet["state"] == MatchObjects.PalletState.UP and t.pal.action_name == "" \
						and Tutorial.apart(t.me.position, pallet["center"]) < 1.5:
					t.press(t.pal)
				elif pallet["state"] == MatchObjects.PalletState.DOWN and t.me._stun_left <= 0.0:
					_set_trap(),
			"done": func() -> bool: return t.me._stun_left > 0.0},
		{"title": "Breaking the pallet", "text": "It fell on you: you were stunned and saw nothing for a moment. Mice climb over a dropped pallet, you can't. Look at it and press {vault} to [b]break it[/b], then it is gone for good.",
			"at": _at(PALLET), "start": func() -> void: t.objects.set_pallet(Tutorial.nearest(t.objects.pallets, _at(PALLET)), MatchObjects.PalletState.DOWN),
			"done": func() -> bool: return t.objects.pallets[Tutorial.nearest(t.objects.pallets, _at(PALLET))]["state"] == MatchObjects.PalletState.BROKEN},
		{"title": "The flashlight", "text": "A mouse can blind you with a flashlight, but only if you [b]look at it[/b]. When the light catches you, turn away. See what happens if you don't, or look away for three seconds.",
			"start": func() -> void:
				_mouse_near(6.0)
				t.give(t.pal, Rules.Item.FLASHLIGHT, Rules.Quality.EPIC),
			"at": func() -> Vector2: return t.pal.position, "tick": _shine_at_me,
			"done": func() -> bool: return t.me.blind or t.for_time(t.pal.is_shining() and not Flashlights.faces(t.me, t.pal.position), 3.0)},
		{"title": "The chase", "text": "Now hunt a clumsy mouse and bring it down: two hits. If you see it for long without hitting, your [b]bloodlust[/b] makes you faster and faster, until you hit, break something or lose it.",
			"at": func() -> Vector2: return t.pal.position, "start": func() -> void:
				t.renew("pallet", _at(PALLET))
				_mouse_near(9.0)
				t.let_play(t.pal),
			"done": func() -> bool: return t.pal.health == Rules.Health.DYING},
	]


func _set_trap() -> void:
	t.renew("pallet", _at(PALLET))
	var side := signf(t.me.position.x - _at(PALLET).x)
	t.put(t.pal, _at(PALLET) - Vector2((side if side != 0.0 else 1.0) * 1.3 * Rules.CELL_SIZE, 0))


func _shine_at_me(_delta: float) -> void:
	if Tutorial.apart(t.pal.position, t.me.position) > 9.0 or not Sight.can_see(t.pal, t.me, t.world):
		t.go(t.pal, t.me.position)
	else:
		t.stand(t.pal)
	t.look(t.pal, t.me.position)
	t.pal.facing = t.pal.position.direction_to(t.me.position)
	t.pal.item_charge = 1.0
	t.pal._input.use_item = true
	t.pal._input.light_on = t.pal.light_target
	t.pal._input.light_at = t.pal.light_spot


# --- The end ----------------------------------------------------------------------------

func _endgame() -> Array:
	return [
		{"title": "Perks", "text": "In a match you can also choose a [b]perk[/b], in the lobby. Perks help you and change how you play. They are [b]passive[/b]: you need not press anything, they work by themselves. What each does you can read there.\nPress [color=#8a2d12][b]Enter[/b][/color] to go on."},
		{"title": "The hatch", "text": "For the last mouse left a hatch opens. Look at it and press {vault} to [b]close it[/b]. Then only the gates remain: they get power, a [b]bell[/b] tells everyone, and the [b]collapse[/b] begins.",
			"at": _at(HATCH), "start": func() -> void:
				for i in t.objects.gates.size():
					t.rules.reset_thing("gate", i)
				t.objects.set_hatch(MatchObjects.HatchState.OPEN),
			"done": func() -> bool: return t.objects.hatch_state == MatchObjects.HatchState.CLOSED},
		{"title": "The last mouse", "text": "The mouse runs for the open gate in the south. Bring it down before it is out! The bar at the top runs out and the clock in the music ticks faster and faster: whoever is still here at the end dies, so guard the gates.",
			"at": func() -> Vector2: return t.pal.position, "start": func() -> void:
				var which := t.objects.gates.find(TutorialMouse.new(t)._gate())
				t.rules.fill_thing("gate", which)
				t.objects.set_collapse(Rules.COLLAPSE_TIME)
				t.note["to"] = NavGrid.center_of(t.objects.gates[which]["cells"][2])
				t.put(t.pal, _at(Vector2(70, 45)), Rules.Health.INJURED),
			"tick": func(_delta: float) -> void:
				if t.pal.health == Rules.Health.INJURED:
					t.go(t.pal, t.note["to"], true)
				elif not t.pal.is_in_play():
					t.open(t.index), # (it got out: once more)
			"done": func() -> bool: return t.pal.health == Rules.Health.DYING},
	]
