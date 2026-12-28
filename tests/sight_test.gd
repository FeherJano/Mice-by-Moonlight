extends Node
## Puts a wall of each kind between two characters and prints whether the viewer
## sees the other one: standing or crouching, far from the wall or pressed against
## it, and a 3 high cat. Checks the height rules of FogOfWar and Rules.hidden_zone().
## The wall is the row of cells at y = 45; positions are in cells.
## Run: godot --headless --path . res://tests/sight_test.tscn

const WALL_ROW := 45
const FAR_FRONT := 40.5
const AT_FRONT := 44.75 # viewer pressed against the near side of the wall
const AT_BACK := 46.2 # target pressed against the far side of the wall
const FAR_BACK := 50.5

# wall kind, viewer role, viewer height, viewer crouches, viewer y, target crouches, target y,
# expected visible
var _cases := [
	[WallKind.EMPTY, Rules.Role.MOUSE, 2, false, FAR_FRONT, false, FAR_BACK, true],
	[WallKind.LOW_ROCK, Rules.Role.CAT, 2, false, FAR_FRONT, false, AT_BACK, true],
	[WallKind.LOW_ROCK, Rules.Role.CAT, 2, false, FAR_FRONT, true, FAR_BACK, true],
	# Close behind bushes and hedges scraps show (SoftWalls), further back nothing.
	[WallKind.BUSH, Rules.Role.CAT, 2, false, FAR_FRONT, false, AT_BACK, true],
	[WallKind.BUSH, Rules.Role.CAT, 2, false, FAR_FRONT, false, FAR_BACK, false],
	[WallKind.THICKET, Rules.Role.CAT, 2, false, FAR_FRONT, false, AT_BACK, true],
	[WallKind.THICKET, Rules.Role.CAT, 2, false, FAR_FRONT, false, FAR_BACK, false],
	[WallKind.BUSH, Rules.Role.MOUSE, 2, true, FAR_FRONT, false, AT_BACK, true],
	[WallKind.BUSH, Rules.Role.MOUSE, 2, true, FAR_FRONT, false, FAR_BACK, false],
	[WallKind.LOW_ROCK, Rules.Role.CAT, 2, false, FAR_FRONT, true, AT_BACK, false],
	[WallKind.LOW_ROCK, Rules.Role.CAT, 2, false, AT_FRONT, true, AT_BACK, true],
	[WallKind.HEDGE, Rules.Role.CAT, 2, false, AT_FRONT, false, AT_BACK, true],
	[WallKind.HEDGE, Rules.Role.CAT, 3, false, FAR_FRONT, false, AT_BACK, false],
	[WallKind.HEDGE, Rules.Role.CAT, 3, false, AT_FRONT, false, AT_BACK, true],
	[WallKind.HEDGE, Rules.Role.CAT, 3, false, FAR_FRONT, false, FAR_BACK, true],
	[WallKind.HEDGE, Rules.Role.CAT, 3, false, FAR_FRONT, true, FAR_BACK, false],
	[WallKind.WOOD_FENCE, Rules.Role.MOUSE, 2, false, FAR_FRONT, false, FAR_BACK, false],
	[WallKind.PICKET_FENCE, Rules.Role.CAT, 2, false, FAR_FRONT, true, AT_BACK, true],
	[WallKind.GLASS, Rules.Role.CAT, 2, false, FAR_FRONT, true, AT_BACK, true],
	# A vault is a wall one high: one ducks behind it, and is seen standing.
	[WallKind.WINDOW, Rules.Role.CAT, 2, false, FAR_FRONT, true, AT_BACK, false],
	[WallKind.WINDOW, Rules.Role.CAT, 2, false, FAR_FRONT, false, AT_BACK, true],
	[WallKind.WINDOW, Rules.Role.CAT, 2, false, FAR_FRONT, true, FAR_BACK, true],
	[WallKind.FENCE_VAULT, Rules.Role.CAT, 2, false, FAR_FRONT, true, AT_BACK, false],
	[WallKind.FENCE_VAULT, Rules.Role.CAT, 2, false, FAR_FRONT, false, AT_BACK, true],
	[WallKind.FENCE_VAULT, Rules.Role.CAT, 2, false, FAR_FRONT, true, FAR_BACK, true],
	[WallKind.WINDOW, Rules.Role.MOUSE, 2, true, FAR_FRONT, false, FAR_BACK, false],
	[WallKind.BRICK, Rules.Role.CAT, 3, false, AT_FRONT, false, AT_BACK, false],
]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures := 0
	for test_case in _cases:
		var world := Node2D.new()
		add_child(world)
		var grid := PackedByteArray()
		grid.resize(Rules.MAP_WIDTH * Rules.MAP_HEIGHT)
		for x in Rules.MAP_WIDTH:
			var vault := WallKind.is_vault(test_case[0]) # (two cells wide, in a wall)
			grid[MapGenerator.index(x, WALL_ROW)] = WallKind.BRICK if vault and x not in [20, 21] else test_case[0]
		var map := WorldMap.new()
		world.add_child(map)
		map.build(grid)
		var characters := Node2D.new()
		world.add_child(characters)
		var viewer := _character(characters, "1", test_case[1], test_case[3], test_case[4])
		viewer.cat_height = test_case[2]
		var target := _character(characters, "2", Rules.Role.MOUSE, test_case[5], test_case[6])
		var fog := FogOfWar.new()
		fog.characters = characters
		world.add_child(fog)
		for i in 3:
			await get_tree().physics_frame
			await get_tree().process_frame # (the fog looks once a frame, after the physics step)
		var ok: bool = target.visible == test_case[7]
		failures += 0 if ok else 1
		print("%-4s %-12s %s %-9s h%d at %-5s vs mouse %-9s h%d at %-5s: %s" % [
			"ok" if ok else "FAIL", WallKind.name_of(test_case[0]), Rules.role_name(test_case[1]),
			"crouching" if test_case[3] else "standing", viewer.height(), _where(test_case[4]),
			"crouching" if test_case[5] else "standing", target.height(), _where(test_case[6]),
			"visible" if target.visible else "hidden"])
		world.queue_free()
		await get_tree().process_frame
	print("%d of %d cases failed" % [failures, _cases.size()])
	get_tree().quit()


func _where(y: float) -> String:
	return {FAR_FRONT: "far", AT_FRONT: "wall", AT_BACK: "wall", FAR_BACK: "far"}[y]


func _character(parent: Node, id: String, role: Rules.Role, crouch: bool, y: float) -> PlayerCharacter:
	var character: PlayerCharacter = load("res://scenes/player.tscn").instantiate()
	character.name = id
	character.role = role
	character.position = Vector2(20.5, y) * Rules.CELL_SIZE
	character.facing = Vector2.DOWN
	parent.add_child(character)
	var input: PlayerInput = character.get_node("Input")
	input.set_process(false)
	input.crouch = crouch
	return character
