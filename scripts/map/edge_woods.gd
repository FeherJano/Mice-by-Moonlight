class_name EdgeWoods
extends MeshInstance2D
## The wood around a forest map (MapEdge draws the ground under it): trees, bushes and rocks one by one,
## some near the edge, others further off, so that they slide past each other as one walks along it.
##
## All in the same perspective as the walls of the other maps: the foot stays, what is higher lies further from
## the middle of the screen. A trunk is round, so one upright picture does, whichever way it leans. Whatever is no
## pillar (bushes, rocks, the green of the firs) is a pile of flat slices (PILES), each moved out as far as it is
## high: so it has a body and never turns. The shader does the moving; the mesh is one for the whole map. Those further off come first in it, so that the nearer ones cover them.

## The columns of sprites/edges/woods.png (tools/hospital_sprites.py, WOODS); its rows: the foot first.
enum Kind { PINE, PINE_BENT, PINE_THIN, BIRCH, OAK, DEAD, TIER, TIER_DARK, LEAVES, LEAVES_BARE, STONE, MOSS }
const TALL := [Kind.PINE, Kind.PINE, Kind.PINE_BENT, Kind.PINE_THIN, Kind.PINE_THIN, Kind.BIRCH, Kind.OAK, Kind.DEAD]
## What is piled up of slices: [kind, how high (1: as a tree is), how wide (1: 48 pixels), how light] each.
const PILES := {
	"fir": [[Kind.TIER_DARK, 0.04, 0.95, 0.35], [Kind.TIER, 0.13, 0.86, 0.45], [Kind.TIER_DARK, 0.22, 0.75, 0.55], [Kind.TIER, 0.31, 0.63, 0.65],
		[Kind.TIER_DARK, 0.4, 0.5, 0.75], [Kind.TIER, 0.49, 0.36, 0.85], [Kind.TIER, 0.57, 0.2, 1.0]],
	"crown": [[Kind.TIER_DARK, 0.5, 1.0, 0.45], [Kind.TIER, 0.63, 0.85, 0.6], [Kind.TIER_DARK, 0.76, 0.65, 0.75], [Kind.TIER, 0.88, 0.42, 0.9]],
	"bush": [[Kind.LEAVES_BARE, 0.0, 0.8, 0.15], [Kind.LEAVES, 0.04, 0.82, 0.4], [Kind.LEAVES_BARE, 0.08, 0.74, 0.6], [Kind.LEAVES, 0.12, 0.6, 0.8], [Kind.LEAVES_BARE, 0.15, 0.38, 1.0]],
	"hedge": [[Kind.LEAVES_BARE, 0.0, 0.62, 0.15], [Kind.LEAVES_BARE, 0.06, 0.66, 0.35], [Kind.LEAVES_BARE, 0.13, 0.66, 0.5], [Kind.LEAVES_BARE, 0.2, 0.64, 0.7], [Kind.LEAVES_BARE, 0.25, 0.52, 0.9]], # (clipped)
	"leaves": [[Kind.LEAVES, 0.5, 1.2, 0.3], [Kind.LEAVES_BARE, 0.62, 1.4, 0.45], [Kind.LEAVES_BARE, 0.75, 1.3, 0.6], [Kind.LEAVES_BARE, 0.88, 0.9, 0.8]], # (the crown of a garden tree)
	"tuft": [[Kind.LEAVES_BARE, 0.0, 0.52, 0.05], [Kind.LEAVES, 0.03, 0.44, 0.3], [Kind.LEAVES_BARE, 0.06, 0.3, 0.55]], # (at the foot of a tree)
	"low": [[Kind.LEAVES_BARE, 0.0, 0.95, 0.05], [Kind.LEAVES_BARE, 0.03, 0.85, 0.3], [Kind.LEAVES, 0.05, 0.6, 0.5]],
	"sapling": [[Kind.TIER_DARK, 0.02, 0.6, 0.35], [Kind.TIER, 0.09, 0.5, 0.5], [Kind.TIER_DARK, 0.16, 0.36, 0.7], [Kind.TIER, 0.23, 0.2, 0.95]],
	"rock": [[Kind.STONE, 0.0, 0.72, 0.1], [Kind.STONE, 0.035, 0.7, 0.35], [Kind.STONE, 0.07, 0.64, 0.6], [Kind.STONE, 0.1, 0.52, 0.85], [Kind.MOSS, 0.12, 0.34, 0.9]],
}
const BRINK := ["bush", "bush", "bush", "bush", "low", "low", "low", "sapling", "sapling", "tuft", "tuft", "rock"] ## What stands along the edge itself.
const PICTURE := Vector2(48, 96) ## Pixels of one.
const DEEP := 7 ## Cells from the edge to the furthest of them.
const APART := [0.0, 2.3, 2.1, 1.9, 1.8, 1.7, 1.7, 1.7] ## Cells between two trees, by how far off they stand.
const OPENING := 1 ## Cells left free on both sides of the way behind an exit gate.

