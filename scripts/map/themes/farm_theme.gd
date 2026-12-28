class_name FarmTheme
extends WoodlandTheme
## The farm: ploughland. A muddy road runs across the map, from it cart tracks lead between the parcels
## (_split()): wheat, maize and sunflowers in rows one can hide in, stubble with bales, kitchen gardens,
## pastures. By the road lies the farmyard: the farmhouse, the barn, the stable with its pens, silos,
## and what a farm needs round them. The shack, the big loops and the small ones (walls of hay, fences
## of boards, stones or wire) stand in the fields; the crops are sown last, round everything.
## The things are those of tools/farm_sprites.py.

const TRACK := 4 ## Cells: how wide the ways between the parcels are,
const MUD_ROAD := 6 ## and the road.
const YARD := Vector2i(62, 48)
const SMALL_YARD := Vector2i(58, 46)
## The yard of a preset with "farmhouse": "middle": the big house alone in the middle of the map, its front to the
## south; the barns, the stable and the pens stand in the fields all round (_outlying()).
const HOME_YARD := Vector2i(62, 44)
const HOMESTEAD := Vector2i(42, 29)
const HOUSE_IN_YARD := Vector2i(10, 7)
const OUTLYING := ["barn", "stable", "barn", "pen", "pen", "shed", "pen", "barn"]
const PARCEL := 50 ## Cells: a parcel longer than this is divided,
const BALK := 2 ## by a track or, a smaller one, by a strip of grass so wide.
const LEAST_PARCEL := 20
## What grows on a parcel and how often; the first of ALWAYS are on every map.
const PARCELS := {"wheat": 3.0, "maize": 2.2, "sunflowers": 2.0, "stubble": 1.8, "garden": 1.0, "pasture": 1.4}
const ALWAYS := ["wheat", "pasture", "maize", "stubble", "sunflowers", "garden", "wheat"]
## Crop -> [cells from one row to the next, shortest piece of a row, longest].
const CROPS := {"wheat": [3, 8, 18], "maize": [3, 8, 18], "sunflowers": [3, 7, 15]}
const LEAST_CROPS := 0.045 ## The share of the map that rows of crops cover at least, if there is a field left for it.
const PARTLY_CUT := 0.35 ## How often a part of a field of wheat is harvested already.
const BARN := [
	"WWWWWWWW++++WWWWWWWWWW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"wyyyyyyyyyyyyyyyyyyyyW",
	"wyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyW",
	"WWWWWWWW++++WWWWWWWWWW"]
const STABLE := [
	"WWWWWWWWWWWWWWWWWWWWWWWW",
	"WyyyyyiyyyyyiyyyyiyyyyyW",
	"WyyyyyiyyyyyiyyyyiyyyyyW",
	"WyyyyyiyyyyyiyyyyiyyyyyW",
	"WyyyyyiyyyyyiyyyyiyyyyyW",
	"WyyyyyyyyyyyyyyyyyyyyyyW",
	"+yyyyyyyyyyyyyyyyyyyyyy+",
	"+yyyyyyyyyyyyyyyyyyyyyy+",
	"+yyyyyyyyyyyyyyyyyyyyyy+",
	"WyyyyyyyyyyyyyyyyyyyyyyW",
	"WWWWWWWWWWWWWWWWWWWWWWWW"]
## Those of the preset are bigger: a pallet inside, a vault in a wall.
const BIG_BARN := [
	"WWWWWWWW++++WWWWWWWWwwWWWW",
	"WyyyyyyyyyyyyyyyyiyyyyyyyW",
	"WyyyyyyyyyyyyyyyyiyyyyyyyW",
	"WyyyyyyyyyyyyyyyyiyyyyyyyW",
	"WyyyyyyyyyyyyyyyyiyyyyyyyW",
	"wyyyyyyyyyyyyyyyyiyyyyyyyW",
	"wyyyyyyyyyyyyyyyyqyyyyyyyW",
	"WyyyyyyyyyyyyyyyyqyyyyyyyW",
	"WyyyyyyyyyyyyyyyyqyyyyyyyW",
	"WyyyyyyyyyyyyyyyyiyyyyyyyW",
	"Wyyyyyyyyyyyyyyyyiyyyyyyy+",
	"Wyyyyyyyyyyyyyyyyiyyyyyyy+",
	"WyyyyyyyyyyyyyyyyiyyyyyyyW",
	"WyyyyyyyyyyyyyyyyiyyyyyyyW",
	"WyyyyyyyyyyyyyyyyiyyyyyyyW",
	"WWWWWWWW++++WWWWWWWWWWWWWW"]
const BIG_STABLE := [
	"WWWWWWWWWWWWWWWWWWWWWWWW",
	"WyyyyyiyyyyyiyyyyiyyyyyW",
	"WyyyyyiyyyyyiyyyyiyyyyyW",
	"WyyyyyiyyyyyiyyyyiyyyyyW",
	"WyyyyyiyyyyyiyyyyiyyyyyW",
	"WyyyyyyyyyyyiyyyyyyyyyyW",
	"+yyyyyyyyyyyqyyyyyyyyyy+",
	"+yyyyyyyyyyyqyyyyyyyyyy+",
	"+yyyyyyyyyyyqyyyyyyyyyy+",
	"WyyyyyyyyyyyiyyyyyyyyyyW",
	"WWWWwwWWWWWWWWWWWWwwWWWW"]
