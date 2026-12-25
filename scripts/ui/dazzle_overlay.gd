class_name DazzleOverlay
extends Control
## What a cat sees of a flashlight in its eyes (Flashlights): the screen turns whiter and
## whiter, and all white while it is blind. Under the HUD.

const CLEARING := 2.0 ## How fast it can see again, a second.

var characters: Node

var _white := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## How white the screen of `me` is to be (0..1).
static func whiteness(me: PlayerCharacter) -> float:
	if me == null or me.role != Rules.Role.CAT:
		return 0.0
	return 1.0 if me.blind else 0.85 * pow(me.dazzle, 1.3)


func _process(delta: float) -> void:
	var to := whiteness(characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null)
	var before := _white
	_white = maxf(to, _white - CLEARING * delta)
	if _white != before:
		queue_redraw()


func _draw() -> void:
	if _white > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 0.97, _white))
