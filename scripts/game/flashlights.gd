class_name Flashlights
extends Node2D
## Flashlights (Rules.Item.FLASHLIGHT) and the cats they blind.
##
## A mouse shines where its cursor is. While the light falls on a cat that looks its way, a
## bright point wanders round the cat's head. Held on that point the light dazzles the cat:
## its screen gets whiter and whiter (`dazzle`, DazzleOverlay), the beam narrower, for a
## moment a mere line; then it flashes and the cat is blind for Rules.BLIND_TIME (and drops
## the mouse it carries). Out of the light, or looking away, the cat gets over it bit by bit,
## so a short break costs only that little. It can be blinded again and again.
##
## The server judges it by where the player says the cursor is, seen from the cat as that
## player sees it (PlayerInput.light_at): so being a moment behind does no harm.

const COLOR := Color(1.0, 0.95, 0.75)
const STRENGTH := 0.5
const RAYS := 13
const HALF_ANGLE := 13.0 ## Degrees from the middle of the beam to its edge.
const NARROW := 4.0 ## The same once the cat is nearly blind, before it is a line.
const LINE_FROM := 0.86 ## Of the dazzle: from here on it is a line.
const SPOT_ROUND := 13.0 ## Pixels from the middle of the cat to the point.
const BODY := 10.0 ## Half of a cat: it is in the light as soon as the end of the beam touches it.
const SPOT_HIT := 10.0 ## The cursor counts as on it this close.
const SPOT_SPEED := 1.6 ## Radians a second.
const FLASH_TIME := 0.35

var characters: Node
var world: WorldMap
var fog: FogOfWar

var _spots := {} # mouse id -> {"angle", "turn", "left"}, server
var _flashes: Array = [] # [mouse id, cat id, seconds left]
var _over := Node2D.new() # what shows above the fog and the characters
var _time := 0.0


func _ready() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	_over.z_index = 12
	_over.material = add
	_over.draw.connect(_draw_over)
	add_child(_over)


# --- Server ---------------------------------------------------------------------------

## One physics step of all of them. Returns whom each cat blinded now owes it to: [mouse, cat] each.
func step(mice: Array[PlayerCharacter], cats: Array[PlayerCharacter], delta: float) -> Array:
	var rates := {} # cat -> how fast it is being dazzled (0: it looks into a light that is off its mark)
	var by := {} # cat -> who does it
	for mouse in mice:
		var cat := _lit_cat(mouse, cats) if mouse.is_shining() else null
		var id := cat.peer_id if cat else 0
		if id != mouse.light_target:
			mouse.light_target = id
			_new_spot(mouse.peer_id)
		if cat == null:
			continue
		var spot: Dictionary = _spots.get_or_add(mouse.peer_id, {"angle": 0.0, "turn": 1.0, "left": 1.0})
		spot["left"] -= delta
		if spot["left"] <= 0.0:
			spot["left"] = randf_range(0.7, 1.6)
			spot["turn"] = -spot["turn"]
		spot["angle"] += spot["turn"] * SPOT_SPEED * delta
		mouse.light_spot = (Vector2.from_angle(spot["angle"]) * SPOT_ROUND).round()
		var on_it: bool = mouse._input.light_on == id and mouse._input.light_at.distance_to(mouse.light_spot) <= SPOT_HIT
		rates[cat] = rates.get(cat, 0.0) + (1.0 / Rules.LIGHT_BUILDUP[mouse.item_quality] if on_it else 0.0)
		if on_it:
			by[cat] = mouse
	var blinded := []
	for cat in cats:
		cat.count_blindness(delta)
		if not rates.has(cat):
			cat.dazzle = maxf(cat.dazzle - Rules.DAZZLE_FADE * delta, 0.0)
		elif rates[cat] > 0.0:
			cat.dazzle = minf(cat.dazzle + rates[cat] * delta, 1.0)
			if cat.dazzle >= 1.0:
				cat.go_blind(Rules.BLIND_TIME)
				_new_spot(by[cat].peer_id)
				_flash.rpc(by[cat].peer_id, cat.peer_id)
				SoundBoard.event_from(self, "blind", cat.position)
				blinded.append([by[cat], cat])
	return blinded


func _new_spot(id: int) -> void:
	_spots[id] = {"angle": randf() * TAU, "turn": [-1.0, 1.0].pick_random(), "left": randf_range(0.7, 1.6)}


## The nearest cat in the light of `mouse` that looks into it.
func _lit_cat(mouse: PlayerCharacter, cats: Array[PlayerCharacter]) -> PlayerCharacter:
	var best: PlayerCharacter = null
	for cat in cats:
		var offset := cat.position - mouse.position
		var distance := offset.length()
		if distance > Rules.LIGHT_RANGE[mouse.item_quality] * Rules.CELL_SIZE + BODY or distance < 1.0 \
				or best and distance > best.position.distance_to(mouse.position) \
				or absf(mouse.facing.angle_to(offset)) > deg_to_rad(HALF_ANGLE) + asin(minf((SPOT_ROUND + SPOT_HIT) / distance, 1.0)) \
				or not faces(cat, mouse.position) or not Sight.can_see(mouse, cat, world):
			continue
		best = cat
	return best


