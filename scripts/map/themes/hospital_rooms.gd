class_name HospitalRooms
extends RefCounted
## What stands in the rooms of the hospital, drawn by hand (HospitalTheme builds them, turned as the map
## needs them). After the plan of the Treatment Theatre.
##
## An entry is [what, x, y, across, down] in cells from the room's first free one (a wall is at -1 and
## behind the last one); a room of one module has 22 each way, one of two 54 x 22 or 22 x 54:
## - "D" an open doorway, "P" a pallet (three cells, with something at both ends), "w" a window to vault (two cells);
## - "i" a thin wall, "#" bricks, "g" glass;
## - anything else is a thing (things.json) with its first cell there, "name:1" turned by a quarter.
## Between two things there are three free cells or more, or none.

## "floor", "look" of the walls, "sign" in the corridor before it, "light", "flats": what lies on the floor.
const ROOMS := {
	# One comes in from the north: seats, plants, where patients sign in.
	"waiting": {"floor": "ward_tiles", "sign": "waiting", "light": Color(0.98, 0.94, 0.8), "flats": ["papers", "papers", "blood_stain_3", "hand_prints", "drag_marks", "fallen_plaster"], "plan": [
		["D", 4, -1, 14, 1], ["D", 9, 22, 4, 1], ["P", -1, 8, 1, 3], ["D", 22, 8, 1, 4],
		["waiting_chairs:2", 3, 5], ["waiting_chairs", 3, 6], ["waiting_chairs:2", 14, 5], ["waiting_chairs", 14, 6], ["reception_desk:2", 8, 10],
		["filing:2", 6, 16], ["filing:2", 9, 16], ["i", 5, 17, 8, 1], ["P", 13, 17, 3, 1], ["i", 16, 17, 6, 1], ["medicine_cabinet:1", 21, 14],
		["vending_machine:3", 0, 12], ["water_cooler:3", 0, 14], ["big_plant", 0, 0], ["big_plant", 20, 0], ["big_plant", 0, 20], ["big_plant", 20, 20]]},
	# Toilets, showers, and where one changes.
	"wash": {"floor": "bathroom", "look": "wall_surgery", "sign": "showers", "light": Color(0.8, 0.95, 0.94), "flats": ["puddle_water", "puddle_water", "drain", "drain", "hand_prints", "broken_tiles", "claw_marks"], "plan": [
		["D", 9, 22, 4, 1], ["D", -1, 9, 1, 4], ["P", 22, 3, 1, 3], ["w", 10, -1, 2, 1],
		["toilet", 1, 0], ["i", 3, 0, 1, 3], ["toilet", 5, 0], ["i", 7, 0, 1, 3], ["basins:2", 0, 21], ["urinals:2", 4, 21],
		["i", 15, 0, 1, 8], ["shower:1", 14, 1], ["shower:1", 14, 4], ["shower:3", 16, 1], ["shower:3", 16, 6],
		["clothes_lockers", 12, 12], ["clothes_lockers:2", 12, 13], ["P", 16, 12, 3, 1], ["i", 19, 12, 3, 1], ["locker_bench", 13, 17],
		["clothes_lockers:1", 21, 16], ["linen_cart", 20, 20], ["i", 4, 14, 5, 1], ["i", 4, 10, 1, 4]]},
	# The theatre: the table under its lamp, a wall of glass for those who watched.
	"surgery": {"floor": "surgery_tiles", "look": "wall_surgery", "sign": "surgery", "light": Color(0.84, 0.95, 1.0), "flats": ["blood_splash", "blood_stain_1", "drag_marks", "syringes", "drain", "broken_glass"], "plan": [
		["D", 9, 22, 4, 1], ["D", -1, 3, 1, 4], ["P", 22, 7, 1, 3], ["w", 22, 17, 1, 2],
		["operating_table", 9, 7], ["instrument_trolley:1", 15, 8], ["iv_stand", 15, 10], ["heart_monitor", 8, 7],
		["medicine_cabinet", 4, 0], ["medicine_cabinet", 7, 0], ["basins", 10, 0], ["light_box", 14, 0], ["specimen_tank", 20, 0],
		["i", 3, 15, 2, 1], ["g", 5, 15, 4, 1], ["i", 9, 15, 2, 1], ["P", 11, 15, 3, 1], ["i", 14, 15, 1, 1], ["i", 15, 15, 2, 1], ["i", 17, 15, 1, 1],
		["gurney", 0, 9], ["gurney:3", 0, 20], ["waiting_chairs:2", 15, 21]]},
	# Somebody tried what should not be tried.
	"lab": {"floor": "lab_tiles", "sign": "lab", "light": Color(0.76, 1.0, 0.72), "flats": ["puddle_chemical", "syringes", "broken_glass", "papers", "cables", "claw_marks", "blood_splash"], "plan": [
		["D", 22, 9, 1, 4], ["D", 9, -1, 4, 1], ["P", 9, 22, 3, 1], ["w", -1, 14, 1, 2],
		["specimen_tank", 0, 0], ["specimen_tank", 2, 0], ["specimen_tank", 4, 0], ["dials", 16, 0], ["tesla_coil", 20, 0],
		["mad_bench", 4, 7], ["mad_bench", 8, 7], ["P", 12, 7, 3, 1], ["specimen_tank", 15, 7], ["electric_chair", 9, 13], ["i", 16, 12, 1, 6],
		["mad_bench:1", 20, 15], ["control_panel:2", 12, 21], ["still_copper", 0, 19], ["shelf_bottles:3", 0, 6]]},
	"xray": {"floor": "surgery_tiles", "look": "wall_surgery", "sign": "xray", "light": Color(0.66, 0.84, 1.0), "flats": ["cables", "papers", "broken_tiles", "blood_stain_2", "hand_prints"], "plan": [
		["D", -1, 9, 1, 4], ["D", 9, 22, 4, 1], ["P", 22, 3, 1, 3], ["w", 14, -1, 2, 1],
		["xray_machine", 3, 3], ["i", 10, 0, 1, 5], ["g", 10, 5, 1, 3], ["i", 10, 8, 1, 1], ["P", 10, 9, 1, 3], ["i", 10, 12, 1, 2],
		["desk_screens:3", 11, 5], ["light_box", 19, 0], ["scanner", 14, 12],
		["i", 0, 14, 4, 1], ["P", 4, 14, 3, 1], ["i", 7, 14, 4, 1], ["hospital_bed:3", 0, 15], ["clothes_lockers:2", 0, 21]]},
	# Where the nurses ate.
	"kitchen": {"floor": "checker", "sign": "", "light": Color(1.0, 0.9, 0.7), "flats": ["papers", "blood_stain_2", "broken_glass", "grime_1", "puddle_water"], "plan": [
		["D", 22, 9, 1, 4], ["D", 9, 22, 4, 1], ["P", 9, -1, 3, 1], ["w", -1, 3, 1, 2],
		["fridge", 14, 0], ["counter_stove", 16, 0], ["counter_sink", 18, 0], ["counter_microwave", 20, 0], ["counter_board:1", 21, 1], ["dining_table_small", 14, 4],
		["i", 4, 12, 6, 1], ["P", 10, 12, 3, 1], ["i", 13, 12, 2, 1], ["sofa_rust", 4, 13], ["tv:2", 2, 21],
		["bookshelf:1", 21, 17], ["cooler:2", 15, 21], ["plant", 21, 0], ["desk_broken", 5, 4]]},
	# Shocks, cold baths, a padded cell.
	"therapy": {"floor": "ward_lino", "sign": "therapy", "light": Color(0.94, 0.96, 0.78), "flats": ["claw_marks", "claw_marks", "hand_prints", "cables", "puddle_water", "drag_marks"], "plan": [
		["D", 9, -1, 4, 1], ["D", -1, 9, 1, 4], ["D", 22, 9, 1, 4], ["P", 9, 22, 3, 1], ["w", -1, 16, 1, 2],
		["electric_chair", 3, 4], ["dials", 2, 0], ["i", 14, 0, 1, 7], ["i", 15, 6, 3, 1], ["P", 18, 6, 3, 1], ["i", 21, 6, 1, 1], ["hospital_bed", 15, 0],
		["bathtub", 4, 14], ["bathtub", 9, 14], ["gurney", 16, 11], ["P", 16, 15, 1, 3], ["instrument_trolley:1", 16, 18], ["medicine_cabinet:2", 19, 21]]},
	"ward": {"floor": "ward_lino", "sign": "ward", "light": Color(0.9, 0.98, 0.9), "flats": ["blood_stain_1", "papers", "drag_marks", "syringes", "claw_marks", "fallen_plaster"], "plan": [
		["D", -1, 9, 1, 4], ["D", 9, -1, 4, 1], ["P", 22, 9, 1, 3], ["w", 10, 22, 2, 1],
		["hospital_bed", 0, 0], ["ward_nightstand", 2, 0], ["ward_screen:1", 6, 0], ["hospital_bed", 7, 0], ["hospital_bed", 13, 0], ["heart_monitor", 15, 0], ["ward_screen:1", 19, 0], ["hospital_bed", 20, 0],
		["hospital_bed:2", 0, 18], ["ward_nightstand", 2, 21], ["hospital_bed:2", 6, 18], ["hospital_bed:2", 14, 18], ["iv_stand", 16, 21], ["ward_screen:1", 19, 18], ["hospital_bed:2", 20, 18],
		["ward_screen", 5, 10], ["P", 9, 10, 3, 1], ["ward_screen", 12, 10]]},
	# 8: beds along both walls, screens between them.
	"long": {"size": Vector2i(1, 2), "floor": "ward_lino", "sign": "ward", "light": Color(0.88, 0.97, 0.9), "flats": ["blood_stain_1", "blood_stain_3", "blood_splash", "drag_marks", "drag_marks", "syringes", "papers", "claw_marks", "hand_prints", "fallen_plaster", "broken_tiles", "broken_glass"], "plan": [
		["D", 22, 25, 1, 4], ["D", 9, -1, 4, 1], ["P", 22, 6, 1, 3], ["P", -1, 13, 1, 3], ["D", -1, 40, 1, 4], ["w", 22, 45, 1, 2], ["D", 9, 54, 4, 1],
		["hospital_bed:3", 0, 0], ["ward_screen", 0, 2], ["hospital_bed:3", 0, 6], ["heart_monitor", 0, 8], ["hospital_bed:3", 0, 19], ["ward_screen", 0, 21], ["hospital_bed:3", 0, 25], ["ward_screen", 0, 27],
		["hospital_bed:3", 0, 31], ["ward_nightstand", 0, 33], ["hospital_bed:3", 0, 47], ["ward_screen", 0, 49], ["gurney:3", 0, 52],
		["hospital_bed:1", 18, 0], ["ward_nightstand", 21, 2], ["hospital_bed:1", 18, 12], ["ward_screen", 18, 14], ["hospital_bed:1", 18, 18], ["iv_stand", 21, 20],
		["hospital_bed:1", 18, 32], ["ward_screen", 18, 34], ["hospital_bed:1", 18, 38], ["heart_monitor", 21, 40], ["hospital_bed:1", 18, 51],
		["cabinet_fallen", 8, 7], ["#", 10, 14, 2, 2], ["P", 10, 16, 1, 3], ["hospital_bed", 10, 19], ["reception_desk", 8, 28], ["P", 10, 31, 1, 3], ["medicine_cabinet:1", 10, 34], ["bed_tipped", 8, 42]]},
	# 6: another ward, its toilets at the end.
	"double": {"size": Vector2i(2, 1), "floor": "ward_lino", "sign": "ward", "light": Color(0.88, 0.97, 0.9), "flats": ["blood_stain_1", "blood_splash", "drag_marks", "syringes", "papers", "papers", "claw_marks", "hand_prints", "fallen_plaster", "puddle_water", "broken_tiles"], "plan": [
		["D", 9, -1, 4, 1], ["D", 25, -1, 4, 1], ["P", 41, -1, 3, 1], ["D", -1, 9, 1, 4], ["D", 54, 9, 1, 4], ["P", 13, 22, 3, 1], ["w", 33, 22, 2, 1], ["D", 44, 22, 4, 1],
		["hospital_bed", 0, 0], ["ward_screen:1", 2, 0], ["hospital_bed", 6, 0], ["hospital_bed", 14, 0], ["ward_screen:1", 16, 0], ["hospital_bed", 20, 0], ["heart_monitor", 22, 0],
		["hospital_bed", 31, 0], ["ward_screen:1", 33, 0], ["hospital_bed:2", 0, 18], ["ward_screen:1", 2, 18], ["hospital_bed:2", 6, 18], ["iv_stand", 8, 21],
		["hospital_bed:2", 18, 18], ["ward_screen:1", 20, 18], ["hospital_bed:2", 24, 18], ["hospital_bed:2", 29, 18],
		["i", 7, 10, 6, 1], ["P", 13, 10, 3, 1], ["gurney:1", 16, 9], ["i", 25, 10, 5, 1], ["P", 30, 10, 3, 1], ["i", 33, 9, 1, 4],
		["i", 38, 0, 1, 7], ["i", 38, 11, 1, 4], ["P", 38, 15, 1, 3], ["i", 38, 18, 1, 4], ["i", 45, 0, 1, 3], ["toilet", 47, 0], ["i", 49, 0, 1, 3], ["toilet", 51, 0],
		["basins:1", 53, 16], ["i", 42, 13, 6, 1], ["i", 42, 8, 1, 5], ["medical_bin", 53, 21]]},
	# The library, soft underfoot.
	"library": {"floor": "plush_carpet", "look": "wall_plush", "sign": "library", "light": Color(1.0, 0.76, 0.48), "sort": "room", "flats": ["rug_persian", "papers", "papers", "blood_stain_2", "claw_marks"], "plan": [
		["D", 9, -1, 4, 1], ["P", -1, 9, 1, 3], ["D", 22, 9, 1, 4], ["w", 10, 22, 2, 1],
		["bookshelf:2", 3, 4], ["bookshelf:2", 6, 4], ["bookshelf", 3, 5], ["bookshelf", 6, 5], ["low_bookcase:2", 13, 4], ["low_bookcase", 13, 5], ["bookshelf", 0, 0], ["bookshelf", 3, 0], ["globe", 8, 0],
		["bookshelf", 16, 0], ["bookshelf", 19, 0], ["round_table", 9, 9], ["low_bookcase:2", 5, 16], ["low_bookcase", 5, 17], ["P", 9, 16, 3, 1], ["bookshelf:2", 12, 16], ["bookshelf:2", 15, 16],
		["bookshelf", 12, 17], ["bookshelf", 15, 17], ["low_bookcase:2", 0, 21], ["big_plant", 20, 20]]},
}