const STALLS := [Vector2(3.5, 1), Vector2(9.5, 1), Vector2(15, 1), Vector2(20.5, 1)] ## The middles of their back walls.
const TRACTORS := ["tractor_red", "tractor_green", "tractor_blue", "tractor_orange", "tractor_grey"]
const COMBINES := ["combine_red", "combine_green", "combine_yellow"]
const IMPLEMENTS := ["plough_red", "plough_blue", "harrow_green", "harrow_red", "seeder_yellow", "seeder_blue", "baler_red", "baler_green", "hay_wagon", "cart"]
const BALES := {"hay_roll": 2.4, "hay_wrapped": 0.8, "hay_end": 1.2, "hay_rolls": 1.2, "hay_bale": 0.8, "hay_pair": 1.0, "hay_blocks": 1.4, "hay_row": 1.2, "hay_steps": 1.0}
const STACKS := {"haystack": 1.4, "haystack_small": 1.4, "haystack_long": 1.0, "haystack_big": 0.8}
const SILOS := ["silo_zinc", "silo_red", "silo_white"]
const STRAWMEN := ["strawman_red", "strawman_blue"]
const FARM_TREES := {"oak_wide": 1.6, "oak_large": 1.0, "maple_large": 0.8, "oak_young": 1.2, "maple_young": 0.8, "birch_young": 0.5, "dead_tree": 0.5}
const TREES_ON_A_PASTURE := [2, 4]
const RIM_FENCES := 0.42 ## The share of the parcels' rims that have a fence.
## Kind of wall -> the looks it may have (MapGenerator.wall_looks), and how often.
const WALL_LOOKS := {WallKind.WOOD_FENCE: {"brown_rails": 1.0, "white_boards": 1.0}, WallKind.INTERIOR: {"field_stones": 1.0}, WallKind.LOG_WALL: {"hay_wall": 1.0},
	WallKind.PICKET_FENCE: {"wire": 1.0}}

var _parcels: Array[Dictionary] = [] ## {rect, kind, lying (its rows), floor}
var _cut: Array[Rect2i] = [] ## Parts of fields that are harvested.
var _yard: Frame ## Its front is by the road.
var _boards := "brown_rails" ## What the farm's fences are of, mostly.


func build(c: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	many_fences = true
	_basement_in_shack = c.chance(SHACK_BASEMENT) or layout.get("shack", "") == "corner"
	_basement_done = _basement_in_shack # (then the farmhouse has none)
	_pallets_wanted = [0.4, 1.0, 1.7][option("pallets", Amount.NORMAL)]
	_boards = c.pick(["brown_rails", "white_boards"])
	var whole := Rect2i(0, 0, MapGenerator.width, MapGenerator.height)
	var inner := whole.grow(-3)
	var corner_shack: Frame = null
	_divide(c, whole)
	var tiles := tiles_here()
	_plan_parcels(c)
	_farmyard(c)
	if _is_central():
		if layout.get("shack", "") == "corner": # (before the barns take the corners)
			corner_shack = _shack_in_a_corner(c, inner)
		_outlying(c)
	_parcels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _house_middle.distance_to(a["rect"].get_center()) > _house_middle.distance_to(b["rect"].get_center()))
	var bare_first := func(list: Array) -> Array: # (on a small farm the big things leave the crops their fields)
		if tiles >= 12.0:
			return list
		return list.filter(func(parcel: Dictionary) -> bool: return not CROPS.has(parcel["kind"])) + list.filter(func(parcel: Dictionary) -> bool: return CROPS.has(parcel["kind"]))
	var shack := corner_shack
	if shack == null and layout.get("shack", "") == "corner":
		shack = _shack_in_a_corner(c, inner)
	for parcel: Dictionary in bare_first.call(_parcels):
		if shack:
			break
		shack = _shack(c, parcel["rect"], "W")
	for part in _far_from(_house_middle, inner): # (across a track, if no parcel is big enough)
		if shack == null:
			shack = _shack(c, part, "W")
	var order := _parcels.duplicate()
	c.shuffle(order)
	var mazes := maxi(roundi(tiles * MAZES_A_TILE), 1)
	var least := mazes - 1
	for apart: float in BETWEEN_MAZES:
		for parcel: Dictionary in bare_first.call(order):
			if mazes > 0 and (apart == BETWEEN_MAZES[0] or mazes > least) and _far_enough(parcel["rect"], apart) and _maze(c, parcel["rect"]):
				mazes -= 1
	if MapGenerator.mazes.is_empty():
		for part in _far_from(_house_middle, inner):
			if _maze(c, part):
				break
	_open_spaces(c, inner, maxi(roundi(tiles * MEADOWS_A_TILE), 1))
	for parcel: Dictionary in order:
		_rim_fences(c, parcel["rect"])
	for parcel: Dictionary in order:
		_fill_parcel(c, parcel)
	if not MapGenerator.free_pieces.any(func(piece: Dictionary) -> bool: return (piece.get("look", "") as String).begins_with("strawman")):
		_drop_slanted(c, STRAWMEN[0], inner)
	_by_the_road(c)
	_top_up_pallets(c, PALLETS_A_TILE)
	_thin_vaults(c)
	_fill_wastes(c)
	var sower := RandomNumberGenerator.new() # (the fields of a preset are the same in every match)
	sower.seed = c.rng.randi()
	var by_tile := MapLayouts.tiles_by_kind(layout)
	place_by_match(c)
	place_objectives(c, by_tile)
	ensure_basement(c, by_tile)
	var sown := 0
	for parcel in _parcels:
		if CROPS.has(parcel["kind"]):
			sown += _sow(c, parcel, sower)
	for bare: String in ["stubble", "pasture"]: # (a small farm: these are fields too, there has to be somewhere to hide)
		for parcel in _parcels:
			if parcel["kind"] != bare or sown >= tiles * 1600.0 * LEAST_CROPS:
				continue
			parcel["kind"] = "wheat"
			var picture := "field_wheat" + ("" if parcel["lying"] else "_across")
			if bare == "stubble":
				parcel["floor"]["kind"] = picture
			else: # (under everything that has a floor there already)
				MapGenerator.floors.push_front({"rect": (parcel["rect"] as Rect2i).grow(-1), "kind": picture})
			sown += _sow(c, parcel, sower)


