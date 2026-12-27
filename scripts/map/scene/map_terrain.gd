@tool
class_name MapTerrain
extends Polygon2D
## Terrain in a MapScene with a free outline (a Polygon2D: drag its points in the
## editor): a rock, a pond, bushes ... of any shape. It stops movement and hides
## as its outline shows; the cell grid has no say in it. Its outline must not
## cross itself.

@export_enum("rock", "low rock", "water", "bush", "thicket", "log pile", "shed", "furniture") var kind := "rock":
	set(value):
		kind = value
		_look()


func _ready() -> void:
	_look()


func wall_kind() -> int:
	return MapScene.KINDS[kind]


func _look() -> void:
	color = Color.WHITE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture = SpriteBank.fill(MapScene.KINDS.get(kind, WallKind.ROCK)) if Engine.is_editor_hint() or MapScene.preview else null
