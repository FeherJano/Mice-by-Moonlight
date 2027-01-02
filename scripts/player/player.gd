class_name PlayerCharacter
extends CharacterBody2D
## One character, cat or mouse.
##
## Server authoritative: only the server runs movement, timers and health changes.
## ServerSync replicates position, health, facing and posture to every peer; the
## Input child carries the owner's input to the server. The node name is the
## owner's peer id.
##
## Health: a hit turns HEALTHY into INJURED (with a short speed boost) and INJURED into
## DYING; a DYING mouse can't move and dies when its timer runs out.
## The cat attacks with the attack button toward where it looks: a swipe, or a
## lunge if the button is held (see Rules.LUNGE_AFTER). It is slowed after a
## hit, and a little less after a miss.
##
## Characters collide with each other (body blocking), except mice that are down:
## dying, carried, hooked, dead or escaped.
##
## Mice walk, run (Shift) or crouch (Ctrl); crouching also makes them lower, so
## they can hide behind low walls. Space vaults through a window or gap next to
## the character: it can't move or dodge until the vault is over.
##
## Space and E are passed to MatchRules first (space_handler, interact_handler):
## Space drops a pallet, picks up a dying mouse, hooks it or breaks a pallet; E
## held repairs, heals, unhooks or opens a gate, and lets a dying mouse recover. A mouse that is healed holds still for it
## (be_healed()), unless it runs. Timed actions (start_action())
## and stuns hold the character in place. A carried mouse rides on the cat and
## frees itself by wiggling (alternating left and right); a hooked mouse goes
## through the hook stages and dies at the end of the second one.

const CAT_COLOR := Color(0.9, 0.2, 0.2)
const MOUSE_COLOR := Color(0.3, 0.85, 0.35)
const BLOOD_COLORS: Array[Color] = [Color(0.48, 0.05, 0.07), Color(0.71, 0.14, 0.15)]
const STUN_COLOR := Color(1.0, 0.95, 0.3)
const SWIPE_COLOR := Color(1.0, 0.85, 0.85, 0.7)
const CLOUD_COLORS := [Color(0.42, 0.3, 0.55), Color(0.62, 0.52, 0.72), Color(0.3, 0.24, 0.38)]
const BODY_LAYER := 2

## Server: a mouse started a fast or medium vault at `at` (pixels).
signal loud_noise(at: Vector2)
## Server: this character did something worth points (a key of Rules.SCORES).
signal did(deed: String)

## Set from spawn data before the node enters the tree, on every peer. In Infection Tag a mouse
## becomes a cat (turn_into_cat()).
@export var role := Rules.Role.MOUSE:
	set(value):
		role = value
		_update_body()
		queue_redraw()
## Its furs, role -> index in Skins.LOOKS.
var looks := Skins.plain()
var display_name := ""
var peer_id := 1
## A bot of the lobby: the server plays it.
var is_bot := false
## Later cat types differ in height (a 3 high cat sees over medium walls).
var cat_height := Rules.CAT_HEIGHT

@export var health := Rules.Health.HEALTHY:
	set(value):
		if value != health: # (healing begins anew: what it gathered on the ground is no use on its feet)
			heal_progress = 0.0
			heal_paid = 0.0
		health = value
		if is_node_ready():
			$NameLabel.visible = health != Rules.Health.ESCAPED
		_update_body()
		queue_redraw()
@export var facing := Vector2.RIGHT:
	set(value):
		facing = value
		queue_redraw()
@export var posture := Rules.Posture.STAND:
	set(value):
		posture = value
		_update_body()
		queue_redraw()
## The cat is swiping or lunging (for drawing).
@export var attacking := false:
	set(value):
		if attacking and not value:
			_follow = 0.0
		elif value and not attacking:
			_strike = 0.0
		attacking = value
		queue_redraw()
## What came of the cat's last attack, while that slows it down (for drawing).
@export var aftermath := Aftermath.NONE:
	set(value):
		aftermath = value
		_since_attack = 0.0
		queue_redraw()
## A mouse being chased (see Rules.CHASE_BUFFER).
@export var in_chase := false
## Vault cells (grid indices) this mouse can't use right now.
@export var blocked_windows := PackedInt32Array()
## What the character is busy with ("" for nothing) and how far along, for the HUD.
@export var action_name := ""
## The way it faces what it is busy with (the cat may look elsewhere meanwhile).
@export var action_way := Vector2.RIGHT
@export var action_progress := 0.0:
	set(value):
		action_progress = value
		queue_redraw()
## Whom it heals now (peer id; only while action_name is "heal"), so that one can see it, too;
## of one "being healed": who heals it.
@export var action_target := 0
## A mouse moving at running speed: it leaves scratch marks (see ScratchMarks).
@export var running := false
## A mouse's item, its charge left (0..1) and whether it is using it right now.
@export var item := Rules.Item.NONE
@export var item_charge := 0.0
@export var using_item := false
@export var item_quality := Rules.Quality.COMMON
## Of a mouse with a flashlight: the cat it shines at (id, 0 for none) and the point to hold
## the light on, in pixels from the middle of that cat. Of a cat: how dazzled it is (0..1),
## and that it sees nothing at all (see Flashlights).
@export var light_target := 0
@export var light_spot := Vector2.ZERO
@export var dazzle := 0.0
@export var blind := false
## A cat's share of its view distance: less for a while after a pallet hit it (Rules.dazed_sight()).
@export var sight := 1.0
## For a mouse: how strongly it feels the terror radius, 0..1 (set by the server,
## so the client needs no cat position for the heartbeat).
@export var terror := 0.0
## The cat carries a mouse (known on every peer, for the hook arrows).
@export var is_carrying := false
## Which way the mouse it carries pulls the cat now, as a share of its speed (known on
## every peer: its owner predicts its own movement).
@export var tug := Vector2.ZERO
## A ghost (Cheats): it flies through everything, touches nobody and can't be hit.
@export var ghost := false:
	set(value):
		ghost = value
		self_modulate.a = 0.5 if ghost else 1.0
		_update_body()
## Its perk (Perks), from the spawn data: every peer knows it, but only its player is told.
var perk := Perks.Perk.NONE
## The perk is at work (sprint burst, insidious), and the seconds until it can be again.
@export var perk_active := false
@export var perk_rest := 0
## The cat's bloodlust tier, 0 to 3 (see Rules.BLOODLUST_TIMES).
@export var bloodlust := 0
## Times this mouse has been hooked, and the current hook stage (1 or 2; DEAD_ON_HOOK).
@export var hook_count := 0
@export var hook_stage := 0

## Server: MatchRules' handlers. space_handler(character) -> bool takes a Space
## press if it has a use for it; interact_handler(character, delta) -> bool runs
## while E is held and returns true while it is doing something.
var space_handler: Callable
var interact_handler: Callable
## item_handler(character, delta) -> bool: using an item that needs standing still.
var item_handler: Callable
## Server: the mouse this cat carries, or the cat carrying this mouse.
var carrying: PlayerCharacter:
	set(value):
		carrying = value
		is_carrying = value != null
		tug = Vector2.ZERO
		_tug_left = 0.0
var carried_by: PlayerCharacter
## Server: the hook this mouse hangs on (index in MatchObjects.hooks), or -1.
var hook_index := -1
const DEAD_ON_HOOK := 3 ## hook_stage of a mouse that died there.
const DEAD_COLOR := Color(0.5, 0.45, 0.5) ## The tint of one that hangs there dead.
## Seconds left of the hook stage it is in (in quarters), for everyone to see; below 0 in overtime.
@export var hook_left := 0.0:
	set(value):
		if value != hook_left:
			hook_left = value
			queue_redraw()
## Skill checks failed on this hook, and (server) how many of them were the last ones in a row.
@export var hook_fails := 0:
	set(value):
		if value > hook_fails:
			_slipped_at = Time.get_ticks_msec()
		hook_fails = value
		queue_redraw()
var fails_in_row := 0
## Its clock stands still, after a great skill check.
@export var hook_frozen := false:
	set(value):
		hook_frozen = value
		queue_redraw()
var _freeze_left := 0.0
var struggled := false ## Server: it had its first skill check of the second stage.
var _slipped_at := -INF
## It was just hit: for a moment it runs through others, so that nobody can box it in.
@export var slips := false:
	set(value):
		slips = value
		_update_body()
var _slip_left := 0.0
## Server: how often it tried to get off this hook by itself.
var unhook_tries := 0
## Server: the locker this mouse hides in (index in MatchObjects.lockers), or -1.
var locker_index := -1
var _locker_exit := Vector2.ZERO
## Server: progress of healing this mouse, 0..1.
var heal_progress := 0.0
var _held_left := 0.0 # seconds it is still held by the one that heals it (be_healed())
var _no_heal_left := 0.0 # it broke away: seconds until it can be held again
var _ran := false # the run key was down in the last frame
var heal_paid := 0.0 ## Up to where of that its medkit has been charged for (MatchRules._heal_self()).

## Client: the last position and facing the server sent, and when (seconds).
var net_position := Vector2.ZERO
var last_net_time := -INF
## Server: the owner's input frame used last (sent back for prediction).
var processed_seq := 0
var _predicted := {} # client, own character: input_seq -> position after that frame

# Server side state.
var _boost_time := 0.0
## Seconds until it may do anything (the countdown before the match). Every peer counts
## it down for itself; only the server's counts.
var start_wait := 0.0
## Seconds of bleeding out left (see Rules.DYING_TIME); never refilled in a match.
@export var bleed_left := Rules.DYING_TIME
var _hit_cooldown := 0.0
var _momentum := Vector2.ZERO # cells per second, see Rules.MOMENTUM_TIME
var _moved_from := Vector2.ZERO # where it was before this frame's movement
var _run_up := 0.0 # cells run in one straight line, see _track_run_up()
var _run_direction := Vector2.ZERO
var _rush := Vector2.ZERO # the way of the last run-up long enough for a fast vault
var _rush_until := -1.0 # _clock until it still counts, see Rules.VAULT_LATE
var _fast_vault := false
var _looking := 0.0 # how far it has its binoculars up (0 to 1)
var _far := 1.0 # times its view distance with them, see Rules.BINOCULARS_SIGHT
var _clock := 0.0 # seconds since spawn, for the timers below
var _chase_left := 0.0
var _window_vaults := {} # vault cell -> vaults in this chase
var _blocked_until := {} # vault cell -> _clock when it opens again
var _reblock_until := {} # vault cell -> _clock until one more vault blocks it again
var _vault_presses_seen := 0
var _vault_request := 0.0
## Cells from the middle of an opening at which one can still climb it.
const VAULT_FROM := 0.5 + Rules.PLAYER_RADIUS + Rules.VAULT_REACH
var _vault_from := Vector2.ZERO
var _vault_to := Vector2.ZERO
var _vault_time := 0.0
var _vault_duration := 0.0
var _last_vault := ""
var _stun_left := 0.0
var _dazed_for := INF # seconds since a pallet hit this cat
var _action_left := 0.0
var _action_total := 0.0
var _action_done: Callable
var _action_from := Vector2.ZERO # where it began and where it takes the character, INF nowhere
var _action_to := Vector2.INF
var _action_heard := -1.0 # its sounds up to this progress have been played
var _hook_left := 0.0
var _wiggle := 0.0
var _wiggle_side := 0
var _wiggle_window := 0.0
var _tug_left := 0.0 # seconds until the pull or the pause ends
var _blind_left := 0.0
var _perk_left := 0.0
var _perk_rest_left := 0.0
var _still_for := 0.0 # seconds the cat has stood still
var _stood_at := Vector2.ZERO
var _attack_presses_seen := 0
var _attack_time := -1.0 # seconds into the current swipe or lunge, -1 when not attacking
var _attack_held := false # the button has been down ever since the current attack began
var _cooldown_slowdown := 1.0
var _cooldown_total := 0.0
var _chase_time := 0.0
var _chase_lost := 0.0

@onready var _input: PlayerInput = $Input
@onready var _camera: Camera2D = $Camera2D


func _enter_tree() -> void:
	peer_id = str(name).to_int()
	# In a dev test run both characters take input from this peer (see PlayerInput).
	$Input.set_multiplayer_authority(home_peer())


## The peer whose player (or bot) this is: the one that gives its input and is told what
## the character learns.
func home_peer() -> int:
	return 1 if Network.test_mode or is_bot else peer_id


func _ready() -> void:
	$Shape.shape.radius = Rules.PLAYER_RADIUS * Rules.CELL_SIZE
	$NameLabel.text = display_name
	_fit_camera()
	if peer_id == Network.local_character_id():
		_camera.enabled = true
		_camera.make_current()
	queue_redraw()


## Pixel distance per animation frame (a step), by sheet; the actions run by time
## instead (frames per second).
const STEP_PIXELS := {"walk": 9.0, "run": 13.0, "crouch": 6.0, "crawl": 5.0}
const ACTION_FPS := {"work": 6.0, "heal": 5.0, "self_heal": 3.0, "search": 7.0, "unhook": 5.0, "hang": 1.5, "hook_dead": 1.0,
	"struggle": 7.0, "hang_bad": 4.0, "carried": 5.0, "stagger": 9.0, "lever": 4.0, "fall": 13.0}
