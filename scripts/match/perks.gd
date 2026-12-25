class_name Perks
extends RefCounted
## What a player brings into a match: one ability (a perk) for when it is a mouse, one for
## when it is the cat, and a common or uncommon item for the mouse. Chosen in the lobby
## (LoadoutPicker), kept in the settings, only used in the mode Match.
## There is one perk for every way to play, in the order of the bots' styles
## (MouseBrain.Style, CatBrain.Style): a bot has the one of its style, and no item.
## What a perk does is in Rules (PERK_...) and where that job is done, mostly MatchRules.

enum Perk { NONE, HANDY, TINKERER, NEIGHBOUR, SPRING, CLAWS, PAWS, BULLDOZER, POSSESSIVE }

const LISTS := {
	Rules.Role.MOUSE: [Perk.HANDY, Perk.TINKERER, Perk.NEIGHBOUR, Perk.SPRING],
	Rules.Role.CAT: [Perk.CLAWS, Perk.PAWS, Perk.BULLDOZER, Perk.POSSESSIVE],
}
## perk -> [name, for whom, what it does, icon (assets/ui/icon_..._small.png)]
const ABOUT := {
	Perk.HANDY: ["All-rounder", "for a bit of everything", "You repair, heal, open gates and search chests {handy}% faster.", "perk_handy"],
	Perk.TINKERER: ["Tinkerer", "for generators first", "You repair generators {tinkerer}% faster.", "perk_tinkerer"],
	Perk.NEIGHBOUR: ["Good neighbour", "for helping others", "You heal others {heal}% faster and get them off the hook in half the time.", "perk_neighbour"],
	Perk.SPRING: ["Spring heels", "for being chased", "After a medium or fast vault you run {spring}% faster for {spring_time} seconds. Then it has to rest for {spring_rest} seconds.", "perk_spring"],
	Perk.CLAWS: ["Sharp claws", "for a bit of everything", "You get over a hit or a miss {claws}% sooner.", "perk_claws"],
	Perk.PAWS: ["Heavy paws", "for guarding generators", "A kick takes {kick}% off a generator instead of {plain_kick}%, and it goes on losing twice as fast.", "perk_paws"],
	Perk.BULLDOZER: ["Bulldozer", "for long chases", "You break pallets and climb through windows {bulldozer}% faster.", "perk_bulldozer"],
	Perk.POSSESSIVE: ["Possessive", "for staying near the hook", "Getting a mouse off a hook takes {hook} times as long, and you see where it is being tried.", "perk_possessive"],
}
## What a mouse may bring; anything better has to be found in the match.
const BEST_QUALITY := Rules.Quality.UNCOMMON


static var _icons := {} # (kept: a texture nobody holds is gone before it is drawn)


static func plain() -> Dictionary:
	return {"mouse": Perk.HANDY, "cat": Perk.CLAWS, "item": Rules.Item.NONE, "quality": Rules.Quality.COMMON}


## `loadout` (from a file or another player) with nothing in it that is not allowed.
static func checked(loadout: Dictionary) -> Dictionary:
	var clean := plain()
	for key: String in clean:
		var wanted: Variant = loadout.get(key)
		if wanted is int:
			clean[key] = wanted
	if clean["mouse"] not in LISTS[Rules.Role.MOUSE]:
		clean["mouse"] = plain()["mouse"]
	if clean["cat"] not in LISTS[Rules.Role.CAT]:
		clean["cat"] = plain()["cat"]
	if clean["item"] not in Rules.Item.values():
		clean["item"] = Rules.Item.NONE
	clean["quality"] = clampi(clean["quality"], 0, BEST_QUALITY)
	return clean


static func title(perk: Perk) -> String:
	return ABOUT[perk][0]


static func text(perk: Perk) -> String:
	return (ABOUT[perk][2] as String).format({
		"handy": _more(Rules.PERK_HANDY), "tinkerer": _more(Rules.PERK_TINKERER), "heal": _more(Rules.PERK_NEIGHBOUR_HEAL),
		"spring": _more(Rules.PERK_SPRING_SPEED), "spring_time": roundi(Rules.PERK_SPRING_TIME), "spring_rest": roundi(Rules.PERK_SPRING_REST),
		"claws": roundi((1.0 - Rules.PERK_CLAWS) * 100.0), "kick": roundi(Rules.PERK_PAWS_LOSS * 100.0),
		"plain_kick": roundi(Rules.GENERATOR_KICK_LOSS * 100.0), "bulldozer": roundi((1.0 - Rules.PERK_BULLDOZER) * 100.0),
		"hook": String.num(Rules.PERK_POSSESSIVE)})


static func _more(times: float) -> int:
	return roundi((times - 1.0) * 100.0)


static func icon(perk: Perk) -> Texture2D:
	if not _icons.has(perk):
		_icons[perk] = load("res://assets/ui/icon_%s_small.png" % ABOUT[perk][3])
	return _icons[perk]


## How much faster a mouse with `perk` does a job (MatchRules._interact_use()).
static func job_speed(perk: Perk, job: String) -> float:
	match perk:
		Perk.HANDY:
			return Rules.PERK_HANDY if job in ["repair", "heal", "open gate", "search chest"] else 1.0
		Perk.TINKERER:
			return Rules.PERK_TINKERER if job == "repair" else 1.0
		Perk.NEIGHBOUR:
			return Rules.PERK_NEIGHBOUR_HEAL if job == "heal" else Rules.PERK_NEIGHBOUR_UNHOOK if job == "unhook" else 1.0
	return 1.0
