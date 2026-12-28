class_name MapEdge
extends Node2D
## (Of an indoor map: the building's outer wall as one sees it from inside and a little from above, in
## perspective: foreshortened, its uprights leaning away from the middle of the screen. What is on it:
## assets/sprites/edges/; round its yards the wall from outside. Beyond its top all is dark.)
## The edge of the playable area: a sheer cliff all around it, rising in ledges that get
## darker and darker until they are lost in the black. Nothing gets over it.
##
## It covers the BORDER cells next to the ground (and what lies beyond the map), DEPTH cells
## deep. How far each cell is from the ground goes to the shader as a small picture; the
## shader makes the rock from it. The fog lets one see into it as deep as it goes
## (FogOfWar._into_edge()), and the camera shows it (PlayerCharacter._fit_camera()).

const DEPTH := 8 ## Cells until all is black.
const WALL_CELLS := 6 ## Of a building: so far up one sees its outer wall.
const MARGIN := DEPTH + 1 ## Cells around the map that belong to it, too.

const SHADER := "shader_type canvas_item;
// Distances from the ground in cells, one texel per cell, 16 to the full 1.0.
uniform sampler2D distances : filter_linear, repeat_disable;
uniform vec2 cells;
uniform float depth;
uniform float margin;
uniform vec3 rock = vec3(0.36, 0.37, 0.41);
uniform bool building = false;
// How far the ground is, straight on: from the right, from below, from the left, from above (cells, 0:
// not that way), or for the cells beyond a corner (128 + across, down). Its last bit but one: under the open sky.
uniform sampler2D ways : filter_nearest, repeat_disable;
uniform sampler2D wall : filter_nearest, repeat_enable;
uniform sampler2D yard : filter_nearest, repeat_enable;
const float CELL = 16.0;
const vec2 WALL = vec2(384.0, 96.0); // a picture of a wall
const float RISE = 0.21; // the top of a wall lies this much further out than its foot
const float LEAN = 1.1; // uprights lean at most so far
const float TOP = 9.0; // how thick the wall is

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How high the rock is at a point (pixels): ledges with crooked rims.
float distance_at(vec2 at) {
	return texture(distances, at / CELL / cells).r * 16.0;
}

float ledge(vec2 at) {
	float d = distance_at(at) - 0.5 + (noise(at / 14.0) - 0.5) * 0.9 + (noise(at / 5.0) - 0.5) * 0.3;
	return floor(max(d, 0.0) / 1.25);
}

varying vec2 place;
varying flat vec2 eye; // the point right below the camera, like place

