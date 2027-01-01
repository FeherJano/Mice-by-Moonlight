class_name ActionMotion
extends RefCounted
## How a timed action looks from its start to its end: which pose a character is in, how
## far it leans into it, which way it is turned, and how far the thing it uses is open.
## Everything follows from the action's name and progress (0..1), which every peer
## knows, so nothing more is sent. The moving things themselves: ObjectMotion.

## action -> its phases: [until (progress), sheet, first frame, last frame,
## pixels forward at its start and end, half turns at its start and end (1 = around)].
## Forward is PlayerCharacter.action_way. The sheets: characters/<role>_<sheet>.png.
const MOUSE := {
	# Paws on the handles, one door and the other, in, around, and shut from inside.
	"hide in locker": [[0.10, "door", 0, 1, 0, -1, 0, 0], [0.36, "door", 1, 5, -1, -5, 0, 0], [0.57, "climb", 0, 3, -5, -3, 0, 0],
		[0.70, "inside", 5, 5, -1, 2, 0, 1], [1.0, "inside", 5, 0, 2, 2, 1, 1]],
	# One leap; the doors slam after it by themselves.
	"rush in the locker": [[0.75, "vault", 0, 2, 0, 0, 0, 0], [1.0, "inside", 5, 5, 0, 0, 0, 1]],
	# One door ajar, its head out: a look to one side, to the other; then the other door,
	# out, around, and it shuts them behind it.
	"leave locker": [[0.12, "inside", 0, 1, -2, 0, 0, 0], [0.18, "peek", 0, 0, 0, 3, 0, 0], [0.28, "peek", 1, 1, 3, 4, 0, 0],
		[0.38, "peek", 2, 2, 4, 4, 0, 0], [0.44, "peek", 3, 3, 4, 2, 0, 0], [0.52, "inside", 2, 5, 0, 2, 0, 0],
		[0.68, "climb", 0, 3, 2, 5, 0, 0],
		[0.77, "walk", 0, 1, 5, 5, 0, 1], [0.97, "door", 5, 0, 5, 0, 1, 1], [1.0, "walk", 0, 0, 0, 0, 1, 1]],
	# One leap again, right through the doors.
	"rush out of the locker": [[1.0, "vault", 1, 3, 2, 0, 0, 0]],
	"being pulled out": [[0.30, "pulled", 0, 0, 0, 0, 0, 0], [1.0, "pulled", 1, 12, 0, 0, 0, 0]],
	"being picked up": [[0.34, "crawl", 0, 3, 0, 0, 0, 0], [1.0, "pulled", 1, 12, 0, 0, 0, 0]],
	"drop pallet": [[0.35, "push", 0, 2, 0, 5, 0, 0], [1.0, "push", 2, 0, 5, -3, 0, 0]],
	"jump in the hatch": [[0.25, "crouch", 0, 1, 0, -3, 0, 0], [1.0, "vault", 0, 3, -3, 0, 0, 0]],
	# Up on the ledge, a look to both sides, over on its belly, and down on the far side.
	"slow vault": [[0.10, "over", 0, 0, 0, 0, 0, 0], [0.21, "over", 1, 1, 0, 1, 0, 0], [0.33, "over", 2, 2, 1, 1, 0, 0],
		[0.40, "over", 0, 0, 1, 0, 0, 0], [0.55, "over", 3, 3, 0, 0, 0, 0], [0.72, "over", 4, 4, 0, 0, 0, 0],
		[0.88, "over", 5, 5, 0, 0, 0, 0], [1.0, "over", 6, 6, 0, 0, 0, 0]],
	# Flung over it, and it stumbles where it comes down.
	"medium vault": [[0.10, "vault", 0, 0, 0, -3, 0, 0], [0.36, "vault", 1, 1, -3, 0, 0, 0], [0.56, "vault", 2, 3, 0, 3, 0, 0],
		[1.0, "stagger", 0, 3, 3, 0, 0, 0]],
	# Straight through, stretched out.
	"fast vault": [[0.75, "dive", 0, 0, 0, 0, 0, 0], [1.0, "dive", 1, 1, 0, 0, 0, 0]],
}
const CAT := {
	# Paws up on the ledge, a spring, perched there for a moment, a look down, and it pours
	# over the far side, fore paws first.
	"cat vault": [[0.08, "over", 0, 0, 0, -2, 0, 0], [0.17, "over", 1, 1, -2, 0, 0, 0], [0.30, "over", 2, 2, 0, 0, 0, 0],
		[0.44, "over", 3, 3, 0, 0, 0, 0], [0.56, "over", 4, 4, 0, 1, 0, 0], [0.74, "over", 5, 5, 1, 0, 0, 0],
		[0.86, "over", 6, 6, 0, 0, 0, 0], [1.0, "over", 7, 7, 0, 0, 0, 0]],
	# The doors torn open, its head in: left, right, nobody, and they are pushed shut.
	"open locker": [[0.10, "door", 0, 1, 0, -2, 0, 0], [0.36, "door", 1, 5, -2, -8, 0, 0], [0.46, "door", 5, 6, -8, 0, 0, 0],
		[0.58, "door", 6, 6, 0, 1, 0, 0], [0.72, "door", 7, 7, 1, 0, 0, 0], [0.80, "door", 5, 5, 0, -8, 0, 0], [1.0, "door", 5, 0, -8, -2, 0, 0]],
	# Somebody in there: seized, hauled out and heaved over the shoulder.
	"grab from locker": [[0.16, "grab", 0, 1, -4, 3, 0, 0], [0.5, "grab", 1, 3, 3, -8, 0, 0], [0.86, "grab", 4, 6, -8, -2, 0, 0], [1.0, "grab", 7, 7, -2, 0, 0, 0]],
	"pick up": [[0.34, "grab", 0, 1, 0, 3, 0, 0], [0.55, "grab", 2, 3, 3, 0, 0, 0], [0.88, "grab", 4, 6, 0, 0, 0, 0], [1.0, "grab", 7, 7, 0, 0, 0, 0]],
	"hook": [[0.2, "grab", 7, 6, 0, -2, 0, 0], [0.7, "hang", 0, 3, -2, 3, 0, 0], [1.0, "hang", 3, 0, 3, -3, 0, 0]],
	"break pallet": [[0.18, "smash", 0, 0, 0, -4, 0, 0], [0.30, "smash", 1, 2, -4, 3, 0, 0], [0.5, "smash", 3, 0, 3, -4, 0, 0],
		[0.66, "smash", 0, 0, -4, -5, 0, 0], [0.78, "smash", 1, 2, -5, 4, 0, 0], [1.0, "smash", 2, 3, 4, 0, 0, 0]],
	"kick generator": [[0.30, "kick", 0, 1, 0, -4, 0, 0], [0.46, "kick", 1, 1, -4, -5, 0, 0], [0.62, "kick", 2, 2, 3, 3, 0, 0], [1.0, "kick", 3, 0, 1, 0, 0, 0]],
	"close the hatch": [[0.25, "grab", 0, 1, 0, 4, 0, 0], [0.7, "smash", 0, 1, 2, 0, 0, 0], [1.0, "smash", 2, 2, 0, 3, 0, 0]],
}

