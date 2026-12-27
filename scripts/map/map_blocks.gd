class_name MapBlocks
extends RefCounted
## Rocks, ponds and bushes: built of small square blocks (half a cell), with the
## shaded, rounded edges of their tiles (assets/sprites/tiles/), in a shape as uneven
## as such things are. The map only gives a rough outline (MapGenerator.add_free_area());
## which blocks fill it follows from that outline alone, so it is the same for every
## peer and after saving.

const KINDS := [WallKind.ROCK, WallKind.LOW_ROCK, WallKind.WATER, WallKind.BUSH, WallKind.THICKET]
const SIZE := 8
## How far (pixels) the edge may draw back from the given outline, by kind.
const UNEVEN := {WallKind.ROCK: 4.0, WallKind.LOW_ROCK: 4.0, WallKind.WATER: 9.0, WallKind.BUSH: 10.0, WallKind.THICKET: 6.0}


## The blocks filling `outline`: {at: Vector2 (pixels, the corner of block (0, 0)),
## cells: {Vector2i: true}}. No part is thinner than two blocks.
static func fill(kind: int, outline: PackedVector2Array) -> Dictionary:
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	var count := Vector2i((bounds.size / SIZE).round()).max(Vector2i(2, 2))
	var at := (bounds.get_center() - Vector2(count) * SIZE / 2.0).round()
	var seed_ := hash(Vector2i(at)) ^ kind
	var inside := {}
	for y in count.y:
		for x in count.x:
			var middle := at + (Vector2(x, y) + Vector2(0.5, 0.5)) * SIZE
			if not Geometry2D.is_point_in_polygon(middle, outline):
				continue
			var from_edge := INF
			for i in outline.size():
				if _is_cut(outline[i]) and _is_cut(outline[(i + 1) % outline.size()]):
					continue
				from_edge = minf(from_edge, middle.distance_to(
					Geometry2D.get_closest_point_to_segment(middle, outline[i], outline[(i + 1) % outline.size()])))
			# Two blocks at a time draw back together: dents, not a fringe.
			if from_edge >= (hash(Vector3i(x / 2, y / 2, seed_)) & 0xFF) / 255.0 * UNEVEN[kind]:
				inside[Vector2i(x, y)] = true
	var kept := _largest(_thick(inside))
	if kept.is_empty(): # (too small to be uneven)
		for y in count.y:
			for x in count.x:
				kept[Vector2i(x, y)] = true
	return {"at": at, "cells": kept}


## A point half a pixel off: between two such the edge is straight (the water beside a jetty).
static func _is_cut(point: Vector2) -> bool:
	return is_equal_approx(fposmod(point.x, 1.0), 0.5) and is_equal_approx(fposmod(point.y, 1.0), 0.5)


## The blocks that are part of a full 2 x 2.
static func _thick(cells: Dictionary) -> Dictionary:
	var kept := {}
	for cell: Vector2i in cells:
		var square := [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]
		if square.all(func(c: Vector2i) -> bool: return cells.has(c)):
			for c: Vector2i in square:
				kept[c] = true
	return kept


## The largest connected part, its holes filled, and no two blocks touching only at a corner.
static func _largest(cells: Dictionary) -> Dictionary:
	var best := {}
	var left := cells.duplicate()
	while not left.is_empty():
		var part := _connected(left.keys()[0], left)
		for cell: Vector2i in part:
			left.erase(cell)
		if part.size() > best.size():
			best = part
	if best.is_empty():
		return best
	var again := true
	while again:
		again = false
		for cell: Vector2i in best.keys():
			for step: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1)]:
				if best.has(cell + step) and not best.has(cell + Vector2i(step.x, 0)) and not best.has(cell + Vector2i(0, step.y)):
					best[cell + Vector2i(step.x, 0)] = true
					best[cell + Vector2i(0, step.y)] = true
					again = true
	var bounds := Rect2i(best.keys()[0], Vector2i.ONE)
	for cell: Vector2i in best:
		bounds = bounds.merge(Rect2i(cell, Vector2i.ONE))
	bounds = bounds.grow(1)
	var open := {}
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if not best.has(Vector2i(x, y)):
				open[Vector2i(x, y)] = true
	var outside := _connected(bounds.position, open)
	for cell: Vector2i in open:
		if not outside.has(cell):
			best[cell] = true
	return best


