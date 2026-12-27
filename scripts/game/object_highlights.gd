class_name ObjectHighlights
extends Node2D
## The interactive objects where they are not seen, with their own sprites (no
## outlines or symbols: the sprites themselves show what a thing is and which side
## it is used from).
##
## For the cat they are part of the map, so they show faintly through the fog
## (generators, hooks, lockers, standing pallets, unopened chests). Mice see them
## only where their character looks, except for short reveals (like auras in Dead
## by Daylight): the generators when the match starts, glowing in their colour,
## and the exit gates when they get powered; after that they have to remember.
## A regressing generator one sees throws small sparks, and the pistons of one that is
## begun pump: more of them and faster the further along it is.
## Drawn above the fog, below the characters. Stairs keep their step lines and the
## arrow saying where they go.

const GENERATOR_COLOR := Color(1.0, 0.85, 0.25)
const DONE_COLOR := Color(0.4, 0.95, 0.5)
const GATE_COLOR := Color(0.4, 0.95, 0.5)
const STAIRS_COLOR := Color(0.85, 0.85, 0.95)
const UNSEEN_ALPHA := 0.35
const SPARK_EVERY := 0.65 ## Seconds between a source's bursts, and how long one lasts.
const SPARK_TIME := 0.45
const PISTONS: Array[float] = [-6.0, -1.5, 3.0, 7.5] ## Across the generator, from its middle (pixels).
const PISTON_SPEED := Vector2(0.8, 5.0) ## Strokes a second, just begun and nearly done.
const PISTON_STROKE := Vector2(3.0, 8.0) ## How far one goes, in pixels.

var objects: MatchObjects
var fog: FogOfWar
var characters: Node

var _time := 0.0
var _strokes := {} # generator index -> strokes its pistons have made


func _process(delta: float) -> void:
	_time += delta
	if objects:
		for i in objects.generators.size():
			var progress: float = objects.generators[i]["progress"]
			if progress > 0.0:
				_strokes[i] = fposmod(_strokes.get(i, 0.0) + delta * lerpf(PISTON_SPEED.x, PISTON_SPEED.y, progress), 1.0)
	queue_redraw()


func _draw() -> void:
	if objects == null or objects.world == null:
		return
	var world := objects.world
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	var mouse := me != null and me.role == Rules.Role.MOUSE
	var reveal_all := DevSettings.active() and DevSettings.reveal_objects
	# How a thing nobody sees is shown: faint for the cat, not at all for mice.
	var unseen := Color(1, 1, 1, 1.0 if reveal_all else (0.0 if mouse else UNSEEN_ALPHA))
	var cell := float(Rules.CELL_SIZE)
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	view = view.grow(cell * 4.0)
	var pulse := 0.8 + 0.2 * sin(_time * 4.0)
	var generators_revealed := objects.generators_revealed() and mouse

	for i in objects.generators.size():
		var generator: Dictionary = objects.generators[i]
		if generator["progress"] > 0.0 and view.has_point(generator["center"]) and _seen(generator["center"]):
			draw_pistons(self, generator, i)
		if generator["regressing"] and view.has_point(generator["center"]) and _seen(generator["center"]):
			_draw_sparks(generator, i)
		var rect := Rect2(Vector2(generator["rect"].position) * cell, Vector2(generator["rect"].size) * cell)
		if not view.intersects(rect) or _seen(generator["center"]):
			continue
		if generators_revealed and not reveal_all: # an aura: the generator glowing in its colour
			var color: Color = DONE_COLOR if generator["done"] else GENERATOR_COLOR
			world.draw_object_at(self, generator["cell"], Color(color.r * 1.6, color.g * 1.6, color.b * 1.6, pulse))
		else:
			_ghost(world, generator["cell"], unseen)

	var hook_cells := {}
	for hook: Dictionary in objects.hooks:
		hook_cells[hook["cell"]] = true
	for hook_cell: Vector2i in hook_cells:
		_ghost_cell(world, hook_cell, view, unseen)
	for locker: Dictionary in objects.lockers:
		_ghost_cell(world, locker["cell"], view, unseen)
	for chest: Dictionary in objects.chests:
		if not chest["opened"]:
			_ghost_cell(world, chest["cell"], view, unseen)

	for pallet: Dictionary in objects.pallets:
		if pallet["state"] != MatchObjects.PalletState.UP or unseen.a <= 0.0:
			continue
		var center := MatchObjects.pallet_center(pallet)
		if view.has_point(center) and not _seen(center):
			MatchObjects.draw_pallet(self, pallet, unseen)

	# Stairs: part of the building, faintly visible outside the view too.
	for stairs: Dictionary in MapGenerator.staircases:
		for on_b in [false, true]:
			_draw_stairs(stairs, on_b, view, cell)

	# Powered exit gates: their whole length glows for a while (no outline).
	if objects.gates_revealed() and mouse:
		for gate: Dictionary in objects.gates:
			for gate_cell: Vector2i in gate["cells"]:
				draw_rect(Rect2(Vector2(gate_cell) * cell, Vector2.ONE * cell), Color(GATE_COLOR, pulse * 0.45))


## How many pistons pump at `progress` (0..1): one as soon as it is begun, all for
## the last quarter.
static func pistons_pumping(progress: float) -> int:
	return clampi(1 + int(progress * PISTONS.size()), 1, PISTONS.size()) if progress > 0.0 else 0


