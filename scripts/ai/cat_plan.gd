class_name CatPlan
extends RefCounted
## How a cat bot spends its time. Everything it could do is worth something (a share of a mouse's
## life, or of a generator) and takes so many seconds; it does what brings the most in a second.
## Hooking a mouse for the third time is worth far more than for the first; but while it runs after
## one, the others repair, so a chase that drags on gets dearer, and somebody who is easier to get,
## or a generator about to be done, may be the better use of the time. How long each mouse lasts it
## learns from its chases.

const HIT_TIME := 12.0 ## Seconds a hit takes on the whole, until it knows a mouse better.
const KNOWS_AFTER := 2.0 ## Hits that guess counts for.
const LOADED := 7.0 ## Seconds from a mouse on the ground to having it on a hook, on the whole.
const REFUGE_TIME := 1.6 ## Seconds every standing pallet and window near it gains a mouse.
const SWITCH := 1.35 ## Something else has to be this much better.
const HOOKED := [0.3, 0.42, 1.0] ## What a hook is worth: the first, the second, and the one that kills.
const LOSES_IT := 0.3 ## The chance that a mouse gets away if the cat does something else first.
const FAIRLY_LEFT_ALONE := 20.0 ## Seconds a kicked generator goes back until somebody comes.

var brain: CatBrain
var _lasted := {} # mouse id -> [hits, seconds they took]
var _misses := {} # mouse id -> [lunges, those that missed]
var _liking := {} # mouse id -> how wrong it judges that one (bots that are not so good)


func _init(mind: CatBrain) -> void:
	brain = mind


# --- What it learns about each of them --------------------------------------------

func hit_after(mouse: PlayerCharacter, seconds: float, got_it: bool) -> void:
	var seen: Array = _lasted.get_or_add(mouse.peer_id, [0.0, 0.0])
	seen[0] += 1.0 if got_it else 0.5
	seen[1] += minf(seconds, 60.0)


## Seconds a hit on `mouse` takes.
func seconds_a_hit(mouse: PlayerCharacter) -> float:
	var seen: Array = _lasted.get(mouse.peer_id, [0.0, 0.0])
	return (HIT_TIME * KNOWS_AFTER + seen[1]) / (KNOWS_AFTER + seen[0])


func lunged(mouse: PlayerCharacter, missed: bool) -> void:
	var seen: Array = _misses.get_or_add(mouse.peer_id, [0.0, 0.0])
	seen[0] += 1.0
	seen[1] += 1.0 if missed else 0.0


## Cells nearer it has to be for a lunge at one that steps aside: the more it has missed it, the nearer.
func wary(mouse: PlayerCharacter) -> float:
	var seen: Array = _misses.get(mouse.peer_id, [0.0, 0.0])
	return 1.6 * seen[1] / (seen[0] + 2.0) if brain.skill["learns"] else 0.0


# --- What things are worth --------------------------------------------------------

## To have `mouse` on a hook.
func worth(mouse: PlayerCharacter) -> float:
	var sense := brain._sense
	var value: float = HOOKED[clampi(mouse.hook_count, 0, 2)]
	if mouse.hook_count >= 2 and sense.generators_left >= 2 and not sense.powered:
		value *= 1.15 # one fewer to repair for the rest of the match
	if sense.alive <= 2:
		value *= 1.2
	# One that is at a generator leaves it, too.
	if mouse.action_name == "repair":
		value += 0.5 * generator_worth()
	return value * _liking.get_or_add(mouse.peer_id, 1.0 + randf_range(-0.5, 0.5) * (1.0 - brain.skill["cunning"]))


## A whole generator: the fewer are left, the nearer all of them are to getting out.
func generator_worth() -> float:
	var sense := brain._sense
	if sense.powered or sense.generators_left <= 0:
		return 0.0
	return 0.3 * sense.alive / 4.0 * (1.0 + 1.2 / sense.generators_left)


