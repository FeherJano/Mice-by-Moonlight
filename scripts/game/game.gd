extends Node2D
## The match scene. Every peer builds the map from Network.match_seed and finds
## its objects (MatchObjects: pallets, generators, hooks, gates); the server
## spawns the characters (replicated by PlayerSpawner), tracks
## chases (a mouse the cat sees is in a chase), and runs MatchRules, which decides
## when the match is over.
##
## In a dev test run (Network.test_mode) a cat and a mouse spawn near each other,
## Q switches which one the keyboard controls (and whose eyes the fog uses), there
## is no win condition, and
## R makes a new map, Tab toggles a whole-map overview, F toggles the fog of war,
## the middle mouse button teleports, F1 opens the dev menu (DevPanel, top right:
## characters, objects, switches), Esc goes back to the menu. The switches are
## DevSettings: they stay as they are across character switches and new maps.
## A sandbox match with cheats has some of that for everyone (Cheats, CheatPanel).

const PLAYER_SCENE := preload("res://scenes/player.tscn")

var _grid: PackedByteArray
var _spawned := false
var _game_over := false
var _started := false
var _dev_panel: DevPanel
var _match_time := 0.0 # seconds since the match began on this peer
var _pause_menu: PauseMenu
var _hints := InteractionHints.new()
var _music := MatchMusic.new()
var _news := GeneratorNews.new()
var _spectator := Spectator.new()
var _ground_items := GroundItems.new()
var _toys := ToyMice.new()
var _lights := Flashlights.new()
var cheats := Cheats.new()
var infection: Infection ## Only in Infection Tag.

@onready var _world_map: WorldMap = $WorldMap
@onready var _characters: Node2D = $Players
@onready var _spawner: MultiplayerSpawner = $PlayerSpawner
@onready var _info_panel: Control = $HUD/InfoPanel
@onready var _info_label: Label = %InfoLabel
@onready var _hud: MatchHUD = %MatchHUD
@onready var _match_end: MatchEnd = %MatchEnd
var _spy_zoom := 1.0 # times the zoom while one looks through binoculars
var _ears: AudioListener2D
@onready var _overview_camera: Camera2D = $OverviewCamera
@onready var _fog: FogOfWar = $FogOfWar
@onready var _markers: WorldMarkers = $WorldMarkers
@onready var _objects: MatchObjects = $MatchObjects
@onready var _rules: MatchRules = $MatchRules
@onready var _skill_check: SkillCheckUI = %SkillCheck
@onready var _scratches: ScratchMarks = $ScratchMarks
@onready var _terror_radius: TerrorRadius = %TerrorRadius
@onready var _sounds: SoundBoard = $SoundBoard
@onready var _highlights: ObjectHighlights = $ObjectHighlights
@onready var _edges: EdgeIndicators = %EdgeIndicators


func _ready() -> void:
	_build_map()
	_connect_scene_nodes()
	_add_things_on_the_map()
	_add_to_hud()
	_connect_rules()
	_overview_camera.position = Vector2(MapGenerator.width, MapGenerator.height) * Rules.CELL_SIZE / 2.0
	_spawner.spawn_function = _spawn_character
	if Network.test_mode:
		_add_dev_tools()
	else:
		_pause_menu = PauseMenu.new()
		$HUD.add_child(_pause_menu)
		if Cheats.allowed():
			var panel := CheatPanel.new()
			panel.cheats = cheats
			_add_under(_pause_menu, panel, "CheatPanel")
	if Network.tutorial:
		_add_tutorial()
	if multiplayer.is_server():
		Network.all_peers_loaded.connect(_spawn_all, CONNECT_ONE_SHOT)
		Network.peer_left.connect(_on_peer_left)
		_rules.match_finished.connect(_on_match_finished)
		if infection:
			infection.finished.connect(_on_infection_finished)
		_rules.chase_finished.connect(func(caught: bool) -> void: _end_chase.rpc(caught, _match_time, _rules.stats.deeds()))
	Network.notify_scene_loaded()


## The map itself, and the live view of the ground from its upper floors.
func _build_map() -> void:
	if Network.test_mode and not Network.custom_map.is_empty():
		_grid = MapFile.build(Network.custom_map)
	else:
		_grid = MapGenerator.generate(Network.match_seed, MapGenerator.MapType.SUBURB, Network.match_layout, Network.match_options)
	var bare := MapGround.new()
	bare.name = "Ground"
	bare.visibility_layer = LevelWindow.BARE_LAYER
	bare.show_behind_parent = true # (roads and lawns are drawn over it, see _draw())
	add_child(bare)
	move_child(bare, 0)
	bare.setup()
	_world_map.build(_grid)
	_objects.setup(_world_map)
	NavGrid.of(_world_map) # (made here, not in the frame somebody first falls down a floor)
	SpriteBank.warm_up(Network.players.values().map(func(entry: Dictionary) -> Dictionary: return entry["looks"]))
	_fog.visibility_layer = LevelWindow.FOG_LAYER # the live view of the ground below leaves it out
	for level: Dictionary in MapGenerator.levels:
		if level["level"] == 1:
			var window := LevelWindow.new()
			window.characters = _characters
			window.fog = _fog
			add_child(window)
			move_child(window, _world_map.get_index()) # under the upper floor's walls
			window.setup(level, get_viewport().world_2d)


