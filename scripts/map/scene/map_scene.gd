@tool
class_name MapScene
extends Node2D
## A part of a map made in the Godot editor as a scene: a building, a tile's
## structure, a whole small map. Its
## children say what goes where, in pixels from the scene's top left corner
## (16 px a cell; set the editor's grid snap to 8 or 16 px):
##   MapWall   a wall along a line (a Line2D: drag its points), any angle;
##   MapPiece  a thing: generator, locker, hook, chest, window, pallet ...;
##   MapArea   a block of terrain cells: rocks, water, bushes, a car, a tree ...;
##   MapTerrain terrain with an outline of its own (a Polygon2D);
##   MapStairs a straight staircase (up to an upper floor or down to a basement);
##   MapMarker a place where a generator or a hook may spawn;
##   MapScene  (a child one, `level` "upper") the floor above, same coordinates.
## MapCanvas.stamp_scene() puts it onto a map being built. A wall on cell
## middles, straight or at 45 degrees, becomes wall cells (so the
## pieces in it, windows and pallets, work as before); any other wall is placed
## freely (MapGenerator.add_free_wall()).

## Its size in cells (drawn as a grid in the editor).
@export var size_cells := Vector2i(10, 10):
	set(value):
		size_cells = value
		queue_redraw()
## Cells (from its top left) with indoor floor.
@export var indoor := Rect2i():
	set(value):
		indoor = value
		queue_redraw()
## "ground" for the ground floor; "upper" for the floor above its parent (a child scene).
@export_enum("ground", "upper") var level := "ground"

## Draw the nodes' previews outside the editor too (for pictures of a scene).
static var preview := false

## Kind names used by the nodes, to WallKind.
const KINDS := {
	"brick": WallKind.BRICK, "interior wall": WallKind.INTERIOR, "log wall": WallKind.LOG_WALL,
	"wooden fence": WallKind.WOOD_FENCE, "picket fence": WallKind.PICKET_FENCE, "hedge": WallKind.HEDGE,
	"tall hedge": WallKind.TALL_HEDGE, "curtain": WallKind.CURTAIN, "glass": WallKind.GLASS,
	"water": WallKind.WATER, "car": WallKind.CAR, "shed": WallKind.SHED, "tree": WallKind.TREE,
	"furniture": WallKind.FURNITURE, "rock": WallKind.ROCK, "low rock": WallKind.LOW_ROCK,
	"log pile": WallKind.LOG_PILE, "bush": WallKind.BUSH, "thicket": WallKind.THICKET, "exit gate": WallKind.GATE, "empty": WallKind.EMPTY,
	"generator": WallKind.GENERATOR, "locker": WallKind.LOCKER, "chest": WallKind.CHEST, "hook": WallKind.HOOK,
	"four-sided hook": WallKind.HOOK_QUAD, "pole": WallKind.POLE, "window": WallKind.WINDOW,
	"fence gap": WallKind.FENCE_VAULT, "pallet": WallKind.PALLET, "gate switch": WallKind.GATE_SWITCH,
	"hatch": WallKind.HATCH, "wheat": WallKind.WHEAT, "laundry": WallKind.LAUNDRY, "hill": WallKind.HILL,
}


