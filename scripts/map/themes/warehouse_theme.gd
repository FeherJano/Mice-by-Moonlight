class_name WarehouseTheme
extends NeighborhoodTheme
## A big warehouse on two floors, one over the other, all of it indoors: a wide open middle on both,
## and round it, along the outer walls, blocks each with a trade of its own (KINDS), some of them none
## the police should see. Goods on pallets are most of its obstacles (SETS), nearly all of them so low
## that one looks over them: they stop who walks, not who looks. Very wide roller doors lead from
## block to block; most of them are shut until the generator of a block beside them is done
## (finish_levels(), MatchObjects.rollers), but there is always an open way into every block. Both exit
## gates are on the upper floor, each with its ramp in a small room of its own that juts out of the
## building (PORCH); the upper floor has openings to jump down through.
##
## A preset says which block is where ("floors": rows of LETTERS for the lower and the upper floor,
## one letter for each tile, the same letters side by side are one block), where the stairs are and the
## openings; a random map makes that up (_random_plan()).

const LETTERS := {"c": "chemicals", "d": "drugs", "f": "cold", "e": "machines", "g": "guns", "m": "meat", "s": "storage", "h": "hidden", "w": "washroom",
	"a": "office", "p": "porter", "k": "packing", "r": "racks", "E": "garage", "W": "garage", "l": "electronics", "b": "contraband", "t": "workshop", "v": "security",
	"y": "dispatch", "o": "middle"}
const BELOW := ["chemicals", "drugs", "cold", "meat", "machines", "guns", "hidden", "storage", "racks"]
const ABOVE := ["office", "porter", "packing", "racks", "electronics", "contraband", "workshop", "security", "storage", "dispatch"]
const PAIRED := ["drugs", "cold", "packing", "racks", "storage", "meat"] ## May take two tiles.

const SIDE := 30 ## Cells of a tile here (elsewhere MapLayouts.TILE_SIZE).
const DOORS := [20, 16, 12] ## Cells: a roller door, the longest there is room for,
const SIDE_DOOR := 3 ## and a narrow way beside some of them.
const SHUT := 0.35 ## Of the roller doors, at most,
const DOORS_A_GENERATOR := 2 ## and of those one generator opens.
const RAMP := Vector2i(7, 9)
const PORCH := Vector2i(17, 14) ## The room before an exit gate: cells across and deep, without its walls,
const PORCH_WAY := 11 ## and the way into it.
const TALL := 0.2 ## Of the goods that may be piled high: only these hide what is behind them.
const TALL_MIDDLE := 0.08 ## (One looks across the middle.)
const LOWER := ["rack", "rack_cold", "rack_tins", "server_rack"] ## Of these in the open most are low goods instead.

const COLD := Color(0.86, 0.94, 1.0)
const PALE := Color(0.94, 0.95, 0.86)
const SICK := Color(0.76, 1.0, 0.7)
const RED := Color(1.0, 0.16, 0.1)
const ORANGE := Color(1.0, 0.58, 0.14)

## The blocks: "floor", "look" of their walls, "goods" (low, one sees over them) and "high" piles on
## pallets, "sets": the arrangements of SETS typical of them, each at most once, then "loops" more of
## the plain ones; "by_wall", "loose" things and "flats" on the floor, "light".
const KINDS := {
	"middle": {"floor": "epoxy_grey", "goods": ["load", "load", "crate_big"], "high": ["load_tall"], "sets": ["parked_lifts", "pillar_goods"], "loops": 1.9,
		"by_wall": [], "loose": ["pallet_jack", "empty_pallets", "drums", "hand_truck", "crate"], "flats": ["tyre_marks", "oil_stain_1", "tyre_marks", "manhole", "drain"], "light": PALE},
	"storage": {"floor": "epoxy_grey", "goods": ["load", "load", "crate_big", "drums"], "high": ["load_tall"], "sets": ["aisles"], "loops": 2.7,
		"by_wall": ["rack", "empty_pallets", "rack", "shelf_parts"], "loose": ["pallet_jack", "crate", "crate", "empty_pallets"], "flats": ["tyre_marks", "oil_stain_2", "papers"], "light": PALE},
	"racks": {"floor": "concrete", "goods": ["load", "crate_big"], "high": ["load_tall"], "sets": ["aisles", "aisles_long"], "loops": 2.0,
		"by_wall": ["rack_tins", "rack", "rack_tins"], "loose": ["forklift_yellow", "crate", "hand_truck"], "flats": ["tyre_marks", "tyre_marks"], "light": PALE},
	"dispatch": {"floor": "epoxy_grey", "goods": ["load", "load"], "high": ["load_tall"], "sets": ["parked_lifts", "packing_corner"], "loops": 2.3,
		"by_wall": ["empty_pallets", "rack", "control_panel"], "loose": ["forklift_orange", "pallet_jack", "hand_truck"], "flats": ["tyre_marks", "papers", "tyre_marks"], "light": PALE},
	"garage": {"floor": "parking", "goods": ["load", "load_drums", "tyre_stack:2"], "high": ["load_tall"], "sets": ["lorries", "lorry_alone"], "loops": 2.0,
		"by_wall": ["empty_pallets", "tool_wall", "gas_bottles"], "loose": ["forklift_red", "pallet_jack", "drum"], "flats": ["tyre_marks", "oil_stain_1", "oil_stain_2", "tyre_marks"], "light": PALE},
	"packing": {"floor": "epoxy_green", "goods": ["load", "load"], "high": ["load_tall"], "sets": ["line", "packing_corner", "line_short"], "loops": 1.8,
		"by_wall": ["packing_table", "shelf_reels", "empty_pallets"], "loose": ["hand_truck", "pallet_jack", "crate"], "flats": ["papers", "papers", "cables"], "light": PALE},
	"office": {"floor": "carpet_blue", "goods": ["archive_boxes"], "high": ["server_rack"], "sets": ["cubicles", "archive", "meeting"], "loops": 1.4,
		"by_wall": ["filing", "filing", "shelf_folders", "shelf_folders", "server_rack"], "loose": ["archive_boxes", "office_chair"], "flats": ["papers", "papers", "papers"], "light": PALE},
	"porter": {"floor": "linoleum", "goods": ["archive_boxes", "crate_big"], "high": ["load_tall"], "sets": ["booth", "lockers", "lockers_short"], "loops": 1.4,
		"by_wall": ["clothes_lockers", "clothes_lockers", "locker_bench", "filing"], "loose": ["office_chair", "hand_truck"], "flats": ["papers", "drain"], "light": PALE},
	"security": {"floor": "carpet_blue", "goods": ["archive_boxes", "crt_pile"], "high": ["server_rack"], "sets": ["watch_room", "archive"], "loops": 1.9,
		"by_wall": ["server_rack", "filing", "desk_screens", "shelf_folders", "safe"], "loose": ["office_chair", "crt_pile"], "flats": ["cables", "papers"], "light": COLD},
	"electronics": {"floor": "epoxy_grey", "goods": ["crt_pile", "crate_big", "cable_drum"], "high": ["load_tall", "server_rack"], "sets": ["benches", "servers"], "loops": 2.1,
		"by_wall": ["electronics", "shelf_parts", "shelf_reels", "fuse_box"], "loose": ["cable_drum", "crt_pile", "crate"], "flats": ["cables", "cables", "cables"], "light": COLD},
	"workshop": {"floor": "epoxy_grey", "goods": ["drums", "crate_big", "tyre_stack:2"], "high": ["load_tall"], "sets": ["car_repair", "work_island"], "loops": 2.1,
		"by_wall": ["tool_wall", "tool_wall", "shelf_parts", "compressor", "gas_bottles"], "loose": ["engine_hoist", "drum", "tyre_stack"], "flats": ["oil_stain_1", "oil_stain_2", "oil_stain_1", "tyre_marks"], "light": PALE},
	"contraband": {"floor": "concrete", "goods": ["gun_crate:3", "crate_big", "load_bricks"], "high": ["load_tall"], "sets": ["gun_table", "stash"], "loops": 2.3,
		"by_wall": ["rack", "gun_crate", "rack_tins"], "loose": ["gun_crate_open", "crate", "hand_truck"], "flats": ["papers", "drag_marks"], "light": PALE},
	"guns": {"floor": "epoxy_red", "goods": ["gun_crate:3", "crate_big", "load_drums"], "high": ["load_tall"], "sets": ["gun_table", "gun_cage"], "loops": 2.2,
		"by_wall": ["gun_crate", "rack", "tool_wall", "shelf_parts"], "loose": ["gun_crate_open", "gun_crate", "crate"], "flats": ["oil_stain_1", "papers", "drag_marks"], "light": PALE},
	"hidden": {"floor": "concrete", "goods": ["packets", "load_bricks", "crate_big"], "high": ["load_tall"], "sets": ["counting_room", "stash"], "loops": 2.2,
		"by_wall": ["safe", "packets", "rack", "filing"], "loose": ["packets", "money_table", "crate"], "flats": ["papers", "drag_marks", "blood_stain_2"], "light": PALE},
	"chemicals": {"floor": "epoxy_green", "look": "wall_rusty", "goods": ["load_drums", "drums", "load_drums"], "high": ["ibc_white", "ibc_green"], "sets": ["tanks", "drum_store"], "loops": 2.1,
		"by_wall": ["shelf_bottles", "gas_bottles", "pipes", "control_panel", "ibc_white"], "loose": ["drum_tipped_blue", "drum_tipped_yellow", "drum_tipped_rust", "drum", "drum"], "flats": ["gully", "puddle_water"], "spills": 3, "light": SICK},
	"drugs": {"floor": "lab_tiles", "goods": ["packets", "load_drums", "load_bricks"], "high": ["ibc_white", "load_tall"], "sets": ["lab_rows", "distillery", "growing", "lab_cell"], "loops": 1.7,
		"by_wall": ["shelf_bottles", "drying_rack", "gas_bottles", "lab_table", "still_steel"], "loose": ["drum", "packets", "drum_tipped_yellow"], "flats": ["cables", "drain", "papers"], "spills": 2, "light": SICK},
	"cold": {"floor": "cold_floor", "look": "wall_panel", "goods": ["ice_blocks", "meat_blocks", "load"], "high": ["load_tall"], "sets": ["cold_cell", "rails", "cold_aisles"], "loops": 1.8,
		"by_wall": ["cooler_unit", "freezer", "rack_cold", "cooler_unit"], "loose": ["ice_blocks", "hand_truck", "meat_blocks"], "flats": ["drain", "puddle_water", "blood_stain_2"], "light": Color(0.7, 0.88, 1.0)},
	"meat": {"floor": "meat_tiles", "look": "wall_tiles", "goods": ["meat_blocks", "meat_tub"], "high": ["load_tall"], "sets": ["rails", "cutting", "cutting_island"], "loops": 1.7,
		"by_wall": ["freezer", "meat_table", "basins", "grinder"], "loose": ["meat_tub", "hand_truck", "meat_blocks"], "flats": ["blood_stain_1", "blood_stain_3", "drag_marks", "blood_stain_2", "gully", "drain"], "light": Color(1.0, 0.9, 0.86)},
	"machines": {"floor": "tread_plate", "look": "wall_rusty", "goods": ["pump", "drums"], "high": ["transformer", "ibc_white"], "sets": ["boilers", "power", "pump_row"], "loops": 1.4,
		"by_wall": ["pipes", "control_panel", "fuse_box", "pipes", "compressor"], "loose": ["pump", "drum", "cable_drum"], "flats": ["gully", "oil_stain_1", "cables", "manhole"], "light": ORANGE},
	"washroom": {"floor": "bathroom", "look": "wall_green", "goods": ["crate_big"], "high": ["load_tall"], "sets": ["showers", "cubicles_wc", "lockers_short"], "loops": 1.4,
		"by_wall": ["basins", "urinals", "basins", "clothes_lockers", "locker_bench"], "loose": ["bin_blue"], "flats": ["drain", "drain", "puddle_water", "drain"], "light": COLD},
}