func _shack_in_a_corner(c: MapCanvas, inner: Rect2i) -> Frame:
	var corners := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	c.shuffle(corners)
	for side: int in [24, 30]:
		for corner: Vector2i in corners:
			var size := Vector2i(side, side)
			var shack := _shack(c, Rect2i(inner.position + (inner.size - size) * corner, size), "W")
			if shack:
				return shack
	return null


# --- The land ------------------------------------------------------------------------------------

func _is_central() -> bool:
	return layout.get("farmhouse", "") == "middle"


## The road, the farmyard by it, and the parcels with the tracks between them.
func _divide(c: MapCanvas, whole: Rect2i) -> void:
	var central := _is_central()
	var turns := 0 if central else c.rng.randi_range(0, 3)
	var land := Frame.new(Vector2i.ZERO, whole.size if turns % 2 == 0 else Vector2i(whole.size.y, whole.size.x), turns, c.chance(0.5))
	var yard := YARD if land.size.x >= 150 and land.size.y >= 150 else SMALL_YARD
	if central:
		yard = HOME_YARD
	var road := clampi(roundi(land.size.y * c.rng.randf_range(0.5, 0.62)), yard.y + 5, land.size.y - LEAST_PARCEL - MUD_ROAD - 4)
	if central:
		road = land.size.y / 2 - HOUSE_IN_YARD.y - 13 + yard.y + 1
	var x := c.rng.randi_range(4, mini(land.size.x - yard.x - 4, 4 + land.size.x / 3))
	if x < LEAST_PARCEL + TRACK + 3: # (no room for a parcel beside it)
		x = 4
	if central:
		x = (land.size.x - yard.x) / 2
	_yard = land.inside(Vector2i(x, road - 1 - yard.y), yard)
	var kept := land.rect(Rect2i(x - 3, road - yard.y - 4, yard.x + 6, yard.y + MUD_ROAD + 6)).intersection(whole)
	var spares := func(gone: Dictionary) -> bool: # (the farmyard and the road before it stay)
		return not gone.keys().any(func(unit: Vector2i) -> bool: return Rect2i(unit * HALF_TILE, Vector2i.ONE * HALF_TILE).intersects(kept))
	for attempt in 5:
		if cut_out(c, spares, attempt):
			break
	_way(c, land, Rect2i(0, road, land.size.x, MUD_ROAD))
	var left := 3
	if x > 4:
		_split(c, land, Rect2i(3, 3, x - TRACK - 4, road - 4))
		_way(c, land, Rect2i(x - TRACK - 1, 0, TRACK, road))
		left = x - 1
	var right := x + yard.x + 1
	if land.size.x - 3 - right - TRACK >= LEAST_PARCEL:
		_way(c, land, Rect2i(right, 0, TRACK, road))
		_split(c, land, Rect2i(right + TRACK, 3, land.size.x - 3 - right - TRACK, road - 4))
	else:
		right = land.size.x - 3
	var behind := Rect2i(left, 3, right - left, road - 1 - yard.y - TRACK - 3)
	if behind.size.y >= 12:
		_way(c, land, Rect2i(left, behind.end.y, right - left, TRACK))
		_split(c, land, behind)
	_split(c, land, Rect2i(3, road + MUD_ROAD + 1, land.size.x - 6, land.size.y - road - MUD_ROAD - 4))
	for k in roundi(land.size.x / 9.0): # what wheels and rain left on the road
		var at := Vector2(c.rng.randf_range(4, land.size.x - 4), road + c.rng.randf_range(1.6, MUD_ROAD - 1.6))
		if c.chance(0.55):
			MapGenerator.flats.append({"look": "puddle_%d" % c.rng.randi_range(1, 3), "at": (land.point(at) * Rules.CELL_SIZE).round(), "turn": c.rng.randi_range(0, 3) * PI / 2.0})
		else:
			MapGenerator.flats.append({"look": "ruts_%d" % c.rng.randi_range(1, 2), "at": (land.point(Vector2(at.x, road + MUD_ROAD / 2.0)) * Rules.CELL_SIZE).round(), "turn": land.turned(PI / 2.0)})


## A way of bare earth; nothing stands on it.
func _way(c: MapCanvas, land: Frame, area: Rect2i) -> void:
	var rect := land.rect(area).intersection(Rect2i(0, 0, MapGenerator.width, MapGenerator.height))
	MapGenerator.floors.append({"rect": rect, "kind": "trail"})
	_reserve(c, rect)


## `area` becomes a parcel, or two with a track between them, and so on.
func _split(c: MapCanvas, land: Frame, area: Rect2i, depth := 0) -> void:
	if mini(area.size.x, area.size.y) < 8:
		return
	var lying := area.size.x >= area.size.y
	var long := area.size.x if lying else area.size.y
	if long < LEAST_PARCEL * 2 + TRACK or long <= PARCEL and (area.get_area() < 1300 or c.chance(0.6)):
		for part in MapShape.parts(land.rect(area)):
			if mini(part.size.x, part.size.y) >= 8:
				_parcels.append({"rect": part, "kind": "", "lying": c.chance(0.5)})
		return
	var wide := TRACK if depth == 0 or long > 90 else BALK
	var at := clampi(roundi(long * c.rng.randf_range(0.36, 0.64)), LEAST_PARCEL, long - LEAST_PARCEL - wide)
	var first := Rect2i(area.position, Vector2i(at, area.size.y) if lying else Vector2i(area.size.x, at))
	var step := Vector2i(at, 0) if lying else Vector2i(0, at)
	var across := Vector2i(wide, 0) if lying else Vector2i(0, wide)
	if wide == TRACK: # (it reaches the ways beside the area)
		_way(c, land, Rect2i(area.position + step, Vector2i(TRACK, area.size.y) if lying else Vector2i(area.size.x, TRACK)).grow_individual(
			0 if lying else 1, 1 if lying else 0, 0 if lying else 1, 1 if lying else 0))
	_split(c, land, first, depth + 1)
	_split(c, land, Rect2i(area.position + step + across, area.size - step - across), depth + 1)


