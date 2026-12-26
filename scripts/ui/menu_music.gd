class_name MenuMusic
extends Node
## The music outside a match: the menus, the lobby, the map editor, the loading screen, and
## the result once a match is over. In a match MatchMusic takes its place, so some music
## plays all the time. Our own piece (tools/make_music.py). Settings: Music.

const LOUDNESS := -13.0 ## dB
const FADE_IN := 1.5 ## Seconds.
const FADE_OUT := 2.5

var _player := AudioStreamPlayer.new()
var _share := 0.0 # how far it has come in, 0..1


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var stream: AudioStreamOggVorbis = load("res://assets/sounds/music_menu.ogg")
	stream.loop = true
	_player.stream = stream
	add_child(_player)


## True while no match has music of its own.
func wanted() -> bool:
	if Settings.MUSIC_VOLUMES[Settings.music] <= 0.0:
		return false
	var match_music := get_tree().get_first_node_in_group(MatchMusic.GROUP) as MatchMusic
	return match_music == null or match_music.wanted() == ""


func is_playing() -> bool:
	return _player.playing


func _process(delta: float) -> void:
	var goal := 1.0 if wanted() else 0.0
	# (A long frame, a map being built, is no reason to jump.)
	_share = move_toward(_share, goal, minf(delta, 0.1) / (FADE_IN if goal > 0.0 else FADE_OUT))
	if _share <= 0.0:
		if _player.playing:
			_player.stop()
		return
	_player.volume_db = LOUDNESS + linear_to_db(_share * maxf(Settings.MUSIC_VOLUMES[Settings.music], 0.001))
	if not _player.playing:
		_player.play()
