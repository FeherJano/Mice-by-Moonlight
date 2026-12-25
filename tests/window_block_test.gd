extends Node
## Loud noise alerts and the window blocker with a local cat (peer 1) and a mouse
## (peer 2) at a window in a brick wall. The test plays the cat's eyes: it keeps
## the mouse in a chase while `_chasing` is on. Prints ok/FAIL per step.
## Run: godot --headless --path . res://tests/window_block_test.tscn

const WALL_ROW := 45
const WINDOW := Vector2i(20, WALL_ROW)

var _chasing := true
var _failures := 0
var _mouse: PlayerCharacter
var _input: PlayerInput


func _ready() -> void:
	_run.call_deferred()


func _physics_process(_delta: float) -> void:
	if _chasing and _mouse:
		_mouse.refresh_chase()


func _run() -> void:
	var grid := PackedByteArray()
	grid.resize(Rules.MAP_WIDTH * Rules.MAP_HEIGHT)
	for x in Rules.MAP_WIDTH:
		grid[MapGenerator.index(x, WALL_ROW)] = WallKind.BRICK
	grid[MapGenerator.index(WINDOW.x, WINDOW.y)] = WallKind.WINDOW
	var map := WorldMap.new()
	add_child(map)
	map.build(grid)
	var characters := Node2D.new()
	add_child(characters)
	var markers := WorldMarkers.new()
	markers.characters = characters
	add_child(markers)

	var cat: PlayerCharacter = load("res://scenes/player.tscn").instantiate()
	cat.name = "1"
	cat.role = Rules.Role.CAT
	cat.position = Vector2(70.5, 10.5) * Rules.CELL_SIZE # far away, so it never hits
	characters.add_child(cat)
	_mouse = load("res://scenes/player.tscn").instantiate()
	_mouse.name = "2"
	_mouse.position = Vector2(20.5, 35.5) * Rules.CELL_SIZE
	characters.add_child(_mouse)
	_mouse.loud_noise.connect(markers.report_loud_noise)
	_input = _mouse.get_node("Input")
	_input.run = true

	# 1. A long straight run at the window: fast vault, loud.
	_input.direction = Vector2.DOWN
	while (Vector2(WINDOW) + Vector2(0.5, 0.5)).y - _mouse.position.y / Rules.CELL_SIZE > 1.2:
		await get_tree().physics_frame
	_input.direction = Vector2.ZERO
	_check("rushed vault 1 (in chase)", await _vault(), true)
	_check("the cat is shown a loud noise", markers.noise_count() == 1, true)

	# 2. Vaults back and forth without running: quiet; the third vault in this chase blocks.
	_input.run = false
	_check("standing vault 2 (in chase)", await _vault(), true)
	_check("no new noise for a slow vault", markers.noise_count() == 1, true)
	_check("vault 3 (in chase) still happens", await _vault(), true)
	_check("window is blocked for the mouse", _mouse.blocked_windows.has(MapGenerator.index(WINDOW.x, WINDOW.y)), true)
	_check("vault 4 is refused", await _vault(), false)

	# 3. After WINDOW_BLOCK_TIME it opens; one vault soon after blocks it again.
	_mouse._clock += Rules.WINDOW_BLOCK_TIME
	await get_tree().physics_frame
	_check("window opens again", _mouse.blocked_windows.is_empty(), true)
	_check("vault right after it opened", await _vault(), true)
	_check("that single vault blocked it again", _mouse.blocked_windows.size() == 1, true)

	# 4. Outside a chase vaults are not counted.
	_chasing = false
	_mouse._chase_left = 0.01
	_mouse._clock += Rules.WINDOW_BLOCK_TIME + Rules.WINDOW_REBLOCK_TIME
	await get_tree().physics_frame
	_check("chase over", _mouse.in_chase, false)
	for i in 4:
		_check("vault %d outside a chase" % (i + 1), await _vault(), true)
	_check("window still open", _mouse.blocked_windows.is_empty(), true)

	print("%d checks failed" % _failures)
	get_tree().quit()


## Presses Space and waits; true if a vault happened (and finished).
func _vault() -> bool:
	_input.vault_presses += 1
	for frame in 30:
		await get_tree().physics_frame
		if _mouse.posture == Rules.Posture.VAULT:
			while _mouse.posture == Rules.Posture.VAULT:
				await get_tree().physics_frame
			return true
	return false


func _check(what: String, actual: bool, expected: bool) -> void:
	var ok := actual == expected
	_failures += 0 if ok else 1
	print("%-4s %s" % ["ok" if ok else "FAIL", what])
