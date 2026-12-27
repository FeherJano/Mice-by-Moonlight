class_name WallHeights
extends RefCounted
## Shows how high things stand, for the eye only (nothing hides or collides by it):
## - the shadow each throws on the ground, away from the light of the sprites (which
##   comes from the top left): the higher the thing, the longer and darker it is;
## - the face of a high or medium wall: a darker band along its side in the shade, the
##   higher the wider, inside the wall (so that it is still as thick as it collides).
##   A low wall has a light rim on the lit side instead: one looks over it.

## By height (0 to 3).
const THROW: Array[Vector2] = [Vector2.ZERO, Vector2(2, 3), Vector2(7, 10), Vector2(13, 18)] ## Pixels.
const DARKNESS: Array[float] = [0.0, 0.3, 0.38, 0.46]
const FACE: Array[float] = [0.0, 0.0, 0.3, 0.5] ## Share of the wall's thickness.
const FACE_TINT := Color(0.5, 0.45, 0.55)
const RIM_TINT := Color(1.35, 1.35, 1.3)
const RIM := 2.0 ## Pixels.
## Pixels of the map to one of the shadows' picture.
const GRAIN := 2

var _picture: Image
var _by_height: Array = [[], [], [], []]


## A thing `height` high standing on `polygon` (convex, pixels) throws a shadow.
func add(polygon: PackedVector2Array, height: int) -> void:
	_by_height[height].append(polygon)


## The shadows of the whole map (`size` in pixels) as one picture, so that where two
## meet it is not darker. Nothing falls on `holes` (rectangles).
func picture(size: Vector2, holes: Array[Rect2]) -> Texture2D:
	_picture = Image.create_empty(ceili(size.x / GRAIN), ceili(size.y / GRAIN), false, Image.FORMAT_LA8)
	for height in range(1, 4): # (the darker over the lighter)
		var color := Color(0, 0, 0, DARKNESS[height])
		for polygon: PackedVector2Array in _by_height[height]:
			var swept := polygon.duplicate()
			for point in polygon:
				swept.append(point + THROW[height])
			_fill(Geometry2D.convex_hull(swept), color)
	for hole in holes:
		_picture.fill_rect(Rect2i(hole.position / GRAIN, hole.size / GRAIN), Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(_picture)


## Fills the convex `points` (map pixels) row by row.
func _fill(points: PackedVector2Array, color: Color) -> void:
	var top := INF
	var bottom := -INF
	for k in points.size():
		points[k] /= GRAIN
		top = minf(top, points[k].y)
		bottom = maxf(bottom, points[k].y)
	for y in range(maxi(roundi(top), 0), mini(roundi(bottom), _picture.get_height())):
		var middle := y + 0.5
		var left := INF
		var right := -INF
		for k in points.size() - 1: # (a hull ends with its first point)
			var p := points[k]
			var q := points[k + 1]
			if (p.y <= middle) != (q.y <= middle):
				var x := p.x + (q.x - p.x) * (middle - p.y) / (q.y - p.y)
				left = minf(left, x)
				right = maxf(right, x)
		if right > left:
			_picture.fill_rect(Rect2i(roundi(left), y, roundi(right) - roundi(left), 1), color)


## The band to draw on a wall (a MapWalls line `height` high) to show its height:
## [polygon, tint].
static func band(segment: Dictionary, height: int) -> Array:
	var normal := Vector2(-segment["dir"].y, segment["dir"].x)
	if normal.dot(THROW[3]) < 0.0:
		normal = -normal # to the shade
	var half: float = segment["thickness"] / 2.0
	var width := segment["thickness"] * FACE[height] as float
	if width == 0.0:
		normal = -normal
		width = RIM
	return [MapWalls.clip(MapWalls.polygon(segment, 0.0, true), segment["a"] + normal * (half - width), normal),
		RIM_TINT if FACE[height] == 0.0 else FACE_TINT]
