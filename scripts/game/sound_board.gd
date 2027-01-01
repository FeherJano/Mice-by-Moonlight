class_name SoundBoard
extends Node2D
## The match's sounds, in assets/sounds/ (made by tools/make_sounds.py, or recordings: CREDITS.md).
##
## - Events the server decides (vault, hit, pallet, hook, locker, crows, a finished
##   generator, a gate opening, a failed skill check) are sent to every peer with
##   event() and play where they happened, fading with distance.
## - Footsteps are played on each peer for the characters it can see (and its own),
##   faster when running; crouching is silent.
## - A begun generator chugs, louder and faster as it nears done; a regressing one crackles.
## - UI sounds (skill checks, the heartbeat) play without a position: play_ui().

const GROUP := &"sound_board"
const HEARING := 45.0 ## Cells at which a sound has faded out.
## Sounds heard from further away: cells. A mouse that is caught cries out,
## and longer when it is hung on a hook.
const FAR := {"mouse_down": 150.0, "mouse_hooked": 150.0, "hook_scream": 150.0, "squeak": 120.0, "transform": 80.0}
const SNOWY := ["snow_path"] ## Floors (sprites/ground/) that crunch.
const SOFT := ["lawn", "straw", "plough", "mud", "sawdust", "bedroom_carpet", "kids_carpet", "trail"] ## Those one hears as grass.
const STEP_DISTANCE := 3.0 ## Cells between footsteps.
const SOUNDS := {
	"heartbeat": preload("res://assets/sounds/heartbeat.wav"),
	"generator": preload("res://assets/sounds/generator.wav"),
	"generator_kick": preload("res://assets/sounds/generator_kick.wav"),
	"spark": preload("res://assets/sounds/spark.wav"),
	"cheer": preload("res://assets/sounds/cheer.wav"),
	"generator_done": preload("res://assets/sounds/generator_done.wav"),
	"pallet": preload("res://assets/sounds/pallet.wav"),
	"pallet_break": preload("res://assets/sounds/pallet_break.wav"),
	"vault": preload("res://assets/sounds/vault.wav"),
	"vault_clatter": preload("res://assets/sounds/vault_clatter.wav"),
	"vault_land": preload("res://assets/sounds/vault_land.wav"),
	"vault_dash": preload("res://assets/sounds/vault_dash.wav"),
	"mouse_hurt": preload("res://assets/sounds/mouse_hurt.wav"),
	"mouse_down": preload("res://assets/sounds/mouse_down.wav"),
	"mouse_hooked": preload("res://assets/sounds/mouse_hooked.wav"),
	"cat_stunned": preload("res://assets/sounds/cat_stunned.wav"),
	"cat_purr": preload("res://assets/sounds/cat_purr.wav"),
	"attack_blocked": preload("res://assets/sounds/attack_blocked.wav"),
	"hook": preload("res://assets/sounds/hook.wav"),
	"hook_slam": preload("res://assets/sounds/hook_slam.wav"),
	"hook_scream": preload("res://assets/sounds/hook_scream.wav"),
	"locker": preload("res://assets/sounds/locker.wav"),
	"door_open": preload("res://assets/sounds/door_open.wav"),
	"door_close": preload("res://assets/sounds/door_close.wav"),
	"door_slam": preload("res://assets/sounds/door_slam.wav"),
	"lid": preload("res://assets/sounds/lid.wav"),
	"hatch": preload("res://assets/sounds/hatch.wav"),
	"crows": preload("res://assets/sounds/crows.wav"),
	"gate": preload("res://assets/sounds/gate.wav"),
	"endgame": preload("res://assets/sounds/endgame.ogg"), # (the same everywhere: MatchObjects, as the collapse begins)
	"roller": preload("res://assets/sounds/roller.wav"),
	"item": preload("res://assets/sounds/item.wav"),
	"squeak": preload("res://assets/sounds/squeak.wav"),
	"transform": preload("res://assets/sounds/transform.wav"),
	"toy": preload("res://assets/sounds/toy.wav"),
	"toy_break": preload("res://assets/sounds/toy_break.wav"),
	"light_on": preload("res://assets/sounds/light_on.wav"),
	"light_off": preload("res://assets/sounds/light_off.wav"),
	"blind": preload("res://assets/sounds/blind.wav"),
	"skill_warning": preload("res://assets/sounds/skill_warning.wav"),
	"skill_great": preload("res://assets/sounds/skill_great.wav"),
	"skill_fail": preload("res://assets/sounds/skill_fail.wav"),
}

