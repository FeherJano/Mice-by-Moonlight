extends Node
## Player settings (autoload "Settings"), saved to user://settings.cfg.
##
## Scaling: the project uses the "canvas_items" stretch mode with "expand" aspect,
## so the whole game (UI and world) scales with the window from the 1280x720 base
## size and fills any screen, including fullscreen. ui_scale is an extra multiplier
## on top of that. F11 toggles fullscreen anywhere.

enum DisplayMode { WINDOWED, MAXIMIZED, FULLSCREEN }

const DISPLAY_MODE_NAMES: Array[String] = ["Windowed", "Maximized", "Fullscreen"]
const WINDOW_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const UI_SCALES: Array[float] = [0.75, 1.0, 1.25, 1.5]
const OLD_NAME := "Infection Tag"
var file_path := "user://settings.cfg" ## (Tests use another one.)
## Skill check minigame: one of SkillCheckUI.Kind, or MIXED for a random one each time.
const SKILL_CHECK_NAMES: Array[String] = ["Ring", "Arrows", "Slider", "Mixed"]
const SKILL_CHECK_MIXED := 3
## How loud the little sounds of the map are (Ambience).
const WORLD_SOUND_NAMES: Array[String] = ["Off", "Quiet", "Normal"]
const WORLD_SOUND_VOLUMES: Array[float] = [0.0, 0.4, 1.0]
## How loud the music is (MatchMusic).
const MUSIC_NAMES: Array[String] = ["Off", "Quiet", "Normal"]
const MUSIC_VOLUMES: Array[float] = [0.0, 0.4, 1.0]

var display_mode := DisplayMode.WINDOWED
var window_size_index := 0
var ui_scale_index := 1
var player_name := ""
var looks := Skins.plain() ## The furs last chosen in the lobby.
var loadout := Perks.plain() ## What was last chosen to bring into a match.
var skill_check := 0 ## Index into SKILL_CHECK_NAMES; the ring by default.
var world_sounds := 2 ## Index into WORLD_SOUND_NAMES.
var music := 2 ## Index into MUSIC_NAMES.
var interaction_hints := true ## The keys shown on what one can use (InteractionHints).


func _ready() -> void:
	_bring_old_files()
	load_settings()
	if not player_name.is_empty():
		Network.local_name = player_name
	apply_display.call_deferred()


## The game was called Infection Tag once, and the folder of user:// goes by the name: whoever
## played it keeps the settings and the maps made in the editor (copied, the old ones stay).
func _bring_old_files() -> void:
	var old := OS.get_user_data_dir().get_base_dir().path_join(OLD_NAME)
	if FileAccess.file_exists(file_path) or not FileAccess.file_exists(old.path_join("settings.cfg")):
		return
	DirAccess.copy_absolute(old.path_join("settings.cfg"), file_path)
	DirAccess.make_dir_recursive_absolute("user://maps")
	for file in DirAccess.get_files_at(old.path_join("maps")):
		if not FileAccess.file_exists("user://maps/" + file):
			DirAccess.copy_absolute(old.path_join("maps").path_join(file), "user://maps/" + file)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		display_mode = DisplayMode.WINDOWED if display_mode == DisplayMode.FULLSCREEN else DisplayMode.FULLSCREEN
		apply_display()
		save_settings()
		get_viewport().set_input_as_handled()


## True when the window can't be resized from code: headless runs, and the
## editor's embedded Game view (there, use the editor's own window controls).
func can_change_window() -> bool:
	return DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor()


func apply_display() -> void:
	var window := get_window()
	window.content_scale_factor = UI_SCALES[ui_scale_index]
	if not can_change_window():
		return
	match display_mode:
		DisplayMode.FULLSCREEN:
			window.mode = Window.MODE_FULLSCREEN
		DisplayMode.MAXIMIZED:
			window.mode = Window.MODE_MAXIMIZED
		_:
			window.mode = Window.MODE_WINDOWED
			var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
			var size := WINDOW_SIZES[window_size_index].min(screen.size)
			window.size = size
			window.position = screen.position + (screen.size - size) / 2


## The skill check minigame to play now (a random one if set to mixed).
func skill_check_kind() -> int:
	return randi_range(0, SKILL_CHECK_MIXED - 1) if skill_check == SKILL_CHECK_MIXED else skill_check


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(file_path) != OK:
		return
	display_mode = clampi(config.get_value("display", "mode", display_mode), 0, DisplayMode.size() - 1) as DisplayMode
	window_size_index = clampi(config.get_value("display", "window_size", window_size_index), 0, WINDOW_SIZES.size() - 1)
	ui_scale_index = clampi(config.get_value("display", "ui_scale", ui_scale_index), 0, UI_SCALES.size() - 1)
	player_name = config.get_value("player", "name", player_name)
	looks = Skins.checked({Rules.Role.MOUSE: config.get_value("player", "mouse_look", 0), Rules.Role.CAT: config.get_value("player", "cat_look", 0)})
	loadout = Perks.checked(config.get_value("player", "loadout", {}))
	KeyBinds.load_from(config)
	skill_check = clampi(config.get_value("game", "skill_check", skill_check), 0, SKILL_CHECK_NAMES.size() - 1)
	interaction_hints = config.get_value("game", "interaction_hints", interaction_hints)
	music = clampi(config.get_value("sound", "music", music), 0, MUSIC_NAMES.size() - 1)
	world_sounds = clampi(config.get_value("sound", "world", world_sounds), 0, WORLD_SOUND_NAMES.size() - 1)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "mode", display_mode)
	config.set_value("display", "window_size", window_size_index)
	config.set_value("display", "ui_scale", ui_scale_index)
	config.set_value("player", "name", player_name)
	config.set_value("player", "mouse_look", looks[Rules.Role.MOUSE])
	config.set_value("player", "cat_look", looks[Rules.Role.CAT])
	config.set_value("player", "loadout", loadout)
	KeyBinds.save_to(config)
	config.set_value("game", "skill_check", skill_check)
	config.set_value("game", "interaction_hints", interaction_hints)
	config.set_value("sound", "world", world_sounds)
	config.set_value("sound", "music", music)
	config.save(file_path)
