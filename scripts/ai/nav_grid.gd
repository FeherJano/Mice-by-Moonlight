class_name NavGrid
extends RefCounted
## Path finding for the bots. Paths are found on a navigation mesh made from the
## map's real shapes (WorldMap.nav_obstacles: walls at any angle, pieces, terrain),
## kept a character's radius off them. Mice may go through windows, fence gaps and
## dropped pallets (vaulting, so those cost more); the cat vaults windows (slower,
## so they cost even more) and has to break a dropped pallet (it walks up and
## presses Space). These are links across the opening, for mice (navigation layer
## 1) or the cat (layer 2); each pallet gap also has a link to walk through it while
## its pallet stands or is broken, and each roller door once it is open. A path comes back as points about a cell apart,
## with the middle of each vault on it (PathFollower presses Space there). Stairs
## between levels are handled by path(): a path to another level leads onto the
## stairs that go there.
## The grid (AStarGrid2D, 8 directions, no cutting corners) is the fall-back while
## the mesh is not ready, and answers the cell questions (is_open(), clear_line()).
## One NavGrid per map, made on first use (NavGrid.of()); it follows the map's
## changes (pallets, gates) through WorldMap.cells_changed.

const MOUSE_VAULT_COST := 4.0
const CAT_VAULT_COST := 7.0
const CAT_PALLET_COST := 10.0

static var _current: NavGrid

var world: WorldMap
var _open := PackedByteArray() # per cell, row by row: is_open()
var _width := 0
var _mouse := AStarGrid2D.new()
var _cat := AStarGrid2D.new()
var _nav_map := RID()
var _mesh_ready := false
var _region := RID()
var _links: Array[RID] = []
## Pallet gap cells -> [link to walk through, the mouse's vault link, the cat's break link].
var _pallet_links := {}
var _mesh: NavigationPolygon
var _vaults: Array[Vector2i] = [] # the straight windows and fence gaps painted in cells
var _gaps: Array[Vector2i] = []
var _released := false
var _bake_task := -1 # WorkerThreadPool task baking the mesh

const MOUSE_LAYER := 1
const CAT_LAYER := 2


## The grid for `world`'s current map.
static func of(map: WorldMap) -> NavGrid:
	if _current == null or _current.world != map or _current._mouse.region.size != Vector2i(MapGenerator.width, MapGenerator.height):
		if _current:
			_current.release()
		_current = NavGrid.new(map)
	return _current


## Drops the grid (and frees the navigation mesh) of `map`, which is going away.
static func forget(map: WorldMap) -> void:
	if _current and _current.world == map:
		_current.release()
		_current = null


func _init(map: WorldMap) -> void:
	world = map
	for grid: AStarGrid2D in [_mouse, _cat]:
		grid.region = Rect2i(0, 0, MapGenerator.width, MapGenerator.height)
		grid.cell_size = Vector2.ONE
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.update()
	_width = MapGenerator.width
	_open.resize(_width * MapGenerator.height)
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			_refresh(Vector2i(x, y))
	world.cells_changed.connect(_on_cells_changed)
	_build_mesh()


func _on_cells_changed(cells: Array) -> void:
	for cell: Vector2i in cells:
		_refresh(cell)
		_refresh_links(cell)


## Frees the navigation mesh (a new map replaces this one).
func release() -> void:
	_released = true
	if _bake_task >= 0: # (a bake still running must finish before the map goes)
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1
	if _nav_map.is_valid():
		for link in _links:
			NavigationServer2D.free_rid(link)
		NavigationServer2D.free_rid(_region)
		NavigationServer2D.free_rid(_nav_map)
	_nav_map = RID()
	_mesh_ready = false
	if world and world.cells_changed.is_connected(_on_cells_changed):
		world.cells_changed.disconnect(_on_cells_changed)


