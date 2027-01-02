class_name MouseHelp
extends RefCounted
## What a mouse bot can do for a teammate in trouble besides taking it off the hook: take a blow
## for it, stand in the way of a cat that carries it, blind or stun that cat so that it drops it,
## make a noise somewhere else, keep near a chase to be there when it ends. Each comes as an option
## among the mouse's goals (MouseBrain._options()), worth as much as it can bring at the risk it
## takes (MatchSense.nerve()); how much of this a bot thinks of, its level says (BotSkill, "helps").

const KINDS := ["flash", "pallet save", "block", "shield", "noise", "shadow"]
const NEAR_CHASE := 12.0 ## Cells it keeps from a chase it follows.
const NOISE_RANGE := [14.0, 45.0] ## Cells from the cat to a locker worth slamming.
const NOISE_AGAIN := 25.0 ## Seconds.

var brain: MouseBrain
var _noisy_at := -INF
var _rolls := {} # what it has thought of in this emergency: "kind id" -> [yes or no, until when]


func _init(mind: MouseBrain) -> void:
	brain = mind


## Whether it thinks of `kind` for `friend` (decided once in a while, not every time it is asked).
func _thinks_of(kind: String, friend: PlayerCharacter) -> bool:
	var key := "%s %d" % [kind, friend.peer_id]
	if not _rolls.has(key) or brain._clock > _rolls[key][1]:
		_rolls[key] = [randf() < brain.skill["helps"], brain._clock + 12.0]
	return _rolls[key][0]


## The corners of the cat's way to the hook nearest to it.
static func _way_to_hook(cat: PlayerCharacter, world: WorldMap, objects: MatchObjects) -> PackedVector2Array:
	var nearest := Vector2.INF
	for i in objects.hooks.size():
		var spot := objects.hook_spot(i)
		if objects.hooks[i]["occupant"] == 0 and (nearest == Vector2.INF or cat.position.distance_to(spot) < cat.position.distance_to(nearest)):
			nearest = spot
	return NavGrid.of(world).corners(cat.position, nearest, true) if nearest != Vector2.INF else PackedVector2Array()


func options(mice: Array[PlayerCharacter], world: WorldMap, objects: MatchObjects) -> Array:
	var list: Array = []
	var me := brain.me
	if me.health not in [Rules.Health.HEALTHY, Rules.Health.INJURED]:
		return list
	for friend in mice:
		if not brain._known(friend) or not MapGenerator.same_level(friend.position, me.position):
			continue
		var nerve := brain.sense.nerve(me, friend) * BotTuning.number("help")
		if nerve < 0.3:
			continue
		if friend.carried_by:
			list.append_array(_for_carried(friend, nerve, world, objects))
		elif friend.health == Rules.Health.DYING and brain._cat_seen_within(1.5) and brain._cat_at.distance_to(friend.position) < 6.0 * Rules.CELL_SIZE:
			if _has_light() and _thinks_of("flash", friend):
				list.append(_option("flash", friend, 2.6 * nerve, friend.position))
		elif friend.in_chase and not me.in_chase:
			list.append_array(_for_chased(friend, nerve, objects))
	return list


func _option(kind: String, friend: PlayerCharacter, urgency: float, spot: Vector2, more := {}) -> Dictionary:
	return {"kind": kind, "key": "%s %d" % [kind, friend.peer_id], "urgency": urgency, "target": friend.peer_id, "spot": spot}.merged(more)


func _has_light() -> bool:
	return brain.me.item == Rules.Item.FLASHLIGHT and brain.me.item_charge > 0.15


