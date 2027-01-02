class_name BotSkill
extends RefCounted
## How good the bots are. Everything that makes one weaker or stronger is here, so a new
## level is one more row. They all think the same way, only worse: EASY plays a normal game, seldom
## hesitates or bluffs, and spoils many a blow. NORMAL never hesitates, bluffs, and seldom misses. HARD
## plays as well as it can and finds out which tricks work on whom (TrickBook). CHEATER (cats only)
## knows where every mouse is and hits like a person (PlayerCharacter.hits_like_a_person()).

enum Level { EASY, NORMAL, HARD, CHEATER }
const NAMES := ["Easy", "Normal", "Hard", "Cheater"]

## - cunning: how often it takes the chance of a trick (0 to 1);
## - learns: remembers what each trick brought against whom, and goes by that;
## - reaction: seconds it lags behind what the other one does;
## - hesitates: how often it stands a moment before something new;
## - mistimes: how many of a cat's blows come too early or too late;
## - aim_error: how far off a cat swings at most (degrees);
## - slips: how often a mouse vaults or hides at the wrong speed;
## - dodges: how often a mouse steps aside from a lunge at the last moment;
## - fumbles: how many skill checks a mouse misses; great: how many it hits in the middle;
## - helps: how much of what one can do for a teammate it thinks of (MouseHelp);
## - knows_all: sees every mouse, wherever it is.
const TRAITS := {
	Level.EASY: {"cunning": 0.08, "learns": false, "reaction": 0.28, "hesitates": 0.12, "mistimes": 0.4, "aim_error": 14.0,
		"slips": 0.15, "dodges": 0.06, "fumbles": 0.14, "great": 0.14, "helps": 0.3, "knows_all": false},
	Level.NORMAL: {"cunning": 0.45, "learns": false, "reaction": 0.15, "hesitates": 0.0, "mistimes": 0.07, "aim_error": 5.0,
		"slips": 0.03, "dodges": 0.25, "fumbles": 0.06, "great": 0.22, "helps": 0.7, "knows_all": false},
	Level.HARD: {"cunning": 0.9, "learns": true, "reaction": 0.05, "hesitates": 0.0, "mistimes": 0.0, "aim_error": 0.0,
		"slips": 0.0, "dodges": 0.6, "fumbles": 0.01, "great": 0.4, "helps": 1.0, "knows_all": false},
	Level.CHEATER: {"cunning": 0.9, "learns": true, "reaction": 0.03, "hesitates": 0.0, "mistimes": 0.0, "aim_error": 0.0,
		"slips": 0.0, "dodges": 0.6, "fumbles": 0.01, "great": 0.4, "helps": 1.0, "knows_all": true},
}


static func by_name(text: String) -> int:
	return maxi(0, NAMES.map(func(name: String) -> String: return name.to_lower()).find(text.to_lower()))


## The levels `role` can have: mice do not cheat, there are more of them and they hide too well.
static func names_for(role: int) -> Array:
	return NAMES if role == Rules.Role.CAT else NAMES.slice(0, Level.CHEATER)


static func traits(level: int, role: int) -> Dictionary:
	return TRAITS[mini(level, names_for(role).size() - 1)]