## Mirrors it (left to right) and turns it `turns` quarters clockwise, everything in
## it along (as MapCanvas.stamp() does with a plan). For a scene not in the tree.
func turn(turns: int, mirror := false) -> void:
	turns = posmod(turns, 4)
	var full := Vector2(size_cells) * Rules.CELL_SIZE
	var move := Transform2D.IDENTITY
	if mirror:
		move = Transform2D(Vector2.LEFT, Vector2.DOWN, Vector2(full.x, 0.0))
	for k in turns: # (x, y) -> (height - y, x)
		var tall := full.y if k % 2 == 0 else full.x
		move = Transform2D(Vector2.DOWN, Vector2.LEFT, Vector2(tall, 0.0)) * move
	for child in get_children():
		if child is MapScene:
			child.turn(turns, mirror)
		elif child is MapWall:
			child.points = move * (child.transform * child.points)
			child.transform = Transform2D.IDENTITY
		elif child is MapTerrain:
			child.polygon = move * (child.transform * child.polygon)
			child.transform = Transform2D.IDENTITY
		elif child is MapArea:
			var half := Vector2(child.size) * Rules.CELL_SIZE / 2.0
			var middle: Vector2 = move * (child.transform * half)
			if child.is_free():
				var angle := move.basis_xform(Vector2.RIGHT.rotated(child.rotation)).angle()
				if child.kind == "hill": # (its ramp goes along, mirrored too)
					angle = Vector2.DOWN.angle_to(move.basis_xform(Vector2.DOWN.rotated(child.rotation)))
				# (Mirrored, its own x still runs along the same edge.)
				child.rotation = angle
			elif turns % 2 == 1:
				child.size = Vector2i(child.size.y, child.size.x)
				half = Vector2(half.y, half.x)
			child.position = middle - half.rotated(child.rotation)
		elif child is MapPiece or child is MapMarker:
			if child.is_free():
				child.rotation = Vector2.DOWN.angle_to(move.basis_xform(Vector2.DOWN.rotated(child.rotation)))
				child.exact = true
			child.position = move * child.position
		elif child is MapStairs:
			child.rotation = Vector2.UP.angle_to(move.basis_xform(Vector2.UP.rotated(child.rotation)))
			child.position = move * child.position
	if indoor.has_area():
		var room := move * Rect2(Vector2(indoor.position) * Rules.CELL_SIZE, Vector2(indoor.size) * Rules.CELL_SIZE)
		indoor = Rect2i(Vector2i((room.position / Rules.CELL_SIZE).round()), Vector2i((room.size / Rules.CELL_SIZE).round()))
	if turns % 2 == 1:
		size_cells = Vector2i(size_cells.y, size_cells.x)


## Keeps only the part in `rect` (cells) as the scene, which starts at its corner then.
## Nothing may stand outside of it.
func crop(rect: Rect2i) -> void:
	for child: Node2D in get_children():
		child.position -= Vector2(rect.position) * Rules.CELL_SIZE
	indoor.position -= rect.position
	size_cells = rect.size


## Turns it by any `angle` (radians) about its middle, everything in it along, to
## stand freely; its size grows to what it takes up then. Not for one with stairs,
## an upper floor or an indoor floor, which lie on the cells.
func tilt(angle: float) -> void:
	var full := Vector2(size_cells) * Rules.CELL_SIZE
	var taken := (full.x * Vector2(absf(cos(angle)), absf(sin(angle))) + full.y * Vector2(absf(sin(angle)), absf(cos(angle)))) / Rules.CELL_SIZE
	size_cells = Vector2i(ceili(taken.x), ceili(taken.y))
	var middle := Vector2(size_cells) * Rules.CELL_SIZE / 2.0
	var move := Transform2D(angle, middle) * Transform2D(0.0, -full / 2.0)
	for child in get_children():
		if child is MapWall:
			child.points = move * (child.transform * child.points)
			child.transform = Transform2D.IDENTITY
		elif child is MapTerrain:
			child.polygon = move * (child.transform * child.polygon)
			child.transform = Transform2D.IDENTITY
		else:
			child.position = move * child.position
			child.rotation += angle


func _draw() -> void:
	if not (Engine.is_editor_hint() or preview):
		return
	var cell := float(Rules.CELL_SIZE)
	var line := Color(1, 1, 1, 0.08)
	for x in size_cells.x + 1:
		draw_line(Vector2(x * cell, 0), Vector2(x * cell, size_cells.y * cell), line)
	for y in size_cells.y + 1:
		draw_line(Vector2(0, y * cell), Vector2(size_cells.x * cell, y * cell), line)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size_cells) * cell), Color(1, 0.8, 0.3, 0.5), false, 1.0)
	if indoor.has_area():
		draw_rect(Rect2(Vector2(indoor.position) * cell, Vector2(indoor.size) * cell), Color(0.6, 0.4, 0.2, 0.15))
