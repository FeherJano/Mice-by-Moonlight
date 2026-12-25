class_name MatchStats
extends RefCounted
## Server: what everyone did in the match, for the score screen. MatchRules (and
## the characters, through PlayerCharacter.did) report deeds by name; each is worth
## points in one category (Rules.SCORES), up to Rules.SCORE_CAP a category.

## character id -> {"id", "name", "role", "perk", "fate", "points": {category: float},
## "deeds": {deed: how many times or how much}, for the player's own statistics (PlayerStats)}
var _entries := {}


## Everyone who was in the match stays in, also after leaving it.
func join(character: PlayerCharacter) -> void:
	var points := {}
	for category: String in Rules.SCORE_CATEGORIES[character.role] if not Network.is_infection() \
			else Rules.SCORE_CATEGORIES[Rules.Role.MOUSE] + Rules.SCORE_CATEGORIES[Rules.Role.CAT]: # (it may be both)
		points[category] = 0.0
	var id := str(character.name).to_int() # (peer_id is only set in the tree)
	_entries[id] = {"id": id, "name": character.display_name,
		"role": character.role, "perk": character.perk, "fate": "Left", "points": points, "deeds": {}}


## `id` did `deed`, `amount` times (or seconds, or shares of a whole job).
func add(id: int, deed: String, amount := 1.0) -> void:
	if not _entries.has(id) or amount <= 0.0:
		return
	var deeds: Dictionary = _entries[id]["deeds"]
	deeds[deed] = deeds.get(deed, 0.0) + amount
	if not Rules.SCORES.has(deed): # (worth nothing, only counted)
		return
	var worth: Array = Rules.SCORES[deed]
	var points: Dictionary = _entries[id]["points"]
	points[worth[0]] = minf(points[worth[0]] + worth[1] * amount, Rules.SCORE_CAP)


## `id` did something for `amount` (seconds) at a stretch: the longest is kept.
func longest(id: int, deed: String, amount: float) -> void:
	if _entries.has(id):
		var deeds: Dictionary = _entries[id]["deeds"]
		deeds[PlayerStats.BEST + deed] = maxf(deeds.get(PlayerStats.BEST + deed, 0.0), amount)


## character id -> its deeds.
func deeds() -> Dictionary:
	var all := {}
	for id: int in _entries:
		all[id] = _entries[id]["deeds"]
	return all


## The table of Infection Tag, the winners first, then by points: {"id", "name", "first" (it
## began as the cat), "caught" (seconds, -1: never), "winner", "mouse", "cat" (the points it
## got as each), "total"}.
func infection_results(infection: Infection, winners: Array) -> Array:
	var table: Array = []
	for entry: Dictionary in _entries.values():
		var row := {"id": entry["id"], "name": entry["name"], "first": entry["id"] in infection.first_cats,
			"caught": infection.caught_at.get(entry["id"], -1.0), "winner": entry["id"] in winners, "deeds": entry["deeds"].duplicate()}
		for side: Array in [["mouse", Rules.Role.MOUSE], ["cat", Rules.Role.CAT]]:
			row[side[0]] = 0
			for category: String in Rules.SCORE_CATEGORIES[side[1]]:
				row[side[0]] += roundi(entry["points"][category])
		row["total"] = row["mouse"] + row["cat"]
		table.append(row)
	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["winner"] if a["winner"] != b["winner"] else a["total"] > b["total"])
	return table


## The score table: the cat first, then the mice, the best first. `present`: the
## characters still there (the others left).
func results(present: Array) -> Array:
	for character: PlayerCharacter in present:
		if _entries.has(character.peer_id):
			_entries[character.peer_id]["fate"] = "" if character.role == Rules.Role.CAT \
				else "Escaped" if character.health == Rules.Health.ESCAPED \
				else "Died" if character.health == Rules.Health.DEAD else "Still in"
	var table: Array = []
	for entry: Dictionary in _entries.values():
		var row := entry.duplicate(true)
		var total := 0
		for category: String in row["points"]:
			row["points"][category] = roundi(row["points"][category])
			total += row["points"][category]
		row["total"] = total
		table.append(row)
	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["role"] > b["role"] if a["role"] != b["role"] else a["total"] > b["total"])
	return table
