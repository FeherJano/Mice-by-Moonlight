class_name HookSway
extends Node2D
## The steel hooks under the beams of the hooks nobody hangs on. From above a hook is only a
## line with a bloody point. It hangs still; now and then a breath of air tips it to one side
## and the other until it comes to rest. Only for the look, each peer has its own breeze.

const PIVOT := 15.0 ## Pixels from the middle of the post to where it hangs from the beam.
const LONG := 10.0 ## How far it reaches out from there.
const TURN := 0.42 ## Radians it swings aside at most.
const EVERY := 17.0 ## Seconds from one breath of air to the next, about.
const LASTS := 4.5
const SWINGS := 0.85 ## A second.
const OUTLINE := Color(0.06, 0.05, 0.06)
const STEEL := Color(0.6, 0.62, 0.66)
const SHINE := Color(0.88, 0.9, 0.9)
const BLOOD := Color(0.66, 0.07, 0.09)
const SHADOW := Color(0, 0, 0, 0.28)
const REACH := 48.0 ## Pixels outside the view where it is still drawn.

var objects: MatchObjects
var fog: FogOfWar

var _seen_ones := Node2D.new() ## Over the characters and the beams in view (FogOfWar's branches): one walks under them.
var _time := 0.0


func _ready() -> void:
	_seen_ones.name = "Seen"
	_seen_ones.z_as_relative = false
	add_child(_seen_ones)
	_seen_ones.z_index = 13
	_seen_ones.draw.connect(func() -> void: _draw_on(_seen_ones, true))


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	_seen_ones.queue_redraw()


## How far the hook on side `index` is tipped at `time`, -1 to 1.
static func tilt(index: int, time: float) -> float:
	var every := EVERY + 6.0 * sin(index * 2.4)
	var since := fposmod(time + index * 7.3, every)
	if since > LASTS:
		return 0.0
	var fades := minf(since * 3.0, 1.0) * pow(1.0 - since / LASTS, 1.4)
	return sin(since * TAU * SWINGS) * fades * (1.0 if index % 2 else -1.0)


func _draw() -> void:
	_draw_on(self, false)


func _draw_on(canvas: Node2D, seen: bool) -> void:
	if objects == null or not is_inside_tree():
		return
	var view := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_visible_rect()).grow(REACH)
	for index in objects.hooks.size():
		var hook: Dictionary = objects.hooks[index]
		if hook["occupant"] != 0 or not view.has_point(hook["center"]):
			continue
		var way := Vector2(hook["side"]).rotated(hook["turn"])
		var in_view := fog == null or not fog.enabled or fog.sees(hook["center"] + way * (PIVOT + LONG))
		if (in_view and (fog == null or not fog.busy_hooks.has(hook["cell"]))) == seen:
			_draw_hook(canvas, hook["center"] + way * PIVOT, way, tilt(index, _time))


## The eye it hangs by, the line of its bend, a little bowed when it tips over, and its point.
func _draw_hook(canvas: Node2D, at: Vector2, way: Vector2, tipped: float) -> void:
	var aside := way.orthogonal()
	var points: Array[Vector2] = []
	for k in int(LONG) + 1:
		var share := k / LONG
		points.append(at + way.rotated(tipped * TURN) * k + aside * (tipped * 2.6 * sin(share * PI)))
	for k in points.size():
		_dot(canvas, points[k] + Vector2(2, 3) - aside * tipped * 1.5, 3.0, SHADOW if k % 2 == 0 else Color(SHADOW, 0.12))
	for point in points:
		_dot(canvas, point, 4.0, OUTLINE)
	_dot(canvas, at, 6.0, OUTLINE)
	_dot(canvas, at, 4.0, STEEL.darkened(0.3))
	_dot(canvas, at, 2.0, OUTLINE)
	for k in range(2, points.size()):
		var share := k / LONG
		_dot(canvas, points[k], 2.0, BLOOD if share > 0.79 else STEEL)
	_dot(canvas, points[-1], 1.0, BLOOD.lightened(0.35))
	for k in range(2, 6):
		_dot(canvas, points[k] - Vector2(0.5, 0.5), 1.0, SHINE)


static func _dot(canvas: Node2D, at: Vector2, wide: float, color: Color) -> void:
	canvas.draw_rect(Rect2((at - Vector2.ONE * wide / 2.0).round(), Vector2.ONE * wide), color)
