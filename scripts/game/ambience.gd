class_name Ambience
extends Node2D
## The life of the map that nobody plays: birds, frogs, crickets, moths round the lamp
## posts, falling leaves, ants, a dripping tap, an owl (Critter), and the wind that goes
## through the hedges now and then. Only for show, on each peer by itself:
##
## - nothing here has a body, hides anyone, is sent over the network or is known to the
##   bots, and no rule looks at it;
## - it lies under the fog like the ground, and it only minds the characters this peer
##   sees: a bird that flies up never gives away someone hidden;
## - its sounds are quiet, are heard only close by (HEARING), and none is like a sound of
##   the match. Settings: World sounds.
##
## Where what lives follows from the map (find()), so a map always has the same.

const BLOCK := 8 ## Cells: a square of the map this big gets up to PER_BLOCK of them.
const PER_BLOCK := 2
const REACH := 860.0 ## Pixels from the middle of the view: further away they stand still.
## How likely a place stays empty, on the same scale as COMMON.
const NOBODY := 5.0
const STEP := 1.0 / 30.0 ## Seconds between two moves: enough for such small things, and cheap.
const HEARING := 15.0 ## Cells.
const VOICES := 4 ## Sounds at the same time, at most.
const GUST_EVERY := [14.0, 30.0] ## Seconds between two gusts.
const GUST_TIME := 4.5
## How likely each kind is taken where it could live, against the others there.
const COMMON := {Critter.Kind.BIRD: 1.6, Critter.Kind.FROG: 6.0, Critter.Kind.GRASSHOPPER: 3.0, Critter.Kind.FIREFLIES: 3.0,
	Critter.Kind.BEETLE: 1.0, Critter.Kind.SPIDER: 2.0, Critter.Kind.PAPER: 0.9, Critter.Kind.ANTS: 2.0,
	Critter.Kind.DRIP: 1.5, Critter.Kind.RIPPLES: 6.0}
## What does not live in a style (MapGenerator.style).
const NOT_IN := {"snow": [Critter.Kind.FROG, Critter.Kind.GRASSHOPPER, Critter.Kind.FIREFLIES, Critter.Kind.BEETLE, Critter.Kind.ANTS,
	Critter.Kind.RIPPLES, Critter.Kind.LEAVES, Critter.Kind.FLIES, Critter.Kind.MOTHS]}
## What a theme asks for (MapGenerator.decor).
const DECOR := {"hens": [Critter.Kind.HEN, Critter.Kind.HEN, Critter.Kind.HEN, Critter.Kind.HEN], "crows": [Critter.Kind.BIRD, Critter.Kind.BIRD, Critter.Kind.BIRD],
	"bats": [Critter.Kind.BATS]}
const SOUNDS := {
	"chirp": preload("res://assets/sounds/amb_chirp.wav"),
	"flutter": preload("res://assets/sounds/amb_flutter.wav"),
	"croak": preload("res://assets/sounds/amb_croak.wav"),
	"cricket": preload("res://assets/sounds/amb_cricket.wav"),
	"plop": preload("res://assets/sounds/amb_plop.wav"),
	"drip": preload("res://assets/sounds/amb_drip.wav"),
	"buzz": preload("res://assets/sounds/amb_buzz.wav"),
	"owl": preload("res://assets/sounds/amb_owl.wav"),
	"rustle": preload("res://assets/sounds/amb_rustle.wav"),
	"wind": preload("res://assets/sounds/amb_wind.wav"),
	"cluck": preload("res://assets/sounds/amb_cluck.wav"),
	# Of MapLife:
	"fire": preload("res://assets/sounds/amb_fire.wav"),
	"creak": preload("res://assets/sounds/amb_creak.wav"),
	"flap": preload("res://assets/sounds/amb_flap.wav"),
	"zap": preload("res://assets/sounds/amb_zap.wav"),
	"hiss": preload("res://assets/sounds/amb_hiss.wav"),
	"clank": preload("res://assets/sounds/amb_clank.wav"),
	"bell": preload("res://assets/sounds/amb_bell.wav"),
	"tune": preload("res://assets/sounds/amb_tune.wav"),
	"moan": preload("res://assets/sounds/amb_moan.wav"),
}
const FOREST_LOUDNESS := -20.0 ## dB, of the forest that goes on under everything.
const LOUDNESS := {"chirp": -20.0, "flutter": -20.0, "croak": -18.0, "cricket": -24.0, "plop": -33.0, "drip": -33.0,
	"buzz": -26.0, "owl": -17.0, "rustle": -24.0, "wind": -24.0, "cluck": -22.0, "fire": -20.0, "creak": -24.0, "flap": -22.0,
	"zap": -25.0, "hiss": -28.0, "clank": -27.0, "bell": -28.0, "tune": -24.0, "moan": -19.0}