const FRAME_COUNT := {"hang": 8, "struggle": 8, "hang_bad": 12} ## (4 if not here)
## Actions (action_name) without phases of their own (those: ActionMotion) and the
## animation each repeats.
const MOUSE_ACTIONS := {"repair": "work", "heal": "heal", "unhook": "unhook", "open gate": "lever",
	"search chest": "search", "medkit": "self_heal", "land": "stagger"}
const CAT_ACTIONS := {"land": "stagger"}
enum Aftermath { NONE, HIT, MISS }
const GHOST_GAP := 10.0 ## Pixels between the after-images of a fast vault.
## The cat's swing (sheet "strike"): [seconds, frame] until each frame ends. Still at it after
## that it is a lunge. The attack itself is over when it hits: the paw goes on (FOLLOW).
const SWING := [[0.06, 0], [0.11, 1], [0.16, 2], [0.22, 3]]
const FOLLOW := [[0.07, 3], [0.15, 4], [0.24, 5]]
const DAZED_SHAKING := 1.0 ## Seconds after which a stunned cat shakes its head.
const NECK := 10.0 ## Pixels from the middle of a walking cat to its head.
const BODY_TURN := 11.0 ## How fast its body turns after its head and feet, radians a second.
## The cat's body goes where it walks, its head looks at the cursor (`facing`).
var _body_way := Vector2.RIGHT
var _walk_way := Vector2.RIGHT
var _following := false # its body is turning after its head
var _stood := 1.0 # seconds since it last moved
var _walked := 0.0
var _last_drawn_at := Vector2.INF
const HANG := 5.0 ## Pixels from where a hooked mouse is to where it hangs: the hook in its back.
const PANG_TIME := 1.6 ## Seconds a mouse writhes when its second hook stage begins.
const IMPALED := 0.45 ## Progress of the cat's hooking from which the mouse is hung up (sheet "impaled").
const GLIDE := 220.0 ## Pixels a second at which a drawn body comes up with its pose.
var _frame := -1
## How the current action has it look now (ActionMotion.pose()), empty without phases.
var _pose := {}
## The drawn body, off its position (pixels), and its size.
var _shift := Vector2.ZERO
var _size := 1.0
var _shown_animation := ""
var _fell := false # off the hook it died on
var _hung_stage := 0 # hook_stage as last drawn
var _pang := 0.0 # seconds it still writhes, as the second stage takes hold of it
## Seconds into the cat's swing, into what follows it (-1: nothing), and since its attack ended.
var _strike := 0.0
var _follow := -1.0
var _since_attack := 0.0
var _animation_time := 0.0
## A fall from an upper floor, as it is drawn: seconds since the edge (-1: none), and where that was, off the
## landing spot. Its own player sees it at once, everybody else when the action "fall" comes.
var _falling := -1.0
var _fall_from := Vector2.ZERO
var _landed := INF # seconds since it came down
var _hard := false # from an upper floor, not off a hill
var _shown_action := ""
const FALL_GROWS := 0.6 ## How much bigger a body looks high above the ground.
const DUST_TIME := 0.5
const DUST := [Color(0.74, 0.7, 0.62), Color(0.6, 0.57, 0.52), Color(0.84, 0.81, 0.75)]


## Steps the animation on: walking with the distance moved, actions with time
## (the same on every peer: they only use synced state).
func _process(delta: float) -> void:
	if _last_drawn_at != Vector2.INF:
		_walked += position.distance_to(_last_drawn_at)
		if role == Rules.Role.CAT:
			_turn_body(position - _last_drawn_at, delta)
	_last_drawn_at = position
	_step_fall(delta)
	if is_looking_far():
		_far = Rules.BINOCULARS_SIGHT[item_quality]
	_looking = move_toward(_looking, 1.0 if is_looking_far() else 0.0, delta / Rules.BINOCULARS_RAISE)
	_pose = {} if posture in [Rules.Posture.STUNNED, Rules.Posture.CARRIED] \
		else ActionMotion.pose(role == Rules.Role.CAT, action_name, action_progress)
	_settle(delta)
	_pang = maxf(_pang - delta, 0.0) if health == Rules.Health.HOOKED else 0.0
	if hook_stage != _hung_stage:
		if _hung_stage == 1 and hook_stage == 2 and health == Rules.Health.HOOKED:
			_pang = PANG_TIME
		_hung_stage = hook_stage
	var animation := _animation()
	if health != Rules.Health.DEAD:
		_fell = false
	elif _shown_animation == "hook_death" and animation != "hook_death":
		_fell = true
	if animation != _shown_animation:
		_shown_animation = animation
		_animation_time = 0.0
		queue_redraw()
	_animation_time += delta
	_strike += delta
	_since_attack += delta
	if _follow >= 0.0:
		_follow += delta
		if _follow >= FOLLOW[-1][0]:
			_follow = -1.0
	var frame := 0
	if not _pose.is_empty():
		frame = _pose["frame"]
	elif animation == "inside":
		frame = 0
	elif animation == "strike":
		frame = _strike_frame()
		queue_redraw() # (the claw marks)
	elif animation == "dazed":
		frame = _dazed_frame()
		queue_redraw() # (the stars)
	elif ACTION_FPS.has(animation):
		frame = int(_animation_time * ACTION_FPS[animation]) % FRAME_COUNT.get(animation, 4)
	elif animation == "impaled":
		frame = mini(int((_carrier().action_progress - IMPALED) / (1.0 - IMPALED) * 6.0), 5)
	elif animation == "pang":
		frame = int(_animation_time * 11.0) % 5
	elif animation == "hook_death":
		frame = mini(int(_animation_time / Rules.HOOK_DEATH_TIME * 13.0), 11)
	else:
		frame = int(_walked / STEP_PIXELS.get(animation, 9.0)) % 4
	if health == Rules.Health.HOOKED or animation in ["impaled", "hook_death"]:
		queue_redraw() # (the blood)
	if frame != _frame or action_name == "fast vault" or _falling >= 0.0 or _landed < DUST_TIME + 0.1 or aftermath != Aftermath.NONE:
		_frame = frame
		queue_redraw()


## The frame of the cat's swing or lunge now, or of what comes after it.
func _strike_frame() -> int:
	var lunged: bool = _strike - maxf(_follow, 0.0) > SWING[-1][0]
	if attacking:
		return 6 if lunged else SWING[SWING.find_custom(func(entry: Array) -> bool: return _strike <= entry[0])][1]
	for entry: Array in FOLLOW:
		if _follow < entry[0]:
			return 7 if lunged and entry[1] == 3 else entry[1]
	return 5


func _dazed_frame() -> int:
	if _animation_time < 0.12:
		return 0
	if _animation_time < 0.3:
		return 1
	return 2 + int(_animation_time * 7.0) % 4 if _animation_time < DAZED_SHAKING else 6 + int(_animation_time * 13.0) % 2


## Runs the drawn fall on, and the dust where it ends.
func _step_fall(delta: float) -> void:
	_landed += delta
	if action_name != _shown_action:
		if action_name == "land":
			_hard = _shown_action == "fall" or _falling >= 0.0
			_landed = 0.0
		elif action_name == "fall" and _falling < 0.0:
			_begin_fall(Vector2.ZERO)
		_shown_action = action_name
	if _falling >= 0.0:
		_falling += delta
		if _falling >= Rules.FALL_TIME and action_name != "fall":
			_falling = -1.0


func _begin_fall(from: Vector2) -> void:
	_falling = 0.0
	_fall_from = from


## On its way down from an upper floor (its position is where it will land), alone or on the shoulder of a cat.
func is_falling() -> bool:
	return _faller()._falling >= 0.0


func _faller() -> PlayerCharacter:
	var cat := _carrier() if posture == Rules.Posture.CARRIED else null
	return cat if cat else self


## How far down it is, 0 to 1: slowly at first, then faster and faster.
func fallen() -> float:
	var since := _faller()._falling
	return pow(clampf(since / Rules.FALL_TIME, 0.0, 1.0), 1.8) if since >= 0.0 else 1.0


## Seconds since it hit the ground after a fall from an upper floor.
func since_impact() -> float:
	return _faller()._landed if _faller()._hard else INF


## Where the edge was, in the world of the ground.
func fell_from() -> Vector2:
	return position + _faller()._fall_from


## Moves the drawn body toward where its pose has it: a step into what it does, up on
## the cat's shoulder, over to the hook.
func _settle(delta: float) -> void:
	var to := Vector2.ZERO
	var size := 1.0
	if not _pose.is_empty():
		to = action_way * _pose["forward"]
	if posture == Rules.Posture.CARRIED:
		var hung := 0.0
		var cat := _carrier()
		if cat and cat.action_name == "hook":
			hung = ActionMotion.share([0.25, 0.7], cat.action_progress)
		to = _over_shoulder(facing).lerp(facing * HANG, hung)
		size = lerpf(0.8, 1.0, hung) + 0.15 * sin(PI * hung)
	elif health == Rules.Health.HOOKED or health == Rules.Health.DEAD and hook_stage == DEAD_ON_HOOK:
		to = facing * (HANG - (3.0 * action_progress if action_name == "free itself" else 0.0))
	elif ActionMotion.LIFTS.has(action_name):
		var up := ActionMotion.share(ActionMotion.LIFTS[action_name], action_progress)
		to = _over_shoulder(action_way) * up
		size = lerpf(1.0, 0.8, up) + 0.15 * sin(PI * up)
	elif action_name == "jump in the hatch":
		size = lerpf(1.0, 0.35, smoothstep(0.55, 1.0, action_progress)) + 0.12 * sin(PI * action_progress)
	elif ActionMotion.LEAPS.has(action_name):
		var leap: Array = ActionMotion.LEAPS[action_name]
		size = 1.0 + leap[1] * sin(PI * minf(action_progress / leap[0], 1.0))
	elif action_name == "land":
		size = 1.0 + 0.15 * maxf(1.0 - action_progress * 5.0, 0.0)
	var faller := _faller()
	if faller._falling >= 0.0: # (up there it is as big as it was, then the ground comes)
		var high := 1.0 - faller.fallen()
		_shift = to * size + faller._fall_from * high
		_size = size * (1.0 + FALL_GROWS * high * smoothstep(0.0, 0.14, faller._falling))
		queue_redraw()
		return
	var shift := _shift.move_toward(to, GLIDE * delta)
	var grown := move_toward(_size, size, 4.0 * delta)
	if shift != _shift or grown != _size:
		_shift = shift
		_size = grown
		queue_redraw()


## Where a mouse lies on a cat that looks along `way`: its head beside the cat's.
static func _over_shoulder(way: Vector2) -> Vector2:
	return way.orthogonal() * -5.0 - way * 2.0


## In its last spasms: Rules.HOOK_DEATH_TIME, then the hook is broken and it hangs there dead.
func dies_on_hook() -> bool:
	return health == Rules.Health.DEAD and hook_stage == DEAD_ON_HOOK \
		and (_shown_animation != "hook_death" and not _fell or _shown_animation == "hook_death" and _animation_time < Rules.HOOK_DEATH_TIME)


## The cat that carries this mouse, on any peer (carried_by is known to the server only).
func _carrier() -> PlayerCharacter:
	var nearest: PlayerCharacter = null
	for node in get_parent().get_children():
		var c := node as PlayerCharacter
		if c and c.role == Rules.Role.CAT and c.is_carrying \
			and (nearest == null or c.position.distance_to(position) < nearest.position.distance_to(position)):
			nearest = c
	return nearest


## Turns the cat's body: along `moved` (this frame's way), backward if it backs away
## from what it looks at; standing, after its head once that is far to one side.
func _turn_body(moved: Vector2, delta: float) -> void:
	var before := SpriteBank.character_row(_body_way)
	var way := _body_way
	_stood += delta
	if moved.length() > 0.01 and moved.length() < Rules.CELL_SIZE:
		_stood = 0.0
		_walk_way = moved.normalized()
	if _stood < 0.1: # (it does not move in every drawn frame)
		way = _walk_way
		if absf(way.angle_to(facing)) > deg_to_rad(100.0):
			way = -way
		_following = false
	else:
		var off := absf(_body_way.angle_to(facing))
		_following = off > deg_to_rad(5.0 if _following else 60.0)
		if _following:
			way = facing
	_body_way = Vector2.from_angle(rotate_toward(_body_way.angle(), way.angle(), BODY_TURN * delta))
	if SpriteBank.character_row(_body_way) != before:
		queue_redraw()