void vertex() {
	place = VERTEX + margin * CELL;
	eye = floor((inverse(SCREEN_MATRIX * CANVAS_MATRIX * MODEL_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xy + margin * CELL) + 0.5;
}

// How far the foot of a wall is from below the eye, across and down (pixels; never too near, else
// one would see nothing of the wall, nor too far).
vec2 away(vec2 foot) {
	return clamp(abs(foot - eye), 13.0 * CELL, 24.0 * CELL);
}

void fragment() {
	vec2 at = floor(place) + 0.5; // whole pixels, like the rest of the art
	float ring = texelFetch(distances, ivec2(at / CELL), 0).r;
	if (ring == 0.0) {
		discard; // ground
	}
	if (building) {
		vec2 inside = mod(at, CELL);
		ivec4 near = ivec4(texelFetch(ways, ivec2(at / CELL), 0) * 255.0 + 0.5);
		bool open_sky = (near.x & 64) != 0;
		vec2 off = vec2(0.0); // from the wall's foot: across, down
		vec2 foot = at;
		bool sideways = false; // the wall is on the left or the right of the room
		float seam = 1.0;
		if ((near.x & 128) != 0) { // beyond a corner of the room: its two walls meet
			bvec2 beyond = bvec2((near.x & 16) != 0, (near.x & 32) != 0);
			off = vec2(float(near.x & 15), float(near.y & 15)) * CELL - CELL;
			off += vec2(beyond.x ? inside.x : CELL - inside.x, beyond.y ? inside.y : CELL - inside.y);
			foot += vec2(beyond.x ? -off.x : off.x, beyond.y ? -off.y : off.y);
			vec2 part = off / (away(foot) * RISE);
			sideways = part.x > part.y;
			seam = abs(part.x - part.y);
		} else {
			float up = 1000.0;
			float least = 1000.0;
			ivec4 far = near & ivec4(15);
			vec4 inner = vec4(CELL - inside.x, CELL - inside.y, inside.x, inside.y);
			for (int k = 0; k < 4; k++) {
				float here = float(far[k] - 1) * CELL + inner[k];
				vec2 there = away(at + (k == 0 ? vec2(here, 0.0) : k == 1 ? vec2(0.0, here) : k == 2 ? vec2(-here, 0.0) : vec2(0.0, -here)));
				float part = here / ((k == 0 || k == 2 ? there.x : there.y) * RISE + TOP);
				if (far[k] > 0 && part < least) { // (where the wall turns, the one it is lower on)
					least = part;
					up = here;
					sideways = k == 0 || k == 2;
				}
			}
			off = vec2(up);
			if (sideways) {
				foot.x += far.x > 0 && float(far.x - 1) * CELL + inner.x == up ? up : -up;
			} else {
				foot.y += far.y > 0 && float(far.y - 1) * CELL + inner.y == up ? up : -up;
			}
		}
		float up = sideways ? off.x : off.y;
		float from = sideways ? away(foot).x : away(foot).y;
		float nearer = 1.0 - from / (from + up); // what is higher is closer to the eye, and so further out
		float high = nearer / (1.0 - 1.0 / (1.0 + RISE)); // 0 at the foot, 1 at the top
		float along = sideways ? at.y : at.x;
		along -= clamp(along - (sideways ? eye.y : eye.x), -from * LEAN, from * LEAN) * nearer;
		vec3 dark = vec3(0.02, 0.02, 0.04);
		float top = up - from * RISE;
		vec3 color = dark;
		if (up < 900.0 && high < 1.0) {
			for (int k = 0; k < 3; k++) { // (rows of the picture fall together)
				vec2 spot = vec2(floor(along) + 0.5, clamp(high * WALL.y + float(k - 1) * 0.6, 0.5, WALL.y - 0.5)) / WALL;
				color += (open_sky ? texture(yard, spot).rgb : texture(wall, spot).rgb) / 3.0;
			}
			bool shaded = sideways ? foot.x < at.x : foot.y < at.y; // the walls on the right and below look away from the light
			float light = (sideways ? 0.78 : 0.92) - (shaded ? 0.16 : 0.0);
			light *= mix(0.62, 1.0, smoothstep(0.0, 0.45, high)); // dim at the floor
			light *= mix(0.55, 1.0, smoothstep(0.0, 0.12, seam)); // and in the corners
			color *= floor(light * 16.0 + 0.5) / 16.0;
		} else if (up < 900.0 && top < TOP) { // the top of the wall, cut off
			color = open_sky ? vec3(0.27, 0.19, 0.17) : vec3(0.36, 0.36, 0.35);
			color *= 0.9 + hash(floor(at / 2.0)) * 0.16;
			if (top < 1.0 || top >= TOP - 1.0) {
				color = dark;
			}
		}
		COLOR = vec4(color, 1.0);
	} else {
	float d = distance_at(at) - 0.5;
	float here = ledge(at);
	// The light comes from the top left: a rim that rises away from it is bright, one that
	// rises towards it lies in the shadow of the ledge above.
	float lit = ledge(at + vec2(2.0, 2.0)) - ledge(at - vec2(2.0, 2.0));
	float grain = floor(noise(at / 3.0) * 3.0) / 3.0 * 0.16 + hash(floor(at / 2.0)) * 0.08;
	float cracks = smoothstep(0.05, 0.0, abs(noise(at / 11.0 + 40.0) - 0.5)) * 0.22;
	float light = 0.62 + grain - cracks + clamp(lit, -1.0, 1.0) * 0.26;
	if (here != ledge(at + vec2(0.0, 1.0)) || here != ledge(at + vec2(1.0, 0.0))) {
		light *= 0.45; // the line between two ledges
	}
	// Its foot, where it meets the ground: a dark outline.
	vec2 inside = mod(at, CELL);
	ivec2 cell = ivec2(at / CELL);
	bool foot = inside.x < 1.0 && texelFetch(distances, cell - ivec2(1, 0), 0).r == 0.0
		|| inside.x > CELL - 1.0 && texelFetch(distances, cell + ivec2(1, 0), 0).r == 0.0
		|| inside.y < 1.0 && texelFetch(distances, cell - ivec2(0, 1), 0).r == 0.0
		|| inside.y > CELL - 1.0 && texelFetch(distances, cell + ivec2(0, 1), 0).r == 0.0;
	if (foot) {
		light = 0.12;
	}
	// Into the black, in small steps like the shades of the rest, broken up by the grain.
	float left = clamp(1.0 - (d + (hash(floor(at / 2.0) + 7.0) - 0.5) * 0.5) / (depth - 1.0), 0.0, 1.0);
	left = floor(left * left * 14.0 + 0.5) / 14.0;
	COLOR = vec4(mix(vec3(0.02, 0.02, 0.04), rock * light, left), 1.0);
	}
}"

static var _shader: Shader

var _size := Vector2.ZERO # cells, the margins included


## Finds the edge of the map `world` has built.
func setup(world: WorldMap) -> void:
	var size := Vector2i(MapGenerator.width, MapGenerator.height) + Vector2i.ONE * MARGIN * 2
	_size = Vector2(size)
	var picture := Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
	picture.set_data(size.x, size.y, false, Image.FORMAT_R8, _distances(world, size))
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var rock := ShaderMaterial.new()
	rock.shader = _shader
	rock.set_shader_parameter("distances", ImageTexture.create_from_image(picture))
	rock.set_shader_parameter("cells", _size)
	rock.set_shader_parameter("depth", float(DEPTH))
	rock.set_shader_parameter("margin", float(MARGIN))
	rock.set_shader_parameter("building", MapGenerator.building != "")
	if MapGenerator.style != "":
		rock.set_shader_parameter("rock", StyleTheme.STYLES[MapGenerator.style]["cliff"])
	if MapGenerator.building != "":
		var ways := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		ways.set_data(size.x, size.y, false, Image.FORMAT_RGBA8, _ways(world, size, picture.get_data()))
		rock.set_shader_parameter("ways", ImageTexture.create_from_image(ways))
		rock.set_shader_parameter("wall", SpriteBank.texture("edges/%s.png" % MapGenerator.building))
		rock.set_shader_parameter("yard", SpriteBank.texture("edges/yard.png"))
	material = rock
	queue_redraw()


## For every cell the way from the ground, 16 to a cell (0: ground), counted in rings that
## are octagons around a corner (edges at multiples of 45 degrees, like all here).
static func _distances(world: WorldMap, size: Vector2i) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(size.x * size.y)
	data.fill(255)
	var ring := PackedInt32Array()
	for y in MapGenerator.height:
		LoadTick.tick()
		for x in MapGenerator.width:
			var kind := world.kind_at(Vector2i(x, y))
			if kind == WallKind.BORDER:
				continue
			var i := (y + MARGIN) * size.x + x + MARGIN
			data[i] = 0
			if kind != WallKind.AIR: # (around an upper floor there is air, no rock)
				ring.append(i)
	var straight := PackedInt32Array([-size.x, 1, size.x, -1])
	var round_about := PackedInt32Array([-size.x, 1, size.x, -1, -size.x - 1, -size.x + 1, size.x - 1, size.x + 1])
	for step in range(1, MARGIN + 1):
		var next := PackedInt32Array()
		for i in ring:
			for way in (straight if step % 2 == 0 else round_about):
				var other := i + way
				if other >= 0 and other < data.size() and data[other] == 255:
					data[other] = step * 16
					next.append(other)
		ring = next
	return data


## For the cells of a building's outer wall, where the nearest ground is (see "ways" in the shader).
static func _ways(world: WorldMap, size: Vector2i, distances: PackedByteArray) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(size.x * size.y * 4)
	for y in size.y:
		LoadTick.tick()
		for x in size.x:
			var i := y * size.x + x
			if distances[i] == 0 or distances[i] == 255:
				continue
			var found := Vector2i.ZERO # (the ground cell, seen from here)
			var straight: Array[int] = [0, 0, 0, 0]
			for reach in range(1, WALL_CELLS + 1):
				for k in 4:
					var there := Vector2i(x, y) + MapCanvas.DIRECTIONS[k] * reach
					if there.x >= 0 and there.y >= 0 and there.x < size.x and there.y < size.y and distances[there.y * size.x + there.x] == 0:
						straight[k] = reach
						found = MapCanvas.DIRECTIONS[k] * reach
				if found != Vector2i.ZERO:
					break
				for k in range(1 - reach, reach): # (a corner)
					for off: Vector2i in [Vector2i(k, reach), Vector2i(k, -reach), Vector2i(reach, k), Vector2i(-reach, k), Vector2i(reach, reach), Vector2i(-reach, reach), Vector2i(reach, -reach), Vector2i(-reach, -reach)]:
						var there := Vector2i(x, y) + off
						if off.x != 0 and off.y != 0 and there.x >= 0 and there.y >= 0 and there.x < size.x and there.y < size.y and distances[there.y * size.x + there.x] == 0 \
								and (found == Vector2i.ZERO or off.length_squared() < found.length_squared()):
							found = off
				if found != Vector2i.ZERO:
					break
			if found != Vector2i.ZERO: # (where the wall turns there is ground on another side, too)
				for k in 4:
					for reach in range(1, WALL_CELLS + 1):
						var there := Vector2i(x, y) + MapCanvas.DIRECTIONS[k] * reach
						if straight[k] == 0 and Rect2i(Vector2i.ZERO, size).has_point(there) and distances[there.y * size.x + there.x] == 0:
							straight[k] = reach
				if found.x != 0 and found.y != 0 and straight[0] + straight[2] > 0 and straight[1] + straight[3] > 0: # (a post at that corner)
					var k := 0 if straight[0] > 0 else 2
					found = MapCanvas.DIRECTIONS[k] * straight[k]
			if found == Vector2i.ZERO:
				continue
			var open_sky := 0 if world.is_indoor(Vector2i(x, y) + found - Vector2i.ONE * MARGIN) else 64
			if found.x != 0 and found.y != 0:
				data[i * 4] = 128 | open_sky | absi(found.x) | (16 if found.x < 0 else 0) | (32 if found.y < 0 else 0)
				data[i * 4 + 1] = absi(found.y)
			else:
				for k in 4:
					data[i * 4 + k] = straight[k]
				data[i * 4] |= open_sky
	return data


func _draw() -> void:
	if _size != Vector2.ZERO:
		draw_rect(Rect2(-Vector2.ONE * MARGIN * Rules.CELL_SIZE, _size * Rules.CELL_SIZE), Color.WHITE)
