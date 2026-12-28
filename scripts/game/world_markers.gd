class_name WorldMarkers
extends Node2D
## Markers over the map, drawn above the fog, each peer for its own character:
## - the cat sees where a mouse made a loud noise (a fast or medium vault) for
##   Rules.LOUD_NOISE_TIME seconds, wherever it happened;
## - a mouse sees the windows it has blocked for itself (window blocker);
## - everyone sees crows startled by a mouse that stood still too long;
## - mice see the open hatch, wherever it is;
## (What a mouse with a map sees on it, on_map(), is pointed out like all of Pointers.)

const NOISE_COLOR := Color(1.0, 0.85, 0.2)
const BLOCK_COLOR := Color(0.9, 0.15, 0.2)
const SQUEAK_COLOR := Color(0.95, 0.5, 0.75)
const CROW_COLOR := Color(0.05, 0.05, 0.05)
const HATCH_COLOR := Color(0.4, 0.95, 0.5)
const CHEST_COLOR := Color(0.95, 0.6, 0.3)

## Characters node of the game scene, set by game.gd.
var characters: Node

var _noises: Array = [] # [position, seconds left]
var _crows: Array = [] # [position, seconds left]
var _squeaks: Array = [] # [position, seconds left, id of the mouse]
var fog: FogOfWar
## MatchObjects of the game scene (for the hatch), set by game.gd.
var objects: MatchObjects


## Server: a mouse made a loud noise at `at`; only the cats' peers are told (in a
## dev test run this one, drawn whenever the controlled character is the cat).
func report_loud_noise(at: Vector2) -> void:
	if Network.test_mode:
		_show_loud_noise(at)
		return
	var peers := {} # (one for all the bots)
	for node in characters.get_children():
		if (node as PlayerCharacter).role == Rules.Role.CAT:
			peers[(node as PlayerCharacter).home_peer()] = true
	for peer: int in peers:
		if peer == multiplayer.get_unique_id():
			_show_loud_noise(at)
		else:
			_show_loud_noise.rpc_id(peer, at)


## Server: crows fly up at `at`; everyone sees them.
## Dev test: forget every noise and crow shown.
func clear() -> void:
	_noises.clear()
	_crows.clear()
	queue_redraw()


func report_crows(at: Vector2) -> void:
	_show_crows.rpc(at)


## Loud noises and crows still showing: [position, seconds left] each.
func recent_noises() -> Array:
	return _noises


func recent_crows() -> Array:
	return _crows


## Infection Tag: where the mice were when they squeaked: [position, seconds left, id]. A cat
## sees them all, a mouse only its own.
func squeaks_for(me: PlayerCharacter) -> Array:
	return _squeaks.filter(func(squeak: Array) -> bool: return me != null and (me.role == Rules.Role.CAT or squeak[2] == me.peer_id))


func recent_squeaks() -> Array:
	return _squeaks


## `spots`: id -> position. The three nearest are heard.
func show_squeaks(spots: Dictionary) -> void:
	for id: int in spots:
		_squeaks.append([spots[id], Rules.SQUEAK_SHOW_TIME, id])
	var me := _me()
	var heard := squeaks_for(me)
	if heard.is_empty():
		return
	heard.sort_custom(func(a: Array, b: Array) -> bool: return me.position.distance_to(a[0]) < me.position.distance_to(b[0]))
	var board := get_tree().get_first_node_in_group(SoundBoard.GROUP) as SoundBoard
	for k in mini(heard.size(), 3):
		if k > 0:
			await get_tree().create_timer(0.35).timeout
		if is_instance_valid(board):
			board.play_at("squeak", heard[k][0], 2.0)


func crow_count() -> int:
	return _crows.size()


@rpc("authority", "call_local", "reliable")
func _show_crows(at: Vector2) -> void:
	_crows.append([at, Rules.CROW_SHOW_TIME])


func noise_count() -> int:
	return _noises.size()


@rpc("authority", "call_remote", "reliable")
func _show_loud_noise(at: Vector2) -> void:
	var me := _me()
	if not multiplayer.is_server() and (me == null or me.role != Rules.Role.CAT): # (the server's bots hear it, whoever plays there)
		return
	_noises.append([at, Rules.LOUD_NOISE_TIME])
	Network.log_line("loud noise at cell %s" % (at / Rules.CELL_SIZE).floor())


func _process(delta: float) -> void:
	for noise: Array in _noises:
		noise[1] -= delta
	_noises = _noises.filter(func(noise: Array) -> bool: return noise[1] > 0.0)
	for crow: Array in _crows:
		crow[1] -= delta
	_crows = _crows.filter(func(crow: Array) -> bool: return crow[1] > 0.0)
	for squeak: Array in _squeaks:
		squeak[1] -= delta
	_squeaks = _squeaks.filter(func(squeak: Array) -> bool: return squeak[1] > 0.0)
	queue_redraw()