## The animation for the state the character is in.
func _animation() -> String:
	if _falling >= 0.0 and posture != Rules.Posture.CARRIED:
		return "fall"
	if not _pose.is_empty():
		return _pose["sheet"]
	if posture == Rules.Posture.VAULT:
		return "vault"
	if role == Rules.Role.CAT:
		if posture == Rules.Posture.STUNNED:
			return "dazed"
		if attacking or _follow >= 0.0 and action_name == "" and posture == Rules.Posture.STAND:
			return "strike"
		return CAT_ACTIONS.get(action_name, "walk")
	if posture == Rules.Posture.CARRIED:
		var cat := _carrier()
		return "impaled" if cat and cat.action_name == "hook" and cat.action_progress > IMPALED else "carried"
	if dies_on_hook():
		return "hook_death"
	if health == Rules.Health.DEAD and hook_stage == DEAD_ON_HOOK:
		return "hook_dead"
	if health in [Rules.Health.DYING, Rules.Health.DEAD]:
		return "crawl"
	if health == Rules.Health.HOOKED:
		if _pang > 0.0:
			return "pang"
		if action_name == "free itself" or hook_stage == 2 and _holds_on():
			return "struggle"
		return "hang_bad" if hook_stage == 2 else "hang"
	if MOUSE_ACTIONS.has(action_name):
		return MOUSE_ACTIONS[action_name]
	if posture == Rules.Posture.HIDING:
		return "inside"
	if posture in [Rules.Posture.CROUCH, Rules.Posture.ACTION]:
		return "crouch"
	return "run" if running else "walk"


## In the second stage it pulls itself up by the hook again and again, longer and longer.
func _holds_on() -> bool:
	return fposmod(hook_left, 4.0) < 4.0 * lerpf(0.3, 0.95, hook_share())


## How much of the hook stage is over, 0..1.
func hook_share() -> float:
	return 1.0 - clampf(hook_left / Rules.HOOK_STAGE_TIME, 0.0, 1.0)


## How far it is into the overtime, 0..1 (1: as hard as it gets).
func hook_overtime() -> float:
	return clampf(-hook_left / Rules.HOOK_OVERTIME, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if start_wait > 0.0:
		_wait_for_start(delta)
		return
	if not multiplayer.is_server():
		_client_physics(delta)
		return
	processed_seq = _input.input_seq
	_tick_timers(delta)
	running = false # set again below if the character actually runs this frame
	if _input.vault_presses != _vault_presses_seen:
		_vault_presses_seen = _input.vault_presses
		_vault_request = Rules.VAULT_BUFFER
	if posture == Rules.Posture.VAULT:
		_continue_vault(delta)
		return
	if role == Rules.Role.CAT and not _input.aim.is_zero_approx():
		facing = _input.aim # the cat looks toward the cursor, whatever it is doing
	var attack_pressed := _input.attack_presses != _attack_presses_seen
	_attack_presses_seen = _input.attack_presses
	if carried_by:
		_ride(delta)
		return
	if health == Rules.Health.HOOKED or health == Rules.Health.DEAD or health == Rules.Health.ESCAPED:
		velocity = Vector2.ZERO
		var trying: bool = health == Rules.Health.HOOKED and _input.interact and interact_handler.is_valid() \
			and interact_handler.call(self, delta)
		if not trying:
			show_action("", 0.0)
		return
	if locker_index >= 0 and _action_left <= 0.0:
		posture = Rules.Posture.HIDING
		if _vault_request > 0.0 and space_handler.is_valid() and space_handler.call(self):
			_vault_request = 0.0
		return
	if _stun_left > 0.0:
		posture = Rules.Posture.STUNNED
		return
	if _action_left > 0.0:
		_continue_action(delta)
		return
	if _hold_still():
		return
	if _input.interact and (can_move() or is_crawling()) and interact_handler.is_valid() and interact_handler.call(self, delta):
		posture = Rules.Posture.ACTION
		return
	if _input.use_item and can_move() and item_handler.is_valid() and item_handler.call(self, delta):
		posture = Rules.Posture.ACTION
		return
	if action_name != "":
		action_name = ""
		action_progress = 0.0

	posture = Rules.Posture.CROUCH if role == Rules.Role.MOUSE and _input.crouch and can_move() \
		else Rules.Posture.STAND
	if _attack_time >= 0.0 or (attack_pressed and can_hit()):
		_attack(delta)
		return
	if _vault_request > 0.0 and can_move():
		if space_handler.is_valid() and space_handler.call(self):
			_vault_request = 0.0
			return
		if _try_start_vault():
			return

	var move := _input.direction.limit_length(1.0) if can_move() or is_crawling() else Vector2.ZERO
	velocity = _apply_wall_friction(_pulled(move) * current_speed() * Rules.CELL_SIZE, delta)
	_move()
	var real_velocity := get_real_velocity() / Rules.CELL_SIZE
	running = role == Rules.Role.MOUSE and not ghost and real_velocity.length() >= Rules.SCRATCH_SPEED * Rules.MOUSE_RUN_SPEED
	_momentum = _momentum.lerp(real_velocity, 1.0 - exp(-delta / Rules.MOMENTUM_TIME))
	_track_run_up(real_velocity, delta)
	_use_stairs(delta)
	_face_way(move)


## Mice see all around; facing only shows where they go, or where their flashlight shines.
func _face_way(move: Vector2) -> void:
	if role != Rules.Role.MOUSE:
		return
	if _walks_with_item() and not _input.aim.is_zero_approx():
		facing = _input.aim
	elif not move.is_zero_approx():
		facing = move.normalized()


## Before the match it only looks around; what is pressed now does not count later.
func _wait_for_start(delta: float) -> void:
	start_wait = maxf(start_wait - delta, 0.0)
	velocity = Vector2.ZERO
	processed_seq = _input.input_seq
	_vault_presses_seen = _input.vault_presses
	_attack_presses_seen = _input.attack_presses
	if role == Rules.Role.CAT and not _input.aim.is_zero_approx():
		facing = _input.aim


# --- Client: prediction and interpolation ------------------------------------------

## The own character moves at once with the local input (same rules as the
## server) while it moves freely; other characters, and the own one while it is
## busy (vaulting, acting, stunned, carried ...), glide to the server's position.
func _client_physics(delta: float) -> void:
	if peer_id == Network.local_character_id() and _can_predict():
		_input.input_seq += 1
		var move := _input.direction.limit_length(1.0)
		if role == Rules.Role.MOUSE:
			posture = Rules.Posture.CROUCH if _input.crouch else Rules.Posture.STAND
		velocity = _apply_wall_friction(_pulled(move) * current_speed() * Rules.CELL_SIZE, delta)
		_move()
		_face_way(move)
		_use_stairs(delta)
		_predicted[_input.input_seq] = position
		return
	_predicted.clear()
	if _falling >= 0.0 and _falling < Rules.FALL_TIME and not MapGenerator.same_level(position, net_position):
		return # (it fell here, the server's news of it is on its way)
	if last_net_time > -INF:
		if position.distance_to(net_position) > Rules.NET_SNAP * Rules.CELL_SIZE:
			position = net_position # a jump (stairs, a teleport): no gliding across the map
			_fit_camera()
		else:
			position = position.lerp(net_position, 1.0 - exp(-delta * 18.0))


# --- Hills and stairs -------------------------------------------------------------------

## One frame's movement, off the edge of a hill too.
func _move() -> void:
	var world := _world_map()
	var before := position
	var hill := world.hill_at(position) if world else -1
	var stairs := world.stairs_at(position) if world and not ghost else {}
	_moved_from = position
	move_and_slide()
	if ghost: # (nothing stops it but the edge of the level it is on)
		var level: Rect2i = MapGenerator.level_at(NavGrid.cell_of(_moved_from))["area"]
		var room := Rect2(Vector2(level.position) * Rules.CELL_SIZE, Vector2(level.size) * Rules.CELL_SIZE).grow(-0.5 * Rules.CELL_SIZE)
		position = position.clamp(room.position, room.end)
		return
	if world == null or world.hills.is_empty() and MapGenerator.staircases.is_empty():
		return
	if hill >= 0 and world.hill_at(position, true) < 0:
		_step_down(before, Rules.HILL_DROP, func(spot: Vector2) -> bool:
			return world.hill_at(spot, true) < 0 and world.has_room(spot, true))
	var now := world.stairs_at(position)
	if stairs.is_empty() != now.is_empty():
		_cross_stairs_side(world, before, stairs, now)
	_watch_hills()


## Off the side of a staircase without railings (`from`: where on it one was, see
## WorldMap.stairs_at()), or into it from the floor its steps go down from (`to`).
func _cross_stairs_side(world: WorldMap, before: Vector2, from: Dictionary, to: Dictionary) -> void:
	if to.is_empty() and from["open"] and from["lower"] and from["high"] > StairShapes.LOW:
		_step_down(before, maxi(roundi(from["high"] * Rules.FLOOR_DROP), 1), func(spot: Vector2) -> bool:
			return world.stairs_at(spot).is_empty() and world.has_room(spot, true))
	elif from.is_empty() and to["open"] and not to["lower"] and 1.0 - to["high"] > StairShapes.LOW:
		_step_down(before, maxi(roundi((1.0 - to["high"]) * Rules.FLOOR_DROP), 1), func(spot: Vector2) -> bool:
			return not world.stairs_at(spot).is_empty() and world.has_room(spot))


## Stepped off an edge `drop` high (a hill's, or the side of a staircase): down beside it, on
## the nearest spot that is `free`, with a stagger (Rules.fall_time()); back up if there is none.
## (The same on the server and in the client's prediction.)
func _step_down(before: Vector2, drop: int, free: Callable) -> void:
	var way := (position - before).normalized()
	var reach := Rules.PLAYER_RADIUS * Rules.CELL_SIZE
	for distance: float in [reach + 1.0, reach + 4.0, reach + 8.0, reach + 12.0]:
		for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6]:
			var spot := position + way.rotated(turn) * distance
			if free.call(spot):
				position = spot
				if multiplayer.is_server():
					SoundBoard.event_from(self, "attack_blocked", position) # a thud
					if can_move() and _attack_time < 0.0:
						start_action("land", Rules.fall_time(role, drop), Callable())
				return
	position = before


## Crossing the middle of a staircase takes the character to the other level, to
## the same spot there (the levels mirror each other), so it walks on smoothly. A ghost has to
## come along the stairs as well: above them from anywhere else it stays on its level.
func _use_stairs(_delta: float) -> void:
	var cell := Vector2i((position / Rules.CELL_SIZE).floor())
	var jump := MapGenerator.stairs_step(_moved_from, position) if ghost else MapGenerator.stairs_jump(position)
	if jump != Vector2.ZERO:
		position += jump
		_fit_camera()
		return
	var world := get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	if world and world.kind_at(cell) == WallKind.AIR:
		_fall(world)


## Stepped (or vaulted) into the open air beside an upper floor: down onto the
## ground below, on the nearest free spot. The fall takes Rules.FALL_TIME (it is there already,
## only drawn above it: _step_fall(), LevelWindow), then it staggers (Rules.fall_time()).
func _fall(world: WorldMap) -> void:
	# (An upper floor's open air may reach past the edge of the map.)
	var inside := Rect2(Vector2.ZERO, Vector2(MapGenerator.ground_size) * Rules.CELL_SIZE).grow(-1.5 * Rules.CELL_SIZE)
	var below := MapGenerator.logical_position(position).clamp(inside.position, inside.end)
	var nav := NavGrid.of(world)
	var spot := nav.nearest_open(NavGrid.cell_of(below), nav.grid_for(role == Rules.Role.CAT))
	position = below if spot == NavGrid.cell_of(below) or spot.x < 0 else NavGrid.center_of(spot)
	if not world.has_room(position, true): # (in the corner between a wall and a chest, say)
		for ring: float in [1.0, 1.5, 2.0]:
			for k in 16:
				var beside := below + Vector2.from_angle(TAU * k / 16.0) * ring * Rules.CELL_SIZE
				if nav.is_open(NavGrid.cell_of(beside)) and world.has_room(beside, true):
					position = beside
					break
			if position != below:
				break
	_momentum = Vector2.ZERO
	_begin_fall(below - position)
	_fit_camera()
	if multiplayer.is_server():
		start_action("fall", Rules.FALL_TIME, func() -> void:
			start_action("land", Rules.fall_time(role, Rules.FLOOR_DROP), Callable())
			SoundBoard.event_from(self, "attack_blocked", position) # a thud
			SoundBoard.event_from(self, "vault_land", position))
		Network.log_line("%s fell down" % display_name)


## Keeps the camera inside the level the character is on, and jumps it there.
func _fit_camera() -> void:
	var area: Rect2i = MapGenerator.level_at(Vector2i((position / Rules.CELL_SIZE).floor()))["area"]
	if MapGenerator.level_at(Vector2i((position / Rules.CELL_SIZE).floor()))["level"] <= 0:
		area = area.grow(MapEdge.DEPTH) # the cliff around it shows, too (an upper floor has none)
	_camera.limit_left = area.position.x * Rules.CELL_SIZE
	_camera.limit_top = area.position.y * Rules.CELL_SIZE
	_camera.limit_right = area.end.x * Rules.CELL_SIZE
	_camera.limit_bottom = area.end.y * Rules.CELL_SIZE
	if is_inside_tree() and _camera.is_current():
		_camera.reset_smoothing()


func _can_predict() -> bool:
	return posture in [Rules.Posture.STAND, Rules.Posture.CROUCH] and not attacking and action_name == "" and _falling < 0.0 \
		and (role == Rules.Role.CAT or health in [Rules.Health.HEALTHY, Rules.Health.INJURED])