## Seconds until `mouse` hangs, if the cat goes for it now. A chase without a hit for long will go on
## for long.
func time_for(mouse: PlayerCharacter, objects: MatchObjects, chased := 0.0) -> float:
	var away := brain.me.position.distance_to(mouse.position) / Rules.CELL_SIZE
	var hits := 1.0 if mouse.health == Rules.Health.INJURED else 2.0
	var refuges := 0
	for thing: Dictionary in objects.vaults + objects.pallets:
		if thing.get("state", MatchObjects.PalletState.UP) == MatchObjects.PalletState.UP and mouse.position.distance_to(thing["center"]) < 10.0 * Rules.CELL_SIZE:
			refuges += 1
	return away / (Rules.CAT_SPEED * 0.6) + hits * seconds_a_hit(mouse) + 0.5 * chased + REFUGE_TIME * mini(refuges, 4) + LOADED


func rate(mouse: PlayerCharacter, objects: MatchObjects, chased := 0.0) -> float:
	return worth(mouse) / time_for(mouse, objects, chased)


## To surprise whoever repairs generator `index` (heard, not seen).
func rate_of_visit(index: int, objects: MatchObjects) -> float:
	var center: Vector2 = objects.generators[index]["center"]
	var done: float = brain._progress.get(index, 0.0)
	var hooks := 0.0
	for c in brain._mice():
		hooks += HOOKED[clampi(c.hook_count, 0, 2)] if c.is_in_play() and c != brain._target else 0.0
	var anyone := hooks / maxf(brain._sense.alive - 1, 1.0)
	return (anyone * 0.8 + generator_worth() * (0.3 + 0.7 * done)) \
		/ (brain.me.position.distance_to(center) / Rules.CELL_SIZE / Rules.CAT_SPEED + 2.0 * HIT_TIME + LOADED + 3.0)


## Whether something else is clearly better than going on after `mouse`.
func should_drop(mouse: PlayerCharacter, chased: float, objects: MatchObjects, seen: Array[PlayerCharacter]) -> bool:
	if chased < 6.0 or brain.me.position.distance_to(mouse.position) < 3.5 * Rules.CELL_SIZE:
		return false
	var now := rate(mouse, objects, chased) * SWITCH
	for index: int in brain._repairs:
		if brain._clock - brain._repairs[index] < 3.0 and not objects.generators[index]["done"] and rate_of_visit(index, objects) > now:
			return true
	return seen.any(func(c: PlayerCharacter) -> bool:
		return c != mouse and c.is_in_play() and c.carried_by == null and c.health != Rules.Health.DYING and c.locker_index < 0 and rate(c, objects) > now)


## Is a kick worth it: what it undoes, for the seconds it takes? With a mouse in sight those are
## seconds of a chase, and the mouse may be gone afterwards.
func kick_pays(index: int, objects: MatchObjects, target: PlayerCharacter) -> bool:
	var heavy := brain.me.perk == Perks.Perk.PAWS
	var undone: float = minf(brain._progress.get(index, 0.0), (Rules.PERK_PAWS_LOSS if heavy else Rules.GENERATOR_KICK_LOSS) \
		+ FAIRLY_LEFT_ALONE * Rules.GENERATOR_REGRESS * (Rules.PERK_PAWS_REGRESS if heavy else 1.0))
	var gain := undone * generator_worth()
	var seconds := brain.me.position.distance_to(objects.generators[index]["center"]) / Rules.CELL_SIZE / Rules.CAT_SPEED + Rules.GENERATOR_KICK_TIME
	if target:
		return gain > rate(target, objects) * seconds + LOSES_IT * worth(target) * 0.5
	return gain > 0.004 * seconds # (what a second of patrolling brings)


## Whether to stay by a hook. Early on, with others free to repair, only for a moment; when nobody is
## left to do anything else, as long as it takes.
func camping_pays(since: float) -> bool:
	var sense := brain._sense
	var free := sense.up - 1 # (one of them will come)
	if sense.powered or free <= 0:
		return true
	return since < (22.0 if free == 1 else 4.0)