## action -> how far a locker's doors are open: [progress, open 0..1] from point to point,
## or [progress, one door, the other].
const DOORS := {
	"hide in locker": [[0.0, 0.0, 0.0], [0.08, 0.0, 0.0], [0.20, 0.8, 0.0], [0.24, 1.0, 0.2], [0.36, 1.0, 1.0],
		[0.70, 1.0, 1.0], [0.80, 0.3, 1.0], [0.85, 0.0, 0.7], [0.96, 0.0, 0.0]],
	"rush in the locker": [[0.0, 0.5], [0.2, 1.0]],
	"leave locker": [[0.0, 0.0, 0.0], [0.05, 0.0, 0.0], [0.15, 0.5, 0.0], [0.42, 0.55, 0.0], [0.52, 1.0, 1.0],
		[0.77, 1.0, 1.0], [0.86, 0.2, 1.0], [0.89, 0.0, 0.7], [0.96, 0.0, 0.0]],
	"rush out of the locker": [[0.0, 0.5], [0.2, 1.0]],
	"open locker": [[0.0, 0.0], [0.10, 0.0], [0.36, 1.0], [0.81, 1.0], [0.98, 0.0]],
	"grab from locker": [[0.0, 1.0]],
}
## The cat sees who is in there from here on ("open locker"): its doors are open.
const DOORS_OPEN := 0.40
## After these the doors are left to slam.
const HURRIED := ["rush in the locker", "rush out of the locker"]