## The big hall in the middle, without a wall of its own (40 cells each way, its corners cut off).
const HALL := {"floor": "surgery_tiles", "look": "wall_ward", "sign": "", "light": Color(0.94, 0.98, 0.92), "flats": ["blood_splash", "blood_stain_3", "drag_marks", "drag_marks", "broken_tiles", "broken_tiles", "papers", "hand_prints", "fallen_plaster", "claw_marks", "broken_glass"], "plan": [
	["torture_chair", 16, 16], ["#", 10, 10, 2, 2], ["#", 28, 10, 2, 2], ["#", 10, 28, 2, 2], ["#", 28, 28, 2, 2],
	["mad_bench", 12, 10], ["P", 16, 10, 3, 1], ["electronics", 19, 10], ["lab_table:2", 24, 28], ["P", 21, 29, 3, 1], ["workbench:2", 17, 29],
	["mad_bench:3", 10, 12], ["P", 10, 16, 1, 3], ["workbench:3", 10, 19], ["electronics:1", 28, 24], ["P", 29, 21, 1, 3], ["lab_table:1", 28, 17],
	["medicine_cabinet", 10, 0], ["big_plant", 27, 0], ["light_box:1", 39, 25], ["instrument_trolley", 33, 7], ["heart_monitor", 38, 7], ["crt_pile", 38, 12], ["bed_tipped:1", 12, 4], ["rubble_big", 3, 12],
	["gurney", 34, 23], ["linen_cart", 24, 35], ["wheelchair_tipped", 12, 34], ["control_panel:3", 0, 23], ["filing:2", 27, 39]]}

