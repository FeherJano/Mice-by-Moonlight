extends Node
## Generates maps for a few seeds, prints statistics and saves each map as a PNG,
## drawn the same way as in the game (thickness = height, colour = category).
## Run: godot --headless --path . res://tests/map_preview.tscn -- --out=C:/some/folder --seeds=1,2,3
## With --maps=4:1,-26:2 (layout:seed) these (tools/map_shots.py --plan puts them on one sheet).
## Add --all-layouts to give the n-th seed the n-th layout preset instead of a random one.

const FLOOR_COLOR := Color(0.15, 0.15, 0.18)


func _ready() -> void:
	var out := "user://map_previews"
	var seeds: Array[int] = [1, 2, 3, 4]
	var all_layouts := false
	var maps: PackedStringArray = [] # layout:seed
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--all-layouts":
			all_layouts = true
		elif arg.begins_with("--maps="):
			maps = arg.trim_prefix("--maps=").split(",")
		elif arg.begins_with("--seeds="):
			seeds.clear()
			for part in arg.trim_prefix("--seeds=").split(","):
				seeds.append(part.to_int())
	DirAccess.make_dir_recursive_absolute(out)
	for i in maps.size() if maps.size() > 0 else seeds.size():
		var map_seed := maps[i].get_slice(":", 1).to_int() if maps.size() > 0 else seeds[i]
		var started := Time.get_ticks_msec()
		var layout := i % MapLayouts.LAYOUTS.size() if all_layouts else maps[i].get_slice(":", 0).to_int() if maps.size() > 0 else -1
		var grid := MapGenerator.generate(map_seed, MapGenerator.MapType.SUBURB, layout)
		var took := Time.get_ticks_msec() - started
		var path := "%s/map_%s.png" % [out, maps[i].replace(":", "_") if maps.size() > 0 else str(map_seed)]
		_render(grid).save_png(path)
		print("seed %d: %s, %dx%d cells, %d ms, %s -> %s" % [map_seed, MapGenerator.layout_name,
			MapGenerator.width, MapGenerator.height, took, _stats(grid), path])
		for level: Dictionary in MapGenerator.levels: # (where to take pictures)
			print("  level %s: %s" % [level["name"], level["area"]])
		print("  gate cells: ", range(grid.size()).filter(func(k: int) -> bool: return WallKind.kind_of(grid[k]) == WallKind.GATE_SWITCH).map(func(k: int) -> Vector2i: return Vector2i(k % MapGenerator.width, k / MapGenerator.width)))
		print("  fog cost: %.2f ms for 360 rays of low-wall shadows" % _fog_cost(grid))
	get_tree().quit()


func _stats(grid: PackedByteArray) -> String:
	var counts := {}
	var vaults := 0
	for i in grid.size():
		var kind := WallKind.kind_of(grid[i])
		counts[kind] = counts.get(kind, 0) + 1
		if WallKind.is_diagonal(grid[i]):
			counts["diagonal"] = counts.get("diagonal", 0) + 1
		var cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
		if WallKind.is_vault(kind) and MapGenerator.vault_axis(grid, cell) != Vector2i.ZERO:
			vaults += 1
	var canvas := MapCanvas.new(0)
	canvas.grid = grid
	var labelled: Array = canvas._label_regions()
	var regions: Array[int] = labelled[1]
	if regions.size() != MapGenerator.levels.size(): # where the extra region is
		var labels: PackedInt32Array = labelled[0]
		for region in regions.size():
			var at := labels.find(region)
			var cell := Vector2i(at % MapGenerator.width, at / MapGenerator.width)
			print("  region %d: %d cells, first at %s on %s" % [region, regions[region], cell, MapGenerator.level_at(cell)["name"]])
	var parts: Array[String] = []
	for kind: Variant in counts:
		if kind is String:
			parts.append("%s cells %d" % [kind, counts[kind]])
		elif kind != WallKind.EMPTY:
			parts.append("%s %d" % [WallKind.name_of(kind), counts[kind]])
	return "walkable regions %d (levels %d), usable vaults %d, free %d%%, %s" % [regions.size(), MapGenerator.levels.size(), vaults,
		100 * counts.get(WallKind.EMPTY, 0) / grid.size(), ", ".join(parts)]