## What the nodes of game.tscn need to know of each other.
func _connect_scene_nodes() -> void:
	Settings.view_zoom_changed.connect(apply_view)
	get_viewport().size_changed.connect(apply_view)
	_fog.characters = _characters
	_fog.objects = _objects
	_markers.characters = _characters
	_markers.objects = _objects
	_markers.fog = _fog
	_scratches.characters = _characters
	_scratches.objects = _objects
	_terror_radius.characters = _characters
	_sounds.characters = _characters
	_sounds.objects = _objects
	_highlights.objects = _objects
	_highlights.fog = _fog
	_highlights.characters = _characters
	_edges.characters = _characters
	_edges.objects = _objects
	_edges.markers = _markers
	_hud.characters = _characters
	_hud.objects = _objects


## Everything drawn between the map and the fog that is not in game.tscn, from the
## bottom up: what comes later under the characters is drawn over what came before.
func _add_things_on_the_map() -> void:
	var lights := GeneratorLights.new()
	lights.objects = _objects
	lights.fog = _fog
	_add_under(_characters, lights, "GeneratorLights")
	var hatch_glow := HatchGlow.new()
	hatch_glow.objects = _objects
	_add_under(_characters, hatch_glow, "HatchGlow")
	var sway := HookSway.new()
	sway.objects = _objects
	sway.fog = _fog
	_add_under(_characters, sway, "HookSway")
	var stain := RedStain.new()
	stain.characters = _characters
	stain.world = _world_map
	stain.fog = _fog
	_add_under(_characters, stain, "RedStain")
	var motion := ObjectMotion.new()
	motion.objects = _objects
	motion.characters = _characters
	motion.fog = _fog
	motion.highlights = _highlights
	_add_under(_characters, motion, "ObjectMotion") # over the things as the map draws them
	_ground_items.characters = _characters
	_ground_items.objects = _objects
	_ground_items.world = _world_map
	_ground_items.fog = _fog
	_add_under(_characters, _ground_items, "GroundItems") # on the ground and on the chests
	_toys.characters = _characters
	_toys.world = _world_map
	_toys.scratches = _scratches
	_toys.fog = _fog
	_add_under(_characters, _toys, "ToyMice")
	_lights.characters = _characters
	_lights.world = _world_map
	_lights.fog = _fog
	_add_under(_characters, _lights, "Flashlights")
	var soft_sway := SoftSway.new()
	soft_sway.name = "SoftSway"
	soft_sway.characters = _characters
	soft_sway.world = _world_map
	add_child(soft_sway)
	var ambience := Ambience.new()
	ambience.characters = _characters
	ambience.world = _world_map
	ambience.fog = _fog
	_add_under(_scratches, ambience, "Ambience")
	ambience.add_layers(self, _characters)
	var life := MapLife.new()
	life.name = "MapLife"
	life.ambience = ambience
	life.world = _world_map
	life.objects = _objects
	life.fog = _fog
	add_child(life)
	move_child(life, _characters.get_index() + 1)
	life.add_layers(self)
	_music.name = "MatchMusic"
	_music.characters = _characters
	_music.objects = _objects
	add_child(_music)
	var auras := Auras.new()
	auras.name = "Auras"
	auras.characters = _characters
	auras.objects = _objects
	auras.news = _news
	auras.fog = _fog
	auras.z_index = _markers.z_index - 1 # over the fog
	add_child(auras)


func _add_to_hud() -> void:
	var dazzle := DazzleOverlay.new()
	dazzle.name = "DazzleOverlay"
	dazzle.characters = _characters
	$HUD.add_child(dazzle)
	$HUD.move_child(dazzle, _edges.get_index() + 1) # over the world and the arrows at its edge
	var countdown := StartCountdown.new()
	countdown.characters = _characters
	_add_under(_match_end, countdown, "StartCountdown")
	_news.characters = _characters
	_news.objects = _objects
	_news.name = "GeneratorNews"
	add_child(_news)
	_objects.generator_finished.connect(_news.report)
	_edges.news = _news
	_edges.hud = _hud
	_spectator.characters = _characters
	_add_under(_match_end, _spectator, "Spectator")
	_hints.characters = _characters
	_hints.set_anchors_preset(Control.PRESET_FULL_RECT)
	_add_under(_hud, _hints, "InteractionHints")


## The server's rules (MatchRules) and what they work with.
func _connect_rules() -> void:
	_rules.objects = _objects
	_rules.characters = _characters
	_rules.world = _world_map
	_rules.markers = _markers
	_rules.skill_checks = _skill_check
	_rules.hint_display = _hints
	_rules.ground_items = _ground_items
	_rules.toys = _toys
	_rules.lights = _lights
	if Network.is_infection():
		infection = Infection.new()
		infection.name = "Infection"
		infection.game = self
		infection.characters = _characters
		infection.rules = _rules
		infection.markers = _markers
		add_child(infection)
		_rules.infection = infection
		_hud.infection = infection
	cheats.name = "Cheats"
	cheats.game = self
	cheats.objects = _objects
	cheats.characters = _characters
	cheats.rules = _rules
	cheats.ground_items = _ground_items
	add_child(cheats)