const SHADER := "shader_type canvas_item;
uniform sampler2D distances : filter_linear, repeat_disable; // as in MapEdge
uniform vec2 cells;
uniform float margin;
uniform float kinds;
const float CELL = 16.0;
const float RISE = 0.25; // (as in MapEdge: how far out the top of the picture lies)
const float LEAN = 0.55; // less aslant than the uprights of a wall: a lone trunk would look fallen
const vec2 PICTURE = vec2(48.0, 96.0);
varying vec2 place;
varying vec2 spot;
varying flat float shade;
varying float high;
varying flat float flat_one; // a slice, seen from above
varying flat float solid; // a face of something built (EdgeStreet)
varying flat vec2 way; // away from the map

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// UV.x: twice the kind, and one more at its right side; UV.y: ten times the way out (across + 1 + 3 * (down + 1),
// 9 more for a flat slice), and one more at the top. (Of a built thing's corner, 18 more: its place in the picture;
// COLOR: how near the corner of the map is where it meets the next side, light, whether that is right or below, height.) COLOR: half the width, light, mirrored, height / 1.5.
void vertex() {
	vec2 eye = (inverse(SCREEN_MATRIX * CANVAS_MATRIX * MODEL_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float kind = floor(UV.x / 2.0 + 0.1);
	float right = floor(mod(UV.x, 2.0) + 0.1);
	float code = floor(UV.y / 10.0 + 0.05);
	float top = floor(mod(UV.y, 10.0) + 0.1);
	solid = code > 17.5 ? 1.0 : 0.0;
	flat_one = code > 8.5 && code < 17.5 ? 1.0 : 0.0;
	code -= flat_one * 9.0 + solid * 18.0;
	way = vec2(mod(code, 3.0) - 1.0, floor(code / 3.0 + 0.1) - 1.0);
	vec2 off = VERTEX - eye;
	vec2 from = clamp(abs(off), 13.0 * CELL, 24.0 * CELL);
	vec2 lean = vec2(way.x != 0.0 ? way.x * from.x : clamp(off.x, -from.y * LEAN, from.y * LEAN),
		way.y != 0.0 ? way.y * from.y : clamp(off.y, -from.x * LEAN, from.x * LEAN)) * RISE;
	float wide = COLOR.r * 2.0 * PICTURE.x;
	float height = COLOR.a * 1.5;
	if (solid > 0.5) {
		// Towards a corner of the map it leans along just as far as what stands on the other side leans out:
		// so the two meet from foot to top.
		vec2 met = (COLOR.b > 0.5 ? 1.0 : -1.0) * from * RISE;
		lean = vec2(way.x == 0.0 ? mix(lean.x, met.x, COLOR.r) : lean.x, way.y == 0.0 ? mix(lean.y, met.y, COLOR.r) : lean.y);
		VERTEX += lean * height;
		high = height;
	} else if (flat_one > 0.5) {
		VERTEX += lean * height + (vec2(right, top) - 0.5) * wide * (1.0 + RISE * height);
		high = height;
	} else {
		vec2 up = normalize(lean);
		// (what is higher is nearer to the eye, and so a little bigger)
		VERTEX += lean * height * top + vec2(-up.y, up.x) * (right - 0.5) * wide * (1.0 + RISE * top);
		high = top * height;
	}
	place = VERTEX + margin * CELL;
	spot = vec2((kind + (COLOR.b > 0.5 ? 1.0 - right : right)) / kinds, flat_one > 0.5 ? top * 0.5 : top);
	if (solid > 0.5) {
		spot = vec2(UV.x, mod(UV.y, 10.0));
	}
	shade = COLOR.g;
}

void fragment() {
	// Whole pixels, like the rest of the art.
	vec2 at = floor(place) + 0.5;
	vec2 half_texel = vec2(0.5 / (PICTURE.x * kinds), 0.5 / PICTURE.y);
	vec2 seen = spot;
	mat2 steps = mat2(dFdx(place), dFdy(place));
	if (abs(determinant(steps)) > 0.000001) {
		seen += mat2(dFdx(spot), dFdy(spot)) * (inverse(steps) * (at - place));
	}
	float column = floor(spot.x * kinds) / kinds;
	seen = solid > 0.5 ? clamp(seen, half_texel, 1.0 - half_texel) : clamp(seen, vec2(column, 0.0) + half_texel, vec2(column + 1.0 / kinds, flat_one > 0.5 ? 0.5 : 1.0) - half_texel);
	vec4 color = texture(TEXTURE, seen);
	// (Nor over the ground of the map, where its edge turns; leaves reach over it a little.)
	if (color.a < 0.5 || texelFetch(distances, ivec2((at + way * flat_one * 5.0) / CELL), 0).r == 0.0) {
		discard;
	}
	// Lost in the dark, the further off and the higher, in small steps broken up by the grain.
	float far = texture(distances, at / CELL / cells).r * 16.0 - 0.5;
	float left = (1.0 - smoothstep(1.6, 8.0, far)) * (1.0 - smoothstep(0.5, 1.0, high) * 0.8) * mix(0.55, 1.0, shade);
	left = clamp(floor(left * 14.0 + 0.5 + (hash(floor(at / 2.0)) - 0.5) * 0.8) / 14.0, 0.0, 1.0);
	if (color.a < 0.9) { // a light of its own reaches further
		left = max(left, 0.85 * (1.0 - smoothstep(4.0, 9.0, far)));
	}
	COLOR = vec4(mix(vec3(0.02, 0.02, 0.04), color.rgb, left), 1.0);
}"

static var _shader: Shader


## Plants the wood around the ground floor of `world`. `distances`: MapEdge._distances() as a texture and as
## bytes, `size` cells of it.
func setup(world: WorldMap, distances: Texture2D, data: PackedByteArray, size: Vector2i) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	texture = SpriteBank.texture("edges/%s.png" % _picture())
	var paint := ShaderMaterial.new()
	paint.shader = _shader
	paint.set_shader_parameter("distances", distances)
	paint.set_shader_parameter("cells", Vector2(size))
	paint.set_shader_parameter("margin", float(MapEdge.MARGIN))
	paint.set_shader_parameter("kinds", texture.get_width() / PICTURE.x)
	material = paint
	mesh = _mesh(_plant(world, data, size))


func _picture() -> String:
	return "woods"


## [foot (pixels), kind, way out (Vector2i), width, light, mirrored, height, flat] of each picture, those furthest off first.
func _plant(world: WorldMap, data: PackedByteArray, size: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(MapGenerator.layout_name) + MapGenerator.ground_size.x
	var rows: Array = []
	for step in DEEP + 1:
		rows.append([])
	var last := mini(size.x, MapGenerator.ground_size.x + MapEdge.MARGIN * 2)
	for y in size.y:
		for x in last:
			var step := data[y * size.x + x] / 16
			if step > 0 and step <= DEEP:
				rows[step].append(Vector2i(x, y))
	var placed: Array = []
	var trees := {} # cell -> foot
	for step in range(1, DEEP + 1): # (the nearest choose first)
		LoadTick.tick()
		var row: Array = []
		for cell: Vector2i in rows[step]:
			var out := _way_out(data, size, cell, step)
			if out[0] == Vector2i.ZERO:
				continue
			var ground: Vector2i = cell + out[1] - Vector2i.ONE * MapEdge.MARGIN
			if _is_open(world, ground, out[0]):
				continue
			var foot := (Vector2(cell) + Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9)) - Vector2.ONE * MapEdge.MARGIN) * Rules.CELL_SIZE
			var mirrored := rng.randf() < 0.5
			var light := rng.randf()
			if step == 1: # the brink itself: thorns all along it
				foot = foot.lerp((Vector2(cell) + Vector2.ONE * 0.5 + Vector2(out[0]) * 0.35 - Vector2.ONE * MapEdge.MARGIN) * Rules.CELL_SIZE, 0.75)
				var what: String = BRINK[rng.randi_range(0, BRINK.size() - 1)]
				_pile(row, what, foot + Vector2(out[0]) * rng.randf_range(0.0, 7.0), out[0], rng.randf_range(0.7, 1.35) if what != "rock" else rng.randf_range(0.6, 1.0), light, rng)
				continue
			var roll := rng.randf()
			if roll < 0.55 and _is_free(trees, cell, foot, APART[step] * Rules.CELL_SIZE):
				var kind: int = TALL[rng.randi_range(0, TALL.size() - 1)]
				var size_of := rng.randf_range(0.75, 1.25)
				trees[cell] = foot
				row.append([foot, kind, out[0], size_of, light, mirrored, size_of, false])
				if kind <= Kind.PINE_THIN:
					_pile(row, "crown", foot, out[0], size_of, light, rng)
				_pile(row, "tuft", foot, out[0], size_of * (1.5 if kind == Kind.OAK else 1.1), light, rng)
			elif roll > 0.93:
				_pile(row, "fir", foot, out[0], rng.randf_range(0.75, 1.1), light, rng)
			elif roll > 0.8:
				_pile(row, "bush" if roll < 0.9 else "rock", foot, out[0], rng.randf_range(0.8, 1.2), light, rng)
		placed.append(row)
	placed.reverse()
	var all: Array = []
	for row: Array in placed:
		all.append_array(row)
	return all


## Adds the slices of a pile to `row`, the lowest first.
static func _pile(row: Array, what: String, foot: Vector2, out: Vector2i, size: float, light: float, rng: RandomNumberGenerator) -> void:
	for one: Array in PILES[what]:
		row.append([foot, one[0], out, one[2] * size, one[3] * (0.4 + 0.6 * light), rng.randf() < 0.5, one[1] * size, true])


## Which way the wood goes on from the ground nearest to `cell`, and where that ground is seen from there.
static func _way_out(data: PackedByteArray, size: Vector2i, cell: Vector2i, step: int) -> Array:
	var best := Vector2i.ZERO
	for reach in range(1, step + 1):
		for way: Vector2i in MapCanvas.DIRECTIONS:
			var there := cell + way * reach
			if best == Vector2i.ZERO and Rect2i(Vector2i.ZERO, size).has_point(there) and data[there.y * size.x + there.x] == 0:
				best = way * reach
	if best == Vector2i.ZERO:
		for y in range(-step, step + 1):
			for x in range(-step, step + 1):
				var there := cell + Vector2i(x, y)
				if Rect2i(Vector2i.ZERO, size).has_point(there) and data[there.y * size.x + there.x] == 0 \
						and (best == Vector2i.ZERO or Vector2i(x, y).length_squared() < best.length_squared()):
					best = Vector2i(x, y)
	return [-best.sign(), best]


## True behind an exit gate, where a way goes on into the wood, and over a lake that goes on there.
static func _is_open(world: WorldMap, ground: Vector2i, out: Vector2i) -> bool:
	if world.kind_at(ground) == WallKind.WATER:
		return true
	if out.x != 0 and out.y != 0:
		return false
	var along := Vector2i(absi(out.y), absi(out.x))
	for k in range(-OPENING, OPENING + 1):
		if world.kind_at(ground + along * k) == WallKind.GATE:
			return true
	return false


static func _is_free(trees: Dictionary, cell: Vector2i, foot: Vector2, apart: float) -> bool:
	for y in range(-3, 4):
		for x in range(-3, 4):
			var other: Variant = trees.get(cell + Vector2i(x, y))
			if other != null and foot.distance_to(other) < apart:
				return false
	return true


static func _mesh(things: Array) -> ArrayMesh:
	var made := ArrayMesh.new()
	if things.is_empty():
		return made
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for thing: Array in things:
		var first := points.size()
		if thing.size() == 4: # a face of a built thing (EdgeStreet)
			var from: int = thing[2].x + 1 + 3 * (thing[2].y + 1) + 18
			for k in 4:
				var corner: Vector4 = thing[0][k]
				points.append(Vector2(corner.x, corner.y))
				uvs.append(Vector2(thing[1][k].x, from * 10 + thing[1][k].y))
				colors.append(Color(absf(corner.w), thing[3], 1.0 if corner.w > 0.0 else 0.0, corner.z / 1.5))
			indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
			continue
		var way: Vector2i = thing[2]
		var code := way.x + 1 + 3 * (way.y + 1) + (9 if thing[7] else 0)
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			points.append(thing[0])
			uvs.append(Vector2(thing[1] * 2 + corner.x, code * 10 + corner.y))
			colors.append(Color(thing[3] / 2.0, thing[4], 1.0 if thing[5] else 0.0, thing[6] / 1.5))
		for k: int in [0, 1, 2, 0, 2, 3]:
			indices.append(first + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var box := made.get_aabb()
	made.custom_aabb = box.grow(MapEdge.DEPTH * Rules.CELL_SIZE) # (they lean out of it)
	return made
