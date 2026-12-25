class_name SoftSway
extends Node
## Hedges, wheat, bushes, washing and curtains move where someone goes through them: they
## bend the way one walks, and swing back when one is out or stands still. Only for
## show, on each peer by itself, and only for characters this peer sees: a wall must not
## tell where a hidden one is.
##
## The bending is done by a shader (SoftWalls.material()) all layers with such walls use. It moves
## only what is drawn with the alpha SoftWalls.BENDS, and draws it opaque.

const MOST := 8 ## Places that move at once (the size of the shader's arrays).
const BEND := 7.0 ## How far it is pushed at a full run (pixels).
const STIFF := 130.0 ## How hard it springs back,
const DAMP := 7.0 ## and how soon it comes to rest.

var characters: Node2D
var world: WorldMap
## Who bends what: character id -> {at, bend, speed, last (where it was), inside}.
var places := {}


func _exit_tree() -> void:
	SoftWalls.material().set_shader_parameter("count", 0)


func _physics_process(delta: float) -> void:
	for character: PlayerCharacter in characters.get_children():
		_follow(character, delta)
	var bent := PackedVector4Array()
	for id: int in places.keys():
		var place: Dictionary = places[id]
		if not place["inside"]:
			_spring(place, Vector2.ZERO, delta)
			if place["bend"].length() < 0.1 and place["speed"].length() < 1.0:
				places.erase(id)
				continue
		if bent.size() < MOST:
			bent.append(Vector4(place["at"].x, place["at"].y, place["bend"].x, place["bend"].y))
	var count := bent.size()
	bent.resize(MOST)
	SoftWalls.material().set_shader_parameter("places", bent)
	SoftWalls.material().set_shader_parameter("count", count)


func _follow(character: PlayerCharacter, delta: float) -> void:
	var id := character.peer_id
	var at := character.position
	if not character.visible or character.posture == Rules.Posture.CARRIED or not world.soft.touches(at):
		if places.has(id):
			places[id]["inside"] = false
		return
	if not places.has(id):
		places[id] = {"at": at, "bend": Vector2.ZERO, "speed": Vector2.ZERO, "last": at}
	var place: Dictionary = places[id]
	var moved: Vector2 = (at - place["last"]) / delta if place.get("inside", false) else Vector2.ZERO
	place["inside"] = true
	place["last"] = at
	place["at"] = at
	var full := Rules.MOUSE_RUN_SPEED * Rules.CELL_SIZE
	_spring(place, (moved / full).limit_length(1.0) * BEND, delta)


static func _spring(place: Dictionary, target: Vector2, delta: float) -> void:
	place["speed"] += ((target - place["bend"]) * STIFF - place["speed"] * DAMP) * delta
	place["bend"] += place["speed"] * delta
