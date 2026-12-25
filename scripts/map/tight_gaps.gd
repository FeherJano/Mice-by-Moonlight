class_name TightGaps
extends RefCounted
## Finds the places on a built map (WorldMap) that look like a way through between two
## walls or things, but where no character fits: from afar one can't tell. A map should
## have none (MapGenerator clears what it can, tests/tight_gaps_test.gd checks the rest).

## Closer than this, two things look like one.
const TOUCHING := 2.5
## A gap is wide enough from here on (pixels): a character is 12.8 wide, and one should
## see from afar that it fits.
const WIDE := 13.5
const ROOM := Rules.PLAYER_RADIUS * Rules.CELL_SIZE - 0.1
const _BUCKET := 64.0
## Thin things that stand against what is behind them, a little apart from it.
const LEANING := [WallKind.HOOK, WallKind.GATE_SWITCH, WallKind.POLE, WallKind.CHEST, WallKind.GENERATOR]
const LEANING_GAP := 7.0


## The gaps of `world`: [{a, b: the kinds' names, one, other: the solids (see solids()),
## at: the middle, wide: how wide, apart: the vector across, from one to the other}].
static func find(world: WorldMap) -> Array:
	return among(solids(world))


## Everything that stops one on `world`, as [outline (convex), kind, id]: what has the
## same id is one thing.
static func solids(world: WorldMap) -> Array:
	var result: Array = []
	for k in world._walls.size():
		var wall: Dictionary = world._walls[k]
		if WallKind.blocks_movement(wall["kind"]):
			for box: Array in MapWalls.boxes(wall):
				result.append([WorldMap.box_polygon(box), wall["kind"], "wall %d" % k])
	for k in world._objects.size():
		for box: Array in world._object_boxes[k]:
			result.append([WorldMap.box_polygon(box), world._objects[k]["kind"], "piece %d" % k])
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var i := MapGenerator.index(x, y)
			var kind := world.kind_at(cell)
			if WallKind.blocks_movement(kind) and not WallKind.is_dynamic(kind) and not world._wall_of.has(i) and not world._object_first.has(i) \
					and not world._deep_in_border(cell):
				for box: Array in world.cell_boxes(cell):
					result.append([WorldMap.box_polygon(box), kind, "cells of %d" % kind])
	return result


## The gaps between `things` (see solids()); with `only` (ids -> true) those beside one of these.
static func among(things: Array, only := {}) -> Array:
	var buckets := {}
	var bounds: Array[Rect2] = []
	for k in things.size():
		var box := Rect2(things[k][0][0], Vector2.ZERO)
		for point: Vector2 in things[k][0]:
			box = box.expand(point)
		bounds.append(box)
		var near := box.grow(WIDE)
		for y in range(floori(near.position.y / _BUCKET), floori(near.end.y / _BUCKET) + 1):
			for x in range(floori(near.position.x / _BUCKET), floori(near.end.x / _BUCKET) + 1):
				buckets.get_or_add(Vector2i(x, y), []).append(k)
	var closest := {} # [id, id] -> gap
	var done := {}
	for here: Vector2i in buckets:
		var list: Array = buckets[here]
		for i in list.size():
			for j in range(i + 1, list.size()):
				var one: int = list[i]
				var other: int = list[j]
				if things[one][2] == things[other][2] or not bounds[one].grow(WIDE).intersects(bounds[other]):
					continue
				if not only.is_empty() and not only.has(things[one][2]) and not only.has(things[other][2]):
					continue
				var pair := one * things.size() + other
				if done.has(pair):
					continue
				done[pair] = true
				var gap := _between(things[one][0], things[other][0])
				if gap.is_empty() or gap[1].length() < TOUCHING or gap[1].length() >= WIDE:
					continue
				if (things[one][1] in LEANING or things[other][1] in LEANING) and gap[1].length() < LEANING_GAP:
					continue
				var way := _way_through(gap, things, buckets)
				if not way:
					continue
				var ids := [things[one][2], things[other][2]]
				if not closest.has(ids) or closest[ids]["wide"] > gap[1].length():
					closest[ids] = {"a": WallKind.name_of(things[one][1]), "b": WallKind.name_of(things[other][1]),
						"one": things[one], "other": things[other], "at": gap[0], "wide": gap[1].length(), "apart": gap[1]}
	return closest.values()


## True if a thing with outline `body` (convex, pixels) would stand too close to a wall
## or thing placed freely on the map being built, yet not against it.
static func squeezes(body: PackedVector2Array) -> bool:
	var bounds := Rect2(body[0], Vector2.ZERO)
	for point in body:
		bounds = bounds.expand(point)
	bounds = bounds.grow(WIDE)
	for wall: Dictionary in MapGenerator.free_walls:
		if not WallKind.blocks_movement(wall["kind"]):
			continue
		if not wall.has("outline") and not Rect2(wall["a"], Vector2.ZERO).expand(wall["b"]).grow(wall["thickness"]).intersects(bounds):
			continue
		for box: Array in MapWalls.boxes(wall):
			var outline := WorldMap.box_polygon(box)
			var around := Rect2(outline[0], Vector2.ZERO)
			for point in outline:
				around = around.expand(point)
			if around.intersects(bounds, true) and _squeezed(body, outline): # (else too far off to matter)
				return true
	for piece: Dictionary in MapGenerator.free_pieces:
		if WallKind.blocks_movement(piece["kind"]) and bounds.grow(piece["half"].length()).has_point(piece["position"]) \
				and _squeezed(body, MapWalls.body_of(piece["position"], piece["rotation"], piece["half"])):
			return true
	return false


static func _squeezed(one: PackedVector2Array, other: PackedVector2Array) -> bool:
	var gap := _between(one, other)
	return not gap.is_empty() and gap[1].length() >= LEANING_GAP and gap[1].length() < WIDE


## The narrowest place between two outlines: [middle, vector across]; empty if they touch.
static func _between(one: PackedVector2Array, other: PackedVector2Array) -> Array:
	var best := INF
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	for i in one.size():
		for j in other.size():
			var points := Geometry2D.get_closest_points_between_segments(one[i], one[(i + 1) % one.size()],
				other[j], other[(j + 1) % other.size()])
			var far := points[0].distance_to(points[1])
			if far < best - 0.01:
				best = far
				from = points[0]
				to = points[1]
	return [(from + to) / 2.0, to - from] if best > 0.01 else []


## True if there is room for a character on both sides of the gap, a step from its
## middle: it looks like a way through. (Else it is a nook, the back of a corner.)
static func _way_through(gap: Array, things: Array, buckets: Dictionary) -> bool:
	var middle: Vector2 = gap[0]
	var along: Vector2 = gap[1].normalized().orthogonal()
	for side in [along, -along]:
		var open := false
		for far in range(2, 27, 2): # (up to a wall, not over it)
			var room := _room_at(middle + side * far, things, buckets)
			if room >= ROOM:
				open = true
				break
			if room <= 0.01:
				break
		if not open:
			return false
	return true


## How far `point` is from the nearest solid (0 inside one).
static func _room_at(point: Vector2, things: Array, buckets: Dictionary) -> float:
	var room := WIDE
	for k: int in buckets.get(Vector2i((point / _BUCKET).floor()), []):
		var outline: PackedVector2Array = things[k][0]
		if Geometry2D.is_point_in_polygon(point, outline):
			return 0.0
		for i in outline.size():
			room = minf(room, Geometry2D.get_closest_point_to_segment(point, outline[i], outline[(i + 1) % outline.size()]).distance_to(point))
	return room