## Client: a position from the server. For the own predicted character, `seq` is
## the input frame it reflects: the difference to where the prediction stood after
## that frame is the error, applied to now (and to the frames still in flight).
func apply_net_state(at: Vector2, look: Vector2, seq: int) -> void:
	net_position = at
	last_net_time = Time.get_ticks_msec() / 1000.0
	var mine := peer_id == Network.local_character_id()
	if not mine or role == Rules.Role.MOUSE and (action_name != "" or posture == Rules.Posture.CARRIED):
		facing = look
	if not mine or _predicted.is_empty():
		return
	if not _predicted.has(seq):
		if position.distance_to(at) > Rules.NET_SNAP * Rules.CELL_SIZE:
			position = at
		return
	var error: Vector2 = at - _predicted[seq]
	for key: int in _predicted.keys():
		if key <= seq:
			_predicted.erase(key)
		else:
			_predicted[key] += error
	if error.length() > Rules.NET_SNAP * Rules.CELL_SIZE:
		position = at
		_fit_camera()
		_predicted.clear()
	else:
		position += error


## Friction between the character and the terrain. On its own, move_and_slide in
## floating mode turns the whole speed along a wall it bumps into, so running
## diagonally into a wall would be as fast as running parallel to it. Here the part
## of the velocity that pushes into the wall is dropped, and it also slows the part
## along the wall by WALL_FRICTION times the push (Coulomb friction): players who
## keep off the walls are faster. Small things in the way it goes round (_round_ledge()).
func _apply_wall_friction(desired: Vector2, delta: float) -> Vector2:
	var hit := KinematicCollision2D.new()
	if desired.is_zero_approx() or not test_move(global_transform, desired * delta, hit):
		_going_round = Vector2.ZERO
		_turned_back = 0
		return desired
	var normal := hit.get_normal()
	var push := -desired.dot(normal)
	if push <= 0.0:
		return desired
	var solid := not hit.get_collider() is PlayerCharacter
	if solid and push > LEDGE_PUSH * desired.length():
		var way := _round_ledge(desired, normal)
		if way != Vector2.ZERO:
			return way
	var along := desired.slide(normal)
	along = along.limit_length(maxf(along.length() - Rules.WALL_FRICTION * push, 0.0))
	# Still close the gap to the wall this frame, so the character ends up touching it.
	var gap := hit.get_travel().dot(-normal) / delta
	var on_corner := absf(angle_difference(normal.angle(), snappedf(normal.angle(), PI / 4.0))) > 0.05
	if solid and (on_corner or along.length() < LEDGE_PUSH * desired.length() or test_move(global_transform, along * delta)):
		var way := _along_wall_round_ledge(desired, delta)
		if way != Vector2.ZERO:
			return way
	return along - normal * gap


## What pushes back less than this share of the speed one simply slides off.
const LEDGE_PUSH := 0.4

const LEDGE_STEPS: Array[float] = [2.0, 4.0, 5.5, Rules.LEDGE] ## Tried in this order.
var _going_round := Vector2.ZERO # the way it is going round something (_round_ledge())
var _turned_back := 0 # how often it has changed sides there

## Free `off` pixels to the `side`, and ahead of there (far enough to tell a flat wall
## from an edge, and not only the wall a window sill sticks out of)?
func _is_way_round(ahead: Vector2, side: Vector2, off: float) -> bool:
	return not test_move(global_transform, side * off) \
		and not test_move(global_transform.translated(side * off), ahead * maxf(off * 2.5, Rules.CELL_SIZE))


## Pressed against a wall and against something on it at once: the velocity to go round
## that along the wall (as fast as one slides there), zero if there is none. Walls run
## at multiples of 45 degrees.
func _along_wall_round_ledge(desired: Vector2, delta: float) -> Vector2:
	var hit := KinematicCollision2D.new()
	var nearest := snappedf(desired.angle(), PI / 4.0)
	for turn: float in [0.0, PI / 4.0, -PI / 4.0]:
		var wall_way := Vector2.from_angle(nearest + turn)
		var push := absf(desired.cross(wall_way))
		var speed := desired.dot(wall_way) - Rules.WALL_FRICTION * push
		if speed <= 0.0 or not test_move(global_transform, wall_way * speed * delta, hit) \
				or hit.get_collider() is PlayerCharacter:
			continue
		var way := _round_ledge(wall_way * speed, hit.get_normal())
		if way != Vector2.ZERO:
			return way
	return Vector2.ZERO


## Head-on against the corner where a wall ends: the velocity past it on one side, zero if both
## sides are blocked (a flat wall).
func _off_corner(desired: Vector2) -> Vector2:
	var ways: Array[Vector2] = [desired.rotated(PI / 4.0), desired.rotated(-PI / 4.0)]
	if ways[1].dot(_going_round) > ways[0].dot(_going_round): # (it stays on the side it has begun with)
		ways.reverse()
	for way in ways:
		if not test_move(global_transform, way.normalized() * LEDGE_STEPS[2]):
			_going_round = way.normalized()
			return way * cos(PI / 4.0)
	return Vector2.ZERO


## Going `desired` ran into something (its surface faces `normal`): the velocity to go
## round it with, if it is in the way by no more than Rules.LEDGE, else zero.
func _round_ledge(desired: Vector2, normal: Vector2) -> Vector2:
	var ahead := desired.normalized()
	var sides: Array[Vector2] = [ahead.orthogonal(), -ahead.orthogonal()]
	if _going_round != Vector2.ZERO: # it stays on the side it has begun to go round
		var kept := sides[0] if sides[0].dot(_going_round) > 0.0 else sides[1]
		if not LEDGE_STEPS.any(func(off: float) -> bool: return _is_way_round(ahead, kept, off)):
			_turned_back += 1
			var past := _off_corner(desired) if _turned_back > 1 else Vector2.ZERO # (else it would turn back and back again, for ever)
			if past != Vector2.ZERO:
				return past
			_going_round = Vector2.ZERO
		else:
			sides = [kept]
	for off in LEDGE_STEPS:
		for side in sides:
			if _is_way_round(ahead, side, off):
				var slide := desired.slide(normal)
				_going_round = slide.normalized() if slide.dot(side) > 0.1 * desired.length() else side
				return _going_round * desired.length()
	return Vector2.ZERO


func can_move() -> bool:
	return role == Rules.Role.CAT or health == Rules.Health.HEALTHY or health == Rules.Health.INJURED


## A dying mouse on the ground (not carried) can still crawl, slowly.
func is_crawling() -> bool:
	return role == Rules.Role.MOUSE and health == Rules.Health.DYING and carried_by == null


func can_be_hit() -> bool:
	if ghost or DevSettings.active() and DevSettings.mice_invulnerable or action_name == "fall": # (still above everybody)
		return false
	return role == Rules.Role.MOUSE and (health == Rules.Health.HEALTHY or health == Rules.Health.INJURED) \
		and carried_by == null and not is_in_locker()


## In a locker, or not yet out of its doors. Server.
func is_in_locker() -> bool:
	return locker_index >= 0 and not (action_name in ["leave locker", "rush out of the locker"] \
		and action_progress >= ActionMotion.PATHS[action_name][1])


## Server, dev test: frees the character from whatever holds it (carried, carrying,
## hook, locker, an action, a stun) and sets its health; `full` also clears its
## hooks, bloodlust, item and blocked windows.
func dev_reset(new_health: Rules.Health, full := false) -> void:
	if carried_by:
		carried_by.release_carried()
	if carrying:
		release_carried()
	if locker_index >= 0:
		leave_locker()
	if hook_index >= 0:
		unhook(position)
	hook_stage = 0
	_action_left = 0.0
	action_name = ""
	action_progress = 0.0
	_stun_left = 0.0
	_held_left = 0.0
	if full or (new_health == Rules.Health.DYING and bleed_left <= 0.0):
		bleed_left = Rules.DYING_TIME
	heal_progress = 0.0
	heal_paid = 0.0
	_dazed_for = INF
	sight = 1.0
	health = new_health
	posture = Rules.Posture.STAND
	if full:
		hook_count = 0
		item = Rules.Item.NONE
		item_charge = 0.0
		dazzle = 0.0
		_blind_left = 0.0
		blind = false
		reset_bloodlust()
		_perk_left = 0.0
		_perk_rest_left = 0.0
		_blocked_until.clear()
		_reblock_until.clear()
		_window_vaults.clear()
		_sync_blocked_windows()


## Server: a ghost from now on, or a body again: where it is then, or on the nearest free
## floor of its level.
func set_ghost(on: bool) -> void:
	if ghost and not on:
		var world := _world_map()
		if world and not world.has_room(position):
			var nav := NavGrid.of(world)
			var spot := nav.nearest_open(NavGrid.cell_of(position), nav.grid_for(role == Rules.Role.CAT))
			if spot.x >= 0:
				position = NavGrid.center_of(spot)
	ghost = on


## Server: pulls the character to `spot`, facing `toward` (the thing it uses).
func snap_to(spot: Vector2, toward: Vector2) -> void:
	position = spot
	velocity = Vector2.ZERO
	_momentum = Vector2.ZERO
	if spot.distance_to(toward) > 0.5:
		facing = spot.direction_to(toward)


## Server: this mouse is in locker `index` at `at` now, its doors at `door`.
func hide_in_locker(index: int, at: Vector2, door: Vector2) -> void:
	locker_index = index
	_locker_exit = door
	position = at
	facing = at.direction_to(door)
	posture = Rules.Posture.HIDING


## Where it gets out of the locker it hides in.
func locker_exit() -> Vector2:
	return _locker_exit


## Server: out of the locker, back where it got in.
func leave_locker() -> void:
	locker_index = -1
	position = _locker_exit
	posture = Rules.Posture.STAND


## Cats: seconds until it has got over its last swing (anyone can see it clean its paw).
func recovering() -> float:
	return maxf(_hit_cooldown, 0.0) if _hit_cooldown < 10.0 else 0.0


## Also with a mouse on its shoulder (a swipe, no lunge), as in DBD: else one could stand in its way for nothing.
func can_hit() -> bool:
	return role == Rules.Role.CAT and _hit_cooldown <= 0.0 and _stun_left <= 0.0 \
		and _action_left <= 0.0 and posture != Rules.Posture.VAULT


## Server: one frame of the cat's swipe or lunge (Rules.LUNGE_AFTER). In a swipe it
## goes on as it was going, in a lunge fast to where it looks; it hits the first mouse in front of
## it within reach.
func _attack(delta: float) -> void:
	if _attack_time < 0.0:
		_attack_time = 0.0
		attacking = true
		_attack_held = true
	_attack_time += delta
	_attack_held = _attack_held and _input.attack_held and carrying == null
	var spent := _attack_time >= Rules.LUNGE_AFTER + Rules.LUNGE_TIME
	var lunging := _attack_held and _attack_time >= Rules.LUNGE_AFTER and not spent
	var going := facing * Rules.CAT_SPEED * Rules.LUNGE_SPEED if lunging \
		else _input.direction.limit_length(1.0) * current_speed()
	velocity = _apply_wall_friction(going * Rules.CELL_SIZE, delta)
	_move()
	var target := _mouse_in_reach() if _attack_time >= Rules.ATTACK_WINDUP else null
	if target == null and lunging and _ran_into_obstacle():
		SoundBoard.event_from(self, "attack_blocked", position)
		_end_attack(Rules.ATTACK_OBSTRUCTED_COOLDOWN, Rules.CAT_MISS_SLOWDOWN)
		return
	if target:
		target.take_hit()
		did.emit("down" if target.health == Rules.Health.DYING else "hit")
		SoundBoard.event_from(self, "hit", target.position)
		SoundBoard.event_from(self, "mouse_down" if target.health == Rules.Health.DYING else "mouse_hurt", target.position)
		_end_attack(Rules.ATTACK_HIT_COOLDOWN, Rules.CAT_HIT_SLOWDOWN)
		reset_bloodlust()
		Network.log_line("%s hit %s, now %s" % [display_name, target.display_name, Rules.health_name(target.health)])
	elif not lunging and _attack_time >= Rules.SWIPE_TIME:
		_end_attack(Rules.ATTACK_MISS_COOLDOWN + (Rules.FULL_LUNGE_FATIGUE if _attack_held and spent else 0.0),
			Rules.CAT_MISS_SLOWDOWN)


func _end_attack(cooldown: float, slowdown: float) -> void:
	_attack_time = -1.0
	aftermath = Aftermath.HIT if slowdown == Rules.CAT_HIT_SLOWDOWN else Aftermath.MISS
	attacking = false
	_hit_cooldown = cooldown * (Rules.PERK_CLAWS if perk == Perks.Perk.CLAWS else 1.0)
	_cooldown_total = _hit_cooldown
	_cooldown_slowdown = slowdown


## True if the attack just ran head-on into a wall or another blocking thing (not
## a character, not a graze along a wall).
func _ran_into_obstacle() -> bool:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_collider() is PlayerCharacter:
			continue
		if collision.get_normal().dot(-facing.normalized()) > 0.7:
			return true
	return false


## The cat's speed multiplier after an attack: the full slowdown for the first
## Rules.COOLDOWN_HOLD of the cooldown, then back up to full speed by its end.
func cooldown_speed_factor() -> float:
	if _hit_cooldown <= 0.0 or _cooldown_total <= 0.0:
		return 1.0
	var done := 1.0 - _hit_cooldown / _cooldown_total
	if done <= Rules.COOLDOWN_HOLD:
		return _cooldown_slowdown
	return lerpf(_cooldown_slowdown, 1.0, (done - Rules.COOLDOWN_HOLD) / (1.0 - Rules.COOLDOWN_HOLD))


