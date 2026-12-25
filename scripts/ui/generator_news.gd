class_name GeneratorNews
extends Control
## A generator is done: everyone hears it wherever they are, the mice cheer together, and a
## notice under the match time tells it, with an arrow turning toward that generator and how
## many are left. EdgeIndicators points to it as well as long as the notice is up.

const SHOWN := 6.0 ## Seconds.
const DONE_COLOR := Color(0.4, 0.95, 0.5)

var characters: Node
var objects: MatchObjects
## The top of the notice (game.gd: under the time and the collapse bar).
var top := 78.0

var _index := -1
var _left := 0.0
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = get_theme_font("font", "SectionLabel")


func report(index: int) -> void:
	_index = index
	_left = SHOWN
	SoundBoard.ui_from(self, "generator_done", -5.0)
	var me := _me()
	if me and me.role == Rules.Role.MOUSE:
		SoundBoard.ui_from(self, "cheer", -4.0)


## The middle of the generator just finished, or Vector2.INF.
func spot() -> Vector2:
	return objects.generators[_index]["center"] if _left > 0.0 and objects else Vector2.INF


func text() -> String:
	if objects.powered:
		return "Generator done!  The gates have power"
	var left := maxi(objects.required_generators - objects.done_generators(), 0)
	return "Generator done!  %d to go" % left if left > 0 else "Generator done!"


func _me() -> PlayerCharacter:
	return characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null


func _process(delta: float) -> void:
	if _left > 0.0:
		_left = maxf(_left - delta, 0.0)
		queue_redraw()


func _draw() -> void:
	var me := _me()
	if _left <= 0.0 or me == null:
		return
	var fade := minf(_left / 0.6, 1.0)
	var grow := 1.0 + 0.25 * maxf(1.0 - (SHOWN - _left) / 0.25, 0.0) # it pops up
	var line := text()
	var wide := _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 108.0
	draw_set_transform(Vector2(size.x / 2.0, top + 22.0), 0.0, Vector2.ONE * grow)
	draw_rect(Rect2(-wide / 2.0, -22, wide, 44), Color(MatchHUD.BACKING, MatchHUD.BACKING.a * fade))
	draw_rect(Rect2(-wide / 2.0, -22, wide, 44), Color(DONE_COLOR, 0.8 * fade), false, 2.0)
	draw_texture_rect(MatchHUD.icon_texture("generator"), Rect2(-wide / 2.0 + 8, -18, 36, 36), false, Color(1, 1, 1, fade))
	draw_string(_font, Vector2(-wide / 2.0 + 52, 7), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UITheme.CREAM, fade))
	var way := me.position.direction_to(MapGenerator.seen_from(spot(), me.position))
	var middle := Vector2(wide / 2.0 - 26, 0)
	var side := way.orthogonal()
	var arrow := PackedVector2Array([middle + way * 15, middle - way * 11 + side * 11, middle - way * 5, middle - way * 11 - side * 11])
	draw_colored_polygon(arrow, Color(DONE_COLOR, fade))
	draw_set_transform(Vector2.ZERO)
