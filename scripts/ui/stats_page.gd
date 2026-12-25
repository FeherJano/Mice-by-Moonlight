class_name StatsPage
extends BookWindow
## The statistics of this player (PlayerStats). Nothing opens it for now (taken off the main
## menu on 25 December 2026, perhaps for later); they are counted all the same.

## What is shown of a section: [label, name of the number, how]. How: "" a count, "time",
## "way" (cells, of which 2.5 are a meter), "half" a share of whole jobs with one decimal.
const ROWS := {
	"mouse": [["Won", "won", ""], ["Got away", "escape", ""], ["Died", "died", ""], ["Best score", "best score", ""], [],
		["Generators' worth of repairs", "repair", "half"], ["Gates opened", "open gate", "half"], ["Chests searched", "chest", ""],
		["Mice healed", "heal", "half"], ["Saved from a hook", "unhook", ""], [],
		["Chased for", "evade", "time"], ["Longest chase", "best chase", "time"], ["Windows and pallets climbed", "vault", ""],
		["Pallets thrown", "pallet", ""], ["Cat hit with a pallet", "stun", ""], ["Cat blinded", "blind", ""], [],
		["Hits taken", "was hit", ""], ["Times on a hook", "was hooked", ""], ["Wiggled free", "wiggle free", ""], ["Off the hook alone", "free itself", ""]],
	"cat": [["Won", "won", ""], ["Best score", "best score", ""], ["Most kills in a match", "best kills", ""], [],
		["Hits", "hit", ""], ["Mice brought down", "down", ""], ["Mice hooked", "hook", ""], ["Mice killed", "kill", ""], ["Found in a locker", "locker grab", ""], [],
		["Spent chasing", "chase", "time"], ["Longest chase", "best chase", "time"], ["Windows climbed", "vault", ""],
		["Pallets broken", "break pallet", ""], ["Generators kicked", "kick", ""]],
	"infection": [["Won", "won", ""], ["Best score", "best score", ""], ["Longest as a mouse", "best held out", "time"], [],
		["Mice turned into cats", "infect", ""], ["Most in one match", "best catches", ""], ["Hits", "hit", ""],
		["Windows and pallets climbed", "vault", ""], ["Hits taken", "was hit", ""]],
	"chase": [["As the mouse", "as the mouse", ""], ["As the cat", "as the cat", ""], ["Longest as the mouse", "best held out", "time"], [],
		["Windows and pallets climbed", "vault", ""], ["Pallets thrown", "pallet", ""], ["Pallets broken", "break pallet", ""], ["Hits", "hit", ""]],
}


const CELLS := 2.5 ## In a meter (a mouse runs 10 cells a second, a survivor of DBD 4 meters).


func _title() -> String:
	return "Statistics"


func _ready() -> void:
	super()
	var again := Button.new()
	again.text = "Start over"
	again.tooltip_text = Tips.broken("Sets everything on these pages back to zero. This can't be undone.")
	again.disabled = PlayerStats.all().is_empty()
	var sure := ConfirmationDialog.new()
	sure.dialog_text = "Forget all statistics? This can't be undone."
	sure.ok_button_text = "Forget them"
	sure.confirmed.connect(func() -> void:
		PlayerStats.start_over()
		again.disabled = true
		_fill())
	add_child(sure)
	again.pressed.connect(func() -> void: sure.popup_centered())
	_buttons.add_child(again)


func _pages() -> Dictionary:
	var all := PlayerStats.all()
	if all.is_empty():
		return {"All in all": "Nothing here yet. Play a match to its end, alone against bots or with others, and it will be counted here.\n\nMatches with cheats and the tutorial are not."}
	var pages := {"All in all": _overall(all)}
	for section: String in all:
		pages[PlayerStats.SECTIONS[section]] = _table(ROWS[section], all[section])
	return pages


static func _overall(all: Dictionary) -> String:
	var sums := {}
	for facts: Dictionary in all.values():
		for fact: String in facts:
			sums[fact] = maxf(sums.get(fact, 0.0), facts[fact]) if fact.begins_with(PlayerStats.BEST) else sums.get(fact, 0.0) + facts[fact]
	var text := _table([["Matches", "matches", ""], ["Time played", "seconds", "time"], ["Way covered", "way", "way"], ["Longest chase", "best chase", "time"],
		["Windows and pallets climbed", "vault", ""], ["Best score", "best score", ""]], sums, false)
	var favourite := ""
	for fact: String in sums:
		if fact.begins_with("with ") and (favourite == "" or sums[fact] > sums[favourite]):
			favourite = fact
	if favourite != "":
		text += "\n\nYour favourite perk: [b]%s[/b] (%d of your matches)." % [favourite.trim_prefix("with "), sums[favourite]]
	var laps: float = sums.get("way", 0.0) / CELLS / 400.0
	if laps >= 1.0:
		text += "\n\nThat way is %d laps of a running track. On very small paws." % roundi(laps)
	return text


## The rows with their numbers, and how many matches they come from; an empty row leaves a gap.
static func _table(rows: Array, facts: Dictionary, with_matches := true) -> String:
	var text := "[table=2]"
	for row: Array in ([["Matches", "matches", ""], ["Time played", "seconds", "time"], ["Way covered", "way", "way"]] if with_matches else []) + rows:
		if row.is_empty():
			text += "[cell] [/cell][cell] [/cell]"
			continue
		text += "[cell padding=0,1,40,1]%s[/cell][cell][b]%s[/b][/cell]" % [row[0], _number(facts.get(row[1], 0.0), row[2])]
	return text + "[/table]"


static func _number(amount: float, how: String) -> String:
	match how:
		"time":
			var seconds := roundi(amount)
			return "%d h %d min" % [seconds / 3600, seconds / 60 % 60] if seconds >= 3600 else "%d min %d s" % [seconds / 60, seconds % 60] if seconds >= 60 else "%d s" % seconds
		"way":
			var meters := amount / CELLS
			return "%.1f km" % (meters / 1000.0) if meters >= 1000.0 else "%d m" % roundi(meters)
		"half":
			return String.num(amount, 1)
	return str(roundi(amount))
