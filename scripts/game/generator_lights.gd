class_name GeneratorLights
extends Node2D
## The lamps a finished generator powers: in a building the ceiling lamps of the
## whole house, outside its own lamp and those of the poles nearby. They flicker on,
## then stay. Only for the look: they show nothing and hide nothing (under the fog).
## The light stops at the walls; its outline is cast once, when the lamp goes on.

const POLE_REACH := 28.0 ## Cells from the generator to the poles it lights.
const HOUSE_LAMPS := 14 ## At most, in one building.
const LAMP_SPACING := 7.0 ## Cells between a building's lamps.
const LIGHT_RADIUS := 8.0 ## Cells.
const RAYS := 72
const RINGS := 5
const LIGHT_COLOR := Color(1.0, 0.76, 0.42)
const STRENGTH := 0.4
const FLICKER_TIME := 0.9

var objects: MatchObjects
var fog: FogOfWar

var _lamps := {} # generator index -> Array of {"at": Vector2, "house": bool, "delay": float, "outline": PackedFloat32Array}
var _shades := Node2D.new() ## The lamps themselves hang over the characters.
var _age := {} # generator index -> seconds since it was finished


func _ready() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add
	_shades.name = "Shades"
	_shades.z_as_relative = false
	_shades.z_index = fog.z_index + FogOfWar.OVERHEAD if fog else 0
	_shades.draw.connect(_draw_shades)
	add_child(_shades)


func _process(delta: float) -> void:
	if objects == null or objects.world == null:
		return
	for i in objects.generators.size():
		var done: bool = objects.generators[i]["done"]
		if done and not _lamps.has(i):
			_lamps[i] = lamps_of(objects.world, objects.generators[i])
			for lamp: Dictionary in _lamps[i]:
				lamp["outline"] = _cast(lamp["at"])
			_age[i] = 0.0
		elif not done and _lamps.has(i): # (a dev test put it back)
			_lamps.erase(i)
			_age.erase(i)
			queue_redraw()
		if _age.has(i) and _age[i] < FLICKER_TIME * 2.0:
			_age[i] += delta
			queue_redraw() # once they burn steadily nothing is drawn again
	if not _lamps.is_empty() or _shades.visible:
		_shades.visible = not _lamps.is_empty()
		_shades.queue_redraw()


## The lamps generator `generator` lights: {"at": pixels, "house", "delay": seconds}.
## The same on every peer.
static func lamps_of(world: WorldMap, generator: Dictionary) -> Array:
	var center: Vector2 = generator["center"]
	var lamps: Array = []
	var house := _house_around(world, generator["rect"])
	if not house.is_empty():
		var own: Array = [] # (rooms with lamps of their own have MapLife light those)
		for item: Array in MapGenerator.decor:
			if item[0] == "lamp" and item[3] in MapLife.ELECTRIC_LAMPS and item[1].distance_to(center) < MapLife.POWER_REACH * Rules.CELL_SIZE:
				own.append({"at": item[1]})
		for around: int in [2, 1]: # first where there is room around, then in narrow rooms
			for cell: Vector2i in house:
				if lamps.size() >= HOUSE_LAMPS:
					break
				var at := NavGrid.center_of(cell)
				if center.distance_to(at) < MapLife.POWER_REACH * Rules.CELL_SIZE and _roomy(house, cell, around) and _far_from_all(lamps, at) and _far_from_all(own, at):
					lamps.append({"at": at, "house": true, "delay": center.distance_to(at) / Rules.CELL_SIZE * 0.03})
		if lamps.is_empty(): # (lit by those all over)
			lamps.append({"at": center, "house": true, "delay": 0.0})
		return lamps
	lamps.append({"at": center, "house": false, "delay": 0.0})
	for piece: Dictionary in world._objects:
		if piece["kind"] != WallKind.POLE:
			continue
		var distance: float = center.distance_to(piece["position"]) / Rules.CELL_SIZE
		if distance <= POLE_REACH:
			lamps.append({"at": piece["position"], "house": false, "delay": distance * 0.03})
	return lamps


