class_name MapLife
extends Node2D
## What makes a place look lived in: flames, candles, lanterns, a flickering tube, wires that
## spark, a shutter banging in the draught, coloured bulbs on the stalls, falling snow. Like
## Ambience (which says what this can never do) only for show, on each peer by itself: no body,
## no RPC, nothing for the rules or the bots, and no sound that is like one of the match.
##
## Where what is follows from the map (find()): from its big things (ON_THINGS) and walls
## (ON_WALLS), its windows, and what the theme asked for (MapGenerator.decor).
##
## Four layers: the light, added to the ground; the little things; both under the fog. What is on
## top of a thing, which shows above the fog together with that thing. And what hangs from the
## ceiling (Thing.is_overhead()): faint, and over the characters, for one walks under it.

## The first ones are the rows of ambient/life.png (tools/ambient_sprites.py).
enum Kind { FIRE, CANDLE, LANTERN, TUBE, WIRE, SHUTTER, PUFF, EMBERS, STEAM, BULBS, LEDS, BEACON, FAN, SPOTS, SEARCH, SCREEN, CAROUSEL, GLOW, LAMP, HEARTH, CAMERA, FUMES }
## Lamps of the map (MapGenerator.decor "lamp"): sort -> [radius in pixels, strength].
const LAMPS := {"street": [150.0, 0.44], "garden": [84.0, 0.4], "room": [118.0, 0.34], "tube": [122.0, 0.36], "candle": [70.0, 0.34], "crack": [96.0, 0.5], "torch": [104.0, 0.46]}
const CRACK := [2.0, 2.0, 1.0, 0.0, -1.0, -1.0, 0.0, 1.0, 2.0, 3.0, 2.0, 1.0, 1.0, 0.0] ## A crack from the foot of a basement wall: pixels aside, pixel by pixel.
const LIGHT_HEIGHT := 2 ## Lights shine over what is low, as a cat sees over it.
const RAYS := 120 ## Of a light: where they end is what it shines on.
const SHINE_TIME := 1500 ## Microseconds a step for new lights (_shine()).
const INTO_WALLS := 7.0 ## Pixels the light goes into what stops it: its near side is lit.
const SIDE := 16.0 ## Pixels of a frame of the sheet.
const REACH := 890.0 ## Pixels from the middle of the view: further away nothing moves.
const APART := 9.0 * Rules.CELL_SIZE ## Between two things on the walls.
const PER_WALL := 0.6 ## How likely a place on a wall is used, if there is nothing near.
const SHUTTERS := 0.4 ## Of the windows.
## Kind -> [colour of its light, radius in pixels, strength].
const LIGHT := {
	Kind.FIRE: [Color(1.0, 0.56, 0.2), 76.0, 0.42], Kind.EMBERS: [Color(1.0, 0.4, 0.16), 34.0, 0.3], Kind.CANDLE: [Color(1.0, 0.7, 0.36), 30.0, 0.26],
	Kind.LANTERN: [Color(1.0, 0.72, 0.4), 44.0, 0.28], Kind.TUBE: [Color(0.7, 0.85, 1.0), 46.0, 0.2], Kind.WIRE: [Color(0.6, 0.8, 1.0), 42.0, 0.4],
	Kind.HEARTH: [Color(1.0, 0.52, 0.18), 128.0, 0.5], Kind.BULBS: [Color(1.0, 0.76, 0.46), 52.0, 0.16], Kind.GLOW: [Color(1.0, 0.7, 0.36), 44.0, 0.24], Kind.SCREEN: [Color(0.45, 0.65, 1.0), 44.0, 0.26],
}
## Look (MapGenerator.look()) -> size of a big thing -> what is on it: [kind, where (cells from its middle)].
const ON_THINGS := {
	"outdoor/snow": {Vector2i(3, 3): [Kind.FIRE, Vector2.ZERO], Vector2i(5, 5): [Kind.GLOW, Vector2(0, 2.6)], Vector2i(4, 8): [Kind.BEACON, Vector2(0, -2)]},
	"outdoor/camp": {Vector2i(3, 3): [Kind.FIRE, Vector2.ZERO], Vector2i(4, 5): [Kind.GLOW, Vector2(0, 2.4)], Vector2i(4, 6): [Kind.GLOW, Vector2(0, 2.8)]},
	"outdoor/fair": {Vector2i(7, 7): [Kind.CAROUSEL, Vector2.ZERO], Vector2i(4, 4): [Kind.BULBS, Vector2.ZERO], Vector2i(5, 5): [Kind.BULBS, Vector2.ZERO],
		Vector2i(3, 3): [Kind.BULBS, Vector2.ZERO], Vector2i(3, 6): [Kind.STEAM, Vector2(0, -1)], Vector2i(2, 3): [Kind.STEAM, Vector2.ZERO]},
	"outdoor/junkyard": {Vector2i(3, 3): [Kind.FIRE, Vector2.ZERO], Vector2i(5, 7): [Kind.BEACON, Vector2(0, -2)]},
}
## Look -> what hangs on the walls indoors and how likely each is. "": the maps without a style.
## Only what belongs there: no cold tubes and torn wires in a barn, a cabin or a tent.
const ON_WALLS := {
	"": {Kind.LANTERN: 1.0},
	"outdoor/snow": {Kind.LANTERN: 2.0, Kind.CANDLE: 1.2},
	"outdoor/camp": {Kind.LANTERN: 2.0, Kind.CANDLE: 0.7},
	"outdoor/forest": {Kind.LANTERN: 1.6, Kind.CANDLE: 0.7},
	"outdoor/farm": {Kind.LANTERN: 1.0},
	"outdoor/fair": {Kind.LANTERN: 1.0},
	"outdoor/junkyard": {Kind.LANTERN: 1.0, Kind.WIRE: 0.7},
	"indoor/warehouse": {Kind.TUBE: 2.0, Kind.WIRE: 0.5},
	"indoor/garage": {Kind.TUBE: 2.0, Kind.WIRE: 0.5},
	"indoor/laboratory": {Kind.TUBE: 1.0, Kind.STEAM: 0.8, Kind.SCREEN: 0.7, Kind.WIRE: 0.7},
	"indoor/apartments": {Kind.LANTERN: 1.4, Kind.CANDLE: 0.7, Kind.SCREEN: 0.8},
	"indoor/school": {Kind.WIRE: 0.8, Kind.TUBE: 0.6, Kind.CANDLE: 0.5},
	"indoor/prison": {Kind.TUBE: 2.0, Kind.STEAM: 0.4},
	"indoor/hospital": {Kind.WIRE: 1.0, Kind.STEAM: 0.5, Kind.CANDLE: 0.4},
}
## Looks whose high things (WallKind.SHED) carry lights, and which.
const ON_SHEDS := {"outdoor/fair": Kind.BULBS}
## Looks with a fan under the ceiling of their open rooms: its shadow turns on the floor.
const FANS := ["indoor/warehouse", "indoor/apartments", "indoor/garage"]
## What drifts through the air outdoors, indoors over the parts of the map named in MapGenerator.decor ("ash"): [how many, colours, pixels a second, sway, side in pixels].
const WEATHER := {
	"outdoor/snow": [130, [Color(0.92, 0.95, 1.0, 0.85), Color(0.8, 0.86, 0.98, 0.6)], Vector2(9, 26), 9.0, 2.0],
	"outdoor/camp": [14, [Color(0.86, 0.9, 0.6, 0.45)], Vector2(5, -3), 14.0, 1.0],
	"outdoor/forest": [16, [Color(0.86, 0.9, 0.6, 0.4), Color(0.72, 0.44, 0.2, 0.6)], Vector2(6, 5), 14.0, 1.0],
	"outdoor/farm": [22, [Color(0.88, 0.76, 0.4, 0.6), Color(0.72, 0.6, 0.32, 0.6)], Vector2(20, 5), 10.0, 1.0],
	"outdoor/fair": [14, [Color(0.95, 0.35, 0.4, 0.7), Color(0.35, 0.8, 0.85, 0.7), Color(0.98, 0.82, 0.35, 0.7)], Vector2(7, 12), 16.0, 2.0],
	"outdoor/junkyard": [22, [Color(0.5, 0.48, 0.46, 0.5), Color(0.34, 0.32, 0.32, 0.6)], Vector2(10, -6), 12.0, 1.0],
	"indoor/laboratory": [90, [Color(0.72, 0.76, 0.84, 0.5), Color(0.5, 0.54, 0.62, 0.55), Color(1.0, 0.5, 0.24, 0.6)], Vector2(3, -7), 12.0, 1.0], # (ash, where the map asks for it)
}
## What the generators of a match feed. Near one (POWER_REACH cells, on its floor) such a lamp only
## flickers and such a machine stands still until the generator is done; from then on all is well.
const ELECTRIC := [Kind.TUBE, Kind.BULBS, Kind.LEDS, Kind.BEACON, Kind.FAN, Kind.SPOTS, Kind.SEARCH, Kind.SCREEN, Kind.CAROUSEL, Kind.CAMERA]
const ELECTRIC_LAMPS := ["street", "garden", "room", "tube"]
const POWER_REACH := 28.0
const CEILING_LAMPS := ["room", "tube"] ## The sorts that hang from the ceiling.
const FAINT := 0.45 ## How much one sees of what hangs from the ceiling, which nobody sees.
const DRIFT := Vector2(1100, 640) ## The weather repeats itself after so many pixels.
const BULB_COLORS := [Color(1.0, 0.85, 0.45), Color(1.0, 0.4, 0.36), Color(0.4, 0.85, 0.95), Color(0.6, 0.95, 0.5)]