var characters: Node
var world: WorldMap
var fog: FogOfWar
var critters: Array[Critter] = []
## How hard the wind blows now, 0..1.
var wind := 0.0
var voices := 0 ## Sounds that play now.
var played := {} ## sound -> how often it was played, for tests

var _forest := AudioStreamPlayer.new()
var _near: Array[Critter] = []
var _shown := [[], [], []] # those in the view, by the layer they are drawn on: ground, air, crowns
var _blank := [true, true, true] # nothing is drawn on that layer now
var _waited := 0.0 # seconds since the last move
const AROUND: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

var _until_sorted := 0.0
var _until_gust := 6.0
var _gust := 0.0 # seconds left of this one
var _sheet: Texture2D
var _air: Node2D # over the characters
var _crowns: Node2D # over the trees that stick out of the fog


func _ready() -> void:
	_sheet = SpriteBank.texture("ambient/critters.png")
	critters = find(world)
	for critter in critters:
		if critter.kind == Critter.Kind.HEN:
			critter.solid = _is_solid
	var forest: AudioStreamOggVorbis = load("res://assets/sounds/%s.ogg" % ("amb_forest" if MapGenerator.building == "" else "amb_indoor"))
	forest.loop = true
	_forest.stream = forest
	add_child(_forest)
	_play_forest()


## As loud as the settings say, which may change during a match.
func _play_forest() -> void:
	var wanted := Settings.world_sounds > 0 and MapGenerator.style != "snow" # (nothing sings there: only the wind)
	_forest.volume_db = FOREST_LOUDNESS + linear_to_db(maxf(Settings.strength(Settings.world_sounds), 0.001))
	if wanted != _forest.playing:
		_forest.playing = wanted


## Sets the layer in the air over the characters, and the one in the tree tops over the fog.
func add_layers(parent: Node, over: Node) -> void:
	_air = Node2D.new()
	_air.name = "AmbienceAir"
	_air.draw.connect(func() -> void: _draw_on(_air, 1))
	parent.add_child(_air)
	parent.move_child(_air, over.get_index() + 1)
	_crowns = Node2D.new()
	_crowns.name = "AmbienceCrowns"
	_crowns.z_index = fog.z_index
	_crowns.draw.connect(func() -> void: _draw_on(_crowns, 2))
	parent.add_child(_crowns)
	parent.move_child(_crowns, fog.get_index() + 1)


func _exit_tree() -> void:
	SoftWalls.material().set_shader_parameter("wind", 0.0)


func _process(frame: float) -> void:
	_waited += frame
	if _waited < STEP:
		return
	var delta := minf(_waited, 0.25)
	_waited = 0.0
	_blow(delta)
	_until_sorted -= delta
	if _until_sorted <= 0.0:
		_until_sorted = 0.4
		_sort_out()
		_play_forest()
	var seen := _seen()
	for one: Array in seen: # over a flower bed
		if world.trample(Vector2i((one[0] / Rules.CELL_SIZE).floor())):
			say("rustle", one[0])
	var in_view := view()
	_shown = [[], [], []]
	for critter in _near:
		var near := INF
		var nearest := Vector2.ZERO
		for one: Array in seen if Critter.SHY.has(critter.kind) else []:
			var distance: float = critter.at.distance_to(one[0]) * one[1]
			if distance < near:
				near = distance
				nearest = one[0]
		critter.step(delta, near, nearest, wind)
		if critter.sound != "":
			say(critter.sound, critter.at)
			critter.sound = ""
		if in_view.has_point(critter.at) or in_view.has_point(critter.home):
			if critter.kind == Critter.Kind.OWL:
				if fog.shows_piece(critter.piece):
					_shown[2].append(critter)
			else:
				_shown[1 if critter.kind in Critter.AIRBORNE else 0].append(critter)
	var layers: Array[Node2D] = [self, _air, _crowns]
	for k in layers.size():
		if layers[k] and not (_blank[k] and _shown[k].is_empty()):
			layers[k].queue_redraw()
			_blank[k] = _shown[k].is_empty()


func _draw() -> void:
	_draw_on(self, 0)


func _draw_on(canvas: CanvasItem, layer: int) -> void:
	for critter: Critter in _shown[layer]:
		critter.draw(canvas, _sheet)


## True if something with a body stands at `at` (pixels), for a critter on foot.
func _is_solid(at: Vector2) -> bool:
	return not world.has_room(at)


## What is on the screen, and a little more; upstairs the view is as if from the ground too.
func view() -> Rect2:
	var seen := get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()
	var middle := seen.get_center()
	var below := MapGenerator.logical_position(middle)
	return seen.merge(Rect2(seen.position + below - middle, seen.size)).grow(70.0) if below != middle else seen.grow(70.0)