## The floor cells of the building `rect` stands in, the nearest first, as keys;
## empty outdoors. Walls and doorways up to two cells thick are stepped over.
static func _house_around(world: WorldMap, rect: Rect2i) -> Dictionary:
	var found := {}
	var queue: Array[Vector2i] = []
	for y in range(rect.position.y - 1, rect.end.y + 1):
		for x in range(rect.position.x - 1, rect.end.x + 1):
			if _is_room(world, Vector2i(x, y)):
				found[Vector2i(x, y)] = true
				queue.append(Vector2i(x, y))
	var next := 0
	while next < queue.size():
		var cell := queue[next]
		next += 1
		for way: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			for step: int in [1, 2, 3]:
				var other := cell + way * step
				if _is_room(world, other):
					if not found.has(other):
						found[other] = true
						queue.append(other)
					break
	return found


static func _roomy(house: Dictionary, cell: Vector2i, around: int) -> bool:
	for y in range(-around, around + 1):
		for x in range(-around, around + 1):
			if not house.has(cell + Vector2i(x, y)):
				return false
	return true


static func _far_from_all(lamps: Array, at: Vector2) -> bool:
	return lamps.all(func(lamp: Dictionary) -> bool: return at.distance_to(lamp["at"]) >= LAMP_SPACING * Rules.CELL_SIZE)


## How far the light at `at` gets each way, in pixels: up to the first high wall.
func _cast(at: Vector2) -> PackedFloat32Array:
	var reach := LIGHT_RADIUS * Rules.CELL_SIZE
	var query := PhysicsRayQueryParameters2D.new()
	query.from = at
	query.collision_mask = WorldMap.sight_mask(Rules.MOUSE_HEIGHT)
	query.exclude = objects.world.bodies_under([at])
	var distances := PackedFloat32Array()
	for k in RAYS:
		query.to = at + Vector2.from_angle(TAU * k / RAYS) * reach
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		distances.append(minf(at.distance_to(hit["position"]) + 5.0, reach) if not hit.is_empty() else reach)
	return distances


## 0..1: how bright a lamp is `age` seconds after its generator was finished.
static func brightness(age: float, delay: float) -> float:
	var t := (age - delay) / FLICKER_TIME
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	return [0.7, 0.0, 0.0, 0.5, 0.9, 0.2, 0.6, 1.0][int(t * 8.0)]


func _draw() -> void:
	for i: int in _lamps:
		for lamp: Dictionary in _lamps[i]:
			var bright := brightness(_age[i], lamp["delay"])
			if bright > 0.0:
				_draw_light(lamp, bright)


func _draw_light(lamp: Dictionary, bright: float) -> void:
	var at: Vector2 = lamp["at"]
	var reach := LIGHT_RADIUS * Rules.CELL_SIZE
	var outline: PackedFloat32Array = lamp["outline"]
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for ring in RINGS + 1:
		for k in RAYS:
			var distance := minf(reach * ring / RINGS, outline[k])
			points.append(at + Vector2.from_angle(TAU * k / RAYS) * distance)
			var left := 1.0 - distance / reach
			colors.append(Color(LIGHT_COLOR * (STRENGTH * bright * left * left), 1.0))
	var indices := PackedInt32Array()
	for ring in RINGS:
		for k in RAYS:
			var a := ring * RAYS + k
			var b := ring * RAYS + (k + 1) % RAYS
			indices.append_array([a, a + RAYS, b + RAYS, a, b + RAYS, b])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)
	if lamp["delay"] > 0.0 and not lamp["house"]: # (not over the generator itself)
		draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 0.9, 0.65) * bright)


## The lamps of a house in sight: small shades seen from above, as faint as all that hangs from a ceiling.
func _draw_shades() -> void:
	var view := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()).grow(8.0)
	for i: int in _lamps:
		for lamp: Dictionary in _lamps[i]:
			var at: Vector2 = lamp["at"]
			if lamp["house"] and view.has_point(at) and (fog == null or fog.sees(at)):
				var bright := brightness(_age[i], lamp["delay"])
				_shades.draw_rect(Rect2((at - Vector2(3, 3)).round(), Vector2(6, 6)), Color(Color(0.2, 0.16, 0.13).lerp(Color(0.6, 0.45, 0.2), bright), MapLife.FAINT))
				_shades.draw_rect(Rect2((at - Vector2(1.5, 1.5)).round(), Vector2(3, 3)), Color(1.0, 0.9, 0.65, (MapLife.FAINT + 0.2) * bright))


static func _is_room(world: WorldMap, cell: Vector2i) -> bool:
	return world.is_indoor(cell) and world.is_open_floor(cell)