## A bot moves it (one of the lobby, or switched on in the dev menu).
func played_by_bot() -> bool:
	return is_bot or _input.bot or _input.cat_brain != null


## Its blows are as wide as a person's: everyone's but a bot's, and the cheating bot's too (BotSkill).
func hits_like_a_person() -> bool:
	return not played_by_bot() or _input.bot_level == BotSkill.Level.CHEATER


## Cells from this cat's middle to the farthest middle of a mouse it can hit.
func hit_reach() -> float:
	return Rules.PLAYER_RADIUS + (Rules.ATTACK_REACH + Rules.PLAYER_RADIUS if not hits_like_a_person() \
		else Rules.PLAYER_ATTACK_REACH + Rules.MOUSE_HIT_RADIUS)


## Is the middle of a mouse, `offset` from here, where the blow goes?
func _strikes(offset: Vector2) -> bool:
	return offset.length() <= (Rules.PLAYER_RADIUS * 2.0 + Rules.ATTACK_REACH) * Rules.CELL_SIZE \
		and absf(rad_to_deg(facing.angle_to(offset))) <= Rules.ATTACK_ARC / 2.0


## A person's blow, which only has to touch the rim of the mouse, but not through a wall.
func _grazes(mouse: PlayerCharacter) -> bool:
	var offset := mouse.position - position
	var rim := Rules.MOUSE_HIT_RADIUS * Rules.CELL_SIZE
	if offset.length() > hit_reach() * Rules.CELL_SIZE:
		return false
	var wide := asin(minf(rim / maxf(offset.length(), 0.01), 1.0))
	if absf(facing.angle_to(offset)) > deg_to_rad(Rules.PLAYER_ATTACK_ARC) / 2.0 + wide:
		return false
	var world := get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	return world == null or ScratchMarks.open_line(world, position, mouse.position)


## The nearest mouse that can be hit, in front of the cat and within reach.
func _mouse_in_reach() -> PlayerCharacter:
	var best: PlayerCharacter = null
	for node in get_parent().get_children():
		var other := node as PlayerCharacter
		if other == self or not other.can_be_hit():
			continue
		var offset := other.position - position
		if not _strikes(offset) and (not hits_like_a_person() or not _grazes(other)):
			continue
		if best == null or offset.length() < position.distance_to(best.position):
			best = other
	return best


## Mice that are down don't block anyone (and nobody blocks them).
func _update_body() -> void:
	if ghost:
		collision_layer = 0
		collision_mask = 0
		return
	var down := role == Rules.Role.MOUSE and (health not in [Rules.Health.HEALTHY, Rules.Health.INJURED] \
		or posture == Rules.Posture.CARRIED or posture == Rules.Posture.HIDING)
	collision_layer = 0 if down or slips else BODY_LAYER
	collision_mask = 1 if down or slips else 1 | BODY_LAYER
	_watch_hills()


## Whether it stands in another character that has a body.
func _is_in_somebody() -> bool:
	return get_parent().get_children().any(func(c: PlayerCharacter) -> bool:
		return c != self and c.collision_layer != 0 and c.position.distance_to(position) < Rules.PLAYER_RADIUS * Rules.CELL_SIZE * 2.0)


## The edge of a hill stops one on the ground, not on the hill (or its ramp); so do the sides of
## stairs without railings, and those of the hole they make in the floor above stop one in it.
func _watch_hills() -> void:
	if ghost:
		return
	var world := _world_map()
	set_collision_mask_value(WorldMap.CLIFF_LAYER, world != null and not world.hills.is_empty() and world.hill_at(position, true) < 0)
	var on_stairs := world != null and not world.stairs_at(position).is_empty()
	set_collision_mask_value(WorldMap.STAIR_FOOT_LAYER, world != null and not on_stairs)
	set_collision_mask_value(WorldMap.STAIR_RIM_LAYER, on_stairs)


func _world_map() -> WorldMap:
	return get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap if is_inside_tree() else null


## Still in the match: not dead and not escaped.
func is_in_play() -> bool:
	return health != Rules.Health.DEAD and health != Rules.Health.ESCAPED


## Where it goes when its player wants to go `move`: a wiggling mouse on its shoulder adds
## its pull. Standing still it stands firm.
func _pulled(move: Vector2) -> Vector2:
	return move + tug * move.length()


## Server: the mouse this cat carries wiggles (or not): pull and pause in turns.
func _be_tugged(wiggling: bool, delta: float) -> void:
	_tug_left -= delta
	if not wiggling:
		if tug != Vector2.ZERO:
			tug = Vector2.ZERO
		return
	if _tug_left > 0.0:
		return
	var resting := tug != Vector2.ZERO
	var time: Array = Rules.WIGGLE_PULL_PAUSE if resting else Rules.WIGGLE_PULL_TIME
	_tug_left = randf_range(time[0], time[1])
	tug = Vector2.ZERO if resting else Vector2.from_angle(randf() * TAU) * Rules.WIGGLE_PULL


## Cells per second for the current posture and input.
func current_speed() -> float:
	return _walking_speed() * (Rules.GHOST_SPEED if ghost else 1.0)


func _walking_speed() -> float:
	if role == Rules.Role.CAT:
		var bonus: float = Rules.BLOODLUST_BONUS[bloodlust - 1] if bloodlust > 0 else 0.0
		return (Rules.CAT_SPEED + bonus) * cooldown_speed_factor() \
			* (Rules.CARRY_SPEED if is_carrying else 1.0)
	if health == Rules.Health.DYING:
		var spent := 1.0 - bleed_left / Rules.DYING_TIME
		return lerpf(Rules.CRAWL_SPEED, Rules.CRAWL_SPEED_LATE, clampf((spent - 0.5) / 0.5, 0.0, 1.0))
	if posture == Rules.Posture.CROUCH:
		return Rules.MOUSE_CROUCH_SPEED
	var speed := Rules.MOUSE_RUN_SPEED if _input.run and not _walks_with_item() else Rules.MOUSE_WALK_SPEED
	var burst := Rules.MOUSE_RUN_SPEED * Rules.PERK_SPRINT_SPEED if _bursts() else 0.0
	return maxf(speed + (Rules.MOUSE_HIT_SPEED_BOOST if _boost_time > 0.0 else 0.0), burst)


# --- Perks ----------------------------------------------------------------------------

## Holds the run key and goes somewhere.
func _wants_to_run() -> bool:
	return role == Rules.Role.MOUSE and _input.run and not _input.direction.is_zero_approx() and can_move() and start_wait <= 0.0 \
		and carried_by == null and locker_index < 0 and posture in [Rules.Posture.STAND, Rules.Posture.VAULT]


## A sprint burst is on. Its own player does not wait for the server to say so.
func _bursts() -> bool:
	if perk != Perks.Perk.SPRINT or not _input.run or _walks_with_item():
		return false
	return perk_active or perk_rest == 0 and not multiplayer.is_server() and _wants_to_run()


## Server. A sprint burst begins with the first step of a run, and gets ready again only while the
## mouse does not run.
func _tick_perk(delta: float) -> void:
	match perk:
		Perks.Perk.SPRINT:
			var runs := _wants_to_run()
			if _perk_left > 0.0:
				_perk_left = maxf(_perk_left - delta, 0.0)
			elif not runs:
				_perk_rest_left = maxf(_perk_rest_left - delta, 0.0)
			elif _perk_rest_left <= 0.0 and posture == Rules.Posture.STAND and not _walks_with_item():
				_perk_left = Rules.PERK_SPRINT_TIME
				_perk_rest_left = Rules.PERK_SPRINT_REST
			perk_active = _perk_left > 0.0
			perk_rest = ceili(_perk_rest_left)
		Perks.Perk.INSIDIOUS:
			var still := position.distance_to(_stood_at) < 0.1 and _input.direction.is_zero_approx() and _attack_time < 0.0 \
				and posture == Rules.Posture.STAND and start_wait <= 0.0
			_stood_at = position
			_still_for = _still_for + delta if still else 0.0
			perk_active = _still_for >= Rules.PERK_INSIDIOUS_AFTER


## A cat that gives no sign of itself: no heartbeat, no red light, no aura.
func is_undetectable() -> bool:
	return perk == Perks.Perk.INSIDIOUS and perk_active


# --- Being healed ---------------------------------------------------------------------

## Whether another mouse can heal it now: it is hurt, on the ground, not in the middle of
## something, and not running off.
func can_be_healed() -> bool:
	return health in [Rules.Health.INJURED, Rules.Health.DYING] and carried_by == null and locker_index < 0 \
		and _action_left <= 0.0 and posture != Rules.Posture.VAULT and not _refuses_heal()


func _refuses_heal() -> bool:
	if _input.mouse_brain and _input.is_ai(): # (a bot always has the run key down)
		return _input.mouse_brain.is_fleeing()
	return _no_heal_left > 0.0


## Server, every frame `healer` works on it: it holds still meanwhile (_hold_still()).
func be_healed(healer: PlayerCharacter) -> void:
	_held_left = 0.1
	action_target = healer.peer_id
	facing = position.direction_to(healer.position)


func is_being_healed() -> bool:
	return action_name == "being healed"


## A mouse that is healed does nothing else, true while it is. The run key frees it, so nobody
## can be held against their will.
func _hold_still() -> bool:
	if _held_left <= 0.0 or not can_be_healed():
		return false
	velocity = Vector2.ZERO
	_momentum = Vector2.ZERO
	posture = Rules.Posture.ACTION
	show_action("being healed", heal_progress)
	return true


## Breaks away from its healer by running: the key pressed anew, or held and going somewhere.
func _watch_running(delta: float) -> void:
	_held_left = maxf(_held_left - delta, 0.0)
	_no_heal_left = maxf(_no_heal_left - delta, 0.0)
	if _input.run and (not _ran or not _input.direction.is_zero_approx()):
		_no_heal_left = Rules.HEAL_BREAK_TIME
	_ran = _input.run


# --- Items --------------------------------------------------------------------------

## Its player holds the button of a flashlight that still works (known to the server and to
## its own player at once).
func wants_light() -> bool:
	return item == Rules.Item.FLASHLIGHT and item_charge > 0.0 and _input.use_item


## Its flashlight is on, on every peer.
func is_shining() -> bool:
	return using_item and item == Rules.Item.FLASHLIGHT


## Looks through its binoculars, on every peer.
func is_looking_far() -> bool:
	return using_item and item == Rules.Item.BINOCULARS


## Its player holds the button of an item one can only walk with.
func _walks_with_item() -> bool:
	return wants_light() or item == Rules.Item.BINOCULARS and item_charge > 0.0 and _input.use_item


## Server: `amount` (of a full charge) is used up. An empty item stays, empty.
func use_charge(amount: float) -> void:
	if item_charge <= 0.0 or DevSettings.active() and DevSettings.endless_items:
		return
	item_charge = maxf(item_charge - amount, 0.0)
	if item_charge <= 0.0:
		Network.log_line("%s's %s is used up" % [display_name, Rules.item_name(item)])


## Server: a flashlight got this cat right in the eyes. It lets go of what it carries.
func go_blind(seconds: float) -> void:
	_blind_left = seconds
	blind = true
	dazzle = 0.0
	if _let_go_of_picked_up():
		_break_off()
		posture = Rules.Posture.STAND
	if carrying:
		release_carried()
	Network.log_line("%s is blinded for %.1fs" % [display_name, seconds])


func count_blindness(delta: float) -> void:
	_blind_left = maxf(_blind_left - delta, 0.0)
	if blind and _blind_left <= 0.0:
		blind = false


## Height for line of sight: what the character sees over, and what hides it.
func height() -> int:
	var world := _world_map()
	var raised := 1 if world and world.hill_at(position) >= 0 else 0 # (up to what no wall is higher than)
	if role == Rules.Role.CAT:
		return mini(cat_height + raised, 3)
	return raised + (Rules.MOUSE_CROUCH_HEIGHT if posture == Rules.Posture.CROUCH else Rules.MOUSE_HEIGHT)


## Server only: the cat landed a hit on this mouse.
func take_hit() -> void:
	did.emit("was hit")
	match health:
		Rules.Health.HEALTHY:
			health = Rules.Health.INJURED
			_boost_time = Rules.MOUSE_BOOST_TIME
			_slip_left = Rules.HIT_PASS_TIME
			slips = true
		Rules.Health.INJURED:
			health = Rules.Health.DYING # the bleed-out timer goes on where it stopped
	_break_off() # a hit interrupts whatever the mouse was doing


func describe() -> String:
	return "%s (%s, %s, %s) at cell %s, facing %s%s%s" % [display_name, Rules.role_name(role),
		Rules.health_name(health), Rules.Posture.keys()[posture].to_lower(),
		(position / Rules.CELL_SIZE).floor(), facing.round(),
		", last vault " + _last_vault if _last_vault else "",
		"" if visible else ", hidden on this peer"]


## Server: the cat sees this mouse, so it is in a chase (again).
func refresh_chase() -> void:
	_chase_left = Rules.CHASE_BUFFER


