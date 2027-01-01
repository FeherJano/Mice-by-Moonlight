class_name LaboratoryRooms
extends RefCounted
## What stands in the rooms of the laboratory under the ground, drawn by hand (LaboratoryTheme builds them,
## turned and mirrored as the map needs them). Entries as in HospitalRooms: [what, x, y, across, down] in
## cells from the first free one. A laboratory has 22 cells each way, a long one 22 x 54; their corners are
## cut off: nothing stands in the first seven cells (across and down together) from a corner. Each wall
## has a way through, kept free four cells deep.

const COLD := Color(0.68, 0.9, 0.94)
const GREEN := Color(0.66, 0.96, 0.82)
const DEAD := Color(0.5, 0.62, 0.86)
const AMBER := Color(1.0, 0.8, 0.5)

const ROOMS := {
	# --- One module ---
	"chemistry": {"floor": "lab_white", "sign": "lab", "light": GREEN, "flats": ["puddle_chemical", "broken_glass", "papers", "scorch"], "plan": [
		["D", 5, -1, 4, 1], ["D", 22, 9, 1, 4], ["P", 9, 22, 3, 1], ["D", -1, 9, 1, 4], ["shelf_bottles", 10, 0],
		["lab_table", 6, 6], ["P", 10, 6, 3, 1], ["lab_table", 13, 6], ["lab_table", 6, 13], ["fume_hood", 10, 13], ["lab_barrel", 14, 13]]},
	"servers": {"floor": "lab_blue", "sign": "servers", "light": COLD, "flats": ["cables", "cables", "papers", "scorch"], "plan": [
		["D", 9, -1, 4, 1], ["D", -1, 9, 1, 4], ["P", 22, 9, 1, 3], ["D", 9, 22, 4, 1],
		["server_bank", 5, 5], ["P", 9, 5, 3, 1], ["server_bank", 12, 5], ["server_bank", 7, 10], ["server_bank", 11, 10], ["server_bank", 5, 15], ["P", 9, 15, 3, 1], ["server_bank", 12, 15]]},
	"medical": {"floor": "lab_white", "sign": "medical", "light": GREEN, "flats": ["blood_stain_2", "syringes", "papers", "drag_marks"], "plan": [
		["P", 9, -1, 3, 1], ["D", 9, 22, 4, 1], ["D", -1, 9, 1, 4], ["D", 22, 9, 1, 4], ["medicine_cabinet", 13, 0],
		["scanner", 8, 7], ["P", 13, 9, 3, 1], ["eeg:1", 16, 9], ["eeg:1", 16, 11], ["gurney", 4, 4], ["gurney", 15, 14]]},
	"animals": {"floor": "lab_white", "sign": "biology", "light": AMBER, "flats": ["papers", "claw_marks", "blood_stain_3", "broken_glass"], "plan": [
		["D", 9, -1, 4, 1], ["D", -1, 9, 1, 4], ["P", 22, 9, 1, 3], ["D", 9, 22, 4, 1],
		["maze_table", 9, 9], ["P", 6, 10, 3, 1], ["mouse_cages:1", 5, 9], ["P", 13, 10, 3, 1], ["mouse_cages:1", 16, 9], ["mouse_cages", 9, 5], ["mouse_cages", 9, 16]]},
	"offices": {"floor": "carpet_blue", "sign": "office", "light": AMBER, "flats": ["papers", "papers", "papers", "hand_prints"], "plan": [
		["D", -1, 6, 1, 4], ["D", 22, 6, 1, 4], ["D", 9, 22, 4, 1], ["whiteboard", 8, 0],
		["i", 10, 6, 1, 3], ["P", 10, 9, 1, 3], ["i", 10, 12, 1, 3], ["office_desk", 7, 6], ["office_desk", 7, 13], ["office_desk:2", 11, 6], ["office_desk:2", 11, 13]]},
	"hazard": {"floor": "lab_concrete", "sign": "no_entry", "light": COLD, "flats": ["puddle_chemical", "scorch", "oil_stain_1"], "plan": [
		["D", 9, -1, 4, 1], ["D", -1, 9, 1, 4], ["P", 22, 9, 1, 3], ["D", 9, 22, 4, 1],
		["lab_barrels", 6, 6], ["P", 9, 6, 3, 1], ["lab_barrels", 12, 6], ["cooling_crate", 6, 11], ["cooling_crate", 8, 11], ["P", 10, 11, 3, 1], ["cooling_crate", 13, 11], ["lab_barrels", 8, 16], ["lab_barrel", 11, 16]]},
	# --- Two modules ---
	"computers": {"floor": "lab_blue", "sign": "servers", "light": COLD, "flats": ["cables", "cables", "cables", "papers", "papers", "scorch", "blood_stain_1"], "plan": [
		["D", 9, -1, 4, 1], ["D", 9, 54, 4, 1], ["D", -1, 10, 1, 4], ["P", -1, 38, 1, 3], ["P", 22, 10, 1, 3], ["D", 22, 38, 1, 4],
		["mainframe", 5, 6], ["P", 10, 6, 3, 1], ["mainframe", 13, 6], ["desk_screens", 7, 13], ["desk_screens", 11, 13], ["desk_screens:2", 7, 15], ["desk_screens:2", 11, 15],
		["i", 0, 22, 6, 1], ["P", 6, 22, 3, 1], ["i", 9, 22, 5, 1], ["i", 18, 22, 4, 1],
		["server_bank", 5, 28], ["server_bank", 9, 28], ["server_bank", 5, 33], ["P", 9, 33, 3, 1], ["server_bank", 12, 33], ["console_long", 7, 40], ["crt_pile", 13, 40], ["mainframe", 8, 46]]},
	"biology": {"floor": "lab_white", "sign": "biology", "light": GREEN, "flats": ["puddle_chemical", "puddle_water", "broken_glass", "broken_glass", "blood_splash", "drag_marks", "scorch"], "plan": [
		["D", 9, -1, 4, 1], ["D", 9, 54, 4, 1], ["D", -1, 11, 1, 4], ["D", -1, 38, 1, 4], ["P", 22, 11, 1, 3], ["D", 22, 38, 1, 4],
		["specimen_tank", 5, 7], ["P", 7, 7, 3, 1], ["specimen_tank", 10, 7], ["specimen_tank", 15, 7], ["lab_table", 7, 13], ["lab_table", 11, 13],
		["i", 0, 21, 4, 1], ["i", 8, 21, 5, 1], ["P", 13, 21, 3, 1], ["i", 16, 21, 6, 1], ["specimen_tank", 7, 27], ["specimen_tank", 9, 27], ["specimen_tank", 11, 27], ["specimen_tank", 13, 27],
		["fume_hood", 5, 33], ["P", 9, 33, 3, 1], ["fume_hood", 12, 33], ["mouse_cages", 9, 40], ["lab_table", 7, 46], ["electronics", 11, 46]]},
	"physics": {"floor": "lab_concrete", "sign": "lab", "light": COLD, "flats": ["cables", "cables", "scorch", "scorch", "papers", "blood_stain_3"], "plan": [
		["D", 9, -1, 4, 1], ["D", 9, 54, 4, 1], ["P", -1, 11, 1, 3], ["D", -1, 38, 1, 4], ["D", 22, 11, 1, 4], ["P", 22, 38, 1, 3],
		["tesla_coil", 5, 7], ["P", 7, 7, 3, 1], ["electronics", 10, 7], ["tesla_coil", 14, 7], ["console_long:2", 8, 13],
		["i", 0, 21, 5, 1], ["P", 5, 21, 3, 1], ["i", 8, 21, 5, 1], ["i", 17, 21, 5, 1], ["server_bank", 5, 27], ["P", 9, 27, 3, 1], ["mainframe", 12, 27],
		["cable_drum", 6, 33], ["cable_drum", 8, 33], ["lab_barrels", 13, 33], ["electronics", 6, 40], ["electronics", 10, 40], ["cooling_crate", 7, 46], ["P", 9, 46, 3, 1], ["cooling_crate", 12, 46]]},
	# The tank somebody small floated in, and listened.
	"isolation_tank": {"floor": "lab_white", "sign": "no_entry", "light": COLD, "flats": ["puddle_water", "puddle_water", "cables", "cables", "papers", "scorch", "hand_prints"], "plan": [
		["D", 9, -1, 4, 1], ["D", 9, 54, 4, 1], ["D", -1, 10, 1, 4], ["D", -1, 40, 1, 4], ["P", 22, 10, 1, 3], ["D", 22, 40, 1, 4], ["w", -1, 26, 1, 2],
		["mainframe", 5, 6], ["P", 10, 6, 3, 1], ["mainframe", 13, 6], ["electronics", 9, 12], ["console_long", 8, 18], ["iso_tank", 8, 23], ["P", 14, 25, 3, 1], ["i", 17, 24, 1, 4],
		["eeg", 9, 32], ["P", 11, 32, 3, 1], ["eeg", 14, 32], ["lab_barrels", 7, 38], ["cooling_crate", 13, 38], ["server_bank", 5, 45], ["P", 9, 45, 3, 1], ["server_bank", 12, 45]]},
	# --- In the middle ---
	# Below the gallery: behind glass, those who only watched.
	"observation": {"floor": "lab_blue", "sign": "", "light": COLD, "flats": ["papers", "papers", "cables", "broken_glass", "blood_splash"], "plan": [
		["P", -1, 6, 1, 3], ["D", -1, 22, 1, 4], ["D", 22, 7, 1, 4], ["P", 22, 23, 1, 3], ["D", 15, 31, 4, 1], ["whiteboard", 8, 0],
		["server_bank", 5, 6], ["P", 9, 6, 3, 1], ["server_bank", 12, 6], ["i", 0, 14, 8, 1], ["P", 8, 14, 3, 1], ["i", 11, 14, 4, 1], ["i", 19, 14, 3, 1],
		["office_desk", 8, 19], ["office_desk", 11, 19], ["console_long:2", 4, 26]]},
	"control": {"floor": "lab_blue", "sign": "control", "light": DEAD, "flats": ["cables", "papers", "scorch"], "plan": [
		["D", -1, 4, 1, 4], ["P", 22, 5, 1, 3], ["D", 9, 13, 4, 1], ["console_long", 5, 5], ["crt_pile", 11, 5], ["P", 13, 5, 3, 1], ["i", 16, 5, 1, 2]]},
	# The rift, held open in its frame; below the gallery at the bottom a store one can lock oneself into.
	"portal": {"floor": "lab_concrete", "look": "wall_lab_burnt", "sign": "rift", "light": DEAD, "flats": ["scorch", "scorch", "scorch", "scorch", "scorch", "ash_drift", "ash_drift", "ash_drift", "cables", "cables", "cables", "blood_splash", "drag_marks", "papers"], "plan": [
		["D", 2, -1, 4, 1], ["D", 34, -1, 4, 1], ["D", 18, -1, 4, 1], ["rift_gate", 14, 9], ["i", 10, 8, 1, 6], ["P", 11, 10, 3, 1], ["P", 26, 10, 3, 1], ["i", 29, 8, 1, 6],
		["floodlight", 5, 6], ["floodlight", 34, 6], ["lab_barrels:1", 5, 11], ["lab_barrels:1", 34, 11], ["console_long", 11, 17], ["P", 17, 17, 3, 1], ["console_long", 20, 17],
		["i", 0, 23, 8, 1], ["i", 12, 23, 4, 1], ["P", 16, 23, 3, 1], ["i", 19, 23, 6, 1], ["i", 24, 24, 1, 4], ["server_rack", 0, 24], ["shelf_reels:2", 6, 31], ["shelf_parts:2", 10, 31], ["cooling_crate", 20, 24], ["cooling_crate", 22, 24], ["lab_barrels", 36, 24]]},
	# --- Upstairs ---
	"interrogation": {"floor": "lab_blue", "sign": "", "light": AMBER, "flats": ["papers", "blood_stain_2", "claw_marks", "drag_marks"], "plan": [
		["D", -1, 3, 1, 4], ["D", 22, 8, 1, 4], ["i", 8, 0, 1, 4], ["P", 8, 4, 1, 3], ["i", 8, 7, 1, 1], ["g", 8, 8, 1, 4], ["interrogation_table", 13, 6], ["steel_chair", 14, 5], ["steel_chair:2", 14, 8],
		["recorder", 1, 14], ["whiteboard", 11, 0]]},
	"isolation": {"floor": "padded", "look": "wall_padded", "sign": "isolation", "light": GREEN, "flats": ["claw_marks", "claw_marks", "hand_prints", "blood_splash"], "plan": [
		["P", 4, -1, 3, 1], ["D", 3, 15, 4, 1], ["old_mattress", 0, 5]]},
	"archive": {"floor": "lab_blue", "sign": "archive", "light": AMBER, "flats": ["papers", "papers", "papers", "broken_glass"], "plan": [
		["D", 10, 4, 1, 4], ["P", 4, 15, 3, 1], ["w", -1, 8, 1, 2], ["shelf_folders", 0, 0], ["archive_boxes", 4, 0], ["shelf_folders", 3, 10]]},
	"gallery": {"floor": "lab_grate", "look": "wall_lab_burnt", "sign": "", "light": DEAD, "flats": ["papers", "cables", "scorch"], "plan": [
		["console_long:2", 10, 0], ["i", 16, 0, 1, 3], ["P", 16, 3, 1, 3], ["i", 16, 6, 1, 2], ["desk_screens:2", 24, 0], ["server_rack", 0, 6], ["mainframe:2", 8, 7]]},
}

