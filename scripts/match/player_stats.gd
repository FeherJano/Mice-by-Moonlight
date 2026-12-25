class_name PlayerStats
extends RefCounted
## What this player has done in all matches so far, just for fun (StatsPage). Every peer keeps
## its own, in user://stats.cfg, from the row the server sends at the end of a match
## (MatchStats). Only matches played to their end count, and none with cheats, no dev
## tests and no tutorial.

## Where a match is counted. In Infection Tag one is both mouse and cat.
const SECTIONS := {"mouse": "As a mouse", "cat": "As the cat", "infection": "Infection Tag", "chase": "Chase"}
const BEST := "best " ## A number whose name begins like this is the largest one, not the sum.

static var path := "user://stats.cfg"


## Whether the match that is on counts. (Tests without a window only if they bring their own file.)
static func counts() -> bool:
	return not Network.test_mode and not Network.tutorial and not (Network.setup["sandbox"] and Network.setup["cheats"]) \
		and (DisplayServer.get_name() != "headless" or path != "user://stats.cfg")


## Adds one match: name -> number.
static func record(section: String, facts: Dictionary) -> void:
	var file := ConfigFile.new()
	file.load(path)
	for fact: String in facts:
		var amount := float(facts[fact])
		var before := float(file.get_value(section, fact, 0.0))
		file.set_value(section, fact, maxf(before, amount) if fact.begins_with(BEST) else before + amount)
	file.set_value(section, "matches", int(file.get_value(section, "matches", 0)) + 1)
	file.save(path)


## section -> {name: number}, only those with a match in them.
static func all() -> Dictionary:
	var file := ConfigFile.new()
	file.load(path)
	var found := {}
	for section: String in SECTIONS:
		if file.has_section(section):
			found[section] = {}
			for fact in file.get_section_keys(section):
				found[section][fact] = float(file.get_value(section, fact))
	return found


static func start_over() -> void:
	ConfigFile.new().save(path)


## The end of a usual match for the one with `row` in the table (MatchStats.results()).
static func after_match(winner: int, seconds: float, row: Dictionary) -> void:
	var facts: Dictionary = row["deeds"].duplicate()
	facts["seconds"] = seconds
	facts["best score"] = row["total"]
	facts["won"] = float(winner == row["role"])
	facts["died"] = float(row["fate"] == "Died")
	if row["role"] == Rules.Role.CAT:
		facts["best kills"] = facts.get("kill", 0.0)
	if row.get("perk", Perks.Perk.NONE) != Perks.Perk.NONE:
		facts["with " + Perks.title(row["perk"])] = 1.0
	record("cat" if row["role"] == Rules.Role.CAT else "mouse", facts)


static func after_infection(seconds: float, row: Dictionary) -> void:
	var facts: Dictionary = row["deeds"].duplicate()
	facts["seconds"] = seconds
	facts["best score"] = row["total"]
	facts["won"] = float(row["winner"])
	facts["best catches"] = facts.get("infect", 0.0)
	facts["best held out"] = facts.get("hold out", 0.0)
	record("infection", facts)


static func after_chase(role: int, seconds: float, deeds: Dictionary) -> void:
	var facts := deeds.duplicate()
	facts["seconds"] = seconds
	facts["as the mouse" if role == Rules.Role.MOUSE else "as the cat"] = 1.0
	if role == Rules.Role.MOUSE:
		facts["best held out"] = seconds
	record("chase", facts)
