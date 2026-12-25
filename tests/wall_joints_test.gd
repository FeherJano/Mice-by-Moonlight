extends SceneTree
## Walls meeting at an angle fit together (MapWalls.join()): no corner of one sticks
## out of the other. Railings at a corner end where they cross. Rocks, ponds and
## bushes (MapBlocks) are in one piece, at least two blocks thick, and always the same.
## Run: godot --headless --path . --script tests/wall_joints_test.gd

var _failed := 0


func _init() -> void:
	var middle := Vector2(400, 400)
	for turn in 8:
		for bend in [45, 90, 135, -45, -90, -135]:
			var out := Vector2.from_angle(turn * PI / 4.0)
			var other := out.rotated(PI - deg_to_rad(bend))
			for flip in [false, true]:
				var one := MapWalls.free_wall(WallKind.WOOD_FENCE, middle, middle + out * 100.0)
				var two := MapWalls.free_wall(WallKind.WOOD_FENCE, middle + other * 100.0, middle) if flip \
					else MapWalls.free_wall(WallKind.WOOD_FENCE, middle, middle + other * 100.0)
				MapWalls.join([one, two])
				var both := Geometry2D.merge_polygons(Geometry2D.offset_polygon(MapWalls.polygon(one), 0.02)[0],
					Geometry2D.offset_polygon(MapWalls.polygon(two), 0.02)[0])
				var corners := 0
				var points: Array[Vector2] = [] # (without those that fall together)
				for point in both[0]:
					if points.is_empty() or point.distance_to(points[-1]) > 0.2 and point.distance_to(points[0]) > 0.2:
						points.append(point)
				for k in points.size(): # where the outline does turn
					var a := points[k] - points[k - 1]
					var b := points[(k + 1) % points.size()] - points[k]
					corners += 1 if absf(a.angle_to(b)) > 0.05 else 0
				# (Bent sharply back the spike is cut off, which takes one corner more.)
				if absi(bend) < 135:
					_check("bend of %d, turned %d" % [bend, turn * 45], both.size() == 1 and corners == 6)
	var up := MapWalls.free_wall(WallKind.RAILING, Vector2(100, 100), Vector2(100, 200))
	var across := MapWalls.free_wall(WallKind.RAILING, Vector2(95, 105), Vector2(180, 105))
	MapWalls.join([up, across])
	_check("railings end where they cross", up["a"].is_equal_approx(Vector2(100, 105)) and across["a"].is_equal_approx(Vector2(100, 105)))

	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for n in 80:
		var kind: int = MapBlocks.KINDS[n % MapBlocks.KINDS.size()]
		var size := Vector2(rng.randf_range(16, 140), rng.randf_range(16, 140))
		var at := Vector2(rng.randf_range(0, 900), rng.randf_range(0, 900))
		var cut := minf(size.x, size.y) * rng.randf_range(0.1, 0.45)
		var rough := PackedVector2Array([at + Vector2(cut, 0), at + Vector2(size.x - cut, 0), at + Vector2(size.x, cut), at + size - Vector2(0, cut),
			at + size - Vector2(cut, 0), at + Vector2(cut, size.y), at + Vector2(0, size.y - cut), at + Vector2(0, cut)])
		var blocks := MapBlocks.fill(kind, rough)
		var cells: Dictionary = blocks["cells"]
		var area := 0.0
		for rect in MapBlocks.rects(blocks):
			area += rect.get_area()
		var outline := MapBlocks.outline(blocks)
		var around := 0.0
		for k in outline.size():
			around += outline[k - 1].cross(outline[k]) / 2.0
		_check("blocks %d in one piece" % n, is_equal_approx(area, cells.size() * 64.0) and absf(absf(around) - area) < 0.5)
		_check("blocks %d thick enough" % n, cells.keys().all(func(c: Vector2i) -> bool:
			return (cells.has(c + Vector2i.LEFT) or cells.has(c + Vector2i.RIGHT)) and (cells.has(c + Vector2i.UP) or cells.has(c + Vector2i.DOWN))))
		_check("blocks %d the same again" % n, blocks == MapBlocks.fill(kind, rough))
	print("wall_joints_test: %d checks failed" % _failed)
	quit()


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
		print("FAIL ", what)
