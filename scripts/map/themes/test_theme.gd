class_name TestTheme
extends MapTheme
## The Test map (MapLayouts.TEST_LAYOUT): a small hand-drawn map (80 x 80 cells)
## with one of everything, for trying things out quickly. The menu's Dev Test
## button starts on it.
##
## On it: every wall and terrain kind (brick, interior wall, log wall, window,
## wooden and picket fence with gaps to vault, hedge, tall hedge, bush, curtain,
## glass, water, car, shed, tree, furniture, rock, low rock, log pile, pole,
## diagonal walls); pallets in a doorway, between rocks, low rocks, logs, in
## fences and hedges; generators in a house, in the open (4 sides) and against a
## wall; hooks against brick, log wall, fence and tall hedge, and one standing
## free (the basement has the four-sided one); lockers alone and side by side;
## chests; both exit gates and the hatch; a two-storey house with stairs (glass,
## a curtain and a window to jump out of upstairs) and a shack with stairs down
## to the basement; a small hill with two ways up, a generator and a bush on it.
##
## Made in the Godot editor as map scenes (MapScene, maps/test/): ground.tscn
## the whole ground floor (with two walls off the grid: a brick wall at 30 degrees
## and a wooden fence with cut corners), shack.tscn with its stairs down to the
## basement, house.tscn with its stairs up and the floor above (its "Upper" child).
## Open them in the editor to change the map.

const GROUND_SCENE := "res://maps/test/ground.tscn"
const SHACK_SCENE := "res://maps/test/shack.tscn"
const HOUSE_SCENE := "res://maps/test/house.tscn"
const SHACK_AT := Vector2i(1, 14)
const HOUSE_AT := Vector2i(16, 14)


func build(canvas: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	canvas.stamp_scene(_scene(canvas, GROUND_SCENE), Vector2i.ZERO)
	_stamp_buildings(canvas, SHACK_AT, HOUSE_AT)


## The shack and the house, with what is below and above them.
func _stamp_buildings(canvas: MapCanvas, shack_at: Vector2i, house_at: Vector2i) -> void:
	# The shack, its stairs down to the basement: against the basement's west
	# wall (as against the shack's), four cells from its north wall, room to step off.
	for stairs: Dictionary in canvas.stamp_scene(_scene(canvas, SHACK_SCENE), shack_at):
		var footprint := Rect2i(MapCanvas._bounds(stairs["shape"]["rails"]).position - Vector2i(0, MapCanvas.LANDING), MapGenerator.BASEMENT_SIZE)
		canvas.request_level("basement", footprint, stairs["shape"], footprint)
	# The house, its stairs up to the floor above.
	var house := _scene(canvas, HOUSE_SCENE)
	var rect := Rect2i(house_at, house.size_cells)
	for stairs: Dictionary in canvas.stamp_scene(house, house_at):
		if stairs["leads_to"] == "upper" and stairs["upper"] != null:
			canvas.request_level("upper", rect, stairs["shape"], rect, stairs["upper"])


## A map scene, kept until the map is built (its floor above is stamped later).
static func _scene(canvas: MapCanvas, path: String) -> MapScene:
	return canvas.open_scene(path)


func filler_kind() -> int:
	return WallKind.ROCK
