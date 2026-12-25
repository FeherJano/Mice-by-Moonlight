class_name PlayerInput
extends MultiplayerSynchronizer
## Input for one character. Its multiplayer authority is the owning peer, which
## reads the keyboard; the synchronizer sends the fields below to the server, which
## does the actual movement (see player.gd). Clients never move themselves.

@export var direction := Vector2.ZERO
@export var run := false ## Shift held (mice only).
@export var crouch := false ## Ctrl held (mice only).
@export var interact := false ## E held: repair, heal, unhook, open a gate.
## Counts Space presses. The server reacts when it grows, so a press is never lost
## between two synchronizer updates the way a "pressed this frame" flag could be.
@export var vault_presses := 0
## Where the cat looks: a unit vector from the character toward the mouse cursor
## (zero: no change). The cat's view cone follows it, independent of moving.
@export var aim := Vector2.ZERO
## The cat's attack: counts presses (like vault_presses) and whether it is held.
@export var attack_presses := 0
@export var attack_held := false
## Right mouse button held: use the item (mice).
@export var use_item := false
## Counts presses of the key that puts the item down (mice).
@export var drop_presses := 0
## With a flashlight in use: the cat it shines at (id) and where the cursor is, in pixels from
## the middle of that cat as this player sees it (see Flashlights).
@export var light_on := 0
@export var light_at := Vector2.ZERO
## Counts the owner's physics frames; the server reports back the last one it used,
## so the client can correct its own predicted movement (see PlayerCharacter).
@export var input_seq := 0

## A bot of the lobby, or in a dev test a character that moves by itself (see
## _bot_input()) while not controlled.
var bot := false
## How a mouse bot plays (MouseBrain.Style).
var mouse_style := MouseBrain.Style.BALANCED:
	set(value):
		mouse_style = value
		if mouse_brain:
			mouse_brain.style = value
## How a cat bot plays (CatBrain.Style).
var cat_style := CatBrain.Style.BALANCED:
	set(value):
		cat_style = value
		if cat_brain:
			cat_brain.style = value
## How good the bot is (BotSkill.Level).
var bot_level := BotSkill.Level.HARD:
	set(value):
		bot_level = value
		if mouse_brain:
			mouse_brain.skill = BotSkill.TRAITS[value]
		if cat_brain:
			cat_brain.skill = BotSkill.TRAITS[value]
## The bot's mind (a mouse's or a cat's), made when it first plays.
var mouse_brain: MouseBrain
var cat_brain: CatBrain
var _ways := EightWays.new()


func _enter_tree() -> void:
	var id := str(get_parent().name).to_int()
	if not Network.test_mode and Network.is_bot(id):
		var entry: Dictionary = Network.players[id]
		bot = true
		bot_level = entry["level"]
		mouse_style = entry["style"]
		cat_style = entry["style"] if not Network.is_infection() else CatBrain.Style.HUNTER # (no hook or generator to guard)
		return
	bot_level = Network.bot_level
	if Network.bot_mode and not Network.test_mode:
		mouse_style = Network.bot_mouse_style as MouseBrain.Style
		cat_style = Network.bot_cat_style as CatBrain.Style


## True if a bot plays this character (on the peer that moves it).
func is_ai() -> bool:
	if Network.test_mode:
		return bot and (get_parent() as PlayerCharacter).peer_id != Network.controlled_id \
			or Network.bot_mode and (get_parent() as PlayerCharacter).peer_id == Network.controlled_id
	return (bot or Network.bot_mode) and is_multiplayer_authority()


func _ready() -> void:
	set_process(get_multiplayer_authority() == multiplayer.get_unique_id())


func _process(delta: float) -> void:
	if Network.test_mode and (get_parent() as PlayerCharacter).peer_id != Network.controlled_id:
		if bot:
			_bot_input(delta)
			return
		direction = Vector2.ZERO # dev test: the character not being controlled stands still
		run = false
		crouch = false
		interact = false
		use_item = false
		attack_held = false
		return
	if bot and not Network.test_mode or Network.bot_mode: # (its own aim: a bot does not look at the mouse cursor)
		_bot_input(delta)
		return
	aim = cursor_aim()
	_point_light()
	if ChatBox.has_keyboard(self): # what is written is not for the character
		direction = Vector2.ZERO
		run = false
		crouch = false
		interact = false
		use_item = false
		attack_held = false
		return
	var on_panel := DevSettings.pointer_on_panel(get_viewport()) or PauseMenu.is_open # a click on a menu is no attack
	attack_held = Input.is_action_pressed("attack") and not on_panel
	if Input.is_action_just_pressed("attack") and not on_panel:
		attack_presses += 1
	run = Input.is_action_pressed("run")
	crouch = Input.is_action_pressed("crouch")
	interact = Input.is_action_pressed("interact")
	use_item = Input.is_action_pressed("use_item") and not on_panel
	if Input.is_action_just_pressed("drop_item"):
		drop_presses += 1
	if SkillCheckUI.capturing():
		direction = Vector2.ZERO # the keys belong to the skill check now
		return
	direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("vault") and not SkillCheckUI.just_dropped():
		vault_presses += 1


func _cursor() -> Vector2:
	var viewport := get_viewport()
	return viewport.get_canvas_transform().affine_inverse() * viewport.get_mouse_position()


func _point_light() -> void:
	var me := get_parent() as PlayerCharacter
	var cat := me.get_parent().get_node_or_null(str(me.light_target)) as Node2D if me.light_target != 0 else null
	light_on = me.light_target if cat else 0
	light_at = _cursor() - cat.global_position if cat else Vector2.ZERO


## The direction from the character to the mouse cursor in the world, or zero
## when the cursor is right on it.
func cursor_aim() -> Vector2:
	var me := get_parent() as PlayerCharacter
	var offset := _cursor() - me.global_position
	return offset.normalized() if offset.length() > 2.0 else Vector2.ZERO


## In the countdown there is time to get to know the map.
func _learn_the_map(me: PlayerCharacter) -> void:
	var scene := me.get_tree().current_scene
	var objects := scene.get_node_or_null("MatchObjects") as MatchObjects if scene else null
	var world := me.get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	if objects and world:
		ChaseMap.of(world, objects).warm_up()


## A bot plays this character (--bot, or the dev menu): a MouseBrain or a
## CatBrain fills in the input.
func _bot_input(delta: float) -> void:
	var me := get_parent() as PlayerCharacter
	run = true
	if me.start_wait > 0.0: # (it would think it is stuck)
		if BotSkill.TRAITS[bot_level]["thinks_ahead"]:
			_learn_the_map(me)
		return
	if me.role == Rules.Role.MOUSE:
		if mouse_brain == null:
			mouse_brain = MouseBrain.new(me, self, mouse_style)
			mouse_brain.skill = BotSkill.TRAITS[bot_level]
		mouse_brain.think(delta)
		direction = _ways.steer(me, direction, delta)
		return
	if cat_brain == null:
		cat_brain = CatBrain.new(me, self, cat_style)
		cat_brain.skill = BotSkill.TRAITS[bot_level]
	cat_brain.think(delta)
	direction = _ways.steer(me, direction, delta)
