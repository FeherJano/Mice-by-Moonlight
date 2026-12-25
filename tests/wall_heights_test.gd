extends SceneTree
## The higher a wall, the longer and darker its shadow, and the wider its face; two
## shadows over each other are not darker; the face stays inside the wall (WallHeights).
## Run: godot --headless --path . --script tests/wall_heights_test.gd

var _failed := 0


func _init() -> void:
	var lengths: Array[int] = []
	var darkness: Array[float] = []
	for height in [1, 2, 3]:
		var heights := WallHeights.new()
		for twice in 2:
			heights.add(PackedVector2Array([Vector2(20, 20), Vector2(80, 20), Vector2(80, 36), Vector2(20, 36)]), height)
		var picture := heights.picture(Vector2(120, 120), [Rect2(20, 20, 20, 100)]).get_image()
		var length := 0
		for y in range(18, 60): # (down from the wall's lower edge)
			length += int(picture.get_pixel(30, y).a > 0.0)
		lengths.append(length)
		darkness.append(picture.get_pixel(30, 15).a)
		_check("height %d: as dark as one shadow" % height, absf(darkness[-1] - WallHeights.DARKNESS[height]) < 0.01)
		_check("height %d: nothing over a hole" % height, picture.get_pixel(15, 15).a == 0.0)
		_check("height %d: nothing on the lit side" % height, picture.get_pixel(30, 8).a == 0.0)
	_check("higher walls throw longer shadows %s" % [lengths], 0 < lengths[0] and lengths[0] < lengths[1] and lengths[1] < lengths[2])
	_check("and darker ones", darkness[0] < darkness[1] and darkness[1] < darkness[2])
	for turn in 8:
		var wall := MapWalls.free_wall(WallKind.BRICK, Vector2(200, 200), Vector2(200, 200) + Vector2.from_angle(turn * PI / 4.0) * 80.0)
		var whole := MapWalls.polygon(wall)
		var medium: PackedVector2Array = WallHeights.band(wall, 2)[0]
		var high: PackedVector2Array = WallHeights.band(wall, 3)[0]
		_check("turn %d: a higher wall shows more of its face" % turn, 0.0 < _area(medium) and _area(medium) < _area(high))
		_check("turn %d: the face is inside the wall" % turn, Geometry2D.clip_polygons(high,
			Geometry2D.offset_polygon(whole, 0.1)[0]).is_empty())
	print("%d checks failed" % _failed)
	quit(1 if _failed > 0 else 0)


static func _area(polygon: PackedVector2Array) -> float:
	var twice := 0.0
	for k in polygon.size():
		twice += polygon[k - 1].cross(polygon[k])
	return absf(twice) / 2.0


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAILED", what])