## What grows where, and the ground under it. (Before anything with a floor of its own is built.)
func _plan_parcels(c: MapCanvas) -> void:
	c.shuffle(_parcels)
	_parcels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rect"].get_area() / 500 > b["rect"].get_area() / 500)
	for k in _parcels.size():
		var parcel := _parcels[k]
		var rect: Rect2i = parcel["rect"]
		parcel["kind"] = ALWAYS[k] if k < ALWAYS.size() else c.pick_weighted(PARCELS)
		if not CROPS.has(parcel["kind"]) and parcel["kind"] != "stubble":
			continue
		parcel["floor"] = {"rect": rect.grow(-1), "kind": "field_" + parcel["kind"] + ("" if parcel["lying"] else "_across")}
		MapGenerator.floors.append(parcel["floor"])
		if parcel["kind"] == "wheat" and c.chance(PARTLY_CUT) and maxi(rect.size.x, rect.size.y) >= 28:
			var cut := rect.grow(-1)
			var keep := c.rng.randf_range(0.5, 0.7)
			if rect.size.x >= rect.size.y:
				cut.size.x -= roundi(cut.size.x * keep)
			else:
				cut.size.y -= roundi(cut.size.y * keep)
			if c.chance(0.5):
				cut.position = rect.end - Vector2i.ONE - cut.size
			_cut.append(cut)
			MapGenerator.floors.append({"rect": cut, "kind": "field_stubble" + ("" if parcel["lying"] else "_across")})


## Rows of a crop on what is still free of the parcel, with gaps to slip through. How many cells were sown.
func _sow(c: MapCanvas, parcel: Dictionary, rng: RandomNumberGenerator) -> int:
	LoadTick.tick()
	var sown := 0
	var crop: Array = CROPS[parcel["kind"]]
	var area: Rect2i = (parcel["rect"] as Rect2i).grow(-2)
	var along := Vector2i.RIGHT if parcel["lying"] else Vector2i.DOWN
	var side := Vector2i.DOWN if parcel["lying"] else Vector2i.RIGHT
	var long := area.size.x if parcel["lying"] else area.size.y
	var mazes := {}
	for cell in _kept_for_mazes:
		mazes[cell] = true
	MapGenerator.wall_looks.append([parcel["rect"], WallKind.WHEAT, "crop_" + parcel["kind"]])
	for row in range(0, area.size.y if parcel["lying"] else area.size.x, crop[0]):
		var run: Array[Vector2i] = []
		var left := rng.randi_range(3, crop[2])
		for k in long + 1:
			var cell := area.position + side * row + along * k
			var grows := k < long and left > 0 and not mazes.has(cell) and _may_grow(c, cell)
			if grows:
				run.append(cell)
			elif not run.is_empty():
				if run.size() >= 3:
					for at in run:
						c.set_kind(at, WallKind.WHEAT)
					sown += run.size()
				run.clear()
			left -= 1
			if left <= -3:
				left = rng.randi_range(crop[1], crop[2])
	return sown


func _may_grow(c: MapCanvas, cell: Vector2i) -> bool:
	if c.kept_clear.has(cell) or c.touched.has(cell) or _cut.any(func(cut: Rect2i) -> bool: return cut.has_point(cell)):
		return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			if c.get_kind(cell + Vector2i(x, y)) not in [WallKind.EMPTY, WallKind.WHEAT]:
				return false
	return true


## Pastures are open; what more open ground there has to be is wherever there is room.
func _open_spaces(c: MapCanvas, inner: Rect2i, wanted: int) -> void:
	for parcel in _parcels:
		if parcel["kind"] in ["pasture", "stubble"] and MapGenerator.meadows.size() < wanted:
			_meadow(c, (parcel["rect"] as Rect2i).grow(-1).intersection(inner.grow(-6)), MEADOW_SIZES) # (not at the very edge)
	for attempt in 12:
		if not MapGenerator.meadows.is_empty():
			break
		_meadow(c, inner.grow(-6), MEADOW_SIZES)


# --- The farmyard ----------------------------------------------------------------------------------

