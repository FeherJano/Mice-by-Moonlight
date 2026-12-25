extends Node
## Small hills (MapHill), with the ramp to each of the four sides: one gets up by the
## ramp only and can step off anywhere, what one sees from up there and from below,
## the bots' ways up and down, saving.
## Run: godot --headless --path . res://tests/hill_test.tscn

const SIZE := Vector2i(60, 50)
const MIDDLE := Vector2(30, 25) * 16.0
const FRAMES := 150

var _failed := 0
var _world: WorldMap


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for turn in 4:
		await _test(turn)
		await _test_top(turn)
	print("hill_test: %d checks failed" % _failed)
	get_tree().quit(1 if _failed else 0)


func _test(turn: int) -> void:
	var name_: String = ["south", "west", "north", "east"][turn]
	var rotation_ := turn * PI / 2.0
	var data := MapFile.empty(SIZE, "Hill")
	data["pieces"].append({"kind": WallKind.HILL, "position": MIDDLE, "rotation": rotation_, "size": MapHill.SIZE})
	# Behind the hill (away from its ramp) an inner wall, medium high, and further a brick one.
	for wall: Array in [[WallKind.INTERIOR, 11.0], [WallKind.BRICK, 17.0]]:
		data["walls"].append({"kind": wall[0], "a": _at(Vector2(-6.0, -wall[1]), rotation_), "b": _at(Vector2(6.0, -wall[1]), rotation_)})
	var grid := MapFile.build(data)
	_world = WorldMap.new()
	add_child(_world)
	_world.build(grid)
	_check("%s: one hill" % name_, _world.hills.size() == 1)
	var saved := MapFile.capture(grid)
	_check("%s: the same after saving" % name_, MapFile.build(saved) == grid and MapGenerator.free_pieces.size() == 1)
	await get_tree().physics_frame

	var mouse := _character("1", Rules.Role.MOUSE)
	# The hill is 10 x 10 cells, the ramp its last 3 rows; `local`: ramp to the south.
	for way: Array in [["from behind", Vector2(0, -8), Vector2.DOWN], ["from the left", Vector2(-8, -2), Vector2.RIGHT],
			["from the right", Vector2(8, -2), Vector2.LEFT], ["beside the ramp", Vector2(-4, 8), Vector2.UP],
			["slantwise", Vector2(-8, -8), Vector2(1, 1).normalized()], ["at the ramp's side", Vector2(-6, 4), Vector2.RIGHT]]:
		await _walk(mouse, _at(way[1], rotation_), way[2].rotated(rotation_))
		_check("%s: not up %s" % [name_, way[0]], _world.hill_at(mouse.position, true) < 0)
		_check("%s: seen on the ground %s: height %d" % [name_, way[0], mouse.height()], mouse.height() == Rules.MOUSE_HEIGHT)
	await _walk(mouse, _at(Vector2(0, 8), rotation_), Vector2.UP.rotated(rotation_), 60)
	_check("%s: up by the ramp (%s, height %d)" % [name_, (mouse.position - MIDDLE) / 16.0, mouse.height()], _world.hill_at(mouse.position) >= 0 and mouse.height() == Rules.MOUSE_HEIGHT + 1)
	for way: Array in [["behind", Vector2.UP], ["left", Vector2.LEFT], ["right", Vector2.RIGHT], ["slantwise", Vector2(1, -1).normalized()]]:
		await _walk(mouse, _at(Vector2(0, -2), rotation_), way[1].rotated(rotation_), 0)
		var paused := false
		for i in 90:
			await get_tree().physics_frame
			paused = paused or mouse.action_name == "land"
		_check("%s: stepped off %s" % [name_, way[0]], _world.hill_at(mouse.position, true) < 0 and paused)
	await _walk(mouse, _at(Vector2(-4, -2), rotation_), Vector2.DOWN.rotated(rotation_), 90)
	_check("%s: off beside the ramp" % name_, _world.hill_at(mouse.position, true) < 0)
	await _walk(mouse, _at(Vector2(0, -2), rotation_), Vector2.DOWN.rotated(rotation_), 60)
	_check("%s: down by the ramp, no stumble" % name_, _world.hill_at(mouse.position, true) < 0 and mouse.action_name == "")

	# Sight.
	var cat := _character("2", Rules.Role.CAT)
	for look: Array in [["across the hill", Vector2(0, 8), Vector2(0, -8), false], ["up at it", Vector2(-8, -2), Vector2(0, -2), true],
			["down from it", Vector2(0, -2), Vector2(-8, -2), true], ["over an inner wall from it", Vector2(0, -2), Vector2(0, -15), true],
			["past a brick wall from it", Vector2(0, -2), Vector2(0, -19), false], ["past an inner wall on the ground", Vector2(0, -8), Vector2(0, -15), false],
			["along the ramp", Vector2(0, 8), Vector2(0, 3), true]]:
		for one: Array in [[mouse, cat], [cat, mouse]]:
			one[0].position = _at(look[1], rotation_)
			one[1].position = _at(look[2], rotation_)
			one[0].facing = one[0].position.direction_to(one[1].position)
			await get_tree().physics_frame
			_check("%s: the %s sees %s: %s" % [name_, "mouse" if one[0] == mouse else "cat", look[0], look[3]],
				Sight.can_see(one[0], one[1], _world) == look[3])

	# The bots' ways.
	var nav := NavGrid.of(_world)
	for i in 300:
		if nav.mesh_ready():
			break
		await get_tree().physics_frame
	_check("%s: the mesh is ready" % name_, nav.mesh_ready())
	var behind := _at(Vector2(0, -7), rotation_)
	var top := _at(Vector2(0, -3), rotation_)
	for as_cat in [false, true]:
		var up := NavGrid.length_of(nav.path(behind, top, as_cat))
		var down := NavGrid.length_of(nav.path(top, behind, as_cat))
		_check("%s: up from behind is the long way (%.1f), down the short one (%.1f)" % [name_, up, down],
			up > 14.0 and up < 40.0 and down < 6.0)
	cat.queue_free()
	mouse.queue_free()
	_world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## Two ways up, and a rock and a generator on top: they hide what is behind them,
