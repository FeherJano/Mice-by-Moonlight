class_name StairShapes
extends RefCounted
## Staircases of every form, from the shape MapCanvas draws in cells: straight, with one turn
## (L), with two (a U, back beside itself) and spiral; as wide and as long as asked. This works
## out their steps: where each lies, how high it is, and which of its sides are open.
##
## A step is a little higher than the one before it. From the lower floor (height 0) to the
## upper one (1) they pass the height of a low, a medium and a high wall: the lowest third
## is looked over, the top hides what is behind it. From the upper floor the same stairs are
## a hole in the floor that hides nothing.
##
## Stairs with "open" set have no railings. From below one can step onto the lowest steps from
## the side, too; the others are too high (WorldMap.STAIR_FOOT_LAYER). From above, and off the
## stairs, one can always step down over the side, and stumbles the more the deeper it is; not
## up again (WorldMap.STAIR_RIM_LAYER).

const STEP := 8.0 ## Pixels from one step to the next.
const LOW := 0.2 ## Height (of a floor) one can step up or down at the side.
const TURNS := 12 ## Steps of a spiral, over three quarters of a circle.
const ROUND := 45.0 ## Its size, pixels: half the width of the octagon it fills.
const POST := 9.0 ## Half the width of the post it winds round.


# --- Forms (in cells) ----------------------------------------------------------------

## A straight staircase, see MapCanvas.straight_stairs(); its legs for steps().
static func legs_of(shape: Dictionary) -> Array:
	if shape.has("legs"):
		return shape["legs"]
	return [[MapCanvas._bounds(shape["half_a"]), shape["dir_a"], "a"], [MapCanvas._bounds(shape["half_b"]), shape["dir_b"], "b"]]


## Up along `along` for `leg` cells, a landing as deep as the stairs are wide, and back again
## beside it, toward `side`.
static func double_stairs(origin: Vector2i, along: Vector2i, side: Vector2i, leg: int, width: int) -> Dictionary:
	var half_a: Array = []
	var half_b: Array = []
	for aside in range(width - 1, -1, -1): # the landing's halves, from the middle out
		for ahead in width:
			half_a.append(origin + along * (leg + ahead) + side * aside)
	for aside in range(width, width * 2):
		for ahead in width:
			half_b.append(origin + along * (leg + ahead) + side * aside)
	for ahead in range(leg - 1, -1, -1):
		for aside in width:
			half_a.append(origin + along * ahead + side * aside)
			half_b.append(origin + along * ahead + side * (width + aside))
	var shape := MapCanvas._stairs_shape(half_a, half_b, along, -along)
	var up := _rect(origin, along, side, leg, width)
	var down := _rect(origin + side * width, along, side, leg, width)
	shape["legs"] = [[up, along, "a"], [_rect(origin + along * leg, along, side, width, width), side, "a", true],
		[_rect(origin + along * leg + side * width, along, side, width, width), side, "b", true], [down, -along, "b"]]
	# What keeps the two apart: the line between them, in corners of cells.
	var corner := Vector2(origin) + Vector2(0.5, 0.5) - Vector2(along) / 2.0 + Vector2(side) * (width - 0.5)
	shape["divider"] = [corner + Vector2(along) * 0.2, corner + Vector2(along) * leg]
	shape["width"] = width
	return shape


## Round a post at `centre` (a corner of cells), three quarters of a circle: from the arm toward
## `arm`, walking toward `way` first, to where one walks on toward `arm`.
static func spiral_stairs(centre: Vector2i, arm: Vector2i, way: Vector2i) -> Dictionary:
	var found: Array = [] # [angle, cell]
	for y in range(-3, 3):
		for x in range(-3, 3):
			var from := Vector2(x + 0.5, y + 0.5)
			var at := Vector2(from.dot(arm), from.dot(way))
			if absf(at.x) + absf(at.y) > 4.5 or at.x > 0.0 and at.y < 0.0:
				continue # (the octagon's corners, and the quarter where one gets on and off)
			found.append([fposmod(at.angle(), TAU), centre + Vector2i(x, y)])
	var middle := TAU * 0.375
	found.sort_custom(func(p: Array, q: Array) -> bool: return absf(p[0] - middle) < absf(q[0] - middle))
	var half_a: Array = found.filter(func(one: Array) -> bool: return one[0] < middle).map(func(one: Array) -> Vector2i: return one[1])
	var half_b: Array = found.filter(func(one: Array) -> bool: return one[0] >= middle).map(func(one: Array) -> Vector2i: return one[1])
	var shape := MapCanvas._stairs_shape(half_a, half_b, way, arm)
	var cell := func(at: Vector2) -> Vector2i: return Vector2i((Vector2(centre) + Vector2(arm) * at.x + Vector2(way) * at.y).floor())
	shape["open_a"] = [0.5, 1.5, 2.5].map(func(out: float) -> Vector2i: return cell.call(Vector2(out, -0.5)))
	shape["open_b"] = [0.5, 1.5, 2.5].map(func(out: float) -> Vector2i: return cell.call(Vector2(0.5, -out)))
	shape["spiral"] = [centre, arm, way]
	shape["width"] = 3
	for corner: Vector2 in [Vector2(2.5, 2.5), Vector2(-2.5, 2.5), Vector2(-2.5, -2.5)]: # (free, though round the steps)
		if not shape["rails"].has(cell.call(corner)):
			shape["rails"].append(cell.call(corner))
	return shape


