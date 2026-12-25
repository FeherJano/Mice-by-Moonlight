class_name MapHill
extends RefCounted
## A small hill: a raised plateau with one way up, a ramp, or two on opposite sides. It is a piece placed
## freely (MapPieces, kind HILL): its position (the middle of plateau and ramp
## together), its rotation (quarter turns; at 0 the ramp comes down to the south), how many ramps, and
## its size in cells (across, along, the ramp among them) say everything; the uneven
## edge follows from the size alone, so it is the same for every peer and after saving.
##
## - From the ground its edge is a cliff (WorldMap.CLIFF_LAYER): one gets up by the
##   ramp only. From above one can step off anywhere, a drop that costs a moment
##   (PlayerCharacter._leave_hill()).
## - Things may stand on top (added after it): they are that much higher (LIFT), so a
##   rock or a bush up there hides what is behind it from everyone.
## - From the ground one does not see onto its top: it shows under a grey veil
##   (draw_veil()), with whatever rises above it as usual.
## - It hides what is behind it like a wall of its height (WallKind.height()); whoever
##   stands on top is seen, and sees over walls one step higher than on the ground.
## The plateau is made of blocks of half a cell (as MapBlocks).

const RAMP := Vector2i(4, 3) ## The ramp in cells: across, along.
const RAIL := 4.0 ## How thick the stones along both sides of the ramp are (pixels).
const SIZE := Vector2i(10, 10) ## The usual size.
const LEAST := Vector2i(8, 8)
const BLOCK := MapBlocks.SIZE
const LIFT := 1 ## How much higher things (and characters) up there count.
const VEIL := Color(0.19, 0.2, 0.225, 0.82)
const SHADOW := Vector2(5.0, 7.0)

static var _shapes := {}


## The quarter turn nearest to `rotation` (0 to 3).
static func quarter(rotation: float) -> int:
	return posmod(roundi(rotation / (PI / 2.0)), 4)


## `size` with room for its ramps and even across (so that the ramp lies on the cells).
static func fitting(size: Vector2i, ramps := 1) -> Vector2i:
	size = size.max(LEAST + Vector2i(0, RAMP.y * (ramps - 1)))
	return Vector2i(size.x + size.x % 2, size.y)


## Its middle moved so that it lies on the cells.
static func settled(position: Vector2, rotation: float, size: Vector2i) -> Vector2:
	var half := Vector2(taken(rotation, size)) * Rules.CELL_SIZE / 2.0
	return ((position - half) / Rules.CELL_SIZE).round() * Rules.CELL_SIZE + half


## The cells it takes up on the map (across, down), turned.
static func taken(rotation: float, size: Vector2i) -> Vector2i:
	return size if quarter(rotation) % 2 == 0 else Vector2i(size.y, size.x)


## The shape of the hill `piece` on the map (pixels):
##   at: Vector2, the corner of block (0, 0); top: {block: true}, the plateau;
##   cliff, solid: Array[Rect2], the plateau's edge blocks, and all of it;
##   ramps: [Rect2, Vector2 (the way up it)] each; rails: Array[Rect2];
##   inner: Array[Rect2], the plateau without its edge blocks;
##   bounds: Rect2; tiles: [rect, region] each, how the plateau is drawn.
static func shape(piece: Dictionary) -> Dictionary:
	var size: Vector2i = piece["size"]
	var turn := quarter(piece["rotation"])
	var ramps: int = piece.get("ramps", 1)
	var key := [piece["position"], turn, size, ramps]
	if not _shapes.has(key):
		if _shapes.size() > 100:
			_shapes.clear()
		_shapes[key] = _make(piece["position"], turn, size, ramps)
	return _shapes[key]


