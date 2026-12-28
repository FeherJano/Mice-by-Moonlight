class_name MapPieces
extends RefCounted
## The things on a map that are not walls: generators, hooks, lockers, chests,
## gate switches, poles, cars, trees, hills (MapHill), and the windows and fence gaps one vaults
## through. Each is a piece placed freely: a position in pixels and a rotation
## (any angle; 0 faces south), not tied to the cell grid. The grid only keeps
## which cells a piece stands on (for path finding, the line of sight data and
## the map builders); what one bumps into and what hides is the piece's own
## shape (its sprite's solid pixels, turned and placed with it).
##
## The map builders paint these things as
## cells, and from_grid() turns them into pieces, each placed the way it should
## stand (a locker with its back against its wall, a window filling its opening).
##
## A piece is a Dictionary:
##   kind: WallKind; cells: Rect2i, the cells it stands on;
##   position: Vector2 (pixels), rotation: float (radians, 0 = facing south);
##   facing: Vector2i, the straight direction nearest to its rotation (its front);
##   sprite, base_sprite: String (the drawn one changes with its state);
##   half: Vector2, half its body facing south (x across, y front to back);
##   reach: float, from its position to its front face, in pixels;
##   turn: float, how far it is turned from `facing` (-45 to 45 degrees, 0 for
##     one placed by cells): its sides are the straight directions turned by it;
##   on: Array[Vector2i], the cells it stands on; free: bool, placed freely
##     (MapGenerator.add_free_piece()); size: Vector2i, in cells, facing south;
##   ramps: int, a hill's ways up (1 or 2);
##   look: String, the name of a thing with a picture and a hitbox of its own
##     (SpriteBank.thing(): a kind of car, a table, a wardrobe ...), if it is one.

const SPRITES := {WallKind.GENERATOR: "generator", WallKind.HOOK: "hook", WallKind.HOOK_QUAD: "hook_quad",
	WallKind.LOCKER: "locker", WallKind.CHEST: "chest", WallKind.GATE_SWITCH: "gate_switch", WallKind.POLE: "pole",
	WallKind.WINDOW: "window", WallKind.FENCE_VAULT: "fence_gap"}
## Half the body of each piece facing south (x across, y front to back), in pixels.
const HALF := {WallKind.GENERATOR: Vector2(13, 11), WallKind.LOCKER: Vector2(16, 10), WallKind.CHEST: Vector2(12, 9),
	WallKind.GATE_SWITCH: Vector2(5, 4), WallKind.HOOK: Vector2(3.4, 3.4), WallKind.HOOK_QUAD: Vector2(3.4, 3.4),
	WallKind.POLE: Vector2(2.4, 2.4), WallKind.WINDOW: Vector2(16, 8), WallKind.FENCE_VAULT: Vector2(16, 8),
	WallKind.PALLET: Vector2(24, 8)}
## Kinds that are always pieces; windows and fence gaps are pieces where they run
## straight (a diagonal one stays a wall tile).
const KINDS := [WallKind.GENERATOR, WallKind.HOOK, WallKind.HOOK_QUAD, WallKind.LOCKER, WallKind.CHEST,
	WallKind.GATE_SWITCH, WallKind.POLE, WallKind.CAR, WallKind.TREE, WallKind.HILL, WallKind.HILL_TOP]
const VAULT_KINDS := [WallKind.WINDOW, WallKind.FENCE_VAULT]
## The rotation of each straight facing (south, west, north, east: a quarter turn each).
const FACING_ROTATION := {Vector2i.DOWN: 0.0, Vector2i.LEFT: PI / 2.0, Vector2i.UP: PI, Vector2i.RIGHT: PI * 1.5}