## One of them.
class Thing extends RefCounted:
	var kind := Kind.FIRE
	var at := Vector2.ZERO
	var way := Vector2.DOWN ## From the wall into the room; of a shutter: along the wall, to its hinge.
	var out := Vector2.ZERO ## Of a shutter: into the room.
	var size := Vector2.ZERO ## Of the thing it is on, pixels.
	var turn := 0.0 ## And how that is turned.
	var piece := -1 ## The piece of WorldMap it is on,
	var cell := Vector2i(-1, -1) ## or the cell of the wall.
	var under := -1 ## The piece a flame or a lamp stands in: seen, its top is drawn above the fog, so the flame is as well.
	var age := 0.0
	var next := 0.0 ## Seconds until its next sound or spark.
	var lit := 1.0 ## How bright it is now.
	var swing := 0.0 ## Of a shutter: 0 at the wall, 1 wide open.
	var color := Color.WHITE ## Of a lamp,
	var sort := "" ## one of LAMPS,
	var state := "steady" ## "steady", "faulty" (it flickers and goes out) or "sparking".
	var mains := -1 ## The generator it needs; -1: it has power anyway.
	var on := true ## False while that is not done.
	var shine: Array = [] ## (triangles: indices, points, uvs) What its light falls on, made when it is first near.

	func _init(what: Kind, where: Vector2, toward := Vector2.DOWN) -> void:
		kind = what
		at = where
		way = toward
		age = float(hash([what, where]) % 1000) / 50.0
		next = 1.0 + fposmod(age, 7.0)

	## Hangs from the ceiling: one walks under it.
	func is_overhead() -> bool:
		return kind == Kind.FAN or kind == Kind.LAMP and sort in CEILING_LAMPS

	func on_top() -> bool:
		return piece >= 0 or cell.x >= 0


var ambience: Ambience
var world: WorldMap
var objects: MatchObjects
var fog: FogOfWar
var things: Array[Thing] = []

var _fed_by := -1
var _done_for := {} # generator that is done -> for how many seconds
var _near: Array[Thing] = []
var _signs: Array = [] # of MapGenerator.flats: those on the walls near by, over the heads too
var _shown: Array[Thing] = []
var _until_sorted := 0.0
var _waited := 0.0
var _time := 0.0
var _sheet: Texture2D
var _halo: Texture2D
var _light := Node2D.new()
var _tops := Node2D.new()
var _over := Node2D.new()
var _weather: Array = []
var _ash := Rect2i() ## Cells of the ground floor under a roof where it drifts too.
var _flakes: Array[Array] = [] # [where, phase, colour]