## Arrangements, a character for each cell; a letter is the top left cell of a thing of "things", the
## rest of it is left blank. "m" low goods of the block, "M" high ones; # i brick and thin walls, w a
## window, g glass, P a pallet. Turned at random as a whole. "name:1" stands turned by a quarter.
const SETS := {
	"parked_lifts": {"rows": ["A  B  A  ", "         ", "         ", "         "], "things": {"A": "forklift_yellow", "B": "forklift_red"}},
	"pillar_goods": {"rows": ["M m ##PPPm M ", "    ##       "]},
	"aisles": {"rows": ["R   R   PPPR   ", "               ", "               ", "               ", "               ", "               ", "R   PPPR   R   ", "               "], "things": {"R": "rack"}},
	"aisles_long": {"rows": ["R   R   PPPR   R   ", "                   ", "                   ", "                   ", "                   ", "   R   R   R       ", "                   "], "things": {"R": "rack"}},
	"packing_corner": {"rows": ["X   PPPT   ", "           ", "           ", "           "], "things": {"X": "packing_machine", "T": "packing_table"}},
	"line": {"rows": ["V     V     PPPV     V     ", "                           ", "                           ", "                           ", "                           ", "T   T   m M       T   T    ", "                           "], "things": {"V": "conveyor", "T": "packing_table"}},
	"line_short": {"rows": ["V     PPPV     ", "               ", "               ", "               ", "               ", "   T   T   m   ", "               "], "things": {"V": "conveyor", "T": "packing_table"}},
	"lorries": {"rows": ["A       C    ", "             ", "             ", "             ", "             ", "             ", "             ", "             ", "             ", "             ", "             ", "             "], "things": {"A": "lorry_open", "C": "lorry_white"}},
	"lorry_alone": {"rows": ["A    PPPm ", "          ", "        M ", "          ", "          ", "          ", "          ", "          ", "          ", "          ", "          ", "          "], "things": {"A": "lorry_green"}},
	"cubicles": {"rows": ["       i        ", "       i        ", "    D  iD       ", "       i        ", "iwwiiiiiiiiiPPPi", "    D  iD       ", "       i        ", "       i        "], "things": {"D": "office_desk"}},
	"meeting": {"rows": [" c  c  ", "D  D   ", "       ", " c  c  "], "things": {"D": "office_desk", "c": "office_chair"}},
	"archive": {"rows": ["F  F  PPPF  ", "S           ", "            ", "            ", "            ", "            ", "F  PPPF  F  "], "things": {"F": "filing", "S": "filing:2"}},
	"booth": {"rows": ["iiiggiiiiii", "iF  E     i", "i         i", "i      c  i", "i         .", "i         .", "i         .", "iiN    iiii", "           "], "things": {"F": "filing", "E": "desk_screens", "N": "counter", "c": "office_chair"}},
	"lockers": {"rows": ["C   C   PPPC   ", "D   D      D   ", "               ", "               ", "               ", "               ", "C   PPPC   C   ", "D      D   D   "], "things": {"D": "clothes_lockers", "C": "clothes_lockers:2"}},
	"lockers_short": {"rows": ["C   PPPC   ", "D      D   ", "           ", "           ", "           ", "  B        "], "things": {"D": "clothes_lockers", "C": "clothes_lockers:2", "B": "locker_bench"}},
	"watch_room": {"rows": ["iiiiiiiiiiiiii", "iE   E   E   i", "i            i", "i c   c      i", "i            w", "i            w", "i            i", "iiiggiiPPPiiii"], "things": {"E": "desk_screens", "c": "office_chair"}},
	"benches": {"rows": ["E   E   PPPE   ", "               ", "               ", "               ", "               ", "E   PPPE   E   ", "               "], "things": {"E": "electronics"}},
	"servers": {"rows": ["S S PPPS S ", "           ", "           ", "           ", "           ", "S S S      ", "           "], "things": {"S": "server_rack"}},
	"car_repair": {"rows": ["A       B   ", "            ", "            ", "            ", "            ", "            ", "            "], "things": {"A": "car_lift_blue", "B": "car_lift_black"}},
	"work_island": {"rows": ["W   PPPH    ", "       m    ", "            "], "things": {"W": "electronics", "H": "tool_cabinet"}},
	"gun_table": {"rows": ["G  O  PPPG  ", "            ", "            ", "            ", "            ", "O  PPPM M   ", "            "], "things": {"G": "gun_crate", "O": "gun_crate_open"}},
	"gun_cage": {"rows": ["iiiiiiiiiiii", "iG  O  G   i", "i          i", "i          i", "i          P", "i          P", "w          P", "w          i", "iR         i", "i          i", "iiiiii...iii"], "things": {"G": "gun_crate", "O": "gun_crate_open", "R": "rack"}},
	"stash": {"rows": ["B B M PPPB M ", "             ", "M            ", "             ", "B            ", "             "], "things": {"B": "load_bricks"}},
	"counting_room": {"rows": ["iiiiiiiiiiii", "iS T  T  F i", "i          i", "i  c  c    i", "i          i", "i          P", "w          P", "w          P", "iK K       i", "i          i", "iiiiii...iii"], "things": {"S": "safe", "T": "money_table", "F": "crt_pile", "K": "packets", "c": "office_chair"}},
	"tanks": {"rows": ["X   PPPY   ", "           ", "           ", "           ", "           ", "           ", "I J I      ", "           "], "things": {"X": "reactor", "Y": "reactor", "I": "ibc_white", "J": "ibc_green"}},
	"drum_store": {"rows": ["d d d PPPd ", "           ", "d          ", "           ", "I          ", "           "], "things": {"d": "load_drums", "I": "ibc_green"}},
	"lab_rows": {"rows": ["T   T   PPPT   ", "               ", "               ", "               ", "               ", "T   PPPT   T   ", "               "], "things": {"T": "lab_table"}},
	"distillery": {"rows": ["A  B  PPPA  ", "            ", "            ", "            ", "            ", "            ", "   T   g g  ", "            "], "things": {"A": "still_steel", "B": "still_copper", "T": "lab_table", "g": "gas_bottles"}},
	"growing": {"rows": ["Q   Q   PPPQ   ", "               ", "               ", "               ", "               ", "               ", "H   PPPH   H   "], "things": {"Q": "plant_bed", "H": "drying_rack"}},
	"lab_cell": {"rows": ["iiiiiiiiiiii", "iT   T     i", "i          i", "i          i", "i          P", "i          P", "g          P", "g          i", "iA    K K  i", "i          i", "i          i", "iiiii...iwwi"], "things": {"T": "lab_table", "A": "still_copper", "K": "packets"}},
	"cold_cell": {"rows": ["iiiiiiiiiiiiii", "iK   K   K   i", "i            i", "i            i", "i            i", "i            P", "w            P", "w            P", "i            i", "iK       K   i", "i            i", "iiiiii...iiiii"], "things": {"K": "rack_cold"}},
	"cold_aisles": {"rows": ["K   K   PPPK   ", "               ", "               ", "               ", "               ", "F  F  PPPK     ", "               "], "things": {"K": "rack_cold", "F": "freezer"}},
	"rail": {"rows": ["A     "], "things": {"A": "meat_rail"}},
	"rails": {"rows": ["A     PPPA     ", "               ", "               ", "               ", "               ", "A     A        ", "               ", "               ", "               ", "               ", "   A     A     ", "               "], "things": {"A": "meat_rail"}},
	"cutting": {"rows": ["B   S PPPB   ", "             ", "             ", "             ", "             ", "G T B   B    ", "             ", "             "], "things": {"B": "meat_table", "S": "band_saw", "G": "grinder", "T": "meat_tub"}},
	"cutting_island": {"rows": ["##ww##", "B   T ", "      "], "things": {"B": "meat_table", "T": "meat_tub"}},
	"boilers": {"rows": ["B   PPPB   ", "           ", "           ", "           ", "           "], "things": {"B": "boiler_big"}},
	"power": {"rows": ["T  T  PPPC  ", "            ", "            ", "P           ", "P           ", "P           ", "m   U       ", "            ", "            "], "things": {"T": "transformer", "C": "compressor", "U": "control_panel"}},
	"pump_row": {"rows": ["U PPPU U X  ", "            "], "things": {"U": "pump", "X": "compressor"}},
	"showers": {"rows": [" s  s  s   s  s  s ", "iiiiiiiiPPPiiiiiiii", " z  z  z   z  z  z "], "things": {"s": "shower:2", "z": "shower"}},
	"cubicles_wc": {"rows": ["iiiiiiiiiiiiiiiii", "i O i O i O i O i", "i   i   i   i   i", "i   i   i   i   i"], "things": {"O": "toilet"}},
}
## Plain ones of goods alone, for any block.
const LOOPS := [
	["M m M PPPM m m ", "               "],
	["M m m PPPm M ", "             ", "m            ", "             ", "M            ", "             "],
	["M m PPPM m    ", "              ", "              ", "              ", "              ", "   m M PPPm M ", "              "],
	["M m M m M ", "          ", "P       m ", "P         ", "P       M ", "m         ", "          "],
	["m M m ", "      ", "M m   ", "      "],
	["####ww###PPP##", "#             ", "#             ", "P             ", "P             ", "P             ", "#             ", "#m            ", "              "],
	["m M PPPm ", "         ", "       M ", "         ", "       m ", "         "],
	["M m PPP##", "        #", "        #", "        P", "        P", "        P", "       M ", "         "],
	["m M    ", "       ", "       ", "       ", "M PPPm ", "       "],
]
const SPILLS := {"puddle_chemical": Color(0.62, 0.68, 0.5), "puddle_chemical_2": Color(0.62, 0.68, 0.5), "puddle_chemical_3": Color(0.62, 0.68, 0.5)}
const SHAPES := [[Vector2i(3, 3)], [Vector2i(4, 3), Vector2i(3, 4)], [Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5)]] ## Tiles, by size.


