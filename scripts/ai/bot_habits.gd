class_name BotHabits
extends RefCounted
## How the bots use what they have: one Habit for every perk and every item. A new perk or item
## gets a row in PERKS or ITEMS here and overrides what it changes; everything else the minds
## (MouseBrain, CatBrain) do by themselves. The scenario `habits` fails for one without a row.
## Numbers are worked out from Rules, never written here: then a changed rule changes the bots.

## What a mind asks its habits. The plain one changes nothing, for what works by itself.
class Habit:
	## Mouse: times how much it wants `option` (MouseBrain._options()).
	func weigh(_brain: MouseBrain, _option: Dictionary) -> float:
		return 1.0

	## Mouse: the same, asked for every perk that anyone in the team has.
	func weigh_for_team(_brain: MouseBrain, _option: Dictionary) -> float:
		return 1.0

	## Mouse: more things it could do.
	func options(_brain: MouseBrain, _world: WorldMap, _objects: MatchObjects) -> Array:
		return []

	## Mouse: the last word on its keys in this frame.
	func finish(_brain: MouseBrain) -> void:
		pass

	## Mouse, for an item: what it is worth to have now (0: nothing, 1: a lot).
	func worth(_brain: MouseBrain) -> float:
		return 0.0

	## Cat: its number `what` (see CatBrain._tuned()), changed.
	func tune(_what: String, value: float) -> float:
		return value

	## Cat: nothing better to do. True if the habit has found something.
	func idle(_brain: CatBrain, _delta: float, _world: WorldMap, _objects: MatchObjects) -> bool:
		return false


## Heals itself where it is quiet; the others need not come for it.
class SelfCare extends Habit:
	func options(brain: MouseBrain, world: WorldMap, _objects: MatchObjects) -> Array:
		if brain.me.health != Rules.Health.INJURED or brain._has_medkit():
			return []
		var spot := brain.me.position if brain._can_heal_itself() else brain._spot_aside(world) # (the key means something else here)
		return [{"kind": "self_heal", "key": "self heal", "urgency": 1.1 if brain.me.terror < 0.2 else 0.3, "spot": spot}]

	func weigh_for_team(brain: MouseBrain, option: Dictionary) -> float:
		if option["kind"] != "heal":
			return 1.0
		var hurt := brain.mouse(option["target"])
		return 0.7 if hurt and hurt.perk == Perks.Perk.SELF_CARE and hurt.health == Rules.Health.INJURED else 1.0


## Goes to a generator where a teammate is or is going, even a long way, but no more than three
## to one. (How much faster they are there is in the urgency already.)
class Teamwork extends Habit:
	const FAR := 90.0

	func weigh_for_team(brain: MouseBrain, option: Dictionary) -> float:
		var crew: Array = option.get("crew", [])
		if crew.is_empty() or crew.size() > 2 or not (crew + [brain.me]).any(func(c: PlayerCharacter) -> bool: return c.perk == Perks.Perk.TEAMWORK):
			return 1.0
		option["scale"] = FAR
		return 1.9


## While someone hangs, the team sees the cat if it is near the hook: if it does not, the way is clear.
class Kindred extends Habit:
	func weigh_for_team(brain: MouseBrain, option: Dictionary) -> float:
		return 1.4 if option["kind"] == "unhook" and not brain._cat_seen_within(1.0) else 1.0