## action -> the way from where it began to where it ends, as [from, until] (progress):
## the server moves the character then (start_action()'s `to`).
const PATHS := {"hide in locker": [0.38, 0.62], "rush in the locker": [0.0, 0.8], "leave locker": [0.50, 0.70],
	"rush out of the locker": [0.0, 0.95], "being pulled out": [0.16, 0.6], "being picked up": [0.34, 0.8], "jump in the hatch": [0.25, 0.95]}
## vault -> how far across it is: [progress, 0..1] from point to point (else evenly).
const CROSSINGS := {
	"slow vault": [[0.0, 0.0], [0.10, 0.2], [0.40, 0.2], [0.56, 0.42], [0.72, 0.62], [0.90, 0.97], [1.0, 1.0]],
	"medium vault": [[0.0, 0.0], [0.08, 0.0], [0.56, 0.96], [1.0, 1.0]],
	"cat vault": [[0.0, 0.0], [0.08, 0.02], [0.17, 0.12], [0.30, 0.44], [0.56, 0.52], [0.76, 0.92], [0.88, 1.0], [1.0, 1.0]],
}
## vault -> [until (progress), how much bigger the body looks at the top of its leap].
const LEAPS := {"slow vault": [1.0, 0.06], "medium vault": [0.6, 0.22], "fast vault": [1.0, 0.12], "cat vault": [1.0, 0.1]}
## Where a mouse is over the cat's shoulder rather than in its paws: [from, until].
const LIFTS := {"being pulled out": [0.5, 0.9], "being picked up": [0.55, 0.9]}

## action -> the sounds on the way: [progress, sound].
const SOUNDS := {
	"hide in locker": [[0.09, "door_open"], [0.94, "door_close"]],
	"rush in the locker": [[0.0, "locker"], [0.999, "door_slam"]],
	"leave locker": [[0.06, "door_open"], [0.94, "door_close"]],
	"rush out of the locker": [[0.0, "locker"], [0.999, "door_slam"]],
	"open locker": [[0.10, "locker"], [0.96, "door_close"]],
	"grab from locker": [[0.14, "grab"], [0.55, "grab"]],
	"pick up": [[0.36, "grab"], [0.6, "grab"]],
	"break pallet": [[0.28, "pallet"]],
	"close the hatch": [[0.88, "hatch"]],
	# (A slow vault makes no sound at all.)
	"medium vault": [[0.0, "vault"], [0.25, "vault_clatter"], [0.56, "vault_land"]],
	"fast vault": [[0.0, "vault_dash"]],
	"cat vault": [[0.0, "vault"]],
	"fall": [[0.0, "vault_dash"]],
}


## How a character busy with `action` looks at `progress`: {sheet, frame, forward
## (pixels), turn (half turns)}; empty if the action has no phases.
static func pose(cat: bool, action: String, progress: float) -> Dictionary:
	var phases: Array = (CAT if cat else MOUSE).get(action, [])
	var from := 0.0
	for phase: Array in phases:
		if progress < phase[0] or phase == phases[-1]:
			var t := clampf((progress - from) / (phase[0] - from), 0.0, 1.0)
			var steps: int = absi(phase[3] - phase[2]) + 1
			var step := mini(int(t * steps), steps - 1) * signi(phase[3] - phase[2])
			var eased := t * t * (3.0 - 2.0 * t)
			var frame: int = phase[2] + step
			if phase[1] == "pulled" and frame > 3:
				frame = 1 + (frame - 1) % 3 # (kicking on)
			return {"sheet": phase[1], "frame": frame, "forward": lerpf(phase[4], phase[5], eased),
				"turn": lerpf(phase[6], phase[7], eased)}
		from = phase[0]
	return {}


## How far each of a locker's two doors is open at `progress` of `action`.
static func doors(action: String, progress: float) -> Vector2:
	var points: Array = DOORS[action]
	return Vector2(along(points, progress), along(points, progress, points[0].size() - 1))


## The value (number `which` of each point) at `progress` along `points` [[progress, value], ...].
static func along(points: Array, progress: float, which := 1) -> float:
	for k in points.size():
		if progress < points[k][0]:
			if k == 0:
				return points[0][which]
			return lerpf(points[k - 1][which], points[k][which], (progress - points[k - 1][0]) / (points[k][0] - points[k - 1][0]))
	return points[-1][which]


## How much of `span` [from, until] has gone by at `progress`, eased.
static func share(span: Array, progress: float) -> float:
	return smoothstep(span[0], span[1], progress)
