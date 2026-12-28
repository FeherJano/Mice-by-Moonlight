class_name Pointers
extends RefCounted
## The things on the map a character is shown wherever they are. One off the screen has an arrow
## at its edge (EdgeIndicators); one on it that the character does not see glows through the walls
## (Auras); one it sees needs neither.
## - Everyone: for a while the generator that was just finished (GeneratorNews).
## - The cat: every unfinished generator and the exit gates; while it carries a mouse the nearest
##   posts with a free hook.
## - Mice: the exit gates for a short time when they get power, and what a map in use shows.

const GENERATOR_COLOR := Color(1.0, 0.85, 0.25)
const HOOK_COLOR := Color(0.95, 0.2, 0.2)
const GATE_COLOR := Color(0.4, 0.95, 0.5)
const HOOKS_SHOWN := 4


## [{"at": world position, "color", "label" or "icon", and what glows: "cell" of an object or the
## "cells" of a gate}], each thing once.
static func of(me: PlayerCharacter, objects: MatchObjects, news: GeneratorNews) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if me == null or objects == null:
		return list
	if news and news.spot() != Vector2.INF:
		list.append({"at": news.spot(), "color": GeneratorNews.DONE_COLOR, "label": "G", "cell": news.cell(), "news": true})
	if me.role == Rules.Role.MOUSE:
		var mapped := WorldMarkers.on_map(me, objects)
		list.append_array(mapped)
		if objects.gates_revealed():
			for gate in gates(objects):
				if not mapped.any(func(thing: Dictionary) -> bool: return thing["at"] == gate["at"]):
					list.append(gate)
		return list
	for generator: Dictionary in objects.generators:
		if not generator["done"]:
			list.append({"at": generator["center"], "color": GENERATOR_COLOR, "label": "G", "cell": generator["cell"]})
	list.append_array(gates(objects))
	if me.is_carrying:
		list.append_array(_hooks(me, objects))
	return list


static func gates(objects: MatchObjects) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for gate: Dictionary in objects.gates:
		var cells: Array = gate["cells"]
		list.append({"at": (Vector2(cells[cells.size() / 2]) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE, "color": GATE_COLOR, "label": "E", "cells": cells})
	return list


## A post with hooks on several sides counts once.
static func _hooks(me: PlayerCharacter, objects: MatchObjects) -> Array[Dictionary]:
	var from := MapGenerator.logical_position(me.position)
	var posts := {}
	for hook: Dictionary in objects.hooks:
		if hook["occupant"] == 0 and not posts.has(hook["cell"]):
			posts[hook["cell"]] = {"at": hook["center"], "color": HOOK_COLOR, "label": "H", "cell": hook["cell"],
				"far": from.distance_to(MapGenerator.logical_position(hook["center"]))}
	var list: Array[Dictionary] = []
	list.assign(posts.values())
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["far"] < b["far"])
	return list.slice(0, HOOKS_SHOWN)