## The navigation mesh of the map: walkable is every level's area, less what
## stops movement (kept PLAYER_RADIUS off), less open air (nobody plans a fall)
## and the pallet gaps (crossed by links, since a pallet can be dropped there).
func _build_mesh() -> void:
	var size := float(Rules.CELL_SIZE)
	var source := NavigationMeshSourceGeometryData2D.new()
	for level: Dictionary in MapGenerator.levels:
		var area: Rect2i = level["area"]
		source.add_traversable_outline(_rect_outline(Rect2(Vector2(area.position) * size, Vector2(area.size) * size)))
	for polygon in world.nav_obstacles:
		source.add_obstruction_outline(polygon)
	var gaps: Array[Vector2i] = []
	for y in MapGenerator.height:
		var air_from := -1
		for x in MapGenerator.width + 1:
			var kind := world.kind_at(Vector2i(x, y)) if x < MapGenerator.width else WallKind.EMPTY
			if kind == WallKind.AIR and air_from < 0:
				air_from = x
			elif kind != WallKind.AIR and air_from >= 0:
				source.add_obstruction_outline(_rect_outline(Rect2(Vector2(air_from, y) * size, Vector2(x - air_from, 1) * size)))
				air_from = -1
			if WallKind.is_vault(kind) and not world.is_diagonal(Vector2i(x, y)) and world.vault_axis(Vector2i(x, y)) != Vector2i.ZERO:
				_vaults.append(Vector2i(x, y))
			if kind in [WallKind.PALLET, WallKind.PALLET_DOWN, WallKind.ROLLER] and not MapGenerator.free_piece_cells.has(Vector2i(x, y)):
				gaps.append(Vector2i(x, y))
				source.add_obstruction_outline(_rect_outline(Rect2(Vector2(x, y) * size, Vector2.ONE * size)))
	for opening: Dictionary in world.openings: # (a window's body is among the obstacles)
		if opening["kind"] == WallKind.PALLET:
			source.add_obstruction_outline(WorldMap.box_polygon([opening["center"], opening["across"].orthogonal(),
				Vector2(opening["half"], size / 2.0)]))
	_mesh = NavigationPolygon.new()
	_mesh.agent_radius = Rules.PLAYER_RADIUS * size
	_gaps = gaps
	# Baked on a worker thread (seconds on a big map); the grid finds the paths meanwhile.
	_bake_task = WorkerThreadPool.add_task(_bake.bind(source), false, "navmesh")


func _bake(source: NavigationMeshSourceGeometryData2D) -> void:
	NavigationServer2D.bake_from_source_geometry_data(_mesh, source)
	_drop_slivers(_mesh)
	_use_mesh.call_deferred()


## Merges the slivers (under a pixel wide) of a baked mesh into the polygon along
## their longest edge: where shapes meet at odd angles they come out, and the
## navigation map can't tell their edges apart. The neighbour takes over the
## sliver's other corners, so that what lay beyond it still joins edge to edge
## (left out, a sliver is a seam nobody finds a way across).
static func _drop_slivers(mesh: NavigationPolygon) -> void:
	var vertices := mesh.get_vertices()
	var index_of := {} # position -> its first index: corners in the same place are one
	var polygons: Array[PackedInt32Array] = []
	var owner_of := {} # edge (Vector2i of its corners, in the polygon's order) -> polygon
	for i in mesh.get_polygon_count():
		var polygon := PackedInt32Array()
		for corner in mesh.get_polygon(i):
			polygon.append(index_of.get_or_add(vertices[corner], corner))
		polygons.append(polygon)
		for k in polygon.size():
			owner_of[Vector2i(polygon[k], polygon[(k + 1) % polygon.size()])] = i
	var changed := false
	for i in polygons.size():
		var polygon := polygons[i]
		var area := 0.0
		var longest := 0.0
		var at := 0 # the longest edge starts at this corner
		for k in polygon.size():
			var a := vertices[polygon[k]]
			var b := vertices[polygon[(k + 1) % polygon.size()]]
			area += a.cross(b) / 2.0
			if a.distance_to(b) > longest:
				longest = a.distance_to(b)
				at = k
		if longest > 0.0 and absf(area) / longest >= 0.5:
			continue
		changed = true
		polygons[i] = PackedInt32Array()
		var from := polygon[at]
		var to := polygon[(at + 1) % polygon.size()]
		var other: int = owner_of.get(Vector2i(to, from), -1)
		if other < 0 or other == i:
			continue # (at the mesh's rim: nothing beyond it)
		var joined := PackedInt32Array()
		for corner in polygons[other]:
			joined.append(corner)
			if corner == to: # its edge to -> from now goes by the sliver's other corners
				for k in range(2, polygon.size()):
					joined.append(polygon[(at + k) % polygon.size()])
		polygons[other] = joined
		for k in joined.size():
			owner_of[Vector2i(joined[k], joined[(k + 1) % joined.size()])] = other
	if not changed:
		return
	mesh.clear_polygons()
	for polygon in polygons:
		if polygon.size() >= 3:
			mesh.add_polygon(polygon)