## One of the blocks.
class Block extends RefCounted:
	var kind := ""
	var level := 0 ## 0 the lower floor, 1 the upper.
	var tiles := Rect2i()
	var area := Rect2i() ## Its cells without its walls, where they are on the map.


var _size := Vector2i.ZERO ## Tiles, across and down,
var _tiles: Array[Vector2i] = [] ## and those of them that the building has: it need not be a rectangle.
var _all: Array[Block] = []
var _doors: Array = [] ## {a, b: Block, cells: Array[Vector2i] on the map, along: Vector2i, wide: bool}
var _flights: Array[Dictionary] = [] ## The stairs' shapes.
var _holes: Array[Rect2i] = [] ## On the lower floor's cells.
var _gate_places: Array = [] ## [block, outward, the cell of the building's outer wall before its room (lower floor's cells)]
var _claimed := [{}, {}] ## By floor: the cells before doors, stairs, gates and openings.
var _upstairs := Vector2i.ZERO ## From a cell to the same one of the upper floor.


func build(c: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	_size = MapLayouts.size_in_tiles(layout)
	for tile in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, _size)):
		if layout["rows"][tile.y][tile.x] != ".":
			_tiles.append(tile)
	if layout.has("floors"):
		for level in 2:
			_read_floor(layout["floors"][level], level)
	else:
		_random_plan(c)
	_plan_gates(c)
	_plan_stairs(c)
	_plan_holes(c)
	if layout.has("drawn"):
		for level in 2:
			_drawn(level, func(_what: String, cells: Rect2i, _block: Block, _turned: bool) -> void: _claim(level, cells))
	if layout.has("drawn"):
		_claim(0, MeatPlant.BASEMENT)
	_plan_doors(c)
	var whole := _whole()
	c.mark_indoor(whole)
	_fill_outside(c, Vector2i.ZERO)
	_draw_floor(c, 0)
	for shape in _flights:
		c.draw_stairs(shape, Vector2i.ZERO, false)
	for hole in _holes: # (whoever jumps lands on free ground)
		_reserve(c, hole.grow(2))
	var washrooms := _all.filter(func(block: Block) -> bool: return block.level == 0 and block.kind == "washroom")
	for block: Block in washrooms + _all.filter(func(other: Block) -> bool: return other.level == 0 and other.kind != "washroom"):
		if c.has_basement():
			break
		var down := c.place_corner_stairs(block.area.grow(1), [0, 1, 2, 3], false, true, Vector2(whole.get_center()) if layout.has("drawn") else Vector2.INF)
		if not down.is_empty():
			_reserve(c, MapCanvas._bounds(MapCanvas.landing(down, false)).grow(1)) # (a locker beside it may grow by a cell)
			c.request_level("basement", block.area.grow(1), down, MapCanvas.basement_footprint(down))
	_furnish_floor(c, 0)
	# (With no open air round it: it has no windows.)
	var above := whole
	for gate: Array in _gate_places:
		above = above.merge(_porch(gate, 1))
	c.level_requests.push_front({"kind": "upper", "building": whole, "stairs": _flights[0], "more_stairs": _flights.slice(1), "footprint": above, "plan": []})
	place_by_match(c)
	_objectives(c, 0)


func ensure_basement(_canvas: MapCanvas, _tiles: Dictionary) -> void:
	pass


func build_level(c: MapCanvas, request: Dictionary, area: Rect2i, offset: Vector2i) -> void:
	if request["kind"] == "basement":
		super(c, request, area, offset)
		return
	_upstairs = offset
	c.fill(area, WallKind.BORDER) # (what is beside the rooms before the gates stays solid)
	var own := _whole()
	own.position += offset
	c.fill(own, WallKind.EMPTY)
	c.mark_indoor(own)
	_fill_outside(c, offset)
	for block in _all:
		if block.level == 1:
			block.area.position += offset
	for door: Dictionary in _doors:
		if door["a"].level == 1:
			door["cells"] = door["cells"].map(func(cell: Vector2i) -> Vector2i: return cell + offset)
	_draw_floor(c, 1)
	for shape in _flights:
		c.draw_stairs(shape, offset, true)
	for hole in _holes:
		_open_hole(c, Rect2i(hole.position + offset, hole.size))
	for gate: Array in _gate_places:
		_build_porch(c, gate, offset)
	if layout.has("drawn"):
		_build_annex(c, offset)
	_furnish_floor(c, 1)
	c._drop_broken_vaults()
	_fill_pockets(c, area)
	place_by_match(c)
	_objectives(c, 1)


# --- The plan ----------------------------------------------------------------------------------------

## The building without the rooms before its gates, on the lower floor's cells.
func _whole() -> Rect2i:
	return Rect2i(Vector2i.ZERO, _size * SIDE)


## The tiles the building does not have (walls between them and the others are drawn over it).
func _fill_outside(c: MapCanvas, offset: Vector2i) -> void:
	for tile in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, _size)):
		if tile not in _tiles:
			var rect := _tile_rect(tile)
			rect.position += offset
			c.fill(rect, WallKind.BORDER)
			c.mark_outdoor(rect)


## True if nothing of the building lies beyond `tile` that way.
func _looks_out(tile: Vector2i, way: Vector2i) -> bool:
	for k in range(1, maxi(_size.x, _size.y)):
		if tile + way * k in _tiles:
			return false
	return true


static func _tile_rect(tile: Vector2i) -> Rect2i:
	return Rect2i(tile * SIDE, Vector2i.ONE * SIDE)


func _add_block(kind: String, level: int, tiles: Rect2i) -> Block:
	var block := Block.new()
	block.kind = kind
	block.level = level
	block.tiles = tiles
	var side := SIDE
	block.area = Rect2i(tiles.position * side + Vector2i.ONE, tiles.size * side - Vector2i.ONE) # (a wall belongs to the tile after it)
	block.area.size -= Vector2i(int(tiles.end.x == _size.x), int(tiles.end.y == _size.y))
	_all.append(block)
	return block