static func _make(position: Vector2, turn: int, size: Vector2i, ramps: int) -> Dictionary:
	var count := size * 2 # blocks, facing south
	var turned := count if turn % 2 == 0 else Vector2i(count.y, count.x)
	var at := position - Vector2(turned) * BLOCK / 2.0
	var top := {}
	for cell: Vector2i in _plateau(size, ramps):
		top[_turn_block(cell, count, turn)] = true
	var ramp_blocks := {} # of all the ramps
	var slopes: Array = []
	for k in ramps: # to the south, and to the north
		var own := {}
		for y in RAMP.y * 2:
			for x in RAMP.x * 2:
				own[_turn_block(Vector2i(size.x - RAMP.x + x, (count.y - RAMP.y * 2 if k == 0 else 0) + y), count, turn)] = true
		ramp_blocks.merge(own)
		slopes.append([_bounds(own, at), [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][(turn + k * 2) % 4]])
	var cliff := {}
	var tiles: Array = []
	for cell: Vector2i in top:
		var mask := 0
		for k in 4:
			var next: Vector2i = cell + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][k]
			if top.has(next) or ramp_blocks.has(next):
				mask |= 1 << k
		if mask != 15:
			cliff[cell] = true
		var rect := Rect2(at + Vector2(cell) * BLOCK, Vector2.ONE * BLOCK)
		# The atlas: a column per way it joins its neighbours, a row per quarter of the pattern.
		tiles.append([rect, Rect2(mask * BLOCK, (posmod(cell.x, 2) + posmod(cell.y, 2) * 2) * BLOCK, BLOCK, BLOCK)])
		for k in 4: # a corner that goes in
			var aside: Vector2i = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)][k]
			if mask == 15 and not top.has(cell + aside) and not ramp_blocks.has(cell + aside):
				tiles.append([rect, Rect2(k * BLOCK, 4 * BLOCK, BLOCK, BLOCK)])
	var rails: Array[Rect2] = []
	var bounds := _bounds(top, at)
	for slope: Array in slopes:
		var ramp: Rect2 = slope[0]
		bounds = bounds.merge(ramp)
		if slope[1].x == 0.0:
			rails.append(Rect2(ramp.position, Vector2(RAIL, ramp.size.y)))
			rails.append(Rect2(ramp.end.x - RAIL, ramp.position.y, RAIL, ramp.size.y))
		else:
			rails.append(Rect2(ramp.position, Vector2(ramp.size.x, RAIL)))
			rails.append(Rect2(ramp.position.x, ramp.end.y - RAIL, ramp.size.x, RAIL))
	var inner := {}
	for cell: Vector2i in top:
		if not cliff.has(cell):
			inner[cell] = true
	return {"at": at, "top": top, "cliff": MapBlocks.rects({"at": at, "cells": cliff}),
		"solid": MapBlocks.rects({"at": at, "cells": top}), "ramps": slopes, "rails": rails,
		"inner": MapBlocks.rects({"at": at, "cells": inner}), "bounds": bounds, "tiles": tiles, "cliff_blocks": cliff}


static func _bounds(blocks: Dictionary, at: Vector2) -> Rect2:
	var bounds := Rect2i(blocks.keys()[0], Vector2i.ONE)
	for cell: Vector2i in blocks:
		bounds = bounds.merge(Rect2i(cell, Vector2i.ONE))
	return Rect2(at + Vector2(bounds.position) * BLOCK, Vector2(bounds.size) * BLOCK)


## Block `cell` of one facing south (`count` blocks big), turned `turn` quarters clockwise.
static func _turn_block(cell: Vector2i, count: Vector2i, turn: int) -> Vector2i:
	for k in turn:
		cell = Vector2i(count.y - 1 - cell.y, cell.x)
		count = Vector2i(count.y, count.x)
	return cell


## The plateau's blocks, facing south: its corners cut in steps, each side drawn back
## by a block along a part of it, whole where the ramp comes up.
static func _plateau(size: Vector2i, ramps: int) -> Dictionary:
	var wide := size.x * 2
	var high := (size.y - RAMP.y * ramps) * 2
	var first := RAMP.y * 2 * (ramps - 1)
	var blocks := {}
	var dents: Array = [] # per side (north, south, west, east): from, to
	for side in 4:
		var length := wide if side < 2 else high
		var from: int = [3, 6, 7][hash(Vector3i(side, size.x, size.y)) % 3]
		var to := from + 3 + hash(Vector3i(size.y, side, size.x)) % 5
		dents.append([from, to if to <= length - 7 else length - 4]) # (what stays out is three blocks wide)
	for y in high:
		for x in wide:
			var from_side := mini(x, wide - 1 - x)
			var from_end := mini(y, high - 1 - y)
			if from_side + from_end <= 2:
				continue
			var dented := false
			if from_end == 0 and from_side >= 3 and not ((y > 0 or ramps > 1) and absi(x * 2 + 1 - wide) <= RAMP.x * 2 + 4):
				dented = x >= dents[0 if y == 0 else 1][0] and x <= dents[0 if y == 0 else 1][1]
			elif from_side == 0 and from_end >= 3:
				dented = y >= dents[2 if x == 0 else 3][0] and y <= dents[2 if x == 0 else 3][1]
			if not dented:
				blocks[Vector2i(x, y + first)] = true
	return blocks


