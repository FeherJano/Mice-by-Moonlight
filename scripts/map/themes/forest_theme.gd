class_name ForestTheme
extends SuburbTheme
## Erdő (forest): a fixed preset. Every tile always holds the same kind of piece
## (the preset's rows say which): only which of its variants, and the way it faces,
## change from match to match, and a few trees and bushes around it. So one learns
## where the loops, vaults, pallets and lockers are. Generators and hooks spawn
## only on the places the pieces mark ('%', '^'), spread evenly (MapTheme).
##
## Tile kinds in the preset's rows:
##   M  the cabin (main building): a two-storey log cabin, generator by the
##      fireplace, stairs up to the loft whose windows look down on the clearing
##   S  the shack (log walls), with the stairs to the basement
##   j  a wooden-fence "jungle gym": a vault and a pallet
##   l  log piles in two lines with a pallet each
##   r  rocks with a pallet between two of them
##   h  a hut (viskó): log walls, a window to vault, a locker, a pallet outside
##   f  dense trees, no loop
##   o  a clearing
##   d  a small hill (MapHill) with something on it
##
## The pieces are map scenes made in the Godot editor (MapScene, maps/pine_hollow/):
## open them there to change them. Each tile's piece stands in the tile's middle,
## turned and mirrored at random; the cabin and the shack as the preset says.
const SCENES := "res://maps/pine_hollow/"
const TILE_PIECES := {
	"j": ["jungle_a", "jungle_b"], "l": ["logs"], "r": ["rocks"], "h": ["hut_a", "hut_b"], "f": ["dense"], "o": ["clearing", "pond"],
	"d": HILLS,
}
const TREES_PER_TILE := {"j": 3, "l": 3, "r": 3, "h": 3, "f": 4, "o": 2, "d": 2}


## The shack in the middle of its tile, turned as the preset says.
func build_shack(c: MapCanvas, area: Rect2i) -> void:
	var scene := c.open_scene(SCENES + "shack.tscn", layout.get("shack_turns", 0))
	var origin := area.get_center() - scene.size_cells / 2
	c.stamp_scene(scene, origin)
	var spot := Rect2i(origin + Vector2i(6, 6), Vector2i(13, 13)) # the shed in the middle of the scene
	c.mark_indoor(spot.grow(-1))
	if not c.has_basement():
		# Stairs down by a corner, along walls without a door or the
		# window (the basement's furniture makes way).
		var stairs := c.place_corner_stairs(spot, [0, 1, 2, 3], true, true)
		if not stairs.is_empty():
			c.request_level("basement", spot, stairs, MapCanvas.basement_footprint(stairs))


func build(canvas: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	var tiles := MapLayouts.tiles_by_kind(layout)
	for tile: Vector2i in tiles.get(".", []):
		canvas.fill(MapLayouts.tile_rect(tile), WallKind.BORDER)
	if tiles.has("M"):
		build_main_building(canvas, MapLayouts.region_rect(tiles["M"]))
	for tile: Vector2i in tiles.get("S", []):
		build_shack(canvas, MapLayouts.tile_rect(tile))
	for kind: String in TILE_PIECES:
		for tile: Vector2i in tiles.get(kind, []):
			var inner := MapLayouts.tile_rect(tile).grow(-TILE_MARGIN)
			_place_scene(canvas, canvas.pick(TILE_PIECES[kind]), inner)
			_trees(canvas, inner, TREES_PER_TILE[kind])
			_bush(canvas, inner)
	place_objectives(canvas, tiles)
	ensure_basement(canvas, tiles)


## Piece `name` in the middle of `area`, turned and mirrored at random.
func _place_scene(c: MapCanvas, name: String, area: Rect2i) -> void:
	var turns := c.rng.randi_range(0, 3)
	var scene := c.open_scene((SCENES if name not in HILLS else HILL_SCENES) + name + ".tscn", turns, c.chance(0.5))
	var origin := area.get_center() - scene.size_cells / 2
	c.stamp_scene(scene, origin)
	for child in scene.get_children(): # no tree before a hook or a generator
		if child is MapMarker and child.is_free():
			c.keep_clear(Vector2(origin) * Rules.CELL_SIZE + child.position, Vector2.RIGHT.rotated(child.rotation), Rules.CELL_SIZE, 3.0)


func build_main_building(c: MapCanvas, area: Rect2i) -> void:
	var turns: int = layout.get("main_turns", 0)
	var mirror: bool = layout.get("main_mirror", false)
	var cabin := c.open_scene(SCENES + "cabin.tscn", turns, mirror)
	var rect := Rect2i(area.get_center() - cabin.size_cells / 2, cabin.size_cells)
	for stairs: Dictionary in c.stamp_scene(cabin, rect.position):
		if stairs["leads_to"] == "upper" and stairs["upper"]:
			c.request_level("upper", rect, stairs["shape"], rect, stairs["upper"])
	# A wood pile by the cabin.
	c.place_rect(Vector2i(2, 5), Rect2i(rect.position - Vector2i(6, 0), Vector2i(5, rect.size.y)).intersection(area), WallKind.LOG_PILE, 1)


func filler_kind() -> int:
	return WallKind.TREE
