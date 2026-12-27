class_name ChaseTheme
extends SuburbTheme
## The maps of the chase mode (MapLayouts.CHASE_LAYOUTS): small, a loop on every
## tile, nothing to repair, search, hide in or hang anyone on, and no basement. They are
## put together from the map scenes of the other map types. Nothing about them is
## random, so the times of different chases can be compared; only on a random chase map
## (MapLayouts.CHASE_RANDOM) the pieces come from the seed.


func build(canvas: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	canvas.rng.seed = preset.get("seed", hash(preset["name"]))
	for piece: Array in preset["pieces"]: # [tile, scene, quarter turns, mirrored]
		var inner := MapLayouts.tile_rect(piece[0]).grow(-TILE_MARGIN)
		if piece[1] == "pine_hollow/shack": # (as on the big maps)
			NeighborhoodTheme.new()._shack(canvas, inner, "W", false)
			_trees(canvas, inner, 2)
			continue
		var scene := canvas.open_scene("res://maps/%s.tscn" % piece[1], piece[2], piece[3])
		canvas.stamp_scene(scene, inner.get_center() - scene.size_cells / 2)
		_trees(canvas, inner, 2)
		_bush(canvas, inner)
	for kind: int in [WallKind.LOCKER, WallKind.CHEST, WallKind.HOOK, WallKind.GENERATOR]:
		_take_out(canvas, kind)


func filler_kind() -> int:
	return WallKind.TREE


## Takes out every `kind` the scenes brought along.
func _take_out(canvas: MapCanvas, kind: int) -> void:
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			if canvas.get_kind(cell) == kind:
				canvas.set_kind(cell, WallKind.EMPTY)
				MapGenerator.free_piece_cells.erase(cell)
	MapGenerator.free_pieces = MapGenerator.free_pieces.filter(func(piece: Dictionary) -> bool: return piece["kind"] != kind)
