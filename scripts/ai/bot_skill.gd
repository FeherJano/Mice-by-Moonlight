class_name BotSkill
extends RefCounted
## How good the bots are. Everything that makes one weaker or stronger is here, so a new
## level is one more row. HARD thinks ahead (ChaseReader) and bluffs whenever it may pay.
## NORMAL does it half the time and reacts later. EASY only runs after what it sees (or
## away from it), is slow to notice and often swings wide.

enum Level { EASY, NORMAL, HARD }
const NAMES := ["Easy", "Normal", "Hard"]

## - thinks_ahead: works out who gets where first, cuts corners off, doubles back;
## - cunning: how often it tries a bluff when there is room for one (0 to 1);
## - reaction: seconds it lags behind what the other one does;
## - aim_error: how far off the cat swings at most (degrees).
const TRAITS := {
	Level.EASY: {"thinks_ahead": false, "cunning": 0.0, "reaction": 0.4, "aim_error": 35.0},
	Level.NORMAL: {"thinks_ahead": true, "cunning": 0.4, "reaction": 0.2, "aim_error": 15.0},
	Level.HARD: {"thinks_ahead": true, "cunning": 0.85, "reaction": 0.08, "aim_error": 0.0},
}


static func by_name(text: String) -> int:
	return maxi(0, NAMES.map(func(name: String) -> String: return name.to_lower()).find(text.to_lower()))
