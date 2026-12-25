class_name EdgeIndicators
extends Control
## Small arrows on the screen edge toward things off screen.
## For mice only during the short reveals (see Rules.GENERATOR_REVEAL_TIME): the
## generators when the match starts, green "E" arrows to the exit gates when they
## get powered; and with a map in use to all it shows (WorldMarkers.on_map()). Always to the mice
## they see through walls (Auras). For the cat:
## - Yellow: every unfinished generator.
## - Red, while carrying a mouse: the nearest free hooks.
## - Orange, flashing: a loud noise that just happened; dark: startled crows.
## Each arrow sits where the line from the screen centre to the target leaves the
## screen, and is the larger and brighter the closer the target is.

const MARGIN := 38.0
const SIZE := 14.0
const BACKING := Color(0.0, 0.0, 0.0, 0.55)
const GENERATOR_COLOR := Color(1.0, 0.85, 0.25)
const HOOK_COLOR := Color(0.95, 0.2, 0.2)
const NOISE_COLOR := Color(1.0, 0.55, 0.1)
const CROW_COLOR := Color(0.85, 0.85, 0.9)
const GATE_COLOR := Color(0.4, 0.95, 0.5)
const HOOKS_SHOWN := 4
const FAR := 120.0 ## Cells at which an arrow is at its faintest.
## How large it is (times SIZE) up to so many cells away, and from so many on.
const LARGEST := 1.7
const SMALLEST := 0.75
const CLOSE := 14.0
const DISTANT := 100.0

var characters: Node
var objects: MatchObjects
var markers: WorldMarkers
var news: GeneratorNews

static var _disc: Texture2D # the dark disc behind an arrow (much cheaper than draw_circle())

var _time := 0.0
var _arrows: Array = [] # to be drawn this frame: [cells away, screen position, direction, color, label, icon]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## How large the arrow to something `cells` away is.
static func scale_for(cells: float) -> float:
	return lerpf(LARGEST, SMALLEST, pow(clampf((cells - CLOSE) / (DISTANT - CLOSE), 0.0, 1.0), 0.6))


func _draw() -> void:
	_arrows.clear()
	_find_arrows()
	_arrows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0]) # the closest on top
	for arrow: Array in _arrows:
		_draw_arrow(arrow[0], arrow[1], arrow[2], arrow[3], arrow[4], arrow[5])


func _find_arrows() -> void:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	if me == null or objects == null:
		return
	var cell := float(Rules.CELL_SIZE)
	if news and news.spot() != Vector2.INF:
		_arrow(news.spot(), me, Color(GeneratorNews.DONE_COLOR, 0.75 + 0.25 * sin(_time * 8.0)), "G")
	if me.role == Rules.Role.MOUSE:
		var mapped := WorldMarkers.on_map(me, objects)
		for thing in mapped:
			_arrow(thing["at"], me, thing["color"], "", thing["icon"])
		var known := mapped.map(func(thing: Dictionary) -> Vector2: return thing["at"]) # (no second arrow to them)
		if objects.generators_revealed():
			for generator: Dictionary in objects.generators:
				if not generator["done"] and generator["center"] not in known:
					_arrow(generator["center"], me, GENERATOR_COLOR, "G")
		if objects.gates_revealed():
			for gate: Dictionary in objects.gates:
				var at := (Vector2(gate["cells"][2]) + Vector2(0.5, 0.5)) * cell
				if at not in known:
					_arrow(at, me, GATE_COLOR, "E")
		var shown := Auras.shown_to(me, characters)
		shown.sort_custom(func(a: PlayerCharacter, b: PlayerCharacter) -> bool: return a.role < b.role) # (cats last)
		for other in shown:
			_arrow(other.position, me, Auras.color_of(other), "", "perk_paws" if other.role == Rules.Role.CAT else MatchHUD.state_of(other))
			if other.role == Rules.Role.CAT:
				_make_room_for_last()
		return
	for generator: Dictionary in objects.generators:
		if not generator["done"]:
			_arrow(generator["center"], me, GENERATOR_COLOR, "G")
	if me.is_carrying:
		var hooks: Array = objects.hooks.filter(func(hook: Dictionary) -> bool: return hook["occupant"] == 0)
		hooks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var from := MapGenerator.logical_position(me.position)
			return from.distance_to(MapGenerator.logical_position(Vector2(a["cell"]) * cell)) \
				< from.distance_to(MapGenerator.logical_position(Vector2(b["cell"]) * cell)))
		for hook: Dictionary in hooks.slice(0, HOOKS_SHOWN):
			_arrow(hook["center"] + Vector2(hook["side"]).rotated(hook["turn"]) * cell, me, HOOK_COLOR, "H")
	if markers:
		var flash := 0.6 + 0.4 * sin(_time * 12.0)
		for noise: Array in markers.recent_noises():
			_arrow(noise[0], me, Color(NOISE_COLOR, flash), "!")
		for squeak: Array in markers.squeaks_for(me):
			_arrow(squeak[0], me, WorldMarkers.SQUEAK_COLOR, "", "healthy")
		for crow: Array in markers.recent_crows():
			_arrow(crow[0], me, CROW_COLOR, "v")


