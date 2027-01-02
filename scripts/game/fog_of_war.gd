class_name FogOfWar
extends Node2D
## Fog of war and line of sight for this peer's own character.
##
## Every frame (at most once a physics step: when the machine is slow and several steps
## fall into a frame, this must not add to each; and hardly ever while the viewer stands
## still, see REFRESH) RAY_COUNT rays are cast from the character against the wall
## collision shapes. Mice look all around (360 degrees; through binoculars only a strip); the cat only sees the half
## in front of it (CAT_VIEW_ANGLE around `facing`). Everything outside the view is
## covered with fog, and other characters outside the view are hidden.
##
## Heights: a wall at least as high as the viewer blocks the view completely (found
## with physics rays on the sight layers, see WorldMap). A lower wall is looked over,
## but it still hides what is close behind it, like in reality: the further the
## viewer is from the wall, the longer the hidden zone behind it (Rules.hidden_zone()).
## A character in that zone is hidden. The fog shows the zone where a crouching mouse
## would be hidden as a lighter shadow behind low walls; it shrinks as you walk up
## to the wall. Characters that are seen are drawn above the fog and its shadows.
##
## Walls one can push through (hedges, wheat, curtains) end the view, but close behind
## them the fog has small holes, fewer the further back (SoftWalls). A character there
## is drawn under that fog, so only scraps of it show.
##
## This only affects what this peer draws. Every client still receives all
## positions; filtering them on the server is a later anti-cheat step.

const RAY_COUNT := 360
const FOG_COLOR := Color(0.02, 0.02, 0.04, 0.94)
const SHADOW_COLOR := Color(0.02, 0.02, 0.04, 0.55)
## How far the view reaches into a wall it hits, in cells, so the wall's face shows.
const WALL_REVEAL := 0.3
## The tops of what one looks at are drawn above the fog and its shadows: the
## walls a sight ray meets, with the wall cells joined to them up to this many
## cells away (WorldMap.add_seen_tops()), and the low walls it looks over. So the
## fog and the shadows only start behind them, never on their tops.
const TOP_RADIUS := 5
## Fog reaches this far from the viewer, in pixels: beyond the map in every direction.
const FOG_FAR := 10000.0

## With the viewer standing still the view is cast again only every so many steps, for
## the pallets and gates that may have changed.
const REFRESH := 6

## Characters node of the game scene, set by game.gd.
var characters: Node
## The match's objects, set by game.gd: the roller doors in sight are drawn above the fog.
var objects: MatchObjects
## Dev switch: off shows the whole map and every character.
var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			_reveal_all()
		queue_redraw()