## Server, cats: called every frame with whether the cat sees a mouse. A chase
## builds bloodlust; CHASE_BUFFER seconds without seeing a mouse ends it.
func update_chase(seeing: bool, delta: float) -> void:
	if seeing:
		_chase_lost = 0.0
		_chase_time += delta
	else:
		_chase_lost += delta
		if _chase_lost >= Rules.CHASE_BUFFER:
			reset_bloodlust()
			return
	var tier := 0
	for limit: float in Rules.BLOODLUST_TIMES:
		if _chase_time >= limit:
			tier += 1
	bloodlust = tier


func reset_bloodlust() -> void:
	_chase_time = 0.0
	bloodlust = 0


## Server: a timed action (drop, pick up, hook, break, ...). The character stands
## still for `seconds`, then `done` is called with no arguments. With `to` it is
## moved there meanwhile, in the part of the action that ActionMotion.PATHS says.
func start_action(label: String, seconds: float, done: Callable, to := Vector2.INF) -> void:
	_action_from = position
	_action_to = to
	_action_heard = -1.0
	_action_left = seconds
	_action_total = seconds
	_action_done = done
	action_name = label
	action_progress = 0.0
	action_way = facing
	posture = Rules.Posture.ACTION
	velocity = Vector2.ZERO


## Server: show a held action's progress (repair, heal ...) on the HUD.
func show_action(label: String, progress: float) -> void:
	action_name = label
	action_progress = progress


func _continue_action(delta: float) -> void:
	posture = Rules.Posture.ACTION
	_action_left -= delta
	action_progress = 1.0 - maxf(_action_left, 0.0) / _action_total
	if _action_to != Vector2.INF:
		position = _action_from.lerp(_action_to, ActionMotion.share(ActionMotion.PATHS[action_name], action_progress))
	_make_sounds()
	if _action_left <= 0.0:
		action_name = ""
		action_progress = 0.0
		posture = Rules.Posture.STAND
		var done := _action_done
		_action_done = Callable()
		if done.is_valid():
			done.call()


## Server: the sounds of the action since it was last asked.
func _make_sounds() -> void:
	for sound: Array in ActionMotion.SOUNDS.get(action_name, []):
		if sound[0] > _action_heard and sound[0] <= action_progress:
			SoundBoard.event_from(self, sound[1], position)
	_action_heard = action_progress


## Server: the action ends here, undone. Halfway into something it is out again; what it
## had already got out of, it is out of.
func _break_off() -> void:
	if _action_left > 0.0 and _action_to != Vector2.INF:
		var there: bool = action_progress >= ActionMotion.PATHS[action_name][1] and locker_index >= 0
		position = _action_to if there else _action_from
		if there:
			locker_index = -1 # (MatchRules frees the locker)
	_held_left = 0.0
	_action_left = 0.0
	_action_to = Vector2.INF
	_action_done = Callable()
	action_name = ""
	action_progress = 0.0


## How far it sees now, in cells.
func view_range() -> float:
	var whole := Rules.view_range(role) * lerpf(1.0, _far, _looking)
	return whole if sight >= 1.0 else lerpf(minf(Rules.CAT_NEAR_SIGHT, whole), whole, sight)


## Degrees it sees: through binoculars only a narrow strip.
func view_angle() -> float:
	return lerpf(Rules.view_angle(role), Rules.BINOCULARS_ANGLE, _looking)


## Cells it sees all around, outside of that.
func near_sight() -> float:
	return Rules.CAT_NEAR_SIGHT if role == Rules.Role.CAT else Rules.BINOCULARS_NEAR


## Where the middle of what it sees is: where it faces, but binoculars point at the cursor whatever it does.
func look_way() -> Vector2:
	return _input.aim if _looking > 0.0 and is_looking_far() and not _input.aim.is_zero_approx() else facing


## How far its binoculars are up, 0 to 1.
func looking_far() -> float:
	return _looking


## Server: a pallet hit this cat on the head, or a mouse broke free: it hardly sees for a while.
func daze() -> void:
	_dazed_for = 0.0
	sight = 0.0


## Server: stunned (pallet, wiggle). A cat stunned while carrying drops the mouse.
func stun(seconds: float) -> void:
	_stun_left = maxf(_stun_left, seconds)
	_let_go_of_picked_up()
	_break_off()
	reset_bloodlust()
	if _attack_time >= 0.0:
		_attack_time = -1.0
		attacking = false
	posture = Rules.Posture.STUNNED
	if carrying:
		release_carried()
	SoundBoard.event_from(self, "cat_stunned", position)
	Network.log_line("%s is stunned for %.1fs" % [display_name, seconds])


## Server: stunned or blinded in the middle of picking a mouse up: that one is on its feet again,
## as if it had been on the shoulder already.
func _let_go_of_picked_up() -> bool:
	if action_name != "pick up" or carrying or action_progress < Rules.PICKUP_HELD:
		return false
	for node in get_parent().get_children():
		var mouse := node as PlayerCharacter
		if mouse and mouse.action_name == "being picked up" and mouse.position.distance_to(position) < 2.5 * Rules.CELL_SIZE:
			mouse._break_off()
			carrying = mouse
			release_carried()
			return true
	return false


## Server: this cat picks up `mouse`.
func pick_up(mouse: PlayerCharacter) -> void:
	carrying = mouse
	mouse._action_left = 0.0 # (of being picked up)
	mouse.show_action("", 0.0)
	mouse.carried_by = self
	mouse.facing = action_way
	mouse.posture = Rules.Posture.CARRIED
	mouse._wiggle = 0.0
	mouse.position = position


## Server: this cat lets go of the mouse it carries, which lands on its feet injured.
func release_carried() -> void:
	var mouse := carrying
	if mouse == null:
		return
	carrying = null
	mouse.carried_by = null
	mouse.health = Rules.Health.INJURED
	mouse.posture = Rules.Posture.STAND
	mouse.action_name = ""
	mouse.action_progress = 0.0
	mouse.position = position
	Network.log_line("%s got free from %s" % [mouse.display_name, display_name])


## Server: hang this mouse on hook `index` at `at`. The third hook kills at once.
func hang_on_hook(index: int, at: Vector2) -> void:
	carried_by = null
	hook_index = index
	hook_count += 1
	did.emit("was hooked")
	unhook_tries = 0
	hook_fails = 0
	fails_in_row = 0
	hook_left = Rules.HOOK_STAGE_TIME
	struggled = false
	hook_frozen = false
	show_action("", 0.0) # (no more wiggling)
	health = Rules.Health.HOOKED
	posture = Rules.Posture.STAND
	position = at
	hook_stage = 1 if hook_count == 1 else 2
	_hook_left = Rules.HOOK_STAGE_TIME
	if hook_count >= Rules.HOOKS_TO_SACRIFICE:
		die("sacrificed on the third hook")


## Server: a failed try to get off the hook costs time on it.
func lose_hook_time(seconds: float) -> void:
	_hook_left = maxf(_hook_left - seconds, 0.0)


## Server: a skill check of the second stage was answered. Too many failed ones kill.
## A great one stops the clock for a moment.
func hold_on(passed: bool, great := false) -> void:
	if passed:
		fails_in_row = 0
		if great:
			_freeze_left = Rules.HOOK_GREAT_FREEZE
			hook_frozen = true
		return
	hook_fails += 1
	fails_in_row += 1
	if hook_fails >= Rules.HOOK_FAILS or fails_in_row >= Rules.HOOK_FAILS_IN_ROW:
		die("could not hold on to the hook")


## Server: off the hook (another mouse helped, or it freed itself); injured, next to it.
func unhook(at: Vector2) -> void:
	hook_index = -1
	hook_stage = 0
	health = Rules.Health.INJURED
	posture = Rules.Posture.STAND
	position = at


## Server: this caught mouse is a cat from now on. It can't do anything until it has turned.
func turn_into_cat() -> void:
	var way := facing
	dev_reset(Rules.Health.HEALTHY, true)
	role = Rules.Role.CAT
	facing = way
	_chase_left = 0.0
	_boost_time = 0.0
	_hit_cooldown = 0.0
	_attack_time = -1.0
	_attack_held = false
	attacking = false
	aftermath = Aftermath.NONE
	_vault_request = 0.0
	light_target = 0
	using_item = false
	terror = 0.0
	start_action("turn into a cat", Rules.TRANSFORM_TIME, Callable())
	SoundBoard.event_from(self, "transform", position)


func die(reason: String) -> void:
	hook_stage = DEAD_ON_HOOK if health == Rules.Health.HOOKED else 0
	health = Rules.Health.DEAD
	action_name = ""
	action_progress = 0.0
	Network.log_line("%s died: %s" % [display_name, reason])


## Riding on the cat: follow it and wiggle (alternate left and right) to get free.
func _ride(delta: float) -> void:
	posture = Rules.Posture.CARRIED
	position = carried_by.position
	facing = carried_by.action_way if carried_by.action_name != "" else carried_by.facing
	var side := signi(roundi(_input.direction.x))
	if side != 0 and side != _wiggle_side:
		_wiggle_side = side
		_wiggle_window = 0.4 # keeps counting as wiggling this long after each change
	if _wiggle_window > 0.0:
		_wiggle_window -= delta
		_wiggle += delta / Rules.WIGGLE_TIME * MatchRules.hurry("wiggle")
	carried_by._be_tugged(_wiggle_window > 0.0, delta)
	show_action("wiggle", _wiggle)
	if _wiggle >= 1.0:
		var cat := carried_by
		cat.release_carried()
		cat.stun(Rules.PALLET_STUN_TIME) # as a pallet does
		cat.daze()
		did.emit("wiggle free")


func _tick_timers(delta: float) -> void:
	_clock += delta
	if _chase_left > 0.0:
		_chase_left -= delta
		if _chase_left <= 0.0:
			_window_vaults.clear() # the chase is over: its vault counts are forgotten
	in_chase = _chase_left > 0.0
	var opened := _blocked_until.keys().filter(func(cell: Vector2i) -> bool: return _clock >= _blocked_until[cell])
	for cell: Vector2i in opened:
		_blocked_until.erase(cell)
	if not opened.is_empty():
		_sync_blocked_windows()
	_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
	if aftermath != Aftermath.NONE and (_hit_cooldown <= _cooldown_total * 0.25 or posture != Rules.Posture.STAND or action_name != ""):
		aftermath = Aftermath.NONE
	_boost_time = maxf(_boost_time - delta, 0.0)
	_tick_perk(delta)
	_watch_running(delta)
	_vault_request = maxf(_vault_request - delta, 0.0)
	_stun_left = maxf(_stun_left - delta, 0.0)
	if sight < 1.0 or _dazed_for < Rules.DAZE_HOLD + Rules.DAZE_RECOVERY:
		_dazed_for += delta
		sight = Rules.dazed_sight(_dazed_for)
	if health == Rules.Health.DYING and carried_by == null:
		bleed_left = maxf(bleed_left - delta, 0.0)
		if bleed_left <= 0.0:
			die("bled out")
	if health == Rules.Health.HOOKED:
		if hook_frozen:
			_freeze_left -= delta
			hook_frozen = _freeze_left > 0.0
		else:
			_hook_left -= delta
		if _hook_left <= 0.0 and hook_stage == 1: # as if it had been hooked a second time
			hook_stage = 2
			hook_count = maxi(hook_count, 2)
			_hook_left = Rules.HOOK_STAGE_TIME
			SoundBoard.event_from(self, "hook_scream", position)
		hook_left = snappedf(clampf(_hook_left, -3600.0, Rules.HOOK_STAGE_TIME), 0.25) # (the second one goes on in overtime)
	if slips:
		_slip_left -= delta
		if _slip_left <= 0.0 and not _is_in_somebody():
			slips = false


# --- Vaulting (server) ----------------------------------------------------------

## Looks for a vault opening right next to the character and starts the vault.
## The opening is crossed along its axis (see WorldMap.vault_axis, straight or
## diagonal) to the cell on the other side.
func _try_start_vault() -> bool:
	var found := vault_here()
	if found.is_empty():
		return false
	_vault_from = found["from"]
	_vault_to = found["to"]

	var across := (_vault_to - _vault_from).normalized()
	position = _vault_from
	_vault_duration = _vault_duration_for(across)
	_vault_time = 0.0
	_vault_request = 0.0
	posture = Rules.Posture.VAULT
	action_name = _last_vault.get_slice(" ", 0) + " vault"
	action_progress = 0.0
	_action_heard = -1.0
	facing = across
	action_way = across
	velocity = Vector2.ZERO
	did.emit("vault")
	Network.log_line("%s vaults: %s" % [display_name, _last_vault])
	var loud := role == Rules.Role.MOUSE and _vault_duration < Rules.VAULT_TIME_SLOW
	_make_sounds()
	if loud:
		loud_noise.emit(found["center"])
	if not found["pallet"]: # (the window blocker is for windows only)
		_count_window_vault(found["key"])
	return true