static func _rect(origin: Vector2i, along: Vector2i, side: Vector2i, long: int, wide: int) -> Rect2i:
	var other := origin + along * (long - 1) + side * (wide - 1)
	return Rect2i(origin.min(other), (origin - other).abs() + Vector2i.ONE)


## `shape` moved by `by` cells.
static func move(shape: Dictionary, by: Vector2i) -> void:
	if shape.has("legs"):
		shape["legs"] = shape["legs"].map(func(leg: Array) -> Array: return [Rect2i(leg[0].position + by, leg[0].size)] + leg.slice(1))
	if shape.has("divider"):
		shape["divider"] = shape["divider"].map(func(at: Vector2) -> Vector2: return at + Vector2(by))
	if shape.has("spiral"):
		shape["spiral"] = [shape["spiral"][0] + by, shape["spiral"][1], shape["spiral"][2]]


# --- Steps (in pixels, as on level A) ---------------------------------------------------

## The steps from level A's end to level B's: {outline (polygon, its first edge the one stepped
## on coming from A), way, half ("a" / "b"), from, to (0 at A's end, 1 at B's)}.
static func steps(shape: Dictionary) -> Array:
	var size := float(Rules.CELL_SIZE)
	var list: Array = []
	if shape.has("spiral"):
		var centre := Vector2(shape["spiral"][0]) * size
		var arm := Vector2(shape["spiral"][1])
		var way := Vector2(shape["spiral"][2])
		for k in TURNS:
			var one := TAU * 0.75 * k / TURNS
			var other := TAU * 0.75 * (k + 1) / TURNS
			var at := func(angle: float, out: float) -> Vector2: return centre + (arm * cos(angle) + way * sin(angle)) * out
			var outline := PackedVector2Array([at.call(one, POST), at.call(one, _octagon(one))])
			for corner in range(8):
				var angle := TAU * (corner + 0.5) / 8.0
				if angle > one + 0.01 and angle < other - 0.01:
					outline.append(at.call(angle, _octagon(angle)))
			outline.append_array([at.call(other, _octagon(other)), at.call(other, POST)])
			var turned := (one + other) / 2.0
			list.append({"outline": outline, "way": way * cos(turned) - arm * sin(turned), "half": "a" if k < TURNS / 2 else "b",
				"from": float(k) / TURNS, "to": float(k + 1) / TURNS})
		return list
	var strips: Array = [] # [start (middle of its first edge), way, long, half width, half, flat]
	if shape.has("at"): # placed freely
		strips.append([shape["at"], shape["dir_a"], shape["length"] * size, MapCanvas.STAIRS_WIDTH * size / 2.0, "", false])
	else:
		for leg: Array in legs_of(shape):
			var way := Vector2(leg[1])
			var half := Vector2(leg[0].size) * size / 2.0
			var long := absf(half.dot(way)) * 2.0
			strips.append([Vector2(leg[0].position) * size + half - way * long / 2.0, way, long, absf(half.dot(way.orthogonal())), leg[2], leg.size() > 3])
	var whole := 0.0
	for strip: Array in strips:
		whole += STEP * 1.5 if strip[5] else strip[2]
	var gone := 0.0
	for strip: Array in strips:
		var count := 1 if strip[5] else roundi(strip[2] / STEP)
		var deep: float = strip[2] / count
		var aside: Vector2 = strip[1].orthogonal() * strip[3]
		for k in count:
			var near: Vector2 = strip[0] + strip[1] * deep * k
			var far: Vector2 = near + strip[1] * deep
			var climbs := STEP * 1.5 if strip[5] else deep
			list.append({"outline": PackedVector2Array([near - aside, near + aside, far + aside, far - aside]), "way": strip[1],
				"half": strip[4] if strip[4] != "" else "a" if k < count / 2 else "b", "from": gone / whole, "to": (gone + climbs) / whole})
			gone += climbs
	return list