## Average time of one fog frame's low-wall queries (360 rays, 20 cells) from a few spots.
func _fog_cost(grid: PackedByteArray) -> float:
	var map := WorldMap.new()
	map.build(grid)
	var started := Time.get_ticks_usec()
	var spots := 0
	for spot: Vector2 in [Vector2(30, 30), Vector2(60, 60), Vector2(90, 50), Vector2(50, 100)]:
		var origin := spot * Rules.CELL_SIZE
		for i in 360:
			map.low_walls_between(origin, origin + Vector2.from_angle(TAU * i / 360) * 20 * Rules.CELL_SIZE, 2)
		spots += 1
	map.free()
	return (Time.get_ticks_usec() - started) / 1000.0 / spots


func _render(grid: PackedByteArray) -> Image:
	var map := WorldMap.new()
	map.grid = grid
	var size := Vector2i(MapGenerator.width + 2, MapGenerator.height + 2) * Rules.CELL_SIZE
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	image.fill(WallKind.color(WallKind.BORDER))
	var offset := Vector2i.ONE * Rules.CELL_SIZE
	image.fill_rect(Rect2i(offset, Vector2i(MapGenerator.width, MapGenerator.height) * Rules.CELL_SIZE), FLOOR_COLOR)
	for tile: Vector2i in MapGenerator.tile_shades:
		image.fill_rect(Rect2i(offset + tile * MapLayouts.TILE_SIZE * Rules.CELL_SIZE, Vector2i.ONE * MapLayouts.TILE_SIZE * Rules.CELL_SIZE),
			MapGenerator.ground_colors[MapGenerator.tile_shades[tile]])
	for surface: Dictionary in MapGenerator.surfaces:
		image.fill_rect(Rect2i(offset + surface["rect"].position * Rules.CELL_SIZE, surface["rect"].size * Rules.CELL_SIZE),
			MapGenerator.SURFACE_COLORS[surface["kind"]])
	for i in grid.size():
		if WallKind.is_indoor(grid[i]):
			var floor_cell := Vector2i(i % MapGenerator.width, i / MapGenerator.width)
			image.fill_rect(Rect2i(offset + floor_cell * Rules.CELL_SIZE, Vector2i.ONE * Rules.CELL_SIZE), WorldMap.INDOOR_FLOOR)
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var kind := map.kind_at(cell)
			if kind == WallKind.EMPTY or kind == WallKind.AIR:
				continue
			for box: Array in map.cell_boxes(cell):
				if box[1] == Vector2.RIGHT:
					var rect := Rect2(box[0] - box[2], box[2] * 2.0)
					image.fill_rect(Rect2i(Vector2i(rect.position) + offset, Vector2i(rect.size)), WallKind.color(kind))
				else:
					_fill_box(image, box, Vector2(offset), WallKind.color(kind))
	map.free()
	return image


## Paints a turned box pixel by pixel (Image has no polygon fill).
func _fill_box(image: Image, box: Array, offset: Vector2, color: Color) -> void:
	var polygon := WorldMap.box_polygon(box)
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	var axis: Vector2 = box[1]
	var normal := Vector2(-axis.y, axis.x)
	var half: Vector2 = box[2]
	for y in range(floori(bounds.position.y), ceili(bounds.end.y)):
		for x in range(floori(bounds.position.x), ceili(bounds.end.x)):
			var local: Vector2 = Vector2(x + 0.5, y + 0.5) - box[0]
			if absf(local.dot(axis)) <= half.x and absf(local.dot(normal)) <= half.y:
				var pixel := Vector2i(Vector2(x, y) + offset)
				if pixel.x >= 0 and pixel.y >= 0 and pixel.x < image.get_width() and pixel.y < image.get_height():
					image.set_pixelv(pixel, color)
