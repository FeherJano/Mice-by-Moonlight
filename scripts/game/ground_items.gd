class_name GroundItems
extends Node2D
## Items nobody holds: on a chest just searched, or on the ground where a mouse put one
## down. A mouse takes one with E (MatchRules), with whatever charge is left in it, and puts
## down the one it held. The server decides, every peer keeps the same list.

const REACH := 26.0 ## Pixels from the middle of a mouse to an item it can take.
const POP_TIME := 0.5
const SPRITES := {Rules.Item.MEDKIT: "medkit", Rules.Item.TOOLBOX: "toolbox", Rules.Item.MAP: "map",
	Rules.Item.TOY: "toy_mouse", Rules.Item.BINOCULARS: "binoculars", Rules.Item.FLASHLIGHT: "flashlight"}

var characters: Node
var world: WorldMap
var objects: MatchObjects
var fog: FogOfWar
## id -> {"id", "item", "quality", "charge", "at", "age", "on_chest"}
var items := {}

var _next_id := 1
var _font := ThemeDB.fallback_font
var _above := Node2D.new() # for what lies on a chest: its top is drawn over the fog


func _ready() -> void:
	for sprite: String in SPRITES.values(): # (loaded now, not when the first one is found)
		SpriteBank.texture("objects/%s.png" % sprite)
	_above.z_index = 11 # (like the characters, which come after this node)
	_above.draw.connect(_draw_on.bind(_above, true))
	add_child(_above)


## Server: puts an item down at `at`, or beside it if one lies there already.
func put(item: Rules.Item, quality: int, charge: float, at: Vector2, on_chest := false) -> int:
	var spot := at if on_chest else _free_spot(at)
	var id := _next_id
	_next_id += 1
	_put.rpc(id, item, quality, charge, spot, on_chest)
	return id


## Server: `id` is gone; what it was.
func take(id: int) -> Dictionary:
	var found: Dictionary = items.get(id, {})
	if not found.is_empty():
		_remove.rpc(id)
	return found


## The nearest item in reach of `from`, or empty.
func near(from: Vector2) -> Dictionary:
	var best := {}
	for entry: Dictionary in items.values():
		var distance := from.distance_to(entry["at"])
		if distance <= REACH and (best.is_empty() or distance < from.distance_to(best["at"])) and _reachable(from, entry):
			best = entry
	return best


## Server, dev test: takes them all away.
func clear() -> void:
	for id: int in items.keys():
		_remove.rpc(id)


## Server, dev test: one of every item, a row for each quality, on the free ground nearest to
## a corner of the map.
func lay_out_all() -> void:
	var corner := _free_corner(Vector2i(SPRITES.size() * 2, Rules.Quality.size() * 2))
	if corner.x < 0:
		return
	for column in SPRITES.size():
		for quality in Rules.Quality.size():
			put(SPRITES.keys()[column], quality, 1.0, NavGrid.center_of(corner + Vector2i(column, quality) * 2))


## The first cell of a rectangle of `size` cells with nothing on it, the nearest to a corner.
func _free_corner(size: Vector2i) -> Vector2i:
	var ground := MapGenerator.ground_size
	var best := Vector2i(-1, -1)
	var nearest := INF
	for y in range(4, ground.y - size.y - 4): # (not where the HUD covers the corner)
		for x in range(8, ground.x - size.x - 8):
			var off := Vector2(minf(x, ground.x - size.x - x), minf(y, ground.y - size.y - y)).length()
			if off < nearest and _is_free(Rect2i(Vector2i(x, y), size)):
				nearest = off
				best = Vector2i(x, y)
	return best


func _is_free(rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if world.kind_at(Vector2i(x, y)) != WallKind.EMPTY or not world.has_room(NavGrid.center_of(Vector2i(x, y))):
				return false
	return true


## Not through a wall, and from a chest only from its front.
func _reachable(from: Vector2, entry: Dictionary) -> bool:
	if entry["on_chest"]:
		var chest := _chest_under(entry)
		return chest.is_empty() or MatchObjects.in_front(chest, from)
	return ScratchMarks.open_line(world, from, entry["at"])


func _chest_under(entry: Dictionary) -> Dictionary:
	var index := objects.chests.find_custom(func(one: Dictionary) -> bool: return one["center"] == entry["at"]) if entry["on_chest"] else -1
	return objects.chests[index] if index >= 0 else {}


## Whether this peer sees it: where it is, or the front of the chest it lies on.
func _is_seen(entry: Dictionary) -> bool:
	if fog == null or fog.sees(entry["at"]):
		return true
	var chest := _chest_under(entry)
	return not chest.is_empty() and fog.sees(MatchObjects.front_spot(chest))


func _free_spot(at: Vector2) -> Vector2:
	for ring in 4:
		for k in maxi(ring * 6, 1):
			var spot := at + Vector2.from_angle(TAU * k / maxf(ring * 6, 1)) * ring * 13.0
			if items.values().any(func(entry: Dictionary) -> bool: return entry["at"].distance_to(spot) < 12.0):
				continue
			if ring == 0 or ScratchMarks.open_line(world, at, spot):
				return spot
	return at


@rpc("authority", "call_local", "reliable")
func _put(id: int, item: int, quality: int, charge: float, at: Vector2, on_chest: bool) -> void:
	items[id] = {"id": id, "item": item, "quality": quality, "charge": charge, "at": at, "age": 0.0, "on_chest": on_chest}


@rpc("authority", "call_local", "reliable")
func _remove(id: int) -> void:
	items.erase(id)
	queue_redraw()
	_above.queue_redraw()


func _process(delta: float) -> void:
	for entry: Dictionary in items.values():
		entry["age"] += delta
	if not items.is_empty():
		queue_redraw()
		_above.queue_redraw()


func _draw() -> void:
	_draw_on(self, false)


## The items on the chests, or the others: only their pictures. How good one is and what is
## left in it shows once this peer's mouse stands where it can take it.
func _draw_on(canvas: CanvasItem, on_chests: bool) -> void:
	var offered: int = offered_to(characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null)
	for entry: Dictionary in items.values():
		if entry["on_chest"] != on_chests or not _is_seen(entry):
			continue
		var up := 10.0 * sin(PI * minf(entry["age"] / POP_TIME, 1.0)) # out of the chest, or out of its paws
		var near_it: bool = entry["id"] == offered
		if near_it:
			var color := Rules.QUALITY_COLORS[entry["quality"]]
			canvas.draw_circle(entry["at"], 9.0, Color(color, 0.3))
			canvas.draw_arc(entry["at"], 9.0, 0.0, TAU, 20, Color(color, 0.85), 1.0)
		SpriteBank.draw_object(canvas, SPRITES[entry["item"]], (entry["at"] - Vector2(0, up)).round(), Vector2i.DOWN)
		if near_it and not Settings.interaction_hints: # (the hint above it says it, too)
			canvas.draw_string(_font, entry["at"] + Vector2(-20, -12), "%d%%" % Rules.percent(entry["charge"]),
				HORIZONTAL_ALIGNMENT_CENTER, 40.0, 8, Color(1.0, 0.5, 0.45) if entry["charge"] <= 0.25 else UITheme.CREAM)


## The item `me` would take where it stands (its id), 0 for none.
func offered_to(me: PlayerCharacter) -> int:
	if me == null or me.role != Rules.Role.MOUSE or not me.can_move() or me.carried_by or me.posture == Rules.Posture.HIDING:
		return 0
	return near(me.position).get("id", 0)