func _ready() -> void:
	_sheet = SpriteBank.texture("ambient/life.png")
	_halo = SpriteBank.texture("ambient/halo.png")
	things = find(world)
	_light.name = "Light"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.draw.connect(_draw_light)
	_light.show_behind_parent = true
	add_child(_light)
	_weather = WEATHER.get(MapGenerator.look(), [])
	for item: Array in MapGenerator.decor:
		if item[0] == "ash":
			_ash = item[2]
	if not _weather.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for k in _weather[0] as int:
			_flakes.append([Vector2(rng.randf(), rng.randf()) * DRIFT, rng.randf() * TAU, _weather[1][k % _weather[1].size()]])


## The layer of what stands on things in sight, over the fog.
func add_layers(parent: Node) -> void:
	_tops.name = "MapLifeTops"
	_tops.z_index = fog.z_index
	_tops.draw.connect(_draw_tops)
	parent.add_child(_tops)
	parent.move_child(_tops, fog.get_index() + 1)
	_over.name = "MapLifeOverhead"
	_over.z_index = fog.z_index + FogOfWar.OVERHEAD
	_over.draw.connect(_draw_overhead)
	parent.add_child(_over)


func _process(frame: float) -> void:
	_waited += frame
	if _waited < Ambience.STEP:
		return
	var delta := minf(_waited, 0.25)
	_waited = 0.0
	_time += delta
	_until_sorted -= delta
	if _until_sorted <= 0.0:
		_until_sorted = 0.4
		_sort_out()
	_watch_mains(delta)
	var view := ambience.view()
	_shown.clear()
	var begun := Time.get_ticks_usec() # (a light costs some hundred rays: only a few a step)
	for thing in _near:
		if thing.shine.is_empty() and Time.get_ticks_usec() - begun < SHINE_TIME and _radius(thing) > 0.0:
			thing.shine = _shine(thing)
		_step(thing, delta)
		if view.has_point(thing.at) and (not thing.on_top() or _is_seen(thing)):
			_shown.append(thing)
	queue_redraw()
	_light.queue_redraw()
	_tops.queue_redraw()
	_over.queue_redraw()


func _is_seen(thing: Thing) -> bool:
	return fog.shows_piece(thing.piece) if thing.piece >= 0 else fog.shows_top(thing.cell)


## Which generator each electric thing hangs on: the nearest one within reach on its floor.
static func connect_mains(all: Array[Thing], generators: Array) -> void:
	for thing in all:
		thing.mains = -1
		if thing.kind not in ELECTRIC and not (thing.kind == Kind.LAMP and thing.sort in ELECTRIC_LAMPS):
			continue
		var nearest := POWER_REACH * Rules.CELL_SIZE
		for i in generators.size():
			var center: Vector2 = generators[i]["center"]
			if center.distance_to(thing.at) < nearest and MapGenerator.same_level(center, thing.at):
				nearest = center.distance_to(thing.at)
				thing.mains = i


func _watch_mains(delta: float) -> void:
	if objects == null:
		return
	if _fed_by != objects.generators.size(): # (they are known after the first frame, and the editor changes them)
		_fed_by = objects.generators.size()
		connect_mains(things, objects.generators)
	for i in objects.generators.size():
		if objects.generators[i]["done"]:
			_done_for[i] = _done_for.get(i, 0.0) + delta
		else:
			_done_for.erase(i)


## A lamp whose generator is not done: dark, with a weak stutter now and then.
func _starve(thing: Thing) -> void:
	thing.lit = 0.05
	if sin(thing.age * 0.9) + sin(thing.age * 0.37 + thing.at.x) > 0.5 and sin(floorf(thing.age * 13.0) * 12.9898) > 0.0:
		thing.lit = 0.4
		_say(thing, "buzz", 4.0, 12.0)


func _sort_out() -> void:
	_near.clear()
	_signs.clear()
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var middle := camera.get_screen_center_position()
	var below := MapGenerator.logical_position(middle)
	for thing in things:
		if thing.at.distance_to(middle) < REACH or thing.at.distance_to(below) < REACH:
			_near.append(thing)
	for flat: Dictionary in MapGenerator.flats:
		if flat["look"].begins_with("sign_") and minf(flat["at"].distance_to(middle), flat["at"].distance_to(below)) < REACH:
			_signs.append(flat)


func _step(thing: Thing, delta: float) -> void:
	thing.age += delta
	thing.next -= delta
	thing.on = thing.mains < 0 or _done_for.has(thing.mains)
	if not thing.on:
		_starve(thing)
		if thing.kind in [Kind.FAN, Kind.BEACON, Kind.CAMERA]: # (it stands still)
			thing.age -= delta
		return
	if thing.mains >= 0 and thing.kind in [Kind.LAMP, Kind.TUBE]: # on at last, for good
		thing.lit = GeneratorLights.brightness(_done_for[thing.mains], fposmod(thing.at.x * 0.013, 0.7))
		return
	var wave := sin(thing.age * 9.0) * 0.5 + sin(thing.age * 14.3 + 1.0) * 0.5
	match thing.kind:
		Kind.FIRE, Kind.EMBERS, Kind.CANDLE:
			thing.lit = 0.86 + 0.14 * wave
			if thing.kind == Kind.FIRE:
				_say(thing, "fire", 1.3, 3.0)
		Kind.HEARTH: # now flaring up, now sinking, never in the same beat
			var slow := sin(thing.age * 1.7) * sin(thing.age * 0.61 + 1.0)
			thing.lit = 0.82 + 0.1 * wave + 0.08 * slow + 0.05 * sin(thing.age * 23.0)
			_say(thing, "fire", 1.3, 3.0)
		Kind.LAMP:
			_step_lamp(thing, delta)
		Kind.LANTERN, Kind.GLOW:
			thing.lit = 0.95 + 0.05 * wave
		Kind.TUBE: # it goes out for a moment, in fits
			var fit := sin(thing.age * 0.7) + sin(thing.age * 0.43 + 2.0) > 1.2
			thing.lit = (0.15 if fmod(thing.age * 11.0, 3.0) < 1.4 else 1.0) if fit else 1.0
			if fit:
				_say(thing, "buzz", 3.0, 8.0)
		Kind.WIRE: # (`lit` dies away after each spark)
			thing.lit = maxf(thing.lit - delta * 4.0, 0.0)
			if _say(thing, "zap", 2.0, 7.0):
				thing.lit = 1.0
		Kind.STEAM:
			_say(thing, "hiss", 9.0, 22.0)
		Kind.SCREEN:
			thing.lit = 0.6 + 0.4 * absf(sin(floorf(thing.age * 2.6) * 12.9))
		Kind.BEACON:
			_say(thing, "clank", 9.0, 20.0)
		Kind.FUMES:
			_say(thing, "hiss", 12.0, 30.0)
		Kind.CAROUSEL:
			_say(thing, "tune", 14.0, 26.0)
		Kind.BULBS:
			_say(thing, "bell", 25.0, 60.0)
		Kind.SHUTTER: # a gust takes it away from the wall; after it it falls back
			var gust := ambience.wind
			var before := thing.swing
			var wanted := gust * (0.55 + 0.45 * sin(thing.age * 6.0)) if gust > 0.12 else 0.0
			thing.swing = move_toward(thing.swing, wanted, delta * (2.2 if wanted > thing.swing else 3.4))
			if before > 0.0 and thing.swing <= 0.0:
				ambience.say("flap", thing.at)
			elif gust > 0.3:
				_say(thing, "creak", 1.5, 3.0)


