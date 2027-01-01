class_name MeatPlant
extends RefCounted
## The Gideon Mouse Plant tile by tile, after the plan of the Gideon Meat Plant: what stands where, on both
## floors, for WarehouseTheme (layout "drawn").
##
## An entry of a tile is [what, x, y, across, down] in cells from the tile's first free one (there are 29
## each way, 28 in the last row and column):
## - "m": goods of the block, an even number of cells each way, nearly all of them low;
## - "i" a thin wall, "#" bricks, "P" a pallet (three cells, with something at both ends), "w" a window to vault (two cells);
## - anything else is a thing (things.json) with its first cell there, "name:1" turned by a quarter.
## Between two things there are three free cells or more, or none.

const BELOW := {
	# The reactors along the outer walls, open where one drops down through the floor above.
	Vector2i(0, 0): [["reactor", 0, 0], ["reactor", 4, 0], ["reactor", 8, 0], ["reactor", 12, 0], ["reactor", 16, 0], ["m", 0, 8, 2, 14],
		["m", 21, 13, 4, 4], ["P", 22, 17, 1, 3], ["m", 12, 20, 12, 4], ["P", 9, 20, 3, 1], ["m", 5, 20, 4, 2]],
	Vector2i(1, 0): [["m", 5, 5, 2, 6], ["still_copper", 22, 7], ["still_steel", 22, 10], ["P", 22, 13, 1, 3], ["m", 22, 16, 2, 2],
		["lab_table", 5, 22], ["P", 9, 22, 3, 1], ["lab_table", 12, 22], ["lab_table", 16, 22], ["m", 23, 22, 4, 4]],
	# Four heaps.
	Vector2i(2, 0): [["m", 5, 5, 8, 4], ["P", 13, 6, 3, 1], ["m", 16, 5, 8, 4], ["m", 5, 17, 8, 6], ["P", 13, 19, 3, 1], ["m", 16, 17, 8, 6]],
	Vector2i(3, 0): [["m", 4, 23, 6, 2], ["P", 10, 23, 3, 1], ["m", 13, 23, 6, 2]],
	# A room in the room, an L of wall in it.
	Vector2i(0, 1): [["i", 5, 5, 8, 1], ["P", 13, 5, 3, 1], ["i", 16, 5, 9, 1], ["i", 5, 6, 1, 7], ["i", 5, 17, 1, 8], ["i", 24, 6, 1, 8], ["w", 24, 14, 1, 2], ["i", 24, 16, 1, 9],
		["i", 6, 24, 10, 1], ["P", 16, 24, 3, 1], ["i", 19, 24, 5, 1], ["#", 11, 12, 1, 8], ["#", 12, 19, 5, 1], ["transformer", 18, 9], ["pump", 13, 17]],
	Vector2i(1, 1): [["m", 4, 5, 8, 2], ["P", 12, 5, 3, 1], ["m", 15, 5, 6, 2], ["m", 4, 22, 8, 2], ["P", 12, 22, 3, 1], ["m", 15, 21, 8, 2]],
	Vector2i(2, 1): [["m", 5, 10, 2, 12], ["m", 22, 7, 2, 6], ["P", 22, 13, 1, 3], ["m", 22, 16, 2, 6]],
	# A long row across it with one way through, the meat on its rails behind.
	Vector2i(3, 1): [["m", 6, 0, 4, 12], ["m", 6, 16, 4, 13], ["m", 24, 5, 4, 18], ["meat_rail", 15, 7], ["P", 21, 7, 3, 1], ["meat_rail", 15, 13], ["meat_rail", 15, 20], ["P", 21, 20, 3, 1]],
	Vector2i(0, 2): [["m", 0, 4, 2, 20], ["m", 11, 6, 6, 2], ["P", 17, 6, 3, 1], ["m", 20, 4, 4, 8], ["m", 6, 22, 7, 2], ["P", 13, 22, 3, 1], ["m", 16, 22, 8, 2]],
	Vector2i(1, 2): [["m", 3, 3, 8, 4], ["P", 11, 4, 3, 1], ["m", 14, 3, 6, 4], ["m", 25, 11, 2, 6], ["m", 3, 21, 10, 4], ["P", 13, 22, 3, 1], ["m", 16, 22, 8, 4]],
	# What is left of a room: its corners, and a booth.
	Vector2i(2, 2): [["i", 6, 5, 9, 1], ["i", 6, 6, 1, 5], ["P", 15, 5, 3, 1], ["m", 18, 5, 2, 2], ["i", 24, 5, 1, 7], ["i", 19, 12, 6, 1],
		["i", 19, 17, 6, 1], ["i", 24, 18, 1, 7], ["i", 19, 25, 6, 1], ["i", 6, 21, 10, 1], ["P", 16, 21, 3, 1], ["m", 19, 21, 2, 2]],
	Vector2i(3, 2): [["i", 4, 4, 1, 11], ["i", 9, 4, 9, 1], ["P", 18, 4, 3, 1], ["i", 21, 4, 4, 1], ["i", 24, 5, 1, 7], ["w", 24, 12, 1, 2], ["i", 24, 14, 1, 7], ["i", 7, 21, 5, 1], ["P", 12, 21, 3, 1],
		["i", 15, 21, 10, 1], ["i", 4, 19, 1, 6], ["i", 4, 25, 7, 1], ["rack_cold:1", 7, 9]],
	# A broken up room of walls, open to the hole above it.
	Vector2i(0, 3): [["i", 6, 7, 1, 17], ["i", 6, 24, 9, 1], ["P", 15, 24, 3, 1], ["m", 18, 24, 2, 2], ["i", 13, 3, 12, 1], ["i", 21, 4, 1, 6], ["P", 21, 10, 1, 3], ["m", 21, 13, 4, 6]],
	# A square room round a pillar.
	Vector2i(1, 3): [["i", 7, 7, 7, 1], ["w", 14, 7, 2, 1], ["i", 16, 7, 7, 1], ["i", 7, 8, 1, 8], ["i", 7, 20, 1, 3], ["i", 7, 23, 7, 1], ["P", 14, 23, 3, 1], ["i", 17, 23, 6, 1], ["i", 22, 8, 1, 3],
		["P", 22, 11, 1, 3], ["i", 22, 14, 1, 9], ["#", 14, 14, 2, 2], ["gun_crate", 10, 11], ["gun_crate_open", 17, 19]],
	Vector2i(2, 3): [["m", 3, 4, 4, 2], ["P", 7, 4, 3, 1], ["m", 10, 4, 4, 2], ["m", 22, 4, 4, 2], ["m", 4, 15, 2, 8], ["m", 23, 15, 2, 8]],
	# The washroom, the way down behind it.
	Vector2i(3, 3): [["i", 4, 8, 6, 1], ["P", 10, 8, 3, 1], ["i", 13, 8, 7, 1], ["shower", 5, 9], ["shower", 8, 9], ["shower", 15, 9], ["shower", 18, 9], ["shower:2", 5, 7], ["shower:2", 8, 7],
		["shower:2", 15, 7], ["shower:2", 18, 7], ["i", 5, 14, 13, 1], ["i", 5, 15, 1, 5], ["i", 17, 15, 1, 4], ["P", 17, 19, 1, 3], ["i", 17, 22, 1, 6], ["i", 5, 24, 1, 4],
		["i", 10, 15, 1, 3], ["i", 14, 15, 1, 3], ["toilet", 7, 15], ["toilet", 12, 15], ["toilet", 15, 15]],
}

