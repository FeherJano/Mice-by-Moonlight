class_name MatchHUD
extends Control
## What a player has to know during the match, over the game:
## - top middle: the match time, and during the endgame collapse a bar running out;
## - left: the mice with the state of each; the cat also sees how often each was
##   hooked, a mouse only its own hooks;
## - bottom left: the generators still to do, and for the cat the hooks so far;
## - bottom right: the perk (Perks), and for a mouse the item it has with the charge left;
## - bottom middle: how far along one's own long job is (repairing, healing ...), and
##   that of the one who heals this mouse; the short actions show it by themselves
##   (ActionMotion).
## Only synced state is shown, so it is the same on every peer.

const JOBS := {"repair": "Repairing", "heal": "Healing", "medkit": "Healing yourself", "unhook": "Unhooking", "open gate": "Opening the gate",
	"search chest": "Searching", "free itself": "Pulling free", "wiggle": "Wiggling",
	"recover": "Recovering", "recovered": "A friend has to help you up"}
const MARGIN := 16.0
const ROW := Vector2(200, 42)
const ICON := 36.0 ## The icons are 12 px art, 3 times as large.
const BACKING := Color(0.13, 0.09, 0.06, 0.72)
const MINE := Color(0.36, 0.25, 0.15, 0.85)
const PERK_NAME_TIME := 8.0 ## Seconds the name of the perk shows at the start.
const COLLAPSE_COLOR := Color(0.85, 0.2, 0.15)
const HOOK_DONE := Color(0.88, 0.25, 0.2)
const HOOK_LEFT := Color(1, 1, 1, 0.22)
const STATE_COLORS := {"healthy": Color(0.65, 0.9, 0.6), "injured": Color(1.0, 0.75, 0.35), "dying": Color(1.0, 0.45, 0.3),
	"carried": Color(1.0, 0.45, 0.3), "hooked": Color(0.95, 0.3, 0.3), "dead": Color(0.65, 0.62, 0.6), "escaped": Color(0.55, 0.85, 1.0)}

var characters: Node
var objects: MatchObjects
var infection: Infection ## Only in Infection Tag: the time left, the next squeak, who was caught.
## Seconds since the match began (game.gd counts them on every peer).
var match_time := 0.0
## The top of the time and the collapse bar (a dev test has its own panel there).
var top := 12.0

var _font: Font
var _bold: Font
static var _icons := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = get_theme_default_font()
	_bold = get_theme_font("font", "SectionLabel")


func _process(_delta: float) -> void:
	queue_redraw()


## "3:07"
static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## The state shown for a mouse: a key of STATE_COLORS (and of the icon_*.png files).
static func state_of(mouse: PlayerCharacter) -> String:
	if mouse.posture == Rules.Posture.CARRIED:
		return "carried"
	return Rules.health_name(mouse.health).to_lower()


## The mice in the order they are listed: one's own first, then by id.
func mice() -> Array[PlayerCharacter]:
	var list: Array[PlayerCharacter] = []
	for node in characters.get_children():
		var c := node as PlayerCharacter
		if c.role == Rules.Role.MOUSE and not c.is_queued_for_deletion():
			list.append(c)
	var me := Network.local_character_id()
	list.sort_custom(func(a: PlayerCharacter, b: PlayerCharacter) -> bool:
		return a.peer_id == me if (a.peer_id == me) != (b.peer_id == me) else a.peer_id < b.peer_id)
	return list


## What EdgeIndicators keeps clear of: the list of the mice with the counters under it, and the
## perk and the item in the other corner.
func taken() -> Array[Rect2]:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	if me == null:
		return []
	var count := mice().size()
	var high := MARGIN + 10.0 + (0.0 if Network.is_chase() else ROW.y) + count * (_row_height(count) + 4.0)
	var list: Array[Rect2] = [Rect2(0, size.y - high, MARGIN + ROW.x, high)]
	if me.role == Rules.Role.MOUSE and not Network.is_chase():
		var up := 72.0 + (26.0 + 48.0 if me.perk != Perks.Perk.NONE else 0.0)
		list.append(Rect2(size - Vector2(MARGIN + 72.0, MARGIN + up), Vector2(MARGIN + 72.0, MARGIN + up)))
	elif me.perk != Perks.Perk.NONE:
		list.append(Rect2(size - Vector2.ONE * (MARGIN + 48.0), Vector2.ONE * (MARGIN + 48.0)))
	return list