static func _connected(from: Vector2i, cells: Dictionary) -> Dictionary:
	var part := {from: true}
	var stack: Array[Vector2i] = [from]
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if cells.has(cell + step) and not part.has(cell + step):
				part[cell + step] = true
				stack.append(cell + step)
	return part


## The outline of `blocks` (pixels), clockwise.
static func outline(blocks: Dictionary) -> PackedVector2Array:
	var cells: Dictionary = blocks["cells"]
	var next := {} # corner -> the corner the edge from it leads to
	for cell: Vector2i in cells:
		for edge: Array in [[Vector2i.UP, Vector2i(0, 0), Vector2i(1, 0)], [Vector2i.RIGHT, Vector2i(1, 0), Vector2i(1, 1)],
				[Vector2i.DOWN, Vector2i(1, 1), Vector2i(0, 1)], [Vector2i.LEFT, Vector2i(0, 1), Vector2i(0, 0)]]:
			if not cells.has(cell + edge[0]):
				next[cell + edge[1]] = cell + edge[2]
	var start: Vector2i = next.keys()[0]
	var corners: Array[Vector2i] = [start]
	while next[corners[-1]] != start:
		corners.append(next[corners[-1]])
	var points := PackedVector2Array()
	for i in corners.size(): # only where it turns
		if corners[i] - corners[i - 1] != corners[(i + 1) % corners.size()] - corners[i]:
			points.append(blocks["at"] + Vector2(corners[i]) * SIZE)
	return points


## The blocks as few rectangles (pixels): runs in a row, joined with equal ones below.
static func rects(blocks: Dictionary) -> Array[Rect2]:
	var cells: Dictionary = blocks["cells"]
	var done := {}
	var found: Array[Rect2] = []
	var order := cells.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or a.y == b.y and a.x < b.x)
	for cell: Vector2i in order:
		if done.has(cell):
			continue
		var size := Vector2i.ONE
		while cells.has(cell + Vector2i(size.x, 0)) and not done.has(cell + Vector2i(size.x, 0)):
			size.x += 1
		while range(size.x).all(func(k: int) -> bool:
				return cells.has(cell + Vector2i(k, size.y)) and not done.has(cell + Vector2i(k, size.y))):
			size.y += 1
		for y in size.y:
			for x in size.x:
				done[cell + Vector2i(x, y)] = true
		found.append(Rect2(blocks["at"] + Vector2(cell) * SIZE, Vector2(size) * SIZE))
	return found


## How the blocks are drawn: [rect, texture region] each, a quarter of a tile of the
## kind's atlas: the quarter with the edge the block has, or, inside, the one that
## carries on the pattern.
static func tiles(blocks: Dictionary) -> Array:
	var cells: Dictionary = blocks["cells"]
	var draws: Array = []
	for cell: Vector2i in cells:
		var mask := 0
		for k in 4:
			if cells.has(cell + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][k]):
				mask |= 1 << k
		var quarter := Vector2i(posmod(cell.x, 2), posmod(cell.y, 2))
		if not mask & 8:
			quarter.x = 0
		elif not mask & 2:
			quarter.x = 1
		if not mask & 1:
			quarter.y = 0
		elif not mask & 4:
			quarter.y = 1
		draws.append([Rect2(blocks["at"] + Vector2(cell) * SIZE, Vector2.ONE * SIZE),
			Rect2(SpriteBank.tile_region(mask).position + Vector2(quarter) * SIZE, Vector2.ONE * SIZE)])
	return draws