## Those near what this peer looks at; upstairs also what lives on the ground below.
func _sort_out() -> void:
	var camera := get_viewport().get_camera_2d()
	_near.clear()
	if camera == null:
		return
	var middle := camera.get_screen_center_position()
	var below := MapGenerator.logical_position(middle)
	for critter in critters:
		if critter.home.distance_to(middle) < REACH or critter.home.distance_to(below) < REACH:
			_near.append(critter)


## The characters this peer sees, as [position, 1 or 2 for one that crouches].
func _seen() -> Array:
	var seen: Array = []
	for node in characters.get_children():
		var character := node as PlayerCharacter
		if character and character.visible and character.posture != Rules.Posture.HIDING:
			seen.append([character.position, 2.0 if character.posture == Rules.Posture.CROUCH else 1.0])
	return seen


## Gusts come and go, and bend what is soft a little (SoftWalls.material()).
func _blow(delta: float) -> void:
	_until_gust -= delta
	if _until_gust <= 0.0:
		_until_gust = randf_range(GUST_EVERY[0], GUST_EVERY[1]) * (0.5 if MapGenerator.style == "snow" else 1.0)
		_gust = GUST_TIME
		if MapGenerator.building == "":
			say("wind", Vector2.INF)
	_gust = maxf(_gust - delta, 0.0)
	wind = sin(PI * _gust / GUST_TIME)
	SoftWalls.material().set_shader_parameter("wind", 0.25 + 0.75 * wind)


## Plays `sound` at `at` (Vector2.INF: everywhere), quietly, if not too many do already.
func say(sound: String, at: Vector2) -> void:
	var share: float = Settings.strength(Settings.world_sounds)
	var camera := get_viewport().get_camera_2d()
	if share <= 0.0 or voices >= VOICES:
		return
	if at != Vector2.INF and (camera == null or camera.get_screen_center_position().distance_to(at) > HEARING * Rules.CELL_SIZE):
		return
	var loud: float = LOUDNESS[sound] + linear_to_db(share)
	var player: Node
	if at == Vector2.INF:
		var flat := AudioStreamPlayer.new()
		flat.stream = SOUNDS[sound]
		flat.volume_db = loud
		player = flat
	else:
		var placed := AudioStreamPlayer2D.new()
		placed.stream = SOUNDS[sound]
		placed.position = at
		placed.volume_db = loud
		placed.max_distance = HEARING * Rules.CELL_SIZE
		placed.pitch_scale = randf_range(0.92, 1.1)
		player = placed
	voices += 1
	played[sound] = played.get(sound, 0) + 1
	add_child(player)
	player.connect("finished", func() -> void:
		voices -= 1
		player.queue_free())
	player.call("play")


# --- What lives where -------------------------------------------------------------------

## Everything that lives on `world`: what belongs to the trees, posts and hooks, then for
## each block of the map up to PER_BLOCK of what could live there.
static func find(world: WorldMap) -> Array[Critter]:
	var found: Array[Critter] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(world.grid)
	for k in world._objects.size():
		var object: Dictionary = world._objects[k]
		var at: Vector2 = object["position"]
		match object["kind"]:
			WallKind.TREE:
				if rng.randf() < 0.5: # they come down around its crown
					var crown := maxf(object["cells"].size.x, 1.0) * Rules.CELL_SIZE * 0.5 + 10.0
					found.append(Critter.new(Critter.Kind.LEAVES, at, Vector2.RIGHT * crown, k))
				if rng.randf() < 0.12:
					var owl := Critter.new(Critter.Kind.OWL, at, Vector2.RIGHT, k)
					owl.piece = k
					found.append(owl)
			WallKind.POLE:
				found.append(Critter.new(Critter.Kind.MOTHS, at))
			WallKind.HOOK, WallKind.HOOK_QUAD:
				if rng.randf() < 0.6 and MapGenerator.level_at(NavGrid.cell_of(at))["level"] >= 0:
					found.append(Critter.new(Critter.Kind.FLIES, at))
	for item: Array in MapGenerator.decor:
		var some: Array = DECOR.get(item[0], [])
		for k in some.size():
			found.append(Critter.new(some[k], item[1] + Vector2.from_angle(k * 2.4) * (14.0 + 8.0 * k), Vector2.RIGHT, k))
	var gone: Array = NOT_IN.get(MapGenerator.style, [])
	found = found.filter(func(critter: Critter) -> bool: return critter.kind not in gone)
	for y in range(0, MapGenerator.height, BLOCK):
		for x in range(0, MapGenerator.width, BLOCK):
			LoadTick.tick()
			_settle(world, Rect2i(x, y, BLOCK, BLOCK), rng, found)
	return found


