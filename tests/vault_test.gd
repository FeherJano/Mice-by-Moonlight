extends Node
## Scripted approaches to a window in a brick wall: which vault speed each gets.
## Run: godot --headless --path . res://tests/vault_test.tscn

const WALL_ROW := 45
const WINDOW := Vector2i(20, WALL_ROW)
const TIMEOUT := 4.0

# name, role, run held, start position (cells), direction, turn down when pressing,
# extra seconds to wait between reaching the window and pressing Space, the vault it gets
var _cases := [
	["run straight, 8.8 cell run-up", Rules.Role.MOUSE, true, Vector2(20.5, 35.5), Vector2.DOWN, false, 0.0, "fast"],
	["run straight, 4 cell run-up", Rules.Role.MOUSE, true, Vector2(20.5, 40.3), Vector2.DOWN, false, 0.0, "fast"],
	["run straight, 2 cell run-up", Rules.Role.MOUSE, true, Vector2(20.5, 42.3), Vector2.DOWN, false, 0.0, "medium"],
	["run straight, press 0.2 s late", Rules.Role.MOUSE, true, Vector2(20.5, 40.3), Vector2.DOWN, false, 0.2, "fast"],
	["aslant, then 4 cells straight", Rules.Role.MOUSE, true, Vector2(17.5, 37.3), Vector2(1, 1).normalized(), false, 0.0, "fast"],
	["walk straight at it", Rules.Role.MOUSE, false, Vector2(20.5, 38.5), Vector2.DOWN, false, 0.0, "slow"],
	["run diagonally at it", Rules.Role.MOUSE, true, Vector2(15.5, 39.3), Vector2(1, 1).normalized(), false, 0.0, "medium"],
	["run along the wall, turn at it", Rules.Role.MOUSE, true, Vector2(12.5, 44.55), Vector2.RIGHT, true, 0.0, "medium"],
	["run at it, press 0.5 s late", Rules.Role.MOUSE, true, Vector2(20.5, 38.5), Vector2.DOWN, false, 0.5, "medium"],
	["run askew along the wall to it", Rules.Role.MOUSE, true, Vector2(16.5, 43.0), Vector2(1, 1).normalized(), false, 0.0, "medium"],
	["the same, steeply", Rules.Role.MOUSE, true, Vector2(19.3, 43.0), Vector2(1, 3).normalized(), false, 0.0, "medium"],
	["stand at it, run key held", Rules.Role.MOUSE, true, Vector2(20.5, 44.5), Vector2.ZERO, false, 0.0, "medium"],
	["stand at it", Rules.Role.MOUSE, false, Vector2(20.5, 44.5), Vector2.ZERO, false, 0.0, "slow"],
	["cat runs straight at it", Rules.Role.CAT, false, Vector2(20.5, 38.5), Vector2.DOWN, false, 0.0, "cat"],
]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var grid := PackedByteArray()
	grid.resize(Rules.MAP_WIDTH * Rules.MAP_HEIGHT)
	for x in Rules.MAP_WIDTH:
		grid[MapGenerator.index(x, WALL_ROW)] = WallKind.BRICK
	grid[MapGenerator.index(WINDOW.x, WINDOW.y)] = WallKind.WINDOW
	var map := WorldMap.new()
	add_child(map)
	map.build(grid)
	print("window at %s, crossed along %s" % [WINDOW, map.vault_axis(WINDOW)])
	var window_center := Vector2(WINDOW) + Vector2(0.5, 0.5)

	var failures := 0
	for test_case in _cases:
		var player: PlayerCharacter = load("res://scenes/player.tscn").instantiate()
		player.name = "1"
		player.role = test_case[1]
		player.position = test_case[3] * Rules.CELL_SIZE
		add_child(player)
		var input: PlayerInput = player.get_node("Input")
		input.set_process(false)
		input.run = test_case[2]
		input.direction = test_case[4]

		var time := 0.0
		var near_at := -1.0
		var vault_frames := 0
		var vaulted := false
		while time < TIMEOUT:
			await get_tree().physics_frame
			time += 1.0 / Engine.physics_ticks_per_second
			var cells := player.position / Rules.CELL_SIZE
			if player.posture == Rules.Posture.VAULT:
				vault_frames += 1
				vaulted = true
				continue
			if vaulted:
				break
			if test_case[0].begins_with("aslant") and cells.x >= window_center.x - 0.05:
				input.direction = Vector2.DOWN
			var near := absf(cells.x - window_center.x) <= 0.25 and window_center.y - cells.y <= 1.2
			if near and near_at < 0.0:
				near_at = time
			if near_at >= 0.0 and time >= near_at + test_case[6] and input.vault_presses == 0:
				input.vault_presses = 1
				if test_case[5]:
					input.direction = Vector2.DOWN
		print("%-30s -> %s\n%-30s    %.2f s in the air, landed in cell %s, momentum after %.1f cells/s" % [
			test_case[0], player._last_vault if vaulted else "NO VAULT", "",
			vault_frames / float(Engine.physics_ticks_per_second),
			(player.position / Rules.CELL_SIZE).floor(), player._momentum.length()])
		if not vaulted or not player._last_vault.begins_with(test_case[7]):
			failures += 1
			print("FAIL that should be a %s vault" % test_case[7])
		player.queue_free()
		await get_tree().process_frame
	print("%d checks failed" % failures)
	get_tree().quit()
