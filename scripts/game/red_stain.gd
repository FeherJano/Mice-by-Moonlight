class_name RedStain
extends Node2D
## The red stain (Dead by Daylight): a red light on the ground in front of every cat,
## where it looks. It stops at the walls, but reaches out round a corner before the cat
## itself comes into sight, so it warns the mice. A cat never sees one. Drawn under the
## fog: only the part on ground this peer's character sees shows.
##
## A client is not sent where an unseen cat is; the server makes an exception while some
## of its stain is in sight (visible_to(), see game.gd _send_positions()).

const COLOR := Color(1.0, 0.07, 0.05)
const STRENGTH := 0.42
const RAYS := 25
const PICTURE := 72 ## Pixels: the length of the light in its picture.
const FADE_TIME := 0.15 ## Seconds to appear or go out.
## The points visible_to() tries: shares of the angle to a side, and of the length.
const SAMPLE_SIDES: Array[float] = [-0.75, 0.0, 0.75]
const SAMPLE_REACH: Array[float] = [0.2, 0.4, 0.6, 0.8, 0.92]

var characters: Node
var world: WorldMap
var fog: FogOfWar

static var _texture: Texture2D

var _shown := {} # the cats' ids -> 0..1


func _ready() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add


func _process(delta: float) -> void:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	var any := false
	for node in characters.get_children() if characters else []:
		var cat := node as PlayerCharacter
		if cat.role != Rules.Role.CAT:
			continue
		var shown := me != null and me.role == Rules.Role.MOUSE and cat.posture != Rules.Posture.STUNNED and not cat.ghost and not cat.is_undetectable() and (multiplayer.is_server()
			or Time.get_ticks_msec() / 1000.0 - cat.last_net_time < Rules.NET_STALE_TIME)
		_shown[cat.peer_id] = move_toward(_shown.get(cat.peer_id, 0.0), 1.0 if shown else 0.0, delta / FADE_TIME)
		any = any or _shown[cat.peer_id] > 0.0
	if any or visible:
		queue_redraw()
	visible = any


func _draw() -> void:
	for node in characters.get_children():
		var cat := node as PlayerCharacter
		if cat.role == Rules.Role.CAT and _shown.get(cat.peer_id, 0.0) > 0.0 and _may_show(cat):
			_draw_stain(cat, _shown[cat.peer_id])


## False if the cat is too far for any of its light to fall on ground this peer sees.
func _may_show(cat: PlayerCharacter) -> bool:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter
	if me == null or fog == null or fog.view_outline().is_empty():
		return true
	return me.global_position.distance_to(cat.global_position) \
		< (Rules.view_range(me.role) + Rules.RED_STAIN_LENGTH) * Rules.CELL_SIZE


func _draw_stain(cat: PlayerCharacter, bright: float) -> void:
	var at := cat.global_position
	var reach := Rules.RED_STAIN_LENGTH * Rules.CELL_SIZE
	var half := deg_to_rad(Rules.RED_STAIN_ANGLE) / 2.0
	var soft := world.soft.look(at, reach, cat.height(), 360)
	var outline := PackedFloat32Array()
	var under := world.bodies_under([at])
	var ways := PackedVector2Array()
	for k in RAYS:
		var way := cat.facing.rotated(lerpf(-half, half, k / (RAYS - 1.0)))
		var distance := _reach(cat, way, under)
		if not soft.is_empty(): # (a hedge stops it too)
			distance = minf(distance, soft[posmod(roundi(rad_to_deg(way.angle())), 360)].x)
		ways.append(way)
		outline.append(distance)
	var lit := PackedVector2Array([at])
	for k in RAYS:
		if outline[k] > 1.0:
			lit.append(at + ways[k] * outline[k])
	if lit.size() < 3:
		return
	var seen := fog.view_outline() if fog else PackedVector2Array()
	var parts: Array[PackedVector2Array] = [lit]
	if not seen.is_empty(): # (the fog is not quite dark: it would shine through)
		parts = Geometry2D.intersect_polygons(lit, seen)
	var shape := Transform2D(cat.facing.angle(), at).affine_inverse()
	for part in parts:
		if Geometry2D.is_polygon_clockwise(part):
			continue
		var triangles := Geometry2D.triangulate_polygon(part)
		if triangles.is_empty():
			continue
		var uvs := PackedVector2Array()
		for point in part:
			var there := shape * point / reach
			uvs.append(Vector2(there.x, there.y * 0.5 + 0.5))
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, part,
			PackedColorArray([Color(COLOR * (STRENGTH * bright), 1.0)]), uvs, PackedInt32Array(), PackedFloat32Array(), _light().get_rid())


## The light, white, going to the right: brightest near the cat and in its middle.
static func _light() -> Texture2D:
	if _texture == null:
		var half := deg_to_rad(Rules.RED_STAIN_ANGLE) / 2.0
		var image := Image.create_empty(PICTURE, PICTURE * 2, false, Image.FORMAT_RGBA8)
		for y in PICTURE * 2:
			for x in PICTURE:
				var there := Vector2(x + 0.5, y + 0.5 - PICTURE) / PICTURE
				var side := there.angle() / half
				var light := clampf((1.0 - there.length()) * 1.8, 0.0, 1.0) * maxf(1.0 - side * side, 0.0)
				image.set_pixel(x, y, Color(light, light, light))
		_texture = ImageTexture.create_from_image(image)
	return _texture


## How far the light of `cat` gets along `way`, in pixels: up to what it can't look over.
## `under`: what it stands on (WorldMap.bodies_under()).
static func _reach(cat: PlayerCharacter, way: Vector2, under: Array[RID]) -> float:
	var at := cat.global_position
	var reach := Rules.RED_STAIN_LENGTH * Rules.CELL_SIZE
	var query := PhysicsRayQueryParameters2D.create(at, at + way * reach, WorldMap.sight_mask(cat.height()))
	query.exclude = under
	var hit := cat.get_world_2d().direct_space_state.intersect_ray(query)
	return reach if hit.is_empty() else at.distance_to(hit["position"])


## True if `mouse` sees some of the ground the stain of `cat` falls on.
static func visible_to(mouse: PlayerCharacter, cat: PlayerCharacter, map: WorldMap) -> bool:
	if map == null or cat.role != Rules.Role.CAT or cat.posture == Rules.Posture.STUNNED or cat.is_undetectable():
		return false
	var at := cat.global_position
	var from := mouse.global_position
	var reach := Rules.RED_STAIN_LENGTH * Rules.CELL_SIZE
	var sight := Rules.view_range(mouse.role) * Rules.CELL_SIZE
	if from.distance_to(at) > sight + reach:
		return false
	var space := mouse.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.new()
	query.from = from
	query.collision_mask = WorldMap.sight_mask(mouse.height())
	query.exclude = map.bodies_under([from])
	var under := map.bodies_under([at])
	for side in SAMPLE_SIDES:
		var way := cat.facing.rotated(side * deg_to_rad(Rules.RED_STAIN_ANGLE) / 2.0)
		var lit := _reach(cat, way, under)
		for share in SAMPLE_REACH:
			var spot := at + way * reach * share
			if reach * share >= lit:
				break
			if from.distance_to(spot) > sight:
				continue
			query.to = spot
			if space.intersect_ray(query).is_empty():
				return true
	return false
