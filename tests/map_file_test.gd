extends SceneTree
## Every map saved as data (MapFile) and built again is the same map, cell for
## cell, with the same walls, things and stairs.
## Run: godot --headless --path . --script tests/map_file_test.gd

func _init() -> void:
	var failed := 0
	for pair in [[0, 1], [0, 2], [1, 3], [2, 1], [3, 1], [-1, 4], [-1, 5], [-1, 9], [-1, 47], [MapLayouts.TEST, 1], [MapLayouts.TUTORIAL, 1], [-20, 1], [-22, 1], [-25, 1], [-30, 1], [-31, 1], [-32, 1], [-33, 1], [-34, 1]]:
		var grid := MapGenerator.generate(pair[1], 0, pair[0])
		var before := _state()
		var data := MapFile.from_text(MapFile.to_text(MapFile.capture(grid)))
		var same := not data.is_empty() and MapFile.build(data) == grid and _same(_state(), before)
		print("%s %s, seed %d" % ["ok  " if same else "FAIL", MapGenerator.layout_name, pair[1]])
		failed += 0 if same else 1
		if not same:
			var after := str(_state())
			var was := str(before)
			for i in mini(was.length(), after.length()):
				if was[i] != after[i]:
					print("     was ...%s\n     is  ...%s" % [was.substr(maxi(i - 60, 0), 140), after.substr(maxi(i - 60, 0), 140)])
					break
	# A map the editor saved before it kept more than cells.
	var cells := PackedByteArray()
	cells.resize(12)
	cells[5] = WallKind.BRICK
	var old := MapFile.from_text(JSON.stringify({"name": "Old", "width": 4, "height": 3, "grid": Marshalls.raw_to_base64(cells)}))
	var opens: bool = not old.is_empty() and old["size"] == Vector2i(4, 3) and old["grid"] == cells and old["levels"].size() == 1
	print("%s an old map file opens" % ("ok  " if opens else "FAIL"))
	failed += 0 if opens else 1
	var refused := MapFile.from_text("{}").is_empty() and MapFile.from_text("not a map").is_empty()
	print("%s what is no map is refused" % ("ok  " if refused else "FAIL"))
	failed += 0 if refused else 1
	print("map_file_test: %d checks failed" % failed)
	quit(1 if failed else 0)


## Equal, but for a hair's breadth in the positions (they are worked out anew).
static func _same(one: Variant, other: Variant) -> bool:
	if one is Vector2 and other is Vector2:
		return one.distance_to(other) < 0.01
	if one is Array and other is Array or one is PackedVector2Array and other is PackedVector2Array:
		return one.size() == other.size() and range(one.size()).all(func(i: int) -> bool: return _same(one[i], other[i]))
	if one is float and other is float:
		return absf(one - other) < 0.001
	return typeof(one) == typeof(other) and one == other


static func _state() -> Array:
	return [MapGenerator.width, MapGenerator.height, MapGenerator.levels, MapGenerator.staircases,
		MapGenerator.free_pieces.map(func(piece: Dictionary) -> Array: return [piece["kind"], piece["position"],
			piece["rotation"], piece["facing"], piece["on"], piece["size"]]),
		MapGenerator.free_walls.map(func(wall: Dictionary) -> Array: return [wall["kind"],
			wall.get("a", Vector2.ZERO), wall.get("b", Vector2.ZERO), wall.get("outline"), wall["cells"]])]
