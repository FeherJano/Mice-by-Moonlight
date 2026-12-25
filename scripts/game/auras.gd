class_name Auras
extends Node2D
## Mice shown through walls and fog to other mice, as in Dead by Daylight: a glowing outline
## of the mouse where it is. Everyone sees who hangs on a hook and who lies on the ground;
## who hangs on a hook, lies on the ground or is carried sees all the others. The perk Kindred
## shows more while a mouse is on a hook, the cat near it, too. The cat sees none of this. Off the screen
## EdgeIndicators points to them.

const HOOKED_COLOR := Color(1.0, 0.25, 0.22)
const DOWN_COLOR := Color(1.0, 0.6, 0.2)
const CAT_COLOR := Color(1.0, 0.1, 0.1)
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
	if me == null or other == me or me.role != Rules.Role.MOUSE or not me.is_in_play() or not other.is_in_play() or other.ghost:
		return false
	if _kindred(me, other):
		return true
	return other.role == Rules.Role.MOUSE and _in_trouble(me, other)


static func _in_trouble(me: PlayerCharacter, other: PlayerCharacter) -> bool:
	return me.health in [Rules.Health.HOOKED, Rules.Health.DYING] or other.health == Rules.Health.HOOKED \
		or other.health == Rules.Health.DYING and other.posture != Rules.Posture.CARRIED


## While a mouse hangs on a hook and one of the mice has the perk: that one sees all the others, all
## see each other if it is the one on the hook, and all see the cat when it is near a hooked mouse.
static func _kindred(me: PlayerCharacter, other: PlayerCharacter) -> bool:
	var there := false
	var all_see := me.perk == Perks.Perk.KINDRED
	var hooked: Array[Vector2] = []
	for node in me.get_parent().get_children():
		var mouse := node as PlayerCharacter
		if mouse == null or mouse.role != Rules.Role.MOUSE or not mouse.is_in_play():
			continue
		if mouse.health == Rules.Health.HOOKED:
			hooked.append(mouse.position)
		if mouse.perk == Perks.Perk.KINDRED:
			there = true
			all_see = all_see or mouse.health == Rules.Health.HOOKED
	if not there or hooked.is_empty():
		return false
	if other.role == Rules.Role.MOUSE:
		return all_see
	var at := MapGenerator.logical_position(other.position)
	return not other.is_undetectable() and hooked.any(func(hook: Vector2) -> bool:
		return MapGenerator.logical_position(hook).distance_to(at) <= Rules.PERK_KINDRED_RANGE * Rules.CELL_SIZE)


static func color_of(other: PlayerCharacter) -> Color:
	if other.role == Rules.Role.CAT:
		return CAT_COLOR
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
