class_name MatchSense
extends RefCounted
## How the match stands, as everybody in it can tell (who hangs, who is out, how many generators
## are left), and what that makes of a risk: the same deed is brave with four mice alive, and
## foolish with one.

const NOW_OR_NEVER := 12.0 ## Seconds: somebody has to go for the one on the hook, cat or no cat.

var alive := 0 ## Mice still in the match, hooked ones too.
var up := 0 ## Of these, on their feet and free.
var hooked := 0
var generators_left := 0
var powered := false
var gate_open := false
var collapse_left := -1.0


static func of(me: PlayerCharacter, objects: MatchObjects) -> MatchSense:
	var sense := MatchSense.new()
	for node in me.get_parent().get_children():
		var c := node as PlayerCharacter
		if c == null or c.role != Rules.Role.MOUSE or c.is_queued_for_deletion() or c.health in [Rules.Health.DEAD, Rules.Health.ESCAPED]:
			continue
		sense.alive += 1
		if c.health == Rules.Health.HOOKED:
			sense.hooked += 1
		elif c.health != Rules.Health.DYING and c.carried_by == null:
			sense.up += 1
	sense.powered = objects.powered
	sense.generators_left = maxi(objects.required_generators - objects.done_generators(), 0)
	sense.gate_open = objects.gates.any(func(gate: Dictionary) -> bool: return gate["open"])
	sense.collapse_left = objects.collapse_left
	return sense


## What it costs `mouse` to be caught now, 0 to 1: a fresh one a hook, the third time its life.
static func at_stake(mouse: PlayerCharacter) -> float:
	return [0.35, 0.6, 1.0][clampi(mouse.hook_count, 0, 2)]


## How ready `me` is to risk something for `friend`: more when the friend's life is at stake than
## its own, less the fewer there are to go on if both are lost.
func nerve(me: PlayerCharacter, friend: PlayerCharacter) -> float:
	var ratio := at_stake(friend) / at_stake(me)
	if me.health == Rules.Health.INJURED:
		ratio *= 0.5
	if up <= 1: # the last one on its feet: if it goes down, all is lost
		ratio *= 0.55
	elif up == 2 and hooked > 0:
		ratio *= 0.8
	return clampf(ratio, 0.1, 2.5)


## Times how much a mouse wants `option` (MouseBrain._options()) as things stand.
func weigh(me: PlayerCharacter, option: Dictionary, friend: PlayerCharacter) -> float:
	match option["kind"]:
		"unhook":
			# The second stage ends its life; with two left a rescue is the only way back into the game.
			var worth := lerpf(nerve(me, friend), 1.0, 0.5) if friend else 1.0
			if gate_open and at_stake(me) >= 1.0 and me.health == Rules.Health.INJURED:
				worth *= 0.5
			worth = clampf(worth * (1.3 if alive <= 3 else 1.0), 0.4, 1.8)
			if friend:
				var spare := seconds_to_spare(me, friend)
				if spare < 0.0 and friend.hook_stage == 2:
					worth *= 0.3 # too late for that one
				elif spare < NOW_OR_NEVER:
					worth *= 2.2
			return worth
		"heal":
			return 1.3 if friend and friend.health == Rules.Health.DYING and alive <= 3 else 1.0
		"repair":
			if alive == 1 and generators_left > 1:
				return 0.5 # it will not get all of them done: the hatch is nearer
			return 1.35 if generators_left == 1 else 1.0
		"explore":
			return 2.5 if alive == 1 and generators_left > 1 else 1.0
		"chest", "take":
			return 0.6 if generators_left <= 1 or alive <= 2 else 1.0
	return 1.0


## With a gate open: is there something to be done for `friend` that is worth not walking out? Each of them
## is a life; going back is good if it is likelier to save one than to lose its own.
func worth_staying(me: PlayerCharacter, friend: PlayerCharacter, guarded: bool) -> bool:
	if not (friend.is_in_play() or friend.health == Rules.Health.HOOKED):
		return false
	var way := me.position.distance_to(friend.position) / Rules.CELL_SIZE * 1.3 / Rules.MOUSE_RUN_SPEED
	if collapse_left >= 0.0 and collapse_left < way * 2.0 + 12.0:
		return false # neither of them would get out
	var chance := 0.75 if me.health == Rules.Health.HEALTHY else 0.45
	if guarded:
		chance -= 0.3
	match friend.health:
		Rules.Health.HOOKED:
			return seconds_to_spare(me, friend) > (-Rules.HOOK_STAGE_TIME if friend.hook_stage < 2 else 0.0) and chance > 0.4
		Rules.Health.DYING:
			return chance - 0.1 > 0.4
	return (friend.in_chase or friend.carried_by != null) and me.health == Rules.Health.HEALTHY and way < 6.0


## Seconds `me` may still lose before it has to set off to have `friend` off the hook in this stage: the
## next one costs it a life, or its last.
static func seconds_to_spare(me: PlayerCharacter, friend: PlayerCharacter) -> float:
	return friend.hook_left - me.position.distance_to(friend.position) / Rules.CELL_SIZE * 1.3 / Rules.MOUSE_RUN_SPEED - Rules.UNHOOK_TIME


## For a cat: times how long it hunts one mouse. When the mice are nearly done every second on a
## healthy one is a second too long; with few of them left nothing else matters.
func patience(mouse: PlayerCharacter) -> float:
	var times := 1.0
	if alive <= 2:
		times *= 1.6
	elif generators_left <= 1 and not powered:
		times *= 0.8
	if powered:
		times *= 1.5 # (no generators to go back to)
	if mouse.hook_count >= Rules.HOOKS_TO_SACRIFICE - 1:
		times *= 1.3
	return times
