class_name TerrorRadius
extends Control
## The terror radius as this peer's mouse feels it: red screen edges and a heart at the
## bottom, pulsing with a heartbeat (a double thump) while a cat is within
## Rules.TERROR_RADIUS. Plain from its edge on (felt()), so that there is time to act on
## it; the closer the cat, the stronger and faster the beat. Walls don't block it, as in Dead by
## Daylight. Cats don't see their own.

const COLOR := Color(0.85, 0.05, 0.08)
const BAND := 160.0 ## Width of the red edge, in pixels.
const MAX_ALPHA := 0.8
const HEART: Array[String] = [
	".##...##.",
	"#oo#.#oo#",
	"#owoooor#",
	"#ooooorr#",
	".#ooorr#.",
	"..#orr#..",
	"...#r#...",
	"....#...."]
const HEART_COLORS := {"#": Color(0.13, 0.03, 0.05), "o": Color(0.9, 0.13, 0.17), "r": Color(0.62, 0.05, 0.1), "w": Color(1.0, 0.75, 0.75)}
const HEART_UP := 104.0 ## Pixels from the bottom of the screen to its middle.

## Characters node of the game scene, set by game.gd.
var characters: Node

var _intensity := 0.0
var _phase := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 0 outside every cat's terror radius, rising to 1 right next to a cat.
static func intensity_for(me: PlayerCharacter, all: Node) -> float:
	if me == null or me.role != Rules.Role.MOUSE or not me.is_in_play():
		return 0.0
	var strongest := 0.0
	for node in all.get_children():
		var cat := node as PlayerCharacter
		if cat.role == Rules.Role.CAT and not cat.ghost and not cat.is_undetectable():
			# Across levels the distance counts over the ground floor (a cat right above is close).
			var distance := MapGenerator.logical_position(me.position).distance_to(
				MapGenerator.logical_position(cat.position)) / Rules.CELL_SIZE
			strongest = maxf(strongest, clampf(1.0 - distance / Rules.TERROR_RADIUS, 0.0, 1.0))
	return strongest


## How strong the warning is for `intensity`: plain as soon as there is any.
static func felt(intensity: float) -> float:
	return lerpf(0.35, 1.0, pow(intensity, 0.7)) if intensity > 0.0 else 0.0


func _process(delta: float) -> void:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	# The server works it out (clients may not know where the cat is).
	_intensity = me.terror if me and me.role == Rules.Role.MOUSE and me.is_in_play() else 0.0
	if _intensity <= 0.0:
		if _phase != 1.0:
			_phase = 1.0 # the first beat comes at once
			queue_redraw()
		return
	var phase := _phase + delta * lerpf(Rules.HEARTBEAT_SLOW, Rules.HEARTBEAT_FAST, _intensity)
	if phase >= 1.0:
		SoundBoard.ui_from(self, "heartbeat", lerpf(-15.0, 1.0, felt(_intensity)))
	_phase = fmod(phase, 1.0)
	queue_redraw()


## Brightness of the pulse over one beat: a strong thump and a weaker second one.
static func beat(phase: float) -> float:
	return maxf(exp(-pow(phase / 0.07, 2.0)), 0.6 * exp(-pow((phase - 0.2) / 0.07, 2.0)))


func _draw() -> void:
	if _intensity <= 0.0:
		return
	var alpha := MAX_ALPHA * felt(_intensity) * (0.35 + 0.65 * beat(_phase))
	var outer := Color(COLOR, alpha)
	var inner := Color(COLOR, 0.0)
	var band := BAND * (0.6 + 0.4 * felt(_intensity))
	var w := size.x
	var h := size.y
	var outside := [Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]
	var inside := [Vector2(band, band), Vector2(w - band, band), Vector2(w - band, h - band), Vector2(band, h - band)]
	for i in 4:
		var j := (i + 1) % 4
		draw_primitive(PackedVector2Array([outside[i], outside[j], inside[j], inside[i]]),
			PackedColorArray([outer, outer, inner, inner]), PackedVector2Array())
	_draw_heart()


## It swells with each thump and gets brighter as the cat comes closer.
func _draw_heart() -> void:
	var pixel := lerpf(3.5, 5.0, _intensity) * (1.0 + 0.3 * beat(_phase))
	var corner := Vector2(size.x / 2.0, size.y - HEART_UP) - Vector2(HEART[0].length(), HEART.size()) * pixel / 2.0
	for y in HEART.size():
		for x in HEART[y].length():
			var key := HEART[y][x]
			if key != ".":
				draw_rect(Rect2(corner + Vector2(x, y) * pixel, Vector2.ONE * (pixel + 0.5)), Color(HEART_COLORS[key], lerpf(0.7, 1.0, _intensity)))
