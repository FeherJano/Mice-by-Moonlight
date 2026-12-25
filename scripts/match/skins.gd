class_name Skins
extends RefCounted
## The furs a player may wear, chosen in the lobby: one for when it is a mouse and one for when
## it is a cat (in Infection Tag one can be both in a match). Only looks, all of one size. The
## pictures: tools/skin_sprites.py.

## role -> [what it is called, its folder in assets/sprites/characters ("": right there)]
const LOOKS := {
	Rules.Role.MOUSE: [["Grey", ""], ["Brown", "brown"], ["Cream", "cream"], ["Hooded", "hooded"]],
	Rules.Role.CAT: [["Shadow", ""], ["Ginger", "ginger"], ["Siamese", "siamese"], ["Calico", "calico"]],
}


static func plain() -> Dictionary:
	return {Rules.Role.MOUSE: 0, Rules.Role.CAT: 0}


## `looks` (from a file or another player) with nothing in it that there isn't.
static func checked(looks: Dictionary) -> Dictionary:
	var clean := plain()
	for role: int in clean:
		var look: Variant = looks.get(role, 0)
		clean[role] = clampi(look, 0, LOOKS[role].size() - 1) if look is int else 0
	return clean


## For a bot: what the fewest of `players` (Network.players) wear.
static func rare(players: Dictionary) -> Dictionary:
	var looks := plain()
	for role: int in looks:
		var worn: Array = range(LOOKS[role].size()).map(func(look: int) -> float:
			return randf() * 0.5 + players.values().filter(func(entry: Dictionary) -> bool: return entry["looks"][role] == look).size())
		looks[role] = worn.find(worn.min())
	return looks


static func folder(role: int, look: int) -> String:
	return LOOKS[role][look][1]


static func portrait(role: int, look: int) -> Texture2D:
	var sheet := SpriteBank.character("cat" if role == Rules.Role.CAT else "mouse", "run", folder(role, look))
	var picture := AtlasTexture.new()
	picture.atlas = sheet
	var side := sheet.get_height() / 8.0
	picture.region = Rect2(0, side, side, side) # (looking south-east)
	return picture