## The cat has it on its shoulder: how long to the hook, and how long until it has wriggled free?
func _for_carried(friend: PlayerCharacter, nerve: float, world: WorldMap, objects: MatchObjects) -> Array:
	var list: Array = []
	var me := brain.me
	var cat := friend.carried_by
	var far := me.position.distance_to(cat.position) / Rules.CELL_SIZE
	if far > 40.0:
		return list
	if _has_light() and _thinks_of("flash", friend):
		list.append(_option("flash", friend, 3.0 * nerve, cat.position))
	var way := _way_to_hook(cat, world, objects)
	if way.size() < 2:
		return list
	var speed := Rules.CAT_SPEED * Rules.CARRY_SPEED
	var left := NavGrid.length_of(way) / speed
	# A standing pallet on the cat's way, and there before it?
	if _thinks_of("pallet save", friend):
		for i in objects.pallets.size():
			var pallet: Dictionary = objects.pallets[i]
			if pallet["state"] != MatchObjects.PalletState.UP:
				continue
			var center: Vector2 = pallet["center"]
			var gone := 0.0
			for k in range(1, way.size()):
				var near := Geometry2D.get_closest_point_to_segment(center, way[k - 1], way[k])
				if near.distance_to(center) < 1.3 * Rules.CELL_SIZE and absf((way[k] - way[k - 1]).normalized().dot(pallet["across"])) > 0.5:
					gone += way[k - 1].distance_to(near) / Rules.CELL_SIZE
					var beyond: float = signf((way[k] - way[k - 1]).dot(pallet["across"]))
					var spot: Vector2 = center + pallet["across"] * beyond * 1.2 * Rules.CELL_SIZE
					var mine := me.position.distance_to(spot) / Rules.CELL_SIZE / Rules.MOUSE_RUN_SPEED
					if gone > 3.0 and mine * 1.2 < gone / speed:
						list.append(_option("pallet save", friend, 3.4 * nerve, spot, {"pallet": i}))
					break
				gone += way[k - 1].distance_to(way[k]) / Rules.CELL_SIZE
	# In its way: that costs a blow, perhaps, and pays if the time it takes sets the friend free.
	var free_in := Rules.WIGGLE_TIME * (1.0 - clampf(friend._wiggle / Rules.WIGGLE_TIME, 0.0, 1.0))
	if me.health == Rules.Health.HEALTHY and far / Rules.MOUSE_RUN_SPEED < left and free_in - left < 7.0 and _thinks_of("block", friend):
		list.append(_option("block", friend, 2.2 * nerve, _ahead_on(way, 2.2)))
	return list


static func _ahead_on(way: PackedVector2Array, cells: float) -> Vector2:
	return ChaseReader.walk_along(way, minf(cells, NavGrid.length_of(way)) * Rules.CELL_SIZE, 1)[0]


func _for_chased(friend: PlayerCharacter, nerve: float, objects: MatchObjects) -> Array:
	var list: Array = []
	var me := brain.me
	var far := me.position.distance_to(friend.position) / Rules.CELL_SIZE
	# One more blow and it hangs for the last time: a fresh mouse takes that blow.
	if friend.health == Rules.Health.INJURED and me.health == Rules.Health.HEALTHY and nerve >= 1.5 and far < 22.0 \
			and brain._cat_seen_within(1.0) and _thinks_of("shield", friend):
		list.append(_option("shield", friend, 2.4 * nerve, friend.position))
	# A slammed locker somewhere else: the cat may come and look.
	if brain._cat_at != Vector2.INF and brain._clock - _noisy_at > NOISE_AGAIN and _thinks_of("noise", friend):
		var best := -1
		for i in objects.lockers.size():
			var away: float = objects.lockers[i]["center"].distance_to(brain._cat_at) / Rules.CELL_SIZE
			if away > NOISE_RANGE[0] and away < NOISE_RANGE[1] and objects.lockers[i]["occupant"] == 0 \
					and MapGenerator.same_level(objects.lockers[i]["center"], me.position) \
					and (best < 0 or me.position.distance_to(objects.lockers[i]["center"]) < me.position.distance_to(objects.lockers[best]["center"])):
				best = i
		if best >= 0 and me.position.distance_to(objects.lockers[best]["center"]) < 12.0 * Rules.CELL_SIZE:
			list.append(_option("noise", friend, 0.6 * nerve, MatchObjects.front_spot(objects.lockers[best]), {"locker": best}))
	# Near enough to be there when it goes down or gets away, not so near that the cat changes its mind.
	if friend.health == Rules.Health.INJURED and far < 45.0 and _thinks_of("shadow", friend):
		list.append(_option("shadow", friend, 0.45 * nerve, friend.position))
	return list


