class_name Sight
extends RefCounted
## Line of sight between two characters. Used by the fog (what this peer draws) and
## by the server (chases), so both agree on who sees whom.
##
## A target is seen when it is in the viewer's range and field of view, no opaque
## wall at least as high as the viewer is in between, and it is not in the hidden
## zone close behind a lower wall (Rules.hidden_zone()). Through hedges, wheat,
## washing and curtains it is seen close behind, if enough of it shows in the scraps (SoftWalls).


## `look` overrides the viewer's facing (the owning peer uses its own cursor aim,
## which is ahead of the facing the server sends back).
static func can_see(viewer: PlayerCharacter, target: PlayerCharacter, world: WorldMap, look := Vector2.ZERO) -> bool:
	if target.posture == Rules.Posture.HIDING:
		return false # inside a locker
	var origin := viewer.global_position
	var target_at := target.global_position
	if MapGenerator.levels.size() > 1:
		target_at = MapGenerator.view_position(target_at, origin, world) # from upstairs: down on the ground
		if target_at == Vector2.INF:
			return false
	var offset := target_at - origin
	var distance := offset.length()
	var near := viewer.role == Rules.Role.CAT and distance <= Rules.CAT_NEAR_SIGHT * Rules.CELL_SIZE
	if distance > viewer.view_range() * Rules.CELL_SIZE or (not near and not in_view_angle(viewer, offset.angle(), look)):
		return false
	var height := viewer.height()
	var query := PhysicsRayQueryParameters2D.create(origin, target_at, WorldMap.sight_mask(height))
	if world:
		# A staircase or a hill hides what is behind it, not who stands on it (or looks from it);
		# a locker not from the mouse in it, who looks out all around.
		query.exclude = world.bodies_under([origin, target_at])
	if not viewer.get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		return false
	if world == null:
		return true
	for wall: Array in world.low_walls_between(origin, target_at, height):
		if distance - wall[1] < Rules.hidden_zone(height, wall[2], target.height(), wall[0]):
			return false
	return open_share(viewer, target, world) >= SoftWalls.LEAST_SHARE


## How much of `target` shows through the hedges, wheat and curtains between (0 to 1).
static func open_share(viewer: PlayerCharacter, target: PlayerCharacter, world: WorldMap) -> float:
	if world == null:
		return 1.0
	var origin := viewer.global_position
	var at := target.global_position
	if MapGenerator.levels.size() > 1:
		at = MapGenerator.view_position(at, origin, world)
		if at == Vector2.INF:
			return 0.0
	return world.soft.open_share(origin, at, Rules.PLAYER_RADIUS * Rules.CELL_SIZE, viewer.height())


## True if `angle` (radians, world space) is inside the viewer's field of view,
## centred on `look` or, if that is zero, on the viewer's facing.
static func in_view_angle(viewer: PlayerCharacter, angle: float, look := Vector2.ZERO) -> bool:
	return in_cone(view_cone(viewer, look), angle)


static func in_cone(cone: Vector2, angle: float) -> bool:
	return cone.y >= PI or absf(angle_difference(cone.x, angle)) <= cone.y + 0.001


## The viewer's field of view: x its middle, y how far it goes to either side (radians).
static func view_cone(viewer: PlayerCharacter, look := Vector2.ZERO) -> Vector2:
	var half_angle := deg_to_rad(Rules.view_angle(viewer.role)) / 2.0
	var center := (viewer.facing if look.is_zero_approx() else look).angle()
	return Vector2(center, half_angle)
