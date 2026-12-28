class_name SchoolRooms
extends RefCounted
## What stands in the rooms of the school, drawn by hand (SchoolTheme builds them, turned as the map needs
## them). Entries as in HospitalRooms: [what, x, y, across, down] in cells from the first free one, and:
## - "B" a wall broken through, "O" a hole in the floor (upstairs), "h" a hedge.
## Along the row y = 0 is the outer wall, the corridor lies behind y = 21. A room of one unit is 16 cells
## wide or 17, one of two 34 or 35, one in a corner 22, the hall and the library above it 48 or more (their
## x = 0 is in the corner). Between neighbours there is a way through in the rows 9 to 12: these stay free
## four cells deep at both ends.

const DIM := Color(0.92, 0.7, 0.46)
const RUST := Color(0.95, 0.52, 0.32)
const DULL := Color(0.72, 0.74, 0.62)

const ROOMS := {
	# --- One unit ---
	# Behind the main entrance; upstairs the floor over it is gone ("gap").
	"lobby": {"floor": "school_tiles", "sign": "", "light": DIM, "flats": ["papers", "dead_leaves", "dead_leaves", "wall_crumbs", "rubble_spill", "water_stain"], "plan": [
		["D", 3, 22, 10, 1], ["trophy_case:3", 0, 1], ["trophy_case:1", 15, 1], ["hall_chairs:3", 0, 14], ["big_plant", 14, 19]]},
	"gap": {"floor": "school_boards", "sign": "", "light": RUST, "flats": ["fallen_plaster", "water_stain", "papers"], "plan": [
		["B", 4, 22, 8, 1], ["O", 3, 3, 10, 16]]},
	"storage": {"floor": "school_lino", "sign": "storage", "light": DULL, "flats": ["papers", "water_stain", "grime_1", "broken_glass"], "plan": [
		["D", 6, 22, 4, 1], ["shelf_parts", 1, 0], ["shelf", 6, 0], ["school_desk_tipped", 12, 0], ["cartons", 4, 9], ["P", 6, 9, 3, 1], ["crate_big", 9, 9],
		["archive_boxes", 6, 14], ["board_stand", 8, 14], ["school_lockers:1", 15, 14], ["globe", 0, 17]]},
	"reception": {"floor": "school_lino", "look": "wall_panel", "sign": "reception", "light": DIM, "flats": ["papers", "papers", "fallen_plaster", "blood_stain_2"], "plan": [
		["D", 10, 22, 4, 1], ["P", 3, 22, 3, 1], ["filing", 4, 0], ["filing", 7, 0], ["old_clock", 10, 0], ["reception_desk:2", 5, 7], ["i", 4, 14, 2, 1], ["P", 6, 14, 3, 1], ["i", 9, 14, 3, 1],
		["hall_chairs:2", 0, 5], ["plant", 15, 0], ["low_bookcase:1", 15, 14]]},
	"infirmary": {"floor": "school_wash", "look": "wall_school_tiles", "sign": "infirmary", "light": DULL, "flats": ["blood_stain_3", "drag_marks", "syringes", "broken_glass", "water_stain"], "plan": [
		["D", 4, 22, 4, 1], ["P", 11, 22, 3, 1], ["cot", 0, 0], ["cot", 5, 0], ["cot", 10, 0], ["washbasin", 14, 0], ["i", 4, 9, 1, 1], ["ward_screen", 5, 9], ["P", 9, 9, 3, 1], ["i", 12, 9, 1, 1],
		["medicine_cabinet:2", 0, 21], ["office_desk", 6, 13], ["skeleton", 15, 17]]},
	"music": {"floor": "school_boards", "sign": "music", "light": RUST, "flats": ["papers", "papers", "papers", "chalk_marks", "water_stain"], "plan": [
		["D", 6, 22, 4, 1], ["piano", 1, 0], ["drum_kit", 13, 0], ["music_stand", 7, 4], ["music_stand", 11, 4], ["i", 4, 8, 2, 1], ["P", 6, 8, 3, 1], ["i", 9, 8, 3, 1],
		["hall_chairs", 5, 12], ["hall_chairs", 5, 16], ["music_stand", 0, 17], ["bookshelf:1", 15, 15]]},
	"lockers": {"floor": "school_wash", "look": "wall_school_tiles", "sign": "showers", "light": DULL, "flats": ["puddle_water", "drain", "water_stain", "broken_tiles", "hand_prints"], "plan": [
		["D", 2, 22, 4, 1], ["P", 10, 22, 3, 1], ["school_lockers", 4, 0], ["school_lockers", 9, 0], ["i", 6, 5, 1, 4], ["P", 6, 9, 1, 3], ["i", 6, 12, 1, 5], ["locker_bench:1", 10, 5], ["locker_bench:1", 10, 13],
		["school_lockers:1", 15, 14], ["school_lockers:3", 0, 14]]},
	"reserve": {"floor": "school_boards", "look": "wall_panel", "sign": "library", "light": DIM, "flats": ["papers", "papers", "water_stain", "fallen_plaster"], "plan": [
		["D", 6, 22, 4, 1], ["bookshelf", 4, 0], ["bookshelf", 7, 0], ["library_case", 5, 4], ["P", 11, 4, 3, 1], ["i", 14, 4, 3, 1], ["library_case", 5, 9], ["library_case_down", 5, 14], ["archive_boxes", 14, 0], ["archive_boxes", 0, 19]]},
	# --- Two units: class rooms ---
	"class_a": {"floor": "school_boards", "sign": "class", "light": DIM, "flats": ["chalk_marks", "papers", "papers", "water_stain", "fallen_plaster", "hand_prints"], "plan": [
		["D", 4, 22, 4, 1], ["P", 27, 22, 3, 1], ["blackboard", 8, 0], ["teacher_desk", 9, 4], ["bookshelf:3", 0, 1],
		["school_desk", 5, 9], ["school_desk", 7, 9], ["P", 9, 9, 3, 1], ["school_desk", 12, 9], ["school_desk", 14, 9], ["school_desk", 5, 14], ["school_desk_tipped", 10, 14], ["school_desk", 15, 14],
		["i", 21, 0, 1, 7], ["P", 21, 7, 1, 3], ["i", 21, 10, 1, 7], ["shelf_folders", 24, 0], ["school_desk", 25, 7], ["school_desk_tipped", 25, 9], ["school_desk", 27, 8], ["bookshelf", 30, 0], ["school_lockers:2", 21, 21]]},
	"class_b": {"floor": "school_boards", "sign": "class", "light": RUST, "flats": ["chalk_marks", "papers", "rubble_spill", "wall_crumbs", "water_stain", "claw_marks"], "plan": [
		["D", 4, 22, 4, 1], ["D", 26, 22, 4, 1], ["blackboard", 19, 0], ["teacher_desk", 20, 4], ["O", 6, 7, 6, 5], ["fallen_beam", 5, 1], ["school_desk_tipped", 12, 0],
		["school_desk", 18, 9], ["school_desk", 23, 9], ["school_desk", 28, 9], ["school_desk", 17, 14], ["school_desk", 19, 14], ["P", 21, 14, 3, 1], ["school_desk", 24, 14], ["school_desk", 26, 14],
		["i", 10, 15, 2, 1], ["P", 12, 15, 3, 1], ["i", 15, 15, 2, 1], ["bookshelf:1", 33, 1], ["low_bookcase:2", 14, 21]]},
	"class_c": {"floor": "school_boards", "sign": "class", "light": DIM, "flats": ["chalk_marks", "papers", "dead_leaves", "water_stain", "hand_prints", "blood_stain_3"], "plan": [
		["D", 3, 22, 4, 1], ["P", 28, 22, 3, 1], ["i", 9, 5, 6, 1], ["P", 15, 5, 3, 1], ["i", 18, 5, 8, 1], ["school_lockers", 9, 0], ["school_lockers", 14, 0], ["coat_rack", 24, 0], ["blackboard", 19, 6], ["teacher_desk", 20, 10],
		["school_desk", 9, 10], ["school_desk", 14, 10], ["school_desk", 9, 15], ["school_desk", 11, 15], ["P", 13, 15, 3, 1], ["school_desk", 16, 15], ["school_desk", 18, 15], ["school_desk_tipped", 24, 15], ["globe", 33, 0], ["bookshelf:3", 0, 1]]},
	"class_d": {"floor": "school_boards", "sign": "class", "light": RUST, "flats": ["chalk_marks", "papers", "wall_crumbs", "water_stain", "claw_marks", "blood_splash"], "plan": [
		["P", 4, 22, 3, 1], ["D", 25, 22, 4, 1], ["blackboard", 13, 0], ["teacher_desk:1", 18, 1], ["#", 12, 8, 2, 2], ["P", 14, 9, 3, 1], ["#", 17, 8, 2, 2],
		["school_desk", 5, 4], ["school_desk", 10, 4], ["school_desk", 27, 3], ["school_desk", 5, 14], ["school_desk_tipped", 7, 14], ["school_desk", 12, 14], ["school_desk", 17, 14], ["i", 23, 8, 1, 3], ["P", 23, 11, 1, 3], ["i", 23, 14, 1, 3],
		["school_desk_tipped", 27, 14], ["skeleton", 0, 0], ["shelf_folders:2", 14, 21], ["bookshelf:1", 33, 2]]},
	"lab": {"floor": "school_tiles", "look": "wall_school_tiles", "sign": "lab", "light": Color(0.78, 0.86, 0.5), "flats": ["dried_chemical", "broken_glass", "papers", "broken_tiles", "rubble_spill", "water_stain"], "plan": [
		["D", 3, 22, 4, 1], ["D", 25, 22, 4, 1], ["i", 11, 0, 1, 8], ["P", 11, 8, 1, 3], ["i", 11, 11, 1, 6], ["shelf_bottles", 0, 0], ["shelf_parts", 4, 0], ["crate_big", 5, 5], ["archive_boxes", 5, 7], ["school_desk_tipped", 5, 14],
		["shelf_bottles", 13, 0], ["blackboard", 18, 0], ["skeleton", 25, 0], ["lab_table", 15, 5], ["lab_table", 22, 5], ["O", 15, 10, 6, 5], ["lab_table", 24, 10], ["P", 28, 16, 3, 1], ["i", 31, 16, 4, 1], ["lab_table", 24, 15], ["shelf_bottles:1", 33, 2]]},
	"staff": {"floor": "school_boards", "look": "wall_panel", "sign": "staff", "light": DIM, "flats": ["water_stain", "papers", "papers", "blood_stain_2", "fallen_plaster"], "plan": [
		["D", 4, 22, 4, 1], ["D", 24, 22, 4, 1], ["sofa_rust", 5, 0], ["counter_sink", 11, 0], ["fridge", 13, 0], ["round_table", 6, 8], ["i", 16, 0, 1, 6], ["P", 16, 6, 1, 3], ["i", 16, 9, 1, 7],
		["filing", 20, 0], ["shelf_folders", 24, 0], ["old_clock", 28, 0], ["office_desk", 20, 5], ["office_desk", 26, 5], ["office_desk", 20, 11], ["P", 23, 12, 3, 1], ["office_desk", 26, 11], ["plant", 33, 0], ["bookshelf:3", 0, 1], ["coat_rack:2", 12, 21]]},
	"office": {"floor": "plush_carpet", "look": "wall_panel", "sign": "office", "light": RUST, "flats": ["papers", "papers", "papers", "water_stain", "claw_marks"], "plan": [
		["P", 5, 22, 3, 1], ["D", 26, 22, 4, 1], ["i", 6, 6, 4, 1], ["P", 10, 6, 3, 1], ["i", 13, 6, 9, 1], ["i", 21, 7, 1, 4], ["bookshelf", 6, 0], ["bookshelf", 9, 0], ["filing", 18, 0], ["filing", 21, 0], ["writing_desk", 13, 7],
		["writing_desk", 8, 12], ["chesterfield_chair", 14, 12], ["archive_boxes", 25, 5], ["archive_boxes", 27, 5], ["i", 18, 15, 2, 1], ["P", 20, 15, 3, 1], ["i", 23, 15, 2, 1], ["big_plant", 0, 0], ["globe", 33, 0], ["low_bookcase:2", 12, 21], ["cabinet_fallen", 27, 14]]},
	# --- Corners ---
	"toilets": {"floor": "school_wash", "look": "wall_school_tiles", "sign": "toilets", "light": DULL, "flats": ["puddle_water", "puddle_water", "drain", "broken_tiles", "hand_prints", "water_stain"], "plan": [
		["D", 9, 22, 4, 1], ["toilet", 1, 0], ["i", 3, 0, 1, 4], ["toilet", 5, 0], ["i", 7, 0, 1, 4], ["toilet", 9, 0], ["i", 11, 0, 1, 4], ["i", 5, 11, 4, 1], ["P", 9, 11, 3, 1], ["i", 12, 11, 4, 1], ["basins", 5, 12], ["basins", 12, 12],
		["urinals:2", 0, 21], ["urinals:2", 3, 21], ["linen_cart", 20, 20]]},
	"toilets_up": {"floor": "school_wash", "look": "wall_school_tiles", "sign": "toilets", "light": DULL, "flats": ["puddle_water", "drain", "broken_tiles", "claw_marks", "water_stain"], "plan": [
		["D", 9, 22, 4, 1], ["toilet", 1, 0], ["i", 3, 0, 1, 4], ["toilet", 5, 0], ["i", 7, 0, 1, 4], ["toilet", 9, 0], ["i", 11, 0, 1, 4], ["O", 14, 4, 4, 4], ["i", 5, 13, 4, 1], ["P", 9, 13, 3, 1], ["i", 12, 13, 4, 1], ["basins", 5, 14],
		["urinals:2", 0, 21], ["urinals:2", 3, 21]]},
	# The steps up are at x = 14, those to the basement at their foot (SchoolTheme._corner_flight()).
	"stairs": {"floor": "school_tiles", "sign": "", "light": DIM, "flats": ["papers", "dead_leaves", "water_stain", "fallen_plaster"], "plan": [
		["D", 8, 22, 6, 1], ["i", 14, 12, 2, 1], ["P", 16, 12, 3, 1], ["i", 19, 12, 3, 1], ["school_lockers:2", 17, 21], ["school_desk_tipped", 6, 15], ["school_desk", 4, 15], ["rubble", 0, 20]]},
	"stairs_up": {"floor": "school_tiles", "sign": "", "light": DIM, "flats": ["papers", "wall_crumbs", "water_stain", "fallen_plaster"], "plan": [
		["D", 8, 22, 6, 1], ["i", 14, 12, 2, 1], ["P", 16, 12, 3, 1], ["i", 19, 12, 3, 1], ["school_lockers:2", 17, 21], ["trophy_case", 4, 0], ["school_desk", 4, 5], ["school_desk_tipped", 6, 5], ["rubble_big", 4, 14]]},
	# The ceiling has come down: one walks up on it (SchoolTheme.SLOPE).
	"aula": {"floor": "school_boards", "look": "wall_panel", "sign": "hall", "light": RUST, "flats": ["rubble_spill", "rubble_spill", "rubble_spill", "wall_crumbs", "fallen_plaster", "papers", "papers", "water_stain", "dead_leaves"], "plan": [
		["D", 24, 22, 6, 1], ["D", 38, 22, 4, 1], ["rubble_big", 0, 0], ["rubble_big", 4, 15], ["fallen_beam", 14, 16], ["rubble", 20, 0],
		["hall_chairs", 25, 4], ["hall_chairs", 30, 4], ["hall_chairs", 25, 8], ["hall_chairs", 30, 8], ["i", 25, 13, 1, 1], ["hall_chairs", 26, 13], ["P", 31, 13, 3, 1], ["hall_chairs", 34, 13], ["i", 39, 13, 1, 1],
		["piano", 40, 1], ["lectern", 38, 6], ["trophy_case:2", 33, 21]]},
	"library": {"floor": "school_boards", "look": "wall_panel", "sign": "library", "light": DIM, "flats": ["papers", "papers", "papers", "rubble_spill", "wall_crumbs", "water_stain", "fallen_plaster"], "plan": [
		["D", 24, 22, 6, 1], ["D", 38, 22, 4, 1], ["bookshelf:3", 0, 1], ["bookshelf:3", 0, 4], ["round_table", 2, 14], ["bookshelf", 25, 0], ["bookshelf", 28, 0], ["bookshelf", 31, 0], ["bookshelf", 40, 0],
		["library_case", 25, 4], ["library_case", 34, 4], ["library_case", 25, 9], ["P", 31, 9, 3, 1], ["library_case", 34, 9], ["library_case", 25, 14], ["library_case_down", 34, 14],
		["low_bookcase", 14, 15], ["i", 18, 15, 1, 1], ["P", 19, 15, 3, 1], ["i", 22, 15, 3, 1], ["globe", 47, 0]]},
}

