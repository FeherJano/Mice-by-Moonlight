class_name EightWays
extends RefCounted
## A bot moves as a player on the keyboard does: only in the eight directions that WASD
## gives. Whatever way its mind wants to go becomes one of the two next to it, now this one,
## now that one, so that it still gets there. (Straight across at any angle its way was up to
## 8% shorter than any player's: it looked faster than it is.) Where it looks stays free, like
## the mouse pointer.

const STEP := PI / 4.0
const HOLD := 0.2 ## Seconds it keeps a direction that is still about right.
const TOO_FAR := deg_to_rad(40.0) ## Off the way it wants: another one at once.
const AHEAD := 0.8 ## Cells that have to be free in the direction it takes.

var _held := Vector2.ZERO
var _age := 0.0


## `wanted` as one of the eight directions, as long as it was.
func steer(me: PlayerCharacter, wanted: Vector2, delta: float) -> Vector2:
	if wanted.is_zero_approx():
		_held = Vector2.ZERO
		return Vector2.ZERO
	_age += delta
	var off := absf(_held.angle_to(wanted)) if _held != Vector2.ZERO else INF
	if off > TOO_FAR or _age > HOLD and off > STEP / 2.0 or off > 0.01 and not _is_free(me, _held):
		_held = _pick(me, wanted)
		_age = 0.0
	return _held * wanted.length()


## The nearest of the eight, or the one on the other side of `wanted` if that one is blocked.
func _pick(me: PlayerCharacter, wanted: Vector2) -> Vector2:
	var angle := wanted.angle()
	var nearest := roundf(angle / STEP)
	var first := Vector2.from_angle(nearest * STEP)
	if absf(first.angle_to(wanted)) < 0.01 or _is_free(me, first):
		return first
	var second := Vector2.from_angle((nearest + (1.0 if angle > nearest * STEP else -1.0)) * STEP)
	return second if _is_free(me, second) else first


static func _is_free(me: PlayerCharacter, way: Vector2) -> bool:
	var world := me.get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	return world == null or NavGrid.of(world).clear_line(me.position, me.position + way * AHEAD * Rules.CELL_SIZE, 0.3)