## Blocks out of rows of LETTERS.
func _read_floor(rows: Array, level: int) -> void:
	var seen := {}
	for y in rows.size():
		for x in (rows[y] as String).length():
			if seen.has(Vector2i(x, y)):
				continue
			var tiles := Rect2i(x, y, 1, 1)
			while tiles.end.x < rows[y].length() and rows[y][tiles.end.x] == rows[y][x]:
				tiles.size.x += 1
			while tiles.end.y < rows.size() and rows[tiles.end.y][x] == rows[y][x]:
				tiles.size.y += 1
			for cell in MapPieces.rect_cells(tiles):
				seen[cell] = true
			_add_block(LETTERS[rows[y][x]], level, tiles)


## Another warehouse: the middle somewhere inside, the trades dealt out round it.
func _random_plan(c: MapCanvas) -> void:
	var open := Vector2i(mini(_size.x - 2, 2), mini(_size.y - 2, 2))
	if _size.x > 4 and c.chance(0.4):
		open.x = 3
	if _size.y > 4 and c.chance(0.4):
		open.y = 3
	var middle := Rect2i()
	while not middle.has_area():
		var spots: Array = [] # where most of what is round it belongs to the building, too
		var most := 0
		for tile in _tiles:
			var spot := Rect2i(tile, open)
			if MapPieces.rect_cells(spot).all(func(at: Vector2i) -> bool: return at in _tiles):
				var round_it := MapPieces.rect_cells(spot.grow(1)).filter(func(at: Vector2i) -> bool: return at in _tiles).size()
				if round_it > most:
					most = round_it
					spots.clear()
				if round_it == most:
					spots.append(spot)
		if spots.is_empty():
			open = Vector2i(2, 2) # (every shape has room for that: MapGenerator.indoor_layout())
		else:
			middle = c.pick(spots)
	var in_a_corner := func(tile: Vector2i) -> bool: # (walls on two sides that meet)
		return not middle.has_point(tile) and MapCanvas.DIAGONALS.any(func(way: Vector2i) -> bool: return tile + Vector2i(way.x, 0) not in _tiles and tile + Vector2i(0, way.y) not in _tiles)
	var corners := _tiles.filter(in_a_corner)
	var garages := _garages(c, middle)
	for level in 2:
		var free := {}
		for cell in _tiles:
			if not middle.has_point(cell):
				free[cell] = true
		_add_block("middle", level, middle)
		if level == 0:
			var corner: Vector2i = c.pick(corners)
			_add_block("washroom", 0, Rect2i(corner, Vector2i.ONE))
			free.erase(corner)
		else:
			for at in garages:
				_add_block("garage", 1, Rect2i(at, Vector2i.ONE))
				free.erase(at)
		var kinds: Array = []
		var cells: Array = free.keys()
		c.shuffle(cells)
		var pairs := c.rng.randi_range(1, 3)
		for cell: Vector2i in cells:
			if not free.has(cell):
				continue
			if kinds.is_empty():
				kinds = (BELOW if level == 0 else ABOVE).duplicate()
				c.shuffle(kinds)
			var kind: String = kinds.pop_back()
			var tiles := Rect2i(cell, Vector2i.ONE)
			if pairs > 0 and kind in PAIRED:
				for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
					if free.has(cell + way):
						tiles.size += way
						pairs -= 1
						break
			for own in MapPieces.rect_cells(tiles):
				free.erase(own)
			_add_block(kind, level, tiles)


