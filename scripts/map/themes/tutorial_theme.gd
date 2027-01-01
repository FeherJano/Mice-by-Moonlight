class_name TutorialTheme
extends TestTheme
## The map of the tutorial (MapLayouts.TUTORIAL_LAYOUT, Tutorial): a yard for every thing to
## learn, 80 x 80 cells, laid out in the order a mouse goes through them. From the top left:
## the garden one starts in; low rocks to crouch behind and a wall with a window; a wall
## with a pallet; below them the shack with the basement, the house with an upper floor (both
## those of the Test map), a generator among lockers and a chest; and in the last row the
## hooks, a loop to be chased round, and the exit gates with the hatch.
##
## Made in the Godot editor as a map scene, maps/tutorial/ground.tscn: open it there to change it.

## Where the upper floor of the house ends open, as seen on the ground: a gap in its south wall, to drop from.
const EDGE := Rect2i(31, 45, 4, 1)
const TUTORIAL_GROUND := "res://maps/tutorial/ground.tscn"


func build(canvas: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	canvas.stamp_scene(_scene(canvas, TUTORIAL_GROUND), Vector2i.ZERO)
	_stamp_buildings(canvas, Vector2i(5, 33), Vector2i(21, 32))


func build_level(canvas: MapCanvas, request: Dictionary, area: Rect2i, offset: Vector2i) -> void:
	super(canvas, request, area, offset)
	if request["kind"] == "upper":
		var gap := Rect2i(EDGE.position + offset, EDGE.size)
		canvas.fill(gap, WallKind.EMPTY)
		MapGenerator.add_thing(canvas, "drop_lip", Rect2(gap).get_center() * Rules.CELL_SIZE)