## How far the octagon of a spiral reaches at `angle`.
static func _octagon(angle: float) -> float:
	return ROUND / cos(fposmod(angle + PI / 8.0, PI / 4.0) - PI / 8.0)


## The ground a half covers, as boxes ([centre, way, half size]) or convex polygons ([polygon]).
static func areas(shape: Dictionary, half: String) -> Array:
	if not shape.has("spiral"):
		if shape.has("at"):
			var long: float = shape["length"] * Rules.CELL_SIZE
			return [[shape["at"] + shape["dir_a"] * long * (0.25 if half == "a" else 0.75), shape["dir_a"],
				Vector2(long / 4.0, MapCanvas.STAIRS_WIDTH * Rules.CELL_SIZE / 2.0)]]
		return legs_of(shape).filter(func(leg: Array) -> bool: return leg[2] == half).map(func(leg: Array) -> Array:
			var extent := Vector2(leg[0].size) * Rules.CELL_SIZE / 2.0
			return [Vector2(leg[0].position) * Rules.CELL_SIZE + extent, Vector2(leg[1]), extent if leg[1].x != 0 else Vector2(extent.y, extent.x)])
	return steps(shape).filter(func(step: Dictionary) -> bool: return step["half"] == half).map(func(step: Dictionary) -> Array: return [step["outline"]])


## The edges of the steps nothing goes on beyond, but for the two ends: [from, to, height at
## `from`, height at `to`] each, 0 to 1 from A's end to B's, with the steps to the right of the
## way from `from` to `to` or to its left as it comes. Then the ends themselves: A's and B's.
static func edges(shape: Dictionary, list: Array) -> Dictionary:
	var sides: Array = []
	for k in list.size():
		var outline: PackedVector2Array = list[k]["outline"]
		var middle := Vector2.ZERO
		for point in outline:
			middle += point / outline.size()
		for i in range(0 if k > 0 else 1, outline.size() - 1): # (the first step's first edge is A's end)
			var p := outline[i]
			var q := outline[i + 1]
			_add_side(sides, list, k, p, q, middle)
		_add_side(sides, list, k, outline[0], outline[outline.size() - 1], middle)
	var last: PackedVector2Array = list[-1]["outline"]
	var first: PackedVector2Array = list[0]["outline"]
	return {"sides": sides, "end_a": [first[0], first[1]], "end_b": [last[last.size() - 2], last[last.size() - 1]]}


static func _add_side(sides: Array, list: Array, k: int, p: Vector2, q: Vector2, middle: Vector2) -> void:
	if p.distance_to(q) < 2.0:
		return
	var out := (q - p).orthogonal().normalized()
	if out.dot((p + q) / 2.0 - middle) < 0.0:
		out = -out
	var beyond := (p + q) / 2.0 + out * 1.5
	var last: PackedVector2Array = list[-1]["outline"]
	if k == list.size() - 1 and Geometry2D.get_closest_point_to_segment((p + q) / 2.0, last[last.size() - 2], last[last.size() - 1]).distance_to((p + q) / 2.0) < 1.0:
		return # B's end
	for other in list.size():
		if other != k and Geometry2D.is_point_in_polygon(beyond, list[other]["outline"]):
			return
	sides.append([p, q, list[k]["from"], list[k]["to"], out])


## The steps that are as high as a wall of 1, 2 or 3, joined where they run on straight:
## [convex polygon, 1 to 3] each; `up`: they climb from A to B. (The lowest quarter hides nothing.)
static func bands(list: Array, up: bool) -> Array:
	var found: Array = []
	var last := {}
	for step: Dictionary in list:
		var high := height_of(step, up)
		var tall := mini(floori(high * 4.0), 3)
		if tall < 1:
			last = {}
			continue
		var outline: PackedVector2Array = step["outline"]
		if not last.is_empty() and last["tall"] == tall and last["way"].dot(step["way"]) > 0.999 and outline.size() == 4 \
				and outline[0].distance_to(last["polygon"][3]) < 0.1:
			last["polygon"][2] = outline[2]
			last["polygon"][3] = outline[3]
			found[-1][0] = last["polygon"]
			continue
		last = {"tall": tall, "way": step["way"], "polygon": outline.duplicate()}
		found.append([last["polygon"], tall])
	return found


## How high `step` is over the lower floor, 0 to 1; `up`: they climb from A to B.
static func height_of(step: Dictionary, up: bool) -> float:
	var middle: float = (step["from"] + step["to"]) / 2.0
	return middle if up else 1.0 - middle
