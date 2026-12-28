class_name WallKind
extends RefCounted
## The kinds of terrain a map cell can hold. A map grid stores one of these ids per cell,
## plus the DIAGONAL flag for walls that run at 45 degrees (see WorldMap.cell_boxes());
## kind_of() strips the flag.
##
## Every kind is described along three axes:
## - passable: characters can walk through it (hedges, wheat, curtains); such a wall
##   is soft (is_soft()): one sees through its gaps, but badly (SoftWalls);
## - transparent: it never blocks the line of sight (glass, fences, water);
## - height: 1 low, 2 medium, 3 high. A character sees over walls lower than
##   itself, and a wall hides characters that are not taller than it.
## Vault kinds block walking but can be jumped through with Space.
##
## A wall is as thick as what it is made of (thickness()): brick and logs fill their
## cell, glass, fences and cloth are thin. Its colour shows its category:
## grey/brown/red solid, green walk-through, blue see-through, yellow vaultable.

enum {
	EMPTY,
	BORDER,
	BRICK,
	INTERIOR,
	WINDOW,
	WOOD_FENCE,
	PICKET_FENCE,
	FENCE_VAULT,
	HEDGE,
	TALL_HEDGE,
	BUSH,
	CURTAIN,
	GLASS,
	WATER,
	CAR,
	SHED,
	TREE,
	FURNITURE,
	ROCK,
	LOW_ROCK,
	LOG_PILE,
	GENERATOR,
	HOOK,
	GATE,
	GATE_SWITCH,
	EXIT,
	PALLET,
	PALLET_DOWN,
	HATCH,
	LOCKER,
	CHEST,
	HOOK_QUAD,
	STAIRS,
	RAILING,
	POLE,
	AIR,
	LOG_WALL,
	WHEAT,
	LAUNDRY,
	HILL,
	HILL_TOP,
	THICKET,
	ROLLER,
}
## Kinds that change during a match; MatchObjects draws them and gives them collision.
const DYNAMIC := [GATE, EXIT, PALLET, PALLET_DOWN, HATCH, ROLLER]

## Flag bit on a grid value: this wall cell runs diagonally and joins its diagonal
## neighbours instead of the straight ones.
const DIAGONAL := 64
## Flag bit on a grid value: the cell is indoors (its floor is drawn as indoors).
const INDOOR := 128
const KIND_MASK := 63

## How thick each kind of wall is (pixels), on the middle of its cell; the rest fill
## it. A stairs railing is a thin bar against the steps. The patterns of these walls
## (tools/make_sprites.py, THICK) are as many pixels deep: change them together.
const WALL_THICKNESS := 16.0
const THICKNESS := {INTERIOR: 10.0, WOOD_FENCE: 8.0, PICKET_FENCE: 6.0, GLASS: 6.0, CURTAIN: 8.0, LAUNDRY: 7.0,
	RAILING: 6.0}