## The opening it can climb through from here ({from, to, middle, center, key, pallet ...}),
## or empty.
func vault_here() -> Dictionary:
	var world := get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	if world == null or ghost:
		return {}
	var found := _vault_on_cells(world)
	var turned := _vault_at_an_angle(world, found.get("distance", INF))
	if not turned.is_empty():
		found = turned
	if not found.is_empty():
		var across: Vector2 = (found["to"] - found["from"]).normalized()
		found["middle"] = found["to"] - across * Vector2(found.get("axis", Vector2i.RIGHT)).length() * Rules.CELL_SIZE
	return found


## Server: nothing keeps it from beginning something now (Space, E).
func is_free_to_act() -> bool:
	return can_move() and carried_by == null and start_wait <= 0.0 and _stun_left <= 0.0 and _action_left <= 0.0 \
		and _attack_time < 0.0 and posture not in [Rules.Posture.VAULT, Rules.Posture.ACTION, Rules.Posture.STUNNED]


## The nearest window, fence gap or fallen pallet on the cells that it can climb from here:
## {distance (cells), from, to, center, key, pallet}, or empty.
func _vault_on_cells(world: WorldMap) -> Dictionary:
	var here := Vector2i((position / Rules.CELL_SIZE).floor())
	var best := {}
	var nearest := VAULT_FROM
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cell := here + Vector2i(dx, dy)
			var axis := world.vault_axis(cell)
			if axis == Vector2i.ZERO or _blocked_until.has(window_key(world, cell)):
				continue
			if role == Rules.Role.CAT and world.kind_at(cell) == WallKind.PALLET_DOWN:
				continue # the cat can't vault a pallet, only break it
			# Diagonal vaults cross along Vector2i(1, 1) or (1, -1): measure in cells
			# along the unit direction, the landing is still the neighbour cell.
			var direction := Vector2(axis).normalized()
			var middle := Vector2(cell) + Vector2(0.5, 0.5)
			var offset := position / Rules.CELL_SIZE - middle
			var along := offset.dot(direction)
			var lateral := absf(offset.dot(Vector2(-direction.y, direction.x)))
			if lateral > 0.5 or absf(along) > VAULT_FROM or not best.is_empty() and absf(along) >= nearest:
				continue
			var side := 1 if along >= 0.0 else -1
			var landing := cell - axis * side
			if world.blocks_movement(landing):
				continue
			nearest = absf(along)
			# Pulled onto the line through the middle of the opening, then over.
			best = {"distance": nearest, "from": (middle + direction * along) * Rules.CELL_SIZE,
				"to": NavGrid.center_of(landing), "center": NavGrid.center_of(cell), "cell": cell, "along": along,
				"axis": axis}
	if best.is_empty():
		return best
	best["key"] = window_key(world, best["cell"])
	best["pallet"] = world.kind_at(best["cell"]) == WallKind.PALLET_DOWN
	if best["pallet"] or not world.is_diagonal(best["cell"]):
		_aim_at_middle(world, best)
	return best


## Openings are two cells wide or more: moves the vault `found` to the middle of its one.
func _aim_at_middle(world: WorldMap, found: Dictionary) -> void:
	var axis: Vector2i = found["axis"]
	var along: float = found["along"]
	var line := Vector2i(axis.y, axis.x)
	var first: Vector2i = found["cell"]
	var last := first
	var kind := world.kind_at(first)
	while world.kind_at(first - line) == kind and not world.is_diagonal(first - line):
		first -= line
	while world.kind_at(last + line) == kind and not world.is_diagonal(last + line):
		last += line
	var middle := (Vector2(first) + Vector2(last)) / 2.0 + Vector2(0.5, 0.5)
	var side := 1.0 if along >= 0.0 else -1.0
	var landing := (middle - Vector2(axis) * side) * Rules.CELL_SIZE
	if not world.blocks_movement(NavGrid.cell_of(landing)):
		found["from"] = (middle + Vector2(axis).normalized() * along) * Rules.CELL_SIZE
		found["to"] = landing


## The same for openings at any angle (WorldMap.openings), each along its own line: the
## nearest one, if it is nearer than `nearest` cells.
func _vault_at_an_angle(world: WorldMap, nearest: float) -> Dictionary:
	var best := {}
	for opening: Dictionary in world.openings:
		var pallet: bool = opening["kind"] == WallKind.PALLET
		if not world.is_vault_now(opening) or _blocked_until.has(opening["key"]) or role == Rules.Role.CAT and pallet:
			continue
		var center: Vector2 = opening["center"]
		var direction: Vector2 = opening["across"]
		var offset := position - center
		var along := offset.dot(direction) / Rules.CELL_SIZE
		if absf(offset.cross(direction)) > opening["half"] or absf(along) > VAULT_FROM or absf(along) >= nearest:
			continue
		var landing := center - direction * Rules.CELL_SIZE * (1.0 if along >= 0.0 else -1.0)
		if not world.has_room(landing):
			continue
		nearest = absf(along)
		best = {"distance": nearest, "from": center + direction * along * Rules.CELL_SIZE, "to": landing,
			"center": center, "key": opening["key"], "pallet": pallet}
	return best


## Window blocker: counts a mouse's vaults per window during a chase and blocks
## the window for this mouse after too many (see Rules.WINDOW_BLOCK_VAULTS).
## The vault that triggers the block still happens.
func _count_window_vault(cell: Vector2i) -> void:
	if role != Rules.Role.MOUSE or _chase_left <= 0.0:
		return
	var count: int = _window_vaults.get(cell, 0) + 1
	if count < Rules.WINDOW_BLOCK_VAULTS and _clock >= _reblock_until.get(cell, -1.0):
		_window_vaults[cell] = count
		return
	_window_vaults.erase(cell)
	_blocked_until[cell] = _clock + Rules.WINDOW_BLOCK_TIME
	_reblock_until[cell] = _clock + Rules.WINDOW_BLOCK_TIME + Rules.WINDOW_REBLOCK_TIME
	_sync_blocked_windows()
	Network.log_line("window %s blocked for %s" % [cell, display_name])


func _sync_blocked_windows() -> void:
	var world := get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	var cells := PackedInt32Array()
	for cell: Vector2i in _blocked_until:
		for other in window_cells(world, cell) if world else [cell]:
			cells.append(MapGenerator.index(other.x, other.y))
	blocked_windows = cells


## A window or fence gap is two cells wide: its first cell (the key the window
## blocker counts by), from any of its cells.
static func window_key(world: WorldMap, cell: Vector2i) -> Vector2i:
	var axis := world.vault_axis(cell)
	if axis == Vector2i.ZERO or world.is_diagonal(cell):
		return cell
	var line := Vector2i(axis.y, axis.x)
	var kind := world.kind_at(cell)
	while world.kind_at(cell - line) == kind and not world.is_diagonal(cell - line):
		cell -= line
	return cell


## All cells of the window or fence gap whose first cell is `key`.
static func window_cells(world: WorldMap, key: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [key]
	var axis := world.vault_axis(key)
	if axis == Vector2i.ZERO:
		return cells
	var line := Vector2i(axis.y, axis.x)
	var kind := world.kind_at(key)
	while world.kind_at(cells[-1] + line) == kind and not world.is_diagonal(cells[-1] + line):
		cells.append(cells[-1] + line)
	return cells


## The distance run in one straight line so far, for fast vaults. Turning more than
## VAULT_FAST_ANGLE away from where the run-up started, or slowing below running,
## starts a new run-up.
func _track_run_up(real_velocity: Vector2, delta: float) -> void:
	var speed := real_velocity.length()
	if speed < Rules.VAULT_RUN_MOMENTUM * Rules.MOUSE_RUN_SPEED:
		_run_up = 0.0
		_run_direction = Vector2.ZERO
		return
	var direction := real_velocity / speed
	if _run_direction == Vector2.ZERO or _degrees_between(_run_direction, direction) > Rules.VAULT_FAST_ANGLE:
		_run_direction = direction
		_run_up = 0.0
	_run_up += speed * delta
	if _run_up >= Rules.VAULT_RUN_UP and _momentum.length() >= Rules.VAULT_RUN_MOMENTUM * Rules.MOUSE_RUN_SPEED:
		_rush = _run_direction
		_rush_until = _clock + Rules.VAULT_LATE


## Picks the vault speed. The cat always vaults at the same, slowest speed.
func _vault_duration_for(across: Vector2) -> float:
	_fast_vault = false
	if role == Rules.Role.CAT:
		var time := Rules.VAULT_TIME_CAT * (Rules.PERK_BULLDOZER if perk == Perks.Perk.BULLDOZER else 1.0)
		_last_vault = "cat %.2fs" % time
		return time
	var speed := _momentum.length()
	var angle := _degrees_between(_momentum, across) if speed > 0.01 else 180.0
	var straight := _run_direction != Vector2.ZERO and _degrees_between(_run_direction, across) <= Rules.VAULT_FAST_ANGLE
	var kind := "slow"
	var duration := Rules.VAULT_TIME_SLOW
	var at_speed := speed >= Rules.VAULT_RUN_MOMENTUM * Rules.MOUSE_RUN_SPEED and angle <= Rules.VAULT_MAX_ANGLE
	# (The key counts, not only the speed: coming in askew it is slowed down by the wall.)
	if at_speed or _input.run and not _input.crouch:
		# (Or it ran into the opening a moment ago and pressed Space a little late.)
		var late := not at_speed and _clock <= _rush_until and angle <= Rules.VAULT_MAX_ANGLE \
			and _degrees_between(_rush, across) <= Rules.VAULT_FAST_ANGLE
		if late:
			_momentum = across.normalized() * Rules.VAULT_RUN_MOMENTUM * Rules.MOUSE_RUN_SPEED
		if late or at_speed and straight and _run_up >= Rules.VAULT_RUN_UP:
			kind = "fast"
			duration = Rules.VAULT_TIME_FAST
			_fast_vault = true
		else:
			kind = "medium"
			duration = Rules.VAULT_TIME_MEDIUM
	_last_vault = "%s %.2fs (momentum %.1f cells/s, %.0f deg, straight run-up %.1f cells)" \
		% [kind, duration, speed, angle, _run_up if straight else 0.0]
	return duration


static func _degrees_between(a: Vector2, b: Vector2) -> float:
	return rad_to_deg(absf(a.angle_to(b)))


## Moves the character over the opening. Collisions are ignored on the way, the
## landing cell was checked to be free when the vault started.
func _continue_vault(delta: float) -> void:
	_vault_time += delta
	var t := minf(_vault_time / _vault_duration, 1.0)
	action_progress = t
	_make_sounds()
	position = _vault_from.lerp(_vault_to, ActionMotion.along(ActionMotion.CROSSINGS[action_name], t) if ActionMotion.CROSSINGS.has(action_name) else t)
	if t >= 1.0:
		posture = Rules.Posture.STAND
		if _fast_vault:
			# A fast vault keeps the momentum (and the run-up) for the next opening.
			_momentum = facing * _momentum.length()
			_run_direction = facing
		else:
			_momentum = Vector2.ZERO
			_run_up = 0.0
			_run_direction = Vector2.ZERO


# --- Drawing --------------------------------------------------------------------

func _draw() -> void:
	var radius := Rules.PLAYER_RADIUS * Rules.CELL_SIZE
	if health == Rules.Health.ESCAPED:
		return
	if posture == Rules.Posture.HIDING: # only its own player sees it (see Sight), through the locker's top
		_draw_sprite()
		return
	if posture == Rules.Posture.CROUCH or posture == Rules.Posture.CARRIED:
		radius *= 0.75
	if posture == Rules.Posture.STUNNED:
		for k in 3: # stars going round its head
			var star := facing_row(_body_way) * NECK * 0.7 + (Vector2.from_angle(TAU * k / 3.0 + _animation_time * 5.0) * Vector2(1.0, 0.7) * radius * 1.2)
			draw_rect(Rect2((star - Vector2(2.5, 0.5)).round(), Vector2(5, 1)), STUN_COLOR)
			draw_rect(Rect2((star - Vector2(0.5, 2.5)).round(), Vector2(1, 5)), STUN_COLOR)
	if health == Rules.Health.HOOKED or _shown_animation in ["hook_death", "hook_dead"]: # its shadow on the ground, well below it
		for row in [[-5, 4], [-4, 6], [-3, 7], [-2, 8], [-1, 8], [0, 8], [1, 8], [2, 7], [3, 6], [4, 4]]:
			draw_rect(Rect2((_shift + Vector2(5 - row[1], 7 + row[0])).round(), Vector2(row[1] * 2, 1)), Color(0, 0, 0, 0.35))
	if _falling >= 0.0:
		_draw_fall_shadow()
	elif _landed < DUST_TIME:
		_draw_dust()
	_draw_sprite()
	if is_looking_far():
		_draw_binoculars()
	_draw_hook_blood()
	if health == Rules.Health.HOOKED:
		_draw_hook_clock()
	if role == Rules.Role.CAT and _animation() == "strike":
		_draw_claw_marks()


## Two little tubes before its eyes, with the sky in the glass.
func _draw_binoculars() -> void:
	draw_set_transform(Vector2.ZERO, roundf(look_way().angle() / (PI / 4.0)) * PI / 4.0)
	for side: float in [-3.5, 0.5]:
		draw_rect(Rect2(7, side, 6, 3), Color(0.1, 0.1, 0.12))
		draw_rect(Rect2(12, side, 2, 3), Color(0.55, 0.8, 0.95))
	draw_rect(Rect2(8, -0.5, 2, 1), Color(0.3, 0.3, 0.33))
	draw_set_transform(Vector2.ZERO)


## Below it: how long the stage it is in lasts yet, and in the second one the failed skill checks.
func _draw_hook_clock() -> void:
	var bar := Rect2(-12, 21, 24, 3)
	var left := 1.0 - hook_share()
	draw_rect(bar.grow(1), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * (left if left > 0.0 else 1.0)), bar.size.y)), hook_color()) # (overtime: full, flashing)
	if hook_stage == 2:
		for k in Rules.HOOK_FAILS:
			var pip := Rect2(-7 + k * 5, 26, 4, 3)
			draw_rect(pip.grow(1), Color(0, 0, 0, 0.75))
			draw_rect(pip, BLOOD_COLORS[0].lightened(0.25) if k < hook_fails else Color(1, 1, 1, 0.3))


