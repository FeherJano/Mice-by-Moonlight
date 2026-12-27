class_name SpriteBank
extends RefCounted
## The pixel-art sprites (made by tools/make_sprites.py, described by
## assets/sprites/sprites.json), loaded on first use.
## - tiles/<kind>.png: 4 x 4 atlas of 16 px tiles, one per way a wall or terrain
##   cell joins its neighbours (N 1 + E 2 + S 4 + W 8); fills/<kind>.png: the
##   kind's pattern for diagonal walls.
## - objects/<name>.png: square frames side by side, facing south, west, north, east.
## - cars/car_WxL.png: cars W cells wide and L long, the same 4 directions.
## - trees/canopy_N.png: a tree's crown over N x N trunk cells.
## - indoor/<building>/ and outdoor/<style>/: tiles, fills, cars, trees and so on of an indoor map's
##   kind of building or of an outdoor map's style, drawn instead of the ordinary ones on such a map
##   (MapGenerator.look(); tools/indoor_sprites.py, tools/outdoor_sprites.py).
## - ground/*.png: grass detail (tinted by the ground colour), wood floor,
##   asphalt, paving (64 x 64, repeated).
## - characters/<role>_<animation>.png: 8 rows (east, south-east ... north-east,
##   clockwise) of 4 frames (poses in motion: as many as the sheet is wide).
## - things/<name>.png: things with a picture of their own, in one frame facing south, and what
##   lies flat on the ground (tools/suburb_sprites.py); things.json: their sizes and hitboxes.
## - motion/<name>.png: moving parts (doors, lids), see draw_part().

const ROOT := "res://assets/sprites/"
const TILE := 16

static var _cache := {}
static var _meta := {}
static var _hitboxes := {}
static var _things := {}
static var _own := {} # "indoor", "outdoor" -> the hitboxes.json there