func _farmyard(c: MapCanvas) -> void:
	var size := _yard.size
	var central := _is_central()
	var house := _yard.inside(HOUSE_IN_YARD if central else Vector2i(2, size.y - 25), HOMESTEAD if central else Vector2i(29, 23), c.chance(0.5))
	_house_at(c, house, "homestead" if central else "ranch")
	_house_middle = house.point(Vector2(house.size) / 2.0)
	var path := Rect2i(house.size.x / 2 - 2, house.size.y - 1, 4, size.y - HOUSE_IN_YARD.y - house.size.y + 2 if central else 5) # from the porch to the road
	MapGenerator.floors.append({"rect": house.rect(path), "kind": "trail"})
	_reserve(c, house.rect(path))
	var place := _yard.rect(Rect2i(Vector2i.ZERO, size))
	if not central:
		_barn(c, _yard.inside(Vector2i(size.x - 24, size.y - 18), Vector2i(22, 14), c.chance(0.5)))
		_stable(c, _yard.inside(Vector2i(size.x - 27, 2), Vector2i(24, 11)))
		_trodden(_yard.point(Vector2(size.x - 20, size.y - 24)), 9)
		_silos(c, _yard.rect(Rect2i(size.x - 32, 13, 32, size.y - 13)), c.rng.randi_range(2, 3))
	_drop(c, "stone_well", place)
	for look: String in [c.pick(TRACTORS), "coop", "outhouse", "hay_wagon", c.pick(["pickup_red", "pickup_green"]), "water_trough", "milk_cans", "wheelbarrow",
			"crates_apples", "crates_pumpkins", "crates_corn", "hay_bale", "barrel", "feed_trough", "doghouse", "chopping_block"]:
		if c.chance(0.72):
			var spot := _drop(c, look, place, 2 if SpriteBank.thing_size(look).x > 2 else 1)
			if look == "coop" and spot.has_area():
				MapGenerator.decor.append(["hens", (Vector2(spot.position) + Vector2(spot.size) / 2.0 + Vector2(0, 3)) * Rules.CELL_SIZE])
	for k in 2:
		_light_post(c, place)
	_forest(c, place, 1, {"oak_large": 1.0, "maple_large": 1.0})
	_filler_pallets(c, place, 1.0)
	_loop(c, c.pick(GYMS).map(func(row: String) -> String: return row.replace("v", "#")), place, 2)


func _silos(c: MapCanvas, area: Rect2i, count: int) -> void:
	var silos := SILOS.duplicate()
	c.shuffle(silos)
	for k in count:
		_drop(c, silos[k], area, 2)


## The buildings of the farm round the house, each in another field, as far from one another as they can be.
func _outlying(c: MapCanvas) -> void:
	var taken: Array[Vector2] = [_house_middle]
	for what: String in OUTLYING:
		var fields := _parcels.duplicate()
		var apart := func(parcel: Dictionary) -> float:
			var middle := Vector2((parcel["rect"] as Rect2i).get_center())
			return taken.map(func(other: Vector2) -> float: return other.distance_to(middle)).min() - maxf(middle.distance_to(_house_middle) - 75.0, 0.0)
		fields.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return apart.call(a) > apart.call(b))
		for parcel: Dictionary in fields:
			var spot := _outbuilding(c, what, (parcel["rect"] as Rect2i).grow(-2))
			if spot.has_area():
				taken.append(Vector2(spot.get_center()))
				break


## Its cells, or none if it has no room in `area`.
func _outbuilding(c: MapCanvas, what: String, area: Rect2i) -> Rect2i:
	if what == "pen":
		return _pen(c, area, true)
	var size: Vector2i = {"barn": Vector2i(26, 16), "stable": Vector2i(24, 11), "shed": Vector2i(9, 7)}[what]
	var frame := _free_frame(c, size, area, 2)
	if frame == null:
		return Rect2i()
	var spot := frame.rect(Rect2i(Vector2i.ZERO, size))
	match what:
		"barn":
			_barn(c, frame, true)
			_silos(c, spot.grow(9).intersection(area), 1)
			_drop(c, c.pick(["hay_wagon", "milk_cans", "crates_corn", "hay_rolls"]), spot.grow(7).intersection(area))
		"stable":
			_stable(c, frame, true)
			_drop(c, c.pick(["water_trough", "cart"]), spot.grow(7).intersection(area))
		"shed":
			_tool_shed(c, frame)
	_trodden(Vector2(spot.get_center()), maxi(spot.size.x, spot.size.y) / 2 + 3)
	_reserve(c, spot.grow(2))
	return spot


## Two gates one can drive through, bales along the walls, a tractor or a heap of hay.
func _barn(c: MapCanvas, frame: Frame, big := false) -> void:
	var room := _log_house(c, frame, BIG_BARN if big else BARN, frame.size.y)
	MapGenerator.floors.append({"rect": room.area, "kind": "straw", "inside": true})
	_reserve(c, frame.rect(Rect2i(8, -2, 4, frame.size.y + 4))) # the way through
	if c.chance(0.7):
		_put(c, frame, c.pick(TRACTORS), Vector2(4.5, 11.5) if big else Vector2(15.5, 5.0))
	else:
		_put(c, frame, "haystack", Vector2(4.0, 11.0) if big else Vector2(15.0, 5.0))
	for look: String in ["hay_blocks", "hay_row", "hay_steps", "workbench", "hay_pair", "hay_bale", "crates_corn", "barrel", "milk_cans", "shelf_small"]:
		if c.chance(0.75):
			_by_the_wall(c, room, look)
	c.place_against_wall(room.area, WallKind.LOCKER)
	for x: float in [5.0, 17.0]:
		_light(frame.point(Vector2(x, 7.0)), WARM, "candle", c)


## Four stalls with straw along a passage, and pens of boards beside it.
func _stable(c: MapCanvas, frame: Frame, big := false) -> void:
	var room := _log_house(c, frame, BIG_STABLE if big else STABLE, frame.size.y)
	MapGenerator.floors.append({"rect": room.area, "kind": "straw", "inside": true})
	_reserve(c, frame.rect(Rect2i(1, 6, 22, 3)))
	for k in STALLS.size():
		var look: String = c.pick_weighted({"water_trough": 1.0, "saddle_rack": 1.0, "feed_trough": 1.4, "hay_bale": 1.2, "hay_blocks": 0.8, "": 0.8})
		if look != "":
			_put(c, frame, look, STALLS[k] + Vector2(0, SpriteBank.thing_size(look).y / 2.0))
	c.place_against_wall(room.area, WallKind.LOCKER)
	for look: String in ["saddle_rack", "barrel", "wheelbarrow"]:
		_by_the_wall(c, room, look)
	for x: float in [6.0, 18.0]:
		_light(frame.point(Vector2(x, 7.0)), WARM, "candle", c)


