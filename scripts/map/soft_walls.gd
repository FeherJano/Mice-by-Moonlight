class_name SoftWalls
extends RefCounted
## The walls one can push through: hedges, wheat, washing on a line, curtains,
## bushes (WallKind.is_soft()); and thickets, which let nobody in. One sees through them, but badly: the view ends at the
## first one it meets, and only up to SEE_THROUGH behind it do small scraps show of
## what is there, fewer the further back. Every further such wall takes FURTHER off that.
##
## The scraps have fixed places on the map (_openness()), the same for every peer.
## Used by Sight (who sees whom: open_share()) and by FogOfWar (look() and the fog with
## holes in it, scraps_texture()). Only walls at least as high as the viewer; a lower
## one is looked over like any low wall (SightShapes). They are drawn as rows of tufts
## or cloths.

## Tufts of each kind (pixels): shortest, longest, narrowest gap, widest gap, depth drawn.
const TUFTS := {
	WallKind.HEDGE: [9.0, 14.0, 2.0, 3.5, 15.0],
	WallKind.TALL_HEDGE: [9.0, 14.0, 2.0, 3.0, 16.0],
	WallKind.WHEAT: [6.0, 10.0, 2.0, 3.5, 13.0],
	WallKind.LAUNDRY: [12.0, 20.0, 2.5, 4.0, 7.0],
	WallKind.CURTAIN: [7.0, 11.0, 2.0, 3.0, 8.0],
}
const PLANT_STEP := 11.0 ## Pixels from one plant of a crop to the next.
## The alpha of what bends when someone goes through (SoftSway draws it opaque).
const BENDS := 0.98
## Bends what is drawn with the alpha BENDS around some places (set by SoftSway).
const SWAY_REACH := 26.0 ## pixels
const SHADER := "shader_type canvas_item;
uniform vec4 places[8]; // where (xy) and how far (zw) it is bent, pixels
uniform int count = 0;
uniform float reach = 26.0;
uniform float wind = 0.0; // 0..1 (Ambience): everything stirs a little

void vertex() {
	if (COLOR.a > 0.97 && COLOR.a < 0.99) {
		COLOR.a = 1.0;
		vec2 off = vec2(sin(TIME * 2.1 + VERTEX.x * 0.031 + VERTEX.y * 0.047), sin(TIME * 1.7 + VERTEX.x * 0.043) * 0.5) * wind * 1.6;
		for (int i = 0; i < count; i++) {
			float near = max(1.0 - distance(VERTEX, places[i].xy) / reach, 0.0);
			off += places[i].zw * near * near * (3.0 - 2.0 * near);
		}
		VERTEX += off;
	}
}
"

## Things one can't walk through but sees past badly, like through a curtain: sides of meat
## hanging side by side (the first part of their looks' names).
const SCREENS := ["meat_rail"]
const SCREEN_DEPTH := 20.0 ## Pixels: how thick such a row counts.
## The colours of the washing.
const CLOTHS := [Color(0.96, 0.95, 0.9), Color(0.62, 0.76, 0.92), Color(0.93, 0.62, 0.58), Color(0.95, 0.86, 0.55), Color(0.72, 0.86, 0.68)]
## How far behind such a wall anything shows (pixels), and where the scraps get fewer.
const SEE_THROUGH := 128.0
const BANDS := [0.0, 32.0, 76.0, SEE_THROUGH]
const FURTHER := 44.0
## The share of the ground that shows in each band, and how much fog lies on it still.
const OPEN := [0.3, 0.17, 0.08]
const HAZE := [0.15, 0.3, 0.45]
## The scraps repeat after this many pixels.
const SCRAPS := 128
## One standing in such a wall pushes it aside: it hides nothing from there. In a bush, which
## is more than a line, only at its rim: from its middle one sees out as badly as in.
const PARTED := 8.0
## Walls crossed this close behind each other (pixels) count as one: a corner.
const JOINED := 10.0
const RIM := 3.0
const DEEP := 20.0 ## How far into a bush or thicket one sees clearly.
const BUCKET := 128.0
## The least share of a character that must show through to be seen (Sight).
const LEAST_SHARE := 0.08