## The court in pieces of 17 cells each way; nothing stands in the outer two rows of a piece.
const COURT := {
	"porch": [["garden_bench", 1, 13], ["garden_bench", 13, 13]],
	"hedges": [["h", 2, 2, 11, 2], ["h", 2, 4, 2, 9], ["garden_bench", 6, 6], ["dead_young", 11, 10]],
	"walls": [["#", 2, 2, 5, 1], ["P", 7, 2, 3, 1], ["#", 10, 2, 5, 1], ["#", 2, 3, 1, 8], ["#", 14, 3, 1, 5], ["rubble", 6, 8], ["garden_bench:2", 9, 13]],
	"fountain": [["dry_fountain", 5, 5]],
	"tower": [["clock_tower", 2, 4], ["P", 10, 7, 3, 1], ["#", 13, 7, 2, 1], ["#", 14, 8, 1, 6]],
	"tree": [["dead_tree", 6, 3], ["garden_bench", 3, 12], ["h", 8, 12, 6, 2]],
	"bikes": [["#", 3, 3, 1, 4], ["P", 3, 7, 1, 3], ["#", 3, 10, 1, 4], ["bike_rack", 7, 3], ["bike_rack", 7, 10], ["bin_green", 13, 13]],
	"beds": [["h", 2, 5, 5, 2], ["h", 10, 5, 5, 2], ["#", 7, 9, 3, 3], ["h", 2, 12, 13, 2]],
}
const COURT_FLATS := ["dead_leaves", "dead_leaves", "dead_leaves", "dead_leaves", "wall_crumbs", "rubble_spill", "puddle_1", "puddle_2", "hopscotch", "papers"]