## The farmhouse is old: iron, enamel, quilts, and horns on the wall.
func _furnish(c: MapCanvas, room: Room) -> void:
	if room.house.get("kind", "") not in ["ranch", "homestead"]:
		super(c, room)
		return
	var middle := Vector2(room.area.position) + Vector2(room.area.size) / 2.0
	var things: Array = []
	match room.letter:
		"p":
			for k in 2:
				_by_the_wall(c, room, "rocking_chair")
			_by_the_wall(c, room, "flower_pots")
			return
		"h":
			things = ["old_clock", "coat_rack", "longhorn"] if room.level == 0 else ["old_clock", "dresser"]
			if room.level == 0:
				_mat(c, room)
		"e":
			things = ["iron_stove", "pump_sink", "sideboard", "crates_apples", "barrel"]
			var before := MapGenerator.free_pieces.size()
			_table(c, room, "farm_table")
			if MapGenerator.free_pieces.size() == before:
				_table(c, room, "plank_table")
		"l":
			var hearth := _by_the_wall(c, room, "fireplace")
			if hearth.has_area():
				var out := Vector2(_open_side(c, hearth))
				var at := Vector2(hearth.position) + Vector2(hearth.size) / 2.0
				MapGenerator.decor.append(["hearth", (at + out * 0.5) * Rules.CELL_SIZE, out])
				_under(c, "cowhide", at + out * 3.6, Vector2.DOWN.angle_to(out), room.area)
			things = ["sofa_rust", "rocking_chair", "longhorn", "gramophone", "rocking_chair", "bookshelf", "piano"]
		"u":
			things = ["washtub", "shelf_small", "milk_cans", "crates_pumpkins", "barrel"]
		"b", "c":
			var bed := _by_the_wall(c, room, "bed_quilt")
			if bed.has_area():
				var out := Vector2(_open_side(c, bed))
				_under(c, "rug_rag_small", Vector2(bed.position) + Vector2(bed.size) / 2.0 + out * 2.6, Vector2.DOWN.angle_to(out), room.area)
			things = ["bed_quilt", "wardrobe", "washtub"] if room.letter == "c" else ["wardrobe", "dresser", "sewing_machine"]
		"a":
			_parlour(c, room)
			things = ["piano", "gramophone", "old_clock", "bookshelf", "sideboard", "longhorn", "globe"]
		"o":
			_study(c, room)
			things = ["bookshelf", "bookshelf", "globe", "old_clock", "longhorn", "bookshelf", "chesterfield_chair"]
		"d":
			_under(c, "rug_persian", middle, 0.0, room.area)
			_table(c, room, "farm_table")
			things = ["sideboard", "old_clock", "sideboard", "flower_pots", "longhorn"]
		"f": # (the bath stands behind the screen)
			var bed := _by_the_wall(c, room, "four_poster", false, Vector2i.UP)
			if bed.has_area():
				_under(c, "rug_persian_small", Vector2(bed.position) + Vector2(bed.size) / 2.0 + Vector2(0, 3), 0.0, room.area)
			var bath := _by_the_wall(c, room, "bathtub", true)
			if bath.has_area():
				var out := Vector2(_open_side(c, bath))
				_centered(c, room, "folding_screen", Vector2(bath.position) + Vector2(bath.size) / 2.0 + out * (Vector2(bath.size).abs().dot(out.abs()) / 2.0 + 0.5), Vector2.DOWN.angle_to(out), 0)
			things = ["fireplace", "wardrobe", "nightstand", "washbasin", "chesterfield_chair", "old_clock", "wardrobe"]
		"j":
			_under(c, "rug_persian", middle, 0.0, room.area)
			_table(c, room, "billiard_table")
			things = ["cue_rack", "chesterfield_small", "sideboard", "trophy", "gun_rack", "longhorn", "gramophone", "chesterfield_chair", "trophy", "wine_rack"]
		"s":
			_centered(c, room, "easel_field", middle + Vector2(-2, 1), 0.0)
			_lay(c, "rug_rag", room.area)
			_by_the_wall(c, room, "telescope", true)
			things = ["paint_table", "canvases", "easel_dusk", "canvases", "bookshelf", "globe", "plant", "canvases"]
		"z":
			_under(c, "rug_railway", middle, 0.0, room.area)
			things = ["bed_quilt", "rocking_horse", "doll_house", "dresser", "bookshelf_small", "carton", "bed_quilt"]
		"t":
			things = ["washtub", "washtub", "dresser", "pump_sink", "shelf_small", "iron_stove"]
		"x":
			things = ["sewing_machine", "sideboard", "gramophone", "rocking_chair", "old_clock", "cartons"]
			_lay(c, "rug_rag", room.area)
	for look: String in things:
		_by_the_wall(c, room, look)
	_light(middle, WARM, "candle" if c.chance(0.5) else "room", c)