## The four rooms round the library, their inner corner cut away: an L, both arms 8 cells wide, drawn as the
## one at the top left (from its outer wall on: 0 is that wall).
const CORNERS := {
	"pharmacy": {"floor": "ward_tiles", "sign": "pharmacy", "light": Color(0.86, 0.98, 0.9), "flats": ["syringes", "broken_glass", "papers", "blood_stain_2"], "plan": [
		["D", 11, 0, 4, 1], ["P", 23, 3, 1, 3], ["D", 3, 23, 4, 1], ["D", 17, 9, 4, 1], ["w", 0, 17, 1, 2],
		["shelf_bottles", 1, 1], ["medicine_cabinet", 5, 1], ["medicine_cabinet", 17, 1], ["shelf_bottles:2", 10, 8], ["fridge:3", 1, 7], ["cabinet_fallen:1", 4, 12], ["medical_bin", 8, 22]]},
	"morgue": {"floor": "surgery_tiles", "look": "wall_surgery", "sign": "morgue", "light": Color(0.7, 0.88, 1.0), "flats": ["blood_stain_1", "drag_marks", "drain", "hand_prints"], "plan": [
		["D", 13, 0, 4, 1], ["P", 23, 3, 1, 3], ["D", 3, 23, 4, 1], ["D", 9, 16, 1, 4],
		["morgue_drawers", 1, 1], ["morgue_drawers", 6, 1], ["gurney:1", 14, 7], ["gurney", 1, 13], ["washbasin:2", 19, 8], ["specimen_tank", 1, 21]]},
	# The porter, and the office of the one who ran it.
	"office": {"floor": "plush_carpet", "look": "wall_plush", "sign": "office", "light": Color(1.0, 0.78, 0.5), "sort": "room", "flats": ["papers", "papers", "rug_persian_small", "blood_stain_2", "hand_prints"], "plan": [
		["D", 12, 0, 4, 1], ["D", 23, 3, 1, 4], ["P", 4, 23, 3, 1], ["D", 9, 13, 1, 4],
		["counter", 17, 1], ["filing", 1, 1], ["filing", 4, 1], ["old_clock", 7, 1], ["writing_desk:3", 1, 13], ["chesterfield_small:2", 11, 7], ["big_plant", 1, 21], ["plant", 22, 8], ["archive_boxes", 7, 21]]},
	"study": {"floor": "plush_carpet", "look": "wall_plush", "sign": "", "light": Color(1.0, 0.7, 0.42), "sort": "room", "flats": ["rug_red", "papers", "claw_marks", "blood_stain_3"], "plan": [
		["D", 12, 0, 4, 1], ["P", 23, 3, 1, 3], ["D", 3, 23, 4, 1], ["D", 16, 9, 4, 1], ["w", 9, 16, 1, 2],
		["bookshelf", 1, 1], ["bookshelf", 4, 1], ["bookshelf", 7, 1], ["gramophone", 17, 1], ["bookshelf", 18, 1], ["piano:2", 10, 7], ["chesterfield_chair:3", 1, 6], ["writing_desk:3", 1, 12], ["globe", 1, 22], ["big_plant", 7, 21]]},
}