const ABOVE := {
	# The furnaces, and the shaft down.
	Vector2i(0, 0): [["boiler_big", 0, 0], ["boiler_big", 4, 0], ["boiler_big", 8, 0], ["boiler_big", 12, 0], ["boiler_big", 16, 0], ["P", 20, 4, 3, 1], ["m", 23, 3, 2, 2],
		["transformer", 0, 11], ["transformer", 3, 11], ["m", 0, 21, 4, 4], ["m", 10, 21, 4, 2], ["P", 14, 21, 3, 1], ["m", 17, 21, 6, 2]],
	Vector2i(1, 0): [["m", 6, 7, 2, 8], ["m", 6, 23, 4, 2], ["P", 10, 23, 3, 1], ["m", 13, 23, 6, 2], ["m", 23, 8, 2, 4]],
	Vector2i(2, 0): [["conveyor", 6, 4], ["conveyor", 12, 4], ["conveyor", 18, 4], ["m", 6, 6, 18, 2], ["m", 6, 17, 6, 6], ["P", 12, 19, 3, 1], ["m", 15, 17, 8, 6]],
	Vector2i(3, 0): [["m", 4, 23, 4, 2], ["P", 8, 23, 3, 1], ["m", 11, 23, 6, 2]],
	Vector2i(0, 1): [["m", 0, 4, 2, 20], ["m", 7, 7, 6, 4], ["P", 13, 8, 3, 1], ["m", 16, 7, 6, 4], ["m", 7, 18, 6, 4], ["P", 13, 19, 3, 1], ["m", 16, 18, 6, 4], ["m", 24, 13, 2, 3]],
	Vector2i(1, 1): [["m", 4, 3, 4, 2], ["P", 8, 3, 3, 1], ["m", 11, 3, 4, 2], ["m", 7, 22, 10, 2], ["P", 17, 22, 3, 1], ["m", 20, 22, 2, 2]],
	Vector2i(2, 1): [["m", 4, 4, 2, 4], ["m", 23, 11, 2, 4], ["m", 3, 24, 4, 2], ["P", 7, 24, 3, 1], ["m", 10, 24, 4, 2]],
	# The lorries, a horseshoe of goods beside the one.
	Vector2i(3, 1): [["m", 4, 7, 10, 4], ["m", 4, 11, 4, 8], ["m", 4, 19, 10, 4], ["P", 14, 9, 3, 1], ["P", 14, 19, 3, 1], ["lorry_open", 17, 8]],
	Vector2i(0, 2): [["lorry_open", 8, 8], ["P", 13, 9, 3, 1], ["lorry_white", 16, 8], ["m", 16, 20, 4, 4], ["m", 23, 24, 4, 2]],
	Vector2i(1, 2): [["m", 6, 9, 4, 16], ["P", 10, 23, 3, 1], ["m", 13, 23, 8, 2]],
	Vector2i(2, 2): [["m", 6, 11, 6, 6], ["P", 12, 13, 3, 1], ["m", 15, 11, 6, 4], ["P", 19, 15, 1, 3], ["m", 19, 18, 6, 4], ["m", 4, 23, 4, 4], ["forklift_yellow", 13, 23], ["forklift_red", 16, 23]],
	Vector2i(3, 2): [["m", 6, 9, 4, 14], ["P", 10, 22, 3, 1], ["m", 13, 22, 4, 2], ["m", 22, 23, 4, 2]],
	Vector2i(0, 3): [["m", 0, 9, 4, 14], ["P", 4, 22, 3, 1], ["m", 7, 22, 4, 4], ["m", 14, 4, 4, 2]],
	# Rows of shelves.
	Vector2i(1, 3): [["m", 6, 5, 8, 4], ["P", 14, 6, 3, 1], ["m", 17, 5, 6, 4], ["m", 6, 13, 6, 4], ["P", 12, 14, 3, 1], ["m", 15, 13, 8, 4], ["m", 6, 24, 18, 4]],
	Vector2i(2, 3): [["m", 7, 4, 4, 2], ["P", 11, 4, 3, 1], ["m", 14, 4, 6, 2], ["m", 4, 15, 4, 6], ["m", 23, 16, 2, 6]],
	# The offices.
	Vector2i(3, 3): [["m", 5, 5, 6, 2], ["P", 11, 5, 3, 1], ["m", 14, 5, 6, 2], ["m", 23, 11, 2, 12], ["i", 3, 14, 5, 1], ["w", 8, 14, 2, 1], ["i", 10, 14, 5, 1], ["i", 3, 15, 1, 5], ["i", 3, 24, 1, 4], ["i", 14, 15, 1, 4], ["P", 14, 19, 1, 3],
		["i", 14, 22, 1, 6], ["office_desk", 7, 17], ["office_desk", 7, 24]],
}