var _viewer: PlayerCharacter
var _origin := Vector2.ZERO
var _range := 0.0
var _view_points := PackedVector2Array()
const OVERHEAD := 2 ## Above the z of the fog: over the characters (_update_character_visibility()), for what one walks under.
var _shadows: Array = [] # per ray: [from, to, from, to ...] distances in pixels
var _tops := {} # cell index -> true: the seen tops, drawn above the fog
var _world: WorldMap
var _area := Rect2() # of the level it is on, in cells
var _look := Vector2.ZERO # where our own cat looks: its cursor aim, without network delay
var _near_range := 0.0 # pixels seen all around, outside the cone
var _frame := 0
var _last_step := -1 # the physics step the view was last cast in
var _still := 0 # steps since the viewer moved or looked elsewhere
var _cast_from: Array = [] # what the view was last cast for
var _directions := PackedVector2Array() # of the rays
var _rim := PackedVector2Array() # their ends at FOG_FAR
var _indices := PackedInt32Array() # of the fog's triangles, and their colours
var _colors := PackedColorArray()
var _distances := PackedFloat32Array() # how far each ray sees clearly (pixels)
var _scraps := PackedFloat32Array() # and how far scraps show beyond that
## The seen tops, and the tufts of hedges and wheat, are drawn above the fog by nodes
## of their own; the tops only again when there are others.
var _tops_layer: Node2D
var _doors_layer: Node2D
var _tufts_layer: Node2D
var busy_hooks := {} ## MatchObjects.hooks_in_use(): these stay under the characters.
var _branches_layer: Node2D # bare trees, street lamps and hooks, over the characters: one walks under them
var _doors := {} # cell -> true: of the roller doors in sight
var _shown_doors := {}
var _shown_tops := {}
var _shown_pieces := {}
var _shown_version := -1
var _shown_world: WorldMap
var _query := PhysicsRayQueryParameters2D.new()


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED # the walls' fills repeat
	_tops_layer = Node2D.new()
	_tops_layer.draw.connect(func() -> void:
		if _world and not _shown_tops.is_empty() and not _view_points.is_empty():
			_world.draw_tops(_tops_layer, _shown_tops, _shown_pieces))
	_tops_layer.material = SoftWalls.material()
	add_child(_tops_layer)
	_doors_layer = Node2D.new()
	_doors_layer.draw.connect(func() -> void:
		if objects and not _view_points.is_empty():
			objects.draw_seen_rollers(_doors_layer, _shown_doors))
	add_child(_doors_layer)
	_tufts_layer = Node2D.new()
	_tufts_layer.draw.connect(_draw_front_tufts)
	_tufts_layer.material = SoftWalls.material()
	add_child(_tufts_layer)
	_branches_layer = Node2D.new()
	_branches_layer.z_index = OVERHEAD
	_branches_layer.draw.connect(func() -> void:
		var world := get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
		if world:
			world.draw_branches(_branches_layer, _shown_pieces, _view_points.is_empty(), busy_hooks))
	add_child(_branches_layer)
	for i in RAY_COUNT:
		_directions.append(Vector2.from_angle(TAU * i / RAY_COUNT))
		_rim.append(_directions[i] * FOG_FAR)
		var j := (i + 1) % RAY_COUNT
		_indices.append_array([i, j, RAY_COUNT + j, i, RAY_COUNT + j, RAY_COUNT + i])
	_colors.resize(RAY_COUNT * 2)
	_colors.fill(FOG_COLOR)


func _process(_delta: float) -> void:
	if Engine.get_physics_frames() == _last_step:
		return # (nothing has moved since)
	_last_step = Engine.get_physics_frames()
	var busy := objects.hooks_in_use(characters) if objects else {}
	if busy != busy_hooks:
		busy_hooks = busy
		_branches_layer.queue_redraw()
	if objects and not _shown_doors.is_empty() and objects.is_rolling(_shown_doors):
		_doors_layer.queue_redraw()
	_viewer = characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	if not enabled or _viewer == null:
		if not _view_points.is_empty():
			_view_points.clear()
			queue_redraw()
			_tops_layer.queue_redraw()
			_doors_layer.queue_redraw()
			_tufts_layer.queue_redraw()
			_branches_layer.queue_redraw()
		return

	# Our own character is drawn above the fog (see _update_character_visibility()).
	_origin = _viewer.global_position
	_range = _viewer.view_range() * Rules.CELL_SIZE
	_near_range = minf(_viewer.near_sight() * Rules.CELL_SIZE, _range)
	_query.from = _origin
	_query.collision_mask = WorldMap.sight_mask(_viewer.height())
	_world = get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	_query.exclude = _world.bodies_under([_origin]) if _world else [] as Array[RID] # on the stairs, a hill or in a locker: one sees out
	_look = (_viewer.get_node("Input") as PlayerInput).aim if _viewer.role == Rules.Role.CAT else _viewer.look_way()
	if _viewer.role == Rules.Role.CAT and not _look.is_zero_approx():
		_viewer.facing = _look # draw our own cat facing the cursor right away

	var now := [_origin, _look if not _look.is_zero_approx() else _viewer.facing, _range, _viewer.height(), _world]
	_still = _still + 1 if now == _cast_from and not _view_points.is_empty() else 0
	_cast_from = now
	if _still >= 2 and _still % REFRESH != 0:
		_update_character_visibility()
		return
	_cast_view()
	_update_character_visibility()
	if _still > 0 or _frame % 2 == 1: # (not in the same step as the low walls' shadows)
		_update_tops()
	queue_redraw()
	_tufts_layer.queue_redraw()