## The colour of its hook clock: gold, red in the second stage, flashing in the last quarter
## and in overtime; icy while it stands still.
func hook_color() -> Color:
	if hook_frozen:
		return Color(0.55, 0.85, 1.0)
	var color := Color(0.95, 0.75, 0.3) if hook_stage < 2 else Color(0.9, 0.22, 0.18)
	return color.lightened(0.45) if hook_share() > 0.75 and fposmod(hook_left, 1.0) < 0.5 else color


## Blood on the hook: it sprays when the hook goes in (more the second and the third time) and
## at every spasm of a mouse that dies there, and drips as long as it hangs.
func _draw_hook_blood() -> void:
	var wound := _shift + facing * 4.0
	match _shown_animation:
		"impaled":
			_draw_spray(wound, (_carrier().action_progress - 0.58) / 0.4 if _carrier() else 1.0, 14 if hook_count == 0 else 26)
		"hook_death", "pang":
			for k in 3:
				_draw_spray(wound, (_animation_time - k * 0.38) / 0.5, 16, k)
	if health != Rules.Health.HOOKED and _shown_animation != "hook_death":
		return
	_draw_spray(wound, (Time.get_ticks_msec() - _slipped_at) / 600.0, 12) # (it slipped)
	for k in 3 if hook_stage < 2 else 6: # seen from above: a drop gets smaller, then splashes beside the body
		var clock := _animation_time * 1.1 + k * 0.37
		var fallen := fposmod(clock, 1.0)
		var at := (_shift + Vector2.from_angle(k * 2.4 + floorf(clock) * 1.7) * (8.0 + k % 3 * 1.5)).round()
		if fallen < 0.6:
			draw_rect(Rect2(at, Vector2.ONE * (2.0 if fallen < 0.3 else 1.0)), BLOOD_COLORS[1])
		else:
			var wide := 1.0 + roundf((fallen - 0.6) * 5.0)
			for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_rect(Rect2(at + way * wide, Vector2.ONE), Color(BLOOD_COLORS[1], 1.6 - fallen))


## Drops flying off `at` in all directions; `age` 0 to 1.
func _draw_spray(at: Vector2, age: float, drops: int, turn := 0) -> void:
	if age <= 0.0 or age >= 1.0:
		return
	for k in drops:
		var way := Vector2.from_angle(k * 2.4 + turn * 1.1) # (golden angle: evenly round)
		var far := (6.0 + 13.0 * fposmod(k * 0.618, 1.0)) * (1.0 - (1.0 - age) * (1.0 - age))
		var size := 2.0 if k % 3 == 0 and age < 0.7 else 1.0
		draw_rect(Rect2((at + way * far).round(), Vector2.ONE * size), Color(BLOOD_COLORS[k % 2], 1.0 - age * age))


## Where the claws went, as far as they reach: three streaks across what is in front of it,
## behind the paw; a lunge has them all the time.
func _draw_claw_marks() -> void:
	var reach := hit_reach() * Rules.CELL_SIZE
	var half := deg_to_rad(Rules.PLAYER_ATTACK_ARC if hits_like_a_person() else Rules.ATTACK_ARC) / 2.0
	var until := clampf((_strike - 0.08) / 0.12, 0.0, 1.0)
	var fade := 1.0 - maxf(_follow, 0.0) / FOLLOW[-1][0]
	if until <= 0.0:
		return
	for k in 3:
		var from := facing.angle() + half # (it comes round from its right)
		draw_arc(Vector2.ZERO, reach - 4.0 * k, from, from - 2.0 * half * until, 12, Color(SWIPE_COLOR, SWIPE_COLOR.a * fade * (1.0 - 0.25 * k)), 1.5)


## The way sprites are drawn for `way`: the nearest of the eight directions.
static func facing_row(way: Vector2) -> Vector2:
	return Vector2.from_angle(SpriteBank.character_row(way) * PI / 4.0)


## The character's pixel-art frame: its animation, the row for its facing, the
## frame of its step; tinted when hurt, grey when dead, smaller when carried. A sheet
## has as many frames as it is wide.
## The shadow of a falling body: where it will come down, sliding under it and darker as it comes.
func _draw_fall_shadow() -> void:
	var drawn := drawn_frame()
	if drawn.is_empty():
		return
	var down := fallen()
	var side: float = drawn["region"].size.x * lerpf(0.75, 1.0, down)
	var at := Vector2(7, 11) * (1.0 - down)
	draw_texture_rect_region(drawn["sheet"], Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), drawn["region"], Color(0, 0, 0, lerpf(0.12, 0.45, down)))


## What a landing throws up: puffs in a ring, twice as wide after a fall from an upper floor.
func _draw_dust() -> void:
	var life := _landed / DUST_TIME
	var out := 1.0 - (1.0 - life) * (1.0 - life)
	for k in 16 if _hard else 9:
		var angle := k * 2.39996
		var at := Vector2.from_angle(angle) * lerpf(6.0, (24.0 if _hard else 14.0) + 5.0 * (k % 3), out)
		var side := roundf((5.0 if _hard else 3.0) * (1.0 - life) + k % 2 + 1.0)
		draw_rect(Rect2((at - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side), Color(DUST[k % 3], 0.7 * (1.0 - life)))


func _draw_sprite() -> void:
	if action_name == "turn into a cat":
		_draw_transformation()
		return
	var cat := role == Rules.Role.CAT
	var animation := _animation()
	if cat and animation == "walk":
		_draw_walking_cat()
		return
	var sheet := _sheet("cat" if cat else "mouse", animation)
	if sheet == null:
		draw_circle(Vector2.ZERO, Rules.PLAYER_RADIUS * Rules.CELL_SIZE, CAT_COLOR if role == Rules.Role.CAT else MOUSE_COLOR)
		return
	var tint := Color.WHITE
	match health:
		Rules.Health.INJURED:
			tint = Color(1.0, 0.94, 0.94)
		Rules.Health.DYING:
			tint = Color(1.0, 0.86, 0.86)
		Rules.Health.HOOKED: # (bloody enough by itself)
			tint = Color(1.0, 0.9, 0.9)
		Rules.Health.DEAD:
			tint = Color(0.45, 0.45, 0.5, 0.85)
			if dies_on_hook(): # (its colour goes with it)
				tint = Color(1.0, 0.9, 0.9).lerp(DEAD_COLOR, smoothstep(0.45, 1.0, _animation_time / Rules.HOOK_DEATH_TIME))
			elif animation == "hook_dead":
				tint = DEAD_COLOR
	if posture == Rules.Posture.HIDING:
		tint.a = 0.5
	elif action_name == "jump in the hatch":
		tint = tint.darkened(smoothstep(0.6, 1.0, action_progress))
	var drawn := drawn_frame()
	var region: Rect2 = drawn["region"]
	var place: Rect2 = drawn["place"]
	if action_name == "fast vault": # so quick that one sees where it was, too
		for k in [3, 2, 1]:
			if action_progress * 36.0 >= GHOST_GAP * (k - 0.5):
				draw_texture_rect_region(sheet, Rect2(place.position - action_way * GHOST_GAP * k, place.size), region, Color(tint, 0.45 / k))
	draw_texture_rect_region(sheet, place, region, tint)
	var wounds := _wounds(animation)
	if wounds:
		draw_texture_rect_region(wounds, place, region, tint)


## The blood on the fur of a hurt mouse, drawn over any fur (tools/blood_sprites.py): claw
## marks when injured, far more when it is down. On the hook it is in the drawings themselves.
func _wounds(animation: String) -> Texture2D:
	if role != Rules.Role.MOUSE or health not in [Rules.Health.INJURED, Rules.Health.DYING, Rules.Health.DEAD]:
		return null
	return SpriteBank.character("mouse", animation, "blood1" if health == Rules.Health.INJURED else "blood2")


func _sheet(role_name: String, animation: String) -> Texture2D:
	var as_role := Rules.Role.CAT if role_name == "cat" else Rules.Role.MOUSE
	if animation == "pang": # (the spasms of the last hook)
		animation = "hook_death"
	return SpriteBank.character(role_name, animation, Skins.folder(as_role, looks[as_role]))


## A mouse becoming a cat: it shakes and swells in a cloud, the cat shows through it more and
## more, then stands there on unsteady legs.
func _draw_transformation() -> void:
	var p := action_progress
	var turned := smoothstep(0.3, 0.7, p)
	var shake := Vector2(sin(p * 170.0), cos(p * 131.0)) * 1.6 * sin(PI * clampf(p / 0.85, 0.0, 1.0))
	for part: Array in [["mouse", "crouch" if p < 0.2 else "stagger", 1.0 - turned, lerpf(1.0, 1.5, turned)],
			["cat", "crouch" if p < 0.75 else "stagger", turned, lerpf(0.6, 1.0, turned)]]:
		if part[2] <= 0.0:
			continue
		var sheet := _sheet(part[0], part[1])
		var side := sheet.get_height() / 8.0
		var size: float = side * part[3]
		draw_texture_rect_region(sheet, Rect2(_shift + shake - Vector2.ONE * size / 2.0, Vector2.ONE * size),
			Rect2(int(p * 12.0) % 4 * side, SpriteBank.character_row(facing) * side, side, side), Color(1, 1, 1, part[2]))
	for k in 14: # the cloud: puffs going round and out, then sparks falling
		var angle := TAU * k / 14.0 + p * (5.0 if k % 2 == 0 else -4.0)
		var life := clampf((p - 0.02 * k) / 0.7, 0.0, 1.0)
		var at := _shift + Vector2.from_angle(angle) * lerpf(5.0, 19.0, life) * Vector2(1.0, 0.8)
		var wide := roundf(7.0 * sin(PI * life))
		if wide > 0.0:
			draw_rect(Rect2((at - Vector2.ONE * wide / 2.0).round(), Vector2.ONE * wide), Color(CLOUD_COLORS[k % 3], 0.75 * (1.0 - life * 0.6)))


## What is drawn of a mouse now: {sheet, region (of the sheet), place (off its position)}, or empty.
func drawn_frame() -> Dictionary:
	var animation := _animation()
	var sheet := _sheet("cat" if role == Rules.Role.CAT else "mouse", animation)
	if sheet == null:
		return {}
	var size := float(sheet.get_height()) / 8.0
	var frames := maxi(roundi(sheet.get_width() / size), 1)
	return {"sheet": sheet, "region": Rect2(maxi(_frame, 0) % frames * size, SpriteBank.character_row(_drawn_way(animation)) * size, size, size),
		"place": Rect2(_shift - Vector2.ONE * size * _size / 2.0, Vector2.ONE * size * _size)}


## The way the drawn character is turned.
func _drawn_way(animation: String) -> Vector2:
	if ActionMotion.LIFTS.has(action_name) and animation == "pulled": # by the scruff, then along the cat's back
		return action_way.rotated(PI * (1.0 - ActionMotion.share(ActionMotion.LIFTS[action_name], action_progress)))
	if not _pose.is_empty() and animation != "crawl":
		return action_way.rotated(PI * _pose["turn"])
	if animation == "dazed":
		return _body_way
	return action_way if role == Rules.Role.CAT and action_name != "" else facing


## The cat on its feet: its body the way it goes, its head turned to what it looks at.
func _draw_walking_cat() -> void:
	var body := _sheet("cat", "body")
	var head := _sheet("cat", "head")
	if body == null or head == null:
		return
	var size := float(body.get_height()) / 8.0
	var row := SpriteBank.character_row(_body_way)
	var corner := _shift - Vector2.ONE * size / 2.0
	draw_texture_rect_region(body, Rect2(corner, Vector2.ONE * size), Rect2(maxi(_frame, 0) * size, row * size, size, size))
	var neck := (Vector2.from_angle(row * PI / 4.0) * NECK).round()
	var looks := SpriteBank.character_row(facing)
	var nod := 0
	if aftermath == Aftermath.HIT: # it licks its paw
		head = _sheet("cat", "licking")
		nod = 0 if _since_attack < 0.12 else 1 + int(_since_attack * 9.0) % 4
	elif aftermath == Aftermath.MISS and _since_attack < 0.6: # it shakes its head
		looks = posmod(looks + [1, 0, -1, 0][int(_since_attack * 14.0) % 4], 8)
	draw_texture_rect_region(head, Rect2(corner + neck, Vector2.ONE * size), Rect2(nod * size, looks * size, size, size))