func _step_lamp(thing: Thing, delta: float) -> void:
	match thing.state:
		"steady":
			thing.lit = 1.0 if thing.sort != "candle" else 0.96 + 0.04 * sin(thing.age * 9.0)
		"breathing": # what is beyond the basement's walls
			thing.lit = 0.66 + 0.26 * sin(thing.age * 1.3 + thing.at.x) + 0.08 * sin(thing.age * 5.1)
			_say(thing, "moan", 9.0, 24.0)
		"fire": # a torch: never in the same beat
			thing.lit = 0.84 + 0.08 * sin(thing.age * 9.0) + 0.05 * sin(thing.age * 14.3 + 1.0) + 0.06 * sin(thing.age * 1.7) * sin(thing.age * 0.61 + 1.0)
		"faulty": # some seconds of calm, then it stutters, and now and then stays dark for a while
			var beat := fposmod(thing.age, 9.0 + 3.0 * sin(floorf(thing.age / 12.0) * 7.7))
			if beat < 5.0:
				thing.lit = 1.0
			elif beat < 6.6:
				thing.lit = 1.0 if sin(floorf(thing.age * 15.0) * 12.9898) > 0.1 else 0.12
				_say(thing, "buzz", 1.5, 5.0)
			else:
				thing.lit = 0.0 if beat < 8.2 else 0.35
		"sparking": # nearly out, lit up by its own sparks
			thing.swing = maxf(thing.swing - delta * 3.2, 0.0)
			if _say(thing, "zap", 1.6, 6.5):
				thing.swing = 1.0
			thing.lit = maxf(thing.swing * (0.6 + 0.4 * sin(thing.age * 60.0)), 0.16 + 0.05 * sin(thing.age * 31.0))


## Makes `sound` if it is time for it.
func _say(thing: Thing, sound: String, least: float, most: float) -> bool:
	if thing.next > 0.0:
		return false
	thing.next = randf_range(least, most)
	ambience.say(sound, thing.at)
	return true


# --- Drawing -------------------------------------------------------------------------------------

func _draw_light() -> void:
	for thing in _shown:
		if not thing.on and thing.kind not in [Kind.LAMP, Kind.TUBE]:
			continue
		match thing.kind:
			Kind.BEACON: # two beams that go round
				for k in 2:
					_glow(thing.at + Vector2.from_angle(thing.age * 2.6 + k * PI) * 26.0, thing.color, 30.0, 0.3)
			Kind.SPOTS:
				for k in 3:
					var off := Vector2(sin(thing.age * 0.9 + k * 2.1) * 52.0, cos(thing.age * 0.7 + k * 1.3) * 34.0)
					_glow(thing.at + off, BULB_COLORS[k + 1], 34.0, 0.32)
			Kind.SEARCH:
				_glow(thing.at + Vector2(sin(thing.age * 0.35) * 150.0, sin(thing.age * 0.52) * 120.0), Color(0.85, 0.92, 1.0), 48.0, 0.22)
			Kind.CAROUSEL:
				_glow(thing.at, LIGHT[Kind.BULBS][0], 96.0, 0.24)
			_:
				if not thing.shine.is_empty() and thing.lit > 0.0:
					var color: Color = thing.color if thing.kind == Kind.LAMP else LIGHT[thing.kind][0]
					var strength: float = LAMPS[thing.sort][1] if thing.kind == Kind.LAMP else LIGHT[thing.kind][2]
					RenderingServer.canvas_item_add_triangle_array(_light.get_canvas_item(), thing.shine[0], thing.shine[1],
						PackedColorArray([Color(color, strength * thing.lit)]), thing.shine[2], PackedInt32Array(), PackedFloat32Array(), _halo.get_rid())


static func _radius(thing: Thing) -> float:
	return LAMPS[thing.sort][0] if thing.kind == Kind.LAMP else LIGHT[thing.kind][1] if LIGHT.has(thing.kind) else 0.0


## What the light of `thing` falls on: a fan of triangles cut off where a wall or something high
## stands (as sight is cut off, FogOfWar), with the halo laid over it.
func _shine(thing: Thing) -> Array:
	var radius := _radius(thing)
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.new()
	query.collision_mask = WorldMap.sight_mask(LIGHT_HEIGHT)
	query.from = thing.at + (thing.way * 3.0 if thing.kind != Kind.LAMP and thing.kind != Kind.FIRE else Vector2.ZERO)
	var points := PackedVector2Array([thing.at])
	var uvs := PackedVector2Array([Vector2(0.5, 0.5)])
	var indices := PackedInt32Array()
	for k in RAYS:
		var way := Vector2.from_angle(k * TAU / RAYS)
		query.to = query.from + way * radius
		var hit := space.intersect_ray(query)
		var far := radius
		if not hit.is_empty():
			far = minf(query.from.distance_to(hit["position"]) + INTO_WALLS, radius)
		points.append(query.from + way * far)
		uvs.append(Vector2(0.5, 0.5) + (points[-1] - thing.at) / (radius * 2.0))
		indices.append_array([0, k + 1, (k + 1) % RAYS + 1])
	return [indices, points, uvs]


