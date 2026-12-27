extends Node
## Diagonal walls: a "\" line of cells (k, k). Checks that the wall stops a running
## mouse, that a diagonal fence gap can be vaulted (fast, after a straight run-up),
## and that sight through diagonal walls follows the height rules.
## Run: godot --headless --path . res://tests/diagonal_test.tscn

const LINE_FROM := 10
const LINE_TO := 70
const GAP := Vector2i(40, 40)

var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1. Movement and vaulting through a diagonal wooden fence with one gap.
	var world := _world(WallKind.WOOD_FENCE, true)
	var across := Vector2(1, -1).normalized() # from the lower left side to the upper right
	var mouse := _mouse(world, Vector2(24.5, 36.5))
	var input: PlayerInput = mouse.get_node("Input")
	input.direction = across
	for i in 120:
		await get_tree().physics_frame
	var cells := mouse.position / Rules.CELL_SIZE
	_check("diagonal fence stops a running mouse", cells.x - cells.y < 0.0, true)
	mouse.queue_free()

	mouse = _mouse(world, Vector2(GAP) + Vector2(0.5, 0.5) - across * 8.5)
	input = mouse.get_node("Input")
	input.direction = across
	var vaulted := false
	for i in 180:
		await get_tree().physics_frame
		var offset := mouse.position / Rules.CELL_SIZE - (Vector2(GAP) + Vector2(0.5, 0.5))
		if input.vault_presses == 0 and absf(offset.dot(across)) <= 1.2:
			input.vault_presses = 1
		if mouse.posture == Rules.Posture.VAULT:
			vaulted = true
		elif vaulted:
			break
	cells = mouse.position / Rules.CELL_SIZE
	_check("diagonal gap is vaulted", vaulted, true)
	_check("the vault was fast: " + mouse._last_vault, mouse._last_vault.begins_with("fast"), true)
	_check("landed on the other side, cell %s" % cells.floor(), cells.floor() == Vector2(GAP + Vector2i(1, -1)), true)
	world.queue_free()
	await get_tree().process_frame

	# 2. Sight across diagonal walls (viewer lower left, target upper right).
	for test_case in [
		[WallKind.BRICK, false, 6.0, false],
		[WallKind.PICKET_FENCE, true, 1.0, true],
		[WallKind.LOW_ROCK, true, 1.0, false],
		[WallKind.LOW_ROCK, true, 6.0, true],
		[WallKind.LOW_ROCK, false, 1.0, true],
		[WallKind.BUSH, false, 6.0, false],
	]:
		world = _world(test_case[0], false)
		var viewer := _mouse(world, Vector2(32.5, 48.5)) # 11 cells from the wall
		var target := _mouse(world, Vector2(GAP) + Vector2(0.5, 0.5) + across * float(test_case[2]))
		target.name = "2"
		(target.get_node("Input") as PlayerInput).crouch = test_case[1]
		for i in 3:
			await get_tree().physics_frame
		var seen := Sight.can_see(viewer, target, world.get_node("Map") as WorldMap)
		_check("%s, standing mouse vs %s mouse %.0f cells behind: %s" % [WallKind.name_of(test_case[0]),
			"crouching" if test_case[1] else "standing", test_case[2], "visible" if seen else "hidden"],
			seen, test_case[3])
		world.queue_free()
		await get_tree().process_frame

	print("%d checks failed" % _failures)
	get_tree().quit()


func _world(kind: int, with_gap: bool) -> Node2D:
	var world := Node2D.new()
	add_child(world)
	var grid := PackedByteArray()
	grid.resize(Rules.MAP_WIDTH * Rules.MAP_HEIGHT)
	for k in range(LINE_FROM, LINE_TO):
		grid[MapGenerator.index(k, k)] = kind | WallKind.DIAGONAL
	if with_gap:
		grid[MapGenerator.index(GAP.x, GAP.y)] = WallKind.FENCE_VAULT | WallKind.DIAGONAL
	var map := WorldMap.new()
	map.name = "Map"
	world.add_child(map)
	map.build(grid)
	return world


func _mouse(world: Node2D, cell: Vector2) -> PlayerCharacter:
	var mouse: PlayerCharacter = load("res://scenes/player.tscn").instantiate()
	mouse.name = "1"
	mouse.position = cell * Rules.CELL_SIZE
	world.add_child(mouse)
	var input: PlayerInput = mouse.get_node("Input")
	input.set_process(false)
	input.run = true
	return mouse


func _check(what: String, actual: bool, expected: bool) -> void:
	var ok := actual == expected
	_failures += 0 if ok else 1
	print("%-4s %s" % ["ok" if ok else "FAIL", what])
