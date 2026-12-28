extends SceneTree
## Everything on the maps faces one of the 8 compass directions: every wall, every
## edge of terrain, every thing and staircase (a multiple of 45 degrees).
## Run: godot --headless --path . --script tests/eight_directions_test.gd

func _init() -> void:
	var failed := 0
	for pair in [[0, 1], [0, 2], [1, 3], [2, 1], [3, 1], [MapLayouts.TEST, 1], [MapLayouts.TUTORIAL, 1], [-1, 4], [-1, 5], [-1, 9], [-1, 24], [-1, 25], [-20, 1], [-21, 1], [-22, 1], [-23, 1], [-24, 1], [-25, 1], [-30, 1], [-31, 1], [-32, 1], [-33, 1], [-34, 1]]:
		MapGenerator.generate(pair[1], 0, pair[0])
		var odd: Array = []
		for wall: Dictionary in MapGenerator.free_walls:
			if not wall.has("outline"):
				if wall["a"].distance_to(wall["b"]) > 1.0 and _odd((wall["b"] - wall["a"]).angle()):
					odd.append([WallKind.name_of(wall["kind"]), wall["a"] / Rules.CELL_SIZE])
				continue
			var outline: PackedVector2Array = wall["outline"]
			for k in outline.size():
				var edge := outline[(k + 1) % outline.size()] - outline[k]
				if edge.length() > 1.0 and _odd(edge.angle()) and not _is_rim(wall):
					odd.append([WallKind.name_of(wall["kind"]), outline[k] / Rules.CELL_SIZE])
		for piece: Dictionary in MapGenerator.free_pieces:
			if _odd(piece["rotation"]):
				odd.append([WallKind.name_of(piece["kind"]), piece["position"] / Rules.CELL_SIZE])
		for stairs: Dictionary in MapGenerator.staircases:
			if _odd(Vector2(stairs["shape"]["dir_a"]).angle()):
				odd.append(["stairs", stairs["shape"]["cells"][0]])
		print("%s %s, seed %d: %d at an odd angle %s" % ["FAIL" if odd else "ok  ", MapGenerator.layout_name, pair[1], odd.size(), odd.slice(0, 5)])
		failed += 1 if odd else 0
	print("eight_directions_test: %d checks failed" % failed)
	quit(1 if failed else 0)


static func _odd(angle: float) -> bool:
	return absf(angle_difference(angle, snappedf(angle, PI / 4.0))) > 0.01


## A stone of the fountain's round rim: its sides touch the next ones (not seen).
static func _is_rim(wall: Dictionary) -> bool:
	return wall["kind"] == WallKind.LOW_ROCK and wall["outline"].size() == 4