## The baked mesh in use: its map, region and links.
func _use_mesh() -> void:
	if _bake_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_bake_task) # (done: this only collects it)
		_bake_task = -1
	var mesh := _mesh
	if _released or mesh == null or mesh.get_polygon_count() == 0:
		return # (the grid finds the paths)
	var gaps := _gaps
	_nav_map = NavigationServer2D.map_create()
	NavigationServer2D.map_set_cell_size(_nav_map, mesh.cell_size)
	# (Corners closer than a pixel stay apart: edges fit exactly, see _drop_slivers().)
	NavigationServer2D.map_set_merge_rasterizer_cell_scale(_nav_map, 0.05)
	NavigationServer2D.map_set_active(_nav_map, true)
	_region = NavigationServer2D.region_create()
	NavigationServer2D.region_set_map(_region, _nav_map)
	NavigationServer2D.region_set_navigation_layers(_region, MOUSE_LAYER | CAT_LAYER)
	NavigationServer2D.region_set_navigation_polygon(_region, mesh)
	# Vaults: windows and fence gaps.
	for cell in _vaults:
		_link(cell, world.vault_axis(cell), MOUSE_LAYER, MOUSE_VAULT_COST)
		_link(cell, world.vault_axis(cell), CAT_LAYER, CAT_VAULT_COST)
	# Pallet gaps: through it, or over (the mouse) / breaking (the cat) a dropped pallet.
	for cell in gaps:
		var across := Vector2i.DOWN if cell + Vector2i.LEFT in gaps or cell + Vector2i.RIGHT in gaps else Vector2i.RIGHT
		_pallet_links[cell] = [_link(cell, across, MOUSE_LAYER | CAT_LAYER, 1.0), _link(cell, across, MOUSE_LAYER, MOUSE_VAULT_COST),
			_link(cell, across, CAT_LAYER, CAT_PALLET_COST)]
		_refresh_links(cell)
	# Openings at any angle: one link through the middle.
	for opening: Dictionary in world.openings:
		var a: Vector2 = opening["center"] - opening["across"] * Rules.CELL_SIZE
		var b: Vector2 = opening["center"] + opening["across"] * Rules.CELL_SIZE
		if opening["kind"] == WallKind.PALLET:
			_pallet_links[opening["key"]] = [_link_between(a, b, MOUSE_LAYER | CAT_LAYER, 1.0),
				_link_between(a, b, MOUSE_LAYER, MOUSE_VAULT_COST), _link_between(a, b, CAT_LAYER, CAT_PALLET_COST)]
			_refresh_links(opening["key"])
		else:
			_link_between(a, b, MOUSE_LAYER, MOUSE_VAULT_COST)
			_link_between(a, b, CAT_LAYER, CAT_VAULT_COST)
	# Off the edge of a hill: only down.
	for hill: Array in world.hills:
		for way: Array in _ways_down(hill[0]):
			for role: Rules.Role in [Rules.Role.MOUSE, Rules.Role.CAT]: # (the stagger costs time to walk)
				var lost := Rules.fall_time(role, Rules.HILL_DROP) * Rules.CELL_SIZE \
					* (Rules.CAT_SPEED if role == Rules.Role.CAT else Rules.MOUSE_RUN_SPEED)
				_link_between(way[0], way[1], CAT_LAYER if role == Rules.Role.CAT else MOUSE_LAYER,
					1.0 + lost / way[0].distance_to(way[1]), false)
	# (The server takes the mesh up in its own time, on a thread: forcing it here would
	# hold the game up for a moment. Until then the grid finds the paths.)


