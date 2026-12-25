class_name StreetTheme
extends SuburbTheme
## Utca (street): a fixed preset with a two-lane suburban street with pavements
## through the map, straight across or turning 90 degrees (an L); the seed picks
## which. Along it, rows of houses with front gardens (picket fence, hedge, a car in
## the drive) and back gardens (wooden fences with a vault and a pallet, a shed or
## a pond); a park on either side (hedges, a playground, benches, picnic tables, a
## fence with a pallet). Most houses have one storey: two have an upper floor (a
## staircase inside, windows that look down on the street), one the basement, one
## a cellar. Behind the gardens, woods with a few fence and log loops. Cars, small
## and large, stand on the road. No main building, no shack. Everything is in the
## same place every time; only the loops behind the gardens turn, the trees move,
## and generators and hooks pick from the marked places.
##
## Its pieces are map scenes made in the Godot editor (MapScene, maps/sycamore_street/):
## open them there to change them. A lot is drawn with its front to the south; where
## the lots, the parks, the road and the cars go is written here, in build().
const SCENES := "res://maps/sycamore_street/"
## The lots along the street, one after the other.
const LOTS := ["lot_shed", "lot_logs", "lot_pond", "lot_shed", "lot_pond", "lot_logs", "lot_shed", "lot_pond"]
const TWO_STOREY_LOT := "lot_two_storey"
## Loops behind the houses.
const LOOPS := ["fence_corner", "logs", "rocks", "fence_yard"]
const ROAD := 10 ## Cells across the road (two lanes).
const PAVEMENT := 3


