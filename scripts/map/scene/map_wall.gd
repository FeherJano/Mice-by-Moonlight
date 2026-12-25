@tool
class_name MapWall
extends Line2D
## A wall in a MapScene: a line through its points (drag them in the editor),
## any angle, as thick as its kind is (WallKind.thickness(): the width is set by it).
## Shown in the editor with its kind's pattern.

@export_enum("brick", "interior wall", "log wall", "wooden fence", "picket fence", "hedge", "tall hedge",
	"curtain", "glass", "wheat", "laundry") var kind := "brick":
	set(value):
		kind = value
		_look()


func _ready() -> void:
	_look()


func wall_kind() -> int:
	return MapScene.KINDS[kind]


func _look() -> void:
	width = WallKind.thickness(wall_kind())
	begin_cap_mode = Line2D.LINE_CAP_BOX
	end_cap_mode = Line2D.LINE_CAP_BOX
	joint_mode = Line2D.LINE_JOINT_SHARP
	default_color = Color.WHITE
	texture_mode = Line2D.LINE_TEXTURE_TILE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture = SpriteBank.fill(MapScene.KINDS.get(kind, WallKind.BRICK)) if Engine.is_editor_hint() or MapScene.preview else null