## Keeps its burst for the cat. Found by it, the mouse walks away until the cat is just about to
## reach it, and only then runs. Without a cat it runs when that costs nothing: where it is going
## it stands long enough to get ready again, or the way is long. What is urgent is run for anyway.
class Sprint extends Habit:
	const URGENT := ["escape", "unhook", "distract"]
	const LONG_WAY := 45.0
	const SHORT_WAY := 12.0

	func finish(brain: MouseBrain) -> void:
		var me := brain.me
		if me.perk_active or not brain.input.run or brain.input.direction.is_zero_approx():
			return
		if brain.is_fleeing():
			if me.perk_rest == 0 and brain.skill["cunning"] > 0.3 and not _now(brain):
				brain.input.run = false
				brain.reason += ", saving its sprint"
			return
		if brain._goal.get("kind", "") in URGENT:
			return
		if me.perk_rest > 0:
			brain.input.run = me.terror < 0.2 # (with the cat about it had better be ready soon)
			return
		var way := brain.way_to_goal()
		var quiet := me.terror <= 0.0 and not brain._cat_seen_within(15.0)
		brain.input.run = quiet and (way > LONG_WAY or way > SHORT_WAY and brain.time_at_goal() > Rules.PERK_SPRINT_REST * 0.7)

	## The last moment: a lunge that begins now would just miss.
	func _now(brain: MouseBrain) -> bool:
		if not brain._cat_seen_within(0.4):
			return false
		if brain._cat and brain._cat.attacking:
			return true
		return brain._cat_distance() < last_moment(brain.skill["reaction"], brain._cat.hit_reach() if brain._cat else Rules.ATTACK_REACH + 2.0 * Rules.PLAYER_RADIUS)

	static func last_moment(reaction: float, reach: float) -> float:
		var gain := maxf(Rules.CAT_SPEED * Rules.LUNGE_SPEED - Rules.MOUSE_RUN_SPEED * Rules.PERK_SPRINT_SPEED, 0.0) * Rules.LUNGE_TIME
		return reach + gain + Rules.CAT_SPEED * (reaction + 0.15)


# --- The cat's --------------------------------------------------------------------

## Sooner at the next mouse after a hit: long chases pay.
class Claws extends Habit:
	func tune(what: String, value: float) -> float:
		return value * 1.25 if what == "give up" else value


## Its kicks are worth a longer way.
class Paws extends Habit:
	func tune(what: String, value: float) -> float:
		return value * Rules.PERK_PAWS_LOSS / Rules.GENERATOR_KICK_LOSS if what == "kick range" else value


## Pallets and windows hold it up less: it does not wait at them.
class Bulldozer extends Habit:
	func tune(what: String, value: float) -> float:
		match what:
			"respect":
				return value * Rules.PERK_BULLDOZER * 0.5
			"give up":
				return value / Rules.PERK_BULLDOZER
		return value


## Lies in wait, quite still: near a mouse on a hook, or by a generator somebody has begun.
class Insidious extends Habit:
	const WAIT := 12.0
	const NOT_AGAIN := 45.0
	const NEAR := 30.0 # cells: from further away it does not come for it

	var _spot := Vector2.INF
	var _watched := Vector2.INF
	var _until := 0.0
	var _done := {} # place -> when it may lie there again

	func idle(brain: CatBrain, delta: float, world: WorldMap, objects: MatchObjects) -> bool:
		if _spot == Vector2.INF or brain._clock > _until:
			_spot = Vector2.INF
			_watched = _place(brain, objects)
			if _watched == Vector2.INF:
				return false
			_done[_watched] = brain._clock + NOT_AGAIN
			_spot = brain.hidden_spot_near(_watched, world)
			if _spot == Vector2.INF:
				return false
			_until = brain._clock + WAIT + brain.me.position.distance_to(_spot) / Rules.CELL_SIZE / Rules.CAT_SPEED * 1.5
		brain.reason = "lie in wait"
		if brain.me.position.distance_to(_spot) > 0.8 * Rules.CELL_SIZE:
			brain._go(_spot, delta, world)
			return true
		brain._sweep_aim(delta, brain.me.position.direction_to(_watched))
		return true

	func _place(brain: CatBrain, objects: MatchObjects) -> Vector2:
		var best := Vector2.INF
		var places: Array = brain._hooked_at.values().map(func(entry: Array) -> Vector2: return entry[0])
		if places.is_empty():
			for i: int in brain._progress:
				if not objects.generators[i]["done"] and brain._progress[i] >= 0.15:
					places.append(objects.generators[i]["center"])
		for at: Vector2 in places:
			var far := brain.me.position.distance_to(at)
			if far < NEAR * Rules.CELL_SIZE and MapGenerator.same_level(at, brain.me.position) and brain._clock > _done.get(at, -1.0) \
					and (best == Vector2.INF or far < brain.me.position.distance_to(best)):
				best = at
		return best


