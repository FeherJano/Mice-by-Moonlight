class_name Infection
extends Node
## The Infection Tag mode. One cat begins; a mouse it hangs on a hook turns into a cat, too, and
## hunts the others from then on. The time runs down, every catch adds some to it, each less
## than the one before (Rules.infection_bonus()). Whoever is still a mouse at the end wins, or
## the last one caught if nobody is. Now and then all mice squeak and give away where they are
## at that moment (not where they go from there).
##
## The server decides (MatchRules reports hooks); every peer counts the two clocks down.

signal finished(winners: Array)

const NEWS_TIME := 4.0
const WARNING := 5.0 ## Seconds before a squeak in which the mice are told.

var game: Node
var characters: Node
var rules: MatchRules
var markers: WorldMarkers

var time_left := Rules.INFECTION_TIME
var until_squeak := Rules.SQUEAK_EVERY
var news := ""
var news_left := 0.0
## Server: who was caught, in order (ids), and when (id -> seconds since the start).
var caught: Array = []
var caught_at := {}
var first_cats: Array = []

var _over := false
var _time := 0.0
var _turning := {} # id of a caught mouse -> seconds until it turns


## Server: everyone is in.
func start() -> void:
	first_cats = rules._cats().map(func(cat: PlayerCharacter) -> int: return cat.peer_id)


func _physics_process(delta: float) -> void:
	news_left = maxf(news_left - delta, 0.0)
	if _over or game._game_over or not game.has_begun():
		return
	_time += delta
	time_left = maxf(time_left - delta, 0.0)
	until_squeak = maxf(until_squeak - delta, 0.0)
	if not multiplayer.is_server():
		return
	for id: int in _turning.keys():
		_turning[id] -= delta
		if _turning[id] <= 0.0:
			_turning.erase(id)
			var mouse := characters.get_node_or_null(str(id)) as PlayerCharacter
			if mouse:
				mouse.turn_into_cat()
	for mouse in free_mice():
		if mouse.health == Rules.Health.DEAD: # (bled out where nobody picked it up)
			catch_mouse(mouse, 0.0)
	if until_squeak <= 0.0:
		_squeak()
	_check_end()


## The mice that have not been caught.
func free_mice() -> Array[PlayerCharacter]:
	return rules._mice().filter(func(mouse: PlayerCharacter) -> bool: return mouse.peer_id not in caught)


## Server: `mouse` is caught; in `after` seconds it begins to turn.
func catch_mouse(mouse: PlayerCharacter, after := Rules.TRANSFORM_AFTER) -> void:
	if mouse.peer_id in caught or _over:
		return
	caught.append(mouse.peer_id)
	caught_at[mouse.peer_id] = _time
	_turning[mouse.peer_id] = after
	var bonus := Rules.infection_bonus(caught.size())
	time_left += bonus
	_tell.rpc("%s becomes a cat!  +%d s" % [mouse.display_name, roundi(bonus)], time_left, until_squeak)
	Network.log_line("infected: %s, +%.0f s, %.0f s left, %d mice" % [mouse.display_name, bonus, time_left, free_mice().size()])


func _check_end() -> void:
	var left := free_mice()
	var cats := rules._cats().size() + _turning.size()
	if cats == 0 and left.size() > 1: # the only cat left the game
		catch_mouse(left.pick_random(), 0.0)
		return
	if left.is_empty() or time_left <= 0.0 or cats == 0:
		_over = true
		rules._finished = true
		var winners := left.map(func(mouse: PlayerCharacter) -> int: return mouse.peer_id)
		for id in winners:
			rules.stats.add(id, "last mouse")
		if winners.is_empty() and not caught.is_empty():
			winners.append(caught[-1])
		finished.emit(winners)


## Every mouse that is up gives away where it is now: the cats are told of all, a mouse of itself.
func _squeak() -> void:
	until_squeak = Rules.SQUEAK_EVERY
	var all := {}
	for mouse in free_mice():
		if mouse.health in [Rules.Health.HEALTHY, Rules.Health.INJURED] and mouse.carried_by == null:
			all[mouse.peer_id] = mouse.position
	for peer: int in [1] + Array(multiplayer.get_peers()):
		var c := characters.get_node_or_null(str(peer)) as PlayerCharacter
		var told := all
		if peer != 1 and (c == null or c.role != Rules.Role.CAT):
			told = {peer: all[peer]} if all.has(peer) else {}
		if peer == 1:
			_hear(told, time_left, until_squeak) # (all: its bots go by them; WorldMarkers shows a mouse only its own)
		else:
			_hear.rpc_id(peer, told, time_left, until_squeak)


@rpc("authority", "call_remote", "reliable")
func _hear(spots: Dictionary, left: float, squeak: float) -> void:
	time_left = left
	until_squeak = squeak
	markers.show_squeaks(spots)


@rpc("authority", "call_local", "reliable")
func _tell(text: String, left: float, squeak: float) -> void:
	time_left = left
	until_squeak = squeak
	news = text
	news_left = NEWS_TIME
	SoundBoard.ui_from(self, "skill_warning", -6.0)