func _glow(where: Vector2, color: Color, radius: float, strength: float) -> void:
	_light.draw_texture_rect(_halo, Rect2((where - Vector2.ONE * radius).round(), Vector2.ONE * radius * 2.0), false, Color(color, strength))


func _draw() -> void:
	_draw_weather()
	for thing in _shown:
		if not thing.on_top() and not _hangs_in_sight(thing):
			_draw_thing(self, thing)


func _draw_tops() -> void:
	for thing in _shown:
		if thing.on_top() or not thing.is_overhead() and thing.under >= 0 and fog.enabled and fog.shows_piece(thing.under):
			_draw_thing(_tops, thing)


## What hangs from the ceiling is drawn over the characters where one sees them, elsewhere under the fog.
func _hangs_in_sight(thing: Thing) -> bool:
	return thing.is_overhead() and (fog.sees(thing.at) or thing.under >= 0 and fog.shows_piece(thing.under))


func _draw_overhead() -> void:
	for thing in _shown:
		if _hangs_in_sight(thing):
			_draw_thing(_over, thing)
	for flat: Dictionary in _signs:
		if fog.sees(flat["at"]):
			SpriteBank.draw_thing(_over, flat["look"], flat["at"], flat["turn"])


func _draw_thing(canvas: CanvasItem, thing: Thing) -> void:
	match thing.kind:
		Kind.FIRE:
			for k in 3: # (the one in front last)
				_frame(canvas, thing.kind, (int(thing.age * 9.0) + k) % 4, thing.at + [Vector2(-5, -4), Vector2(5, -4), Vector2(0, -1)][k])
			_draw_sparks(canvas, thing, 4, 26.0)
			_draw_puffs(canvas, thing, 0.16, 34.0)
		Kind.HEARTH:
			for k in 3:
				_frame(canvas, Kind.FIRE, (int(thing.age * 9.0) + k) % 4, thing.at + thing.way.orthogonal() * [-6.0, 6.0, 0.0][k])
			_draw_sparks(canvas, thing, 3, 14.0)
		Kind.LAMP:
			_draw_lamp(canvas, thing)
		Kind.EMBERS:
			for k in 5:
				var hot := 0.5 + 0.5 * sin(thing.age * 2.0 + k * 1.9)
				canvas.draw_rect(Rect2((thing.at + Vector2.from_angle(k * 1.3) * (2.0 + k)).round(), Vector2(2, 2)), Color(0.35, 0.1, 0.07).lerp(Color(1.0, 0.5, 0.2), hot))
			_draw_puffs(canvas, thing, 0.12, 26.0)
		Kind.CANDLE:
			_frame(canvas, thing.kind, int(thing.age * 7.0) % 3, thing.at)
		Kind.LANTERN:
			_frame(canvas, thing.kind, int(thing.age * 5.0) % 2, thing.at + Vector2(ambience.wind * sin(thing.age * 5.0) * 1.5, 0))
		Kind.TUBE, Kind.WIRE, Kind.SCREEN:
			canvas.draw_set_transform(thing.at.round(), thing.way.angle() - PI / 2.0)
			match thing.kind:
				Kind.SCREEN:
					canvas.draw_rect(Rect2(-6, -3, 12, 4), Color(0.08, 0.08, 0.1))
					canvas.draw_rect(Rect2(-5, 0, 10, 1), Color(0.5, 0.7, 1.0).lerp(Color.WHITE, maxf(thing.lit - 0.6, 0.0)) if thing.on else Color(0.13, 0.15, 0.19))
				Kind.TUBE:
					_frame(canvas, thing.kind, 0 if thing.lit > 0.5 else 1, Vector2.ZERO)
				_:
					_frame(canvas, thing.kind, 1 + int(thing.age * 20.0) % 3 if thing.lit > 0.3 else 0, Vector2.ZERO)
			canvas.draw_set_transform(Vector2.ZERO)
			if thing.kind == Kind.WIRE and thing.lit > 0.0: # they fall and go out
				for k in 5:
					var fell := (1.0 - thing.lit) * 13.0
					canvas.draw_rect(Rect2((thing.at + thing.way * fell + thing.way.orthogonal() * (k - 2.0) * fell * 0.4).round(), Vector2.ONE), Color(1.0, 0.95, 0.6, thing.lit))
		Kind.SHUTTER:
			_draw_shutter(canvas, thing)
		Kind.STEAM:
			_draw_puffs(canvas, thing, 0.3, 24.0)
		Kind.BULBS:
			if thing.on:
				_draw_bulbs(canvas, thing)
		Kind.LEDS:
			for k in 6:
				var on := thing.on and fmod(thing.age * (0.7 + 0.37 * k), 1.0) < 0.5
				var place := Vector2((k % 3 - 1) * 5.0, (k / 3) * 5.0 - 2.0).rotated(thing.turn)
				canvas.draw_rect(Rect2((thing.at + place).round(), Vector2.ONE), [Color(0.4, 1.0, 0.5), Color(1.0, 0.45, 0.3), Color(0.45, 0.8, 1.0)][k % 3] if on else Color(0.1, 0.14, 0.14))
		Kind.BEACON:
			canvas.draw_rect(Rect2((thing.at - Vector2(3, 3)).round(), Vector2(6, 6)), Color(0.08, 0.08, 0.09))
			canvas.draw_rect(Rect2((thing.at - Vector2(2, 2)).round(), Vector2(4, 4)), thing.color if thing.on and fmod(thing.age * 2.6, PI) < 1.2 else thing.color.darkened(0.55))
			if thing.on: # the mirror that goes round in it
				canvas.draw_rect(Rect2((thing.at + Vector2.from_angle(thing.age * 2.6) * 1.5 - Vector2.ONE * 0.5).round(), Vector2.ONE), Color(1.0, 0.95, 0.85))
		Kind.CAMERA: # it looks from side to side
			canvas.draw_set_transform(thing.at.round(), thing.way.angle() + 0.7 * sin(thing.age * 0.5))
			canvas.draw_rect(Rect2(-3, -3, 10, 6), Color(0.07, 0.07, 0.09))
			canvas.draw_rect(Rect2(-2, -2, 7, 4), Color(0.56, 0.58, 0.62))
			canvas.draw_rect(Rect2(5, -2, 2, 4), Color(0.12, 0.16, 0.22))
			if thing.on and fmod(thing.age, 1.6) < 0.9:
				canvas.draw_rect(Rect2(-1, -1, 1, 1), Color(1.0, 0.2, 0.15))
			canvas.draw_set_transform(Vector2.ZERO)
		Kind.FUMES: # out of a drain or a spill, in its colour
			for k in 4:
				var share := fposmod(thing.age * 0.24 + k / 4.0, 1.0)
				var where := thing.at + Vector2(sin(thing.age * 0.8 + k * 1.7) * 5.0 + (k - 1.5) * thing.size.x * 0.25, (k % 2 - 0.5) * thing.size.y * 0.5 - 22.0 * share)
				var side := 3.0 + roundf(share * 6.0)
				canvas.draw_rect(Rect2((where - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side), Color(thing.color, 0.2 * (1.0 - share) * minf(share * 6.0, 1.0)))
				canvas.draw_rect(Rect2((where - Vector2(side * 0.3, side * 0.8)).round(), Vector2.ONE * side * 0.7), Color(thing.color.lightened(0.3), 0.16 * (1.0 - share) * minf(share * 6.0, 1.0)))
		Kind.FAN:
			for k in 4:
				canvas.draw_set_transform(thing.at.round(), thing.age * 1.7 + k * PI / 2.0)
				canvas.draw_rect(Rect2(3, -4, 27, 8), Color(0, 0, 0.03, 0.13))
			canvas.draw_set_transform(Vector2.ZERO)
		Kind.CAROUSEL:
			for ring: Array in [[50.0, 16, 0.5], [30.0, 8, -0.5]]:
				for k in ring[1] as int:
					var place: Vector2 = Vector2.from_angle(k * TAU / ring[1] + thing.age * ring[2]) * ring[0]
					_bulb(canvas, thing.at + place, k, thing.age)


## The lamp itself: a tube under the ceiling, or a small shade; those that stand (a street lamp)
## are things of the map. Sparks fall from a broken one.
func _draw_lamp(canvas: CanvasItem, thing: Thing) -> void:
	var glass := Color(0.24, 0.24, 0.26).lerp(thing.color.lightened(0.5), thing.lit)
	match thing.sort:
		"tube":
			canvas.draw_rect(Rect2((thing.at - Vector2(11, 3)).round(), Vector2(22, 6)), Color(0.16, 0.17, 0.2, FAINT))
			canvas.draw_rect(Rect2((thing.at - Vector2(9, 1)).round(), Vector2(18, 2)), Color(glass, FAINT + 0.2))
		"room":
			canvas.draw_rect(Rect2((thing.at - Vector2(4, 3)).round(), Vector2(8, 6)), Color(0.2, 0.16, 0.13, FAINT))
			for y: float in [-4.0, 3.0]:
				canvas.draw_rect(Rect2((thing.at + Vector2(-3, y)).round(), Vector2(6, 1)), Color(0.2, 0.16, 0.13, FAINT))
			canvas.draw_rect(Rect2((thing.at - Vector2(2, 2)).round(), Vector2(4, 4)), Color(glass, FAINT + 0.2))
		"crack": # out of the wall behind it, wider where it leaves it
			var along := thing.way.orthogonal()
			for k in CRACK.size():
				var where: Vector2 = thing.at + thing.way * (6.0 - k) + along * CRACK[k]
				canvas.draw_rect(Rect2((where - Vector2.ONE).round(), Vector2(3, 3)), Color(0.12, 0.02, 0.02))
				canvas.draw_rect(Rect2(where.round(), Vector2.ONE * (1.0 if k < 6 else 2.0)), Color(0.45, 0.04, 0.03).lerp(Color(1.0, 0.3, 0.16), thing.lit))
		"torch":
			_frame(canvas, Kind.FIRE, int(thing.age * 9.0) % 4, thing.at - Vector2(0, 2))
		_:
			canvas.draw_rect(Rect2((thing.at - Vector2.ONE).round(), Vector2(2, 2)), glass)
	if thing.state == "sparking" and thing.swing > 0.0:
		for k in 6:
			var fell := (1.0 - thing.swing) * 16.0
			var where := thing.at + Vector2((k - 2.5) * fell * 0.45, fell - 6.0 * sin(thing.swing * PI))
			canvas.draw_rect(Rect2(where.round(), Vector2.ONE), Color(1.0, 0.95, 0.6, thing.swing))


## A string of bulbs round the edge of what it is on, a light running along it.
func _draw_bulbs(canvas: CanvasItem, thing: Thing) -> void:
	var half := thing.size / 2.0 - Vector2.ONE * 2.0
	var corners := [-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
	var number := 0
	for k in 4:
		var from: Vector2 = corners[k]
		var to: Vector2 = corners[(k + 1) % 4]
		var count := maxi(roundi(from.distance_to(to) / 11.0), 1)
		for i in count:
			_bulb(canvas, thing.at + from.lerp(to, i / float(count)).rotated(thing.turn), number, thing.age)
			number += 1


func _bulb(canvas: CanvasItem, where: Vector2, number: int, age: float) -> void:
	var color: Color = BULB_COLORS[number % 4]
	var on := posmod(number - int(age * 3.0), 4) != 0
	if on:
		canvas.draw_rect(Rect2((where - Vector2(2, 2)).round(), Vector2(4, 4)), Color(color, 0.28))
	canvas.draw_rect(Rect2((where - Vector2.ONE).round(), Vector2(2, 2)), color if on else color.darkened(0.6))


## Glowing specks that rise from a fire.
func _draw_sparks(canvas: CanvasItem, thing: Thing, count: int, high: float) -> void:
	for k in count:
		var share := fposmod(thing.age * (0.5 + 0.13 * k) + k * 0.37, 1.0)
		var where := thing.at + Vector2(sin(thing.age * 2.0 + k * 2.0) * 5.0 * share + (k - 1.5) * 3.0 + ambience.wind * share * 16.0, -4.0 - high * share)
		canvas.draw_rect(Rect2(where.round(), Vector2.ONE), Color(1.0, 0.75, 0.3, 1.0 - share))


## Smoke or steam: puffs that drift away and thin out.
func _draw_puffs(canvas: CanvasItem, thing: Thing, alpha: float, high: float) -> void:
	for k in 3:
		var share := fposmod(thing.age * 0.33 + k / 3.0, 1.0)
		var where := thing.at + Vector2(sin(thing.age + k * 2.0) * 3.0 + ambience.wind * share * 20.0, -5.0 - high * share)
		_frame(canvas, Kind.PUFF, mini(int(share * 3.0), 2), where, alpha * (1.0 - share))


## A shutter on its hinge, and in a gust the draught through the window with its dust.
func _draw_shutter(canvas: CanvasItem, thing: Thing) -> void:
	var side := thing.way.angle() + PI / 2.0 * thing.swing * 1.25 * signf(thing.way.cross(thing.out))
	canvas.draw_set_transform(thing.at.round(), side)
	_frame(canvas, thing.kind, 0, Vector2(SIDE / 2.0, 0))
	canvas.draw_set_transform(Vector2.ZERO)
	var gust := ambience.wind
	if gust > 0.2:
		for k in 5:
			var share := fposmod(thing.age * (0.7 + 0.1 * k) + k * 0.23, 1.0)
			var where := thing.at - thing.way * (4.0 + k * 5.0) + thing.out * (4.0 + 40.0 * share)
			var length := thing.out.abs() * 6.0 + Vector2.ONE
			canvas.draw_rect(Rect2(where.round(), length), Color(0.9, 0.94, 1.0, 0.22 * gust * (1.0 - share)))


func _draw_weather() -> void:
	if _weather.is_empty():
		return
	var view := ambience.view()
	var wind := ambience.wind
	var pace: Vector2 = _weather[2]
	var side: Vector2 = Vector2.ONE * _weather[4]
	for flake in _flakes:
		var where: Vector2 = flake[0] + pace * _time + Vector2(sin(_time * 0.9 + flake[1]) * _weather[3] + wind * 26.0, 0)
		where = view.position + (where - view.position).posmodv(DRIFT)
		if view.has_point(where):
			var cell := Vector2i((where / Rules.CELL_SIZE).floor())
			if MapGenerator.is_inside(cell) and (_ash.has_point(cell) or not world.is_indoor(cell)) and world.kind_at(cell) != WallKind.BORDER:
				draw_rect(Rect2(where.round(), side), flake[2])


func _frame(canvas: CanvasItem, row: int, frame: int, where: Vector2, alpha := 1.0) -> void:
	canvas.draw_texture_rect_region(_sheet, Rect2((where - Vector2.ONE * SIDE / 2.0).round(), Vector2.ONE * SIDE),
		Rect2(frame * SIDE, row * SIDE, SIDE, SIDE), Color(1, 1, 1, alpha))


# --- What is where -------------------------------------------------------------------------------

static func find(of: WorldMap) -> Array[Thing]:
	var found: Array[Thing] = []
	var look := MapGenerator.look()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([of.grid, "life"])
	var on_things: Dictionary = ON_THINGS.get(look, {})
	for k in of._objects.size():
		var piece: Dictionary = of._objects[k]
		if piece["kind"] != WallKind.CAR:
			continue
		var size := Vector2i((piece["half"] * 2.0 / Rules.CELL_SIZE).round())
		if on_things.has(size) and (on_things[size][0] != Kind.STEAM or rng.randf() < 0.35):
			var thing := Thing.new(on_things[size][0], piece["position"] + (on_things[size][1] * Rules.CELL_SIZE).rotated(piece["rotation"]))
			thing.piece = -1 if thing.kind == Kind.GLOW else k # (that is on the ground before it)
			thing.size = piece["half"] * 2.0
			thing.turn = piece["rotation"]
			if thing.kind == Kind.BEACON:
				thing.color = Color(1.0, 0.6, 0.15)
			found.append(thing)
	for item: Array in MapGenerator.decor:
		match item[0]:
			"lamp":
				var lamp := Thing.new(Kind.LAMP, item[1], item[5]) if item.size() > 5 else Thing.new(Kind.LAMP, item[1])
				lamp.color = item[2]
				lamp.sort = item[3]
				lamp.state = item[4]
				found.append(lamp)
			"beacon":
				var beacon := Thing.new(Kind.BEACON, item[1])
				beacon.color = item[2]
				found.append(beacon)
			"camera", "screen":
				found.append(Thing.new(Kind.CAMERA if item[0] == "camera" else Kind.SCREEN, item[1], item[2]))
			"leds":
				found.append(Thing.new(Kind.LEDS, item[1]))
			"wire":
				found.append(Thing.new(Kind.WIRE, item[1], item[2]))
			"fumes":
				var fumes := Thing.new(Kind.FUMES, item[1])
				fumes.color = item[2]
				fumes.size = item[3]
				found.append(fumes)
			"hearth":
				found.append(Thing.new(Kind.HEARTH, item[1], item[2]))
			"embers":
				found.append(Thing.new(Kind.EMBERS, item[1]))
			"candle":
				found.append(Thing.new(Kind.CANDLE, item[1]))
			"lantern":
				found.append(Thing.new(Kind.LANTERN, item[1]))
			"spotlights":
				found.append(Thing.new(Kind.SPOTS, item[1]))
			"yard":
				if MapGenerator.building == "prison":
					found.append(Thing.new(Kind.SEARCH, item[1]))
	for thing in found:
		if thing.piece < 0 and (thing.kind in [Kind.HEARTH, Kind.EMBERS, Kind.CANDLE, Kind.LANTERN] or thing.kind == Kind.LAMP and thing.sort not in ["street", "crack"]):
			for k in of._objects.size():
				var piece: Dictionary = of._objects[k]
				var off: Vector2 = (thing.at - piece["position"]).rotated(-piece["rotation"]).abs() - piece["half"]
				if maxf(off.x, off.y) < 2.0:
					thing.under = k
					break
	_find_on_walls(of, ON_WALLS.get(look, ON_WALLS[""]), rng, found)
	_find_shutters(of, rng, found)
	_find_in_cells(of, look, rng, found)
	return found


static func _find_on_walls(of: WorldMap, kinds: Dictionary, rng: RandomNumberGenerator, found: Array[Thing]) -> void:
	var total: float = kinds.values().reduce(func(sum: float, weight: float) -> float: return sum + weight, 0.0)
	var taken := {} # square of APART -> places
	for wall: Dictionary in of._walls:
		if wall["kind"] not in [WallKind.BRICK, WallKind.INTERIOR, WallKind.LOG_WALL]:
			continue
		LoadTick.tick()
		var a: Vector2 = wall["a"]
		var b: Vector2 = wall["b"]
		var along := (b - a).normalized()
		for k in floori(a.distance_to(b) / 48.0):
			var side := along.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
			var at: Vector2 = a + along * (24.0 + k * 48.0) + side * (wall["thickness"] / 2.0 + 3.0)
			var pick := rng.randf() * total
			if rng.randf() > PER_WALL or not _has_room(of, at, side, along):
				continue
			var square := Vector2i((at / APART).floor())
			if (Ambience.AROUND + [Vector2i.ZERO]).any(func(way: Vector2i) -> bool:
					return taken.get(square + way, []).any(func(other: Vector2) -> bool: return other.distance_to(at) < APART)):
				continue
			for kind: int in kinds:
				pick -= kinds[kind]
				if pick <= 0.0:
					found.append(Thing.new(kind as Kind, at.round(), side))
					taken[square] = taken.get(square, []) + [at]
					break


## True if the wall is bare there on the inside, and a little to both sides: nothing one uses.
static func _has_room(of: WorldMap, at: Vector2, side: Vector2, along: Vector2) -> bool:
	for k: float in [-1.5, 0.0, 1.5]:
		for far: float in [0.4, 1.3]:
			var cell := Vector2i(((at + along * k * Rules.CELL_SIZE + side * far * Rules.CELL_SIZE) / Rules.CELL_SIZE).floor())
			if not of.is_open_floor(cell) or not of.is_indoor(cell):
				return false
	return true


static func _find_shutters(of: WorldMap, rng: RandomNumberGenerator, found: Array[Thing]) -> void:
	for opening: Dictionary in _windows(of):
		if rng.randf() > SHUTTERS:
			continue
		var across: Vector2 = opening["across"]
		var center: Vector2 = opening["center"]
		var inside := of.is_indoor(Vector2i(((center + across * 20.0) / Rules.CELL_SIZE).floor()))
		var out := across if inside else -across
		var along := across.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
		var hinge: Vector2 = (center + along * (opening["half"] + 1.0) + out * 7.0).round()
		if not of.is_open_floor(Vector2i(((hinge + along * 10.0 + out * 6.0) / Rules.CELL_SIZE).floor())):
			continue
		var thing := Thing.new(Kind.SHUTTER, hinge, along)
		thing.out = out
		found.append(thing)


## The windows in straight walls: {"center", "across", "half"}.
static func _windows(of: WorldMap) -> Array:
	var windows: Array = of.openings.filter(func(opening: Dictionary) -> bool:
		return opening["kind"] == WallKind.WINDOW and absf(opening["across"].x * opening["across"].y) < 0.01)
	for y in MapGenerator.height:
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			if of.kind_at(cell) != WallKind.WINDOW or MapGenerator.free_piece_cells.has(cell):
				continue
			var axis := of.vault_axis(cell)
			var along := Vector2i(axis.y, axis.x).abs()
			if axis != Vector2i.ZERO and axis.x * axis.y == 0 and of.kind_at(cell + along) == WallKind.WINDOW and of.kind_at(cell - along) != WallKind.WINDOW:
				windows.append({"center": Vector2(cell * 2 + along + Vector2i.ONE) / 2.0 * Rules.CELL_SIZE, "across": Vector2(axis), "half": 16.0})
	return windows


## Lights on the high things, candles on the tables of the flats, fans over open floor.
static func _find_in_cells(of: WorldMap, look: String, rng: RandomNumberGenerator, found: Array[Thing]) -> void:
	for y in MapGenerator.height:
		LoadTick.tick()
		for x in MapGenerator.width:
			var cell := Vector2i(x, y)
			var kind := of.kind_at(cell)
			if kind == WallKind.EMPTY:
				if look in FANS and x % 19 == 6 and y % 19 == 6 and of.is_indoor(cell) and rng.randf() < 0.35 and Ambience.is_roomy(of, cell):
					found.append(Thing.new(Kind.FAN, NavGrid.center_of(cell)))
			elif MapGenerator.free_piece_cells.has(cell) or of.kind_at(cell + Vector2i.LEFT) == kind or of.kind_at(cell + Vector2i.UP) == kind:
				pass
			elif kind == WallKind.SHED and ON_SHEDS.has(look) or kind == WallKind.FURNITURE and look == "indoor/apartments" and rng.randf() < 0.18:
				var size := Vector2i.ONE
				while of.kind_at(cell + Vector2i(size.x, 0)) == kind:
					size.x += 1
				while of.kind_at(cell + Vector2i(0, size.y)) == kind:
					size.y += 1
				var thing := Thing.new(ON_SHEDS.get(look, Kind.CANDLE), (Vector2(cell) + Vector2(size) / 2.0) * Rules.CELL_SIZE)
				thing.size = Vector2(size) * Rules.CELL_SIZE
				thing.cell = Vector2i((thing.at / Rules.CELL_SIZE).floor())
				found.append(thing)