## True if this peer's character can see `target` right now (see Sight).
func can_see(target: PlayerCharacter) -> bool:
	return Sight.can_see(_viewer, target, _world, _look)


func _cast_view() -> void:
	var space := get_world_2d().direct_space_state
	var reveal := WALL_REVEAL * Rules.CELL_SIZE
	var height := _viewer.height()
	# The low-wall shadows are the costly part; they are updated every second frame.
	_frame += 1
	var shadows_now := _frame % 2 == 0 or _still > 0 or _shadows.size() != RAY_COUNT
	if shadows_now:
		_tops.clear()
		_doors.clear()
	_view_points.resize(RAY_COUNT)
	_distances.resize(RAY_COUNT)
	_scraps.resize(RAY_COUNT)
	var soft := _world.soft.look(_origin, _range, height, RAY_COUNT) if _world else PackedVector2Array()
	_shadows.resize(RAY_COUNT)
	var cone := Sight.view_cone(_viewer, _look)
	_area = Rect2(MapGenerator.level_at(Vector2i((_origin / Rules.CELL_SIZE).floor()))["area"])
	var low: Array = _world.low_walls_around(_origin, _range, height, RAY_COUNT) if _world and shadows_now else []
	var all_around := cone.y >= PI
	var last_cell := Vector2i(-1, -1) # (most rays meet the same wall cell as the one before)
	for i in RAY_COUNT:
		if shadows_now:
			_shadows[i] = []
		# Outside the cone the cat still sees a little all around (CAT_NEAR_SIGHT).
		var ray_range := _range if all_around or Sight.in_cone(cone, TAU * i / RAY_COUNT) else _near_range
		if ray_range <= 0.0:
			_view_points[i] = _origin # outside the field of view: nothing seen this way
			_distances[i] = 0.0
			_scraps[i] = 0.0
			continue
		var direction := _directions[i]
		_query.to = _origin + direction * ray_range
		var hit := space.intersect_ray(_query)
		var distance := ray_range
		if not hit.is_empty():
			var met: Vector2 = hit["position"]
			distance = minf(_origin.distance_to(met) + maxf(reveal, _into_edge(met, direction)), ray_range)
			if shadows_now and _world and (soft.is_empty() or distance < soft[i].x):
				var cell := Vector2i(((met + direction * 0.5) / Rules.CELL_SIZE).floor())
				if cell != last_cell:
					last_cell = cell
					_world.add_seen_tops(cell, height, TOP_RADIUS, _tops)
					if _world.kind_at(cell) == WallKind.ROLLER:
						_doors[cell] = true
		_scraps[i] = distance
		if not soft.is_empty() and soft[i].x < distance: # a hedge: clear up to it, scraps behind
			_scraps[i] = minf(soft[i].y, distance)
			distance = soft[i].x
		_view_points[i] = _origin + direction * _scraps[i]
		_distances[i] = distance
		if not low.is_empty() and not low[i].is_empty():
			_shadows[i] = _shadows_along(direction, low[i], height, distance)


## How far one sees into the cliff around the map (MapEdge) from `met` on, in pixels: until
## it is all black, or it ends.
func _into_edge(met: Vector2, direction: Vector2) -> float:
	if _world == null:
		return 0.0
	var at := (met + direction * 0.5) / Rules.CELL_SIZE
	var step := direction / 2.0
	var steps := 0
	while steps < MapEdge.DEPTH * 2:
		if _area.has_point(at):
			if _world.kind_at(Vector2i(at)) != WallKind.BORDER:
				break
		else:
			return MapEdge.DEPTH * Rules.CELL_SIZE # (off the level there is nothing but the cliff)
		at += step
		steps += 1
	return maxf(steps - 1, 0) * Rules.CELL_SIZE / 2.0