## The dev test's own view, its menu, and the drawings of paths and hitboxes.
func _add_dev_tools() -> void:
	_fog.enabled = DevSettings.fog
	Engine.time_scale = DevSettings.time_scale
	_characters.child_entered_tree.connect(func(_node: Node) -> void: apply_view.call_deferred())
	_dev_panel = DevPanel.new()
	_dev_panel.game = self
	$HUD.add_child(_dev_panel)
	var overlay := AIOverlay.new()
	overlay.characters = _characters
	overlay.z_index = 13
	add_child(overlay)
	var hitboxes := HitboxOverlay.new()
	hitboxes.characters = _characters
	hitboxes.z_index = 14
	add_child(hitboxes)


func _add_tutorial() -> void:
	var tutorial := Tutorial.new()
	tutorial.name = "Tutorial"
	tutorial.game = self
	tutorial.objects = _objects
	tutorial.characters = _characters
	tutorial.rules = _rules
	tutorial.world = _world_map
	tutorial.ground_items = _ground_items
	add_child(tutorial)
	var panel := TutorialPanel.new()
	panel.tutorial = tutorial
	_add_under(_pause_menu, panel, "TutorialPanel")


## Adds `node` right below `above`, among the children of the same parent.
func _add_under(above: Node, node: Node, node_name: String) -> void:
	node.name = node_name
	var parent := above.get_parent()
	parent.add_child(node)
	parent.move_child(node, above.get_index())


## Roads and lawns over the bare ground (MapGround); indoor floors are drawn by WorldMap.
func _draw() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	draw_surfaces(self, Vector2.ZERO, Rect2(Vector2.ZERO, Vector2(MapGenerator.ground_size) * Rules.CELL_SIZE))


## Painted ground (roads with a dashed middle line, pavements, lawns) onto
## `target`, the part in `source` moved by `shift`.
static func draw_surfaces(target: CanvasItem, shift: Vector2, source: Rect2) -> void:
	var cell := float(Rules.CELL_SIZE)
	for surface: Dictionary in MapGenerator.surfaces:
		var rect := Rect2(Vector2(surface["rect"].position) * cell, Vector2(surface["rect"].size) * cell).intersection(source)
		if not rect.has_area():
			continue
		if surface["kind"] == "bend":
			_draw_bend(target, shift, rect, surface)
			continue
		var texture: Texture2D = {"road": SpriteBank.texture("ground/asphalt.png"), "sidewalk": SpriteBank.texture("ground/%s.png" % surface.get("picture", "paving")),
			"lawn": SpriteBank.texture("ground/grass.png")}.get(surface["kind"])
		var shown := Rect2(rect.position + shift, rect.size)
		if texture:
			target.draw_texture_rect_region(texture, shown, rect,
				MapGenerator.SURFACE_COLORS["lawn"] * 1.15 if surface["kind"] == "lawn" else Color.WHITE)
		else:
			target.draw_rect(shown, MapGenerator.SURFACE_COLORS[surface["kind"]])
		if surface["kind"] == "road":
			var along := Vector2(surface["axis"])
			var full := Rect2(Vector2(surface["rect"].position) * cell, Vector2(surface["rect"].size) * cell)
			var middle := full.get_center()
			var start := full.position if along.x != 0 else Vector2(middle.x, full.position.y)
			if along.x != 0:
				start.y = middle.y
			var length := full.size.x if along.x != 0 else full.size.y
			var dash: float = (surface.get("dash", 0.0) - 4.0) * cell
			while dash < length:
				if dash <= -cell * 2.0:
					dash += cell * 4.0
					continue
				var a := start + along * maxf(dash, 0.0)
				var b := start + along * minf(dash + cell * 2.0, length)
				if rect.grow(1.0).has_point(a):
					target.draw_line(a + shift, b + shift, Color(0.85, 0.8, 0.45, 0.8), 2.0)
				dash += cell * 4.0


## Where a street turns: a quarter ring of pavement, road and pavement, in rows of pixels, the
## dashes along its middle. `rect`: the part of it to draw.
static func _draw_bend(target: CanvasItem, shift: Vector2, rect: Rect2, surface: Dictionary) -> void:
	const ROW := 2.0
	var cell := float(Rules.CELL_SIZE)
	var middle := MapGenerator.bend_middle(surface) * cell
	var out := -Vector2(surface["axis"])
	var wide: float = surface["rect"].size.x * cell
	var kerb := NeighborhoodTheme.PAVEMENT * cell
	for ring: Array in [[SpriteBank.texture("ground/%s.png" % surface["picture"]), 0.0, wide], [SpriteBank.texture("ground/asphalt.png"), kerb, wide - kerb]]:
		for k in int(wide / ROW):
			var y := (k + 0.5) * ROW
			if y >= ring[2]:
				break
			var from := roundf(sqrt(maxf(ring[1] * ring[1] - y * y, 0.0)) / ROW) * ROW
			var to := roundf(sqrt(ring[2] * ring[2] - y * y) / ROW) * ROW
			var a := middle + out * Vector2(from, k * ROW)
			var b := middle + out * Vector2(to, (k + 1) * ROW)
			var row := Rect2(a.min(b), (b - a).abs()).intersection(rect)
			if row.has_area():
				target.draw_texture_rect_region(ring[0], Rect2(row.position + shift, row.size), row)
	# Three dashes; the straight roads go on with a gap (NeighborhoodTheme._lay_road()).
	var radius := wide / 2.0
	var part := (PI / 2.0 - 2.0 * cell / radius) / 5.0
	for k: int in [0, 2, 4]:
		var line := PackedVector2Array()
		for step in 5:
			var angle := cell / radius + part * (k + step / 4.0)
			line.append(middle + out * Vector2.from_angle(angle) * radius + shift)
		if rect.grow(1.0).has_point(line[2] - shift):
			target.draw_polyline(line, Color(0.85, 0.8, 0.45, 0.8), 2.0)