## What hides: the centre line of a wall [a, b], or a part of a bush (Rect2), with
## its height and which wall or bush it belongs to.
var _shapes: Array = []
var _bounds: Array[Rect2] = []
var _tall := PackedInt32Array()
var _wall := PackedInt32Array()
var _buckets := {} # Vector2i -> Array[int] of shapes
var _bush_cells := {} # cell -> its bush, of maps painted in cells
## Per wall: how its tufts are drawn (none for a bush).
var walls: Array = []

static var _material: ShaderMaterial
static var _open := PackedFloat32Array() # per pixel of the pattern: 0 the first to open, 1 the last
static var _textures: Array[Texture2D] = []


## The material of every layer such walls are drawn on.
static func material() -> ShaderMaterial:
	if _material == null:
		var shader := Shader.new()
		shader.code = SHADER
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material.set_shader_parameter("reach", SWAY_REACH)
	return _material


## Adds the wall or bush `segment` (MapWalls); `draws`: how its tufts are drawn
## (none for a bush); `tall`: how high it stands.
func add(segment: Dictionary, draws: Array, tall: int) -> void:
	walls.append(draws)
	if not segment.has("outline"):
		var out: Vector2 = segment["dir"] * segment["thickness"] / 2.0
		_add_shape([segment["a"] - out, segment["b"] + out], tall, walls.size() - 1)
		return
	for rect in MapBlocks.rects(segment["blocks"]):
		_add_shape(rect, tall, walls.size() - 1)


static func is_screen(look: String) -> bool:
	return SCREENS.any(func(start: String) -> bool: return look.begins_with(start))


## Adds a row of such things: a box ([centre, axis, half size], along the map's axes).
func add_screen(box: Array, tall: int) -> void:
	walls.append([])
	var half: Vector2 = box[2]
	half.y = minf(half.y, SCREEN_DEPTH / 2.0)
	if absf((box[1] as Vector2).y) > 0.5:
		half = Vector2(half.y, half.x)
	_add_shape(Rect2(box[0] - half, half * 2.0), tall, walls.size() - 1)


## Adds the bush cell `cell` of a map painted in cells; those side by side are one bush.
func add_cell(cell: Vector2i, kind: int) -> void:
	var id := walls.size()
	walls.append([])
	for step in MapCanvas.DIRECTIONS:
		var other: int = _bush_cells.get(cell + step, id)
		if other == id:
			continue
		for k in _wall.size():
			if _wall[k] == other:
				_wall[k] = id
		for near: Vector2i in _bush_cells:
			if _bush_cells[near] == other:
				_bush_cells[near] = id
	_bush_cells[cell] = id
	_add_shape(Rect2(Vector2(cell) * Rules.CELL_SIZE, Vector2.ONE * Rules.CELL_SIZE), WallKind.height(kind), id)