static func is_on_ramp(shape_: Dictionary, point: Vector2) -> bool:
	return shape_["ramps"].any(func(ramp: Array) -> bool: return ramp[0].has_point(point))


static func is_on_top(shape_: Dictionary, point: Vector2) -> bool:
	return shape_["top"].has(Vector2i(((point - shape_["at"]) / BLOCK).floor()))


## The cells it stands on: [those its edge is on (nobody walks there on the ground),
## those one walks on: its top and the middle of its ramp].
static func cells(piece: Dictionary) -> Array:
	var form := shape(piece)
	var first := Vector2i((form["at"] / Rules.CELL_SIZE).round())
	var area := taken(piece["rotation"], piece["size"])
	var edge: Array[Vector2i] = []
	var open: Array[Vector2i] = []
	for y in area.y:
		for x in area.x:
			var cell := first + Vector2i(x, y)
			var rect := Rect2(Vector2(cell) * Rules.CELL_SIZE, Vector2.ONE * Rules.CELL_SIZE)
			var any: bool = form["ramps"].any(func(ramp: Array) -> bool: return ramp[0].encloses(rect))
			var rim: bool = form["rails"].any(func(rail: Rect2) -> bool: return rail.intersects(rect))
			for k in 4:
				var block := Vector2i(x * 2 + k % 2, y * 2 + k / 2)
				any = any or form["top"].has(block)
				rim = rim or form["cliff_blocks"].has(block)
			if rim:
				edge.append(cell)
			elif any:
				open.append(cell)
	return [edge, open]


## What it is as solid boxes from the outside: the whole plateau and the ramp's stones.
static func boxes(piece: Dictionary) -> Array:
	var form := shape(piece)
	return (form["solid"] + form["rails"]).map(func(rect: Rect2) -> Array: return WorldMap._rect_box(rect))


static func draw(canvas: CanvasItem, piece: Dictionary, modulate := Color.WHITE, ramps_too := true) -> void:
	var form := shape(piece)
	var atlas := SpriteBank.texture("tiles/hill.png")
	var ramp := SpriteBank.texture("objects/hill_ramp.png")
	if atlas == null or ramp == null:
		return
	if ramps_too:
		for slope: Array in form["ramps"]:
			canvas.draw_set_transform(slope[0].get_center(), Vector2.UP.angle_to(slope[1]))
			canvas.draw_texture(ramp, -Vector2(ramp.get_size()) / 2.0, modulate)
		canvas.draw_set_transform(Vector2.ZERO)
	for tile: Array in form["tiles"]:
		canvas.draw_texture_rect_region(atlas, tile[0], tile[1], modulate)


## Over its top for one who does not see onto it, its edge a little less.
static func draw_veil(canvas: CanvasItem, piece: Dictionary) -> void:
	var form := shape(piece)
	for rect: Rect2 in form["inner"]:
		canvas.draw_rect(rect, VEIL)
	for rect: Rect2 in form["cliff"]:
		canvas.draw_rect(rect, Color(VEIL, VEIL.a * 0.45))


## The shadow it casts on the ground (under everything else).
static func draw_shadow(canvas: CanvasItem, piece: Dictionary) -> void:
	for k in [0.5, 1.0]:
		for rect: Rect2 in shape(piece)["solid"]:
			canvas.draw_rect(Rect2(rect.position + SHADOW * k, rect.size), Color(0.0, 0.0, 0.0, 0.22))