func _process(delta: float) -> void:
	var me := _my_character()
	_started = _started or me != null # the match has begun on this peer
	if _started and not _game_over and has_begun():
		_match_time += delta
	_hud.match_time = _match_time
	var watched := _characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter
	if watched and not _in_overview():
		_fit_view(watched) # (the window may change, and a mouse become a cat)
	_hud.top = _info_panel.get_rect().end.y + 8.0 if Network.test_mode else 12.0
	if not me:
		_info_label.text = "Waiting for players..."
	else:
		var status := "%s  |  %s  |  %s%s" % [Rules.role_name(me.role), Rules.health_name(me.health),
			Rules.Posture.keys()[me.posture].to_lower(), "  |  CHASE" if me.in_chase else ""]
		var level: Dictionary = MapGenerator.level_at(Vector2i((me.position / Rules.CELL_SIZE).floor()))
		if level["level"] != 0:
			status += "  |  " + level["name"]
		if me.action_name != "":
			status += "  |  %s %d%%" % [me.action_name, roundi(me.action_progress * 100.0)]
		if me.item != Rules.Item.NONE:
			status += "  |  %s %d%%" % [Rules.item_label(me.item, me.item_quality), Rules.percent(me.item_charge)]
		if me.bloodlust > 0:
			status += "  |  bloodlust %d" % me.bloodlust
		if me.health == Rules.Health.DYING:
			status += "  |  bleeding out %ds" % ceili(me.bleed_left)
		if me.hook_count > 0:
			status += "  |  hooked %d/%d" % [me.hook_count, Rules.HOOKS_TO_SACRIFICE]
		var goals := "Chase: %s" % ("catch the mouse as fast as you can" if me.role == Rules.Role.CAT else "stay on your feet as long as you can") \
			if Network.is_chase() else "Infection Tag: %s left, %d mice" % [MatchHUD.clock(infection.time_left), infection.free_mice().size()] \
			if infection else "Generators %d/%d%s%s%s" % [_objects.done_generators(), _objects.required_generators,
			"  |  exit gates powered" if _objects.powered else "",
			"  |  hatch open" if _objects.hatch_state == MatchObjects.HatchState.OPEN else "",
			"  |  collapse %ds" % ceili(_objects.collapse_left) if _objects.collapse_left >= 0.0 else ""]
		if Network.test_mode:
			# Wrapped, so it stays clear of the dev menu in the top right corner.
			_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_info_label.custom_minimum_size.x = maxf(get_viewport_rect().size.x - _dev_panel.size.x - 70.0, 300.0)
			_info_label.text = "DEV TEST: %s  |  %s\nMap: %s   Q: next character   R: new map   Tab: overview   F: fog %s   Middle mouse: teleport   F1: dev menu   Esc: menu" \
				% [status, goals, MapGenerator.layout_name, "on" if _fog.enabled else "off"]
		else:
			_info_panel.hide() # (the state is on the HUD, the keys on what they are for: InteractionHints)


## True once there is something to see (LoadingScreen): this peer's character is there.
func is_loaded() -> bool:
	return _my_character() != null