static func _backing() -> Texture2D:
	if _disc == null:
		var wide := ceili(SIZE * 3.2)
		var image := Image.create_empty(wide, wide, false, Image.FORMAT_RGBA8)
		for y in wide:
			for x in wide:
				var off := Vector2(x + 0.5, y + 0.5).distance_to(Vector2.ONE * wide / 2.0)
				image.set_pixel(x, y, Color(1, 1, 1, clampf(wide / 2.0 - off, 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(image)
	return _disc


## An arrow toward `target` (world position) if it is off screen. A target
## on another level points to where it lies over or under this one.
func _arrow(target: Vector2, me: PlayerCharacter, color: Color, label: String, icon := "") -> void:
	target = MapGenerator.seen_from(target, me.position)
	var on_screen := get_viewport().get_canvas_transform() * target
	var area := Rect2(Vector2.ZERO, size)
	if area.grow(-MARGIN * 0.5).has_point(on_screen):
		return
	var center := size / 2.0
	var direction := (on_screen - center).normalized()
	var half := center - Vector2(MARGIN, MARGIN)
	var t := minf(half.x / maxf(absf(direction.x), 0.0001), half.y / maxf(absf(direction.y), 0.0001))
	var at := center + direction * t
	_arrows.append([me.position.distance_to(target) / Rules.CELL_SIZE, at, direction, color, label, icon])


## The arrow to the cat (Perks.Perk.KINDRED) moves in from the edge if another is in its place: at
## a hook it would lie right under the one to the mouse on it.
func _make_room_for_last() -> void:
	if _arrows.is_empty():
		return
	var last: Array = _arrows[-1]
	for k in _arrows.size() - 1:
		if last[1].distance_to(_arrows[k][1]) < SIZE * 3.2:
			last[1] -= last[2] * SIZE * 3.6
			return


func _draw_arrow(cells: float, at: Vector2, direction: Vector2, color: Color, label: String, icon: String) -> void:
	var shade := Color(color, color.a * clampf(1.0 - cells / FAR, 0.55, 1.0))
	var large := SIZE * scale_for(cells)
	var side := Vector2(-direction.y, direction.x)
	var radius := large * 1.6
	draw_texture_rect(_backing(), Rect2(at - direction * large * 0.4 - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, BACKING)
	draw_primitive(PackedVector2Array([at + direction * large, at - direction * large * 0.6 + side * large * 0.8,
		at - direction * large * 0.6 - side * large * 0.8]), PackedColorArray([shade, shade, shade]), PackedVector2Array())
	if icon != "":
		var corner := (at - direction * large * 1.3 - Vector2.ONE * large * 0.86).round()
		draw_texture_rect(MatchHUD.icon_texture(icon), Rect2(corner, Vector2.ONE * roundf(large * 1.72)), false)
		return
	draw_string(get_theme_default_font(), at - direction * large * 1.1 + Vector2(-large / 2.0, large * 0.36), label,
		HORIZONTAL_ALIGNMENT_CENTER, large, roundi(large), shade)
