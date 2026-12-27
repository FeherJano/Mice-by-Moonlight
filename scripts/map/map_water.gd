class_name MapWater
extends Node2D
## Ponds, pools and lakes. The tiles (tiles/water.png) give the banks; what is pure blue in them is
## painted here: shallow and light by the shore, dark in the middle, small waves that wander,
## a line of foam that comes and goes at the bank, glints of the moon. All in whole pixels and few shades, moved 8 times
## a second like the rest of the art. A lake at the edge of the map goes on beyond it (over MapEdge) into the dark.
## Skins without that blue (the ice of the snowy village) stay as they are drawn.

const FAR := 6 ## Cells from the shore where it is deepest.
const BEYOND := MapEdge.MARGIN
## Look -> [shallow, deep].
const COLORS := {
	"": [Color(0.17, 0.33, 0.38), Color(0.05, 0.13, 0.2)],
	"outdoor/forest": [Color(0.17, 0.3, 0.3), Color(0.035, 0.1, 0.13)],
	"outdoor/farm": [Color(0.26, 0.26, 0.19), Color(0.12, 0.13, 0.1)],
	"outdoor/junkyard": [Color(0.17, 0.19, 0.18), Color(0.05, 0.06, 0.07)],
}
const SHADER := "shader_type canvas_item;
uniform sampler2D depths : filter_linear, repeat_disable; // cells from the shore, 1.0: FAR
uniform vec2 cells;
uniform float margin;
uniform vec3 shallow : source_color;
uniform vec3 deep : source_color;
varying vec2 place;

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

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec4 tile = COLOR; // (the picture's, or the plain blue beyond the map)
	if (tile.b < 0.99 || tile.r > 0.01 || tile.a < 0.5) {
		COLOR = tile;
	} else {
		vec2 at = floor(place) + 0.5;
		float time = floor(TIME * 8.0) / 8.0;
		float depth = texture(depths, (at / 16.0 + margin) / cells).r;
		float rough = noise(at / 9.0 + 3.0);
		float shade = clamp(depth * 1.15 + (rough - 0.5) * 0.18, 0.0, 1.0);
		shade = floor(shade * 6.0 + hash(floor(at / 2.0)) * 0.7) / 6.0;
		vec3 color = mix(shallow, deep, clamp(shade, 0.0, 1.0));
		// Waves: thin crooked lines where two drifting noises meet.
		vec2 flat_at = at * vec2(0.055, 0.12);
		float a = noise(flat_at + vec2(time * 0.22, time * 0.1));
		float b = noise(flat_at * 1.25 + vec2(-time * 0.16, time * 0.13) + 30.0);
		float line = abs(a - b);
		if (line < 0.035) {
			color += vec3(0.07, 0.1, 0.11) * (1.0 - 0.4 * depth);
		} else if (line < 0.075 && a > 0.5) {
			color *= 0.84;
		}
		// Foam: it runs up the bank and back.
		float shore = depth * 6.0 + (noise(at / 6.0) - 0.5) * 0.5;
		float reach = 0.72 + 0.2 * sin(time * 1.1 + noise(at / 40.0) * 9.0);
		if (abs(shore - reach) < 0.07) {
			color += vec3(0.14, 0.17, 0.17);
		}
		// Glints.
		vec2 spot = floor(at / vec2(5.0, 3.0));
		float when = hash(spot + 5.0) * 40.0;
		if (hash(spot) > 0.965 && fract((time + when) / 5.0) < 0.12) {
			vec2 in_spot = mod(at, vec2(5.0, 3.0));
			if (in_spot.y > 1.0 && in_spot.y < 2.0) {
				color += vec3(0.26, 0.3, 0.32);
			}
		}
		// Beyond the map it is lost in the dark.
		vec2 out_there = max(max(-at, at - (cells - margin * 2.0) * 16.0), vec2(0.0));
		float lost = clamp(max(out_there.x, out_there.y) / (margin * 16.0 - 24.0), 0.0, 1.0);
		COLOR = vec4(mix(color, vec3(0.02, 0.02, 0.04), floor(lost * 8.0 + hash(floor(at / 2.0) + 3.0) * 0.9) / 8.0 * step(0.001, lost)), 1.0);
	}
}"

static var _shader: Shader

var _items: Array = [] # [rect, region]
var _beyond: Array[Rect2] = []
var _atlas: Texture2D


## `items`: the water's tiles, [rect, atlas, region, tint] each (WorldMap._tile_draws).
func setup(world: WorldMap, items: Array) -> void:
	_items = items
	_atlas = items[0][1]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var paint := ShaderMaterial.new()
	paint.shader = _shader
	var size := Vector2i(MapGenerator.width, MapGenerator.height) + Vector2i.ONE * BEYOND * 2
	var picture := Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, _depths(world, size))
	paint.set_shader_parameter("depths", ImageTexture.create_from_image(picture))
	paint.set_shader_parameter("cells", Vector2(size))
	paint.set_shader_parameter("margin", float(BEYOND))
	var colors: Array = COLORS.get(MapGenerator.look(), COLORS[""])
	paint.set_shader_parameter("shallow", colors[0])
	paint.set_shader_parameter("deep", colors[1])
	material = paint
	queue_redraw()


## Cells from the shore for each cell, FAR to the full 255. Beyond the map a lake goes on.
func _depths(world: WorldMap, size: Vector2i) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(size.x * size.y)
	var ring := PackedInt32Array()
	var ground := MapGenerator.ground_size
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y) - Vector2i.ONE * BEYOND
			var near := cell.clamp(Vector2i.ZERO, ground - Vector2i.ONE) if Rect2i(Vector2i.ZERO, ground).grow(BEYOND).has_point(cell) else cell
			if world.kind_at(near) == WallKind.WATER:
				data[y * size.x + x] = 255
				if near != cell and (near.x == cell.x or near.y == cell.y or absi(near.x - cell.x) + absi(near.y - cell.y) < BEYOND * 2):
					_beyond.append(Rect2(Vector2(cell) * Rules.CELL_SIZE, Vector2.ONE * Rules.CELL_SIZE))
			else:
				ring.append(y * size.x + x)
	for step in range(1, FAR):
		var next := PackedInt32Array()
		for i in ring:
			for way: int in [-size.x, 1, size.x, -1, -size.x - 1, size.x + 1, size.x - 1, 1 - size.x]:
				var other := i + way
				if other >= 0 and other < data.size() and data[other] == 255:
					data[other] = step * 255 / FAR
					next.append(other)
		ring = next
	return data


func _draw() -> void:
	for item: Array in _items:
		draw_texture_rect_region(_atlas, item[0], item[2], item[3])
	for rect in _beyond:
		draw_rect(rect, Color(0, 0, 1))