## Room to sit round in: a big sofa and two small ones about a low table on a carpet, a chair, the hearth.
func _parlour(c: MapCanvas, room: Room) -> void:
	var middle := Vector2(room.area.get_center()) + Vector2(0.5, 0.5)
	_under(c, "rug_persian", middle, 0.0, room.area)
	_centered(c, room, "coffee_table", middle, 0.0, 0)
	_centered(c, room, "chesterfield", middle + Vector2(0, -4), 0.0, 0)
	_centered(c, room, "chesterfield_small", middle + Vector2(-4, 0), -PI / 2.0, 0)
	_centered(c, room, "chesterfield_small", middle + Vector2(4, 0), PI / 2.0, 0)
	var hearth := _by_the_wall(c, room, "fireplace")
	if hearth.has_area():
		var out := Vector2(_open_side(c, hearth))
		MapGenerator.decor.append(["hearth", (Vector2(hearth.position) + Vector2(hearth.size) / 2.0 + out * 0.5) * Rules.CELL_SIZE, out])
	var lamp := _by_the_wall(c, room, "standing_lamp", true)
	if lamp.has_area():
		_light(Vector2(lamp.position) + Vector2(0.5, 0.5), WARM, "candle", c)


## A desk in the middle, a chair behind it.
func _study(c: MapCanvas, room: Room) -> void:
	var middle := Vector2(room.area.get_center()) + Vector2(0.5, 0.5)
	_under(c, "rug_persian_small", middle, 0.0, room.area)
	_centered(c, room, "writing_desk", middle, 0.0)


# --- The fields --------------------------------------------------------------------------------------

func _gym_walls() -> Dictionary:
	return {WallKind.WOOD_FENCE: 2.0, WallKind.LOG_WALL: 2.0, WallKind.INTERIOR: 1.4}


## A loop is of hay, boards or stones.
func _loop(c: MapCanvas, rows: Array, area: Rect2i, margin: int, slanted := [], corners := []) -> bool:
	if not super(c, rows, area, margin, slanted, corners):
		return false
	for wall: int in _gym_walls():
		_dress_walls(c, _last_spot, wall)
	return true


func _dress_walls(c: MapCanvas, area: Rect2i, wall: int) -> void:
	var look: String = c.pick_weighted(WALL_LOOKS[wall])
	MapGenerator.wall_looks.append([area, wall, look if wall != WallKind.WOOD_FENCE or c.chance(0.35) else _boards])


## Fences along the rim of a parcel, with ways in between; a pallet in some.
func _rim_fences(c: MapCanvas, parcel: Rect2i) -> void:
	var kind: int = c.pick_weighted({WallKind.WOOD_FENCE: 2.4, WallKind.INTERIOR: 1.3, WallKind.PICKET_FENCE: 0.7})
	for turns in 4:
		var frame := Frame.new(parcel.position, parcel.size if turns % 2 == 0 else Vector2i(parcel.size.y, parcel.size.x), turns)
		var x := c.rng.randi_range(1, 6)
		while x < frame.size.x - 7:
			var length := mini(c.rng.randi_range(4, 5) if kind == WallKind.PICKET_FENCE else c.rng.randi_range(8, 15), frame.size.x - 1 - x)
			if c.chance(RIM_FENCES):
				_fence_line(c, frame, Vector2i(x, frame.size.y - 2), Vector2i.RIGHT, length, kind, "pallet" if length >= 8 and c.chance(0.45 * _pallets_wanted) else "none")
			x += length + c.rng.randi_range(5, 9)
	_dress_walls(c, parcel, kind)


func _fill_parcel(c: MapCanvas, parcel: Dictionary) -> void:
	var rect: Rect2i = (parcel["rect"] as Rect2i).grow(-2)
	var tiles := rect.get_area() / 1000.0
	match parcel["kind"]:
		"garden":
			for k in clampi(roundi(tiles * 2.0), 1, 4):
				_vegetable_beds(c, rect)
			var spot := _free_frame(c, Vector2i(9, 7), rect, 2)
			if spot:
				_tool_shed(c, spot)
			for look: String in ["compost", "wheelbarrow", "crates_pumpkins", "barrel", c.pick(STRAWMEN)]:
				if c.chance(0.7):
					_drop(c, look, rect)
			_gym(c, rect)
		"pasture":
			if _glades == 0 and option("hills", Amount.NORMAL) != Amount.FEW or option("hills", Amount.NORMAL) == Amount.MANY:
				if _structure(c, c.pick(HILLS), rect):
					_glades += 1
			_pen(c, rect)
			_forest(c, rect, c.rng.randi_range(TREES_ON_A_PASTURE[0], TREES_ON_A_PASTURE[1]), FARM_TREES)
			for look: String in ["water_trough", "feed_trough", "hay_roll", "haystack_small"]:
				if c.chance(0.6):
					_drop(c, look, rect)
			_gym(c, rect)
			if c.chance(0.5):
				_rock(c, c.pick([Vector2i(3, 2), Vector2i(4, 3)]), rect, WallKind.LOW_ROCK)
			if c.chance(0.5):
				_bush(c, rect)
		"stubble":
			_harvest(c, rect, tiles)
			_gym(c, rect)
		_:
			for cut in _cut:
				if cut.intersects(rect):
					_harvest(c, cut.grow(-1), cut.get_area() / 1000.0)
			if c.chance(0.55):
				_gym(c, rect)
			for k in 1 if c.chance(0.6) else 2:
				_drop_slanted(c, c.pick(STRAWMEN), rect)
			if parcel["kind"] == "wheat" and c.chance(0.5):
				_drop_slanted(c, c.pick(COMBINES), rect)
			elif c.chance(0.4):
				_drop_slanted(c, c.pick(TRACTORS), rect)
			if c.chance(0.4):
				_drop(c, c.pick(["crates_corn", "hay_roll", "haystack_small", "stump_wide"]), rect)
	_filler_pallets(c, rect, 0.5)
	if _glades == 0 and option("hills", Amount.NORMAL) != Amount.FEW and _structure(c, c.pick(HILLS), rect):
		_glades += 1


