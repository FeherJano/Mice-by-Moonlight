extends Node
## Measures how fast a running mouse moves along a wall for different input directions,
## to tune Rules.WALL_FRICTION. Prints one line per case and quits.
## Run: godot --headless --path . res://tests/wall_speed_test.tscn

const FRAMES := 60
const WALL_ROW := 45

# Name, input direction, wall below the mouse or open floor.
var _cases := [
	["free, straight", Vector2.RIGHT, false],
	["free, diagonal", Vector2(1, 1).normalized(), false],
	["along wall, straight", Vector2.RIGHT, true],
	["along wall, 22.5 deg into it", Vector2.from_angle(deg_to_rad(22.5)), true],
	["along wall, diagonal into it", Vector2(1, 1).normalized(), true],
	["along wall, diagonal away", Vector2(1, -1).normalized(), true],
]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var full := Rules.MOUSE_RUN_SPEED * Rules.CELL_SIZE
	print("WALL_FRICTION = %s" % Rules.WALL_FRICTION)
	for test_case in _cases:
		var world := Node2D.new()
		add_child(world)
		if test_case[2]:
			# A row of wall tiles, so the seams between tiles are part of the test.
			var grid := PackedByteArray()
			grid.resize(Rules.MAP_WIDTH * Rules.MAP_HEIGHT)
			for x in Rules.MAP_WIDTH:
				grid[MapGenerator.index(x, WALL_ROW)] = WallKind.BRICK
			var map := WorldMap.new()
			world.add_child(map)
			map.build(grid)
		var player: PlayerCharacter = load("res://scenes/player.tscn").instantiate()
		player.name = "1"
		player.position = Vector2(10 * Rules.CELL_SIZE,
			WALL_ROW * Rules.CELL_SIZE - Rules.PLAYER_RADIUS * Rules.CELL_SIZE - 0.5)
		world.add_child(player)
		var input: PlayerInput = player.get_node("Input")
		input.set_process(false)
		input.direction = test_case[1]
		input.run = true
		for i in 10:
			await get_tree().physics_frame
		var start := player.position
		for i in FRAMES:
			await get_tree().physics_frame
		var speed := (player.position - start) / (FRAMES / float(Engine.physics_ticks_per_second)) / full
		print("%-30s along: %5.1f%%  total: %5.1f%%  y: %.2f" % [test_case[0],
			100.0 * speed.x, 100.0 * speed.length(), player.position.y])
		world.queue_free()
		await get_tree().process_frame
	get_tree().quit()