# --- The items --------------------------------------------------------------------

class Medkit extends Habit:
	func worth(brain: MouseBrain) -> float:
		return 1.0 if brain.me.health == Rules.Health.INJURED else 0.45

	func options(brain: MouseBrain, _world: WorldMap, _objects: MatchObjects) -> Array:
		if brain.me.health != Rules.Health.INJURED or not brain._has_medkit():
			return []
		return [{"kind": "self_heal", "key": "self heal", "urgency": 1.4, "spot": brain.me.position}]


class Toolbox extends Habit:
	func worth(brain: MouseBrain) -> float:
		return 0.55 if brain.repairs_left() else 0.0

	func finish(brain: MouseBrain) -> void:
		if brain._goal.get("kind", "") == "repair" and brain.input.interact:
			brain.input.use_item = true


## Binoculars at a generator, when a heart beats and the cat is not to be seen.
class Binoculars extends Habit:
	func worth(_brain: MouseBrain) -> float:
		return 0.35

	func finish(brain: MouseBrain) -> void:
		if brain._goal.get("kind", "") == "repair" and brain.input.interact and brain.me.terror > 0.05 and not brain.is_fleeing():
			brain.input.use_item = not brain._cat_seen_within(1.0)
			if brain.input.use_item: # one strip after the other, all around
				brain.input.aim = Vector2.from_angle(brain._clock * 2.0)


## A toy mouse is sent off while the cat can't see which of the two is which.
class Toy extends Habit:
	func worth(_brain: MouseBrain) -> float:
		return 0.35

	func finish(brain: MouseBrain) -> void:
		if brain.is_fleeing():
			brain.input.use_item = not brain._cat_seen_within(0.3) or brain._cat_distance() > 12.0


## (How it blinds: MouseBrain._blind_the_cat().)
class Light extends Habit:
	func worth(_brain: MouseBrain) -> float:
		return 0.5


static var PERKS := {
	Perks.Perk.NONE: Habit, Perks.Perk.SELF_CARE: SelfCare, Perks.Perk.TEAMWORK: Teamwork, Perks.Perk.KINDRED: Kindred,
	Perks.Perk.SPRINT: Sprint, Perks.Perk.CLAWS: Claws, Perks.Perk.PAWS: Paws, Perks.Perk.BULLDOZER: Bulldozer,
	Perks.Perk.INSIDIOUS: Insidious,
}
static var ITEMS := {
	Rules.Item.NONE: Habit, Rules.Item.MEDKIT: Medkit, Rules.Item.TOOLBOX: Toolbox,
	Rules.Item.MAP: Habit, # (a bot knows where things are)
	Rules.Item.TOY: Toy, Rules.Item.BINOCULARS: Binoculars, Rules.Item.FLASHLIGHT: Light,
}
static var _shared := {} # item or perk habit without a memory of its own


static func for_perk(perk: int) -> Habit:
	return PERKS.get(perk, Habit).new()


## The habit for `item`: one for all bots.
static func for_item(item: int) -> Habit:
	if not _shared.has(item):
		_shared[item] = ITEMS.get(item, Habit).new()
	return _shared[item]


## What a chest is worth to a mouse: what lies in it is anyone's guess.
static func worth_of_a_chest(brain: MouseBrain) -> float:
	var sum := 0.0
	for item: int in ITEMS:
		sum += for_item(item).worth(brain)
	return sum / (ITEMS.size() - 1)