## What lies on a harvested field: bales of every shape, stacks, the machines that made them.
func _harvest(c: MapCanvas, rect: Rect2i, tiles: float) -> void:
	if c.chance(0.7):
		_drop_slanted(c, c.pick(["baler_red", "baler_green", "hay_wagon"]), rect)
	if c.chance(0.5):
		_drop_slanted(c, c.pick(TRACTORS + COMBINES), rect)
	for k in clampi(roundi(tiles * 1.4), 1, 3):
		_drop(c, c.pick_weighted(STACKS), rect)
	for k in clampi(roundi(tiles * 6.0), 2, 9):
		_drop_slanted(c, c.pick_weighted(BALES), rect)


## A pen: boards round it, a wide way in on one side, a pallet in another, a vault if asked for. Its cells, or none.
func _pen(c: MapCanvas, area: Rect2i, vault := false) -> Rect2i:
	for size: Vector2i in [Vector2i(16, 12), Vector2i(13, 10)]:
		var frame := _free_frame(c, size, area, 1)
		if frame == null:
			continue
		var at := size.x / 2 - 1
		for x in size.x:
			c.set_kind(frame.cell(Vector2i(x, 0)), WallKind.PALLET if x >= at and x < at + 3 else WallKind.WOOD_FENCE)
			if x < 3 or x > 7:
				c.set_kind(frame.cell(Vector2i(x, size.y - 1)), WallKind.WOOD_FENCE)
		for y in range(1, size.y - 1):
			c.set_kind(frame.cell(Vector2i(0, y)), WallKind.FENCE_VAULT if vault and y in [4, 5] else WallKind.WOOD_FENCE)
			if y < 3 or y > 6:
				c.set_kind(frame.cell(Vector2i(size.x - 1, y)), WallKind.WOOD_FENCE)
		c.keep_clear(frame.point(Vector2(at + 1.5, 0.5)) * Rules.CELL_SIZE, Vector2(frame.way(Vector2.RIGHT)), Rules.CELL_SIZE * 1.5)
		MapGenerator.wall_looks.push_front([frame.rect(Rect2i(Vector2i.ZERO, size)), WallKind.WOOD_FENCE, _boards]) # (before that of the parcel)
		_put(c, frame, c.pick(["water_trough", "hay_blocks", "feed_trough"]), Vector2(5.0, 4.0))
		return frame.rect(Rect2i(Vector2i.ZERO, size))
	return Rect2i()


func _tool_shed(c: MapCanvas, frame: Frame) -> void:
	var room := _log_house(c, frame, HUT, 7)
	for look: String in ["shelf_small", "workbench", "barrel", "crates_corn"]:
		_by_the_wall(c, room, look)
	c.place_against_wall(room.area, WallKind.LOCKER)
	_light(Vector2(room.area.position) + Vector2(room.area.size) / 2.0, WARM, "candle", c)
	_reserve(c, frame.rect(Rect2i(Vector2i.ZERO, frame.size)).grow(1))


## Machines left at the edge of the fields, wherever there is a place by a way.
func _by_the_road(c: MapCanvas) -> void:
	for parcel in _parcels:
		if c.chance(0.45):
			_drop(c, c.pick(IMPLEMENTS), parcel["rect"].grow(-2))


## A pallet between two heaps of bales.
func _structure(c: MapCanvas, name: String, area: Rect2i, margin := 2) -> bool:
	if name != "filler_pallet" or c.chance(0.08):
		return super(c, name, area, margin)
	var left: String = c.pick(["hay_blocks", "hay_blocks", "hay_pair", "haystack_small"])
	var right: String = c.pick(["hay_blocks", "hay_pair", "haystack_small"])
	var first := SpriteBank.thing_size(left)
	var second := SpriteBank.thing_size(right)
	var size := Vector2i(first.x + 3 + second.x, 3)
	var frame := _free_frame(c, size, area, 1)
	if frame == null:
		return false
	_put(c, frame, left, Vector2(first.x / 2.0, 1.5 if first.y % 2 == 1 else 1.0))
	_put(c, frame, right, Vector2(size.x - second.x / 2.0, 1.5 if second.y % 2 == 1 else 1.0))
	c.fill(frame.rect(Rect2i(first.x, 1, 3, 1)), WallKind.PALLET)
	c.keep_clear(frame.point(Vector2(first.x + 1.5, 1.5)) * Rules.CELL_SIZE, Vector2(frame.way(Vector2.RIGHT)), Rules.CELL_SIZE * 1.5)
	return true


func _plug(c: MapCanvas, middle: Vector2i) -> void:
	var places := MapPieces.rect_cells(Rect2i(middle - Vector2i.ONE * 13, Vector2i.ONE * 26).intersection(Rect2i(3, 3, MapGenerator.width - 8, MapGenerator.height - 8)))
	places.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
	for cell in places:
		var spot := Rect2i(cell, Vector2i(2, 2))
		if c.is_empty(spot.grow(1)):
			MapGenerator.add_thing(c, "hay_end", Vector2(cell + Vector2i.ONE) * Rules.CELL_SIZE)
			return


func _fill_waste(c: MapCanvas, area: Rect2i, round: int) -> void:
	match c.rng.randi_range(0, 4) if round == 0 else 5:
		0:
			_gym(c, area)
		1:
			_filler_pallets(c, area, 1.0)
		2:
			_drop_slanted(c, c.pick_weighted(STACKS), area)
		3:
			_drop_slanted(c, c.pick(IMPLEMENTS), area)
		4:
			_drop_slanted(c, c.pick(TRACTORS), area)
		_:
			_drop_slanted(c, c.pick_weighted(BALES), area)


func _trees(c: MapCanvas, area: Rect2i, count: int) -> void:
	_forest(c, area, count, FARM_TREES)


func _grove(_c: MapCanvas, _cell: Vector2i) -> String:
	return "oak"