func _add_shape(shape: Variant, tall: int, id: int) -> void:
	var bounds: Rect2 = shape if shape is Rect2 else Rect2(shape[0], Vector2.ZERO).expand(shape[1])
	var first := Vector2i((bounds.position / BUCKET).floor())
	var last := Vector2i((bounds.end / BUCKET).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if not _buckets.has(Vector2i(x, y)):
				_buckets[Vector2i(x, y)] = []
			_buckets[Vector2i(x, y)].append(_shapes.size())
	_shapes.append(shape)
	_bounds.append(bounds)
	_tall.append(tall)
	_wall.append(id)


## The tufts of a wall, as [from, to] on its centre line.
static func tufts_of(segment: Dictionary) -> Array:
	var spec: Array = TUFTS[segment["kind"]]
	var dir: Vector2 = segment["dir"]
	var half: float = segment["thickness"] / 2.0
	var from: Vector2 = segment["a"] - dir * half
	var length: float = segment["a"].distance_to(segment["b"]) + half * 2.0
	var seed_ := hash(Vector2i(from.round()))
	var tufts: Array = []
	var at := 0.0
	var k := 0
	while at < length:
		var end := at + lerpf(spec[0], spec[1], _chance(seed_, k))
		if length - end < spec[0] + spec[3]:
			end = length
		tufts.append([from + dir * at, from + dir * end])
		at = end + lerpf(spec[2], spec[3], _chance(seed_, k + 1))
		k += 2
	return tufts


static func _chance(seed_: int, k: int) -> float:
	return (hash(Vector2i(seed_, k)) & 0xFFFF) / 65535.0


## How the tufts of a wall are drawn: [outline polygon, polygon, uvs, texture, tint,
## outline colour, middle] each.
static func drawings(segment: Dictionary) -> Array:
	var kind: int = segment["kind"]
	var dir: Vector2 = segment["dir"]
	var texture := SpriteBank.fill_of(segment)
	var draws: Array = []
	if kind == WallKind.WHEAT and not segment["cells"].is_empty():
		var look := MapGenerator.wall_look(kind, segment["cells"][segment["cells"].size() / 2])
		if look.begins_with("crop_"):
			return _plants(segment, SpriteBank.texture("fills/%s.png" % look.replace("crop_", "plants_")))
	for tuft: Array in tufts_of(segment):
		var seed_ := hash(Vector2i(tuft[0].round()))
		var tint := Color.WHITE.darkened(_chance(seed_, 9) * 0.12)
		var edge := WallKind.color(kind).darkened(0.72)
		if kind == WallKind.LAUNDRY:
			tint = CLOTHS[seed_ % CLOTHS.size()]
			edge = tint.darkened(0.7)
		var ragged := 0.0 if kind in [WallKind.LAUNDRY, WallKind.CURTAIN] else 2.5
		var polygon := _tuft_polygon(tuft, dir, TUFTS[kind][4], 0.0, ragged, seed_)
		tint.a = BENDS
		edge.a = BENDS
		draws.append([_tuft_polygon(tuft, dir, TUFTS[kind][4], 0.8, ragged, seed_), polygon,
			MapWalls.uvs(segment, polygon), texture, tint, edge, (tuft[0] + tuft[1]) / 2.0])
	return draws


## A row of plants seen from above (the four pictures side by side in `sheet`, tools/farm_sprites.py), as drawings().
static func _plants(segment: Dictionary, sheet: Texture2D) -> Array:
	var side := float(sheet.get_height())
	var dir: Vector2 = segment["dir"]
	var from: Vector2 = segment["a"] - dir * 2.0
	var length: float = segment["a"].distance_to(segment["b"]) + 4.0
	var count := maxi(roundi(length / PLANT_STEP), 1)
	var seed_ := hash(Vector2i(from.round()))
	var draws: Array = []
	for k in count + 1:
		var off := Vector2(_chance(seed_, k * 3) - 0.5, _chance(seed_, k * 3 + 1) - 0.5) * 4.0
		var middle := (from + dir * length * k / count + off).round()
		var which := hash(Vector2i(seed_, k * 3 + 2)) & 3
		var polygon := PackedVector2Array()
		var uvs := PackedVector2Array()
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			polygon.append(middle + (corner - Vector2(0.5, 0.5)) * side)
			uvs.append(Vector2((which + corner.x) / 4.0, corner.y))
		draws.append([polygon, polygon, uvs, sheet, Color(Color.WHITE.darkened(_chance(seed_, k + 90) * 0.14), BENDS), Color.TRANSPARENT, middle])
	return draws


## What runs along a wall through its gaps: the washing line, a curtain's rail, the
## furrow or the stems the tufts grow from. Drawn like a tuft without a texture.
static func line_drawing(segment: Dictionary) -> Array:
	var kind: int = segment["kind"]
	var thin := segment.duplicate()
	var color := Color(0.75, 0.72, 0.62)
	var depth := 1.0
	if kind not in [WallKind.LAUNDRY, WallKind.CURTAIN]:
		color = Color(0.24, 0.19, 0.12) if kind == WallKind.WHEAT else WallKind.color(kind).darkened(0.6)
		depth = 5.0
	var out: Vector2 = segment["dir"] * (segment["thickness"] - depth) / 2.0 # (as long as the wall)
	thin["a"] = segment["a"] - out
	thin["b"] = segment["b"] + out
	thin["thickness"] = depth
	return [MapWalls.polygon(thin), PackedVector2Array(), PackedVector2Array(), null, Color.WHITE, color, segment["a"]]


## A tuft from above: its two long sides ragged by up to `ragged` pixels (ears,
## twigs), its corners cut.
static func _tuft_polygon(tuft: Array, dir: Vector2, depth: float, grow: float, ragged: float, seed_: int) -> PackedVector2Array:
	var normal := dir.orthogonal()
	var length: float = tuft[0].distance_to(tuft[1]) + grow * 2.0
	var from: Vector2 = tuft[0] - dir * grow
	var half := depth / 2.0 + grow
	var cut := minf(minf(2.5, depth / 4.0), length / 4.0)
	var steps := maxi(roundi((length - cut * 2.0) / 2.5), 1) if ragged > 0.0 else 1
	var points := PackedVector2Array()
	for side in [-1.0, 1.0]:
		var row := PackedVector2Array([from + normal * side * (half - cut - ragged)])
		for k in steps + 1:
			var dent := ragged * (_chance(seed_, 20 + k + (50 if side > 0.0 else 0)) * 0.6 + (0.4 if k % 2 == 0 else 0.0))
			row.append(from + dir * (cut + (length - cut * 2.0) * k / steps) + normal * side * (half - dent))
		row.append(from + dir * length + normal * side * (half - cut - ragged))
		if side > 0.0:
			row.reverse()
		points.append_array(row)
	return points


## The shapes at least `height` high reaching into `area` (pixels) that hide something
## from `origin`: not those of a wall one stands in.
func _shapes_in(area: Rect2, origin: Vector2, height: int) -> Array[int]:
	var found: Array[int] = []
	var parted := {}
	var first := Vector2i((area.position / BUCKET).floor())
	var last := Vector2i((area.end / BUCKET).floor())
	var many := first != last
	var met := {}
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for k: int in _buckets.get(Vector2i(x, y), []):
				if _tall[k] < height or many and met.has(k):
					continue
				met[k] = true
				if not _bounds[k].grow(1.0).intersects(area):
					continue
				found.append(k)
				if _bounds[k].grow(PARTED).has_point(origin) and (_shapes[k] is Array and Geometry2D.get_closest_point_to_segment(origin, _shapes[k][0], _shapes[k][1]).distance_to(origin) < PARTED):
					parted[_wall[k]] = true
	if parted.is_empty():
		return found
	return found.filter(func(k: int) -> bool: return not parted.has(_wall[k]))


## True if a character at `at` brushes against such a wall or bush.
func touches(at: Vector2) -> bool:
	var reach := Rules.PLAYER_RADIUS * Rules.CELL_SIZE + 4.0
	for x in [floori((at.x - reach) / BUCKET), floori((at.x + reach) / BUCKET)]:
		for y in [floori((at.y - reach) / BUCKET), floori((at.y + reach) / BUCKET)]:
			for k: int in _buckets.get(Vector2i(x, y), []):
				var closest: Vector2 = at.clamp(_bounds[k].position, _bounds[k].end) if _shapes[k] is Rect2 \
					else Geometry2D.get_closest_point_to_segment(at, _shapes[k][0], _shapes[k][1])
				if closest.distance_to(at) < reach:
					return true
	return false


## Where the ray from `origin` along `direction` goes into and out of shape `k`, as
## distances; INF if it misses it.
func _crossing(k: int, origin: Vector2, direction: Vector2) -> Vector2:
	if _shapes[k] is Array:
		var a: Vector2 = _shapes[k][0] - origin
		var along: Vector2 = _shapes[k][1] - _shapes[k][0]
		var turn := direction.cross(along)
		if absf(turn) < 0.0001:
			return Vector2.INF
		var share := a.cross(direction) / turn
		var far := a.cross(along) / turn
		return Vector2(far, far) if share >= 0.0 and share <= 1.0 and far > 0.0 else Vector2.INF
	var rect: Rect2 = _shapes[k]
	var near := -INF
	var out := INF
	for axis in 2:
		if absf(direction[axis]) < 0.0001:
			if origin[axis] < rect.position[axis] or origin[axis] > rect.end[axis]:
				return Vector2.INF
			continue
		var one := (rect.position[axis] - origin[axis]) / direction[axis]
		var two := (rect.end[axis] - origin[axis]) / direction[axis]
		near = maxf(near, minf(one, two))
		out = minf(out, maxf(one, two))
	return Vector2(maxf(near, 0.0), out) if out > maxf(near, 0.0) else Vector2.INF


## Of all a ray crosses: x how far one sees clearly (to the far side of the first
## wall, or DEEP into it), y how far scraps show (SEE_THROUGH, less behind further ones).
static func _zone(crossings: Array) -> Vector2:
	if crossings.is_empty():
		return Vector2.INF
	crossings.sort()
	var near: float = crossings[0].x
	var out: float = crossings[0].y
	var zone := Vector2.INF
	for crossing: Vector2 in crossings:
		if crossing.x > out + JOINED:
			if zone == Vector2.INF and (near > 0.0 or out >= RIM): # (else one looks out from the rim of the first)
				var clear := minf(out, near + DEEP)
				zone = Vector2(clear, clear + SEE_THROUGH)
			if zone != Vector2.INF:
				if crossing.x >= zone.y:
					return zone
				zone.y = maxf(zone.y - FURTHER, crossing.x + PARTED)
			near = crossing.x
			out = crossing.y
		out = maxf(out, crossing.y)
	if zone != Vector2.INF or near <= 0.0 and out < RIM:
		return zone
	var clear := minf(out, near + DEEP)
	return Vector2(clear, clear + SEE_THROUGH)


## How far a viewer `height` high at `origin` sees along each of `rays` rays all around
## (ray i at TAU * i / rays): _zone() of each, INF where no soft wall is within `reach`.
func look(origin: Vector2, reach: float, height: int, rays: int) -> PackedVector2Array:
	var zones := PackedVector2Array()
	zones.resize(rays)
	zones.fill(Vector2.INF)
	var by_distance: Array[Vector2] = []
	for k in _shapes_in(Rect2(origin, Vector2.ZERO).grow(reach), origin, height):
		var near := origin.distance_to(origin.clamp(_bounds[k].position, _bounds[k].end))
		if near <= reach:
			by_distance.append(Vector2(near, k))
	by_distance.sort()
	var met := {} # ray -> what it crosses
	var ends := PackedFloat32Array() # nothing beyond this shows along the ray
	ends.resize(rays)
	ends.fill(reach)
	for item in by_distance:
		var k := int(item.y)
		var bounds := _bounds[k]
		var corners: Array = _shapes[k] if _shapes[k] is Array else [bounds.position, bounds.end,
			Vector2(bounds.position.x, bounds.end.y), Vector2(bounds.end.x, bounds.position.y)]
		var middle := (bounds.get_center() - origin).angle()
		var low := 0.0
		var high := 0.0
		for corner: Vector2 in corners:
			var off := angle_difference(middle, (corner - origin).angle())
			low = minf(low, off)
			high = maxf(high, off)
		if item.x <= 0.0: # (all around the one who stands in it)
			low = -PI
			high = PI
		for step in range(ceili((middle + low) / TAU * rays), floori((middle + high) / TAU * rays) + 1):
			var ray := posmod(step, rays)
			if item.x > ends[ray]:
				continue
			var crossing := _crossing(k, origin, Vector2.from_angle(TAU * ray / rays))
			if crossing.x > ends[ray]:
				continue
			if not met.has(ray):
				met[ray] = []
			met[ray].append(crossing)
			if _shapes[k] is Array: # (a bush may go on in its next part)
				ends[ray] = minf(ends[ray], crossing.y + SEE_THROUGH + JOINED)
	for ray: int in met:
		zones[ray] = _zone(met[ray])
	return zones


## How much of something `half_wide` pixels to either side of `target` shows to a
## viewer `height` high at `origin` past the soft walls: 0 nothing, 1 all of it.
func open_share(origin: Vector2, target: Vector2, half_wide: float, height: int) -> float:
	var distance := origin.distance_to(target)
	if _shapes.is_empty() or distance < 1.0:
		return 1.0
	var between := _shapes_in(Rect2(origin, Vector2.ZERO).expand(target).grow(half_wide), origin, height)
	if between.is_empty():
		return 1.0
	var forward := (target - origin) / distance
	var shown := 0
	for across in range(-2, 3):
		var aim := target + forward.orthogonal() * half_wide * across * 0.45
		var direction := origin.direction_to(aim)
		var crossings: Array = []
		for k in between:
			var crossing := _crossing(k, origin, direction)
			if crossing != Vector2.INF:
				crossings.append(crossing)
		var zone := _zone(crossings)
		for along in range(-2, 3):
			var far := origin.distance_to(aim) + half_wide * along * 0.45
			if far <= zone.x or far < zone.y and _openness(origin + direction * far) < OPEN[_band(far - zone.x)]:
				shown += 1
	return shown / 25.0


## True if no soft wall at least `height` high stands between the two points.
func is_clear(origin: Vector2, target: Vector2, height: int) -> bool:
	var way := origin.direction_to(target)
	var distance := origin.distance_to(target)
	return not _shapes_in(Rect2(origin, Vector2.ZERO).expand(target).grow(1.0), origin, height).any(func(k: int) -> bool:
		return _crossing(k, origin, way).x < distance)


static func _band(behind: float) -> int:
	return 0 if behind < BANDS[1] else 1 if behind < BANDS[2] else 2


## Which share of the ground opens before `at` (pixels) does: it shows where that is
## less than OPEN of its band.
static func _openness(at: Vector2) -> float:
	_make_scraps()
	return _open[posmod(floori(at.y), SCRAPS) * SCRAPS + posmod(floori(at.x), SCRAPS)]


## The pattern of the scraps: small blots of smooth noise, ranked.
static func _make_scraps() -> void:
	if not _open.is_empty():
		return
	var ranked: Array[Vector2] = []
	for y in SCRAPS:
		for x in SCRAPS:
			ranked.append(Vector2(_noise(x, y, 8) + _noise(x, y, 4) * 0.45, y * SCRAPS + x))
	ranked.sort()
	_open.resize(ranked.size())
	for k in ranked.size():
		_open[int(ranked[k].y)] = float(k) / ranked.size()


static func _noise(x: int, y: int, step: int) -> float:
	var wrap := SCRAPS / step
	var corner := func(cx: int, cy: int) -> float: return _chance(step * 1000 + cy % wrap, cx % wrap)
	var across := smoothstep(0.0, 1.0, float(x % step) / step)
	return lerpf(lerpf(corner.call(x / step, y / step), corner.call(x / step + 1, y / step), across),
		lerpf(corner.call(x / step, y / step + 1), corner.call(x / step + 1, y / step + 1), across),
		smoothstep(0.0, 1.0, float(y % step) / step))


## The fog of band `band`, white, with its holes; repeats every SCRAPS pixels.
static func scraps_texture(band: int) -> Texture2D:
	if _textures.is_empty():
		_make_scraps()
		for k in OPEN.size():
			var data := PackedByteArray()
			data.resize(_open.size() * 4)
			data.fill(255)
			for i in _open.size():
				if _open[i] < OPEN[k]:
					data[i * 4 + 3] = int(HAZE[k] * 255)
				elif _open[i] < OPEN[k] * 1.25: # (their rims)
					data[i * 4 + 3] = int((HAZE[k] + 1.0) / 2.0 * 255)
			_textures.append(ImageTexture.create_from_image(Image.create_from_data(SCRAPS, SCRAPS, false, Image.FORMAT_RGBA8, data)))
	return _textures[band]


## Adds the tufts in view, those of the first soft wall one looks at, to `outlines` and
## `fills`, for drawing them above the fog. `clear`: how far each ray sees clearly.
func add_front_tufts(origin: Vector2, reach: float, height: int, clear: PackedFloat32Array, outlines: DrawBatch, fills: DrawBatch) -> void:
	var rays := clear.size()
	for k in _shapes_in(Rect2(origin, Vector2.ZERO).grow(reach), origin, height):
		for draw: Array in walls[_wall[k]]:
			var offset: Vector2 = draw[6] - origin
			var far := offset.length()
			if far > reach:
				continue
			var ray := floori(fposmod(offset.angle(), TAU) / TAU * rays)
			if far > maxf(clear[ray % rays], clear[(ray + 1) % rays]) + PARTED:
				continue
			if draw.size() < 9: # cut into triangles the first time it is seen
				draw.append(DrawBatch.part(draw[0], PackedVector2Array(), null, draw[5]))
				draw.append(DrawBatch.part(draw[1], draw[2], draw[3], draw[4]))
			outlines.add_part(draw[7])
			fills.add_part(draw[8])
