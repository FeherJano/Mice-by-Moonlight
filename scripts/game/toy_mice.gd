class_name ToyMice
extends Node2D
## Wind-up toy mice (Rules.Item.TOY): one runs straight on, as fast as a mouse, and leaves
## scratch marks like one, until it runs into something or its spring has run down. Then it
## falls over and stays there. A cat that hits it, running or not, breaks it to pieces.
## Every peer moves them by itself: the server only tells where one starts, how far it gets,
## and that it was broken. They lie under the fog.

enum State { RUNNING, FALLEN, BROKEN }

const SIZE := 3.5 ## Pixels: its half width.
const FRAME := 20.0

var characters: Node
var world: WorldMap
var scratches: ScratchMarks
var fog: FogOfWar
## {"from", "way", "reach" (pixels), "age", "state", "at", "mark" (seconds to the next one)}
var toys: Array[Dictionary] = []


## Server: `mouse` lets go of one, the way it looks.
func wind_up(mouse: PlayerCharacter, cells: float) -> void:
	var way := mouse.facing.normalized()
	var from := mouse.position
	SoundBoard.event_from(self, "toy", from)
	_start.rpc(from, way, _free_way(from, way, cells * Rules.CELL_SIZE))


## How far it gets on its way before something stops it.
func _free_way(from: Vector2, way: Vector2, most: float) -> float:
	var circle := CircleShape2D.new()
	circle.radius = SIZE
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, from)
	query.motion = way * most
	query.collision_mask = 1 << (WorldMap.MOVEMENT_LAYER - 1) | 1 << (WorldMap.CLIFF_LAYER - 1) | 1 << (WorldMap.STAIR_FOOT_LAYER - 1)
	var reach := most * get_world_2d().direct_space_state.cast_motion(query)[0]
	for k in ceili(reach / 8.0) + 1: # (not off an upper floor)
		var spot := from + way * minf(k * 8.0, reach)
		if not MapGenerator.is_inside(NavGrid.cell_of(spot)) or world and world.kind_at(NavGrid.cell_of(spot)) == WallKind.AIR:
			return maxf((k - 1) * 8.0, 0.0)
	return reach


@rpc("authority", "call_local", "reliable")
func _start(from: Vector2, way: Vector2, reach: float) -> void:
	toys.append({"from": from, "way": way, "reach": reach, "age": 0.0, "state": State.RUNNING, "at": from, "mark": 0.1})


@rpc("authority", "call_local", "reliable")
func _break(index: int, at: Vector2) -> void:
	toys[index]["state"] = State.BROKEN
	toys[index]["at"] = at
	queue_redraw()


## Dev test.
func clear() -> void:
	toys.clear()
	queue_redraw()


func _physics_process(delta: float) -> void:
	for toy in toys:
		if toy["state"] != State.RUNNING:
			continue
		toy["age"] += delta
		var gone := minf(toy["age"] * Rules.MOUSE_RUN_SPEED * Rules.CELL_SIZE, toy["reach"])
		toy["at"] = toy["from"] + toy["way"] * gone
		if gone >= toy["reach"]:
			toy["state"] = State.FALLEN
		elif multiplayer.is_server() and scratches:
			toy["mark"] -= delta
			if toy["mark"] <= 0.0:
				toy["mark"] += Rules.SCRATCH_INTERVAL
				scratches.mark_run(toy["at"], toy["way"])
		queue_redraw()
	if multiplayer.is_server() and characters and not toys.is_empty():
		_watch_cats()


## Server: is one of them where a cat strikes?
func _watch_cats() -> void:
	var reach := (Rules.PLAYER_RADIUS + Rules.ATTACK_REACH) * Rules.CELL_SIZE + SIZE
	for node in characters.get_children():
		var cat := node as PlayerCharacter
		if cat.role != Rules.Role.CAT or cat._attack_time < Rules.ATTACK_WINDUP:
			continue
		for i in toys.size():
			var offset: Vector2 = toys[i]["at"] - cat.position
			if toys[i]["state"] == State.BROKEN or offset.length() > reach \
					or offset.length() > 6.0 and absf(rad_to_deg(cat.facing.angle_to(offset))) > Rules.ATTACK_ARC / 2.0:
				continue
			_break.rpc(i, toys[i]["at"])
			SoundBoard.event_from(self, "toy_break", toys[i]["at"])
			Network.log_line("%s broke a toy mouse" % cat.display_name)


func _draw() -> void:
	var sheet := SpriteBank.texture("motion/toy_mouse.png")
	for toy in toys:
		if fog and not fog.sees(toy["at"]):
			continue
		var column: int = int(toy["age"] * 14.0) % 2 if toy["state"] == State.RUNNING else 1 + toy["state"]
		var place := Rect2((toy["at"] - Vector2.ONE * FRAME / 2.0).round(), Vector2.ONE * FRAME)
		draw_texture_rect_region(sheet, place, Rect2(Vector2(column, SpriteBank.character_row(toy["way"])) * FRAME, Vector2.ONE * FRAME))
