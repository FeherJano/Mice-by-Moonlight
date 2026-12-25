class_name Auras
extends Node2D
## Mice shown through walls and fog to other mice, as in Dead by Daylight: a glowing outline
## of the mouse where it is. Everyone sees who hangs on a hook and who lies on the ground;
## who hangs on a hook, lies on the ground or is carried sees all the others. The cat sees none of
## this. Off the screen
## EdgeIndicators points to them.

const HOOKED_COLOR := Color(1.0, 0.25, 0.22)
const DOWN_COLOR := Color(1.0, 0.6, 0.2)
const FRIEND_COLOR := Color(0.55, 0.95, 0.6)
const GLOW := """shader_type canvas_item;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() { COLOR = vec4(tint.rgb, tint.a * texture(TEXTURE, UV).a); }"""

## Characters node of the game scene, set by game.gd.
var characters: Node

var _time := 0.0
var _drawn := false


func _ready() -> void:
	var shader := Shader.new()
	shader.code = GLOW
	var glow := ShaderMaterial.new()
	glow.shader = shader
	material = glow


## Whether `me` sees `other` wherever it is. The server goes by this, too, when it sends
## positions. A carried mouse shows only to those
## who are down themselves (it would give the cat away).
static func shows(me: PlayerCharacter, other: PlayerCharacter) -> bool:
	if me == null or other == me or me.role != Rules.Role.MOUSE or other.role != Rules.Role.MOUSE \
			or not me.is_in_play() or not other.is_in_play() or other.ghost:
		return false
	return me.health in [Rules.Health.HOOKED, Rules.Health.DYING] or other.health == Rules.Health.HOOKED \
		or other.health == Rules.Health.DYING and other.posture != Rules.Posture.CARRIED


static func color_of(other: PlayerCharacter) -> Color:
	match other.health:
		Rules.Health.HOOKED:
			return HOOKED_COLOR
		Rules.Health.DYING:
			return DOWN_COLOR
	return FRIEND_COLOR


## Those `me` sees this way now (and this peer knows the place of).
static func shown_to(me: PlayerCharacter, all: Node) -> Array[PlayerCharacter]:
	var list: Array[PlayerCharacter] = []
	for node in all.get_children():
		var other := node as PlayerCharacter
		if shows(me, other) and (other.multiplayer.is_server() or Time.get_ticks_msec() / 1000.0 - other.last_net_time < Rules.NET_STALE_TIME):
			list.append(other)
	return list


func _process(delta: float) -> void:
	_time += delta
	var any := not shown_to(_me(), characters).is_empty() if characters else false
	if any or _drawn:
		queue_redraw()
	_drawn = any


func _me() -> PlayerCharacter:
	return characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter


func _draw() -> void:
	var me := _me() if characters else null
	if me == null:
		return
	for other in shown_to(me, characters):
		if other.visible:
			continue # it is there to be seen
		var frame := other.drawn_frame()
		if frame.is_empty():
			continue
		var color := color_of(other)
		var strength := 0.75 + 0.25 * sin(_time * 4.0)
		if not MapGenerator.same_level(me.position, other.position):
			strength *= 0.55 # over or under one
		var place: Rect2 = frame["place"]
		place.position += MapGenerator.seen_from(other.position, me.position)
		for way in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_texture_rect_region(frame["sheet"], Rect2(place.position + way * 1.5, place.size), frame["region"], Color(color, 0.45 * strength))
		draw_texture_rect_region(frame["sheet"], place, frame["region"], Color(color, 0.8 * strength))