## The stairs to the basement run along the walls here (no door comes in): in the block of the washroom, but in
## its corner nearest to the middle of the building.
const BASEMENT := Rect2i(91, 91, 12, 4)

const PORCH := Vector2i(25, 18) ## The room before a gate here (as WarehouseTheme.PORCH).

## The part of the offices outside the building, without its walls, on the lower floor's cells (no
## further out than the gate's room is), the ways into it, and what stands there.
const ANNEX_OF := Vector2i(3, 3)
const ANNEX := Rect2i(120, 95, 12, 22)
const ANNEX_WAYS := [Rect2i(119, 97, 1, 4), Rect2i(119, 111, 1, 4)]
const IN_ANNEX := [["office_desk", 5, 5], ["m", 4, 10, 4, 4], ["office_desk", 5, 17], ["m", 10, 8, 2, 6]]

## The staircases: [kind (MapCanvas.STAIRS_KINDS), what of, the tile, its middle in cells, up along].
const FLIGHTS := [["broad", "metal", Vector2i(1, 0), Vector2(15, 11), Vector2i.UP], ["broad corner", "metal", Vector2i(3, 0), Vector2(16, 12), Vector2i.RIGHT],
	["broad", "stone", Vector2i(1, 1), Vector2(15, 14), Vector2i.RIGHT], ["broad", "metal", Vector2i(2, 1), Vector2(15, 14), Vector2i.UP],
	["broad", "stone", Vector2i(2, 3), Vector2(15, 18), Vector2i.UP]]
## The openings down: their cells within a tile.
const HOLES := [[Vector2i(1, 2), Vector2i(16, 13)], [Vector2i(3, 2), Vector2i(16, 13)], [Vector2i(0, 3), Vector2i(12, 13)], [Vector2i(0, 0), Vector2i(13, 10)]]