## Whether it goes through with this although the cat is near.
func is_brave(goal: Dictionary) -> bool:
	return goal.get("kind", "") in ["flash", "pallet save", "block", "shield"]


func is_valid(goal: Dictionary, objects: MatchObjects) -> bool:
	var friend := brain.mouse(goal["target"])
	if friend == null or brain.me.health not in [Rules.Health.HEALTHY, Rules.Health.INJURED]:
		return false
	match goal["kind"]:
		"flash":
			return _has_light() and (friend.carried_by != null or friend.health == Rules.Health.DYING)
		"pallet save":
			return friend.carried_by != null and objects.pallets[goal["pallet"]]["state"] == MatchObjects.PalletState.UP
		"block":
			return friend.carried_by != null and brain.me.health == Rules.Health.HEALTHY
		"shield":
			return friend.in_chase and friend.health == Rules.Health.INJURED and brain.me.health == Rules.Health.HEALTHY and brain._cat_seen_within(1.5)
		"noise":
			return friend.in_chase or friend.carried_by != null
	return friend.in_chase


func pursue(goal: Dictionary, delta: float, world: WorldMap, objects: MatchObjects) -> void:
	var me := brain.me
	var friend := brain.mouse(goal["target"])
	var cat := friend.carried_by if friend.carried_by else brain._cat
	brain.reason = "%s for %s" % [goal["kind"], friend.display_name]
	match goal["kind"]:
		"flash":
			if not brain._blind_the_cat(delta, world):
				brain._go(cat.position if cat else friend.position, delta, world)
		"pallet save":
			_save_with_pallet(goal, cat, delta, world, objects)
		"block":
			var way := _way_to_hook(cat, world, objects)
			if way.size() > 1:
				goal["spot"] = _ahead_on(way, 1.4)
			brain._go(goal["spot"], delta, world)
		"shield":
			# Between the two, nearer to the friend, and a step behind it as it runs.
			var gap := friend.position.distance_to(brain._cat_at) / Rules.CELL_SIZE
			brain._go(friend.position + friend.position.direction_to(brain._cat_at) * minf(gap * 0.5, 1.6) * Rules.CELL_SIZE, delta, world)
		"noise":
			if me.locker_index >= 0 or objects.locker_near(me.position) == goal["locker"]:
				brain.input.run = true
				brain.input.vault_presses += 1
				if me.locker_index < 0:
					_noisy_at = brain._clock
					brain._slam = true
				return
			brain._go(goal["spot"], delta, world)
		"shadow":
			goal["spot"] = friend.position
			var near := me.position.distance_to(friend.position) / Rules.CELL_SIZE
			if near > NEAR_CHASE:
				brain._go(friend.position, delta, world)
			brain.input.run = near > NEAR_CHASE * 2.0 # (no scratch marks near by)


## Waits beyond the pallet, and pulls it down so that it falls on the cat as that walks under it.
func _save_with_pallet(goal: Dictionary, cat: PlayerCharacter, delta: float, world: WorldMap, objects: MatchObjects) -> void:
	var pallet: Dictionary = objects.pallets[goal["pallet"]]
	var depth: float = absf((cat.position - pallet["center"]).dot(pallet["across"])) / Rules.CELL_SIZE
	var beside: float = absf((cat.position - pallet["center"]).dot(pallet["across"].orthogonal()))
	if objects.pallet_near(brain.me.position, MatchObjects.PalletState.UP) == goal["pallet"]:
		var coming := maxf(cat.velocity.dot(cat.position.direction_to(pallet["center"])) / Rules.CELL_SIZE, 0.0) * Rules.PALLET_DROP_TIME
		if depth - coming < Rules.PALLET_STUN_REACH * 0.8 and beside < pallet["half"]:
			brain.input.vault_presses += 1
		return
	brain._go(goal["spot"], delta, world)
