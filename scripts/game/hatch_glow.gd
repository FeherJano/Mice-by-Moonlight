class_name HatchGlow
extends Node2D
## The light of the hatch, so that nobody takes it for just another picture on the floor: open, a cold
## light comes up the shaft, swells and sinks, and motes rise in it; shut, red lamps blink at its
## corners. Only for the look, under the fog: whoever has it in sight sees it from afar.

const OPEN := Color(0.3, 0.95, 0.78)
const SHUT := Color(1.0, 0.16, 0.1)
const REACH := 92.0 ## Pixels.
const MOTES := 9
const CORNER := 19.5 ## Pixels from the middle to its corner lamps.

var objects: MatchObjects

var _halo: Texture2D
var _time := 0.0
var _drew := false


func _ready() -> void:
	_halo = SpriteBank.texture("ambient/halo.png")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add


func _process(delta: float) -> void:
	_time += delta
	var shown := objects != null and objects.hatch_state != MatchObjects.HatchState.HIDDEN
	if shown or _drew:
		queue_redraw()
	_drew = shown


func _draw() -> void:
	if not _drew or _halo == null:
		return
	var at := NavGrid.center_of(objects.hatch_cell)
	if objects.hatch_state == MatchObjects.HatchState.OPEN:
		var swell := 0.5 + 0.5 * sin(_time * 2.2)
		_glow(at, OPEN, REACH * (0.92 + 0.08 * swell), 0.3 + 0.16 * swell)
		_glow(at, OPEN, 26.0, 0.35 + 0.2 * swell)
		for k in MOTES:
			var share := fposmod(_time * 0.34 + k / float(MOTES), 1.0)
			var spot := at + Vector2(sin(k * 2.4 + _time * 0.7) * (5.0 + 9.0 * share), 6.0 - 40.0 * share)
			draw_rect(Rect2(spot.round(), Vector2.ONE * (2.0 if k % 3 == 0 else 1.0)), Color(OPEN.lightened(0.4), sin(share * PI) * 0.9))
		return
	var lit := fmod(_time, 1.2) < 0.6
	for k in 4:
		var corner := at + Vector2(-CORNER if k % 2 == 0 else CORNER, -CORNER if k < 2 else CORNER)
		if lit == (k in [0, 3]):
			_glow(corner, SHUT, 24.0, 0.6)
			draw_rect(Rect2((corner - Vector2.ONE * 2.0).round(), Vector2.ONE * 4.0), SHUT)
	_glow(at, SHUT, 60.0, 0.16)


func _glow(at: Vector2, color: Color, radius: float, strength: float) -> void:
	draw_texture_rect(_halo, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(color, strength))
