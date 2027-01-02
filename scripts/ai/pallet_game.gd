class_name PalletGame
extends RefCounted
## What the bots know about a pallet with a cat on one side of it and a mouse on the other: whether
## it stands between them, what the way round it costs, and how long a mouse can run round there.

const GAP := 1.6 ## Cells from its middle that are still the gap.
const SEEN_AFTER := 0.2 ## Seconds until a mouse runs the other way when the cat has turned round.
const TIGHT := 0.5 ## Half a lap of this much of the room it needs is no use at all.
const WEAK := 0.4 ## Of loop_strength(): the cat leaves such a dropped pallet lying.


## The pallet in `state` that someone going straight from `from` to `to` passes, or -1.
static func between(objects: MatchObjects, from: Vector2, to: Vector2, state: MatchObjects.PalletState) -> int:
	for i in objects.pallets.size():
		var pallet: Dictionary = objects.pallets[i]
		if pallet["state"] != state:
			continue
		var a := depth(pallet, from)
		var b := depth(pallet, to)
		if a * b < 0.0 and from.lerp(to, a / (a - b)).distance_to(pallet["center"]) < GAP * Rules.CELL_SIZE:
			return i
	return -1


## Cells before (+) or behind (-) the pallet.
static func depth(pallet: Dictionary, at: Vector2) -> float:
	return (at - pallet["center"]).dot(pallet["across"]) / Rules.CELL_SIZE


## The way from `from` to `to` that does not go through its gap: [cells, a spot to go by on that
## way, its points]; [INF, INF, []] if there is none.
static func way_round(nav: NavGrid, opening: Dictionary, from: Vector2, to: Vector2) -> Array:
	var grid := nav.grid_for(true)
	var along: Vector2 = opening["across"].orthogonal()
	var shut: Array[Vector2i] = []
	for k in range(-5, 6):
		for side: float in [-0.5, 0.0, 0.5]:
			var cell := NavGrid.cell_of(opening["center"] + (along * k * 0.4 + opening["across"] * side) * Rules.CELL_SIZE)
			if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
				grid.set_point_solid(cell)
				shut.append(cell)
	var start := NavGrid.cell_of(from)
	var goal := NavGrid.cell_of(to)
	var way := PackedVector2Array()
	if grid.is_in_boundsv(start) and grid.is_in_boundsv(goal) and not grid.is_point_solid(start) and not grid.is_point_solid(goal):
		for cell in grid.get_id_path(start, goal):
			way.append(NavGrid.center_of(cell))
	for cell in shut:
		grid.set_point_solid(cell, false)
	if way.is_empty():
		return [INF, Vector2.INF, way]
	# The spot to go by: as far on as one can go straight from here.
	var by := 0
	while by + 1 < way.size() and nav.clear_line(from, way[by + 1]):
		by += 1
	return [NavGrid.length_of(way), way[by], way]


## How long a mouse can run round and round through `opening` (a window or a pallet) and back to it,
## 0 (hardly) to 1 (as long as it likes).
## Too short a lap, and the cat only has to turn round, once or twice, to have it: half of it has to
## be more than a lunge and what both run until the mouse has seen it. Too long, and the faster cat
## catches up by running alone: each lap costs the mouse some of its lead. What gives it lead again
## are the windows and pallets on the lap.
static func loop_strength(nav: NavGrid, objects: MatchObjects, opening: Dictionary) -> float:
	var off: Vector2 = opening["across"] * 1.6 * Rules.CELL_SIZE
	var found := way_round(nav, opening, opening["center"] + off, opening["center"] - off)
	if found[0] == INF:
		return 0.5 # a way through, but no lap
	var lap: float = found[0] + 3.2
	var turning := Rules.CAT_SPEED * Rules.LUNGE_SPEED * Rules.LUNGE_TIME + SEEN_AFTER * (Rules.CAT_SPEED + Rules.MOUSE_RUN_SPEED)
	var room := clampf((lap / 2.0 / turning - TIGHT) / (1.0 - TIGHT), 0.0, 1.0)
	var lost := lap * (1.0 / Rules.MOUSE_RUN_SPEED - 1.0 / Rules.CAT_SPEED)
	var won := _holds_up(opening)
	for other: Dictionary in objects.vaults + objects.pallets:
		if other != opening and _near_way(found[2], other["center"], 2.5):
			won += _holds_up(other) * 0.5 # (it can take that one in turn)
	return room * clampf(0.3 + won - lost, 0.0, 1.0)


## Seconds a cat right behind loses at it. A pallet falls only once.
static func _holds_up(opening: Dictionary) -> float:
	match opening.get("state", -1):
		-1:
			return Rules.VAULT_TIME_CAT - Rules.VAULT_TIME_MEDIUM
		MatchObjects.PalletState.BROKEN:
			return 0.0
	return Rules.PALLET_BREAK_TIME / 3.0


static func _near_way(way: PackedVector2Array, at: Vector2, cells: float) -> bool:
	for k in range(1, way.size()):
		if Geometry2D.get_closest_point_to_segment(at, way[k - 1], way[k]).distance_to(at) < cells * Rules.CELL_SIZE:
			return true
	return false