## The piston heads of generator `index` in their slots (drawn in the sprite), the
## pumping ones moving, on `canvas`, `off` pixels off their place.
func draw_pistons(canvas: CanvasItem, generator: Dictionary, index: int, off := Vector2.ZERO) -> void:
	var piece: Dictionary = generator["piece"]
	var stroke: float = _strokes.get(index, 0.0)
	canvas.draw_set_transform(piece["position"] + off, piece["rotation"] if not MapPieces.is_square(piece["rotation"]) \
		else SpriteBank.object_frame(piece["facing"]) * PI / 2.0) # (the frames: the front down, left, up, right)
	var pumping := pistons_pumping(generator["progress"])
	var reach := lerpf(PISTON_STROKE.x, PISTON_STROKE.y, generator["progress"])
	for k in pumping:
		var y := roundf(-8.0 + reach * (0.5 - 0.5 * cos((stroke + k * 0.25) * TAU)))
		var x := PISTONS[k]
		canvas.draw_rect(Rect2(x - 0.5, -9, 1, y + 9.0), Color(0.62, 0.64, 0.66)) # the rod
		canvas.draw_rect(Rect2(x - 1.5, y, 3, 4), Color(0.82, 0.84, 0.86))
		canvas.draw_rect(Rect2(x - 1.5, y + 3, 3, 1), Color(0.45, 0.47, 0.5))
	canvas.draw_set_transform(Vector2.ZERO)


## Small bursts of sparks, square pixels flying off generator `index`: two sources, each
## with a burst every SPARK_EVERY seconds from a new spot of its body.
func _draw_sparks(generator: Dictionary, index: int) -> void:
	for source in 2:
		var clock := _time / SPARK_EVERY + source * 0.45 + index * 0.37
		var age := fposmod(clock, 1.0) * SPARK_EVERY
		if age > SPARK_TIME:
			continue
		var random := RandomNumberGenerator.new()
		random.seed = hash([index, source, floori(clock)])
		var from: Vector2 = generator["center"] + Vector2(random.randf_range(-9, 9), random.randf_range(-9, 9))
		if age < 0.07:
			draw_rect(Rect2((from - Vector2(2, 2)).round(), Vector2(4, 4)), Color(1.0, 1.0, 0.9))
		for k in random.randi_range(6, 9):
			var way := Vector2.from_angle(random.randf() * TAU) * random.randf_range(18.0, 46.0)
			var life := random.randf_range(0.5, 1.0) * SPARK_TIME
			if age > life:
				continue
			var at := from + way * age + Vector2(0, 60.0 * age * age) # (they slow down and drop a little)
			draw_rect(Rect2(at.round(), Vector2.ONE * (2.0 if age < life * 0.7 else 1.0)),
				Color(1.0, 1.0, 0.75).lerp(Color(1.0, 0.55, 0.1), age / life))


func _seen(point: Vector2) -> bool:
	return fog == null or fog.sees(point)


## The object at `at` drawn with `modulate`, if it shows at all.
func _ghost(world: WorldMap, at: Vector2i, modulate: Color) -> void:
	if modulate.a > 0.0:
		world.draw_object_at(self, at, modulate)


## The one-cell object at `at`, where it is in view but not seen.
func _ghost_cell(world: WorldMap, at: Vector2i, view: Rect2, modulate: Color) -> void:
	var center := (Vector2(at) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	if modulate.a > 0.0 and view.has_point(center) and not _seen(center):
		world.draw_object_at(self, at, modulate)


func _draw_stairs(stairs: Dictionary, on_b: bool, view: Rect2, cell: float) -> void:
	var shape: Dictionary = stairs["shape"]
	var offset := Vector2(stairs["offset"] if on_b else Vector2i.ZERO) * cell
	var bounds := MapCanvas._bounds(shape["cells"])
	var area := Rect2(Vector2(bounds.position) * cell + offset, Vector2(bounds.size) * cell)
	if not view.intersects(area):
		return
	var color := Color(STAIRS_COLOR, 1.0 if _seen(area.get_center()) else UNSEEN_ALPHA)
	for half in ["box_a", "box_b"]:
		var here: bool = (half == "box_b") == on_b # this half is on this level
		var box: Array = stairs[half]
		var along: Vector2 = box[1]
		var across: Vector2 = along.orthogonal() * box[2].y
		var shade := Color(color, color.a * (0.28 if here else 0.12))
		for k in roundi(box[2].x * 2.0 / cell):
			var edge: Vector2 = box[0] + offset + along * ((k + 0.75) * cell - box[2].x)
			draw_line(edge - across, edge + across, shade, 1.0)
	# The way in on this level, and where it goes.
	var mouth: Vector2 = stairs["mouth_b" if on_b else "mouth_a"] + offset
	var inward := Vector2(-shape["dir_b"] if on_b else shape["dir_a"])
	var up: bool = stairs["up"] != on_b
	var tip := mouth + inward * cell * 0.9
	var side := Vector2(-inward.y, inward.x) * cell * 0.45
	draw_colored_polygon(PackedVector2Array([tip, mouth + side, mouth - side]), color)
	draw_string(ThemeDB.fallback_font, mouth - inward * cell * 0.6 + Vector2(-20, 4), "UP" if up else "DOWN",
		HORIZONTAL_ALIGNMENT_CENTER, 40, 9, color)