static func _row_height(count: int) -> float:
	return ROW.y if count <= 6 else 26.0 # (many: only the picture and the name)


func _draw() -> void:
	var me := characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null
	if me == null or objects == null:
		return
	_draw_time()
	var list := mice()
	var y := size.y - MARGIN - ROW.y
	if Network.is_chase(): # (only the time and the mouse matter)
		y += ROW.y
	elif infection:
		_draw_sides(list.size(), y)
	else:
		_draw_counters(me, list, y)
	var row := _row_height(list.size())
	y -= 10.0 + list.size() * (row + 4.0)
	for mouse in list:
		_draw_mouse(me, mouse, Vector2(MARGIN, y), row)
		y += row + 4.0
	if me.role == Rules.Role.MOUSE and not Network.is_chase():
		_draw_item(me)
	_draw_perk(me)
	var under_way := jobs_of(me, characters)
	for k in under_way.size():
		_draw_job(under_way[k][0], under_way[k][1], (k - (under_way.size() - 1) / 2.0) * 264.0)


## What `me` is busy with, and who heals it: [label, progress] each.
static func jobs_of(me: PlayerCharacter, all: Node) -> Array:
	var list := []
	if JOBS.has(me.action_name) and me.action_progress > 0.0:
		var patient := all.get_node_or_null(str(me.action_target)) as PlayerCharacter if me.action_name == "heal" else null
		list.append([JOBS[me.action_name] + (" " + patient.display_name if patient else ""), me.action_progress])
	for node in all.get_children():
		var other := node as PlayerCharacter
		if other != me and other.action_name == "heal" and other.action_target == me.peer_id and other.action_progress > 0.0:
			list.append(["%s is healing you" % other.display_name, other.action_progress])
			break # (two healers work on the same bar)
	return list


func _draw_job(label: String, progress: float, aside: float) -> void:
	var bar := Rect2(size.x / 2.0 - 120.0 + aside, size.y - MARGIN - 40.0, 240, 10)
	draw_rect(Rect2(bar.position - Vector2(8, 24), bar.size + Vector2(16, 32)), BACKING)
	draw_string(_bold, bar.position - Vector2(0, 7), label, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 14, UITheme.CREAM)
	draw_rect(bar, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y)), UITheme.GOLD)


func _draw_time() -> void:
	var middle := size.x / 2.0
	draw_rect(Rect2(middle - 48, top, 96, 28), BACKING)
	_icon("clock", Vector2(middle - 42, top + 2), 24.0)
	draw_string(_bold, Vector2(middle - 12, top + 21), clock(ceilf(infection.time_left) if infection else match_time), HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
		COLLAPSE_COLOR.lightened(0.35) if infection and infection.time_left < 30.0 and fmod(infection.time_left, 1.0) > 0.5 else UITheme.CREAM)
	if infection:
		_draw_infection()
	if objects.collapse_left < 0.0:
		return
	var share := clampf(objects.collapse_left / Rules.COLLAPSE_TIME, 0.0, 1.0)
	var wide := minf(size.x * 0.4, 520.0)
	var bar := Rect2(middle - wide / 2.0, top + 34, wide, 18)
	draw_rect(bar.grow(3), BACKING)
	# It runs out toward its middle, and flashes in the last quarter.
	var color := COLLAPSE_COLOR
	if share < 0.25 and fmod(objects.collapse_left, 0.6) < 0.3:
		color = color.lightened(0.35)
	draw_rect(Rect2(middle - wide * share / 2.0, bar.position.y, wide * share, bar.size.y), color)
	draw_string(_bold, Vector2(bar.position.x, bar.end.y - 4), "Collapse  %s" % clock(ceilf(objects.collapse_left)),
		HORIZONTAL_ALIGNMENT_CENTER, wide, 14, UITheme.CREAM)


## Under the time: when the mice squeak next, and who has just been caught.
func _draw_infection() -> void:
	var soon := infection.until_squeak < Infection.WARNING
	_banner("Squeak in %d" % ceili(infection.until_squeak), top + 34.0, 14, WorldMarkers.SQUEAK_COLOR if soon else UITheme.CREAM)
	if infection.news_left > 0.0:
		_banner(infection.news, top + 66.0, 20, Color(UITheme.GOLD, minf(infection.news_left, 1.0)))