## The hidden zones behind the low walls `walls` (WorldMap.low_walls_around()) along
## one ray, as [from, to, from, to ...] distances, for the lowest character there is
## (a crouching mouse).
func _shadows_along(direction: Vector2, walls: Array, height: int, distance: float) -> Array:
	var zones: Array = []
	for wall: Array in walls:
		if wall[0] > distance:
			break
		# The low wall looked over shows whole (its top above any shadow).
		var on_wall: Vector2 = _origin + direction * (float(wall[0]) + 0.5)
		_world.add_seen_tops(Vector2i((on_wall / Rules.CELL_SIZE).floor()), 1, 3, _tops)
		var zone := Rules.hidden_zone(height, wall[2], Rules.MOUSE_CROUCH_HEIGHT, wall[0])
		if zone <= 0.0:
			continue
		var from := minf(wall[1], distance)
		var to := minf(from + zone, distance)
		if not zones.is_empty() and from <= zones[-1]:
			zones[-1] = maxf(zones[-1], to)
		elif to > from:
			zones.append_array([from, to])
	return zones


## Has the seen tops drawn again if others are seen than before, or look different.
func _update_tops() -> void:
	if _world == null:
		return
	if _doors != _shown_doors:
		_shown_doors = _doors.duplicate()
		_doors_layer.queue_redraw()
	var pieces := _world.pieces_to_show(_tops, _sees_past, _origin, _viewer.height())
	if _shown_world == _world and _shown_version == _world.drawn_version and _tops == _shown_tops and pieces == _shown_pieces:
		return
	_shown_world = _world
	_shown_version = _world.drawn_version
	_shown_tops = _tops.duplicate()
	_shown_pieces = pieces
	_tops_layer.queue_redraw()
	_branches_layer.queue_redraw()


func _update_character_visibility() -> void:
	for node in characters.get_children():
		var character := node as PlayerCharacter
		character.visible = character == _viewer or (_fresh(character) and can_see(character)) \
			or character.visible and _viewer.is_falling() and _viewer.fallen() < 0.05 # (filmed once more up there, see LevelWindow)
		var clear := character == _viewer or character.visible and Sight.open_share(_viewer, character, _world) > 0.99
		character.z_index = z_index + 1 if clear else 0 # (behind a hedge: under the fog, in the gaps)
		if character.is_falling() and _viewer.is_falling() and character._faller() == _viewer._faller():
			character.z_index = LevelWindow.PASSING_Z + 1 # (before the edge it fell from)
		if character.posture == Rules.Posture.CARRIED or ActionMotion.LIFTS.has(character.action_name):
			character.z_index += 1 # on the cat's shoulder


## True if this peer's character sees `point` right now (inside the view outline),
## or there is no fog. What stands on a hill in sight rises above its edge: seen too.
func sees(point: Vector2) -> bool:
	return _sees_past(point) or _world != null and _world.stands_on_shown(point, _shown_pieces)


## True if piece `k` (WorldMap) shows above the fog, or there is no fog.
func shows_piece(k: int) -> bool:
	return not enabled or _view_points.is_empty() or _shown_pieces.has(k)


## True if the top of the wall or thing on `cell` shows above the fog, or there is no fog.
func shows_top(cell: Vector2i) -> bool:
	return not enabled or _view_points.is_empty() or _shown_tops.has(MapGenerator.index(cell.x, cell.y))


## What this peer's character sees, as an outline; empty without fog.
func view_outline() -> PackedVector2Array:
	return _view_points if enabled else PackedVector2Array()


func _sees_past(point: Vector2) -> bool:
	if not enabled or _view_points.is_empty():
		return true
	return _in_view(point) and (_world == null or _viewer == null
		or _world.soft.open_share(_origin, point, 5.0, _viewer.height()) >= SoftWalls.LEAST_SHARE)


