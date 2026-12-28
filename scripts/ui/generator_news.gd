class_name GeneratorNews
extends Node
## A generator is done: everyone hears it wherever they are, the mice cheer together, and for
## a while it is pointed out (Pointers): an arrow to it, or its glow through the walls.

const SHOWN := 6.0 ## Seconds.
const DONE_COLOR := Color(0.4, 0.95, 0.5)

var characters: Node
var objects: MatchObjects

var _index := -1
var _left := 0.0


func report(index: int) -> void:
	_index = index
	_left = SHOWN
	SoundBoard.ui_from(self, "generator_done", -5.0)
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	if me and me.role == Rules.Role.MOUSE:
		SoundBoard.ui_from(self, "cheer", -4.0)


## The middle of the generator just finished, or Vector2.INF.
func spot() -> Vector2:
	return objects.generators[_index]["center"] if _left > 0.0 and objects else Vector2.INF


## Its cell (while there is a spot()).
func cell() -> Vector2i:
	return objects.generators[_index]["cell"]


func _process(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)