## The pieces of the map `world` is built from (its grid).
static func from_grid(world: WorldMap) -> Array:
	var pieces: Array = []
	var seen := {}
	for y in MapGenerator.height:
		LoadTick.tick()
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var kind := world.kind_at(cell)
			if seen.has(cell) or MapGenerator.free_piece_cells.has(cell) or MapGenerator.free_wall_cells.has(cell):
				continue
			if kind in VAULT_KINDS and not world.is_diagonal(cell) and world.vault_axis(cell) != Vector2i.ZERO:
				pieces.append(_vault_piece(world, cell, kind, seen))
			elif kind in KINDS:
				pieces.append(_object_piece(world, cell, kind, seen))
	for piece: Dictionary in MapGenerator.free_pieces:
		if piece["kind"] != WallKind.PALLET: # (MatchObjects has the pallets)
			pieces.append(piece.duplicate())
	if not MapGenerator.wall_looks.is_empty():
		for piece: Dictionary in pieces:
			if piece["kind"] in VAULT_KINDS: # (a vault looks like the wall it is in; its boxes are those of the ordinary one)
				var cell := Vector2i((piece["position"] / Rules.CELL_SIZE).floor())
				var nearest := INF
				for wall: int in [WallKind.WOOD_FENCE, WallKind.PICKET_FENCE] if piece["kind"] == WallKind.FENCE_VAULT else [WallKind.INTERIOR, WallKind.LOG_WALL, WallKind.BRICK]:
					var look := MapGenerator.wall_look(wall, cell)
					var away := _nearest(world, wall, cell)
					if look != "" and away < nearest: # (walls of several kinds may stand about here)
						nearest = away
						var own := "%s_%s" % [piece["base_sprite"], look]
						# (most looks have no picture of their own for it: the ordinary one, never nothing)
						piece["sprite"] = own if SpriteBank.skinned("objects/%s.png" % own) else piece["base_sprite"]
	return pieces


## How far the nearest wall of `kind` is from `cell`, in cells (100 if none is close).
static func _nearest(world: WorldMap, kind: int, cell: Vector2i) -> float:
	var best := 100.0
	for y in range(-3, 4):
		for x in range(-3, 4):
			if world.kind_at(cell + Vector2i(x, y)) == kind:
				best = minf(best, Vector2(x, y).length())
	return best