func _banner(text: String, y: float, letters: int, color: Color) -> void:
	var wide := _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	draw_rect(Rect2(size.x / 2.0 - wide / 2.0 - 12.0, y, wide + 24.0, letters + 12.0), Color(BACKING, BACKING.a * color.a))
	draw_string(_bold, Vector2(size.x / 2.0 - wide / 2.0, y + letters + 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, color)


## How many mice there are still, and how many cats.
func _draw_sides(mice_left: int, y: float) -> void:
	draw_rect(Rect2(Vector2(MARGIN, y), ROW), BACKING)
	var cats := 0
	for c: PlayerCharacter in characters.get_children():
		if c.role == Rules.Role.CAT and not c.is_queued_for_deletion():
			cats += 1
	var text := "%d %s, %d %s" % [mice_left, "mouse" if mice_left == 1 else "mice", cats, "cat" if cats == 1 else "cats"]
	draw_string(_bold, Vector2(MARGIN + 12.0, y + 27.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UITheme.CREAM)


## "Hooked  0:12", and how long it has held out in overtime.
static func hook_state(mouse: PlayerCharacter) -> String:
	return "Hooked  " + clock(ceilf(mouse.hook_left)) if mouse.hook_left > 0.0 else "Overtime  +" + clock(floorf(-mouse.hook_left))


## A mouse the cat is after has a frightened face, and trembles.
static func is_fleeing(mouse: PlayerCharacter) -> bool:
	return mouse.in_chase and state_of(mouse) in ["healthy", "injured"]


func _draw_mouse(me: PlayerCharacter, mouse: PlayerCharacter, at: Vector2, height := ROW.y) -> void:
	draw_rect(Rect2(at, Vector2(ROW.x, height)), MINE if mouse == me else BACKING)
	var state := state_of(mouse)
	var fleeing := is_fleeing(mouse)
	var picture := ("fleeing" if state == "healthy" else "fleeing_hurt") if fleeing else state
	var now := Time.get_ticks_msec() / 1000.0
	var tremble := Vector2(roundf(sin(now * 41.0) * 1.6), roundf(sin(now * 29.0) * 1.2)) if fleeing else Vector2.ZERO
	var hooked := mouse.health == Rules.Health.HOOKED and infection == null
	if hooked: # how long this stage of the hook lasts yet
		draw_rect(Rect2(at + Vector2(0, height - 4), Vector2(ROW.x, 4)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(at + Vector2(0, height - 4), Vector2(ROW.x * (1.0 - mouse.hook_share() if mouse.hook_left > 0.0 else 1.0), 4)), mouse.hook_color())
	if height < ROW.y:
		_icon(picture, at + Vector2(4, 1) + tremble, 24.0)
		draw_string(_bold, at + Vector2(36, 18), mouse.display_name, HORIZONTAL_ALIGNMENT_LEFT, ROW.x - 42, 14, STATE_COLORS[state])
		return
	_icon(picture, at + Vector2(4, 3) + tremble, ICON)
	draw_string(_bold, at + Vector2(48, 18), mouse.display_name, HORIZONTAL_ALIGNMENT_LEFT, ROW.x - 54, 14, UITheme.CREAM)
	draw_string(_font, at + Vector2(48, 34), hook_state(mouse) if hooked else "Chased!" if fleeing else state.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, STATE_COLORS[state])
	if not Network.is_chase() and infection == null:
		for k in Rules.HOOKS_TO_SACRIFICE:
			draw_rect(Rect2(at + Vector2(ROW.x - 50 + k * 15, 23), Vector2(11, 9)), HOOK_DONE if k < mouse.hook_count else HOOK_LEFT)


func _draw_counters(me: PlayerCharacter, list: Array[PlayerCharacter], y: float) -> void:
	var at := Vector2(MARGIN, y)
	var left := maxi(objects.required_generators - objects.done_generators(), 0)
	var cat := me.role == Rules.Role.CAT
	draw_rect(Rect2(at, Vector2(ROW.x if cat or objects.powered else 96.0, ROW.y)), BACKING)
	_icon("generator", at + Vector2(4, 3), ICON)
	if objects.powered:
		draw_string(_bold, at + Vector2(46, 27), "Gates on", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, MatchObjects.DONE_COLOR)
	else:
		draw_string(_bold, at + Vector2(50, 30), str(left), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UITheme.CREAM)
	if cat:
		var hooks := 0
		for mouse in list:
			hooks += mouse.hook_count
		_icon("hook", at + Vector2(120, 3), ICON)
		draw_string(_bold, at + Vector2(162, 30), str(hooks), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UITheme.CREAM)


## Its picture in the corner (over the item of a mouse), bright while it is at work, with the
## seconds until it can be again; its name while the match is young.
func _draw_perk(me: PlayerCharacter) -> void:
	if me.perk == Perks.Perk.NONE:
		return
	var up := 0.0 if me.role == Rules.Role.CAT else 72.0 + 26.0
	var slot := Rect2(size - Vector2(MARGIN + 48.0, MARGIN + 48.0 + up), Vector2(48, 48))
	draw_rect(slot, BACKING)
	draw_rect(slot.grow(-1), UITheme.GOLD if me.perk_active else UITheme.BROWN, false, 2.0)
	var resting := me.perk_rest > 0 and not me.perk_active
	draw_texture_rect(Perks.icon(me.perk), slot.grow(-6), false, Color(1, 1, 1, 0.35) if resting else Color.WHITE)
	if resting:
		draw_string(_bold, slot.position + Vector2(0, 32), str(me.perk_rest), HORIZONTAL_ALIGNMENT_CENTER, slot.size.x, 20, UITheme.CREAM)
	if match_time < PERK_NAME_TIME:
		draw_string(_bold, Vector2(slot.position.x - 308.0, slot.get_center().y + 5.0), Perks.title(me.perk), HORIZONTAL_ALIGNMENT_RIGHT, 300.0, 14,
			Color(UITheme.CREAM, minf(PERK_NAME_TIME - match_time, 1.0)))


func _draw_item(me: PlayerCharacter) -> void:
	var slot := Rect2(size - Vector2.ONE * (MARGIN + 72), Vector2(72, 72))
	draw_rect(slot, BACKING)
	draw_rect(slot.grow(-1), UITheme.BROWN if me.item == Rules.Item.NONE else Rules.QUALITY_COLORS[me.item_quality], false, 2.0)
	var file: String = GroundItems.SPRITES.get(me.item, "")
	var sheet := SpriteBank.texture("objects/%s.png" % file) if file != "" else null
	if sheet == null:
		return
	if Settings.interaction_hints:
		var keys := "%s: use   %s: put down" % [InteractionHints.key_name("use_item"), InteractionHints.key_name("drop_item")]
		draw_string(_bold, Vector2(slot.end.x - 300.0, slot.position.y - 7), keys, HORIZONTAL_ALIGNMENT_RIGHT, 300.0, 13, UITheme.CREAM)
	var label := Rules.item_label(me.item, me.item_quality).capitalize()
	draw_string(_bold, Vector2(slot.position.x - 308.0, slot.end.y - 26), label, HORIZONTAL_ALIGNMENT_RIGHT, 300.0, 14, Rules.QUALITY_COLORS[me.item_quality].lightened(0.25))
	draw_string(_bold, Vector2(slot.position.x - 308.0, slot.end.y - 6), "%d%%" % Rules.percent(me.item_charge), HORIZONTAL_ALIGNMENT_RIGHT, 300.0, 18,
		UITheme.CREAM if me.item_charge > 0.25 else COLLAPSE_COLOR.lightened(0.3))
	var side := float(sheet.get_height())
	draw_texture_rect_region(sheet, Rect2(slot.position + Vector2(8, 2), Vector2(56, 56)), Rect2(0, 0, side, side), Color.WHITE if me.item_charge > 0.0 else Color(0.45, 0.45, 0.5))
	var bar := Rect2(slot.position + Vector2(7, 58), Vector2(58, 7))
	draw_rect(bar, Color(0, 0, 0, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * me.item_charge, bar.size.y)),
		UITheme.GOLD if me.item_charge > 0.25 else COLLAPSE_COLOR)


## (Kept: a texture nobody holds is gone before it is drawn.)
static func icon_texture(icon: String) -> Texture2D:
	if not _icons.has(icon):
		_icons[icon] = load("res://assets/ui/icon_%s_small.png" % icon)
	return _icons[icon]


func _icon(icon: String, at: Vector2, side: float) -> void:
	draw_texture_rect(icon_texture(icon), Rect2(at, Vector2.ONE * side), false)
