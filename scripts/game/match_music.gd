class_name MatchMusic
extends Node
## The music of a match, quietly under the sounds: a calm loop, and another one while
## this peer's mouse is being chased, or its cat chases one. Once the collapse has begun there is only
## its own piece, a clock and more and more around it, in step with the time left. Before and after it plays
## MenuMusic. Settings: Music.

const GROUP := &"match_music"
const LOUDNESS := {"calm": -16.0, "chase": -12.0, "collapse": -11.0} ## dB
const FADE_IN := 1.0 ## Seconds.
const FADE_OUT := 4.0
const HUSHED := 14.0 ## dB the calm music goes down as a cat comes near: the heartbeat is what counts then.
const HUSHED_COLLAPSE := 5.0 ## The same for the collapse's: it is never far away.
const OUT_OF_STEP := 0.4 ## Seconds the collapse's music may be off the time left before it is put right.

var characters: Node
var objects: MatchObjects
## The match is over: everything fades.
var over := false

var _players := {}
var _share := {"calm": 0.0, "chase": 0.0, "collapse": 0.0} # how far each has come in, 0..1


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = PROCESS_MODE_ALWAYS # (a training match stands still in its menu, where one sets the volume)
	for which: String in LOUDNESS:
		var stream: AudioStreamOggVorbis = load("res://assets/sounds/music_%s.ogg" % which)
		stream.loop = which != "collapse"
		var player := AudioStreamPlayer.new()
		player.stream = stream
		add_child(player)
		_players[which] = player


## What should play now: "calm", "chase", "collapse" or "" (nothing).
func wanted() -> String:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	if over or me == null or Settings.music <= 0:
		return ""
	if objects and objects.collapse_left >= 0.0:
		return "collapse"
	if me.role == Rules.Role.MOUSE:
		return "chase" if me.in_chase and me.can_move() else "calm"
	for node in characters.get_children():
		var mouse := node as PlayerCharacter
		if mouse.role == Rules.Role.MOUSE and mouse.in_chase and mouse.can_move():
			return "chase"
	return "calm"


## How strongly this peer's mouse feels a cat near (0 for a cat).
func _terror() -> float:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	return TerrorRadius.felt(me.terror) if me and me.role == Rules.Role.MOUSE and me.is_in_play() else 0.0


func is_playing(which: String) -> bool:
	return (_players[which] as AudioStreamPlayer).playing


func _process(delta: float) -> void:
	var now := wanted()
	for which: String in _players:
		var player: AudioStreamPlayer = _players[which]
		var goal := 1.0 if which == now else 0.0
		_share[which] = move_toward(_share[which], goal, delta / (FADE_IN if goal > 0.0 else FADE_OUT))
		if _share[which] <= 0.0:
			if player.playing:
				player.stop()
			continue
		player.volume_db = LOUDNESS[which] + linear_to_db(_share[which] * maxf(Settings.strength(Settings.music), 0.001))
		if which == "calm":
			player.volume_db -= HUSHED * _terror()
		if which == "collapse":
			player.volume_db -= HUSHED_COLLAPSE * _terror()
			_keep_step(player)
		elif not player.playing:
			player.play()


## The collapse's music is as long as the collapse: it is where the time is, however late one came
## in, and stands still when the match does.
func _keep_step(player: AudioStreamPlayer) -> void:
	player.stream_paused = get_tree().paused
	if objects.collapse_left <= 0.0 or player.stream_paused:
		return # (over or called off: what is left of it rings out)
	var at := maxf(Rules.COLLAPSE_TIME - objects.collapse_left, 0.0)
	if not player.playing:
		player.play(at)
	elif absf(player.get_playback_position() + AudioServer.get_time_since_last_mix() - at) > OUT_OF_STEP:
		player.seek(at)