## and one lands from there with a stagger (half a second for the mouse, the cat hardly any).
func _test_top(turn: int) -> void:
	var name_: String = ["south", "west", "north", "east"][turn] + ", two ways"
	var rotation_ := turn * PI / 2.0
	var data := MapFile.empty(SIZE, "Hill")
	data["pieces"].append({"kind": WallKind.HILL, "position": MIDDLE, "rotation": rotation_, "size": Vector2i(12, 14), "ramps": 2})
	data["pieces"].append({"kind": WallKind.GENERATOR, "position": _at(Vector2(3, 0), rotation_), "rotation": rotation_, "size": Vector2i.ONE})
	var rock := PackedVector2Array()
	for corner in [Vector2(-4, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-4, 1)]:
		rock.append(_at(corner, rotation_))
	data["walls"].append({"kind": WallKind.ROCK, "outline": rock})
	var grid := MapFile.build(data)
	_world = WorldMap.new()
	add_child(_world)
	_world.build(grid)
	_check("%s: the same after saving" % name_, MapFile.build(MapFile.capture(grid)) == grid and MapGenerator.free_pieces.size() == 2)
	_check("%s: the generator can be used from all sides" % name_, _world.free_pieces().any(func(piece: Dictionary) -> bool:
		return piece["kind"] == WallKind.GENERATOR and MapPieces.sides(_world, piece).size() == 4))
	await get_tree().physics_frame
	var mouse := _character("1", Rules.Role.MOUSE)
	var cat := _character("2", Rules.Role.CAT)
	for side in [1, -1]:
		await _walk(mouse, _at(Vector2(0, 9 * side), rotation_), Vector2(0, -side).rotated(rotation_), 50)
		_check("%s: up ramp %d" % [name_, side], _world.hill_at(mouse.position) >= 0)
	for look: Array in [["past the rock from below", Vector2(-1, 9), Vector2(-1, -2.5), false], ["at who stands before it", Vector2(-1, 9), Vector2(-1, 2.5), true],
			["past the rock up there", Vector2(-1, 2.5), Vector2(-1, -2.5), false]]:
		cat.position = _at(look[1], rotation_)
		mouse.position = _at(look[2], rotation_)
		cat.facing = cat.position.direction_to(mouse.position)
		await get_tree().physics_frame
		_check("%s: the cat sees %s: %s" % [name_, look[0], look[3]], Sight.can_see(cat, mouse, _world) == look[3])
	for faller: Array in [[mouse, 0.5], [cat, 0.1]]:
		(cat if faller[0] == mouse else mouse).position = Vector2(48, 48)
		await _walk(faller[0], _at(Vector2(0, 2.5), rotation_), Vector2.LEFT.rotated(rotation_), 0)
		var staggered := 0
		for i in 150:
			await get_tree().physics_frame
			staggered += 1 if faller[0].action_name == "land" else 0
		_check("%s: a stagger of %.2f s (%.2f expected)" % [name_, staggered / 60.0, faller[1]], absf(staggered / 60.0 - faller[1]) < 0.06)
	cat.queue_free()
	mouse.queue_free()
	_world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


static func _at(local: Vector2, rotation_: float) -> Vector2:
	return MIDDLE + (local * Rules.CELL_SIZE).rotated(rotation_)


func _character(id: String, role: Rules.Role) -> PlayerCharacter:
	var character: PlayerCharacter = load("res://scenes/player.tscn").instantiate()
	character.name = id
	character.role = role
	character.position = Vector2(48, 48)
	add_child(character)
	character.get_node("Input").set_process(false)
	return character


func _walk(mouse: PlayerCharacter, from: Vector2, way: Vector2, frames := FRAMES) -> void:
	var input: PlayerInput = mouse.get_node("Input")
	input.run = true
	input.direction = Vector2.ZERO
	for i in 20: # (a stumble goes by)
		await get_tree().physics_frame
	mouse.position = from
	await get_tree().physics_frame
	input.direction = way
	for i in frames:
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	_failed += 0 if ok else 1