# name, passable, transparent, height, vault, colour
const _DATA := {
	EMPTY: ["empty", true, true, 0, false, Color(0, 0, 0, 0)],
	BORDER: ["border", false, false, 3, false, Color(0.06, 0.06, 0.07)],
	BRICK: ["brick wall", false, false, 3, false, Color(0.58, 0.36, 0.3)],
	INTERIOR: ["interior wall", false, false, 2, false, Color(0.66, 0.6, 0.52)],
	WINDOW: ["window", false, false, 1, true, Color(0.98, 0.84, 0.3)],
	WOOD_FENCE: ["wooden fence", false, false, 2, false, Color(0.52, 0.36, 0.2)],
	PICKET_FENCE: ["picket fence", false, true, 1, false, Color(0.72, 0.84, 0.95)],
	FENCE_VAULT: ["fence gap", false, false, 1, true, Color(0.98, 0.66, 0.2)],
	HEDGE: ["hedge", true, false, 2, false, Color(0.2, 0.55, 0.25)],
	TALL_HEDGE: ["tall hedge", true, false, 3, false, Color(0.1, 0.4, 0.18)],
	BUSH: ["bush", true, false, 2, false, Color(0.45, 0.75, 0.35)],
	CURTAIN: ["curtain", true, false, 3, false, Color(0.25, 0.55, 0.45)],
	GLASS: ["glass", false, true, 3, false, Color(0.45, 0.8, 0.95)],
	WATER: ["water", false, true, 1, false, Color(0.22, 0.45, 0.85)],
	CAR: ["car", false, false, 1, false, Color(0.62, 0.28, 0.3)],
	SHED: ["shed", false, false, 2, false, Color(0.45, 0.43, 0.42)],
	TREE: ["tree", false, false, 3, false, Color(0.38, 0.27, 0.17)],
	FURNITURE: ["furniture", false, false, 1, false, Color(0.5, 0.45, 0.4)],
	ROCK: ["rock", false, false, 2, false, Color(0.48, 0.5, 0.55)],
	LOW_ROCK: ["low rock", false, false, 1, false, Color(0.4, 0.42, 0.46)],
	LOG_PILE: ["log pile", false, false, 1, false, Color(0.47, 0.32, 0.2)],
	GENERATOR: ["generator", false, false, 1, false, Color(0.42, 0.44, 0.3)], # low: one sees over it
	HOOK: ["hook", false, true, 3, false, Color(0.75, 0.2, 0.2)],
	GATE: ["exit gate", false, false, 3, false, Color(0.36, 0.38, 0.45)],
	GATE_SWITCH: ["gate switch", false, true, 1, false, Color(0.55, 0.57, 0.65)],
	EXIT: ["open exit", true, true, 0, false, Color(0.3, 0.75, 0.4)],
	PALLET: ["pallet", true, true, 1, false, Color(0.78, 0.6, 0.32)],
	PALLET_DOWN: ["dropped pallet", false, false, 1, true, Color(0.78, 0.6, 0.32)],
	HATCH: ["hatch", true, true, 0, false, Color(0.1, 0.1, 0.1)],
	LOCKER: ["locker", false, false, 3, false, Color(0.32, 0.38, 0.46)],
	CHEST: ["chest", false, false, 1, false, Color(0.68, 0.5, 0.22)],
	HOOK_QUAD: ["four-sided hook", false, true, 3, false, Color(0.75, 0.2, 0.2)],
	# One can't see through a staircase (it rises above everyone's eyes); see
	# WorldMap.bodies_under() for who stands on it.
	STAIRS: ["stairs", true, false, 3, false, Color(0.6, 0.6, 0.65)],
	RAILING: ["railing", false, true, 1, false, Color(0.7, 0.66, 0.6)],
	POLE: ["pole", false, true, 1, false, Color(0.42, 0.33, 0.24)],
	# Around an upper floor: open air over the ground. One sees down through it;
	# whoever steps into it (through a hole in the wall, out of a window) falls to
	# the ground (PlayerCharacter). Not drawn: the ground below shows (LevelWindow).
	AIR: ["open air", true, true, 0, false, Color(0, 0, 0, 0)],
	LOG_WALL: ["log wall", false, false, 3, false, Color(0.5, 0.34, 0.2)],
	WHEAT: ["wheat", true, false, 2, false, Color(0.82, 0.68, 0.32)],
	LAUNDRY: ["laundry", true, false, 2, false, Color(0.86, 0.86, 0.9)],
	# A small hill (MapHill): the cells its edge is on, and those one walks on up there
	# and on its ramp. It hides things with a body of its own (WorldMap.hills).
	HILL: ["hill", false, false, 2, false, Color(0.36, 0.42, 0.26)],
	HILL_TOP: ["hill top", true, true, 0, false, Color(0.36, 0.42, 0.26)],
	THICKET: ["thicket", false, false, 2, false, Color(0.3, 0.34, 0.18)], # thorns: seen through like a bush, but nobody gets in
	ROLLER: ["roller door", false, false, 3, false, Color(0.5, 0.52, 0.56)], # without power it stays shut (MatchObjects.rollers)
}


static func is_dynamic(kind: int) -> bool:
	return DYNAMIC.has(kind)


## The kind of a grid value, without the DIAGONAL flag.
static func kind_of(value: int) -> int:
	return value & KIND_MASK


static func is_diagonal(value: int) -> bool:
	return value & DIAGONAL != 0


static func is_indoor(value: int) -> bool:
	return value & INDOOR != 0


static func name_of(kind: int) -> String:
	return _DATA[kind][0]


static func is_passable(kind: int) -> bool:
	return _DATA[kind][1]


static func blocks_movement(kind: int) -> bool:
	return not _DATA[kind][1]


static func blocks_sight(kind: int) -> bool:
	return not _DATA[kind][2]


## Walls one sees through badly (SoftWalls); one pushes through all of them but a thicket.
static func is_soft(kind: int) -> bool:
	return kind in [HEDGE, TALL_HEDGE, BUSH, CURTAIN, WHEAT, LAUNDRY, THICKET]


## A wall things may stand against or be set in (lockers, chests, hooks, stairs,
## windows, pallets): solid, and neither soft nor glass.
static func is_support(kind: int) -> bool:
	return blocks_movement(kind) and kind != GLASS and kind != THICKET


static func height(kind: int) -> int:
	return _DATA[kind][3]


static func is_vault(kind: int) -> bool:
	return _DATA[kind][4]


static func color(kind: int) -> Color:
	return _DATA[kind][5]


static func thickness(kind: int) -> float:
	return THICKNESS.get(kind, WALL_THICKNESS if height(kind) > 0 else 0.0)