## The tiles of the two garages: far from each other, with nothing of the building beyond one of their walls.
func _garages(c: MapCanvas, middle: Rect2i) -> Array[Vector2i]:
	var outer := _tiles.filter(func(tile: Vector2i) -> bool:
		return not middle.has_point(tile) and MapCanvas.DIRECTIONS.any(func(way: Vector2i) -> bool: return _looks_out(tile, way)))
	var pairs: Array = [] # [how far apart, one, the other]
	for k in outer.size():
		for i in k:
			pairs.append([Vector2(outer[k]).distance_to(outer[i]), outer[k], outer[i]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var pair: Array = pairs[c.rng.randi_range(0, maxi(pairs.size() / 6, 1) - 1)]
	return [pair[1], pair[2]]


func _block_at(tile: Vector2i, level: int) -> Block:
	for block in _all:
		if block.level == level and block.tiles.has_point(tile):
			return block
	return null


func _claim(level: int, area: Rect2i) -> void:
	for cell in MapPieces.rect_cells(area):
		_claimed[level][cell] = true


func _unclaimed(level: int, area: Rect2i) -> bool:
	return MapPieces.rect_cells(area).all(func(cell: Vector2i) -> bool: return not _claimed[level].has(cell))


## A gate outside the outer wall of each garage, on the side away from the other, in a room of its own.
func _plan_gates(c: MapCanvas) -> void:
	var garages := _all.filter(func(block: Block) -> bool: return block.kind == "garage")
	for k in garages.size():
		var block: Block = garages[k]
		var away: Vector2i = block.tiles.position - garages[1 - k].tiles.position
		var sides := MapCanvas.DIRECTIONS.filter(func(way: Vector2i) -> bool: return _looks_out(block.tiles.position, way))
		sides.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x * away.x + a.y * away.y > b.x * away.x + b.y * away.y)
		var out: Vector2i = sides[0]
		var middle := block.area.position + block.area.size / 2 + Vector2i(absi(out.y), absi(out.x)) * (0 if layout.has("drawn") else c.rng.randi_range(-4, 4))
		var last := (_size * SIDE - Vector2i.ONE).min(block.tiles.end * SIDE) # (the wall is the next tile's first line, or its own last)
		if out.x != 0:
			middle.x = block.tiles.position.x * SIDE if out.x < 0 else last.x
		else:
			middle.y = block.tiles.position.y * SIDE if out.y < 0 else last.y
		_gate_places.append([block, out, middle])
		_claim(1, _before(middle, out, PORCH_WAY + 2, 6))


## The room before a gate (see _gate_places) on the lower floor's cells, `with` cells of wall round it.
func _porch(gate: Array, with := 0) -> Rect2i:
	var size := _porch_size()
	return _before(gate[2] + gate[1] * size.y, gate[1], size.x, size.y).grow(with)


func _porch_size() -> Vector2i:
	return MeatPlant.PORCH if layout.has("drawn") else PORCH


## `wide` x `deep` cells before `middle` (in a wall whose outer side is `out`).
static func _before(middle: Vector2i, out: Vector2i, wide: int, deep: int) -> Rect2i:
	var along := Vector2i(absi(out.y), absi(out.x))
	var one: Vector2i = middle - along * (wide / 2)
	var other: Vector2i = one + along * (wide - 1) - out * (deep - 1)
	return Rect2i(one.min(other), (one - other).abs() + Vector2i.ONE)


## The staircases of the hall, wide and heavy ones: [kind (MapCanvas.STAIRS_KINDS), without
## railings, what of].
const FLIGHTS := [["broad", true, "stone"], ["broad corner", true, "stone"], ["wide double", false, "metal"],
	["broad", true, "metal"], ["wide corner", true, "metal"]]


## The tiles with stairs: those the preset says, else one or two in the middle and some round it.
func _plan_stairs(c: MapCanvas) -> void:
	if layout.has("drawn"):
		for flight: Array in MeatPlant.FLIGHTS:
			_drawn_stairs(flight)
		return
	var tiles: Array = layout.get("stairs", [])
	if tiles.is_empty():
		var inner: Array = []
		var outer: Array = []
		for tile in _tiles:
			var kinds := [_block_at(tile, 0).kind, _block_at(tile, 1).kind]
			if kinds == ["middle", "middle"]:
				inner.append(tile)
			elif not kinds.any(func(kind: String) -> bool: return kind in ["washroom", "garage"]):
				outer.append(tile)
		c.shuffle(inner)
		tiles = inner.slice(0, 1 if inner.size() < 3 else 2)
		outer = _spread_points(c, outer, maxi(2, _tiles.size() / 5))
		tiles.append_array(outer)
	var all_kinds := "--scenario=flights" in OS.get_cmdline_user_args() # (a test: one of each kind there is)
	if all_kinds:
		tiles = _tiles.filter(func(tile: Vector2i) -> bool:
			return _block_at(tile, 0).kind not in ["washroom", "garage"] and _block_at(tile, 1).kind not in ["washroom", "garage"])
	var kinds: Array = []
	for tile: Vector2i in tiles:
		if kinds.is_empty():
			kinds = FLIGHTS.duplicate()
			if not layout.has("stairs"):
				kinds.append(["spiral", true, "metal"])
			c.shuffle(kinds)
			if all_kinds:
				kinds = MapCanvas.STAIRS_KINDS.keys().map(func(name: String) -> Array:
					return [name, c.chance(0.6), c.pick(["stone", "metal", "wood"])])
		var kind: Array = kinds.pop_back()
		var area := _tile_rect(tile).grow(-4)
		for attempt in 80:
			var along: Vector2i = c.pick(MapCanvas.DIRECTIONS)
			var shape := MapCanvas.stairs_of(kind[0], Vector2i(c.rng.randi_range(area.position.x, area.end.x - 1), c.rng.randi_range(area.position.y, area.end.y - 1)),
				along, Vector2i(-along.y, along.x) * (1 if c.chance(0.5) else -1), kind[1])
			var room := MapCanvas._stairs_room(shape, true)
			if not area.encloses(room) or not _unclaimed(0, room) or not _unclaimed(1, room):
				continue
			shape["material"] = kind[2]
			_flights.append(shape)
			_claim(0, room)
			_claim(1, room)
			break


## The staircase of MeatPlant.FLIGHTS, its middle as near as may be to where it is drawn.
func _drawn_stairs(flight: Array) -> void:
	var middle: Vector2 = Vector2(flight[2] * SIDE + Vector2i.ONE) + flight[3]
	var along: Vector2i = flight[4]
	var best := {}
	var nearest := INF
	for from in MapPieces.rect_cells(Rect2i(Vector2i(middle), Vector2i.ONE).grow(9)):
		var shape := MapCanvas.stairs_of(flight[0], from, along, Vector2i(-along.y, along.x), true)
		var far := (Rect2(MapCanvas._bounds(shape["cells"])).get_center()).distance_to(middle)
		if far < nearest:
			nearest = far
			best = shape
	best["material"] = flight[1]
	_flights.append(best)
	var room := MapCanvas._stairs_room(best, true)
	_claim(0, room)
	_claim(1, room)


## Calls `use` (what, its cells on the lower floor, the block, turned by a quarter) for all that MeatPlant
## draws on a floor.
func _drawn(level: int, use: Callable) -> void:
	var plan: Dictionary = MeatPlant.BELOW if level == 0 else MeatPlant.ABOVE
	for tile: Vector2i in plan:
		for entry: Array in plan[tile]:
			var what: String = (entry[0] as String).get_slice(":", 0)
			var turned := int((entry[0] as String).get_slice(":", 1)) if ":" in entry[0] else 0
			var size := Vector2i(entry[3], entry[4]) if entry.size() > 3 else SpriteBank.thing_size(what)
			if turned % 2 != 0:
				size = Vector2i(size.y, size.x)
			use.call(what if turned == 0 else entry[0], Rect2i(tile * SIDE + Vector2i.ONE + Vector2i(entry[1], entry[2]), size), _block_at(tile, level), turned % 2 != 0)


## Fills `cells` with goods of the block, side by side.
func _pile(c: MapCanvas, block: Block, cells: Rect2i) -> void:
	var k := 0
	for y in range(0, cells.size.y - 1, 2):
		for x in range(0, cells.size.x - 1, 2):
			k += 1
			_stand(c, _square_goods(_goods(c, block, k % 3 == 0)), Rect2i(cells.position + Vector2i(x, y), Vector2i(2, 2)), c.rng.randi_range(0, 3) * PI / 2.0)


## The part of the offices that juts out of the building (MeatPlant.ANNEX), two ways into it.
func _build_annex(c: MapCanvas, offset: Vector2i) -> void:
	var area: Rect2i = MeatPlant.ANNEX
	area.position += offset
	var block := _block_at(MeatPlant.ANNEX_OF, 1)
	c.fill(area, WallKind.EMPTY)
	c.outline(area.grow(1), WallKind.BRICK)
	c.mark_indoor(area.grow(1))
	MapGenerator.floors.append({"rect": area.grow(1), "kind": KINDS[block.kind]["floor"]})
	for way: Rect2i in MeatPlant.ANNEX_WAYS:
		c.fill(Rect2i(way.position + offset, way.size), WallKind.EMPTY)
		_reserve(c, Rect2i(way.position + offset, way.size).grow(3))
	for entry: Array in MeatPlant.IN_ANNEX:
		var from := area.position + Vector2i(entry[1], entry[2])
		if entry[0] == "m":
			_pile(c, block, Rect2i(from, Vector2i(entry[3], entry[4])))
		else:
			_stand(c, entry[0], Rect2i(from, SpriteBank.thing_size(entry[0])), 0.0)
	_light(Vector2(area.get_center()) + Vector2(0.5, 0.5), KINDS[block.kind]["light"], "tube", c)


## Builds what MeatPlant draws in `block`.
func _build_drawn(c: MapCanvas, block: Block) -> void:
	var from := _upstairs if block.level == 1 else Vector2i.ZERO
	const WALLS := {"i": WallKind.INTERIOR, "#": WallKind.BRICK, "P": WallKind.PALLET, "w": WallKind.WINDOW}
	var things: Array = [] # (after the walls, up against them)
	_drawn(block.level, func(what: String, cells: Rect2i, own: Block, _turned: bool) -> void:
		if own != block:
			return
		cells.position += from
		if WALLS.has(what):
			for cell in MapPieces.rect_cells(cells):
				if c.is_free(cell):
					c.set_kind(cell, WALLS[what])
			if what == "P": # (no locker or chest within reach of who stands there)
				for cell in MapPieces.rect_cells(cells.grow(3)):
					c.touched[cell] = true
		else:
			things.append([what, cells]))
	for thing: Array in things:
		var cells: Rect2i = thing[1]
		if thing[0] != "m":
			_stand_by_walls(c, (thing[0] as String).get_slice(":", 0), cells, int((thing[0] as String).get_slice(":", 1)) * PI / 2.0 if ":" in thing[0] else 0.0)
			continue
		_pile(c, block, cells)
	for thing: Array in things:
		for cell in MapPieces.rect_cells((thing[1] as Rect2i).grow(1)):
			c.kept_clear[cell] = true


## Openings in the upper floor, with nothing on the ground under them: a big one in the middle, hatches in some blocks.
func _plan_holes(c: MapCanvas) -> void:
	if layout.has("drawn"):
		for place: Array in MeatPlant.HOLES:
			var hole := Rect2i(place[0] * SIDE + Vector2i.ONE + place[1], Vector2i(5, 5))
			_holes.append(hole)
			_claim(0, hole.grow(2))
			_claim(1, hole.grow(3))
		return
	var places: Array = layout.get("holes", [])
	if places.is_empty():
		var middle := _all.filter(func(block: Block) -> bool: return block.level == 1 and block.kind == "middle")
		places = [[(middle[0] as Block).tiles, Vector2i(10, 8)]]
		var blocks := _all.filter(func(block: Block) -> bool: return block.level == 1 and block.kind not in ["middle", "garage"])
		c.shuffle(blocks)
		for k in mini(maxi(2, _tiles.size() / 6), blocks.size()):
			places.append([blocks[k].tiles, c.pick([Vector2i(5, 5), Vector2i(4, 6)])])
	places = places.duplicate()
	while not places.is_empty():
		var place: Array = places.pop_front()
		var tiles: Rect2i = place[0]
		var area := Rect2i(tiles.position * SIDE, tiles.size * SIDE).grow(-7)
		var dug := _holes.size()
		for attempt in 80:
			var size: Vector2i = place[1] if c.chance(0.5) else Vector2i(place[1].y, place[1].x)
			var hole := Rect2i(area.position + Vector2i(c.rng.randi_range(0, area.size.x - size.x), c.rng.randi_range(0, area.size.y - size.y)), size)
			if not _unclaimed(0, hole.grow(3)) or not _unclaimed(1, hole.grow(4)) \
					or _all.any(func(block: Block) -> bool: return block.level == 0 and block.area.intersects(hole.grow(2)) and not block.area.encloses(hole.grow(2))):
				continue
			_holes.append(hole)
			_claim(0, hole.grow(2))
			_claim(1, hole.grow(3))
			break
		if _holes.size() == dug and place[1] == Vector2i(10, 8): # (no room for the big one: small ones)
			places.append([tiles, Vector2i(5, 5)])
			places.append([(c.pick(_all.filter(func(block: Block) -> bool: return block.level == 1 and block.kind not in ["middle", "garage"])) as Block).tiles, Vector2i(4, 6)])


## The ways from block to block: a roller door for each tile they stand side by side, and now and
## then a narrow way beside it to the middle.
func _plan_doors(c: MapCanvas) -> void:
	for level in 2:
		for tile in _tiles:
			for way: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
				var a := _block_at(tile, level)
				var b := _block_at(tile + way, level)
				if b == null or a == b:
					continue
				var along := Vector2i(absi(way.y), absi(way.x))
				var corner := tile * SIDE # (the wall is the first line of this tile)
				var beside: bool = c.chance(0.75 if "middle" in [a.kind, b.kind] else 0.3)
				for wide: int in DOORS:
					if _door(c, a, b, corner, along, way, wide, beside):
						break
				if beside:
					_door(c, a, b, corner, along, way, SIDE_DOOR)


func _door(c: MapCanvas, a: Block, b: Block, corner: Vector2i, along: Vector2i, way: Vector2i, wide: int, at_end := false) -> bool:
	for depth in [5, 3, 2]:
		for attempt in 40:
			var last := SIDE - 3 - wide
			var first: Vector2i = corner + along * (c.pick([3, last]) if at_end else c.rng.randi_range(3, last)) # (at an end there is room for another beside it)
			var one: Vector2i = first - way.abs() * depth
			var other: Vector2i = first + along * (wide - 1) + way.abs() * depth
			var room := Rect2i(one, other - one + Vector2i.ONE)
			if not _unclaimed(a.level, room.grow(1)):
				continue
			var cells: Array[Vector2i] = []
			for k in wide:
				cells.append(first + along * k)
			_doors.append({"a": a, "b": b, "cells": cells, "along": along, "wide": wide > SIDE_DOOR})
			_claim(a.level, room)
			return true
	return false


# --- Building it --------------------------------------------------------------------------------------

func _draw_floor(c: MapCanvas, level: int) -> void:
	var from := _upstairs if level == 1 else Vector2i.ZERO
	for block in _all:
		if block.level != level:
			continue
		var own: Dictionary = KINDS[block.kind]
		c.outline(block.area.grow(1), WallKind.BRICK)
		for part in _around_holes(block.area.grow(1), level):
			MapGenerator.floors.append({"rect": part, "kind": own["floor"]})
		if own.has("look"):
			for kind: int in [WallKind.BRICK, WallKind.INTERIOR]:
				MapGenerator.wall_looks.append([block.area.grow(1), kind, own["look"]])
	for door: Dictionary in _doors:
		if door["a"].level != level:
			continue
		var cells: Array = door["cells"]
		var along: Vector2i = door["along"]
		var across := Vector2i(along.y, along.x)
		var with_pallet: bool = not door["wide"] and c.chance(0.6)
		for cell: Vector2i in cells:
			c.set_kind(cell, WallKind.PALLET if with_pallet else WallKind.EMPTY)
		var one: Vector2i = cells[0] - across * 4
		_reserve(c, Rect2i(one, cells[-1] + across * 4 - one + Vector2i.ONE))
		if door["wide"]:
			MapGenerator.add_thing(c, "door_sill_%d" % cells.size(), _middle_of(cells) * Rules.CELL_SIZE, 0.0 if along.x != 0 else PI / 2.0)


## `area` in pieces that leave the openings of the upper floor out: through them one sees the ground.
func _around_holes(area: Rect2i, level: int) -> Array[Rect2i]:
	var parts: Array[Rect2i] = [area]
	if level == 0:
		return parts
	for under in _holes:
		var hole := Rect2i(under.position + _upstairs, under.size)
		var left: Array[Rect2i] = []
		for part in parts:
			if not part.intersects(hole):
				left.append(part)
				continue
			for piece: Rect2i in [Rect2i(part.position, Vector2i(part.size.x, hole.position.y - part.position.y)),
					Rect2i(part.position.x, hole.position.y, hole.position.x - part.position.x, hole.size.y),
					Rect2i(hole.end.x, hole.position.y, part.end.x - hole.end.x, hole.size.y),
					Rect2i(part.position.x, hole.end.y, part.size.x, part.end.y - hole.end.y)]:
				if piece.has_area():
					left.append(piece)
		parts = left
	return parts


static func _middle_of(cells: Array) -> Vector2:
	return (Vector2(cells[0]) + Vector2(cells[-1]) + Vector2.ONE) / 2.0


## An opening one can jump down through: a striped rim, railings at its corners.
func _open_hole(c: MapCanvas, hole: Rect2i) -> void:
	_reserve(c, hole.grow(4))
	c.fill(hole, WallKind.AIR)
	var lying := hole.size != Vector2i(5, 5) and hole.size != Vector2i(4, 6) and hole.size != Vector2i(10, 8)
	var size := Vector2i(hole.size.y, hole.size.x) if lying else hole.size
	MapGenerator.add_thing(c, "hatch_rim_%dx%d" % [size.x, size.y], (Vector2(hole.position) + Vector2(hole.size) / 2.0) * Rules.CELL_SIZE, PI / 2.0 if lying else 0.0)
	var round := hole.grow(1)
	var last := round.end - Vector2i.ONE
	for side: Array in [[round.position, Vector2i.RIGHT, hole.size.x], [Vector2i(last.x, round.position.y), Vector2i.DOWN, hole.size.y],
			[last, Vector2i.LEFT, hole.size.x], [Vector2i(round.position.x, last.y), Vector2i.UP, hole.size.y]]:
		for k in (2 if side[2] < 8 else 5):
			c.set_kind(side[0] + side[1] * k, WallKind.RAILING)


## A small room that juts out of the garage, wide open to it, with the gate at its far end.
func _build_porch(c: MapCanvas, gate: Array, offset: Vector2i) -> void:
	var out: Vector2i = gate[1]
	var middle: Vector2i = gate[2] + offset
	var size := _porch_size()
	var room := Room.new()
	room.area = _porch(gate)
	room.area.position += offset
	room.level = 1
	c.fill(room.area, WallKind.EMPTY)
	c.outline(room.area.grow(1), WallKind.BRICK)
	c.mark_indoor(room.area.grow(1))
	MapGenerator.floors.append({"rect": room.area.grow(1), "kind": "parking"})
	var along := Vector2i(absi(out.y), absi(out.x))
	var way: Array = []
	for k in PORCH_WAY:
		way.append(middle + along * (k - PORCH_WAY / 2))
		c.set_kind(way[-1], WallKind.EMPTY)
	_reserve(c, _before(middle, out, PORCH_WAY + 2, 6))
	MapGenerator.add_thing(c, "door_sill_12", _middle_of(way) * Rules.CELL_SIZE, 0.0 if along.x != 0 else PI / 2.0)
	_ramp(c, out, middle + out * (size.y + 1))
	if layout.has("drawn"): # (goods in the corners on both sides of the ramp)
		for side: int in [-1, 1]:
			var one := middle + out * size.y + along * side * (RAMP.x / 2 + 2)
			var other := middle + out * (size.y - 3) + along * side * (size.x / 2)
			_pile(c, gate[0], Rect2i(one.min(other), (one - other).abs() + Vector2i.ONE))
	for look: String in ["empty_pallets", "drums", "gas_bottles"]:
		_by_the_wall(c, room, look, true)
	for back: Vector2i in [out, -out]:
		MapGenerator.decor.append(["camera", (Vector2(middle + out * (size.y / 2)) + Vector2(0.5, 0.5) + Vector2(along) * (size.x / 2.0 - 0.3) * (1 if back == out else -1)) * Rules.CELL_SIZE,
			(-Vector2(along) * (1 if back == out else -1) + Vector2(out) * 0.6).normalized()])


## A garage door with its ramp from the street, between two low walls, a lamp turning on each.
func _ramp(c: MapCanvas, out: Vector2i, middle: Vector2i) -> void:
	var along := Vector2i(-out.y, out.x)
	var first := middle - along * (Rules.GATE_WIDTH / 2)
	for k in Rules.GATE_WIDTH:
		c.set_kind(first + along * k, WallKind.GATE)
	c.set_kind(first - along, WallKind.GATE_SWITCH)
	_reserve(c, _before(middle, out, RAMP.x + 4, RAMP.y + 5))
	MapGenerator.add_thing(c, "ramp", (Vector2(middle) + Vector2(0.5, 0.5) - Vector2(out) * (RAMP.y / 2.0 + 0.5)) * Rules.CELL_SIZE, Vector2.UP.angle_to(Vector2(out)))
	for side: int in [-1, 1]:
		var foot := middle + along * side * (RAMP.x / 2 + 1)
		for k in range(1, 6):
			c.set_kind(foot - out * k, WallKind.BRICK)
		MapGenerator.decor.append(["beacon", (Vector2(foot - out * 5) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE, ORANGE])
	MapGenerator.decor.append(["lamp", (Vector2(middle - out * 7) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE, PALE, "tube", "steady"])


# --- What stands in the blocks -------------------------------------------------------------------------------

func _furnish_floor(c: MapCanvas, level: int) -> void:
	var before := MapGenerator.free_pieces.size()
	for block in _all:
		if block.level == level:
			_furnish_block(c, block)
	for piece: Dictionary in MapGenerator.free_pieces.slice(before): # what goes on in or on it
		if piece.has("look"):
			_life_of(c, piece)


func _furnish_block(c: MapCanvas, block: Block) -> void:
	var own: Dictionary = KINDS[block.kind]
	var tiles := block.tiles.size.x * block.tiles.size.y
	var room := Room.new()
	room.area = block.area
	room.level = block.level
	var drawn: bool = layout.has("drawn")
	if drawn:
		_build_drawn(c, block)
	elif block.kind == "middle":
		_pillars(c, block)
	var sets: Array = own["sets"].duplicate() if not drawn else []
	for name: String in sets:
		if not _place_set(c, block, SETS[name]["rows"], SETS[name].get("things", {})) and name == "rails": # (no meat block without meat)
			for k in 3:
				_place_set(c, block, SETS["rail"]["rows"], SETS["rail"]["things"])
	if tiles > 1 and block.kind != "middle" and not drawn:
		c.shuffle(sets)
		for name: String in sets.slice(0, 2):
			_place_set(c, block, SETS[name]["rows"], SETS[name].get("things", {}))
	var loops := LOOPS.duplicate()
	c.shuffle(loops)
	loops = loops.filter(func(rows: Array) -> bool: return not rows.any(func(row: String) -> bool: return "#" in row) or block.kind != "middle" and c.chance(0.3))
	for k in 0 if drawn else roundi(own["loops"] * tiles * 1.15 + 0.3):
		_place_set(c, block, loops[k % loops.size()], {})
	for turn in tiles:
		for look: String in own["by_wall"]:
			_by_the_wall(c, room, look, c.chance(0.5))
	var spills := SPILLS.keys()
	for k in own.get("spills", 0) * tiles:
		if c.chance(0.55): # (long dry: only the mark is left)
			_lay_down(c, block, c.pick(["dried_chemical", "dried_chemical_2", "dried_chemical_3"]))
		else:
			_spill(c, block, c.pick(spills))
	for turn in tiles:
		for look: String in own["loose"]:
			if c.chance(0.6):
				_drop(c, look, block.area.grow(-2), 2)
		for look: String in own["flats"]:
			_lay_down(c, block, look)
	for k in 3 * tiles: # (old dirt; water where the roof or a pipe leaks)
		_lay_down(c, block, c.pick(["grime_1", "grime_2", "grime_3"]))
	if c.chance(0.4):
		_lay_down(c, block, "puddle_water")
	if not drawn:
		_fill_wide_places(c, block)
	c.place_against_wall(block.area, WallKind.LOCKER, 2)
	if tiles > 1 or c.chance(0.5):
		c.place_against_wall(block.area, WallKind.LOCKER, 2)
	_lamps(c, block, own["light"])
	_on_the_walls(c, block)


## Four pillars hold up the floor over the middle, a lamp turning on some.
func _pillars(c: MapCanvas, block: Block) -> void:
	for x: float in [0.27, 0.73]:
		for y: float in [0.27, 0.73]:
			var spot := Rect2i(block.area.position + Vector2i((Vector2(block.area.size) * Vector2(x, y)).round()), Vector2i(2, 2))
			for shift: Vector2i in [Vector2i.ZERO, Vector2i(3, 0), Vector2i(0, 3), Vector2i(-3, 0), Vector2i(0, -3), Vector2i(5, 5), Vector2i(-5, -5)]:
				var here := Rect2i(spot.position + shift, spot.size)
				if c.is_empty(here.grow(2)):
					c.fill(here, WallKind.BRICK)
					if (x < 0.5) == (y < 0.5):
						MapGenerator.decor.append(["beacon", Vector2(here.get_center()) * Rules.CELL_SIZE, RED if block.level == 0 else ORANGE])
					break


## Puts an arrangement somewhere in the block, turned at random, with room to run round it. False if
## it does not fit anywhere.
func _place_set(c: MapCanvas, block: Block, rows: Array, things: Dictionary) -> bool:
	var size := Vector2i((rows[0] as String).length(), rows.size())
	var turns: Array = [0, 1, 2, 3]
	c.shuffle(turns)
	for margin in [3, 2]:
		for turn: int in turns:
			var box := size if turn % 2 == 0 else Vector2i(size.y, size.x)
			var spot := c.find_spot(box, block.area.grow(-margin), margin, 30)
			if spot.has_area():
				_build_set(c, block, Frame.new(spot.position, size, turn, c.chance(0.5)), rows, things)
				return true
	return false


func _build_set(c: MapCanvas, block: Block, frame: Frame, rows: Array, things: Dictionary) -> void:
	var stand: Array = [] # [look, rect as the frame sees it, turn]
	for y in rows.size():
		for x in (rows[y] as String).length():
			var key: String = rows[y][x]
			var at := Vector2i(x, y)
			if key in " .":
				continue
			var look := ""
			if things.has(key):
				look = things[key]
				if look in LOWER and not c.chance(TALL): # (low goods as wide as it)
					for across in range(0, SpriteBank.thing_size(look).x, 2):
						stand.append([_square_goods(_goods(c, block, false)), Rect2(Vector2(at) + Vector2(across, 0), Vector2(2, 2)), 0])
					continue
			elif key == "m":
				look = _goods(c, block, false)
			elif key == "M":
				look = _goods(c, block, true)
			else:
				c.set_kind(frame.cell(at), MapCanvas.STAMP_KINDS[key])
				continue
			var turn := int(look.get_slice(":", 1)) if ":" in look else 0
			look = look.get_slice(":", 0)
			var size := SpriteBank.thing_size(look)
			if key in "mM" and size != Vector2i(2, 2): # (goods are two cells each way)
				look = "crate_big" if key == "m" else "load_tall"
				size = Vector2i(2, 2)
				turn = 0
			stand.append([look, Rect2(Vector2(at), Vector2(size if turn % 2 == 0 else Vector2i(size.y, size.x))), turn])
	for item: Array in stand:
		var rect: Rect2 = item[1]
		_stand_by_walls(c, item[0], frame.rect(Rect2i(rect)), frame.turned(item[2] * PI / 2.0))
	for cell in MapPieces.rect_cells(frame.rect(Rect2i(Vector2i.ZERO, frame.size)).grow(1)):
		c.kept_clear[cell] = true # (one runs through and round it)
	for y in rows.size():
		for x in (rows[y] as String).length():
			if rows[y][x] == "P": # no locker or chest within reach of who stands at a pallet
				for cell in MapPieces.rect_cells(Rect2i(frame.cell(Vector2i(x, y)), Vector2i.ONE).grow(3)):
					c.touched[cell] = true


## Goods of the block: low ones, or if `high` now and then a pile one does not look over.
func _goods(c: MapCanvas, block: Block, high: bool) -> String:
	var own: Dictionary = KINDS[block.kind]
	return c.pick(own["high" if high and c.chance(TALL_MIDDLE if block.kind == "middle" else TALL) else "goods"])


## `look` if it takes two cells each way, else a crate that does.
static func _square_goods(look: String) -> String:
	look = look.get_slice(":", 0)
	return look if SpriteBank.thing_size(look) == Vector2i(2, 2) else "crate_big"


## Puts `look` onto the cells `rect`, moved up against the thin walls right beside it.
static func _stand_by_walls(c: MapCanvas, look: String, rect: Rect2i, turn: float) -> void:
	var shift := Vector2.ZERO
	for way in MapCanvas.DIRECTIONS:
		if MapPieces.rect_cells(Rect2i(rect.position + way, rect.size)).any(func(cell: Vector2i) -> bool: return not rect.has_point(cell) and c.get_kind(cell) == WallKind.INTERIOR):
			shift += Vector2(way) * (Rules.CELL_SIZE - WallKind.thickness(WallKind.INTERIOR)) / 2.0
	MapGenerator.add_thing(c, look, (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Rules.CELL_SIZE + shift, turn)


func _lay_down(c: MapCanvas, block: Block, look: String) -> void:
	if look == "puddle_water":
		look = c.pick(["puddle_water", "puddle_water_2", "puddle_water_3", "dried_water", "dried_water_2"])
	if look == "cables":
		look = c.pick(["cables", "cables_2", "cables_3", "cables_4", "cables_5", "cables_6", "cables_7"])
	var size := SpriteBank.thing_size(look)
	var turns := c.rng.randi_range(0, 3)
	var box := size if turns % 2 == 0 else Vector2i(size.y, size.x)
	for attempt in 30:
		var spot := Rect2i(block.area.position + Vector2i(c.rng.randi_range(1, block.area.size.x - box.x - 1), c.rng.randi_range(1, block.area.size.y - box.y - 1)), box)
		if MapPieces.rect_cells(spot).all(func(cell: Vector2i) -> bool: return c.is_free(cell)):
			MapGenerator.add_thing(c, look, (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE, turns * PI / 2.0)
			if look in ["drain", "manhole", "gully"] and (block.kind in ["chemicals", "drugs", "machines"] or c.chance(0.4)):
				_fumes(spot, Color(0.55, 0.9, 0.45) if block.kind in ["chemicals", "drugs"] else Color(0.8, 0.84, 0.86))
			return


## Something has run out: it smokes.
func _spill(c: MapCanvas, block: Block, look: String) -> void:
	var before := MapGenerator.flats.size()
	_lay_down(c, block, look)
	if MapGenerator.flats.size() > before:
		var at: Vector2 = MapGenerator.flats[-1]["at"]
		MapGenerator.decor.append(["fumes", at, SPILLS[look], Vector2(SpriteBank.thing_size(look)) * 10.0])


func _fumes(spot: Rect2i, color: Color) -> void:
	MapGenerator.decor.append(["fumes", (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE, color, Vector2(spot.size) * 10.0])


## Where much floor is left empty, more goods (in the middle less: it is to be open).
func _fill_wide_places(c: MapCanvas, block: Block) -> void:
	var margin := 6 if block.kind == "middle" else 3
	for attempt in 40 * block.tiles.size.x * block.tiles.size.y:
		var spot := c.find_spot(Vector2i(4, 2) if attempt % 2 else Vector2i(2, 4), block.area.grow(-4), margin, 1)
		if not spot.has_area():
			continue
		for k in 2:
			var look := _square_goods(_goods(c, block, (k + attempt) % 3 == 0))
			var step := Vector2i(2, 0) if attempt % 2 else Vector2i(0, 2)
			_stand(c, look, Rect2i(spot.position + step * k, Vector2i(2, 2)), c.rng.randi_range(0, 3) * PI / 2.0)


## Tubes in even rows under the ceiling, most of them in order.
func _lamps(c: MapCanvas, block: Block, color: Color) -> void:
	var count := block.tiles.size * 2
	for y in count.y:
		for x in count.x:
			var at := Vector2(block.area.position) + Vector2(block.area.size) * (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(count)
			var free := Vector2i(at.floor())
			for ring in 4: # (not inside a wall)
				if c.is_free(free):
					break
				free = Vector2i(at.floor()) + (c.pick(MapCanvas.DIRECTIONS) as Vector2i) * (ring + 1)
			if c.is_free(free):
				_light(Vector2(free) + Vector2(0.5, 0.5), color, "tube", c)


## Cameras in the corners, a screen or a torn wire where it suits the block.
func _on_the_walls(c: MapCanvas, block: Block) -> void:
	var size := float(Rules.CELL_SIZE)
	var corners := [[Vector2(block.area.position), Vector2(1, 1)], [Vector2(block.area.end.x, block.area.position.y), Vector2(-1, 1)],
		[Vector2(block.area.end), Vector2(-1, -1)], [Vector2(block.area.position.x, block.area.end.y), Vector2(1, -1)]]
	c.shuffle(corners)
	for k in (2 if block.kind in ["middle", "garage", "porter", "hidden", "security"] else 1 if c.chance(0.5) else 0):
		MapGenerator.decor.append(["camera", corners[k][0] * size + corners[k][1] * 5.0, corners[k][1].normalized()])
	var here := {"security": ["screen", "screen", "screen", "screen"], "electronics": ["screen", "wire", "wire", "wire"], "machines": ["wire", "wire", "beacon"], "porter": ["screen"],
		"office": ["screen"], "guns": ["wire"], "chemicals": ["beacon", "wire"], "meat": ["beacon"], "drugs": ["wire", "beacon"], "packing": ["screen", "beacon"], "dispatch": ["screen", "beacon"],
		"workshop": ["wire", "wire"], "storage": ["wire"]}
	for what: String in here.get(block.kind, []):
		for attempt in 20:
			var back: Vector2i = c.pick(MapCanvas.DIRECTIONS)
			var along := Vector2i(absi(back.y), absi(back.x))
			var cell := block.area.position + along * c.rng.randi_range(3, (block.area.size.x if along.x != 0 else block.area.size.y) - 4)
			if back.x > 0:
				cell.x = block.area.end.x - 1
			elif back.y > 0:
				cell.y = block.area.end.y - 1
			if not c.is_free(cell) or c.get_kind(cell + back) != WallKind.BRICK or c.get_kind(cell + back + along) != WallKind.BRICK or c.get_kind(cell + back - along) != WallKind.BRICK:
				continue
			var at := (Vector2(cell) + Vector2(0.5, 0.5) + Vector2(back) * 0.5) * size
			if what == "beacon":
				MapGenerator.decor.append(["beacon", at - Vector2(back) * 4.0, RED if c.chance(0.5) else ORANGE])
			else:
				MapGenerator.decor.append([what, at, -Vector2(back)])
			break


## What blinks, smokes or sparks on a thing.
func _life_of(c: MapCanvas, piece: Dictionary) -> void:
	var look: String = piece["look"]
	var at: Vector2 = piece["position"]
	if look.begins_with("server_rack"):
		MapGenerator.decor.append(["leds", at])
	elif look.begins_with("forklift") and c.chance(0.5):
		MapGenerator.decor.append(["beacon", at + Vector2(0, -20).rotated(piece["rotation"]), ORANGE])
	elif look.begins_with("still") or look.begins_with("reactor"):
		MapGenerator.decor.append(["fumes", at, Color(0.7, 0.95, 0.6), Vector2(20, 12)])
	elif look.begins_with("boiler_big"):
		MapGenerator.decor.append(["fumes", at, Color(0.86, 0.88, 0.9), Vector2(24, 24)])


## What is shut in between things on the upper floor is filled up: nobody could get there. (The
## lower one goes through MapCanvas.finish().)
func _fill_pockets(c: MapCanvas, area: Rect2i) -> void:
	var labelled := c._label_regions()
	var labels: PackedInt32Array = labelled[0]
	var counts := {}
	for cell in MapPieces.rect_cells(area):
		var label := labels[MapGenerator.index(cell.x, cell.y)]
		if label >= 0:
			counts[label] = counts.get(label, 0) + 1
	var main: int = counts.keys().reduce(func(best: int, label: int) -> int: return label if counts[label] > counts[best] else best, counts.keys()[0])
	for cell in MapPieces.rect_cells(area):
		var label := labels[MapGenerator.index(cell.x, cell.y)]
		if label >= 0 and label != main and c.get_kind(cell) == WallKind.EMPTY:
			c.set_kind(cell, WallKind.FURNITURE)


# --- What a match needs --------------------------------------------------------------------------------------

func _objectives(c: MapCanvas, level: int) -> void:
	var tiles := _tiles.duplicate()
	c.shuffle(tiles)
	var from := _upstairs if level == 1 else Vector2i.ZERO
	var below := ceili(Rules.GENERATOR_COUNT / 2.0)
	var wanted := below if level == 0 else Rules.GENERATOR_COUNT - MapGenerator.count_generators(c.grid)
	var chosen: Array[Block] = []
	var outer: Array[Vector2i] = tiles.filter(func(tile: Vector2i) -> bool: return _block_at(tile, level).kind != "middle")
	for unlike in [true, false]: # one to a block as long as there are enough, none in the middle: its doors are the others'
		for tile in _spread(outer, outer.size()):
			var block := _block_at(tile, level)
			if wanted <= 0 or unlike and block in chosen:
				continue
			var here := _in_block(tile, block, from).grow(-1)
			for attempt in 4:
				var part := Rect2i(here.position + Vector2i(c.rng.randi_range(0, 14), c.rng.randi_range(0, 14)), Vector2i(20, 20)).intersection(here)
				if _place_generator(c, part):
					chosen.append(block)
					wanted -= 1
					break
	c.shuffle(tiles)
	var hooks := maxi(4, tiles.size() / 2)
	for tile in _spread(tiles, tiles.size()):
		var here := _in_block(tile, _block_at(tile, level), from)
		if hooks > 0 and (c.chance(0.6) and against_wall(c, here, WallKind.HOOK) or c.place_rect(Vector2i.ONE, here, WallKind.HOOK, 2).has_area()):
			hooks -= 1
	c.shuffle(tiles)
	var count := option("chests", Rules.CHEST_COUNT)
	var chests := (count + 1) / 2 if level == 0 else count - (count + 1) / 2
	for tile in _spread(tiles, tiles.size()):
		if chests > 0 and against_wall(c, _in_block(tile, _block_at(tile, level), from), WallKind.CHEST):
			chests -= 1
	if level == 0:
		c.shuffle(tiles)
		for tile in tiles:
			if c.place_rect(Vector2i.ONE, _tile_rect(tile).grow(-6), WallKind.HATCH, 2).has_area():
				break


## The part of `tile` that is in the block, on its floor.
static func _in_block(tile: Vector2i, block: Block, from: Vector2i) -> Rect2i:
	var rect := _tile_rect(tile)
	return Rect2i(rect.position + from, rect.size).intersection(block.area)


## Some of the roller doors are shut (SHUT), each until the generator in one of the two blocks it is
## between is done; every block keeps a wide door open and can be reached without the shut ones.
func finish_levels(c: MapCanvas, options: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([c.match_seed, options.get("plan", 0), "doors"])
	var powered: Array = [] # [block, a cell of its generator]
	for block in _all:
		for cell in MapPieces.rect_cells(block.area):
			if c.get_kind(cell) == WallKind.GENERATOR:
				powered.append([block, cell])
				break
	var wide := _doors.filter(func(door: Dictionary) -> bool: return door["wide"])
	var left := roundi(wide.size() * SHUT)
	for round in DOORS_A_GENERATOR:
		for item: Array in powered:
			if left <= 0:
				break
			var here := wide.filter(func(door: Dictionary) -> bool: return not door.has("generator") and item[0] in [door["a"], door["b"]])
			while not here.is_empty():
				var alone := here.filter(func(door: Dictionary) -> bool: return not _has_side_door(door)) # (those that matter more)
				var door: Dictionary = alone[dice.randi() % alone.size()] if not alone.is_empty() else here[dice.randi() % here.size()]
				here.erase(door)
				door["generator"] = item[1]
				if _has_open_door(door["a"]) and _has_open_door(door["b"]) and _all_reached():
					left -= 1
					break
				door.erase("generator")
	for door: Dictionary in wide:
		MapGenerator.rollers.append({"cells": door["cells"], "generator": door.get("generator", Vector2i(-1, -1))})
		if door.has("generator"):
			for cell: Vector2i in door["cells"]:
				c.set_kind(cell, WallKind.ROLLER)


func _has_open_door(block: Block) -> bool:
	return _doors.any(func(door: Dictionary) -> bool: return door["wide"] and not door.has("generator") and block in [door["a"], door["b"]])


## True if there is a narrow way beside it that is always open.
func _has_side_door(door: Dictionary) -> bool:
	return _doors.any(func(other: Dictionary) -> bool: return not other["wide"] and other["a"] == door["a"] and other["b"] == door["b"])


## True if every block can be reached with the doors shut that have a "generator", without going over
## the other floor (nobody would think of it, and the bots don't).
func _all_reached() -> bool:
	var ways := {} # block -> those it leads to
	for block in _all:
		ways[block] = []
	for door: Dictionary in _doors:
		if not door.has("generator"):
			ways[door["a"]].append(door["b"])
			ways[door["b"]].append(door["a"])
	var seen := {}
	for level in 2:
		var queue: Array = [_all.filter(func(block: Block) -> bool: return block.level == level)[0]]
		seen[queue[0]] = true
		while not queue.is_empty():
			for next: Block in ways[queue.pop_back()]:
				if not seen.has(next):
					seen[next] = true
					queue.append(next)
	return seen.size() == _all.size()