## A link across `cell` along `axis` (from the cell before it to the one after),
## for `layers`, costing `cost` times its length.
func _link(cell: Vector2i, axis: Vector2i, layers: int, cost: float) -> RID:
	return _link_between(center_of(cell - axis), center_of(cell + axis), layers, cost)


## Where one can step off a hill, every two cells or so along its edge: [from, to] each.
func _ways_down(hill: Dictionary) -> Array:
	var size := float(Rules.CELL_SIZE)
	var ways: Array = []
	var bounds: Rect2 = hill["bounds"]
	for side: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var along := Vector2(absf(side.y), absf(side.x))
		var length := bounds.size.dot(along)
		for k in range(1, floori(length / (size * 2.0))):
			var point := bounds.get_center() + along * (k * size * 2.0 - length / 2.0)
			var steps := 0
			while MapHill.is_on_top(hill, point) and steps < 100: # out to its edge
				point += side
				steps += 1
			var to := point + side * (Rules.PLAYER_RADIUS * size + 3.0)
			var from := point - side * (Rules.PLAYER_RADIUS * size + 10.0)
			if steps > 0 and not MapHill.is_on_ramp(hill, point) and is_open(cell_of(to)) and world.hill_at(from) >= 0:
				ways.append([from, to])
	return ways


func _link_between(from: Vector2, to: Vector2, layers: int, cost: float, both_ways := true) -> RID:
	var link := NavigationServer2D.link_create()
	NavigationServer2D.link_set_map(link, _nav_map)
	NavigationServer2D.link_set_start_position(link, from)
	NavigationServer2D.link_set_end_position(link, to)
	NavigationServer2D.link_set_bidirectional(link, both_ways)
	NavigationServer2D.link_set_navigation_layers(link, layers)
	NavigationServer2D.link_set_travel_cost(link, cost)
	_links.append(link)
	return link


## A pallet gap's links follow its pallet: walk through while it stands or is
## broken; vault over it (a mouse) or break it (the cat) once it is down.
func _refresh_links(cell: Vector2i) -> void:
	if not _pallet_links.has(cell):
		return
	var down := world.kind_at(cell) == WallKind.PALLET_DOWN
	var links: Array = _pallet_links[cell]
	NavigationServer2D.link_set_enabled(links[0], not down and world.kind_at(cell) != WallKind.ROLLER)
	NavigationServer2D.link_set_enabled(links[1], down)
	NavigationServer2D.link_set_enabled(links[2], down)


