class_name MapEdge
extends Node2D
## (Of an indoor map: the building's outer wall, and nothing but black behind it.)
## The edge of the playable area: a sheer cliff all around it, rising in ledges that get
## darker and darker until they are lost in the black. Nothing gets over it.
##
## It covers the BORDER cells next to the ground (and what lies beyond the map), DEPTH cells
## deep. How far each cell is from the ground goes to the shader as a small picture; the
## shader makes the rock from it. The fog lets one see into it as deep as it goes
## (FogOfWar._into_edge()), and the camera shows it (PlayerCharacter._fit_camera()).

const DEPTH := 8 ## Cells until all is black.
const MARGIN := DEPTH + 1 ## Cells around the map that belong to it, too.

const SHADER := "shader_type canvas_item;
// Distances from the ground in cells, one texel per cell, 16 to the full 1.0.
uniform sampler2D distances : filter_linear, repeat_disable;
uniform vec2 cells;
uniform float depth;
uniform float margin;
uniform vec3 rock = vec3(0.36, 0.37, 0.41);
uniform bool building = false;
uniform sampler2D wall : filter_nearest, repeat_enable;
const float CELL = 16.0;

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

void vertex() {
	place = VERTEX + margin * CELL;
}

void fragment() {
	vec2 at = floor(place) + 0.5; // whole pixels, like the rest of the art
	float ring = texelFetch(distances, ivec2(at / CELL), 0).r;
	if (ring == 0.0) {
		discard; // ground
	}
	if (building) {
		vec2 inside = mod(at, CELL);
		ivec2 cell = ivec2(at / CELL);
		if (ring > 1.5 / 16.0) {
			COLOR = vec4(0.02, 0.02, 0.04, 1.0);
		} else {
			bool rim = inside.x < 1.0 && texelFetch(distances, cell - ivec2(1, 0), 0).r != ring
				|| inside.x > CELL - 1.0 && texelFetch(distances, cell + ivec2(1, 0), 0).r != ring
				|| inside.y < 1.0 && texelFetch(distances, cell - ivec2(0, 1), 0).r != ring
				|| inside.y > CELL - 1.0 && texelFetch(distances, cell + ivec2(0, 1), 0).r != ring;
			bool upright = texelFetch(distances, cell - ivec2(1, 0), 0).r != ring && texelFetch(distances, cell + ivec2(1, 0), 0).r != ring;
			COLOR = rim ? vec4(0.05, 0.04, 0.06, 1.0) : texture(wall, (upright ? at.yx : at) / CELL);
		}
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
		rock.set_shader_parameter("wall", SpriteBank.fill(WallKind.BRICK))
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


func _draw() -> void:
	if _size != Vector2.ZERO:
		draw_rect(Rect2(-Vector2.ONE * MARGIN * Rules.CELL_SIZE, _size * Rules.CELL_SIZE), Color.WHITE)