## Left in the corridors: [what, 0 at a wall, 1 in the middle].
const LEFT := [["school_lockers", 0], ["school_lockers", 0], ["school_lockers", 0], ["school_lockers", 0], ["school_lockers", 0], ["lockers_tipped:1", 0], ["trophy_case", 0], ["school_desk", 0], ["school_desk_tipped", 0],
	["hall_chairs", 0], ["fallen_beam", 0], ["rubble_big", 0], ["rubble", 0], ["bookshelf", 0], ["archive_boxes", 0], ["board_stand", 0], ["cabinet_fallen", 0]]
const LITTER := ["papers", "papers", "papers", "wall_crumbs", "fallen_plaster", "fallen_plaster_2", "water_stain", "water_stain_2", "dead_leaves", "broken_glass", "broken_tiles", "claw_marks", "hand_prints", "grime_2", "grime_3",
	"blood_stain_1", "blood_stain_2", "drag_marks", "rubble_spill", "puddle_water", "dried_water"]

## The preset: the court's size, and what is on each side, [kind, units] from the west and from the north;
## the hall takes the last unit of the north side. Below, then above.
const PRESET := {"court": Vector2i(52, 52), "corners": {"nw": "stairs", "sw": "toilets", "se": "stairs"},
	"sides": [{"north": [["storage", 1], ["lobby", 1]], "west": [["staff", 2], ["office", 2]], "south": [["reception", 1], ["lobby", 1], ["infirmary", 1]], "east": [["class_a", 2], ["class_d", 2]]},
		{"north": [["lab", 2]], "west": [["class_b", 2], ["class_a", 2]], "south": [["music", 1], ["gap", 1], ["lockers", 1]], "east": [["class_c", 2], ["class_d", 2]]}],
	"pieces": ["hedges", "porch", "walls", "bikes", "fountain", "tree", "beds", "porch", "tower"]}