## Sounds with several recordings: one of them at random, a little higher or lower.
const VARIED := {
	"footstep_grass": [preload("res://assets/sounds/footstep_grass_0.wav"), preload("res://assets/sounds/footstep_grass_1.wav"), preload("res://assets/sounds/footstep_grass_2.wav"),
		preload("res://assets/sounds/footstep_grass_3.wav"), preload("res://assets/sounds/footstep_grass_4.wav")],
	"footstep_snow": [preload("res://assets/sounds/footstep_snow_0.wav"), preload("res://assets/sounds/footstep_snow_1.wav"), preload("res://assets/sounds/footstep_snow_2.wav"),
		preload("res://assets/sounds/footstep_snow_3.wav"), preload("res://assets/sounds/footstep_snow_4.wav")],
	"footstep_wood": [preload("res://assets/sounds/footstep_wood_0.wav"), preload("res://assets/sounds/footstep_wood_1.wav"), preload("res://assets/sounds/footstep_wood_2.wav"),
		preload("res://assets/sounds/footstep_wood_3.wav"), preload("res://assets/sounds/footstep_wood_4.wav")],
	"footstep_concrete": [preload("res://assets/sounds/footstep_concrete_0.wav"), preload("res://assets/sounds/footstep_concrete_1.wav"), preload("res://assets/sounds/footstep_concrete_2.wav"),
		preload("res://assets/sounds/footstep_concrete_3.wav"), preload("res://assets/sounds/footstep_concrete_4.wav")],
	"hit": [preload("res://assets/sounds/hit_0.wav"), preload("res://assets/sounds/hit_1.wav"), preload("res://assets/sounds/hit_2.wav")],
	"grab": [preload("res://assets/sounds/grab_0.wav"), preload("res://assets/sounds/grab_1.wav"), preload("res://assets/sounds/grab_2.wav")],
}

## Characters node and MatchObjects of the game scene, set by game.gd.
var characters: Node
var objects: MatchObjects

var _last_positions := {} # character id -> position last frame
var _step_timers := {} # character id -> cells walked since its last step
var _hums := {} # generator index -> AudioStreamPlayer2D
var _crackle := {} # regressing generator index -> seconds until its next crackle
var _played := 0 # sounds started, for tests
var _last_event := "" # the last sound of the server's events, for tests


func _ready() -> void:
	add_to_group(GROUP)


## Server: plays `sound_name` at `at` on every peer. Safe to call from anywhere on
## the server; does nothing when there is no sound board (tests).
static func event_from(node: Node, sound_name: String, at: Vector2) -> void:
	var board := node.get_tree().get_first_node_in_group(GROUP) as SoundBoard
	if board and node.multiplayer.is_server():
		board._play_event.rpc(sound_name, at)


## Plays a UI sound on this peer, if there is a sound board.
static func ui_from(node: Node, sound_name: String, volume_db := 0.0) -> void:
	var board := node.get_tree().get_first_node_in_group(GROUP) as SoundBoard
	if board:
		board.play_ui(sound_name, volume_db)


func played() -> int:
	return _played


@rpc("authority", "call_local", "unreliable")
func _play_event(sound_name: String, at: Vector2) -> void:
	_last_event = sound_name
	play_at(sound_name, at)