## A thing placed freely: `position` in pixels, `rotation` 0 facing south, any
## angle. `size`: a car's or a tree's cells (across, along), facing south.
static func free_piece(kind: int, position: Vector2, rotation: float, size := Vector2i.ONE, ramps := 1, look := "") -> Dictionary:
	if kind == WallKind.HILL: # (quarter turns, on the cells)
		size = MapHill.fitting(size, ramps)
		rotation = MapHill.quarter(rotation) * PI / 2.0
		position = MapHill.settled(position, rotation, size)
	var quarters := roundi(rotation / (PI / 2.0) - 0.001) # (a diagonal always to the same side)
	var facing: Vector2i = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT][posmod(quarters, 4)]
	var turn := rotation - quarters * PI / 2.0
	if absf(turn) < 0.001:
		turn = 0.0
	var half: Vector2 = HALF.get(kind, Vector2(size) * Rules.CELL_SIZE / 2.0)
	var cell := Vector2i((position / Rules.CELL_SIZE).floor())
	var piece := _piece(kind, Rect2i(cell, Vector2i.ONE), position, facing, SPRITES.get(kind, ""), half)
	piece["rotation"] = rotation
	piece["turn"] = turn
	piece["free"] = true
	piece["size"] = size
	if look != "":
		piece["look"] = look
	if kind == WallKind.HILL:
		piece["ramps"] = ramps
		var stands := MapHill.cells(piece)
		piece["on"] = stands[0] + stands[1]
		return piece
	# The cells whose middle its body covers, and the one its own middle is in.
	var on: Array[Vector2i] = [cell]
	var far := ceili(half.length() / Rules.CELL_SIZE) if kind != WallKind.CHEST else 0 # (a chest is one cell, each counts as one)
	for y in range(cell.y - far, cell.y + far + 1):
		for x in range(cell.x - far, cell.x + far + 1):
			var other := Vector2i(x, y)
			var local := ((Vector2(other) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE - position).rotated(-rotation)
			if other != cell and MapGenerator.is_inside(other) and absf(local.x) <= half.x and absf(local.y) <= half.y:
				on.append(other)
	piece["on"] = on
	return piece


## The direction (unit vector) of side `side` of `piece` on the map.
static func direction(piece: Dictionary, side: Vector2i) -> Vector2:
	return Vector2(side).rotated(piece["turn"])


## The direction its front looks.
static func front(piece: Dictionary) -> Vector2:
	return direction(piece, piece["facing"])


## The sides (straight directions, turned with the piece) it can be used from:
## the open sides of a generator or a switch, those a hook hangs a mouse on.
static func sides(world: WorldMap, piece: Dictionary) -> Array:
	var kind: int = piece["kind"]
	if not piece["free"]:
		return world.hook_sides(piece["cells"].position) if kind in [WallKind.HOOK, WallKind.HOOK_QUAD] \
			else world.open_sides(piece["cells"])
	var result: Array = []
	for side: Vector2i in ([piece["facing"]] if kind == WallKind.HOOK else MapCanvas.DIRECTIONS):
		var spot: Vector2 = piece["position"] + direction(piece, side) * Rules.CELL_SIZE \
			if kind in [WallKind.HOOK, WallKind.HOOK_QUAD] else side_spot(piece, side)
		if world.is_open_floor(Vector2i((spot / Rules.CELL_SIZE).floor())):
			result.append(side)
	return result


static func _object_piece(world: WorldMap, cell: Vector2i, kind: int, seen: Dictionary) -> Dictionary:
	var rect := _component(world, cell, kind, seen)
	var facing := WorldMap.car_facing(rect) if kind == WallKind.CAR else _facing(world, rect)
	var sprite: String = SPRITES.get(kind, "")
	var half: Vector2 = HALF.get(kind, Vector2(rect.size) * Rules.CELL_SIZE / 2.0)
	var position := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Rules.CELL_SIZE
	match kind:
		WallKind.LOCKER:
			if rect.size == Vector2i.ONE:
				sprite = "locker_single" # (only where a map from the editor has no room for two)
				half = Vector2(7, 10)
			# Its back against the wall behind it: deeper than its cells, it stands
			# out a little into the room.
			position += Vector2(facing) * (half.y - Rules.CELL_SIZE / 2.0)
		WallKind.CHEST:
			position += Vector2(facing) * (half.y - Rules.CELL_SIZE / 2.0)
		WallKind.HOOK: # its arm toward the side a mouse is hung on, or two arms
			var sides := world.hook_sides(cell)
			if not sides.is_empty():
				facing = sides[0]
			if sides.size() >= 2:
				sprite = "hook_double"
	if kind in [WallKind.LOCKER, WallKind.HOOK, WallKind.CHEST] and sprite != "hook_double":
		position -= Vector2(facing) * _gap_behind(world, rect, facing)
	return _piece(kind, rect, position, facing, sprite, half)


## How far short of its cell's edge the wall behind a thing in `rect` stops (a thin
## wall stands on the middle of its cells): the thing stands against it.
static func _gap_behind(world: WorldMap, rect: Rect2i, facing: Vector2i) -> float:
	var behind := rect.position - facing if facing.x + facing.y > 0 else rect.end - Vector2i.ONE - facing
	var kind := world.kind_at(behind)
	var along := Vector2i(absi(facing.y), absi(facing.x))
	if kind not in MapWalls.KINDS or MapGenerator.free_wall_cells.has(behind) or world.is_diagonal(behind) \
			or world.kind_at(behind + along) != kind and world.kind_at(behind - along) != kind:
		return 0.0
	return (Rules.CELL_SIZE - WallKind.thickness(kind)) / 2.0


## A window or fence gap: one piece over its whole opening (one or two cells),
## facing the way one climbs through it.
static func _vault_piece(world: WorldMap, cell: Vector2i, kind: int, seen: Dictionary) -> Dictionary:
	var axis := world.vault_axis(cell)
	var line := Vector2i(axis.y, axis.x)
	var cells: Array[Vector2i] = [cell]
	seen[cell] = true
	while world.kind_at(cells[-1] + line) == kind and not world.is_diagonal(cells[-1] + line) and not seen.has(cells[-1] + line):
		cells.append(cells[-1] + line)
		seen[cells[-1]] = true
	var rect := Rect2i(cell, Vector2i.ONE).expand(cells[-1] + Vector2i.ONE)
	var position := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Rules.CELL_SIZE
	var sprite: String = SPRITES[kind] + ("" if cells.size() == 2 else "_1")
	var half := Vector2(cells.size() * Rules.CELL_SIZE / 2.0, Rules.CELL_SIZE / 2.0)
	var piece := _piece(kind, rect, position, axis, sprite, half)
	if kind == WallKind.FENCE_VAULT and WallKind.PICKET_FENCE in [world.kind_at(cells[0] - line), world.kind_at(cells[-1] + line)]:
		piece["sprite"] = sprite + "_white" # (its boxes are those of the ordinary one)
	return piece


static func _piece(kind: int, rect: Rect2i, position: Vector2, facing: Vector2i, sprite: String, half: Vector2) -> Dictionary:
	return {"kind": kind, "cells": rect, "position": position, "rotation": FACING_ROTATION.get(facing, 0.0),
		"facing": facing, "sprite": sprite, "base_sprite": sprite, "half": half, "reach": half.y, "turn": 0.0,
		"on": rect_cells(rect), "free": false, "size": rect.size}


## The solid rectangles of `piece` (pixels): its sprite's, turned and placed with it.
## Turned a quarter at a time, the sprite's own frames are used; any other angle
## turns the south frame (as boxes: [centre, axis, half size], see WorldMap).
static func boxes(piece: Dictionary) -> Array:
	var kind: int = piece["kind"]
	var rect: Rect2i = piece["cells"]
	var facing: Vector2i = piece["facing"]
	var result: Array = []
	var rects: Array[Rect2] = []
	if piece.has("look"):
		var turned := Vector2.RIGHT.rotated(piece["rotation"])
		var quarter := is_square(piece["rotation"])
		for solid in SpriteBank.thing_rects(piece["look"]):
			var middle: Vector2 = piece["position"] + solid.get_center().rotated(piece["rotation"])
			var half := solid.size / 2.0
			if quarter: # (a straight box is given along x, see WorldMap._add_box())
				result.append([middle, Vector2.RIGHT, half if absf(turned.x) > 0.5 else Vector2(half.y, half.x)])
			else:
				result.append([middle, turned, half])
		return result
	match kind:
		WallKind.HILL:
			return MapHill.boxes(piece) if piece["free"] else []
		WallKind.CAR, WallKind.TREE when piece["free"]: # its shape facing south, turned and moved there
			var own := Rect2i(Vector2i.ZERO, piece["size"])
			var middle := Vector2(own.size) * Rules.CELL_SIZE / 2.0
			var axis := Vector2.RIGHT.rotated(piece["rotation"])
			for solid in (SpriteBank.car_rects(own, Vector2i.DOWN) if kind == WallKind.CAR else SpriteBank.canopy_rects(own)):
				result.append([piece["position"] + (solid.get_center() - middle).rotated(piece["rotation"]), axis, solid.size / 2.0])
			return result
		WallKind.CAR:
			rects = SpriteBank.car_rects(rect, facing)
		WallKind.TREE:
			rects = SpriteBank.canopy_rects(rect)
		_:
			if is_square(piece["rotation"]):
				rects = SpriteBank.object_rects(piece["base_sprite"], piece["position"], facing)
			else:
				var axis := Vector2.RIGHT.rotated(piece["rotation"])
				for solid in SpriteBank.object_rects(piece["base_sprite"], Vector2.ZERO, Vector2i.DOWN):
					result.append([piece["position"] + solid.get_center().rotated(piece["rotation"]), axis, solid.size / 2.0])
				return result
	if rects.is_empty(): # no sprite: the box of its body
		var half: Vector2 = piece["half"]
		if facing.x != 0:
			half = Vector2(half.y, half.x)
		rects.append(Rect2(piece["position"] - half, half * 2.0))
	for solid in rects:
		result.append([solid.get_center(), Vector2.RIGHT, solid.size / 2.0])
	return result


## True if `rotation` is a whole number of quarter turns.
static func is_square(rotation: float) -> bool:
	var quarters := rotation / (PI / 2.0)
	return absf(quarters - roundf(quarters)) < 0.001


## Draws `piece` on `canvas`, tinted by `modulate`.
static func draw(canvas: CanvasItem, piece: Dictionary, modulate := Color.WHITE) -> void:
	if piece.has("look"):
		SpriteBank.draw_thing(canvas, piece["look"], piece["position"], piece["rotation"], modulate)
		return
	match piece["kind"]:
		WallKind.HILL:
			if piece["free"]:
				MapHill.draw(canvas, piece, modulate)
		WallKind.CAR, WallKind.TREE when piece["free"]:
			var own := Rect2i(Vector2i.ZERO, piece["size"])
			var middle := Vector2(own.size) * Rules.CELL_SIZE / 2.0
			canvas.draw_set_transform(piece["position"] - middle.rotated(piece["rotation"]), piece["rotation"])
			if piece["kind"] == WallKind.CAR:
				SpriteBank.draw_car(canvas, own, Vector2i.DOWN)
			else:
				SpriteBank.draw_canopy(canvas, own)
			canvas.draw_set_transform(Vector2.ZERO)
		WallKind.CAR:
			SpriteBank.draw_car(canvas, piece["cells"], piece["facing"])
		WallKind.TREE:
			SpriteBank.draw_canopy(canvas, piece["cells"])
		_:
			if is_square(piece["rotation"]):
				SpriteBank.draw_object(canvas, piece["sprite"], piece["position"], piece["facing"], modulate)
			else:
				canvas.draw_set_transform(piece["position"], piece["rotation"])
				SpriteBank.draw_object(canvas, piece["sprite"], Vector2.ZERO, Vector2i.DOWN, modulate)
				canvas.draw_set_transform(Vector2.ZERO)


## Where one stands at side `side` (a straight direction) of `piece`, against its
## body, in pixels.
static func side_spot(piece: Dictionary, side: Vector2i) -> Vector2:
	var half: Vector2 = piece["half"]
	var facing: Vector2i = piece["facing"]
	var across := half.x if (side.x != 0) == (facing.y != 0) else half.y
	if side == facing:
		across = piece["reach"]
	return piece["position"] + direction(piece, side) * (across + (Rules.PLAYER_RADIUS + 0.12) * Rules.CELL_SIZE)


## The cells of `kind` that make one thing with `cell`, as their bounding
## rectangle: two cells of a locker along its wall, one of a hook, a chest, a
## switch, a pole; a generator, a car or a tree all its joined cells.
static func _component(world: WorldMap, cell: Vector2i, kind: int, seen: Dictionary) -> Rect2i:
	var rect := Rect2i(cell, Vector2i.ONE)
	if kind == WallKind.LOCKER: # two cells along its wall (MapGenerator.pair_lockers())
		seen[cell] = true
		var along := MapGenerator.locker_partner(world.grid, cell)
		if along != Vector2i.ZERO and not seen.has(cell + along):
			seen[cell + along] = true
			rect = rect.expand(cell + along + Vector2i.ONE)
		return rect
	if kind in [WallKind.HOOK, WallKind.HOOK_QUAD, WallKind.CHEST, WallKind.GATE_SWITCH, WallKind.POLE]:
		seen[cell] = true
		return rect
	var stack: Array[Vector2i] = [cell]
	seen[cell] = true
	while not stack.is_empty():
		var at: Vector2i = stack.pop_back()
		rect = rect.expand(at).expand(at + Vector2i.ONE)
		for direction in MapCanvas.DIRECTIONS:
			var next: Vector2i = at + direction
			if not seen.has(next) and MapGenerator.is_inside(next) and world.kind_at(next) == kind:
				seen[next] = true
				stack.append(next)
	return rect


## The way a thing faces: toward the side with the most open floor around it
## (a locker's door, a hook's arm, a generator's controls away from the wall). A chest has
## a wall behind it wherever there is one beside it.
static func _facing(world: WorldMap, rect: Rect2i) -> Vector2i:
	var best := Vector2i.DOWN
	var best_open := -1
	for direction: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
		var open := 0
		var length := rect.size.x if direction.y != 0 else rect.size.y
		for k in length:
			var edge := Vector2i(rect.position.x + k, rect.end.y if direction == Vector2i.DOWN else rect.position.y - 1) \
				if direction.y != 0 else Vector2i(rect.end.x if direction == Vector2i.RIGHT else rect.position.x - 1, rect.position.y + k)
			if world.is_open_floor(edge):
				open += 1
		if world.kind_at(rect.position) == WallKind.CHEST and MapGenerator.is_inside(rect.position - direction):
			var behind := world.kind_at(rect.position - direction)
			open = open * 2 + (1 if WallKind.is_support(behind) and behind != WallKind.LOCKER else 0)
		if open > best_open:
			best_open = open
			best = direction
	return best


## `rect` in pieces that leave the `holes` out.
static func without(rect: Rect2i, holes: Array[Rect2i]) -> Array[Rect2i]:
	var parts: Array[Rect2i] = [rect]
	for hole in holes:
		var left: Array[Rect2i] = []
		for part in parts:
			if not part.intersects(hole):
				left.append(part)
				continue
			var gone := part.intersection(hole)
			for piece: Rect2i in [Rect2i(part.position, Vector2i(part.size.x, gone.position.y - part.position.y)),
					Rect2i(part.position.x, gone.position.y, gone.position.x - part.position.x, gone.size.y),
					Rect2i(gone.end.x, gone.position.y, part.end.x - gone.end.x, gone.size.y),
					Rect2i(part.position.x, gone.end.y, part.size.x, part.end.y - gone.end.y)]:
				if piece.has_area():
					left.append(piece)
		parts = left
	return parts


## The cells of `rect`, row by row.
static func rect_cells(rect: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			cells.append(Vector2i(x, y))
	return cells
