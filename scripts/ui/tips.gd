class_name Tips
extends RefCounted
## The short explanations that show when the pointer rests on something in the menus.

const WIDTH := 62 ## Letters in a line, at most (a tooltip does not break its lines by itself).

const MODES := {
	MatchSetup.Mode.MATCH: "One cat against four mice. The mice repair generators, open an exit gate and escape; the cat hangs them on hooks, three times each.",
	MatchSetup.Mode.CHASE: "One cat, one mouse, a small map, nothing to repair. It ends when the mouse goes down: what counts is how long that takes.",
	MatchSetup.Mode.INFECTION: "One cat begins, all others are mice. A mouse that is hooked becomes a cat and hunts, too. Every catch adds time, each less than the last. Whoever is still a mouse when the time is up wins, or else the last one caught.",
}
const LEVELS := {
	BotSkill.Level.EASY: "Easy: only runs after what it sees or away from it, notices late, and as the cat often swings wide.",
	BotSkill.Level.NORMAL: "Normal: thinks ahead and bluffs now and then, but reacts a little late.",
	BotSkill.Level.HARD: "Hard: thinks ahead, cuts off the way, bluffs often, reacts almost at once and aims well.",
}
const CAT_STYLES := {
	CatBrain.Style.BALANCED: "Balanced: a bit of everything. Leaves the hook, and gives up a chase that takes too long.",
	CatBrain.Style.PATROLLER: "Patroller: guards the generators that are nearly done and gives up chases early to get back to them.",
	CatBrain.Style.HUNTER: "Hunter: always on the move, chases hard and long, and does not care much about pallets.",
	CatBrain.Style.CAMPER: "Camper: stays near a hooked mouse to catch whoever comes to save it.",
}
const MOUSE_STYLES := {
	MouseBrain.Style.BALANCED: "Balanced: a bit of everything.",
	MouseBrain.Style.OBJECTIVE: "Objective: repairs before all else, and seldom goes to help the others.",
	MouseBrain.Style.ALTRUIST: "Altruist: saves and heals the others first.",
	MouseBrain.Style.CHASER: "Chaser: draws the cat away and makes it run round pallets and windows.",
}
## Of the options "outdoor_style" and "indoor_style" of the lobby, by their names (MatchSetup.OPTIONS).
const STYLES := {
	"Any": "One of them, by chance.",
	"Suburb": "Streets with cars and lamps, furnished family houses, gardens, sheds and playgrounds.",
	"Forest": "Oaks, pines, birches and willows, thickets, a log yard, camps of tents and cabins, and often a lake with a jetty.",
	"Snowy village": "Log cabins, igloos, a snow fort and frozen ponds. It keeps snowing.",
	"Farm": "Fields of wheat, maize and sunflowers to hide in, bales, machines, and by the muddy road a farmhouse with an upper floor, a barn and a stable.",
	"Warehouse": "Two floors of shady business and no yard: a cold store, a butchery, a drug lab, chemicals and packing lines around an open middle. Some of the big doors only roll up once their generator runs.",
	"Hospital": "Long abandoned: wards with torn screens, a theatre, showers, a morgue and rooms where somebody went too far. Beds and stretchers block the wide corridors. Both gates are in tiny yards behind the main entrances.",
	"Laboratory": "A secret laboratory deep under the ground: rooms with cut corners between wide corridors, server racks, tanks, cages. Metal stairs lead up to the rooms for questioning and to a gallery over the rift; from their edges one can drop. The half towards the rift is burnt and dark.",
	"School": "Two ruined floors around a court under the open sky: classrooms, a lab, a library. In the hall the ceiling came down and one can walk up on it. Upstairs the floor has holes, and so has the wall to the court: walk out and you drop into it.",
	"Prison": "Rows of barred cells, showers, a canteen and an exercise yard.",
}
const MAPS := {
	"Mouser's Dwelling": "A dark forest. Always the same places: the hunter's house, a log shack with the basement under it, a row of cabins, a log yard, and a camp with tents by a lake with a jetty. Trails join them; open glades lie between the woods.",
	"Pawdonfield": "A crossroads in the suburbs. Always the same places: family houses with gardens along the streets, some with an upper floor, one with the basement, a brick shack, and a park with a playground at the corner.",
	"Coldwhisker Farm": "A big farm. Always the same places: the big white farmhouse in the middle, its door to the south and holes in its upper floor; barns, a stable, pens and silos among the fields of wheat, maize and sunflowers all around. The shack with the basement stands in a corner.",
	"Gideon Mouse Plant": "A shady warehouse on two floors, all indoors. Always the same places: big halls in the middle of both floors, blocks with their own trade around them, garages at the exit gates. A third of the big doors is shut until the generator that feeds them runs. Holes in the upper floor lead down.",
	"Purry's Memorial Institute": "An abandoned hospital on one floor. Always the same places: a big hall with an electric chair in the middle, wards, a theatre and a laboratory around it, and the library with the offices at the bottom. The gates are in tiny yards behind the two waiting rooms, at the top right and the bottom left.",
	"Mousewich Elementary School": "An abandoned school on two floors around a court with a clock tower. Always the same places: the hall with its fallen ceiling, which leads up into the library, a staircase in each of the other corners, and the basement below the one by the staff room. The gates are at the top and the bottom, behind the main entrances. Upstairs the wall to the court is broken in places: one can drop down.",
	"Pawkins National Laboratory": "A secret laboratory under the ground. Always the same places: three rows of laboratories, the big tank in the middle with the basement beside it, two metal stairs at the top that lead to the rooms for questioning, and at the bottom the hall of the rift with a gallery above it. The gates are in the walls at the left and the right. One can drop from the edges of the upper floor.",
	"Lumber Camp": "A small chase map in the forest: a shack, a hut, logs and fences to run around.",
	"Back Yards": "A small chase map in the suburbs: fences, laundry and a log yard to run around.",
	"Random": "A new map every time. Under \"Advanced settings\" you can set how it should be.",
}
const ONLINE_CODE := "Copies a code to send to your friends. With it they can join from anywhere: Play, Join Lobby, paste it. Whoever has the code can join, and players who join see each other's internet address, as in most games without a server of their own. The game may ask the host's router to open a port for it."
const NO_ONLINE_CODE := "The server that brings players together can't be reached. The game tries again by itself. Players on the same network can still join with the short code."
const LAN_CODE := "For players on the same network (the same router or Wi-Fi)."
const FIRST_CAT := "Who begins as the cat. Random: anyone, bots too, picked when the match starts."
const GRANT := "Let this player begin as the cat"


static func broken(text: String) -> String:
	var lines: Array[String] = [""]
	for word in text.split(" "):
		if lines[-1] != "" and lines[-1].length() + word.length() >= WIDTH:
			lines.append("")
		lines[-1] += ("" if lines[-1] == "" else " ") + word
	return "\n".join(lines)


## The items of `option` get their texts, and the button that of the chosen one (after `intro`).
static func explain(option: OptionButton, texts: Array, intro := "") -> void:
	for index in mini(option.item_count, texts.size()):
		option.set_item_tooltip(index, broken(texts[index]))
	var chosen: String = texts[option.selected] if option.selected >= 0 and option.selected < texts.size() else ""
	option.tooltip_text = broken(intro) + ("\n" if intro != "" and chosen != "" else "") + broken(chosen)