static func _settle(world: WorldMap, block: Rect2i, rng: RandomNumberGenerator, found: Array[Critter]) -> void:
	var places := {} # kind -> [[where, way], ...]
	for y in range(block.position.y, block.end.y):
		for x in range(block.position.x, block.end.x):
			_could_live(world, Vector2i(x, y), places)
	for kind: int in NOT_IN.get(MapGenerator.style, []):
		places.erase(kind)
	for k in PER_BLOCK:
		var total := NOBODY
		for kind: int in places:
			total += COMMON[kind]
		var pick := rng.randf() * total
		for kind: int in places:
			pick -= COMMON[kind]
			if pick <= 0.0:
				var place: Array = places[kind][rng.randi() % places[kind].size()]
				found.append(Critter.new(kind as Critter.Kind, place[0], place[1]))
				places.erase(kind)
				break


## Adds what could live on `cell` to `places`.
static func _could_live(world: WorldMap, cell: Vector2i, places: Dictionary) -> void:
	if not MapGenerator.is_inside(cell):
		return
	var center := NavGrid.center_of(cell)
	if world.kind_at(cell) == WallKind.WATER:
		if world.kind_at(cell + Vector2i.RIGHT) == WallKind.WATER and world.kind_at(cell + Vector2i.DOWN) == WallKind.WATER:
			_add(places, Critter.Kind.RIPPLES, center + Vector2.ONE * Rules.CELL_SIZE / 2.0, Vector2.RIGHT)
		return
	if world.kind_at(cell) != WallKind.EMPTY:
		return
	var roomy := is_roomy(world, cell)
	if MapGenerator.level_at(cell)["level"] < 0: # (nothing lives in a cellar; water drips)
		if roomy:
			_add(places, Critter.Kind.DRIP, center, Vector2.RIGHT)
		return
	if world.is_indoor(cell):
		for corner: Vector2i in MapCanvas.DIAGONALS:
			if WallKind.is_support(world.kind_at(cell + Vector2i(corner.x, 0))) and WallKind.is_support(world.kind_at(cell + Vector2i(0, corner.y))):
				_add(places, Critter.Kind.SPIDER, center + Vector2(corner) * 7.0, -Vector2(corner))
		if roomy:
			_add(places, Critter.Kind.DRIP, center, Vector2.RIGHT)
		return
	if MapGenerator.building != "" and not Rect2i(Vector2i.ZERO, MapGenerator.ground_size).has_point(cell): # (the empty strips beside the basement)
		return
	for direction: Vector2i in MapCanvas.DIRECTIONS:
		var beside := world.kind_at(cell + direction)
		if beside == WallKind.WATER:
			_add(places, Critter.Kind.FROG, center, Vector2(direction))
		elif WallKind.is_soft(beside) and beside != WallKind.CURTAIN and beside != WallKind.LAUNDRY:
			_add(places, Critter.Kind.GRASSHOPPER, center - Vector2(direction) * 2.0, Vector2(direction))
			_add(places, Critter.Kind.FIREFLIES, center, Vector2(direction))
		elif beside in [WallKind.LOG_PILE, WallKind.ROCK, WallKind.LOW_ROCK, WallKind.LOG_WALL]:
			var clear := range(1, 5).all(func(k: int) -> bool: return world.is_open_floor(cell - direction * k))
			if clear:
				_add(places, Critter.Kind.ANTS, center + Vector2(direction) * 6.0, -Vector2(direction) * 62.0)
	if not roomy:
		return
	var paved := is_paved(cell)
	if paved:
		if world.is_open_floor(cell + Vector2i(2, 0)) and world.is_open_floor(cell + Vector2i(3, 0)):
			_add(places, Critter.Kind.PAPER, center + Vector2(cell.y * 5 % 11 - 5, cell.x * 7 % 11 - 5), Vector2.RIGHT)
	else:
		_add(places, Critter.Kind.BEETLE, center, Vector2.RIGHT)
	_add(places, Critter.Kind.BIRD, center, Vector2.RIGHT)


## True if there is open floor all around `cell`.
static func is_roomy(world: WorldMap, cell: Vector2i) -> bool:
	return AROUND.all(func(direction: Vector2i) -> bool: return world.is_open_floor(cell + direction))


static func is_paved(cell: Vector2i) -> bool:
	return MapGenerator.floor_at(cell).begins_with("drive_") or MapGenerator.floor_at(cell) in ["paving", "school_yard", "concrete", "gravel", "oily", "driveway", "terrace", "garden_path"] or MapGenerator.is_paved(cell)


static func _add(places: Dictionary, kind: Critter.Kind, where: Vector2, way: Vector2) -> void:
	if not places.has(kind):
		places[kind] = []
	places[kind].append([where, way])