## What the map in the hands of `me` shows now: unfinished generators, exit gates, unopened
## chests and the hatch once it is open, within Rules.MAP_RADIUS (by its quality).
## as in Pointers.of(); empty if it uses none.
static func on_map(me: PlayerCharacter, things: MatchObjects) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if me == null or things == null or not me.using_item or me.item != Rules.Item.MAP:
		return list
	var cell := float(Rules.CELL_SIZE)
	for generator: Dictionary in things.generators:
		if not generator["done"]:
			list.append({"icon": "generator", "at": generator["center"], "color": NOISE_COLOR, "cell": generator["cell"]})
	for gate: Dictionary in things.gates:
		list.append({"icon": "gate", "at": (Vector2(gate["cells"][gate["cells"].size() / 2]) + Vector2(0.5, 0.5)) * cell, "color": HATCH_COLOR, "cells": gate["cells"]})
	for chest: Dictionary in things.chests:
		if not chest["opened"]:
			list.append({"icon": "chest", "at": chest["center"], "color": CHEST_COLOR, "cell": chest["cell"]})
	if things.hatch_state == MatchObjects.HatchState.OPEN:
		list.append({"icon": "hatch", "at": (Vector2(things.hatch_cell) + Vector2(0.5, 0.5)) * cell, "color": HATCH_COLOR, "cells": [things.hatch_cell]})
	return list.filter(func(thing: Dictionary) -> bool:
		return MapGenerator.seen_from(thing["at"], me.position).distance_to(me.position) <= Rules.MAP_RADIUS[me.item_quality] * cell)


func _me() -> PlayerCharacter:
	return characters.get_node_or_null(str(Network.view_id())) as PlayerCharacter if characters else null


func _draw() -> void:
	var cell := float(Rules.CELL_SIZE)
	var me := _me()
	for crow: Array in _crows:
		var elapsed: float = Rules.CROW_SHOW_TIME - crow[1]
		for k in 3: # three birds circling up
			var angle := elapsed * 3.0 + TAU * k / 3.0
			var at: Vector2 = crow[0] + Vector2.from_angle(angle) * cell * (0.8 + elapsed * 0.6)
			var heading := Vector2.from_angle(angle + PI / 2.0) # flying round
			var facing := Vector2i.RIGHT if absf(heading.x) > absf(heading.y) and heading.x > 0 else \
				(Vector2i.LEFT if absf(heading.x) > absf(heading.y) else (Vector2i.DOWN if heading.y > 0 else Vector2i.UP))
			SpriteBank.draw_object(self, "crow", at, facing)
	if objects and objects.hatch_state == MatchObjects.HatchState.OPEN and me and me.role == Rules.Role.MOUSE:
		var center := (Vector2(objects.hatch_cell) + Vector2(0.5, 0.5)) * cell
		if fog == null or not fog.sees(center): # (in sight it is there itself, HatchGlow lights it)
			SpriteBank.draw_object(self, "hatch_open", center, Vector2i.DOWN, Color(0.7, 1.0, 0.86, 0.62))
	for squeak: Array in squeaks_for(me): # where it was, not where it is
		var fade := clampf(squeak[1], 0.0, 1.0)
		for k in 3:
			var phase := fmod((Rules.SQUEAK_SHOW_TIME - squeak[1]) * 0.8 + k / 3.0, 1.0)
			draw_arc(squeak[0], cell * (0.8 + phase * 2.6), 0.0, TAU, 32, Color(SQUEAK_COLOR, fade * (1.0 - phase)), 2.0)
		draw_texture_rect(MatchHUD.icon_texture("healthy"), Rect2((squeak[0] - Vector2(8, 8)).round(), Vector2(16, 16)), false, Color(1, 1, 1, fade))
	var noises: Array = _noises if me and me.role == Rules.Role.CAT else []
	for noise: Array in noises:
		var at: Vector2 = noise[0]
		var left: float = noise[1]
		var fade := clampf(left, 0.0, 1.0)
		var elapsed := Rules.LOUD_NOISE_TIME - left
		for k in 2: # two rings pulsing outward
			var phase := fmod(elapsed * 1.5 + k * 0.5, 1.0)
			draw_arc(at, cell * (0.6 + phase * 1.8), 0.0, TAU, 32, Color(NOISE_COLOR, fade * (1.0 - phase)), 2.0)
		draw_circle(at, cell * 0.35, Color(NOISE_COLOR, fade))

	if me == null or me.role != Rules.Role.MOUSE:
		return
	var world := objects.world if objects else null
	for index in me.blocked_windows:
		var turned := world.openings.filter(func(opening: Dictionary) -> bool:
			return MapGenerator.index(opening["key"].x, opening["key"].y) == index) if world else []
		if not turned.is_empty(): # an opening at any angle: the cross along it
			var half := Vector2(turned[0]["half"], cell / 2.0) - Vector2.ONE
			draw_set_transform(turned[0]["center"], Vector2.DOWN.angle_to(turned[0]["across"]))
			draw_rect(Rect2(-half, half * 2.0), Color(BLOCK_COLOR, 0.35))
			draw_line(-half, half, BLOCK_COLOR, 2.0)
			draw_line(Vector2(half.x, -half.y), Vector2(-half.x, half.y), BLOCK_COLOR, 2.0)
			draw_set_transform(Vector2.ZERO)
			continue
		var rect := Rect2(Vector2(index % MapGenerator.width, index / MapGenerator.width) * cell, Vector2.ONE * cell).grow(-1.0)
		draw_rect(rect, Color(BLOCK_COLOR, 0.35))
		draw_line(rect.position, rect.end, BLOCK_COLOR, 2.0)
		draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), BLOCK_COLOR, 2.0)