## Left in the corridors: [what, 0 at a wall, 1 in the middle].
const LEFT := [["lab_barrels", 0], ["lab_barrels", 0], ["lab_barrel", 0], ["cooling_crate", 0], ["cooling_crate", 0], ["server_rack", 0], ["server_bank", 0], ["gurney:1", 0], ["gurney:1", 1], ["cabinet_fallen", 0],
	["gas_bottles", 0], ["cable_drum", 0], ["crt_pile", 0], ["eeg", 0], ["filing", 0], ["rubble", 0], ["barrier", 0], ["barrier", 0], ["clothes_lockers", 0], ["floodlight", 0]]
const LITTER := ["papers", "papers", "papers", "broken_glass", "broken_tiles", "broken_tiles_2", "blood_stain_1", "blood_stain_2", "blood_splash", "drag_marks", "hand_prints", "cables", "puddle_water", "dried_water", "scorch", "grime_1", "grime_2"]
const BURNT_LITTER := ["scorch", "scorch", "scorch_2", "ash_drift", "ash_drift", "ash_drift_2", "ash_drift_2", "claw_marks", "claw_marks_2", "broken_tiles", "broken_tiles_3", "blood_splash_2", "drag_marks", "papers", "broken_glass"]

## The preset. "west", "middle" (below the core) and "east": [kind, modules] from the north; "gates": how far down
## the way out is in the west and in the east wall.
const PRESET := {"rows": 4, "west": [["chemistry", 1], ["computers", 2], ["servers", 1]], "middle": [["offices", 1], ["isolation_tank", 2]], "east": [["medical", 1], ["biology", 2], ["animals", 1]], "gates": [69, 101]}