func play_at(sound_name: String, at: Vector2, volume_db := 0.0) -> void:
	var player := AudioStreamPlayer2D.new()
	if VARIED.has(sound_name):
		player.stream = (VARIED[sound_name] as Array).pick_random()
		player.pitch_scale = randf_range(0.95, 1.06)
	else:
		player.stream = SOUNDS[sound_name]
	player.position = at
	player.volume_db = volume_db
	player.max_distance = FAR.get(sound_name, HEARING) * Rules.CELL_SIZE
	player.attenuation = 1.0 if FAR.has(sound_name) else 1.5
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
	_played += 1


func play_ui(sound_name: String, volume_db := 0.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = SOUNDS[sound_name]
	player.volume_db = volume_db
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
	_played += 1


func _process(delta: float) -> void:
	if characters:
		_footsteps(delta)
	if objects:
		_generator_hums()
		_crackles(delta)


## A step every STEP_DISTANCE cells walked or run; louder when running. Counting
## distance, not time, keeps the rhythm right however often positions update.
func _footsteps(_delta: float) -> void:
	var me := Network.local_character_id()
	for node in characters.get_children():
		var character := node as PlayerCharacter
		var id := character.peer_id
		var last: Vector2 = _last_positions.get(id, character.position)
		_last_positions[id] = character.position
		var moved := last.distance_to(character.position) / Rules.CELL_SIZE
		var heard := character.visible or id == me
		if not heard or moved > 3.0 or character.posture != Rules.Posture.STAND:
			continue # silent, crouching, or teleported (vault, spawn)
		var walked: float = _step_timers.get(id, 0.0) + moved
		if walked >= STEP_DISTANCE:
			walked -= STEP_DISTANCE
			if character.on_socks():
				continue
			play_at("footstep_" + ground_at(character.position), character.position, -4.0 if character.running else -10.0)
		_step_timers[id] = walked


## What one walks on at `at`: "wood" in a house, "concrete" on a pavement, a road and down
## in a basement, "grass" elsewhere; in a building it depends on the floor.
func ground_at(at: Vector2) -> String:
	var cell := Vector2i((at / Rules.CELL_SIZE).floor())
	var floor_kind := MapGenerator.floor_at(cell)
	if floor_kind in SNOWY:
		return "snow"
	if floor_kind != "" and floor_kind not in SOFT:
		return "wood" if floor_kind in IndoorTheme.WOODEN else "concrete"
	if MapGenerator.level_at(cell)["name"] in ["Basement", "Cellar"] or Ambience.is_paved(cell):
		return "concrete"
	var world := get_tree().get_first_node_in_group(WorldMap.GROUP) as WorldMap
	if floor_kind == "" and world and world.is_indoor(cell):
		return "wood"
	return "snow" if MapGenerator.style == "snow" and floor_kind == "" else "grass"


func _crackles(delta: float) -> void:
	for i in objects.generators.size():
		if not objects.generators[i]["regressing"]:
			_crackle.erase(i)
			continue
		_crackle[i] = _crackle.get(i, 0.3) - delta
		if _crackle[i] <= 0.0:
			_crackle[i] = randf_range(0.7, 1.8)
			play_at("spark", objects.generators[i]["center"], -12.0)


func _generator_hums() -> void:
	for i in objects.generators.size():
		var generator: Dictionary = objects.generators[i]
		var humming: bool = generator["progress"] > 0.0 and not generator["done"]
		if humming and not _hums.has(i):
			var hum := AudioStreamPlayer2D.new()
			var stream: AudioStreamWAV = SOUNDS["generator"].duplicate()
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = stream.data.size() / 2 # 16-bit mono: two bytes a sample
			hum.stream = stream
			hum.position = generator["center"]
			hum.max_distance = HEARING * Rules.CELL_SIZE
			add_child(hum)
			hum.play()
			_hums[i] = hum
		if _hums.has(i):
			if humming:
				_hums[i].volume_db = lerpf(-26.0, -4.0, generator["progress"])
				_hums[i].pitch_scale = lerpf(0.6, 1.7, generator["progress"])
			else:
				_hums[i].queue_free()
				_hums.erase(i)
