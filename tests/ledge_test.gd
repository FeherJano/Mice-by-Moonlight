extends Node
## A character running along a wall is not stopped by what sticks out of it a few
## pixels (a pallet's edge, a window sill), nor by the edge of a corner it just touches;
## something bigger still stops it (Rules.LEDGE, PlayerCharacter._round_ledge()).
## Run: godot --headless --fixed-fps 60 --path . res://tests/ledge_test.tscn

const FRAMES := 60
const WALL_Y := 400.0 ## The top of the wall, pixels.
var _failed := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for turn in 4: # the wall below, on the left, above, on the right
		for degrees: float in [0.0, 22.5, 45.0]:
			var flat := await _distance(0.0, 16.0, degrees, turn)
			for high: float in [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]:
				for wide: float in [6.0, 40.0]:
					var gone := await _distance(high, wide, degrees, turn)
					_check("side %d, %.1f degrees into the wall, %.0f x %.0f px on it: %.0f%% of the way" % [turn, degrees,
						wide, high, gone / flat * 100.0], gone > flat * 0.85)
			var stopped := await _distance(16.0, 40.0, degrees, turn)
			_check("side %d, %.1f degrees: a whole cell still stops it" % [turn, degrees], stopped < 60.0)
	print("%d checks failed" % _failed)
	get_tree().quit(1 if _failed > 0 else 0)


## How far (pixels) a mouse gets in a second along a wall with a ledge `high` x `wide`.
func _distance(high: float, wide: float, degrees: float, turn: int) -> float:
	var world := Node2D.new()
	add_child(world)
	var angle := turn * PI / 2.0
	_block(world, Rect2(0, WALL_Y, 1200, 16), angle)
	if high > 0.0:
		_block(world, Rect2(460, WALL_Y - high, wide, high + 8.0), angle)
	var player: PlayerCharacter = load("res://scenes/player.tscn").instantiate()
	player.name = "1"
	var start := Vector2(400, WALL_Y - Rules.PLAYER_RADIUS * Rules.CELL_SIZE - 0.2).rotated(angle)
	player.position = start
	world.add_child(player)
	var input: PlayerInput = player.get_node("Input")
	input.set_process(false)
	input.direction = Vector2.from_angle(deg_to_rad(degrees) + angle)
	input.run = true
	for i in FRAMES:
		await get_tree().physics_frame
	var gone := (player.position - start).rotated(-angle).x
	world.free()
	return gone


func _block(world: Node2D, rect: Rect2, angle: float) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = rect.size
	shape.position = rect.get_center()
	body.add_child(shape)
	body.rotation = angle
	world.add_child(body)


func _check(what: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["OK" if ok else "FAIL", what])
