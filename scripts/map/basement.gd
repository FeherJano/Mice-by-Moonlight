class_name Basement
extends RefCounted
## The basement, always the same (the user's drawing): the stairs come down in one corner, a hook
## with four sides in the middle, four lockers in their places, a chest in one of two nooks. It is
## laid out from the stairs, so it is turned the way they lead down.
##
##   # a wall   . the floor   L a locker (two cells, its back to the wall)   H the hook
##   c a place for the chest   (a space) earth

## The stairs end at FOOT, against the wall on the left.
const ROWS := [
	"                  ########",
	"                  #LL..LL#",
	"                  #......#",
	"                  #......#",
	"                  #......#",
	"###################......#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#...........H............#",
	"#........................#",
	"#LL.LL.............#.....#",
	"########...........#.....#",
	"#..................#.....#",
	"#c.................#.....#",
	"#..................#..c..#",
	"##########################"]
const FOOT := Vector2i(1, 7) ## The last step down, at the wall.
const INNER_WALL_ROW := 5 ## Up to here there is earth round the stairs.
## Where red light comes in: a cell of the wall, the way into the room.
const CRACKS := [[Vector2i(9, 5), Vector2i.DOWN], [Vector2i(25, 9), Vector2i.LEFT], [Vector2i(18, 3), Vector2i.RIGHT],
	[Vector2i(13, 17), Vector2i.UP], [Vector2i(0, 9), Vector2i.RIGHT]]
const CRACK_LIGHT := Color(1.0, 0.12, 0.08)

var _base := Vector2i.ZERO ## Where the first cell of ROWS is, under the stairs on the ground floor.
var _down := Vector2i.DOWN ## The way of its rows,
var _right := Vector2i.RIGHT ## and of its columns.
var _top := 0 ## Its first row; less than 0 where long stairs need more room.


func _init(shape: Dictionary) -> void:
	var way := Vector2(shape["dir_b"])
	_down = Vector2i(0, 1 if way.y > 0.0 else -1) if absf(way.y) >= absf(way.x) - 0.01 else Vector2i(1 if way.x > 0.0 else -1, 0)
	_right = Vector2i(absi(_down.y), absi(_down.x))
	var by_wall := func(right: Vector2i) -> bool: # the wall they run along is the one on its left
		return shape["half_b"].any(func(cell: Vector2i) -> bool: return shape["outline"].has(cell - right))
	if not by_wall.call(_right) and by_wall.call(-_right):
		_right = -_right
	var foot := -(1 << 20)
	var left := 1 << 20
	var top := 1 << 20
	for cell: Vector2i in shape["cells"]:
		foot = maxi(foot, _along(cell, _down))
		top = mini(top, _along(cell, _down))
		left = mini(left, _along(cell, _right))
	_base = _down * (foot - FOOT.y) + _right * (left - FOOT.x)
	_top = mini(0, top - foot + FOOT.y - 1)


static func _along(cell: Vector2i, way: Vector2i) -> int:
	return cell.x * way.x + cell.y * way.y


## The cell at `place` (column, row).
func cell(place: Vector2i) -> Vector2i:
	return _base + _right * place.x + _down * place.y


## What it takes up, on the ground floor's cells.
func footprint() -> Rect2i:
	var one := cell(Vector2i(0, _top))
	var other := cell(Vector2i(ROWS[0].length() - 1, ROWS.size() - 1))
	return Rect2i(one.min(other), (one - other).abs() + Vector2i.ONE)


## Draws it on its level, `offset` cells from the ground floor.
func build(c: MapCanvas, shape: Dictionary, offset: Vector2i) -> void:
	c.fill(Rect2i(footprint().position + offset, footprint().size), WallKind.BORDER)
	for y in ROWS.size():
		for x in ROWS[y].length():
			if ROWS[y][x] != " ":
				c.set_kind(cell(Vector2i(x, y)) + offset, WallKind.BRICK if ROWS[y][x] == "#" else WallKind.EMPTY)
	for step: Vector2i in shape["cells"]: # (walls round the stairs, in the earth)
		for way: Vector2i in MapCanvas.DIRECTIONS + MapCanvas.DIAGONALS:
			if c.get_kind(step + way + offset) == WallKind.BORDER:
				c.set_kind(step + way + offset, WallKind.BRICK)
	c.draw_stairs(shape, offset, true)
	var chests: Array[Vector2i] = []
	for y in ROWS.size():
		for x in ROWS[y].length():
			var at := cell(Vector2i(x, y)) + offset
			match ROWS[y][x]:
				"L":
					c.set_kind(at, WallKind.LOCKER)
				"H":
					c.set_kind(at, WallKind.HOOK_QUAD)
				"c":
					chests.append(at)
	c.set_kind(c.pick(chests), WallKind.CHEST)
	for crack: Array in CRACKS:
		var into := Vector2(_right * crack[1].x + _down * crack[1].y)
		MapGenerator.decor.append(["lamp", (Vector2(cell(crack[0]) + offset) + Vector2(0.5, 0.5) + into) * Rules.CELL_SIZE,
			CRACK_LIGHT, "crack", "breathing", into])