func _in_view(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _view_points)


## A client only knows where a character is while the server sends it (that is,
## while this peer's character sees it); after that it is hidden.
func _fresh(character: PlayerCharacter) -> bool:
	return multiplayer.is_server() or Time.get_ticks_msec() / 1000.0 - character.last_net_time < Rules.NET_STALE_TIME


func _reveal_all() -> void:
	if characters:
		for node in characters.get_children():
			(node as CanvasItem).visible = true


## The fog is the area between the view outline and a far circle: for every pair of
## neighbouring rays, a quad from the view point out to FOG_FAR. Rays outside the
## field of view have their view point at the origin, so those quads fill the back.
func _draw() -> void:
	if _view_points.is_empty():
		return
	var points := _view_points.duplicate()
	points.append_array(Transform2D(0.0, _origin) * _rim)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, points, _colors)
	_draw_scraps()
	_draw_shadows()


## The fog with holes in it, behind the hedges, wheat and curtains one looks at.
func _draw_scraps() -> void:
	for band in SoftWalls.OPEN.size():
		var points := PackedVector2Array()
		var indices := PackedInt32Array()
		for i in RAY_COUNT:
			var j := (i + 1) % RAY_COUNT
			var one := i if _scraps[i] > _distances[i] else j # (at a wall's end only one ray meets it)
			var two := j if _scraps[j] > _distances[j] else i
			if _scraps[one] <= _distances[one] or _distances[i] < _distances[one] - 0.1 or _distances[j] < _distances[two] - 0.1:
				continue
			var from_one := minf(_distances[one] + SoftWalls.BANDS[band], _scraps[one])
			var from_two := minf(_distances[two] + SoftWalls.BANDS[band], _scraps[two])
			var to_one := minf(_distances[one] + SoftWalls.BANDS[band + 1], _scraps[one])
			var to_two := minf(_distances[two] + SoftWalls.BANDS[band + 1], _scraps[two])
			if to_one <= from_one and to_two <= from_two:
				continue
			var base := points.size()
			points.append(_origin + _directions[i] * from_one)
			points.append(_origin + _directions[i] * to_one)
			points.append(_origin + _directions[j] * to_two)
			points.append(_origin + _directions[j] * from_two)
			for corner in [0, 1, 2, 0, 2, 3]:
				indices.append(base + corner)
		if points.is_empty():
			continue
		var colors := PackedColorArray()
		colors.resize(points.size())
		colors.fill(FOG_COLOR)
		var uvs := PackedVector2Array()
		for point in points:
			uvs.append(point / SoftWalls.SCRAPS)
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors, uvs,
			PackedInt32Array(), PackedFloat32Array(), SoftWalls.scraps_texture(band).get_rid())


## The tufts one looks at, above the fog.
func _draw_front_tufts() -> void:
	if _view_points.is_empty() or _world == null or _viewer == null:
		return
	var outlines := DrawBatch.new()
	var fills := DrawBatch.new()
	_world.soft.add_front_tufts(_origin, _range, _viewer.height(), _distances, outlines, fills)
	outlines.draw(_tufts_layer)
	fills.draw(_tufts_layer)


## Each shadow zone of a ray is drawn as a thin wedge up to the next ray.
func _draw_shadows() -> void:
	var points := PackedVector2Array()
	var indices := PackedInt32Array()
	var count := _shadows.size()
	for i in count:
		var zones: Array = _shadows[i]
		if zones.is_empty():
			continue
		var a := Vector2.from_angle(TAU * i / count)
		var b := Vector2.from_angle(TAU * (i + 1) / count)
		for k in range(0, zones.size(), 2):
			var base := points.size()
			points.append_array([_origin + a * zones[k], _origin + a * zones[k + 1],
				_origin + b * zones[k + 1], _origin + b * zones[k]])
			indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	if points.is_empty():
		return
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(SHADOW_COLOR)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)