## Does `cat` have what is at `at` in its view?
static func faces(cat: PlayerCharacter, at: Vector2) -> bool:
	return absf(cat.facing.angle_to(at - cat.position)) <= deg_to_rad(Rules.CAT_VIEW_ANGLE) / 2.0


@rpc("authority", "call_local", "reliable")
func _flash(mouse_id: int, cat_id: int) -> void:
	_flashes.append([mouse_id, cat_id, FLASH_TIME])


# --- Drawing --------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	for flash: Array in _flashes:
		flash[2] -= delta
	_flashes = _flashes.filter(func(flash: Array) -> bool: return flash[2] > 0.0)
	queue_redraw()
	_over.queue_redraw()


func _who(id: int) -> PlayerCharacter:
	return characters.get_node_or_null(str(id)) as PlayerCharacter if characters else null


## Whether this peer knows where `c` is.
func _known(c: PlayerCharacter) -> bool:
	return multiplayer.is_server() or c.peer_id == Network.local_character_id() \
		or Time.get_ticks_msec() / 1000.0 - c.last_net_time < Rules.NET_STALE_TIME


func _draw() -> void:
	for node in characters.get_children() if characters else []:
		var mouse := node as PlayerCharacter
		if mouse.role == Rules.Role.MOUSE and mouse.using_item and mouse.item == Rules.Item.FLASHLIGHT and _known(mouse):
			_draw_beam(mouse)


func _draw_beam(mouse: PlayerCharacter) -> void:
	var cat := _who(mouse.light_target)
	var at := mouse.global_position
	var way := mouse.facing
	var half := deg_to_rad(HALF_ANGLE)
	if cat:
		way = at.direction_to(cat.global_position + mouse.light_spot)
		half = deg_to_rad(lerpf(HALF_ANGLE, NARROW, cat.dazzle) if cat.dazzle < LINE_FROM else 0.7)
	var reach: float = Rules.LIGHT_RANGE[mouse.item_quality] * Rules.CELL_SIZE
	var under: Array[RID] = []
	if world:
		under = world.bodies_under([at])
	var lit := PackedVector2Array([at])
	for k in RAYS:
		var ray := way.rotated(lerpf(-half, half, k / (RAYS - 1.0)))
		var query := PhysicsRayQueryParameters2D.create(at, at + ray * reach, WorldMap.sight_mask(mouse.height()))
		query.exclude = under
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		var distance := reach if hit.is_empty() else at.distance_to(hit["position"])
		if distance > 1.0:
			lit.append(at + ray * distance)
	if lit.size() < 3:
		return
	var parts: Array[PackedVector2Array] = [lit]
	var seen := fog.view_outline() if fog else PackedVector2Array()
	if not seen.is_empty(): # (the fog is not quite dark: it would shine through)
		parts = Geometry2D.intersect_polygons(lit, seen)
	for part in parts:
		if Geometry2D.is_polygon_clockwise(part) or Geometry2D.triangulate_polygon(part).is_empty():
			continue
		var colors := PackedColorArray()
		for point in part: # it fades with the distance, but shows to its very end: that far it dazzles
			colors.append(COLOR * (STRENGTH * lerpf(1.0, 0.5, clampf(at.distance_to(point) / reach, 0.0, 1.0))))
		draw_polygon(part, colors)


## The point to hold the light on (for who holds it), the flash, and the stars before the
## eyes of a blind cat.
func _draw_over() -> void:
	var me := _who(Network.view_id())
	if me and me.light_target != 0 and me.is_shining():
		var cat := _who(me.light_target)
		if cat and _known(cat):
			var at := cat.global_position + me.light_spot
			for k in 3:
				_over.draw_circle(at, 2.0 + 2.5 * k, Color(COLOR, 0.5 - 0.15 * k))
			_over.draw_arc(at, SPOT_HIT, 0.0, TAU, 24, Color(COLOR, 0.35), 1.0)
			_over.draw_arc(at, SPOT_HIT, -PI / 2.0, -PI / 2.0 + TAU * cat.dazzle, 24, Color(COLOR, 0.95), 2.0)
	for flash: Array in _flashes:
		var cat := _who(flash[1])
		var mouse := _who(flash[0])
		if cat == null or not _known(cat) or not cat.visible:
			continue
		var fade: float = flash[2] / FLASH_TIME
		_over.draw_circle(cat.global_position, 30.0 * (1.3 - fade), Color(COLOR, 0.5 * fade))
		if mouse and _known(mouse) and mouse.visible:
			_over.draw_line(mouse.global_position, cat.global_position, Color(COLOR, fade), 1.0 + 3.0 * fade)
	for node in characters.get_children() if characters else []:
		var cat := node as PlayerCharacter
		if cat.role == Rules.Role.CAT and cat.blind and cat != me and cat.visible and _known(cat):
			for k in 4:
				var star := cat.global_position + (Vector2.from_angle(TAU * k / 4.0 + _time * 6.0) * 10.0).round()
				_over.draw_rect(Rect2(star - Vector2(2.5, 0.5), Vector2(5, 1)), COLOR)
				_over.draw_rect(Rect2(star - Vector2(0.5, 2.5), Vector2(1, 5)), COLOR)
