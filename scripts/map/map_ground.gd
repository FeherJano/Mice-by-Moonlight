class_name MapGround
extends Node2D
## The bare ground outdoors, under everything: grass, with fallen leaves and trodden earth showing
## through in patches that never repeat. One shader mixes three pictures (sprites/ground/grass, litter,
## dirt: tools/nature_sprites.py) by noise over the whole map; how much of each a place has goes by its look (LOOKS).
## What lies on it (tufts, twigs, flowers) is GroundCover's, roads and lawns are Game.draw_surfaces().

## Look -> [share of litter, share of earth, tint of the litter, tint of the earth]. "": the suburb.
const LOOKS := {
	"": [0.12, 0.14, Color(0.66, 0.67, 0.64), Color(0.6, 0.61, 0.6)],
	"outdoor/forest": [0.42, 0.14, Color(0.7, 0.68, 0.66), Color(0.62, 0.62, 0.58)],
	"outdoor/snow": [0.0, 0.0, Color.WHITE, Color.WHITE],
	"outdoor/camp": [0.42, 0.22, Color(0.55, 0.54, 0.52), Color(0.52, 0.52, 0.5)],
	"outdoor/farm": [0.08, 0.4, Color(0.55, 0.55, 0.5), Color(0.56, 0.52, 0.46)],
	"outdoor/fair": [0.1, 0.4, Color(0.5, 0.5, 0.5), Color(0.54, 0.52, 0.48)],
	"outdoor/junkyard": [0.05, 0.6, Color(0.44, 0.44, 0.46), Color(0.46, 0.45, 0.46)],
}
const SHADER := "shader_type canvas_item;
uniform sampler2D litter : filter_nearest, repeat_enable;
uniform sampler2D dirt : filter_nearest, repeat_enable;
uniform sampler2D trails : filter_linear, repeat_disable; // trodden ways, a pixel a cell
uniform vec2 cells;
uniform sampler2D tints : filter_linear, repeat_disable; // the ground colour of each tile
uniform vec2 tiles;
uniform float tile_side;
uniform float litter_share;
uniform float dirt_share;
uniform vec3 litter_tint;
uniform vec3 dirt_tint;
uniform float seed;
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
	vec2 at = floor(place) + 0.5;
	vec3 tint = texture(tints, at / tile_side / tiles).rgb;
	vec3 color = texture(TEXTURE, at / 128.0).rgb * tint;
	vec2 from = floor(at / 2.0) * 2.0 + seed;
	float grain = (hash(floor(at / 2.0) + seed) - 0.5) * 0.22; // the rims crumble
	color *= 0.86 + 0.3 * noise(from / 210.0 + 9.0); // darker and lighter meadows
	float leaves = noise(from / 95.0) * 0.6 + noise(from / 31.0 + 40.0) * 0.4 + grain;
	float bare = noise(from / 120.0 + 80.0) * 0.62 + noise(from / 26.0 + 20.0) * 0.38 + grain * 0.7;
	if (litter_share > 0.0 && leaves > 0.86 - litter_share * 0.72) {
		color = texture(litter, at / 128.0).rgb * litter_tint;
	}
	float trail = texture(trails, at / 16.0 / cells).r;
	bare += trail * 0.62;
	if ((dirt_share > 0.0 || trail > 0.0) && bare > 0.86 - dirt_share * 0.5) {
		color = texture(dirt, at / 128.0).rgb * dirt_tint;
	}
	COLOR = vec4(color, 1.0);
}"

static var _shader: Shader


## Reads the current map.
func setup() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var size := Vector2i((Vector2(MapGenerator.width, MapGenerator.height) / MapLayouts.TILE_SIZE).ceil()).max(Vector2i.ONE)
	var tints := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	tints.fill(MapGenerator.ground_colors[0] * 1.3)
	for tile: Vector2i in MapGenerator.tile_shades:
		if Rect2i(Vector2i.ZERO, size).has_point(tile):
			tints.set_pixelv(tile, MapGenerator.ground_colors[MapGenerator.tile_shades[tile]] * 1.3)
	var trails := Image.create_empty(maxi(MapGenerator.width, 1), maxi(MapGenerator.height, 1), false, Image.FORMAT_R8)
	for item: Dictionary in MapGenerator.floors:
		if item["kind"] == "trail":
			trails.fill_rect(item["rect"], Color.RED)
	var mixed := ShaderMaterial.new()
	mixed.set_shader_parameter("trails", ImageTexture.create_from_image(trails))
	mixed.set_shader_parameter("cells", Vector2(trails.get_size()))
	mixed.shader = _shader
	var look: Array = LOOKS.get(MapGenerator.look(), LOOKS[""])
	mixed.set_shader_parameter("tints", ImageTexture.create_from_image(tints))
	mixed.set_shader_parameter("tiles", Vector2(size))
	mixed.set_shader_parameter("tile_side", float(MapLayouts.TILE_SIZE * Rules.CELL_SIZE))
	mixed.set_shader_parameter("litter", SpriteBank.texture("ground/litter.png"))
	mixed.set_shader_parameter("dirt", SpriteBank.texture("ground/dirt.png"))
	mixed.set_shader_parameter("litter_share", look[0])
	mixed.set_shader_parameter("dirt_share", look[1])
	mixed.set_shader_parameter("litter_tint", look[2])
	mixed.set_shader_parameter("dirt_tint", look[3])
	mixed.set_shader_parameter("seed", float(hash(MapGenerator.layout_name + str(MapGenerator.width * 7 + MapGenerator.staircases.size())) % 977))
	material = mixed
	queue_redraw()


func _draw() -> void:
	var grass := SpriteBank.skinned("ground/grass.png")
	if grass:
		draw_texture_rect(grass, Rect2(Vector2.ZERO, Vector2(MapGenerator.width, MapGenerator.height) * Rules.CELL_SIZE), true)