## True once the countdown is over (for the first who may move).
func has_begun() -> bool:
	return _characters.get_children().any(func(c: PlayerCharacter) -> bool: return c.start_wait <= 0.0)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or not _spawned or _game_over:
		return
	_update_chases(delta)
	_update_terror()
	_send_positions()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not _in_overview():
		var watched := _characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter
		if watched and watched.is_looking_far(): # (only for the binoculars, and as far out as shows all of the strip)
			_spy_zoom *= 1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12
			get_viewport().set_input_as_handled()
			return
		Settings.view_zoom += Settings.ZOOM_STEP * (1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		Settings.save_settings()
		get_viewport().set_input_as_handled()
		return
	if not Network.test_mode:
		if event.is_action_pressed("ui_cancel") and not _game_over:
			_pause_menu.open()
			get_viewport().set_input_as_handled()
		elif Cheats.allowed():
			_use_view_keys(event)
		return
	if event.is_action_pressed("ui_cancel"):
		Network.leave()
	elif event.is_action_pressed("dev_new_map"):
		Network.restart_test_match()
	elif event.is_action_pressed("dev_switch_character"):
		_switch_character()
	else:
		_use_view_keys(event)
		return
	get_viewport().set_input_as_handled()


## The keys of the dev test that the cheats have, too.
func _use_view_keys(event: InputEvent) -> void:
	if event.is_action_pressed("dev_overview"):
		set_overview(not _in_overview())
	elif event.is_action_pressed("dev_toggle_fog"):
		set_fog(not _fog.enabled)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		cheats.ask("teleport", 0, get_global_mouse_position())
	else:
		return
	get_viewport().set_input_as_handled()


func _in_overview() -> bool:
	return DevSettings.overview if Network.test_mode else Cheats.overview


func _my_character() -> PlayerCharacter:
	return _characters.get_node_or_null(str(Network.local_character_id())) as PlayerCharacter


## Dev test: control the next character (Q) and look through its camera.
func _switch_character() -> void:
	Network.switch_test_character(dev_characters().map(func(c: PlayerCharacter) -> int: return c.peer_id))
	apply_view()


# --- Dev test ---------------------------------------------------------------------
# Called by the keys above and the dev menu (DevPanel). A dev test is offline, so
# this peer is the server and may change anything directly.

## Puts the camera where DevSettings says: the whole map, or the controlled
## character's camera (at the dev zoom). Only one camera is ever enabled, so Godot
## never falls back to another one on its own.
func apply_view() -> void:
	var me := _characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter
	if _in_overview() or me == null:
		var map_size := Vector2(MapGenerator.width + 2, MapGenerator.height + 2) * Rules.CELL_SIZE
		var view_size := get_viewport().get_visible_rect().size
		var fit := minf(view_size.x / map_size.x, view_size.y / map_size.y)
		_overview_camera.zoom = Vector2(fit, fit)
		_overview_camera.enabled = true
		_overview_camera.make_current()
	for node in _characters.get_children():
		var camera: Camera2D = node.get_node("Camera2D")
		var mine: bool = node == me and not _in_overview()
		camera.enabled = mine
		if mine:
			_fit_view(node)
			camera.make_current()
			camera.reset_smoothing()
	if not _in_overview() and me:
		_overview_camera.enabled = false


## Zooms the camera of `character` so that all it may see fits on the screen, whatever the window's
## shape, not nearer than 2; times the player's own zoom (Settings.view_zoom), but in a dev test with
## a zoom of its own. Names stay readable.
## Binoculars do not change the zoom (the wheel does, for them alone): the camera goes out along
## the strip one sees through them, the farther the cursor is from the middle of the screen.
func _fit_view(character: PlayerCharacter) -> void:
	var view := get_viewport().get_visible_rect().size
	var zoom := minf(minf(view.x, view.y) / (2.0 * Rules.view_range(character.role) * Rules.CELL_SIZE), 2.0) * Settings.view_zoom
	if Network.test_mode and DevSettings.zoom > 0.0:
		zoom = DevSettings.zoom
	var camera := character.get_node("Camera2D") as Camera2D
	var spying := character.looking_far()
	var half := minf(view.x, view.y) / 2.0
	var reach := character.view_range() * Rules.CELL_SIZE
	if spying > 0.0:
		_spy_zoom = clampf(_spy_zoom, minf(half / reach / zoom, 1.0), 1.5)
		zoom *= lerpf(1.0, _spy_zoom, spying)
	camera.zoom = Vector2.ONE * zoom
	# With the cursor at the edge the far end of the strip is there, too.
	var cursor := (get_viewport().get_mouse_position() - view / 2.0) / half
	if character.peer_id != Network.local_character_id():
		cursor = character.look_way() * 0.6 # (watching another)
	camera.position = cursor.limit_length(1.0) * maxf(reach - half / zoom, 0.0) * spying
	_hear_from(character, spying > 0.0)
	var name_size := Vector2.ONE * clampf(2.0 / zoom, 1.0, 1.7)
	for node in _characters.get_children():
		var label: Label = node.get_node("NameLabel")
		if label.scale != name_size:
			label.pivot_offset = Vector2(label.size.x / 2.0, label.size.y)
			label.scale = name_size


## With the camera away from it one still hears what the character hears.
func _hear_from(character: PlayerCharacter, on: bool) -> void:
	if on and _ears == null:
		_ears = AudioListener2D.new()
		character.add_child(_ears)
		_ears.make_current()
	elif not on and is_instance_valid(_ears):
		_ears.queue_free()
		_ears = null


func set_overview(on: bool) -> void:
	if Network.test_mode:
		DevSettings.overview = on
	else:
		Cheats.overview = on
	apply_view()


func set_fog(on: bool) -> void:
	if Network.test_mode:
		DevSettings.fog = on
	else:
		Cheats.fog = on
		cheats.ask("fog", 0, on)
	_fog.enabled = on


func set_zoom(zoom: float) -> void:
	DevSettings.zoom = zoom
	apply_view()


func set_time_scale(scale: float) -> void:
	DevSettings.time_scale = scale
	Engine.time_scale = scale


## The characters, by id.
func dev_characters() -> Array[PlayerCharacter]:
	var all: Array[PlayerCharacter] = []
	for node in _characters.get_children():
		if not node.is_queued_for_deletion():
			all.append(node as PlayerCharacter)
	all.sort_custom(func(a: PlayerCharacter, b: PlayerCharacter) -> bool: return a.peer_id < b.peer_id)
	return all


func dev_character(id: int) -> PlayerCharacter:
	var node := _characters.get_node_or_null(str(id))
	return node as PlayerCharacter if node and not node.is_queued_for_deletion() else null


func control(id: int) -> void:
	if dev_character(id):
		Network.controlled_id = id
		apply_view()


## Adds a character next to the controlled one; it moves by itself (bot) until
## the keyboard takes it over.
func add_character(role: Rules.Role) -> void:
	var id := 3
	for c in dev_characters():
		id = maxi(id, c.peer_id + 1)
	var me := _my_character()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cell := MapGenerator.pick_spawn_cells(_grid, 1, rng, 0.0)[0]
	if me:
		cell = _cell_near(Vector2i((me.position / Rules.CELL_SIZE).floor()), rng)
	Network.roles[id] = role
	var character: PlayerCharacter = _spawner.spawn({
		"peer_id": id,
		"role": role,
		"name": "%s %d" % ["Cat" if role == Rules.Role.CAT else "Mouse", id],
		"cell": cell,
	})
	(character.get_node("Input") as PlayerInput).bot = true
	_rules.update_required_generators()


func remove_character(id: int) -> void:
	var c := dev_character(id)
	if c == null or dev_characters().size() <= 1:
		return
	c.dev_reset(Rules.Health.HEALTHY)
	for other in dev_characters():
		if other.carrying == c:
			other.release_carried()
	_rules.forget(id)
	Network.roles.erase(id)
	_characters.remove_child(c)
	c.queue_free()
	if Network.controlled_id == id:
		Network.controlled_id = dev_characters()[0].peer_id
	_rules.update_required_generators()
	apply_view()


func set_bot(id: int, on: bool) -> void:
	var c := dev_character(id)
	if c:
		(c.get_node("Input") as PlayerInput).bot = on


func set_health(id: int, health: Rules.Health) -> void:
	var c := dev_character(id)
	if c:
		c.dev_reset(health)


func set_item(id: int, item: Rules.Item, quality := Rules.Quality.COMMON) -> void:
	var c := dev_character(id)
	if c:
		c.item = item
		c.item_quality = quality
		c.item_charge = 1.0 if item != Rules.Item.NONE else 0.0


func reset_character(id: int) -> void:
	var c := dev_character(id)
	if c:
		c.dev_reset(Rules.Health.HEALTHY, true)


## Brings every other character next to the controlled one.
func bring_all_here() -> void:
	var me := _my_character()
	if me == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var from := Vector2i((me.position / Rules.CELL_SIZE).floor())
	for c in dev_characters():
		if c != me and c.carried_by == null and c.hook_index < 0 and c.locker_index < 0:
			c.position = (Vector2(_cell_near(from, rng)) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE


## Puts objects back as at the start: "pallets", "generators", "gates", "hooks",
## "lockers", "chests", "hatch", "tracks", or "all" (characters too).
func reset_objects(what: String) -> void:
	var kinds: Array = ["pallets", "generators", "gates", "hooks", "lockers", "chests", "hatch", "tracks"] \
		if what == "all" else [what]
	for kind: String in kinds:
		match kind:
			"hooks":
				for c in dev_characters():
					if c.hook_index >= 0:
						c.dev_reset(Rules.Health.INJURED)
				_objects.dev_reset("hooks")
			"lockers":
				for c in dev_characters():
					if c.locker_index >= 0:
						c.leave_locker()
			"tracks":
				_scratches.clear()
				_toys.clear()
				_markers.clear()
			"chests":
				_objects.dev_reset(kind)
				_ground_items.clear()
				_show_items()
			_:
				_objects.dev_reset(kind)
	if what == "all":
		for c in dev_characters():
			c.dev_reset(Rules.Health.HEALTHY, true)


func finish_generator() -> void:
	_objects.dev_finish_generator()


func power_gates() -> void:
	_objects.power_gates()


func open_hatch() -> void:
	if _objects.hatch_cell.x >= 0:
		_objects.set_hatch(MatchObjects.HatchState.OPEN)


## The end screens as if the match ended now; the dev test goes on behind them.
func show_match_end() -> void:
	var mice := dev_characters().filter(func(c: PlayerCharacter) -> bool: return c.role == Rules.Role.MOUSE)
	var escaped := mice.filter(func(c: PlayerCharacter) -> bool: return c.health == Rules.Health.ESCAPED).size()
	_on_match_finished(escaped, mice.size() - escaped, false)
	_game_over = false


func start_collapse() -> void:
	_objects.set_collapse(Rules.COLLAPSE_TIME)


## A new map: `layout` is a MapLayouts.LAYOUTS index, -1 for a random one,
## MapLayouts.TEST for the Test map.
func new_map(layout: int) -> void:
	Network.test_layout = layout
	Network.custom_map = {}
	Network.restart_test_match()


## The map in play, all its levels, into the map editor.
func open_in_editor() -> void:
	Network.custom_map = MapFile.capture(_grid)
	Network.open_editor()


# --- Server -------------------------------------------------------------------

## On the Test map every item of every quality lies in a corner, side by side.
func _show_items() -> void:
	if Network.test_mode and Network.custom_map.is_empty() and Network.test_layout == MapLayouts.TEST:
		_ground_items.lay_out_all()


func _spawn_all() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ids: Array = Network.roles.keys()
	ids.sort()
	var cells := {} # id -> cell
	if Network.test_mode or Network.is_chase():
		var spots := MapGenerator.pick_spawn_cells(_grid, ids.size(), rng, Rules.MIN_SPAWN_DISTANCE)
		if Network.test_mode and spots.size() == 2:
			spots[1] = _cell_near(spots[0], rng) # dev test: keep the cat and the mouse close
		for i in ids.size():
			cells[ids[i]] = spots[i]
	else:
		var cats := ids.filter(func(id: int) -> bool: return Network.roles[id] == Rules.Role.CAT)
		var mice := ids.filter(func(id: int) -> bool: return Network.roles[id] == Rules.Role.MOUSE)
		mice.shuffle() # (who begins with whom)
		var spots := StartSpots.pick(_grid, cats.size(), mice.size(), rng)
		for i in cats.size():
			cells[cats[i]] = spots["cats"][i]
		for i in mice.size():
			cells[mice[i]] = spots["mice"][i]
		Network.log_line("mice in groups of %s, %.0f cells or more from the cat" % [spots["groups"], spots["radius"]])
	for i in ids.size():
		var id: int = ids[i]
		_spawner.spawn(_loadout_of(id).merged({
			"peer_id": id,
			"role": Network.roles[id],
			"name": Network.players[id]["name"] if Network.players.has(id) else "Player",
			"cell": cells[id],
			"wait": start_wait_for(Network.roles[id]),
			"bot": Network.is_bot(id) and not Network.test_mode,
			"looks": Network.players[id]["looks"] if Network.players.has(id) else Skins.plain(),
		}))
	_spawned = true
	_show_items()
	_rules.start()
	Network.log_line("spawned %d characters at cells %s" % [ids.size(), cells.values()])


## What it brings into a match: {perk, item}, or nothing where there are no loadouts.
func _loadout_of(id: int) -> Dictionary:
	if not Network.has_loadouts() or not Network.players.has(id):
		return {}
	var role: int = Network.roles[id]
	var entry: Dictionary = Network.players[id]
	if role == Rules.Role.CAT:
		return {"perk": entry["loadout"]["cat"]}
	return {"perk": entry["loadout"]["mouse"], "item": entry["loadout"]["item"]}


## How long a character waits at the start. A dev test only counts down on the chase maps,
## the tutorial never.
static func start_wait_for(role: Rules.Role) -> float:
	if Network.is_chase():
		return Rules.START_COUNTDOWN + (Rules.CHASE_HEAD_START if role == Rules.Role.CAT else 0.0)
	if Network.is_infection():
		return Rules.START_COUNTDOWN + (Rules.INFECTION_HEAD_START if role == Rules.Role.CAT else 0.0)
	return 0.0 if Network.test_mode or Network.tutorial else Rules.START_COUNTDOWN


## An open cell 8 to 14 cells from `cell` (or `cell` itself if there is none).
func _cell_near(cell: Vector2i, rng: RandomNumberGenerator) -> Vector2i:
	for attempt in 200:
		var other := cell + Vector2i(Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8.0, 14.0))
		if MapGenerator.is_inside(other) and MapGenerator._is_open_area(_grid, other):
			return other
	return cell


## Runs on every peer for every spawned character, with the data from _spawn_all.
func _spawn_character(data: Dictionary) -> Node:
	var character: PlayerCharacter = PLAYER_SCENE.instantiate()
	character.name = str(data["peer_id"])
	character.role = data["role"]
	character.display_name = data["name"]
	character.start_wait = data.get("wait", 0.0)
	character.is_bot = data.get("bot", false)
	character.looks = data.get("looks", Skins.plain())
	character.perk = data.get("perk", Perks.Perk.NONE)
	character.item = data.get("item", Rules.Item.NONE)
	character.item_quality = data.get("quality", Rules.Quality.COMMON)
	character.item_charge = 0.0 if character.item == Rules.Item.NONE else 1.0
	character.position = (Vector2(data["cell"]) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	if multiplayer.is_server():
		character.loud_noise.connect(_markers.report_loud_noise)
		_rules.attach(character)
	return character


## Server: how strongly each mouse feels the terror radius (sent as a number).
func _update_terror() -> void:
	for node in _characters.get_children():
		var mouse := node as PlayerCharacter
		if mouse.role == Rules.Role.MOUSE:
			mouse.terror = TerrorRadius.intensity_for(mouse, _characters)


var _seen_until := {} # "peer id" -> time until which `id` is still sent to `peer`


## Server: every physics frame, each remote peer gets the positions of the
## characters its own character sees (Sight), its own, and (for mice) hooked mice,
## whose aura mice see in Dead by Daylight, and a cat whose red stain it sees. A dead or escaped
## player sees everyone.
func _send_positions() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for peer in multiplayer.get_peers():
		var me := _characters.get_node_or_null(str(peer)) as PlayerCharacter
		var ids := PackedInt32Array()
		var positions := PackedVector2Array()
		var facings := PackedVector2Array()
		var seq := 0
		for node in _characters.get_children():
			var other := node as PlayerCharacter
			var key := "%d %d" % [peer, other.peer_id]
			var shown := me == null or other == me or not me.is_in_play() or cheats.sees_all(peer) \
				or Auras.shows(me, other) \
				or Sight.can_see(me, other, _world_map) \
				or (me.role == Rules.Role.MOUSE and RedStain.visible_to(me, other, _world_map))
			if shown:
				_seen_until[key] = now + Rules.NET_SIGHT_GRACE
			elif _seen_until.get(key, 0.0) < now:
				continue
			ids.append(other.peer_id)
			positions.append(other.position)
			facings.append(other.facing)
			if other == me:
				seq = other.processed_seq
		_net_positions.rpc_id(peer, ids, positions, facings, seq)


## Client: positions of the characters this peer may see; `seq` is the last input
## frame of its own character the server used.
@rpc("authority", "call_remote", "unreliable_ordered")
func _net_positions(ids: PackedInt32Array, positions: PackedVector2Array, facings: PackedVector2Array, seq: int) -> void:
	for i in ids.size():
		var character := _characters.get_node_or_null(str(ids[i])) as PlayerCharacter
		if character:
			character.apply_net_state(positions[i], facings[i], seq)


## A mouse is in a chase while a cat sees it (plus Rules.CHASE_BUFFER seconds);
## a cat that sees a mouse builds bloodlust.
func _update_chases(delta: float) -> void:
	var cats: Array[PlayerCharacter] = []
	var mice: Array[PlayerCharacter] = []
	for node in _characters.get_children():
		var character := node as PlayerCharacter
		if character.role == Rules.Role.CAT:
			cats.append(character)
		elif character.can_be_hit():
			mice.append(character)
	if cats.is_empty() and Network.test_mode:
		for mouse in mice:
			mouse.refresh_chase()
	for cat in cats:
		if cat.start_wait > 0.0:
			continue
		var seeing := false
		for mouse in mice:
			if Sight.can_see(cat, mouse, _world_map):
				mouse.refresh_chase()
				seeing = true
		cat.update_chase(seeing, delta)


## Server: MatchRules says the match is over. More mice out than dead: the mice
## win; more dead: the cat wins; as many: a draw. A cat that leaves loses.
func _on_match_finished(escaped: int, dead: int, cat_left: bool) -> void:
	if cat_left:
		_end_match.rpc(Rules.Role.MOUSE, "The cat left.", _match_time, _rules.final_scores())
		return
	var summary := "%d escaped, %d died." % [escaped, dead]
	var winner := Rules.Role.MOUSE if escaped > dead else Rules.Role.CAT if dead > escaped else -1
	_end_match.rpc(winner, summary, _match_time, _rules.final_scores())


func _on_infection_finished(winners: Array) -> void:
	_end_infection.rpc(not infection.free_mice().is_empty(), _match_time, _rules.stats.infection_results(infection, winners))


func _on_peer_left(peer_id: int) -> void:
	var character := _characters.get_node_or_null(str(peer_id))
	if character:
		character.queue_free()


# --- All peers ----------------------------------------------------------------

## The mouse of a chase went down after `seconds` (or someone left: not `caught`).
@rpc("authority", "call_local", "reliable")
func _end_chase(caught: bool, seconds: float, deeds: Dictionary) -> void:
	var me := Network.local_character_id()
	if caught and deeds.has(me) and PlayerStats.counts():
		PlayerStats.after_chase(Network.roles.get(me, Rules.Role.MOUSE), seconds, deeds[me])
	_game_over = true
	_music.over = true
	_spectator.over = true
	_close_pause_menu()
	_match_time = seconds
	if caught:
		var names := {}
		for character: PlayerCharacter in _characters.get_children():
			names[character.role] = (names[character.role] + ", " if names.has(character.role) else "") + character.display_name
		Network.chases.append({"mouse": names.get(Rules.Role.MOUSE, "?"), "cat": names.get(Rules.Role.CAT, "?"),
			"map": MapGenerator.layout_name, "seconds": seconds})
	Network.last_match = {"chase": true, "map": MapGenerator.layout_name, "seconds": seconds, "caught": caught}
	_match_end.open_chase(caught, seconds, Network.roles.get(Network.local_character_id(), Rules.Role.MOUSE))
	Network.log_line("chase over: %s after %.1f s" % ["caught" if caught else "someone left", seconds])


## Infection Tag is over; `held_out`: the winners were never caught. `table`: MatchStats.infection_results().
@rpc("authority", "call_local", "reliable")
func _end_infection(held_out: bool, seconds: float, table: Array) -> void:
	for row in _my_row(table):
		PlayerStats.after_infection(seconds, row)
	_game_over = true
	_music.over = true
	_spectator.over = true
	_close_pause_menu()
	_match_time = seconds
	Network.last_match = {"chase": false, "infection": true, "seconds": seconds, "table": table}
	_match_end.open_infection(held_out, seconds, table)
	Network.log_line("infection over after %.0f s, %s: %s" % [seconds, "time ran out" if held_out else "all caught",
		", ".join(table.filter(func(row: Dictionary) -> bool: return row["winner"]).map(func(row: Dictionary) -> String: return row["name"]))])


## The row of this player in a score table, if this match counts for its statistics; or nothing.
func _my_row(table: Array) -> Array:
	return table.filter(func(row: Dictionary) -> bool: return row["id"] == Network.local_character_id()) if PlayerStats.counts() else []


func _close_pause_menu() -> void:
	if _pause_menu:
		_pause_menu.close()


## `winner` is a Rules.Role, or -1 for a draw; `table` the scores (MatchStats).
@rpc("authority", "call_local", "reliable")
func _end_match(winner: int, summary: String, seconds: float, table: Array) -> void:
	for row in _my_row(table):
		PlayerStats.after_match(winner, seconds, row)
	_game_over = true
	_music.over = true
	_spectator.over = not Network.test_mode # (which goes on)
	_close_pause_menu()
	_match_time = seconds
	Network.last_match = {"chase": false, "seconds": seconds, "table": table}
	_match_end.open(winner, summary, seconds, table)
	Network.log_line("game over: %s %s" % ["draw," if winner == -1 else Rules.role_name(winner) + " wins,", summary])