static func texture(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(ROOT + path) if ResourceLoader.exists(ROOT + path) else null
	return _cache[path]


## Loads every picture of the characters (in the furs worn in this match: `worn`, the "looks" of Network.players) and the moving parts now: one loaded only when somebody first swings,
## vaults or falls would hold the game up at just that moment.
static func warm_up(worn: Array) -> void:
	var folders := ["characters/", "characters/blood1/", "characters/blood2/", "motion/"]
	for looks: Dictionary in worn: # (Network itself is out of reach of the tests that run without autoloads)
		for role: int in looks:
			var skin := Skins.folder(role, looks[role])
			if skin != "" and "characters/%s/" % skin not in folders:
				folders.append("characters/%s/" % skin)
	for folder: String in folders:
		for file in ResourceLoader.list_directory(ROOT + folder):
			if file.ends_with(".png"):
				LoadTick.tick()
				texture(folder + file)


static func meta() -> Dictionary:
	if _meta.is_empty():
		var file := FileAccess.open(ROOT + "sprites.json", FileAccess.READ)
		if file:
			_meta = JSON.parse_string(file.get_as_text())
	return _meta


## `path` as it looks on the current map, if its building or style has a picture of its own.
static func skinned(path: String) -> Texture2D:
	var look := MapGenerator.look()
	if look != "":
		var own := texture(look + "/" + path)
		if own:
			return own
	return texture(path)


## The big things of the current map's building or style ("sizes", "cars" and "trees" as in
## hitboxes()), or {}.
static func _big_things() -> Dictionary:
	var look := MapGenerator.look()
	if look == "":
		return {}
	var folder := look.get_slice("/", 0)
	if not _own.has(folder):
		var file := FileAccess.open(ROOT + folder + "/hitboxes.json", FileAccess.READ)
		_own[folder] = JSON.parse_string(file.get_as_text()) if file else {}
	return _own[folder].get(look.get_slice("/", 1), {})


## The solid pixels of every sprite as rectangles (hitboxes.json, written by
## make_sprites.py with the sprites): what one bumps into is what one sees.
static func hitboxes() -> Dictionary:
	if _hitboxes.is_empty():
		var file := FileAccess.open(ROOT + "hitboxes.json", FileAccess.READ)
		if file:
			_hitboxes = JSON.parse_string(file.get_as_text())
	return _hitboxes


## What things.json says of the thing `look`: {size: [across, deep] (cells), solid: its solid
## pixels from its middle, tall: one can't look over it, flat: it only lies there}.
static func thing(look: String) -> Dictionary:
	if _things.is_empty():
		var file := FileAccess.open(ROOT + "things/things.json", FileAccess.READ)
		if file:
			_things = JSON.parse_string(file.get_as_text())
	return _things.get(look, {})


## Every name of a thing that begins with `start`.
static func things(start: String) -> Array:
	thing("")
	return _things.keys().filter(func(look: String) -> bool: return look.begins_with(start))


static func thing_size(look: String) -> Vector2i:
	var size: Array = thing(look).get("size", [1, 1])
	return Vector2i(int(size[0]), int(size[1]))


static func thing_rects(look: String) -> Array[Rect2]:
	return _rects(thing(look).get("solid", []), Vector2.ZERO)


static func draw_thing(target: CanvasItem, look: String, center: Vector2, rotation: float, modulate := Color.WHITE) -> void:
	var picture := texture("things/%s.png" % look)
	if picture == null:
		return
	target.draw_set_transform(center, rotation)
	target.draw_texture(picture, -Vector2(picture.get_size()) / 2.0, modulate)
	target.draw_set_transform(Vector2.ZERO)


static func _rects(list: Array, offset: Vector2, scale := 1.0) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for r: Array in list:
		rects.append(Rect2(offset + Vector2(r[0], r[1]) * scale, Vector2(r[2], r[3]) * scale))
	return rects


## The solid rectangles of a wall or terrain tile (joined like `mask`) whose top
## left corner is at `origin`; empty if the kind has no tile.
static func tile_rects(kind: int, mask: int, origin: Vector2) -> Array[Rect2]:
	var tiles: Dictionary = hitboxes().get("tiles", {})
	if not tiles.has(kind_file(kind)):
		return []
	return _rects(tiles[kind_file(kind)][mask], origin)


## The solid rectangles of object `name` facing `facing`, its frame centred on `center`.
static func object_rects(name: String, center: Vector2, facing: Vector2i) -> Array[Rect2]:
	var frames: Array = hitboxes().get("objects", {}).get(name, [])
	return _rects(frames[object_frame(facing)], center) if not frames.is_empty() else []


## The solid rectangles of the car drawn in `rect` (cells), facing `facing`.
static func car_rects(rect: Rect2i, facing: Vector2i) -> Array[Rect2]:
	var choice := car_choice(rect)
	var name := "%dx%d" % choice[0]
	var frames: Array = _big_things().get("cars", {}).get(name, hitboxes().get("cars", {}).get(name, []))
	if frames.is_empty():
		return []
	var center := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * TILE
	return _rects(frames[object_frame(facing)], center, choice[1])


## The solid rectangles of the crown of the tree filling `rect` (cells).
static func canopy_rects(rect: Rect2i) -> Array[Rect2]:
	var cells := clampi(maxi(rect.size.x, rect.size.y), 1, 4)
	var center := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * TILE
	return _rects(_big_things().get("trees", hitboxes().get("trees", {})).get(str(cells), []), center)


static func kind_file(kind: int) -> String:
	return WallKind.name_of(kind).replace(" ", "_").replace("-", "_")


## The tile atlas of a wall or terrain kind, or null if it has none.
static func tiles(kind: int) -> Texture2D:
	return skinned("tiles/%s.png" % kind_file(kind))


static func fill(kind: int) -> Texture2D:
	return skinned("fills/%s.png" % kind_file(kind))


## The pattern of the wall `segment` (MapWalls): that of its kind, or its own (MapGenerator.wall_looks).
static func fill_of(segment: Dictionary) -> Texture2D:
	if not MapGenerator.wall_looks.is_empty() and not segment["cells"].is_empty():
		var look := MapGenerator.wall_look(segment["kind"], segment["cells"][segment["cells"].size() / 2])
		if look != "":
			return texture("fills/%s.png" % look)
	return fill(segment["kind"])


static func tile_region(mask: int) -> Rect2:
	return Rect2((mask % 4) * TILE, (mask / 4) * TILE, TILE, TILE)


## Frame index of a facing for object sheets: south 0, west 1, north 2, east 3.
static func object_frame(facing: Vector2i) -> int:
	if facing == Vector2i.LEFT:
		return 1
	if facing == Vector2i.UP:
		return 2
	if facing == Vector2i.RIGHT:
		return 3
	return 0


## Draws object `name` facing `facing`, its square frame centred on `center`.
static func draw_object(target: CanvasItem, name: String, center: Vector2, facing: Vector2i, modulate := Color.WHITE) -> void:
	var sheet := skinned("objects/%s.png" % name)
	if sheet == null:
		return
	var side := float(sheet.get_height())
	target.draw_texture_rect_region(sheet, Rect2(center - Vector2.ONE * side / 2.0, Vector2.ONE * side),
		Rect2(object_frame(facing) * side, 0.0, side, side), modulate)


## Draws a moving part (motion/<name>.png: a row per stage, a column per facing) at
## `stage`, its square frame centred on `center`.
static func draw_part(target: CanvasItem, name: String, stage: int, center: Vector2, facing: Vector2i) -> void:
	var sheet := texture("motion/%s.png" % name)
	if sheet == null:
		return
	var side := sheet.get_width() / 4.0
	target.draw_texture_rect_region(sheet, Rect2(center - Vector2.ONE * side / 2.0, Vector2.ONE * side),
		Rect2(object_frame(facing) * side, stage * side, side, side))


## Draws a car filling `rect` (cells, the long side along it), facing `facing`.
static func draw_car(target: CanvasItem, rect: Rect2i, facing: Vector2i) -> void:
	var choice := car_choice(rect)
	var best: Array = choice[0]
	var sheet := skinned("cars/car_%dx%d.png" % best)
	if sheet == null:
		return
	var side := float(sheet.get_height())
	var scale: float = choice[1]
	var center := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * TILE
	target.draw_texture_rect_region(sheet, Rect2(center - Vector2.ONE * side * scale / 2.0, Vector2.ONE * side * scale),
		Rect2(object_frame(facing) * side, 0.0, side, side))


## Which car sprite draws a car filling `rect` (cells): [[wide, long], scale].
static func car_choice(rect: Rect2i) -> Array:
	var wide := clampi(mini(rect.size.x, rect.size.y), 2, 4 if MapGenerator.style == "" else 8)
	var long := maxi(rect.size.x, rect.size.y)
	var best := [3, 6]
	var best_gap := 1000
	var sizes: Array = _big_things().get("sizes", meta().get("cars", []))
	if sizes.all(func(size: Array) -> bool: return int(size[0]) != wide): # (a building has only a few)
		sizes = meta().get("cars", [])
	for size: Array in sizes:
		if int(size[0]) == wide and absi(int(size[1]) - long) < best_gap:
			best = [int(size[0]), int(size[1])]
			best_gap = absi(int(size[1]) - long)
	return [best, float(long) / best[1]]


## Draws a tree's crown filling `rect` (cells).
static func draw_canopy(target: CanvasItem, rect: Rect2i) -> void:
	var cells := clampi(maxi(rect.size.x, rect.size.y), 1, 4)
	var crown := skinned("trees/canopy_%d.png" % cells)
	if crown == null:
		return
	var center := (Vector2(rect.position) + Vector2(rect.size) / 2.0) * TILE
	var size := Vector2(crown.get_size())
	target.draw_texture_rect(crown, Rect2(center - size / 2.0, size), false)


## A character's sheet for `animation` ("walk", "run", "crouch", "crawl"), in the fur `skin` (Skins.folder()).
static func character(role_name: String, animation: String, skin := "") -> Texture2D:
	return texture("characters/%s%s_%s.png" % [skin + "/" if skin != "" else "", role_name, animation])


## Row of a facing in a character sheet: east 0, then clockwise in steps of 45 degrees.
static func character_row(facing: Vector2) -> int:
	return posmod(roundi(facing.angle() / (PI / 4.0)), 8)
