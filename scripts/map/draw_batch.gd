class_name DrawBatch
extends RefCounted
## Many polygons drawn as few: those with the same texture go to the graphics card
## as one array of triangles. Drawn one by one (draw_polygon()) each costs a draw
## call every frame, and a map has thousands.

var _parts := {} # texture (null: plain colour) -> [points, uvs, colours], three points a triangle


## A polygon cut into triangles, for add_part(): [texture, points, uvs, colours].
static func part(polygon: PackedVector2Array, uvs: PackedVector2Array, texture: Texture2D, color: Color) -> Array:
	var points := PackedVector2Array()
	var at := PackedVector2Array()
	for corner in Geometry2D.triangulate_polygon(polygon):
		points.append(polygon[corner])
		if texture:
			at.append(uvs[corner])
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(color)
	return [texture, points, at, colors]


func add(polygon: PackedVector2Array, uvs: PackedVector2Array, texture: Texture2D, color: Color) -> void:
	add_part(part(polygon, uvs, texture, color))


func add_part(made: Array) -> void:
	if not _parts.has(made[0]):
		_parts[made[0]] = [PackedVector2Array(), PackedVector2Array(), PackedColorArray()]
	var into: Array = _parts[made[0]]
	into[0].append_array(made[1])
	into[1].append_array(made[2])
	into[2].append_array(made[3])


## Draws everything on `canvas`, in its _draw().
func draw(canvas: CanvasItem) -> void:
	for texture: Texture2D in _parts:
		var made: Array = _parts[texture]
		if not made[0].is_empty():
			RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), PackedInt32Array(), made[0], made[2], made[1],
				PackedInt32Array(), PackedFloat32Array(), texture.get_rid() if texture else RID())