static func _rect_outline(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


func _refresh(cell: Vector2i) -> void:
	var kind := world.kind_at(cell)
	_open[cell.y * _width + cell.x] = 1 if WallKind.is_passable(kind) and kind != WallKind.AIR else 0
	if kind == WallKind.AIR: # walkable only to fall: no bot plans that
		_mouse.set_point_solid(cell, true)
		_cat.set_point_solid(cell, true)
		return
	if WallKind.is_passable(kind):
		_mouse.set_point_solid(cell, false)
		_cat.set_point_solid(cell, false)
		_mouse.set_point_weight_scale(cell, 1.0)
		_cat.set_point_weight_scale(cell, 1.0)
		return
	# (The grid can't line up with an opening at an angle: only the mesh goes there.)
	var vault := WallKind.is_vault(kind) and not world.is_diagonal(cell) and not MapGenerator.free_piece_cells.has(cell)
	_mouse.set_point_solid(cell, not vault)
	_mouse.set_point_weight_scale(cell, MOUSE_VAULT_COST)
	_cat.set_point_solid(cell, not vault)
	_cat.set_point_weight_scale(cell, CAT_PALLET_COST if kind == WallKind.PALLET_DOWN else CAT_VAULT_COST)


func grid_for(as_cat: bool) -> AStarGrid2D:
	return _cat if as_cat else _mouse


## True if the cell can be walked through (not counting vaults).
func is_open(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _width and cell.y * _width < _open.size() \
		and _open[cell.y * _width + cell.x] == 1


## True once the navigation server has taken up the baked mesh (paths come from it then).
func mesh_ready() -> bool:
	if not _mesh_ready and _nav_map.is_valid() and NavigationServer2D.map_get_iteration_id(_nav_map) > 0:
		_mesh_ready = NavigationServer2D.map_get_closest_point_owner(_nav_map, _mesh.get_vertices()[0]).is_valid()
	return _mesh_ready


## A path of cell centres (world positions) from `from` to `to`; empty if there is
## none. If `to` is on another level the path ends on the stairs toward it (stepping
## on them takes the character there). A blocked goal is swapped for the nearest
## open cell around it.
func path(from: Vector2, to: Vector2, as_cat: bool) -> PackedVector2Array:
	return _find(from, to, as_cat, true)


## How long that way is (in cells), INF if there is none: much cheaper than the path
## itself, for comparing places to go to.
func way_length(from: Vector2, to: Vector2, as_cat: bool) -> float:
	return length_of(_find(from, to, as_cat, false))


## The corners of that way; empty if there is none.
func corners(from: Vector2, to: Vector2, as_cat: bool) -> PackedVector2Array:
	return _find(from, to, as_cat, false)


## path(), or only its corners if not `to_follow`.
func _find(from: Vector2, to: Vector2, as_cat: bool, to_follow: bool) -> PackedVector2Array:
	var grid := grid_for(as_cat)
	var start := nearest_open(cell_of(from), grid)
	var goal := cell_of(to)
	var here: Rect2i = MapGenerator.level_at(start)["area"]
	var there: Rect2i = MapGenerator.level_at(goal)["area"]
	if here != there:
		var stairs := _stairs_toward(here, there, from, to)
		if stairs.x < 0:
			return PackedVector2Array()
		goal = stairs
	var goal_point := to if goal == cell_of(to) else center_of(goal)
	goal = nearest_open(goal, grid)
	if goal.x >= 0 and mesh_ready():
		var corners := NavigationServer2D.map_get_path(_nav_map, from, goal_point, true, CAT_LAYER if as_cat else MOUSE_LAYER)
		# (Short of the goal, the mesh found only the nearest reachable point: the
		# grid says whether there is a way at all.)
		if corners.size() >= 2 and minf(corners[-1].distance_to(goal_point), corners[-1].distance_to(center_of(goal))) \
				< 1.5 * Rules.CELL_SIZE:
			return _resampled(corners) if to_follow else corners
	if start.x < 0 or goal.x < 0:
		return PackedVector2Array()
	var cells := grid.get_id_path(start, goal, true)
	var points := PackedVector2Array()
	for cell in cells:
		points.append((Vector2(cell) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE)
	return points


## True if `point` (of a path) is on a window, a fence gap or a dropped pallet: the
## bot has to press Space there.
func is_vault_point(point: Vector2) -> bool:
	var cell := cell_of(point)
	if MapGenerator.free_piece_cells.has(cell):
		return world.openings.any(func(opening: Dictionary) -> bool:
			return opening["center"].distance_to(point) < 2.0 and world.is_vault_now(opening))
	return WallKind.is_vault(world.kind_at(cell)) or world.kind_at(cell) == WallKind.PALLET_DOWN


## A navmesh path (its corners) as points about a cell apart, as the bots follow
## them; where it crosses a window, a fence gap or a dropped pallet, the middle of
## that cell is one of the points (the bot presses Space there).
func _resampled(corners: PackedVector2Array) -> PackedVector2Array:
	var size := float(Rules.CELL_SIZE)
	var points := PackedVector2Array([corners[0]])
	for i in range(1, corners.size()):
		var a := corners[i - 1]
		var b := corners[i]
		var steps := maxi(1, ceili(a.distance_to(b) / size))
		# Only the openings by this stretch: looking at all of them at every step took
		# most of a bot's thinking.
		var about := Rect2(a, Vector2.ZERO).expand(b).grow(size * 2.5)
		var near: Array = []
		for opening: Dictionary in world.openings:
			if about.has_point(opening["center"]) and world.is_vault_now(opening):
				near.append(opening["center"])
		for k in range(1, steps + 1):
			var point := a.lerp(b, float(k) / steps)
			var cell := cell_of(point)
			if not MapGenerator.free_piece_cells.has(cell) and not is_open(cell) and MapGenerator.is_inside(cell) and (WallKind.is_vault(world.kind_at(cell))
					or world.kind_at(cell) == WallKind.PALLET_DOWN):
				point = center_of(cell)
			var inside := false
			for middle: Vector2 in near: # the middle of one at an angle, where it crosses it
				if points[-1].distance_to(middle) > 1.0 \
						and Geometry2D.get_closest_point_to_segment(middle, points[-1], point).distance_to(middle) < 3.0:
					# (No other point in its body: nobody can stand there.)
					while points.size() > 1 and points[-1].distance_to(middle) < size * 0.85:
						points.remove_at(points.size() - 1)
					points.append(middle)
				inside = inside or points[-1] == middle and point.distance_to(middle) < size * 0.85
			if inside:
				continue
			if points[-1].distance_to(point) > 1.0:
				points.append(point)
	return points


## The walking length of a path (in cells), or INF if there is none.
static func length_of(points: PackedVector2Array) -> float:
	if points.is_empty():
		return INF
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total / Rules.CELL_SIZE


## The first cell past the middle of a staircase on level `here` toward level
## `there` (through the ground floor if both are upper or lower levels): reaching
## it takes the character over. Of several the one that is least of a detour between `from` and
## `to`, as the crow flies. (-1, -1) if none.
func _stairs_toward(here: Rect2i, there: Rect2i, from: Vector2, to: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var least := INF
	var target := MapGenerator.logical_position(to)
	var start := MapGenerator.logical_position(from)
	for stairs: Dictionary in MapGenerator.staircases:
		var shape: Dictionary = stairs["shape"]
		var up: bool = stairs["a_area"] == here and stairs["b_area"] == there
		if not up and stairs["b_area"] != here: # (else back down, or up, to the ground floor)
			continue
		var on: Vector2 = stairs["mouth_a" if up else "mouth_b"]
		var off: Vector2 = stairs["mouth_b" if up else "mouth_a"]
		var way := start.distance_to(on) + off.distance_to(target)
		if way < least:
			least = way
			best = shape["half_b" if up else "half_a"][int(shape.get("width", 2)) / 2] + (Vector2i.ZERO if up else stairs["offset"])
	return best


## The nearest cell to `cell` that is not solid on `grid` (searching outward a
## few rings); (-1, -1) if none.
func nearest_open(cell: Vector2i, grid: AStarGrid2D) -> Vector2i:
	if grid.region.has_point(cell) and not grid.is_point_solid(cell):
		return cell
	for ring in range(1, 5):
		var best := Vector2i(-1, -1)
		var best_distance := INF
		for dy in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var other := cell + Vector2i(dx, dy)
				if grid.region.has_point(other) and not grid.is_point_solid(other) \
						and WallKind.is_passable(world.kind_at(other)):
					var distance := Vector2(dx, dy).length()
					if distance < best_distance:
						best_distance = distance
						best = other
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## True if a character can walk in a straight line from `a` to `b` (both world
## positions) without touching a wall or vault, so it may skip path points. `radius`: less
## than its own for one that is already pressed against a wall.
func clear_line(a: Vector2, b: Vector2, radius := Rules.PLAYER_RADIUS) -> bool:
	a /= Rules.CELL_SIZE # (in cells from here on)
	var offset := b / Rules.CELL_SIZE - a
	var length := offset.length()
	if length < 0.01:
		return true
	var side := offset.orthogonal() / length * radius
	var bounds := Rect2(0, 0, _width, _open.size() / _width).grow(-radius)
	if not bounds.has_point(a) or not bounds.has_point(a + offset):
		return false
	var steps := ceili(length * 3.0)
	# (One pressed against a wall may stand in a cell that counts as wall.)
	var skipped := ceili(steps * 0.7 / length) if radius < Rules.PLAYER_RADIUS else 0
	for i in range(skipped, steps + 1 - skipped):
		var point := a + offset * (float(i) / steps)
		var left := point + side
		var right := point - side
		if _open[int(point.y) * _width + int(point.x)] == 0 or _open[int(left.y) * _width + int(left.x)] == 0 \
				or _open[int(right.y) * _width + int(right.x)] == 0:
			return false
	return true


static func cell_of(point: Vector2) -> Vector2i:
	return Vector2i((point / Rules.CELL_SIZE).floor())


static func center_of(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
