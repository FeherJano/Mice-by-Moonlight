class_name Perks
extends RefCounted
## What a player brings into a match: one ability (a perk) for when it is a mouse, one for
## when it is the cat, and a common item for the mouse. Chosen in the lobby
## (LoadoutPicker), kept in the settings, only used in the mode Match. The others of one's
## own side see it there, the other side does not (Network.loadout_seen()).
## There is one perk for every way to play. A bot gets one that no other bot has, and no item.
## What a perk does is in Rules (PERK_...) and where that job is done, mostly MatchRules.

enum Perk { NONE, SELF_CARE, TEAMWORK, KINDRED, SPRINT, CLAWS, PAWS, BULLDOZER, INSIDIOUS }

const LISTS := {
	Rules.Role.MOUSE: [Perk.SELF_CARE, Perk.TEAMWORK, Perk.KINDRED, Perk.SPRINT],
	Rules.Role.CAT: [Perk.CLAWS, Perk.PAWS, Perk.BULLDOZER, Perk.INSIDIOUS],
}
## perk -> [name, for whom, what it does, icon (assets/ui/icon_..._small.png)]
const ABOUT := {
	Perk.SELF_CARE: ["Self-care", "for a bit of everything", "You can heal yourself without a medkit: hold the key for repairing and healing where there is nothing else to use. It takes {self_care} seconds.", "perk_self_care"],
	Perk.TEAMWORK: ["Teamwork", "for generators first", "Several mice at one generator normally get in each other's way: two are only {two_plain} times as fast as one. With you there two are {two} times as fast, three {three} times.", "perk_teamwork"],
	Perk.KINDRED: ["Kindred", "for helping others", "While a mouse is on a hook, you see all the other mice through walls, and everyone sees the cat when it is near the hook. If you are the one on the hook, all mice see each other.", "perk_kindred"],
	Perk.SPRINT: ["Sprint burst", "for being chased", "When you start to run, you are {sprint}% faster for {sprint_time} seconds: faster than the cat. Then it needs {sprint_rest} seconds to get ready again, and they only pass while you are not running.", "perk_sprint"],
	Perk.CLAWS: ["Sharp claws", "for a bit of everything", "You get over a hit or a miss {claws}% sooner.", "perk_claws"],
	Perk.PAWS: ["Heavy paws", "for guarding generators", "A kick takes {kick}% off a generator instead of {plain_kick}%, and it goes on losing twice as fast.", "perk_paws"],
	Perk.BULLDOZER: ["Bulldozer", "for long chases", "You break pallets and climb through windows {bulldozer}% faster.", "perk_bulldozer"],
	Perk.INSIDIOUS: ["Insidious", "for lying in wait", "When you have stood still for {insidious} seconds, you give no sign of yourself: no heartbeat, no red light, and nobody sees you through walls. It ends as soon as you move.", "perk_insidious"],
}
## What the items are for, in the lobby.
const ITEMS := {
	Rules.Item.NONE: "Start with empty hands and take what you find.",
	Rules.Item.MEDKIT: "Heal yourself, standing still. Good for one whole heal.",
	Rules.Item.TOOLBOX: "Repair faster for a while.",
	Rules.Item.MAP: "Shows generators, chests and exits around you for a few seconds.",
	Rules.Item.TOY: "Runs off and leaves tracks like yours, to lead the cat astray.",
	Rules.Item.BINOCULARS: "See much farther, but only in a narrow strip, while you look through them.",
	Rules.Item.FLASHLIGHT: "Blind the cat with it if you hit its eyes.",
}

static var _icons := {} # (kept: a texture nobody holds is gone before it is drawn)


static func of_a_bot(players: Dictionary) -> Dictionary:
	var perks := {}
	for role: int in LISTS:
		var key := "cat" if role == Rules.Role.CAT else "mouse"
		var taken: Array = players.values().filter(func(entry: Dictionary) -> bool: return entry["bot"]).map(func(entry: Dictionary) -> int: return entry["loadout"].get(key, Perk.NONE))
		var free: Array = LISTS[role].filter(func(perk: int) -> bool: return perk not in taken)
		perks[key] = (free if not free.is_empty() else LISTS[role]).pick_random()
	return {"mouse": perks["mouse"], "cat": perks["cat"], "item": Rules.Item.NONE}


static func plain() -> Dictionary:
	return {"mouse": Perk.SELF_CARE, "cat": Perk.CLAWS, "item": Rules.Item.NONE}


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
	return clean


static func title(perk: Perk) -> String:
	return ABOUT[perk][0]


static func text(perk: Perk) -> String:
	return (ABOUT[perk][2] as String).format({
		"self_care": roundi(Rules.HEAL_TIME / Rules.PERK_SELF_CARE), "two_plain": String.num(Rules.REPAIR_TOGETHER[1] * 2.0),
		"two": String.num(2.0 * (1.0 + Rules.PERK_TEAMWORK)), "three": String.num(3.0 * (1.0 + Rules.PERK_TEAMWORK * 2.0)),
		"sprint": roundi((Rules.PERK_SPRINT_SPEED - 1.0) * 100.0), "sprint_time": roundi(Rules.PERK_SPRINT_TIME), "sprint_rest": roundi(Rules.PERK_SPRINT_REST),
		"claws": roundi((1.0 - Rules.PERK_CLAWS) * 100.0), "kick": roundi(Rules.PERK_PAWS_LOSS * 100.0),
		"plain_kick": roundi(Rules.GENERATOR_KICK_LOSS * 100.0), "bulldozer": roundi((1.0 - Rules.PERK_BULLDOZER) * 100.0),
		"insidious": roundi(Rules.PERK_INSIDIOUS_AFTER)})


static func icon(perk: Perk) -> Texture2D:
	if not _icons.has(perk):
		_icons[perk] = load("res://assets/ui/icon_%s_small.png" % ABOUT[perk][3])
	return _icons[perk]
