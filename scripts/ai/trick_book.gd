class_name TrickBook
extends RefCounted
## What a bot has learned in this match about the ones it plays against: how much each trick
## brought, against each of them. Every try is a bet that pays in seconds of lead (or of lead
## taken away); what paid is played more, what did not is dropped, and now and then it tries again,
## because people change their minds. Someone it has hardly met it takes for like the others.
## A bot that does not learn (BotSkill) goes by what tricks are worth on the whole (BotTuning).

const PLAIN := "plain" ## No trick at all: what the others are measured by.
const DOUBT := 2.0 ## The worth it starts with counts like so many tries.
const ALIKE := 0.4 ## What was seen of one mouse counts this much for the others.
const FORGET := 0.93 ## Older tries count less and less.
const SPREAD := 0.9 ## How much the worth of a try varies, in seconds: the higher, the more it experiments.

var side := "" ## "cat_" or "mouse_": whose numbers in BotTuning.
var learns := true

var _tries := {} # who -> trick -> [how many (older ones count less), what they brought in all]


func _init(whose: String) -> void:
	side = whose


## The trick of `tricks` to play on `who`, or PLAIN. Uncertain ones get their chance: each worth is
## drawn from what it may be.
func pick(who: int, tricks: Array) -> String:
	var best := PLAIN
	var best_worth := _draw(who, PLAIN)
	for trick: String in tricks:
		var worth := _draw(who, trick)
		if worth > best_worth:
			best = trick
			best_worth = worth
	return best


func _draw(who: int, trick: String) -> float:
	var known := _known(who, trick)
	return known[1] + randfn(0.0, SPREAD) / sqrt(known[0])


## What `trick` brings against `who`, as far as it knows.
func worth(who: int, trick: String) -> float:
	return _known(who, trick)[1]


## [how sure it is, as a number of tries, the worth on average].
func _known(who: int, trick: String) -> Array:
	var sure := DOUBT
	var sum := (0.0 if trick == PLAIN else BotTuning.number(side + trick)) * DOUBT
	if learns:
		for other: int in _tries:
			var weight := 1.0 if other == who else ALIKE
			var seen: Array = _tries[other].get(trick, [0.0, 0.0])
			sure += seen[0] * weight
			sum += seen[1] * weight
	return [sure, sum / sure]


func learn(who: int, trick: String, brought: float) -> void:
	var tricks: Dictionary = _tries.get_or_add(who, {})
	var seen: Array = tricks.get_or_add(trick, [0.0, 0.0])
	seen[0] = seen[0] * FORGET + 1.0
	seen[1] = seen[1] * FORGET + brought


## For the dev overlay and the tests: {trick: [tries, worth]} against `who`.
func notes(who: int) -> Dictionary:
	var list := {}
	for trick: String in _tries.get(who, {}):
		list[trick] = [_tries[who][trick][0], worth(who, trick)]
	return list