## What was left in the corridors: [what, how it lies: across the corridor 0 (at a wall), 1 (in the middle)].
const LEFT := [["hospital_bed:1", 1], ["hospital_bed:1", 0], ["gurney:1", 0], ["gurney:1", 1], ["gurney", 0], ["hospital_bed", 0], ["bed_tipped", 0], ["wheelchair", 1], ["wheelchair_tipped", 0], ["linen_cart", 0],
	["rubble_big", 0], ["rubble", 0], ["clothes_lockers", 0], ["clothes_lockers", 0], ["medicine_cabinet", 0], ["desk_broken", 0], ["cabinet_fallen", 0], ["waiting_chairs", 0], ["waiting_chairs", 0], ["waiting_chairs", 0], ["waiting_chairs", 0], ["filing", 0],
	["instrument_trolley", 0], ["old_mattress:1", 1], ["old_mattress", 0], ["office_desk", 0], ["archive_boxes", 0]]
const LITTER := ["broken_tiles", "broken_tiles_2", "broken_tiles_3", "blood_stain_1", "blood_stain_2", "blood_stain_3", "blood_splash", "blood_splash_2", "drag_marks", "drag_marks", "claw_marks", "claw_marks_2",
	"hand_prints", "hand_prints_2", "fallen_plaster", "fallen_plaster_2", "papers", "papers", "syringes", "broken_glass", "grime_1", "grime_2", "grime_3", "puddle_water", "dried_water"]