func build(canvas: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	var tiles := MapLayouts.tiles_by_kind(layout)
	var houses: Array = [] # [origin, turns]
	var parks: Array = []
	var woods: Array = [] # areas behind the gardens
	if canvas.chance(0.5):
		# Straight across, west to east.
		_road(canvas, Rect2i(0, 95, MapGenerator.width, ROAD), Vector2i.RIGHT)
		for x in [4, 36, 132, 164]:
			houses.append([Vector2i(x, 44), 0])
		for x in [4, 36, 68, 100]:
			houses.append([Vector2i(x, 108), 2])
		parks = [[Vector2i(72, 44), 0], [Vector2i(136, 108), 2]]
		woods = [Rect2i(4, 4, 192, 38), Rect2i(4, 158, 192, 38)]
		_cars(canvas, [[Vector2i(18, 96), "sedan", 0], [Vector2i(60, 101), "van", 0], [Vector2i(112, 96), "truck", 0],
			[Vector2i(150, 101), "sedan", 0], [Vector2i(184, 96), "small", 0]])
		_basement_at = 3
		_cellar_at = 6
		_upper_at = [1, 5]
	else:
		# From the west to the middle, then south (an L).
		_road(canvas, Rect2i(0, 95, 105, ROAD), Vector2i.RIGHT)
		_road(canvas, Rect2i(95, 95, ROAD, MapGenerator.height - 95), Vector2i.DOWN)
		for x in [4, 36, 68]:
			houses.append([Vector2i(x, 44), 0])
		for y in [100, 132, 164]:
			houses.append([Vector2i(108, y), 1])
		houses.append([Vector2i(4, 108), 2])
		houses.append([Vector2i(44, 160), 3])
		parks = [[Vector2i(112, 44), 0], [Vector2i(36, 108), 2]]
		woods = [Rect2i(4, 4, 192, 38), Rect2i(158, 92, 38, 104), Rect2i(4, 158, 38, 38)]
		_cars(canvas, [[Vector2i(15, 96), "sedan", 0], [Vector2i(62, 101), "van", 0],
			[Vector2i(96, 130), "truck", 1], [Vector2i(101, 172), "sedan", 1]])
		_basement_at = 0
		_cellar_at = 6
		_upper_at = [1, 4]
	for i in houses.size():
		_lot(canvas, houses[i][0], houses[i][1], i)
	for spot: Array in parks:
		var park := canvas.open_scene(SCENES + "park.tscn", spot[1])
		canvas.stamp_scene(park, spot[0])
		MapGenerator.surfaces.append({"rect": Rect2i(spot[0], park.size_cells), "kind": "lawn", "axis": Vector2i.ZERO})
	for area: Rect2i in woods:
		_woods(canvas, area)
	place_objectives(canvas, tiles)
	ensure_basement(canvas, tiles)


var _basement_at := -1
var _cellar_at := -1
var _upper_at: Array = []


## The road with a pavement either side, as painted ground (the cells stay open).
func _road(_c: MapCanvas, rect: Rect2i, axis: Vector2i) -> void:
	var across := Vector2i(axis.y, axis.x) # 0 1 or 1 0
	var side := Vector2i(rect.size.x * across.x, rect.size.y * across.y)
	var length := rect.size - side
	for pavement: Rect2i in [Rect2i(rect.position - across * PAVEMENT, length + across * PAVEMENT),
			Rect2i(rect.position + side, length + across * PAVEMENT)]:
		MapGenerator.surfaces.append({"rect": pavement, "kind": "sidewalk", "axis": axis})
	MapGenerator.surfaces.append({"rect": rect, "kind": "road", "axis": axis})


## Cars on the road: [top left corner, scene, turns] each.
func _cars(c: MapCanvas, cars: Array) -> void:
	for car: Array in cars:
		c.stamp_scene(c.open_scene(SCENES + "cars/%s.tscn" % car[1], car[2]), car[0])


## A house lot: `origin` its top left corner, `turns` which way its front faces
## (0 south, 1 west, 2 north, 3 east); index `i` decides its design and floors.
func _lot(c: MapCanvas, origin: Vector2i, turns: int, i: int) -> void:
	var lot := c.open_scene(SCENES + (TWO_STOREY_LOT if _upper_at.has(i) else LOTS[i % LOTS.size()]) + ".tscn", turns)
	var house := Rect2i(origin + lot.indoor.position, lot.indoor.size).grow(1) # (its floor and the walls around)
	for stairs: Dictionary in c.stamp_scene(lot, origin):
		if stairs["leads_to"] == "upper" and stairs["upper"]:
			var upper: MapScene = stairs["upper"]
			upper.crop(Rect2i(house.position - origin, house.size)) # (drawn over the whole lot)
			c.request_level("upper", house, stairs["shape"], house, upper)
	if i == _basement_at or i == _cellar_at:
		var down := c.place_corner_stairs(house, [0, 1, 2, 3], true, i == _basement_at)
		if not down.is_empty():
			if i == _basement_at:
				c.request_level("basement", house, down, MapCanvas.basement_footprint(down))
			else:
				c.request_level("cellar", house, down)


## Woods behind the gardens: a few loops (turned at random) and trees.
func _woods(c: MapCanvas, area: Rect2i) -> void:
	var count := maxi(1, maxi(area.size.x, area.size.y) / 64)
	for k in count:
		var span := Rect2i(area.position + (Vector2i(area.size.x / count * k, 0) if area.size.x >= area.size.y
			else Vector2i(0, area.size.y / count * k)),
			Vector2i(area.size.x / count, area.size.y) if area.size.x >= area.size.y else Vector2i(area.size.x, area.size.y / count))
		_place_centered(c, LOOPS[k % LOOPS.size()], span.grow(-2))
	_hill(c, area)
	_trees(c, area, area.size.x * area.size.y / 300)
	c.blob(area, c.rng.randi_range(6, 12), WallKind.BUSH)


## A small hill (MapHill) with something on it somewhere free, turned to any side.
func _hill(c: MapCanvas, area: Rect2i) -> void:
	var scene := c.open_scene(HILL_SCENES + c.pick(HILLS) + ".tscn", c.rng.randi_range(0, 3), c.chance(0.5))
	var spot := c.find_spot(scene.size_cells, area.grow(-1), 3)
	if spot.has_area():
		c.stamp_scene(scene, spot.position)


## Scene `name` in the middle of `area`, turned and mirrored at random (always this
## piece here, only the way it faces changes).
func _place_centered(c: MapCanvas, name: String, area: Rect2i) -> void:
	var turns := c.rng.randi_range(0, 3)
	var scene := c.open_scene(SCENES + name + ".tscn", turns, c.chance(0.5))
	c.stamp_scene(scene, area.get_center() - scene.size_cells / 2)
