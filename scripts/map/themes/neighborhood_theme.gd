class_name NeighborhoodTheme
extends SuburbTheme
## Kertváros (suburb) with streets: the random outdoor map without another style. Streets with
## pavements cross it (straight, a bend, a junction, two parallel ones on a large map); along them
## lie plots: a front garden with a path to the terrace and the front door, a family house, a
## back garden. What is left between and behind them are parks and the suburb's loops
## (SuburbTheme's tiles).
##
## A house is one of HOUSES, drawn by hand and mirrored and turned to its street: rooms that
## belong together (hall, kitchen, dining room, living room, laundry, garage, bedrooms), with
## stairs to an upper floor (UPPER, bedrooms and a bathroom) or down to a cellar or the
## basement. What stands in the rooms (_furnish()) and in the garden (_back_garden()) is made up
## anew every time: possibilities, not everything everywhere.
## The things are those of tools/suburb_sprites.py (MapGenerator.add_thing()).

const ROAD := 10 ## Cells across the road,
const PAVEMENT := 3 ## and the pavement on each side.
const STREET := ROAD + PAVEMENT * 2
const PLOT_DEPTH := 46
const PLOT_WIDTH := 36
const HOUSE_SHARE := 0.75 ## Of the plots; the others are gardens, playgrounds, loops.

## The ground floors, the front at the bottom. # outer wall, i inner wall, w a window (or none), + a
## doorway, D the garage door, r a white railing, p the terrace; 8 6 4 2 stairs that rise north, east,
## west, south, > stairs that go down east; the letters of ROOMS are rooms.
## "door": the middle of the front door; "stairs": what the stairs' cells are without stairs.
const HOUSES := {
	"family": {"rows": [
		"####ww######++#####ww#####",
		"#kkkkkkkkkihhhhh+llllllll#",
		"#kkkkkkkkkihhhhh+llllllll#",
		"#kkkkkkkkk+hhhhhillllllll#",
		"#kkkkkkkkk+hhhhhillllllll#",
		"#kkkkkkkkkihhh88illllllll#",
		"#kkkkkkkkkihhh88illllllll#",
		"#kkkkkkkkkihhh88illllllll#",
		"#kkkkkkkkkihhh88illllllll#",
		"#iii++iiiiihhh88illllllll#",
		"#dddddddddihhh88iiii++iii#",
		"#dddddddddihhhhhibbbbbbbb#",
		"#dddddddddihhhhh+bbbbbbbb#",
		"#dddddddddihhhhh+bbbbbbbb#",
		"#ddddddddd+hhhhhibbbbbbbbw",
		"#ddddddddd+hhhhhibbbbbbbbw",
		"#dddddddddihhhhhibbbbbbbb#",
		"#dddddddddihhhhhibbbbbbbb#",
		"#dddddddddihhhhhibbbbbbbb#",
		"####ww######++############",
		"       rppppppppppr       ",
		"       rppppppppppr       ",
		"       rrrppppppppr       "],
		"door": Vector2(13, 19), "up": 0.75},
	"garage": {"rows": [
		"#####ww###############++######",
		"#eeeeeeeeeeeihhhhhiuuuuuuuuuu#",
		"#eeeeeeeeeee+hhhhhiuuuuuuuuuu#",
		"#eeeeeeeeeee+hhhhh+uuuuuuuuuu#",
		"#eeeeeeeeeeeihhhhh+uuuuuuuuuu#",
		"#eeeeeeeeeeeihhhhhiuuuuuuuuuu#",
		"#eeeeeeeeeeei88hhhiuuuuuuuuuu#",
		"#eeeeeeeeeeei88hhhiuuuuuuuuuu#",
		"#eeeeeeeeeeei88hhhiiii++iiiii#",
		"#eeeeeeeeeeei88hhhigggggggggg#",
		"#iiii++iiiiii88hhhigggggggggg#",
		"#llllllllllli88hhhigggggggggg#",
		"#lllllllllllihhhhhigggggggggg#",
		"#lllllllllllihhhhh+gggggggggg#",
		"wlllllllllll+hhhhh+gggggggggg#",
		"wlllllllllll+hhhhhigggggggggg#",
		"#lllllllllllihhhhhigggggggggg#",
		"#lllllllllllihhhhhigggggggggg#",
		"####ww########++#####DDDDD####",
		"         rppppppppr           ",
		"         rppppppppr           "],
		"door": Vector2(15, 18), "garage": Vector2(23.5, 18), "up": 1.0},
	"bungalow": {"rows": [
		"####ww#########ww######++#####",
		"#kkkkkkkkkidddddddddiuuuuuuuu#",
		"#kkkkkkkkkidddddddddiuuuuuuuu#",
		"#kkkkkkkkk+ddddddddd+uuuuuuuu#",
		"#kkkkkkkkk+ddddddddd+uuuuuuuu#",
		"#kkkkkkkkkidddddddddiuuuuuuuu#",
		"#kkkkkkkkkidddddddddiuuuuuuuu#",
		"#kkkkkkkkkidddddddddiuuuuuuuu#",
		"#iii++iiiii++iiiiiiiiiii++iii#",
		"#lllllllllihhhh>>>>>ibbbbbbbb#",
		"#lllllllllihhhh>>>>>ibbbbbbbb#",
		"#lllllllllihhhhhhhhhibbbbbbbb#",
		"wlllllllllihhhhhhhhhibbbbbbbb#",
		"wlllllllll+hhhhhhhhh+bbbbbbbb#",
		"#lllllllll+hhhhhhhhh+bbbbbbbb#",
		"#lllllllllihhhhhhhhhibbbbbbbb#",
		"##############++########ww####",
		"         rppppppppppr         ",
		"         rppppppppppr         ",
		"         rrpppppppppr         "],
		"door": Vector2(15, 16), "up": 0.0},
	"veranda": {"rows": [
		"####ww##++###########ww#####",
		"#eeeeeeeeeeittttttibbbbbbbb#",
		"#eeeeeeeeeeittttttibbbbbbbb#",
		"#eeeeeeeeeeitttttt+bbbbbbbb#",
		"#eeeeeeeeeeitttttt+bbbbbbbb#",
		"#eeeeeeeeeeittttttibbbbbbbb#",
		"#eeeeeeeeeeittttttibbbbbbbb#",
		"#eeeeeeeeeeittttttibbbbbbbb#",
		"#eeeeeeeeeeittttttibbbbbbbb#",
		"#iiii++iiiiiii++ii####++####",
		"#llllllllllihhhhhh#ppppppppr",
		"#llllllllllihhhhhh#ppppppppr",
		"#llllllllllihhhhhh+pppppppp ",
		"#llllllllllihhhhhh+pppppppp ",
		"#llllllllll+hhhhhh#pppppppp ",
		"#llllllllll+hhhhhh#ppppppppr",
		"#llllllllllihhhhhh#ppppppppr",
		"#llllllllllihhhhhh#pppppppp ",
		"####ww#############rrppppppr"],
		"door": Vector2(23, 18.5), "up": 0.0},
	"gallery": {"rows": [
		"############ww#####ww#####",
		"#llll666666llllieeeeeeeee#",
		"#llll666666llllieeeeeeeee#",
		"#llllllllllllllieeeeeeeee#",
		"#llllllllllllllieeeeeeeee#",
		"#llllllllllllll+eeeeeeeee#",
		"#llllllllllllll+eeeeeeeee#",
		"#llllllllllllllieeeeeeeee#",
		"#llllllllllllllieeeeeeeee#",
		"#lllllllllllllliiii++iiii#",
		"#iii++iiiiii++iibbbbbbbbb#",
		"#uuuuuuuuihhhhhibbbbbbbbb#",
		"#uuuuuuuuihhhhhibbbbbbbbb#",
		"+uuuuuuuu+hhhhh+bbbbbbbbb#",
		"+uuuuuuuu+hhhhh+bbbbbbbbb#",
		"#uuuuuuuuihhhhhibbbbbbbbb#",
		"#uuuuuuuuihhhhhibbbbbbbbb#",
		"###########++######ww#####",
		"       rppppppppr         ",
		"       rppppppppr         "],
		"door": Vector2(12, 17), "up": 1.0},
}
## The forester's house (WoodlandTheme): W walls of logs.
const LOG_HOUSES := {
	"forester": {"rows": [
		"WWWwwWWWWWWWWWWWwwWWWWWW",
		"WxxxxxxxxinnnnnnnnnnnnnW",
		"WxxxxxxxxinnnnnnnnnnnnnW",
		"Wxxxxxxxx+nnnnnnnnnnnnnW",
		"wxxxxxxxx+nnnnnnnnnnnnnW",
		"wxxxxxxxxinnnnnnnnnnnnnW",
		"WxxxxxxxxinnnnnnnnnnnnnW",
		"WxxxxxxxxinnnnnnnnnnnnnW",
		"Wxxxxxxxxiii++iiiiiiiiiW",
		"Wxxxxxxxximmmmmmmm>>>>>W",
		"Wiii++iiiimmmmmmmm>>>>>W",
		"WhhhhhhhhimmmmmmmmmmmmmW",
		"WhhhhhhhhimmmmmmmmmmmmmW",
		"WhhhhhhhhimmmmmmmmmmmmmW",
		"Whhhhhhhh+mmmmmmmmmmmmmW",
		"Whhhhhhhh+mmmmmmmmmmmmm+",
		"Whhhhhhhh+mmmmmmmmmmmmm+",
		"WhhhhhhhhimmmmmmmmmmmmmW",
		"WhhhhhhhhimmmmmmmmmmmmmW",
		"WhhhhhhhhimmmmmmmmmmmmmW",
		"WhhhhhhhhimmmmmmmmmmmmmW",
		"WWW++WWWWWWWWWWWwwWWWWWW",
		" pppppppp               ",
		" pppppppp               "],
		"door": Vector2(4, 21), "up": 0.0, "floors": {"h0": "wood_floor", "m0": "wood_floor", "x0": "wood_floor", "n0": "wood_floor", "p0": "deck"}},
	# (The farmhouse, FarmTheme: boards painted white, a porch as wide as the house.)
	"ranch": {"rows": [
		"####ww#######++#######ww#####",
		"#eeeeeeeeeeihhhhhhiuuuuuuuuu#",
		"#eeeeeeeeeeihhhhhh+uuuuuuuuu#",
		"#eeeeeeeeee+hhhhhh+uuuuuuuuu#",
		"#eeeeeeeeee+hhhhhhiuuuuuuuuu#",
		"#eeeeeeeeeeihhhh88iuuuuuuuuu#",
		"#eeeeeeeeeeihhhh88iuuuu>>>>>#",
		"#eeeeeeeeeeihhhh88iuuuu>>>>>#",
		"#eeeeeeeeeeihhhh88ii++iiiiii#",
		"#iiii++iiiiihhhh88ibbbbbbbbb#",
		"#llllllllllihhhh88ibbbbbbbbb#",
		"#llllllllllihhhhhhibbbbbbbbb#",
		"#llllllllllihhhhhhibbbbbbbbb#",
		"wllllllllll+hhhhhh+bbbbbbbbb#",
		"wllllllllll+hhhhhh+bbbbbbbbb#",
		"#llllllllllihhhhhhibbbbbbbbb#",
		"#llllllllllihhhhhhibbbbbbbbbw",
		"#llllllllllihhhhhhibbbbbbbbbw",
		"#llllllllllihhhhhhibbbbbbbbb#",
		"####ww#######++##############",
		" rpppppppppppppppppppppppppr ",
		" rpppppppppppppppppppppppppr ",
		" rrrrppppppppppppppppppprrrr "],
		"door": Vector2(14, 19), "up": 1.0, "paint": Color(0.93, 0.92, 0.86),
		"floors": {"h0": "wood_floor", "l0": "wood_floor", "b0": "wood_floor", "e0": "vinyl", "u0": "wood_floor", "p0": "deck",
			"h1": "wood_floor", "b1": "wood_floor", "c1": "wood_floor", "x1": "wood_floor"}},
	# (The one in the middle of Coldwhisker Farm: a parlour to sit round in, a study, a dining room.)
	"homestead": {"rows": [
		"#####ww###############++##################",
		"#eeeeeeeeeeeeeeeeeihhhhhhhhiuuuuuuuuuuuuu#",
		"#eeeeeeeeeeeeeeeee+hhhhhhhhiuuuuuuuuuuuuu#",
		"#eeeeeeeeeeeeeeeee+hhhhhhhh+uuuuuuuuuuuuu#",
		"#eeeeeeeeeeeeeeeeeihhhhhhhh+uuuuuuuuuuuuu#",
		"#eeeeeeeeeeeeeeeeeihhhhhhhhiuuuuuuuuuuuuu#",
		"#eeeeeeeeeeeeeeeeei88hhhhhhiuuuuuuuuuuuuu#",
		"#eeeeeeeeeeeeeeeeei88hhhhhhiiiiii++iiiiii#",
		"#eeeeeeeeeeeeeeeeei88hhhhhhiooooooooooooo#",
		"#eeeeeeeeeeeeeeeeei88hhhhhhiooooooooooooo#",
		"#eeeeeeeeeeeeeeeeei88hhhhhh+ooooooooooooow",
		"#iiiiiii++iiiiiiiii88hhhhhh+ooooooooooooow",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiooooooooooooo#",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiooooooooooooo#",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiooooooooooooo#",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiiii++iiiiiiii#",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiddddddddddddd#",
		"waaaaaaaaaaaaaaaaaihhhhhhhhiddddddddddddd#",
		"waaaaaaaaaaaaaaaaa+hhhhhhhhiddddddddddddd#",
		"#aaaaaaaaaaaaaaaaa+hhhhhhhh+dddddddddddddw",
		"#aaaaaaaaaaaaaaaaaihhhhhhhh+dddddddddddddw",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiddddddddddddd#",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiddddddddddddd#",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiddddddddddddd#",
		"#aaaaaaaaaaaaaaaaaihhhhhhhhiddddddddddddd#",
		"######################++##################",
		" rppppppppppppppppppppppppppppppppppppppr ",
		" rppppppppppppppppppppppppppppppppppppppr ",
		" rrrrpppppppppppppppppppppppppppppppprrrr "],
		"door": Vector2(23, 25), "up": 1.0, "paint": Color(0.93, 0.92, 0.86),
		"floors": {"h0": "wood_floor", "a0": "parquet", "o0": "wood_floor", "d0": "parquet", "e0": "vinyl", "u0": "wood_floor", "p0": "deck",
			"h1": "wood_floor", "f1": "wood_floor", "j1": "parquet", "s1": "wood_floor", "z1": "wood_floor"}},
}
## Houses whose upper floor is always broken through -> at least so many holes.
const OLD_FLOORS := {"ranch": 1, "homestead": 3}
const SECOND_HOLE := 0.35 ## How often there is one more.
const BROKEN_OUT := 0.5 ## How often a walled up window of an upper floor is a gap in the wall instead.
const SHACK_BASEMENT := 0.6 ## Chance that the basement is under the shack; else under the map's main building.
const WEATHERED := Color(0.52, 0.47, 0.42)
## The floors above, over the same walls: the stairs come up where they left. G: a window of glass, v: one
## to vault that is always there; a doorway (+) in an outer wall is broken out: one steps through it and falls.
## (Holes in the floor: _with_holes().)
const UPPER := {
	"family": [
		"####ww#############ww#####",
		"#bbbbbbbbbihhhhhitttttttt#",
		"#bbbbbbbbb+hhhhh+tttttttt#",
		"#bbbbbbbbb+hhhhh+tttttttt#",
		"#bbbbbbbbbihhhhhitttttttt#",
		"#bbbbbbbbbihhh88itttttttt#",
		"#bbbbbbbbbihhh88itttttttt#",
		"#bbbbbbbbbihhh88itttttttt#",
		"#bbbbbbbbbihhh88iii++iiii#",
		"#iii++iiiiihhh88ibbbbbbbb#",
		"#cccccccccihhh88ibbbbbbbb#",
		"#cccccccccihhhhhibbbbbbbb#",
		"#ccccccccc+hhhhhibbbbbbbbw",
		"#ccccccccc+hhhhh+bbbbbbbbw",
		"#cccccccccihhhhh+bbbbbbbb#",
		"#cccccccccihhhhhibbbbbbbb#",
		"#cccccccccihhhhhibbbbbbbb#",
		"#cccccccccihhhhhibbbbbbbb#",
		"#cccccccccihhhhhibbbbbbbb#",
		"####ww######GG############"],
	"garage": [
		"#####ww#######GG##############",
		"#bbbbbbbbbbbihhhhhitttttttttt#",
		"#bbbbbbbbbbb+hhhhhitttttttttt#",
		"#bbbbbbbbbbb+hhhhh+tttttttttt#",
		"#bbbbbbbbbbbihhhhh+tttttttttt#",
		"#bbbbbbbbbbbihhhhhitttttttttt#",
		"#bbbbbbbbbbbi88hhhitttttttttt#",
		"#bbbbbbbbbbbi88hhhiiii++iiiii#",
		"#bbbbbbbbbbbi88hhhibbbbbbbbbb#",
		"#bbbbbbbbbbbi88hhhibbbbbbbbbb#",
		"#iiii++iiiiii88hhhibbbbbbbbbb#",
		"#ccccccccccci88hhhibbbbbbbbbbw",
		"#cccccccccccihhhhhibbbbbbbbbbw",
		"#ccccccccccc+hhhhh+bbbbbbbbbb#",
		"#ccccccccccc+hhhhh+bbbbbbbbbb#",
		"#cccccccccccihhhhhibbbbbbbbbb#",
		"#cccccccccccihhhhhibbbbbbbbbb#",
		"#cccccccccccihhhhhibbbbbbbbbb#",
		"####ww########GG######ww######"],
	"gallery": [
		"##################ww######",
		"#hhhh666666hhhhittttttttt#",
		"#hhhh666666hhhhittttttttt#",
		"#hhhhhhhhhhhhhhittttttttt#",
		"whhhhhhhhhhhhhh+ttttttttt#",
		"whhhhhhhhhhhhhh+ttttttttt#",
		"#iii++iiiihhhhhittttttttt#",
		"#cccccccccihhhhiiii++iiii#",
		"#ccccccccc+hhhhibbbbbbbbb#",
		"#ccccccccc+hhhh+bbbbbbbbb#",
		"#cccccccccihhhh+bbbbbbbbb#",
		"#cccccccccihhhhibbbbbbbbb#",
		"#cccccccccihhhhibbbbbbbbb#",
		"#cccccccccihhhhibbbbbbbbb#",
		"#cccccccccihhhhibbbbbbbbb#",
		"#cccccccccihhhhibbbbbbbbb#",
		"#cccccccccihhhhibbbbbbbbb#",
		"####ww######GG#####ww#####"],
	"ranch": [
		"####ww################ww#####",
		"#bbbbbbbbbbihhhhhhixxxxxxxxx#",
		"#bbbbbbbbbb+hhhhhh+xxxxxxxxx#",
		"#bbbbbbbbbb+hhhhhh+xxxxxxxxx#",
		"#bbbbbbbbbbihhhhhhixxxxxxxxx#",
		"#bbbbbbbbbbihhhh88ixxxxxxxxx#",
		"#bbbbbbbbbbihhhh88ixxxxxxxxx#",
		"#bbbbbbbbbbihhhh88ixxxxxxxxx#",
		"#bbbbbbbbbbihhhh88iiii++iiii#",
		"#iiii++iiiiihhhh88iccccccccc#",
		"#ccccccccccihhhh88iccccccccc#",
		"#ccccccccccihhhhhhiccccccccc#",
		"#cccccccccc+hhhhhh+ccccccccc#",
		"#cccccccccc+hhhhhh+ccccccccc#",
		"#ccccccccccihhhhhhiccccccccc#",
		"#ccccccccccihhhhhhiccccccccc#",
		"#ccccccccccihhhhhhiccccccccc#",
		"#ccccccccccihhhhhhiccccccccc#",
		"#ccccccccccihhhhhhiccccccccc#",
		"####ww#######GG#######ww#####"],
	"homestead": [
		"##########################################",
		"#fffffffffffffffffihhhhhhhhisssssssssssss#",
		"#fffffffffffffffff+hhhhhhhhisssssssssssss#",
		"#fffffffffffffffff+hhhhhhhh+sssssssssssss#",
		"vfffffffffffffffffihhhhhhhh+sssssssssssss#",
		"vfffffffffffffffffihhhhhhhhisssssssssssss#",
		"#fffffffffffffffffi88hhhhhhisssssssssssss#",
		"#fffffffffffffffffi88hhhhhhisssssssssssss+",
		"#fffffffffffffffffi88hhhhhhisssssssssssss+",
		"#fffffffffffffffffi88hhhhhhisssssssssssss#",
		"#fffffffffffffffffi88hhhhhhisssssssssssss#",
		"#iiiii++iiiiiiiiiii88hhhhhhisssssssssssss#",
		"#jjjjjjjjjjjjjjjjjihhhhhhhhisssssssssssss#",
		"#jjjjjjjjjjjjjjjjjihhhhhhhhiiiiii++iiiiii#",
		"#jjjjjjjjjjjjjjjjj+hhhhhhhhizzzzzzzzzzzzz#",
		"#jjjjjjjjjjjjjjjjj+hhhhhhhhizzzzzzzzzzzzz#",
		"#jjjjjjjjjjjjjjjjjihhhhhhhh+zzzzzzzzzzzzz#",
		"#jjjjjjjjjjjjjjjjjihhhhhhhh+zzzzzzzzzzzzz#",
		"#jjjjjjjjjjjjjjjjjihhhhhhhhizzzzzzzzzzzzz#",
		"#jjjjjjjjjjjjjjjjjihhhhhhhhizzzzzzzzzzzzzv",
		"#jjjjjjjjjjjjjjjjjihhhhhhhhizzzzzzzzzzzzzv",
		"#jjjjjjjjjjjjjjjjj+hhhhhhhh+zzzzzzzzzzzzz#",
		"#jjjjjjjjjjjjjjjjj+hhhhhhhh+zzzzzzzzzzzzz#",
		"#jjjjjjjjjjjjjjjjjihhhhhhhhizzzzzzzzzzzzz#",
		"#jjjjjjjjjjjjjjjjjihhhhhhhhizzzzzzzzzzzzz#",
		"#########++###########GG##################"],
}
## Letter -> [room, the pictures its floor may have].
const ROOMS := {
	"m": ["great hall", ["wood_floor"]], "x": ["workroom", ["wood_floor"]], "n": ["sleeping room", ["wood_floor"]],
	"h": ["hall", ["hall_tiles", "wood_floor"]], "k": ["kitchen", ["checker", "vinyl", "linoleum"]], "e": ["kitchen diner", ["checker", "hall_tiles", "linoleum"]],
	"d": ["dining room", ["parquet", "wood_floor"]], "l": ["living room", ["wood_floor", "parquet"]], "b": ["bedroom", ["bedroom_carpet", "wood_floor", "carpet"]],
	"c": ["kids' room", ["kids_carpet", "wood_floor"]], "t": ["bathroom", ["bathroom"]], "u": ["laundry", ["bathroom", "vinyl"]], "g": ["garage", ["concrete"]],
	"p": ["terrace", ["terrace", "deck"]], "a": ["parlour", ["parquet"]], "o": ["study", ["wood_floor", "parquet"]],
	"f": ["bedroom", ["wood_floor"]], "j": ["billiard room", ["parquet"]], "s": ["studio", ["wood_floor"]], "z": ["playroom", ["wood_floor"]],
}
const STEPS := {"8": Vector2.UP, "6": Vector2.RIGHT, "4": Vector2.LEFT, "2": Vector2.DOWN, ">": Vector2.RIGHT}
const GARAGE := [
	"####ww#####",
	"#ggggggggg#",
	"#ggggggggg#",
	"#ggggggggg#",
	"#ggggggggg#",
	"+ggggggggg#",
	"+ggggggggg#",
	"#ggggggggg#",
	"#ggggggggg#",
	"###DDDDD###"]
const SHED := [
	"WWWWWWWWW",
	"WsssssssW",
	"WsssssssW",
	"wsssssssW",
	"wsssssssW",
	"WsssssssW",
	"WWWW++WWW"]
## The colours the houses are painted in.
const PAINTS := [Color(0.86, 0.84, 0.76), Color(0.5, 0.62, 0.76), Color(0.84, 0.72, 0.42), Color(0.72, 0.42, 0.36), Color(0.56, 0.7, 0.54), Color(0.78, 0.62, 0.7),
	Color(0.62, 0.6, 0.58), Color(0.42, 0.56, 0.58)]
const COUNTERS := ["counter_sink", "counter_stove", "counter_board", "counter_toaster", "counter_microwave"]
const SOFAS := ["green", "rust", "grey"]
## What no rug lies under.
const NO_RUG := [WallKind.BRICK, WallKind.LOG_WALL, WallKind.INTERIOR, WallKind.RAILING, WallKind.STAIRS, WallKind.WINDOW, WallKind.AIR]
const LAWN := Color(0.15, 0.18, 0.14)
const WARM := Color(1.0, 0.8, 0.52)
const WHITE := Color(0.92, 0.95, 1.0)
const STREET_LIGHT := Color(1.0, 0.76, 0.42)


## A piece of the map seen from its street: `size` cells, its front at the bottom; turned
## `turns` quarters (0 faces south, 1 west, 2 north, 3 east) and mirrored, it lies at `origin`.
class Frame extends RefCounted:
	var origin := Vector2i.ZERO
	var size := Vector2i.ZERO ## As seen from the street.
	var turns := 0
	var mirror := false

	func _init(where: Vector2i, how_big: Vector2i, turned: int, mirrored := false) -> void:
		origin = where
		size = how_big
		turns = turned
		mirror = mirrored

	## The point `at` (cells) on the map.
	func point(at: Vector2) -> Vector2:
		var box := size
		if mirror:
			at.x = box.x - at.x
		for k in turns:
			at = Vector2(box.y - at.y, at.x)
			box = Vector2i(box.y, box.x)
		return Vector2(origin) + at

	func cell(at: Vector2i) -> Vector2i:
		return Vector2i(point(Vector2(at) + Vector2(0.5, 0.5)).floor())

	func rect(area: Rect2i) -> Rect2i:
		var a := point(Vector2(area.position))
		var b := point(Vector2(area.end))
		return Rect2i(Vector2i(a.min(b).round()), Vector2i((b - a).abs().round()))

	func way(direction: Vector2) -> Vector2i:
		return Vector2i((point(direction) - point(Vector2.ZERO)).round())

	## The rotation on the map of a thing turned `turn` here.
	func turned(turn: float) -> float:
		return (-turn if mirror else turn) + turns * PI / 2.0

	## A frame inside this one, for something `how_big` with its top left corner at `at`.
	func inside(at: Vector2i, how_big: Vector2i, mirrored := false) -> Frame:
		var spot := rect(Rect2i(at, how_big))
		return Frame.new(spot.position, how_big, turns, mirror != mirrored)


## A room of a house on the map.
class Room extends RefCounted:
	var letter := ""
	var area := Rect2i()
	var level := 0
	var house: Dictionary = {}


var _houses := 0
var _basement_done := false
var _basement_in_shack := false
var _cellar_done := false
var _generators_below := 0 ## Those that will stand on other floors than the ground.
var _before_doors := {} ## Cell kept free before a doorway -> how far from it (1 or 2).
var _requests := {} ## level request -> what _finish_level() needs
var _pallets_wanted := 1.0
var _mazes_left: Array = [] ## The names of those (MazeTiles) this map has not had yet.
var _maze_middles: Array[Vector2] = [] ## (cells)
var _last_slanted := false
var _kept_for_mazes: Array[Vector2i] = [] ## Cells nothing is strewn on.
var _generator_places: Array[Dictionary] = [] ## {rect} on the cells or {at, turn} at 45 degrees.
var _hook_places: Array[Dictionary] = [] ## {cell} or {at, turn}.
var _roads: Array[Rect2i] = [] ## Without their pavements.
var _blocked: Array[Rect2i] = [] ## The streets: nothing is put there later.


func build(c: MapCanvas, preset: Dictionary) -> void:
	layout = preset
	MapGenerator.ground_colors = [LAWN, LAWN, LAWN]
	many_fences = true
	_pallets_wanted = [0.4, 1.0, 1.7][option("pallets", Amount.NORMAL)]
	_basement_in_shack = c.chance(SHACK_BASEMENT)
	_basement_done = _basement_in_shack # (then no house takes it)
	_pavement = PAVEMENTS[posmod(hash([c.rng.seed, "pavement"]), PAVEMENTS.size())]
	var size := Vector2i(MapGenerator.width, MapGenerator.height)
	var blocks: Array = [] # [area, sides that lie on a street (directions, the most important first)]
	var streets := _streets(c, size, blocks)
	for attempt in 12: # (other streets, if none of the shapes would suit these)
		if cut_out(c, _spares_streets.bind(streets), attempt):
			break
		blocks.clear()
		streets = _streets(c, size, blocks)
	if not MapGenerator.outside.is_empty():
		blocks = _blocks_left(blocks, streets)
	for street: Array in streets:
		if _is_bend(street):
			MapGenerator.surfaces.append({"rect": street[0], "kind": "bend", "axis": street[2], "picture": _pavement})
		else:
			_pave(street[0], street[1])
		_blocked.append(street[0])
	for street: Array in streets:
		if not _is_bend(street):
			_lay_road(street, streets)
	for street: Array in streets:
		if not _is_bend(street):
			_along_street(c, street[0], street[1], streets)
	var plots: Array[Frame] = []
	var rest: Array[Rect2i] = []
	for block: Array in blocks:
		_share_out(c, block[0], block[1], plots, rest)
	c.shuffle(plots)
	var wanted := maxi(roundi(plots.size() * HOUSE_SHARE), mini(plots.size(), 4))
	if rest.is_empty() and plots.size() > 1: # (the shack needs a place too)
		wanted = mini(wanted, plots.size() - 1)
	var kinds := _kinds_of_houses(c, wanted)
	var others: Array[Frame] = []
	for plot in plots:
		var kind := ""
		for k in kinds.size():
			if (HOUSES[kinds[k]]["rows"][0] as String).length() + 2 <= plot.size.x:
				kind = kinds.pop_at(k)
				break
		if kind != "":
			_plot(c, plot, kind)
		else:
			others.append(plot)
	# The shack stands on common ground, not on the park if there is more of it.
	if not others.is_empty() and (others.size() > 1 or rest.is_empty()):
		var plot: Frame = others.pop_back()
		_shack_ground(c, plot.rect(Rect2i(Vector2i.ZERO, plot.size)))
	elif not rest.is_empty():
		var roomy: Array[Rect2i] = rest.filter(func(area: Rect2i) -> bool: return mini(area.size.x, area.size.y) > STREET)
		var ground: Rect2i = (rest if roomy.is_empty() else roomy)[-1].grow(-1)
		_shack(c, ground.grow(-2), "#")
		_maze(c, ground)
	var park := true # (the first: the map's landmark)
	for plot in others:
		_common(c, plot.rect(Rect2i(Vector2i.ZERO, plot.size)), park)
		park = false
	for area in rest:
		if mini(area.size.x, area.size.y) <= STREET: # (the strip beside a bend)
			_trees(c, area.grow(-2), 4)
			_dress(c, area.grow(-2), 0, 1)
			continue
		var across := maxi(roundi(area.size.x / 40.0), 1)
		var down := maxi(roundi(area.size.y / 40.0), 1)
		for y in down:
			for x in across:
				var part := Rect2i(area.position + Vector2i(area.size.x * x / across, area.size.y * y / down), Vector2i(area.size.x / across, area.size.y / down))
				_common(c, part, park)
				park = false
	_fill_corners(c, size)
	# A lawn with nothing on it where there is room left, not in a corner of the map: one can see and run right across.
	var open: Array = others.map(func(plot: Frame) -> Rect2i: return plot.rect(Rect2i(Vector2i.ZERO, plot.size))) + rest
	for area: Rect2i in open:
		var corner := (area.position.x < 6 or area.end.x > size.x - 6) and (area.position.y < 6 or area.end.y > size.y - 6)
		if not corner and _meadow(c, area.grow(-2).intersection(Rect2i(Vector2i.ZERO, size).grow(-8)), LAWN_SIZES):
			break
	for street in _blocked:
		_reserve(c, street)
	_some_hill(c)
	_fill_wastes(c)
	_top_up_pallets(c, PALLETS_A_TILE)
	_thin_vaults(c)
	var tiles := MapLayouts.tiles_by_kind(layout)
	place_by_match(c)
	place_objectives(c, tiles)
	ensure_basement(c, tiles)


const CORNER := 42 ## Cells: how much of a corner of the map is looked at, and
const CORNER_FULL := 0.28 ## how much of it is to be taken by something.


## The corners of the map lie far from the streets: where one is bare, it gets a shed, a pavilion,
## a playground and the like, until it is as full as the rest.
func _fill_corners(c: MapCanvas, size: Vector2i) -> void:
	for street in _blocked: # (the streets stay as they are)
		_reserve(c, street)
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var area := Rect2i((size - Vector2i.ONE * CORNER) * corner, Vector2i.ONE * CORNER).grow(-2)
		if MapShape.share(area) < 0.7:
			continue
		var ideas := ["maze", "playground", "beds", "shed", "pavilion", "flowers", "yard"]
		c.shuffle(ideas)
		for idea: String in ideas:
			if _taken(c, area) >= CORNER_FULL:
				break
			match idea:
				"maze":
					if not _maze_middles.any(func(other: Vector2) -> bool: return other.distance_to(area.get_center()) < 45.0):
						_maze(c, area)
				"playground":
					for thing: String in ["slide", "swing", "sandbox", "seesaw", "garden_bench"]:
						_drop(c, thing, area)
					_light_post(c, area)
				"beds":
					_vegetable_beds(c, area)
					_drop(c, "compost", area)
				"shed":
					var shed := _free_frame(c, Vector2i(9, 7), area, 2)
					if shed:
						_outhouse(c, shed, SHED)
						_drop(c, "barrel", area)
				"pavilion":
					_gazebo(c, area)
					_drop(c, "garden_bench", area)
				"flowers":
					for k in 4:
						_flowers(c, area)
				"yard":
					_drop(c, "picnic_table", area)
					_drop(c, "grill", area)
					_drop(c, _some_car(c), area)
					_trees(c, area, 3)


## How much of `area` is built on, kept for something or furnished (0..1).
static func _taken(c: MapCanvas, area: Rect2i) -> float:
	var cells := MapPieces.rect_cells(area)
	return cells.filter(func(cell: Vector2i) -> bool: return not c.is_free(cell) or c.kept_clear.has(cell) or MapGenerator.floors.any(func(floor_here: Dictionary) -> bool: return floor_here["rect"].has_point(cell))).size() / float(cells.size())


const BETWEEN_MEADOWS := 10 ## Cells: there is some cover between two open spaces.
const LAWN_SIZES := [Vector2i(24, 18), Vector2i(22, 17), Vector2i(18, 15)]


## Keeps an open space free, the biggest of `sizes` (cells) that has room in `area`: whatever comes
## later stays out of it, so nothing there is in the way or hides anyone. Round at its corners.
func _meadow(c: MapCanvas, area: Rect2i, sizes: Array) -> bool:
	for size: Vector2i in sizes:
		var spot := c.find_spot(size if c.chance(0.5) else Vector2i(size.y, size.x), area, 0, 60)
		if spot.has_area() and not MapGenerator.meadows.any(func(other: Rect2i) -> bool: return other.grow(BETWEEN_MEADOWS).intersects(spot)):
			for cell in meadow_cells(spot):
				c.kept_clear[cell] = true
			MapGenerator.meadows.append(spot)
			return true
	return false


static func meadow_cells(spot: Rect2i) -> Array:
	var half := Vector2(spot.size) / 2.0
	return MapPieces.rect_cells(spot).filter(func(cell: Vector2i) -> bool:
		var from := (Vector2(cell - spot.position) + Vector2(0.5, 0.5) - half) / half
		return pow(absf(from.x), 3.0) + pow(absf(from.y), 3.0) <= 1.0)


const WASTE := 10.5 ## Cells: where the nearest thing is farther than this, something is put.


## How far each cell of the ground floor is from the nearest thing or wall, row by row (cells).
static func emptiness(grid: PackedByteArray, size: Vector2i) -> PackedFloat32Array:
	var far := PackedFloat32Array()
	far.resize(size.x * size.y)
	for y in size.y:
		for x in size.x:
			far[y * size.x + x] = 999.0 if grid[MapGenerator.index(x, y)] & WallKind.KIND_MASK == WallKind.EMPTY else 0.0
	for back in [false, true]: # (there and back, each cell from those already done)
		LoadTick.tick()
		var one := -1 if back else 1
		for row in size.y:
			var y := size.y - 1 - row if back else row
			for column in size.x:
				var x := size.x - 1 - column if back else column
				var i := y * size.x + x
				var least := far[i]
				if least <= 1.0:
					continue
				var beside := x - one
				var above := y - one
				if beside >= 0 and beside < size.x:
					least = minf(least, far[i - one] + 1.0)
				if above >= 0 and above < size.y:
					var over := above * size.x + x
					least = minf(least, far[over] + 1.0)
					if beside >= 0 and beside < size.x:
						least = minf(least, far[over - one] + 1.414)
					if x + one >= 0 and x + one < size.x:
						least = minf(least, far[over + one] + 1.414)
				far[i] = least
	return far


## Puts something wherever one would stand with nothing in sight.
func _fill_wastes(c: MapCanvas) -> void:
	var size := Vector2i(MapGenerator.width, MapGenerator.height) # (ground_size is that of the last map until this one is done)
	for round in 5: # (what did not fit the first time)
		var far := emptiness(c.grid, size)
		var bare: Array[Vector2i] = []
		for y in size.y:
			for x in size.x:
				if far[y * size.x + x] > WASTE + (1.0 if round >= 2 else 0.0):
					bare.append(Vector2i(x, y))
		if bare.is_empty():
			return
		bare.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return far[a.y * size.x + a.x] > far[b.y * size.x + b.x])
		var done: Array[Vector2i] = []
		for cell in bare:
			if not done.any(func(other: Vector2i) -> bool: return Vector2(other).distance_to(cell) < WASTE):
				done.append(cell)
				if round >= 2: # (the nearest place there is, for a tree or a stone)
					_plug(c, cell)
					continue
				var reach := 10 if round == 0 else 5
				_fill_waste(c, Rect2i(cell - Vector2i(reach, reach), Vector2i.ONE * reach * 2).intersection(Rect2i(Vector2i.ZERO, size).grow(-3)), round)


func _plug(c: MapCanvas, middle: Vector2i) -> void:
	var places := MapPieces.rect_cells(Rect2i(middle - Vector2i.ONE * 11, Vector2i.ONE * 22).intersection(Rect2i(3, 3, MapGenerator.width - 8, MapGenerator.height - 8)))
	places.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
	for cell in places:
		var spot := Rect2i(cell, Vector2i(2, 2))
		if c.is_empty(spot.grow(1)):
			if c.chance(0.5):
				_rock(c, spot.size, spot, WallKind.LOW_ROCK)
			else:
				c.place_rect(spot.size, spot, WallKind.TREE, 1)
			if not c.is_empty(spot): # (or it did not fit there after all)
				return


func _fill_waste(c: MapCanvas, area: Rect2i, round: int) -> void:
	match c.rng.randi_range(0, 3) if round == 0 else 4:
		0:
			_gym(c, area)
		1:
			_filler_pallets(c, area, 1.0)
		2:
			_drop(c, c.pick(["picnic_table", "sandbox", "garden_bench"]), area)
			_trees(c, area, 1)
		3:
			_heap(c, area)
		_:
			_trees(c, area, 1)


## Every map has a hill, if only in a garden (unless the host wants few).
func _some_hill(c: MapCanvas) -> void:
	if option("hills", Amount.NORMAL) == Amount.FEW or _count(c, WallKind.HILL_TOP) > 0:
		return
	var size := Vector2i(MapGenerator.width, MapGenerator.height) # (ground_size is that of the last map until this one is done)
	for attempt in 40:
		if _structure(c, c.pick(TILE_SCENES["hill"]), Rect2i(c.rng.randi_range(2, size.x - 42), c.rng.randi_range(2, size.y - 42), 40, 40), 1):
			return


# --- Streets -------------------------------------------------------------------------------

## The streets of a map `size` big, turned to any side: [area with the pavements, direction] each, and
## for a bend [its square, no direction, which corner of it (-1 or 1 each) it goes round]; what lies
## between them goes to `blocks`.
func _streets(c: MapCanvas, size: Vector2i, blocks: Array) -> Array:
	var turns := c.rng.randi_range(0, 3)
	var frame := Frame.new(Vector2i.ZERO, size if turns % 2 == 0 else Vector2i(size.y, size.x), turns, c.chance(0.5))
	var streets := _plan_streets(c, frame.size, blocks)
	for block: Array in blocks:
		block[0] = frame.rect(block[0])
		block[1] = (block[1] as Array).map(func(side: Vector2i) -> Vector2i: return frame.way(Vector2(side)))
	for street: Array in streets:
		street[0] = frame.rect(street[0])
		if _is_bend(street):
			street[2] = frame.way(Vector2(street[2]))
		else:
			street[1] = frame.way(Vector2(street[1])).abs()
	return streets


## True if a shape without `gone` (half tiles) leaves every street its full width, wherever it leaves it, and most
## of its length; the bends stay.
static func _spares_streets(gone: Dictionary, streets: Array) -> bool:
	var is_gone := func(cell: Vector2i) -> bool: return gone.has(cell / HALF_TILE)
	for street: Array in streets:
		var rect: Rect2i = street[0]
		if _is_bend(street):
			if MapPieces.rect_cells(rect).any(is_gone):
				return false
			continue
		var along: Vector2i = street[1]
		var side := Vector2i(along.y, along.x)
		var length := rect.size.x if along.x != 0 else rect.size.y
		var open := 0
		for k in length:
			var first: Vector2i = rect.position + along * k
			var lost: bool = is_gone.call(first)
			for beside in range(1, STREET):
				if is_gone.call(first + side * beside) != lost:
					return false
			open += 0 if lost else 1
		if open < length * 0.6:
			return false
	return true


## The blocks between the streets without what is outside the map: in parts, each with the streets it still lies on.
static func _blocks_left(blocks: Array, streets: Array) -> Array:
	var left: Array = []
	for block: Array in blocks:
		for part in MapShape.parts(block[0]):
			var sides: Array = (block[1] as Array).filter(func(way: Vector2i) -> bool:
				var before := Rect2i(part.position + way, part.size) # (its cells and those just outside it on that side)
				return streets.any(func(street: Array) -> bool:
					var shared: Rect2i = before.intersection(street[0])
					return shared.has_area() and MapShape.share(shared) == 1.0 and maxi(shared.size.x, shared.size.y) >= (part.size.x if way.y != 0 else part.size.y) - 1))
			left.append([part, sides])
	return left


static func _is_bend(street: Array) -> bool:
	return street[1] == Vector2i.ZERO


## The same with the main street lying across.
func _plan_streets(c: MapCanvas, size: Vector2i, blocks: Array) -> Array:
	var y := (size.y - STREET) / 2 + (c.rng.randi_range(-6, 6) if size.y >= 180 else 0)
	var x := (size.x - STREET) / 2 + c.rng.randi_range(-10, 10)
	var kinds := {"straight": 1.0}
	if mini(size.x, size.y) >= 150:
		kinds = {"straight": 0.6, "junction": 1.5, "bend": 1.2, "crossing": 0.8}
	if size.y >= 220:
		kinds = {"two": 1.6, "crossing": 1.0}
	var across := Vector2i.RIGHT
	var down := Vector2i.DOWN
	match c.pick_weighted(kinds):
		"junction", "crossing" when size.x < 150:
			pass
		"junction":
			var below := c.chance(0.5)
			var other := Rect2i(0, y + STREET, size.x, size.y - y - STREET) if below else Rect2i(0, 0, size.x, y)
			blocks.append([Rect2i(0, 0, size.x, y), [Vector2i.DOWN]] if below else [Rect2i(0, y + STREET, size.x, size.y - y - STREET), [Vector2i.UP]])
			var face := Vector2i.UP if below else Vector2i.DOWN
			blocks.append([Rect2i(0, other.position.y, x, other.size.y), [face, Vector2i.RIGHT]])
			blocks.append([Rect2i(x + STREET, other.position.y, size.x - x - STREET, other.size.y), [face, Vector2i.LEFT]])
			return [[Rect2i(0, y, size.x, STREET), across], [Rect2i(x, other.position.y, STREET, other.size.y), down]]
		"crossing":
			for part: Array in [[0, y, Vector2i.DOWN], [y + STREET, size.y - y - STREET, Vector2i.UP]]:
				blocks.append([Rect2i(0, part[0], x, part[1]), [part[2], Vector2i.RIGHT]])
				blocks.append([Rect2i(x + STREET, part[0], size.x - x - STREET, part[1]), [part[2], Vector2i.LEFT]])
			return [[Rect2i(0, y, size.x, STREET), across], [Rect2i(x, 0, STREET, y), down], [Rect2i(x, y + STREET, STREET, size.y - y - STREET), down]]
		"bend": # from the left to the middle, then down
			blocks.append([Rect2i(0, 0, x, y), [Vector2i.DOWN]])
			blocks.append([Rect2i(0, y + STREET, x, size.y - y - STREET), [Vector2i.UP, Vector2i.RIGHT]])
			blocks.append([Rect2i(x + STREET, y, size.x - x - STREET, STREET), []])
			blocks.append([Rect2i(x, 0, size.x - x, y), []])
			blocks.append([Rect2i(x + STREET, y + STREET, size.x - x - STREET, size.y - y - STREET), [Vector2i.LEFT]])
			return [[Rect2i(0, y, x, STREET), across], [Rect2i(x, y, STREET, STREET), Vector2i.ZERO, Vector2i(-1, 1)],
				[Rect2i(x, y + STREET, STREET, size.y - y - STREET), down]]
		"two": # with a street between them
			var top := size.y / 4 - STREET / 2 - 2
			var low := size.y - size.y / 4 - STREET / 2 + 2
			blocks.append([Rect2i(0, 0, size.x, top), [Vector2i.DOWN]])
			blocks.append([Rect2i(0, low + STREET, size.x, size.y - low - STREET), [Vector2i.UP]])
			var middle := low - top - STREET
			for part: Array in [[0, x], [x + STREET, size.x - x - STREET]]:
				blocks.append([Rect2i(part[0], top + STREET, part[1], middle / 2), [Vector2i.UP]])
				blocks.append([Rect2i(part[0], top + STREET + middle / 2, part[1], middle - middle / 2), [Vector2i.DOWN]])
			return [[Rect2i(0, top, size.x, STREET), across], [Rect2i(0, low, size.x, STREET), across], [Rect2i(x, top + STREET, STREET, middle), down]]
	blocks.append([Rect2i(0, 0, size.x, y), [Vector2i.DOWN]])
	blocks.append([Rect2i(0, y + STREET, size.x, size.y - y - STREET), [Vector2i.UP]])
	return [[Rect2i(0, y, size.x, STREET), across]]


static func _road_of(street: Rect2i, along: Vector2i) -> Rect2i:
	var side := Vector2i(along.y, along.x) * PAVEMENT
	return Rect2i(street.position + side, street.size - side * 2)


## The road of a street: over the pavement of one it runs into, and its dashes go on from a bend's.
func _lay_road(street: Array, streets: Array) -> void:
	var along: Vector2i = street[1]
	var road := _road_of(street[0], along)
	var length := road.size.x if along.x != 0 else road.size.y
	var dash := 0.0
	for other: Array in streets:
		if other[0] == street[0]:
			continue
		var before: bool = (other[0] as Rect2i).has_point(road.position - along)
		if not before and not (other[0] as Rect2i).has_point(road.end - Vector2i.ONE + along):
			continue
		if _is_bend(other):
			dash = 1.0 if before else fposmod(length - 3.0, 4.0)
		else:
			road = road.merge(Rect2i(road.position + along * (-PAVEMENT if before else PAVEMENT), road.size))
	MapGenerator.surfaces.append({"rect": road, "kind": "road", "axis": along, "dash": dash})
	_roads.append(road)


## The pavements of a street; where another joins, the road goes over them afterwards.
func _pave(street: Rect2i, along: Vector2i) -> void:
	MapGenerator.surfaces.append({"rect": street, "kind": "sidewalk", "axis": along, "picture": _pavement})


## Lamps, cars and the little things along a street.
func _along_street(c: MapCanvas, street: Rect2i, along: Vector2i, streets: Array) -> void:
	var side := Vector2i(along.y, along.x)
	var length := street.size.x if along.x != 0 else street.size.y
	var clear := func(rect: Rect2i) -> bool: # (not where another street comes in, nor on something)
		return c.is_empty(rect) and MapGenerator.is_inside(rect.position) and MapGenerator.is_inside(rect.end - Vector2i.ONE) \
			and streets.all(func(other: Array) -> bool: return other[0] == street or not other[0].grow(3).intersects(rect))
	# The lamps, on both sides in turns, over the kerb.
	var at := c.rng.randi_range(4, 8)
	var last := length - c.rng.randi_range(5, 8) # (one near each end)
	var left := c.chance(0.5)
	while at <= last:
		for nudge: int in [0, 2, -2, 4]: # (where a drive comes in, a little further)
			var middle := Vector2(street.position) + Vector2(along) * (at + nudge + 0.5) + Vector2(side) * (2.0 if left else STREET - 2.0)
			var spot := Rect2i(Vector2i((middle - Vector2(0.5, 0.5)).floor()), Vector2i.ONE)
			if clear.call(spot.grow(1)):
				var out := Vector2(side) * (1.0 if left else -1.0)
				MapGenerator.add_thing(c, "street_lamp", middle * Rules.CELL_SIZE, Vector2.DOWN.angle_to(out))
				_light(middle + out * 0.6, STREET_LIGHT, "street", c)
				break
		at = last if at < last and at + 23 > last else at + c.rng.randi_range(17, 23)
		left = not left
	# Cars along the kerbs, now and then one left askew.
	at = c.rng.randi_range(4, 16)
	while at < length - 9:
		var on_left := c.chance(0.5)
		var look := _some_car(c)
		var size := SpriteBank.thing_size(look)
		var middle := Vector2(street.position) + Vector2(along) * (at + size.y / 2.0) + Vector2(side) * (PAVEMENT + 1.5 if on_left else STREET - PAVEMENT - 1.5)
		var turn := Vector2.DOWN.angle_to(Vector2(along)) + (PI if on_left else 0.0)
		var span := Vector2(along) * size.y + Vector2(side) * size.x
		if c.chance(0.18): # across the road
			middle = Vector2(street.position) + Vector2(along) * (at + 4.0) + Vector2(side) * (STREET / 2.0 + c.rng.randi_range(-1, 1))
			turn += PI / 4.0 * (1.0 if c.chance(0.5) else -1.0)
			span = Vector2.ONE * 7.0
		if clear.call(Rect2i(Vector2i((middle - span / 2.0).floor()), Vector2i(span.ceil())).grow(1)):
			MapGenerator.add_thing(c, look, middle * Rules.CELL_SIZE, turn)
		at += c.rng.randi_range(14, 34)
	for k in maxi(length / 40, 1): # on the pavement, by the gardens
		var look: String = c.pick(["hydrant", "bin_blue", "garden_bench", "bin_green"])
		var size := SpriteBank.thing_size(look)
		var on_left := c.chance(0.5)
		var middle := Vector2(street.position) + Vector2(along) * (c.rng.randi_range(3, length - 5) + size.x / 2.0) + Vector2(side) * (0.5 if on_left else STREET - 0.5)
		var span := Vector2(along) * size.x + Vector2(side) * size.y
		if clear.call(Rect2i(Vector2i((middle - span / 2.0).round()), Vector2i(span.round())).grow(1)):
			MapGenerator.add_thing(c, look, middle * Rules.CELL_SIZE, Vector2.DOWN.angle_to(Vector2(side) * (1.0 if on_left else -1.0)))


func _some_car(c: MapCanvas) -> String:
	var make: String = c.pick(["sedan", "sedan", "hatch", "hatch", "estate", "estate", "pickup", "van", "cabrio"])
	return c.pick(SpriteBank.things(make + "_"))


## Divides a block into plots along its streets; what is left is added to `rest`.
func _share_out(c: MapCanvas, area: Rect2i, sides: Array, plots: Array[Frame], rest: Array[Rect2i]) -> void:
	if mini(area.size.x, area.size.y) < 14:
		return
	if sides.is_empty():
		rest.append(area)
		return
	var front: Vector2i = sides[0]
	var lying := front.y != 0
	var length := area.size.x if lying else area.size.y
	var depth := area.size.y if lying else area.size.x
	if depth < 34 or length < 30:
		_share_out(c, area, sides.slice(1), plots, rest)
		return
	var deep := PLOT_DEPTH if depth - PLOT_DEPTH >= 28 else depth
	var turns: int = {Vector2i.DOWN: 0, Vector2i.LEFT: 1, Vector2i.UP: 2, Vector2i.RIGHT: 3}[front]
	var count := maxi(length / PLOT_WIDTH, 1)
	for k in count:
		var from := length * k / count
		var wide := length * (k + 1) / count - from
		var spot := Rect2i(from, depth - deep if front.y > 0 else 0, wide, deep) if lying else Rect2i(depth - deep if front.x > 0 else 0, from, deep, wide)
		plots.append(Frame.new(area.position + spot.position, Vector2i(wide, deep), turns))
	if deep < depth:
		var left := Rect2i(0, 0 if front.y > 0 else deep, length, depth - deep) if lying else Rect2i(0 if front.x > 0 else deep, 0, depth - deep, length)
		_share_out(c, Rect2i(area.position + left.position, left.size), sides.slice(1), plots, rest)


## Which houses this map gets: at least one with stairs down (the basement is there), the
## others as they come, no kind much more often than another.
func _kinds_of_houses(c: MapCanvas, count: int) -> Array:
	var kinds: Array = ["bungalow"]
	while kinds.size() < count:
		var more := HOUSES.keys()
		c.shuffle(more)
		kinds.append_array(more)
	return kinds.slice(0, count)


## A piece of ground with the shack on it, and what one needs to get there and away.
func _shack_ground(c: MapCanvas, area: Rect2i) -> void:
	_shack(c, area.grow(-2), "#")
	_maze(c, area.grow(-1))
	_filler_pallets(c, area.grow(-2), 1.0)
	_dress(c, area.grow(-2), 0, 1)


## The shack (MazeTiles.SHACK) somewhere in `area`, with walls of `wall` (# bricks, W logs). Null if there is no room.
func _shack(c: MapCanvas, area: Rect2i, wall: String, stairs := true) -> Frame:
	var size := Vector2i(MazeTiles.SHACK[0].length(), MazeTiles.SHACK.size())
	var frame: Frame = null
	for margin: int in [4, 3, 2, 1]:
		frame = _free_frame(c, size, area, margin)
		if frame:
			break
	if frame == null:
		return null
	var plan := _draw_plan(c, frame, MazeTiles.SHACK.map(func(row: String) -> String: return row.replace("#", wall)), false)
	var building := frame.rect(Rect2i(Vector2i.ZERO, size))
	c.mark_indoor(building.grow(-1))
	for cell: Vector2i in plan["doors"]:
		if not WallKind.is_vault(c.get_kind(cell)):
			c.mark_indoor(Rect2i(cell, Vector2i.ONE))
	MapGenerator.floors.append({"rect": building.grow(-1), "kind": "wood_floor", "inside": true, "shack": true})
	if wall == "#":
		MapGenerator.coats.append([building, WEATHERED])
	if stairs and not c.has_basement():
		_basement_done = true
		var shape := _stairs(MapPieces.rect_cells(frame.rect(MazeTiles.SHACK_STAIRS)), frame.way(Vector2.DOWN), building, c)
		c.draw_stairs(shape, Vector2i.ZERO, false)
		c.request_level("basement", building, shape, MapCanvas.basement_footprint(shape))
	c.fill(frame.rect(MazeTiles.SHACK_PALLET), WallKind.PALLET)
	_keep_doors(c, plan["doors"])
	c.fill(frame.rect(MazeTiles.SHACK_LOCKER), WallKind.LOCKER)
	var half: Vector2 = MapPieces.HALF[WallKind.LOCKER] # (across the corner, its back corners at the walls)
	var out := Vector2(-1, 1) * ((half.x + half.y + 1.0) / sqrt(2.0) / Rules.CELL_SIZE)
	MapGenerator.add_free_piece(c, WallKind.LOCKER, frame.point(Vector2(size.x - 1, 1) + out) * Rules.CELL_SIZE, frame.turned(PI / 4.0))
	for at: Vector2 in MazeTiles.SHACK_CARTONS:
		_put(c, frame, "cartons", at)
	_generator_place(frame.rect(MazeTiles.SHACK_GENERATOR))
	_light(Vector2(building.position) + Vector2(building.size) / 2.0 + Vector2(frame.way(Vector2.UP)) * 3.0, WARM, "candle", c)
	_reserve(c, building.grow(2))
	return frame


# --- What is not a plot with a house -----------------------------------------------------------

## Common ground: a park with the map's landmark, or one of the suburb's loops.
func _common(c: MapCanvas, area: Rect2i, park: bool) -> void:
	if mini(area.size.x, area.size.y) < 16:
		_trees(c, area.grow(-2), 3)
		return
	var inner := area.grow(-2)
	if park:
		MapGenerator.surfaces.append({"rect": inner, "kind": "lawn", "axis": Vector2i.ZERO})
		var maze := _maze(c, inner)
		var landmark: String = layout.get("landmark", "fountain")
		match landmark:
			"flower garden":
				_flower_garden(c, inner)
			"kitchen garden":
				_kitchen_garden(c, inner)
			_:
				_structure(c, LANDMARK_SCENES[landmark], inner)
		if not maze:
			_gym(c, inner)
		for k in 2:
			_drop(c, "garden_bench", inner)
		_flowers(c, inner)
		_light_post(c, inner)
		_dress(c, inner, 0, 1)
		_filler_pallets(c, inner, FILLER_PALLET_CHANCE)
		return
	var weights := _tile_weights()
	for gone: String in ["house", "garage", "car park", "wheat field"]: # (fields belong to a farm)
		weights.erase(gone)
	weights.merge({"maze": 6.0, "gym": 1.5, "kitchen garden": 1.0, "flower garden": 1.0})
	if _tiles_built == 0 and option("hills", Amount.NORMAL) != Amount.FEW:
		weights = {"hill": 1.0} # (every map has one)
	_tiles_built += 1
	var kind: String = c.pick_weighted(weights)
	match kind:
		"trees":
			_trees(c, inner, c.rng.randi_range(6, 10))
		"maze":
			if _maze_middles.all(func(other: Vector2) -> bool: return other.distance_to(inner.get_center()) > 40.0):
				_maze(c, inner)
			_gym(c, inner)
		"gym":
			_gym(c, inner)
		"kitchen garden":
			_kitchen_garden(c, inner)
		"flower garden":
			_flower_garden(c, inner)
		_:
			_structure(c, c.pick(TILE_SCENES[kind]), inner)
	_filler_pallets(c, inner, FILLER_PALLET_CHANCE)
	if c.chance(TILE_LOCKER_CHANCE):
		against_wall(c, inner, WallKind.LOCKER)
	_dress(c, inner, 0, 1)


func _path_of(name: String) -> String:
	return super(name)


func _prop(c: MapCanvas, area: Rect2i) -> void:
	if c.chance(0.5):
		super(c, area)
	else:
		_drop(c, c.pick(["garden_bench", "picnic_table", "birdbath", "flower_pots"]), area)


# --- General pieces: walls to run round, with a vault and a pallet (small ones; the big: MazeTiles) --------------------------------------

## # a wall, v a vault, p the gap of a pallet; turned to one of the 8 directions and mirrored at random.
const GYMS := [
	["#####vv#####...",
		"...........#...",
		"...........#...",
		"...........p...",
		"...........p...",
		"...........p...",
		"...........#...",
		"...#########..."],
	["###vv####ppp###",
		".......#.......",
		".......#.......",
		".......#.......",
		".......#.......",
		".......#......."],
	["#####vv####......",
		"..........#......",
		"..........#......",
		"..........#......",
		"..........p......",
		"..........p......",
		"..........p......",
		"..........#######"],
	["####vv####",
		"#........#",
		"#........#",
		"#........p",
		"#........p",
		"#........p",
		"#........#",
		"###....###"],
	["###ppp######....",
		"................",
		"................",
		"................",
		"................",
		"....#####vv#####"],
	["####vv######ppp####",
		"#.................#",
		"#.................#",
		"#.................#"],
	["#######ppp###",
		"#............",
		"#............",
		"v............",
		"v............",
		"#............",
		"#............",
		"#............"],
	["......#......",
		"......#......",
		"......#......",
		"###ppp##vv###",
		".#...........",
		".#...........",
		".#..........."],
]
const PALLETS_A_TILE := 1.1
const SLANTED_GYMS := 0.4
const GENERATORS_IN_LOOPS := 3 ## At most.


## Wall -> how often the general pieces are built of it.
func _gym_walls() -> Dictionary:
	return {WallKind.WOOD_FENCE: 3.0, WallKind.BRICK: 1.2}


func _gym(c: MapCanvas, area: Rect2i) -> bool:
	var rows: Array = c.pick(GYMS)
	if c.chance(0.6): # (only its pallet: vaults are rare)
		rows = rows.map(func(row: String) -> String: return row.replace("v", "#"))
	return _loop(c, rows, area, 3)


## One of the big loops (MazeTiles), each kind once before any comes again; what is strewn about
## later stays out of it. False if there is no room.
func _maze(c: MapCanvas, area: Rect2i) -> bool:
	if _mazes_left.is_empty():
		_mazes_left = MazeTiles.TILES.keys()
		c.shuffle(_mazes_left)
	if not _loop(c, MazeTiles.TILES[_mazes_left[-1]], area, 1, MazeTiles.SLANTED.get(_mazes_left[-1], []), MazeTiles.CORNER_LOCKERS.get(_mazes_left[-1], [])):
		return false
	MapGenerator.mazes.append(_mazes_left.pop_back())
	var middle := Vector2(_last_spot.position) + Vector2(_last_spot.size) / 2.0
	_maze_middles.append(middle)
	for cell in MapPieces.rect_cells(_last_spot):
		var from := (Vector2(cell) + Vector2(0.5, 0.5) - middle).abs()
		if (not _last_slanted or from.x + from.y < _last_spot.size.x / 2.0) and not c.kept_clear.has(cell):
			c.kept_clear[cell] = true
			_kept_for_mazes.append(cell)
	return true


## Builds `rows` (see MazeTiles, `slanted` its walls at 45 degrees, `corners` its lockers across a corner) somewhere in `area`; `_last_spot` is where.
func _loop(c: MapCanvas, rows: Array, area: Rect2i, margin: int, slanted := [], corners := []) -> bool:
	if option("pallets", Amount.NORMAL) == Amount.FEW and c.chance(0.5):
		rows = rows.map(func(row: String) -> String: return row.replace("p", "."))
	var size := Vector2i(rows[0].length(), rows.size())
	var turns := c.rng.randi_range(0, 3)
	_last_slanted = c.chance(SLANTED_GYMS) and _slanted_loop(c, rows, area, slanted, corners)
	if _last_slanted:
		return true
	var spot := c.find_spot(size if turns % 2 == 0 else Vector2i(size.y, size.x), area, margin, 60)
	if not spot.has_area():
		return false
	_last_spot = spot
	var frame := Frame.new(spot.position, size, turns, c.chance(0.5))
	var wall: int = c.pick_weighted(_gym_walls())
	var kinds := {"#": wall, "v": WallKind.FENCE_VAULT if wall == WallKind.WOOD_FENCE else WallKind.WINDOW, "p": WallKind.PALLET, "L": WallKind.LOCKER}
	for y in size.y:
		for x in size.x:
			var key: String = rows[y][x]
			if key == "g" and rows[y][x - 1] != "g" and rows[y - 1][x] != "g":
				_generator_place(frame.rect(Rect2i(x, y, 2, 2)))
			if key == "h":
				_hook_places.append({"cell": frame.cell(Vector2i(x, y))})
			if not kinds.has(key):
				continue
			var cell := frame.cell(Vector2i(x, y))
			c.set_kind(cell, kinds[key])
			if key in ["v", "p"]:
				var lying: bool = x + 1 < size.x and rows[y][x + 1] == key or x > 0 and rows[y][x - 1] == key
				c.keep_clear(NavGrid.center_of(cell), Vector2(frame.way(Vector2.RIGHT if lying else Vector2.DOWN)), Rules.CELL_SIZE / 2.0)
	for line: Array in slanted:
		var step: Vector2i = (line[1] - line[0]).sign()
		for k in absi(line[1].x - line[0].x) + 1:
			var cell := frame.cell(line[0] + step * k)
			if c.is_free(cell):
				c.set_kind(cell, wall, true)
	for corner: Array in corners:
		MapGenerator.add_free_piece(c, WallKind.LOCKER, frame.point(MazeTiles.corner_locker(corner, wall)) * Rules.CELL_SIZE, frame.turned(Vector2.DOWN.angle_to(corner[1])))
	return true


## The same at 45 degrees; false if there is no room for it.
func _slanted_loop(c: MapCanvas, rows: Array, area: Rect2i, slanted: Array, corners: Array) -> bool:
	var wall: int = c.pick_weighted(_gym_walls())
	var names := {"p": "pallet", "v": "fence gap" if wall == WallKind.WOOD_FENCE else "window"}
	var scene := MapScene.new()
	c.scene_nodes.append(scene)
	scene.size_cells = Vector2i(rows[0].length(), rows.size())
	var at := func(cell: Vector2i) -> Vector2: return (Vector2(cell) + Vector2(0.5, 0.5)) * Rules.CELL_SIZE
	var key := func(cell: Vector2i) -> String:
		return rows[cell.y][cell.x] if Rect2i(Vector2i.ZERO, scene.size_cells).has_point(cell) else "."
	var built := func(cell: Vector2i) -> bool: return key.call(cell) in ["#", "v", "p"]
	for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		for cell in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, scene.size_cells)):
			if not built.call(cell) or built.call(cell - along) or not built.call(cell + along):
				continue
			var last := cell
			while built.call(last + along):
				last += along
			var line := MapWall.new()
			line.kind = MapScene.KINDS.find_key(wall)
			line.points = PackedVector2Array([at.call(cell), at.call(last)])
			scene.add_child(line)
			var first := cell # of an opening
			while first != last + along:
				var what: String = key.call(first)
				var end := first
				while key.call(end + along) == what and end != last:
					end += along
				if names.has(what) and end != first:
					var piece := MapPiece.new()
					piece.kind = names[what]
					piece.exact = true
					piece.position = (at.call(first) + at.call(end)) / 2.0
					piece.rotation = 0.0 if along.x != 0 else PI / 2.0
					scene.add_child(piece)
				first = end + along
	for ends: Array in slanted:
		var line := MapWall.new()
		line.kind = MapScene.KINDS.find_key(wall)
		line.points = PackedVector2Array([at.call(ends[0]), at.call(ends[1])])
		scene.add_child(line)
	var places: Array[MapPiece] = [] # (of generators and hooks)
	for cell in MapPieces.rect_cells(Rect2i(Vector2i.ZERO, scene.size_cells)):
		var what: String = key.call(cell)
		if what not in ["g", "L", "h"]:
			continue
		var before := 0 # (lockers side by side: every second cell begins one)
		for way: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
			var other := cell + way
			while key.call(other) == what:
				before += 1
				other += way
		if before % 2 == 1 or what == "g" and key.call(cell + Vector2i.UP) == what:
			continue
		var piece := MapPiece.new()
		piece.exact = true
		if what == "g":
			piece.kind = "generator"
			piece.position = Vector2(cell + Vector2i.ONE) * Rules.CELL_SIZE
			places.append(piece)
		elif what == "h":
			piece.kind = "hook"
			var wall_side: Vector2i = Vector2i.UP if key.call(cell + Vector2i.UP) == "#" else Vector2i.LEFT
			piece.rotation = 0.0 if wall_side == Vector2i.UP else -PI / 2.0
			piece.position = at.call(cell) + Vector2(wall_side) * (Rules.CELL_SIZE - WallKind.thickness(wall)) / 2.0
			places.append(piece)
		else:
			piece.kind = "locker"
			var lying: bool = key.call(cell + Vector2i.RIGHT) == what
			var back := Vector2.UP if lying else Vector2.RIGHT
			if key.call(cell + Vector2i(back)) != "#":
				back = -back
			piece.rotation = Vector2.UP.angle_to(back)
			piece.position = (at.call(cell) + at.call(cell + (Vector2i.RIGHT if lying else Vector2i.DOWN))) / 2.0 \
				+ back * (Rules.CELL_SIZE * 1.5 - WallKind.thickness(wall) / 2.0 - MapPieces.HALF[WallKind.LOCKER].y - Rules.CELL_SIZE / 2.0)
		scene.add_child(piece)
	for corner: Array in corners:
		var piece := MapPiece.new()
		piece.exact = true
		piece.kind = "locker"
		piece.position = MazeTiles.corner_locker(corner, wall) * Rules.CELL_SIZE
		piece.rotation = Vector2.DOWN.angle_to(corner[1])
		scene.add_child(piece)
	scene.turn(c.rng.randi_range(0, 3), c.chance(0.5))
	scene.tilt(PI / 4.0)
	var spot := c.find_spot(scene.size_cells, area, 1)
	if not spot.has_area():
		return false
	for piece in places: # (only the places)
		(_hook_places if piece.kind == "hook" else _generator_places).append({"at": Vector2(spot.position) * Rules.CELL_SIZE + piece.position, "turn": piece.rotation})
		scene.remove_child(piece)
		piece.free()
	var lockers: Array[MapPiece] = [] # (after the walls, whose cells they take)
	for child in scene.get_children():
		if child is MapPiece and child.kind == "locker":
			lockers.append(child)
			scene.remove_child(child)
	_stamp_structure(c, scene, spot)
	for piece in lockers:
		var middle := Vector2(spot.position) * Rules.CELL_SIZE + piece.position
		_own_cells(c, WallKind.LOCKER, middle, piece.rotation)
		MapGenerator.add_free_piece(c, WallKind.LOCKER, middle, piece.rotation)
		piece.free()
	return true


## Takes the cells of a free piece from the free wall it stands against.
static func _own_cells(c: MapCanvas, kind: int, at: Vector2, turn: float) -> void:
	for cell: Vector2i in MapPieces.free_piece(kind, at, turn)["on"]:
		if MapGenerator.free_wall_cells.has(cell):
			c.set_kind(cell, WallKind.EMPTY)
			MapGenerator.free_wall_cells.erase(cell)
			for wall: Dictionary in MapGenerator.free_walls:
				wall["cells"].erase(cell)


## Remembers that a generator may stand in `rect` (2 x 2 cells).
func _generator_place(rect: Rect2i) -> void:
	_generator_places.append({"rect": rect})


## The big loops have the hooks they need: no other one leans on a wall there.
func against_wall(c: MapCanvas, area: Rect2i, kind: int) -> bool:
	if kind != WallKind.HOOK:
		return super(c, area, kind)
	var kept := _kept_for_mazes.filter(func(cell: Vector2i) -> bool: return not c.kept_clear.has(cell))
	for cell: Vector2i in kept:
		c.kept_clear[cell] = true
	var placed := super(c, area, kind)
	for cell: Vector2i in kept:
		c.kept_clear.erase(cell)
	return placed


## A few generators stand where the loops and the shack have a place for one, the rest anywhere.
func place_objectives(c: MapCanvas, tiles: Dictionary) -> void:
	for cell in _kept_for_mazes:
		c.kept_clear.erase(cell)
	c.shuffle(_generator_places)
	var left := mini(GENERATORS_IN_LOOPS, Rules.GENERATOR_COUNT - MapGenerator.count_generators(c.grid) - _generators_elsewhere())
	for place in _generator_places:
		if left <= 0 or not c.chance(0.6):
			continue
		if place.has("rect"):
			if not MapPieces.rect_cells(place["rect"]).all(func(cell: Vector2i) -> bool: return c.is_free(cell)):
				continue
			c.fill(place["rect"], WallKind.GENERATOR)
		else:
			_own_cells(c, WallKind.GENERATOR, place["at"], place["turn"])
			MapGenerator.add_free_piece(c, WallKind.GENERATOR, place["at"], place["turn"])
		left -= 1
	for place in _hook_places:
		if place.has("cell"):
			if c.is_free(place["cell"]):
				c.set_kind(place["cell"], WallKind.HOOK)
		else:
			_own_cells(c, WallKind.HOOK, place["at"], place["turn"])
			MapGenerator.add_free_piece(c, WallKind.HOOK, place["at"], place["turn"])
	super(c, tiles)


## More loops and fallen pallets wherever there is room, until there are `wanted` pallets a tile.
func _top_up_pallets(c: MapCanvas, wanted: float) -> void:
	var size := Vector2i(layout["rows"][0].length(), layout["rows"].size()) * MapLayouts.TILE_SIZE
	var goal := roundi(wanted * [0.5, 1.0, 1.5][option("pallets", Amount.NORMAL)] * tiles_here())
	for attempt in 180:
		if _pallets(c) >= goal:
			return
		var area := Rect2i(c.rng.randi_range(2, size.x - 34), c.rng.randi_range(2, size.y - 34), 32, 32)
		if attempt % 3 != 0 or not _gym(c, area):
			_structure(c, "filler_pallet", area, 1)


const VAULTS_A_PALLET := 0.65


## Closes vaults in fences and in the walls of loops, until there are clearly fewer than pallets: with a
## vault at every corner the cat never catches anyone. The user's big loops and the houses keep theirs.
func _thin_vaults(c: MapCanvas) -> void:
	var places: Array = [] # [first cell, second cell, what it becomes]
	var vaults := 0
	for y in MapGenerator.height - 1:
		for x in MapGenerator.width - 1:
			var cell := Vector2i(x, y)
			var kind := c.get_kind(cell)
			if kind not in [WallKind.WINDOW, WallKind.FENCE_VAULT]:
				continue
			for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if c.get_kind(cell + along) != kind or c.get_kind(cell - along) == kind:
					continue
				vaults += 1
				var wall := c.get_kind(cell - along)
				var in_a_house := MapGenerator.floors.any(func(floor_here: Dictionary) -> bool: return floor_here.has("inside") and floor_here["rect"].grow(1).has_point(cell))
				if wall in [WallKind.WOOD_FENCE, WallKind.PICKET_FENCE, WallKind.BRICK, WallKind.LOG_WALL, WallKind.INTERIOR] \
						and not in_a_house and not MapGenerator.free_piece_cells.has(cell) and not _in_a_maze(cell):
					places.append([cell, cell + along, wall])
	c.shuffle(places)
	while not places.is_empty() and vaults > _pallets(c) * VAULTS_A_PALLET:
		var place: Array = places.pop_back()
		c.set_kind(place[0], place[2])
		c.set_kind(place[1], place[2])
		vaults -= 1


func _in_a_maze(cell: Vector2i) -> bool:
	return _maze_middles.any(func(middle: Vector2) -> bool: return middle.distance_to(Vector2(cell)) < 13.0)


static func _pallets(c: MapCanvas) -> int:
	return _count(c, WallKind.PALLET) / 3


## Puts the thing `look` with its middle at `at` (cells) of `frame`, turned `turn` there.
static func _put(c: MapCanvas, frame: Frame, look: String, at: Vector2, turn := 0.0) -> void:
	MapGenerator.add_thing(c, look, frame.point(at) * Rules.CELL_SIZE, frame.turned(turn))


## A frame of `size` somewhere free in `area`, turned at random; null if there is no room.
func _free_frame(c: MapCanvas, size: Vector2i, area: Rect2i, margin := 1) -> Frame:
	var turns := c.rng.randi_range(0, 3)
	for attempt in 2:
		var spot := c.find_spot(size if turns % 2 == 0 else Vector2i(size.y, size.x), area, margin, 60)
		if spot.has_area():
			return Frame.new(spot.position, size, turns, c.chance(0.5))
		turns += 1
	return null


## Beds of vegetables in rows, beans on poles, a scarecrow; one may walk (and trample) there.
func _vegetable_beds(c: MapCanvas, area: Rect2i) -> bool:
	for rows: int in [4, 3, 2]:
		var frame := _free_frame(c, Vector2i(16, rows * 4 - 1), area)
		if frame == null:
			continue
		var beans := c.rng.randi_range(0, rows - 1)
		for row in rows:
			var y := row * 4 + 1.0
			for side in 2:
				var x := 3.0 + side * 9.0 + (0.0 if side == 0 else 1.0)
				if row == beans and side == 1:
					_put(c, frame, "bean_poles", Vector2(x, y + 0.5))
				else:
					_put(c, frame, c.pick(["bed_cabbage", "bed_carrot", "bed_tomato", "bed_pumpkin"]), Vector2(x, y))
		_put(c, frame, "scarecrow", Vector2(8.0, (rows - 1) * 2.0 + 1.5) if rows % 2 == 0 else Vector2(8.0, 3.5))
		_reserve(c, frame.rect(Rect2i(Vector2i.ZERO, frame.size)))
		return true
	return false


func _kitchen_garden(c: MapCanvas, area: Rect2i) -> void:
	_vegetable_beds(c, area)
	if mini(area.size.x, area.size.y) > 30:
		_vegetable_beds(c, area)
	var spot := _free_frame(c, Vector2i(9, 7), area, 2)
	if spot:
		_outhouse(c, spot, SHED)
	for look: String in ["compost", "barrel", "garden_bench"]:
		_drop(c, look, area)
	_gym(c, area)


## Four quarters of flower beds round a bird bath, hedges at the corners, benches.
func _flower_garden(c: MapCanvas, area: Rect2i) -> void:
	var frame := _free_frame(c, Vector2i(21, 21), area)
	if frame == null:
		_flowers(c, area)
		return
	for quarter in 4:
		var part := Frame.new(frame.origin, frame.size, quarter)
		for k in 5: # a corner of hedge
			c.set_kind(part.cell(Vector2i(k, 0)), WallKind.HEDGE)
			c.set_kind(part.cell(Vector2i(0, k)), WallKind.HEDGE)
		_put(c, part, c.pick(["flowers_red", "flowers_violet"]), Vector2(5.5, 4.0))
		_put(c, part, "flowers_mixed", Vector2(4.5, 7.5))
		if quarter % 2 == 0:
			_put(c, part, "garden_bench", Vector2(10.5, 1.5))
	_put(c, frame, "birdbath", Vector2(10.5, 10.5))
	_light(frame.point(Vector2(10.5, 12.5)), WARM, "garden", c)
	_put(c, frame, "garden_lamp", Vector2(10.5, 12.5))
	_reserve(c, frame.rect(Rect2i(Vector2i.ZERO, frame.size)))
	_gym(c, area)


# --- A plot --------------------------------------------------------------------------------------

func _plot(c: MapCanvas, plot: Frame, kind: String) -> void:
	var house: Dictionary = HOUSES[kind]
	var rows: Array = house["rows"]
	var size := Vector2i(rows[0].length(), rows.size())
	var front := c.rng.randi_range(6, 8) # how deep the front garden is
	var room := plot.size.x - size.x
	var left := c.rng.randi_range(1, maxi(room - 1, 1))
	var garage := "" # a detached one, with its drive past the house
	if not house.has("garage") and room >= 7 and plot.size.y - size.y - front >= 13 and c.chance(0.55):
		garage = "right" if c.chance(0.5) else "left"
		left = 1 if garage == "right" else room - 1
	elif not house.has("garage") and room >= 7 and c.chance(0.5):
		garage = "none" # (only a drive beside the house)
		left = 1 if c.chance(0.5) else room - 1
	var top := plot.size.y - front - size.y
	var frame := plot.inside(Vector2i(left, top), size, c.chance(0.5) and garage == "")
	if garage == "" and not house.has("garage") and c.chance(0.5):
		frame.mirror = not frame.mirror
	var built := _house_at(c, frame, kind)
	# From the front door to the street.
	var door: Vector2 = frame.point(house["door"])
	var street_y := plot.size.y
	var here := _in(plot, door)
	var steps := Rect2i(roundi(here.x) - 1, top + size.y, 2, front)
	_paint(plot, steps, "garden_path")
	_reserve(c, plot.rect(steps.grow_individual(0, 0, 0, 0)))
	# (Not from the map's own dice: what a drive is made of moves nothing else.)
	var drive_look: String = DRIVES[posmod(hash([plot.origin, "drive"]), DRIVES.size())]
	if house.has("garage"):
		var gate := _in(plot, frame.point(house["garage"]))
		var drive := Rect2i(roundi(gate.x - 2.5), roundi(gate.y) + 1, 5, street_y - roundi(gate.y) - 1)
		_paint(plot, drive, drive_look)
		if c.chance(0.5):
			_car_at(c, plot, Vector2(drive.position.x + 2.5, drive.end.y - 4.0), drive.position.y)
		_reserve(c, plot.rect(drive))
	elif garage != "":
		var on_left := left > 1
		var x := 1 if on_left else plot.size.x - 6
		var back := top + size.y - 9
		if garage != "none":
			var high := GARAGE.size()
			var wide: int = GARAGE[0].length()
			var spot := Vector2i(1 if on_left else plot.size.x - wide - 1, maxi(top - high - 3, 1))
			var shed := plot.inside(spot, Vector2i(wide, high), not on_left)
			if c.is_empty(shed.rect(Rect2i(Vector2i.ZERO, shed.size)).grow(1)):
				_outhouse(c, shed, GARAGE, built["paint"])
				back = spot.y + high
				# (its door looks down the drive)
				var gate := _in(plot, shed.point(Vector2(5.5, high)))
				_paint(plot, Rect2i(mini(x, roundi(gate.x - 2.5)), back, maxi(x + 5, roundi(gate.x + 2.5)) - mini(x, roundi(gate.x - 2.5)), 3), drive_look)
				_reserve(c, plot.rect(Rect2i(roundi(gate.x - 2.5), back, 5, 4)))
		var drive := Rect2i(x, back, 5, street_y - back)
		_paint(plot, drive, drive_look)
		if c.chance(0.75):
			_car_at(c, plot, Vector2(x + 2.5, street_y - 5.0 - c.rng.randi_range(0, 6)), back)
		_reserve(c, plot.rect(drive))
	_front_garden(c, plot, Rect2i(1, top + size.y, plot.size.x - 2, front), here.x)
	_fences(c, plot, top, size.y, garage)
	_back_garden(c, plot, Rect2i(1, 1, plot.size.x - 2, top - 2))


static func _in(frame: Frame, at: Vector2) -> Vector2: ## The point of the map `at` as `frame` sees it.
	at -= Vector2(frame.origin)
	for k in range(frame.turns, 0, -1):
		var high := frame.size.y if k % 2 == 1 else frame.size.x
		at = Vector2(at.y, high - at.x)
	return Vector2(frame.size.x - at.x, at.y) if frame.mirror else at


## A car on a drive that begins at `from` (the garage's door, or the end of the drive): one short enough
## to stand wholly before it.
func _car_at(c: MapCanvas, plot: Frame, middle: Vector2, from: int) -> void:
	var look := ""
	var size := Vector2i.ZERO
	for attempt in 12:
		look = _some_car(c)
		size = SpriteBank.thing_size(look)
		if size.y + 1 <= plot.size.y - from:
			break
	if size.y + 1 > plot.size.y - from:
		return
	middle.y = maxf(middle.y, from + 1 + size.y / 2.0)
	middle.y = minf(middle.y, plot.size.y - size.y / 2.0) + (size.y % 2) * 0.5
	if c.is_empty(plot.rect(Rect2i(Vector2i((middle - Vector2(size) / 2.0).floor()), size + Vector2i(0, 1)))):
		MapGenerator.add_thing(c, look, plot.point(middle) * Rules.CELL_SIZE, plot.turned(0.0 if c.chance(0.6) else PI))


## A floor painted outside, `area` as seen from the street.
const DRIVES := ["driveway", "drive_asphalt", "drive_bricks", "drive_gravel", "drive_cobbles"]
const PAVEMENTS := ["sidewalk_slabs", "sidewalk_bricks"]
var _pavement: String = PAVEMENTS[0] ## The same on the whole map.


func _paint(frame: Frame, area: Rect2i, picture: String) -> void:
	MapGenerator.floors.append({"rect": frame.rect(area).intersection(Rect2i(0, 0, MapGenerator.width, MapGenerator.height)), "kind": picture})


func _reserve(c: MapCanvas, area: Rect2i) -> void:
	for cell in MapPieces.rect_cells(area):
		c.kept_clear[cell] = true


func _front_garden(c: MapCanvas, plot: Frame, area: Rect2i, door: float) -> void:
	# The mailbox by the path.
	var side := 2.5 if c.chance(0.5) else -2.5
	var box := Vector2(roundf(door) + side, plot.size.y - 0.5)
	if c.is_empty(plot.rect(Rect2i(Vector2i(box.floor()), Vector2i.ONE))):
		MapGenerator.add_thing(c, c.pick(SpriteBank.things("mailbox")), plot.point(box) * Rules.CELL_SIZE, plot.turned(0.0))
	if c.chance(0.4): # a short white fence along the street, with a hedge behind it now and then
		for part: Array in [[area.position.x, floori(door) - 4], [ceili(door) + 4, area.end.x]]:
			var length := mini(part[1] - part[0], c.rng.randi_range(4, 5))
			if length >= 4 and c.chance(0.7):
				_fence_line(c, plot, Vector2i(part[0], plot.size.y - 3), Vector2i.RIGHT, length, WallKind.PICKET_FENCE, "")
	elif c.chance(0.45):
		_fence_line(c, plot, Vector2i(area.position.x, plot.size.y - 3), Vector2i.RIGHT, c.rng.randi_range(5, 9), WallKind.HEDGE, "")
	var place := plot.rect(area)
	for k in c.rng.randi_range(1, 2):
		_flowers(c, place)
	if c.chance(0.5):
		_bush(c, place)
	if c.chance(0.45):
		c.place_rect(Vector2i.ONE, place, WallKind.TREE, 2)
	if c.chance(0.3):
		_drop(c, c.pick(["birdbath", "flower_pots", "bin_green"]), place)


func _flowers(c: MapCanvas, area: Rect2i) -> void:
	var look: String = c.pick(["flowers_red", "flowers_violet", "flowers_mixed"])
	var size := SpriteBank.thing_size(look)
	var turn := c.rng.randi_range(0, 1)
	var spot := c.find_spot(size if turn == 0 else Vector2i(size.y, size.x), area, 0)
	if spot.has_area():
		MapGenerator.add_thing(c, look, (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE, turn * PI / 2.0)
		_reserve(c, spot)


## Between this garden and the next one, and behind it: a fence, a hedge or nothing, always with
## ways through.
func _fences(c: MapCanvas, plot: Frame, top: int, high: int, _garage: String) -> void:
	var kinds := {WallKind.WOOD_FENCE: 1.5, WallKind.HEDGE: 0.8, WallKind.PICKET_FENCE: 0.6, -1: 1.6}
	var kind: int = c.pick_weighted(kinds)
	if kind >= 0:
		var deep := top + (high / 2 if kind != WallKind.PICKET_FENCE else 0)
		var at := 2
		while at < deep - 5:
			var length := mini(c.rng.randi_range(4, 5) if kind == WallKind.PICKET_FENCE else c.rng.randi_range(8, 13), deep - at)
			if length < 5:
				break
			var gap := "" if kind == WallKind.HEDGE else "vault" if c.chance(0.1) and length >= 6 else "pallet" if c.chance(0.55 * _pallets_wanted) and length >= 8 else ""
			_fence_line(c, plot, Vector2i(0, at), Vector2i.DOWN, length, kind, gap)
			at += length + c.rng.randi_range(4, 7)
	kind = c.pick_weighted(kinds)
	if kind >= 0:
		var at := c.rng.randi_range(1, 6)
		while at < plot.size.x - 7:
			var length := mini(c.rng.randi_range(4, 5) if kind == WallKind.PICKET_FENCE else c.rng.randi_range(7, 12), plot.size.x - at - 1)
			_fence_line(c, plot, Vector2i(at, 0), Vector2i.RIGHT, length, kind, "vault" if kind != WallKind.HEDGE and c.chance(0.1) and length >= 6 else "pallet" if kind != WallKind.HEDGE and c.chance(0.4 * _pallets_wanted) and length >= 8 else "")
			at += length + c.rng.randi_range(4, 8)


## A straight fence or hedge of `length` cells from `from` (cells of `frame`) with, somewhere in
## it, a `gap`: "vault", "pallet" or none. Left out where something stands.
func _fence_line(c: MapCanvas, frame: Frame, from: Vector2i, along: Vector2i, length: int, kind: int, gap: String) -> void:
	var line := Rect2i(from, Vector2i.ONE).merge(Rect2i(from + along * (length - 1), Vector2i.ONE))
	var side := Vector2i(along.y, along.x)
	var around := frame.rect(line.grow_individual(side.x + along.x, side.y + along.y, side.x + along.x, side.y + along.y))
	if not Rect2i(1, 1, MapGenerator.width - 2, MapGenerator.height - 2).encloses(around) or not c.is_empty(around):
		return
	var wide: int = {"vault": 2, "pallet": 3}.get(gap, 0)
	var at := c.rng.randi_range(2, length - 2 - wide) if wide > 0 else -9
	for k in length:
		var what := kind
		if k >= at and k < at + wide:
			what = WallKind.FENCE_VAULT if gap == "vault" else WallKind.PALLET
		c.set_kind(frame.cell(from + along * k), what)
	if wide > 0:
		var middle := frame.point(Vector2(from) + Vector2(along) * (at + wide / 2.0) + Vector2(side) * 0.5) * Rules.CELL_SIZE
		c.keep_clear(middle, Vector2(frame.way(Vector2(along))), wide * Rules.CELL_SIZE / 2.0)


func _back_garden(c: MapCanvas, plot: Frame, area: Rect2i) -> void:
	if area.size.y < 5:
		return
	var place := plot.rect(area)
	var big := {"kitchen garden": 1.0, "gazebo": 1.0, "playground": 1.4, "shed": 1.0, "washing": 0.7, "loop": 1.1}
	for k in clampi(roundi(area.get_area() / 480.0), 1, 3):
		var what: String = c.pick_weighted(big)
		big.erase(what)
		match what:
			"kitchen garden":
				_vegetable_beds(c, place)
			"gazebo":
				_gazebo(c, place)
			"playground":
				for thing: String in ["slide", "swing", "sandbox", "seesaw"]:
					if c.chance(0.65):
						_drop(c, thing, place)
			"shed":
				var shed := _free_frame(c, Vector2i(9, 7), place, 2)
				if shed:
					_outhouse(c, shed, SHED)
			"washing":
				_structure(c, c.pick(["laundry_four", "laundry_pair", "laundry_pair"]), place)
			"loop":
				if not _gym(c, place):
					_structure(c, c.pick(["fence_l", "fence_t", "hedges"]), place)
	_filler_pallets(c, place, 0.35)
	if c.chance(0.35):
		_drop(c, "doghouse", place)
	if c.chance(0.25):
		_drop(c, "picnic_table", place)
		_drop(c, "grill", place)
	if c.chance(0.6):
		_flowers(c, place)
	if c.chance(0.35):
		_bush(c, place)
	if c.chance(0.6):
		c.place_rect(Vector2i.ONE if c.chance(0.6) else Vector2i(2, 2), place, WallKind.TREE, 2)
	if c.chance(0.5):
		_light_post(c, place)
	if c.chance(0.1):
		_heap(c, place)


## A pavilion: a floor of boards with white railings along its slanting sides, a table and a lantern on it.
func _gazebo(c: MapCanvas, place: Rect2i) -> void:
	var spot := c.find_spot(Vector2i(9, 9), place, 2)
	if not spot.has_area():
		return
	var middle := (Vector2(spot.position) + Vector2(4.5, 4.5)) * Rules.CELL_SIZE
	MapGenerator.add_thing(c, "gazebo_floor", middle)
	for k in 4: # its four slanting sides (tools/suburb_sprites.py, _gazebo())
		var turn := k * PI / 2.0
		MapGenerator.add_free_wall(c, WallKind.PICKET_FENCE, (middle + Vector2(66, 28).rotated(turn)).round(), (middle + Vector2(28, 66).rotated(turn)).round())
	MapGenerator.add_thing(c, "garden_bench" if c.chance(0.3) else "round_table", middle)
	_light(middle / Rules.CELL_SIZE, WARM, "candle", c)
	_reserve(c, spot.grow(1))


func _light_post(c: MapCanvas, place: Rect2i) -> void:
	var spot := _drop(c, "garden_lamp", place)
	if spot.has_area():
		_light(Vector2(spot.position) + Vector2(0.5, 0.5), WARM, "garden", c)


## The thing `look` somewhere free in `area`, turned any quarter; its cells, or none.
func _drop(c: MapCanvas, look: String, area: Rect2i, margin := 2) -> Rect2i:
	var size := SpriteBank.thing_size(look)
	var turns := c.rng.randi_range(0, 3)
	var spot := c.find_spot(size if turns % 2 == 0 else Vector2i(size.y, size.x), area, margin)
	if spot.has_area():
		MapGenerator.add_thing(c, look, (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE, turns * PI / 2.0)
	return spot


## A light at `at` (cells; MapLife draws it, its light stops at the walls): `sort` "street",
## "garden", "room", "candle", "tube" or "fire". A few are out of order.
func _light(at: Vector2, color: Color, sort: String, c: MapCanvas) -> void:
	var state := "steady"
	if sort in ["street", "room", "tube"]:
		state = c.pick_weighted({"steady": 8.0, "faulty": 1.3, "sparking": 0.35})
	MapGenerator.decor.append(["lamp", at * Rules.CELL_SIZE, color, sort, state])


# --- Buildings -------------------------------------------------------------------------------------

## Draws the plan `rows` through `frame`. Returns {rooms: letter -> its cells, doors: cells,
## steps: character -> cells}.
func _draw_plan(c: MapCanvas, frame: Frame, rows: Array, outer := true) -> Dictionary:
	if rows.size() != MazeTiles.SHACK.size(): # (the shack is the same everywhere)
		rows = _with_few_vaults(c, rows, outer)
		rows = _with_pallets(c, rows, outer)
	var rooms := {}
	var doors: Array[Vector2i] = []
	var steps := {}
	var rails: Array[Vector2i] = [] # (they stand on the terrace's floor, which runs on in the gaps between them)
	var terrace := Rect2i()
	for y in rows.size():
		for x in (rows[y] as String).length():
			if rows[y][x] in ["p", "r"]:
				terrace = Rect2i(x, y, 1, 1) if not terrace.has_area() else terrace.merge(Rect2i(x, y, 1, 1))
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var key := row[x]
			if key == " ":
				if terrace.has_point(Vector2i(x, y)):
					rails.append(frame.cell(Vector2i(x, y)))
				continue
			var cell := frame.cell(Vector2i(x, y))
			match key:
				"#":
					c.set_kind(cell, WallKind.BRICK)
				"W":
					c.set_kind(cell, WallKind.LOG_WALL)
				"i":
					c.set_kind(cell, WallKind.INTERIOR)
				"r":
					c.set_kind(cell, WallKind.PICKET_FENCE)
					rails.append(cell)
				"G":
					c.set_kind(cell, WallKind.GLASS)
				"w", "v":
					c.set_kind(cell, WallKind.WINDOW)
					doors.append(cell)
				"q":
					c.set_kind(cell, WallKind.PALLET)
					doors.append(cell)
					var lying: bool = row[x - 1] == "q" or row[x + 1] == "q"
					c.keep_clear(NavGrid.center_of(cell), Vector2(frame.way(Vector2.RIGHT if lying else Vector2.DOWN)), Rules.CELL_SIZE / 2.0)
				"+", "D":
					c.set_kind(cell, WallKind.EMPTY)
					doors.append(cell)
				"O":
					c.set_kind(cell, WallKind.EMPTY)
					rooms.get_or_add("O", []).append(cell)
				_:
					c.set_kind(cell, WallKind.EMPTY)
					if STEPS.has(key):
						steps.get_or_add(key, []).append(cell)
					else:
						rooms.get_or_add(key, []).append(cell)
	return {"rooms": rooms, "doors": doors, "steps": steps, "rails": rails}


const SECOND_VAULT := 0.2 ## How often a floor of a building has two vaults; never more: the cat has to have a chance.
const HOUSE_PALLETS := {1: 0.55, 2: 0.45} ## Pallets in the inner doorways of a ground floor -> how often.
const UPPER_PALLET := 0.6


## The plan with most of its windows walled up: one is left, seldom two, far from each other;
## upstairs and in a shed one or none.
func _with_few_vaults(c: MapCanvas, rows: Array, outer: bool) -> Array:
	var windows: Array = [] # [first cell, second cell]
	for y in rows.size():
		for x in (rows[y] as String).length():
			if rows[y][x] == "w" and (x == 0 or rows[y][x - 1] != "w") and (y == 0 or rows[y - 1][x] != "w"):
				windows.append([Vector2i(x, y), Vector2i(x + 1, y) if x + 1 < rows[y].length() and rows[y][x + 1] == "w" else Vector2i(x, y + 1)])
	if windows.is_empty():
		return rows
	var kept: Array = [c.pick(windows)]
	if windows.size() == 1 or not outer:
		if not c.chance(0.55 if not outer else 0.25):
			kept.clear()
	elif c.chance(SECOND_VAULT):
		windows.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_squared_to(kept[0][0]) > b[0].distance_squared_to(kept[0][0]))
		kept.append(windows[0])
	var made := rows.duplicate()
	var solid := "W" if "W" in rows[0] else "#"
	var walled := windows.filter(func(window: Array) -> bool: return window not in kept)
	var dice := RandomNumberGenerator.new() # (see _with_holes())
	dice.seed = hash([c.rng.state, rows])
	var out: Array = walled[dice.randi() % walled.size()] if not outer and not walled.is_empty() and dice.randf() < BROKEN_OUT else []
	for window: Array in walled:
		for cell: Vector2i in window:
			made[cell.y] = (made[cell.y] as String).substr(0, cell.x) + ("+" if window == out else solid) + (made[cell.y] as String).substr(cell.x + 1)
	return made


## The plan with pallets ("q") in some doorways of its inner walls, each a cell wider for it.
func _with_pallets(c: MapCanvas, rows: Array, outer: bool) -> Array:
	var few := option("pallets", Amount.NORMAL) == Amount.FEW
	var wanted: int = c.pick_weighted(HOUSE_PALLETS) if outer and not few else 1 if c.chance(UPPER_PALLET * (0.5 if few else 1.0)) else 0
	var at := func(cell: Vector2i) -> String:
		return rows[cell.y][cell.x] if cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length() else " "
	var places: Array = [] # the three cells of each
	for y in rows.size():
		for x in (rows[y] as String).length():
			var first := Vector2i(x, y)
			for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if rows[y][x] != "+" or at.call(first - along) != "i" or at.call(first + along) != "+" or at.call(first + along * 2) != "i":
					continue
				var side := Vector2i(along.y, along.x)
				for from: Vector2i in [first - along, first]:
					var cells := [from, from + along, from + along * 2]
					if at.call(from - along) in ["i", "#", "W"] and at.call(from + along * 3) in ["i", "#", "W"] \
							and cells.all(func(cell: Vector2i) -> bool: return [-2, -1, 1, 2].all(func(k: int) -> bool: return ROOMS.has(at.call(cell + side * k)))):
						places.append(cells)
	c.shuffle(places)
	var made := rows.duplicate()
	var taken: Array = []
	for cells: Array in places:
		if taken.size() >= wanted:
			break
		if taken.any(func(other: Vector2i) -> bool: return other.distance_squared_to(cells[1]) < 36):
			continue
		taken.append(cells[1])
		for cell: Vector2i in cells:
			made[cell.y] = (made[cell.y] as String).substr(0, cell.x) + "q" + (made[cell.y] as String).substr(cell.x + 1)
	return made


## The stairs whose steps are `cells`, rising (or going down) toward `along`: their shape.
func _stairs(cells: Array, along: Vector2i, building: Rect2i, c: MapCanvas) -> Dictionary:
	var side := Vector2i(absi(along.y), absi(along.x))
	var first: Vector2i = cells[0]
	for cell: Vector2i in cells:
		var ahead := (cell - first).x * along.x + (cell - first).y * along.y
		if ahead < 0 or ahead == 0 and (cell - first).x * side.x + (cell - first).y * side.y < 0:
			first = cell
	var shape := MapCanvas.straight_stairs(first, along, side, cells.size() / MapCanvas.STAIRS_WIDTH)
	for cell: Vector2i in shape["rails"]:
		var beyond := (cell - first).x * along.x + (cell - first).y * along.y >= cells.size() / MapCanvas.STAIRS_WIDTH
		if beyond: # (the wall they end at: there one steps off them on the other floor)
			continue
		if not building.grow(-1).has_point(cell) and c.get_kind(cell) in [WallKind.BRICK, WallKind.LOG_WALL]:
			shape["outline"].append(cell)
	shape["open"] = building.has_area() and posmod(hash(first), 2) == 0 # (every other one has no railing)
	shape["material"] = "log" if building.has_area() and c.get_kind(building.position) == WallKind.LOG_WALL else "wood"
	return shape


func _house_at(c: MapCanvas, frame: Frame, kind: String) -> Dictionary:
	var house: Dictionary = HOUSES.get(kind, LOG_HOUSES.get(kind, {}))
	var plan := _draw_plan(c, frame, house["rows"])
	var walls: int = (house["rows"] as Array).filter(func(row: String) -> bool: return "#" in row or "W" in row).size()
	var building := frame.rect(Rect2i(Vector2i.ZERO, Vector2i(frame.size.x, walls)))
	var own := {"paint": house.get("paint", c.pick(PAINTS)), "sofa": c.pick(SOFAS), "fire": c.chance(0.45), "beds": 0, "building": building, "floors": house.get("floors", {}).duplicate(), "kind": kind}
	_houses += 1
	MapGenerator.coats.append([building, own["paint"]])
	for letter: String in plan["rooms"]:
		if letter != "p":
			for cell: Vector2i in plan["rooms"][letter]:
				c.mark_indoor(Rect2i(cell, Vector2i.ONE))
	for cell in MapPieces.rect_cells(building): # the inner walls and the doorways too
		var plan_cell := _in(frame, Vector2(cell) + Vector2(0.5, 0.5)).floor()
		var key: String = house["rows"][int(plan_cell.y)][int(plan_cell.x)]
		if key not in ["#", "W", "p", " ", "r", "w"]:
			c.mark_indoor(Rect2i(cell, Vector2i.ONE))
	# Stairs, if this house has any; else their place belongs to the room.
	var stairs := {}
	var under_hole: Array = []
	for key: String in plan["steps"]:
		var cells: Array = plan["steps"][key]
		var along := frame.way(STEPS[key])
		var goes := "upper" if key != ">" else ""
		if key == ">":
			goes = "basement" if not _basement_done else "cellar" if not _cellar_done and kind not in LOG_HOUSES and c.chance(0.8) else "" # (theirs end at the outer wall)
		elif not c.chance(house["up"]):
			goes = ""
		if goes == "":
			plan["rooms"][{"gallery": "l", "forester": "m", "ranch": "u"}.get(kind, "h")].append_array(cells)
			for cell: Vector2i in cells:
				c.mark_indoor(Rect2i(cell, Vector2i.ONE))
			continue
		var shape := _stairs(cells, along, building, c)
		c.draw_stairs(shape, Vector2i.ZERO, false)
		_reserve(c, MapCanvas._bounds(shape["rails"]))
		_reserve(c, MapCanvas._bounds(MapCanvas.landing(shape, false)).grow(1)) # (a locker beside it may grow by a cell)
		stairs[goes] = shape
		for cell: Vector2i in cells + shape["rails"]:
			if building.grow(-1).has_point(cell):
				c.mark_indoor(Rect2i(cell, Vector2i.ONE))
		match goes:
			"upper":
				var broken := c.chance(0.45) or kind in OLD_FLOORS
				var above: Array = _with_holes(c, house, UPPER[kind], frame, OLD_FLOORS.get(kind, 1)) if broken else UPPER[kind]
				for y in above.size():
					for x in (above[y] as String).length():
						if above[y][x] == "O": # (nothing under it)
							c.kept_clear[frame.cell(Vector2i(x, y))] = true
							under_hole.append(frame.cell(Vector2i(x, y)))
						elif above[y][x] in ["+", "v"] and (x == 0 or y == 0 or x == (above[y] as String).length() - 1 or y == above.size() - 1): # (where one lands)
							var out := Vector2i(signi(x) - 1 + (1 if x == (above[y] as String).length() - 1 else 0), signi(y) - 1 + (1 if y == above.size() - 1 else 0))
							for far in [1, 2]:
								c.kept_clear[frame.cell(Vector2i(x, y) + out * far)] = true
				c.request_level("upper", building, shape)
				_requests[c.level_requests[-1]["stairs"]] = {"kind": kind, "frame": Frame.new(frame.origin, frame.size, frame.turns, frame.mirror), "own": own, "rows": above,
					"generator": _wants_generator(c, 0.4)}
			"basement":
				_basement_done = true
				c.request_level("basement", building, shape, MapCanvas.basement_footprint(shape))
			"cellar":
				_cellar_done = true
				c.request_level("cellar", building, shape)
				_requests[shape] = {"own": own, "generator": _wants_generator(c, 0.6)}
	own["up"] = stairs.has("upper")
	var floors: Dictionary = plan["rooms"].duplicate()
	if floors.has("p"):
		floors["p"] = floors["p"] + plan["rails"]
	_floors_of(c, floors, own, 0)
	_around_hole(c, "debris", under_hole)
	_keep_doors(c, plan["doors"])
	_rooms_of(c, plan["rooms"], own, 0)
	return own


## The plan `rows` of an upper floor with holes ("O") broken through it, at least `least`, each in
## another room: there is floor all round them, away from doors and stairs, and a room below, not a wall. (Nor the parlour: its middle is full;
## nor the front door: everybody would look for the hole there.)
func _with_holes(c: MapCanvas, house: Dictionary, rows: Array, frame: Frame, least: int) -> Array:
	var below: Array = house["rows"]
	var dice := RandomNumberGenerator.new() # (its own: the rest of a fixed place stays as it was)
	dice.seed = hash([c.rng.state, frame.origin])
	var wanted := least + (1 if dice.randf() < SECOND_HOLE else 0)
	var made := rows.duplicate()
	var places: Array = [] # [cells, its room's letter]
	for size: Vector2i in [Vector2i(3, 3), Vector2i(2, 3), Vector2i(3, 2)]:
		for y in range(2, rows.size() - size.y - 1):
			for x in range(2, (rows[y] as String).length() - size.x - 1):
				var hole := Rect2i(x, y, size.x, size.y)
				var room: String = rows[y][x]
				if ROOMS.has(room) and (Vector2(hole.position) + Vector2(hole.size) / 2.0).distance_to(house["door"]) > 7.0 and MapPieces.rect_cells(hole.grow(1)).all(func(cell: Vector2i) -> bool: return rows[cell.y][cell.x] == room) \
						and MapPieces.rect_cells(hole).all(func(cell: Vector2i) -> bool: return ROOMS.has(below[cell.y][cell.x]) and below[cell.y][cell.x] not in ["p", "a", "d"]) \
						and MapPieces.rect_cells(hole.grow(2)).all(func(cell: Vector2i) -> bool: return rows[cell.y][cell.x] != "+" and not STEPS.has(rows[cell.y][cell.x])):
					places.append([hole, room])
	while wanted > 0 and not places.is_empty():
		var rooms := {}
		for place: Array in places: # (every room alike, however big it is)
			rooms[place[1]] = true
		var room: String = rooms.keys()[dice.randi() % rooms.size()]
		var here := places.filter(func(place: Array) -> bool: return place[1] == room)
		var hole: Rect2i = here[dice.randi() % here.size()][0]
		for cell in MapPieces.rect_cells(hole):
			made[cell.y] = (made[cell.y] as String).substr(0, cell.x) + "O" + (made[cell.y] as String).substr(cell.x + 1)
		places = places.filter(func(place: Array) -> bool: return place[1] != room and (place[0] as Rect2i).get_center().distance_to(hole.get_center()) > 8.0)
		wanted -= 1
	return made


## The broken edges of the holes `cells` in an upper floor, or what lies on the ground under them.
func _around_hole(c: MapCanvas, look: String, cells: Array) -> void:
	for area in _parts(cells):
		var lying := area.size.x > area.size.y
		var size := Vector2i(area.size.y, area.size.x) if lying else area.size
		MapGenerator.add_thing(c, "%s_%dx%d" % [look, size.x, size.y], (Vector2(area.position) + Vector2(area.size) / 2.0) * Rules.CELL_SIZE, PI / 2.0 if lying else 0.0)


func _wants_generator(c: MapCanvas, chance: float) -> bool:
	if _generators_below >= 2 or not c.chance(chance):
		return false
	_generators_below += 1
	return true


## The ground before the openings stays free.
func _keep_doors(c: MapCanvas, doors: Array[Vector2i]) -> void:
	for cell in doors:
		if c.is_free(cell):
			for y in range(-2, 3):
				for x in range(-2, 3):
					var at := cell + Vector2i(x, y)
					if (x == 0 or y == 0) and not c.kept_clear.has(at):
						_before_doors[at] = maxi(absi(x), absi(y))
		for y in range(-2, 3):
			for x in range(-2, 3):
				if x == 0 or y == 0:
					c.kept_clear[cell + Vector2i(x, y)] = true


## Every room gets a floor of its own.
func _floors_of(c: MapCanvas, rooms: Dictionary, own: Dictionary, level: int) -> void:
	for letter: String in rooms:
		if not ROOMS.has(letter):
			continue
		var key := "%s%d" % [letter, level]
		if not own["floors"].has(key):
			var others: Array = ROOMS[letter][1].filter(func(picture: String) -> bool: return picture not in own["floors"].values())
			own["floors"][key] = c.pick(others if not others.is_empty() else ROOMS[letter][1])
		var rows := {}
		for cell: Vector2i in rooms[letter]:
			rows.get_or_add(cell.y, []).append(cell.x)
		var open := {} # [from, to] -> the first row, joined downwards while the runs are the same
		var ys := rows.keys()
		ys.sort()
		ys.append(ys[-1] + 2)
		var before := -99
		for y: int in ys:
			var runs := {}
			var xs: Array = rows.get(y, [])
			xs.sort()
			for x: int in xs:
				var last: Variant = runs.keys()[-1] if not runs.is_empty() else null
				if last != null and last[1] == x:
					runs.erase(last)
					runs[[last[0], x + 1]] = y
				else:
					runs[[x, x + 1]] = y
			for run: Array in open.keys():
				if not runs.has(run) or y != before + 1:
					var item := {"rect": Rect2i(run[0], open[run], run[1] - run[0], before + 1 - open[run]), "kind": own["floors"][key]}
					if letter != "p":
						item["inside"] = true
					MapGenerator.floors.append(item)
					open.erase(run)
			for run: Array in runs:
				if not open.has(run):
					open[run] = y
			before = y


## Furniture and a lamp for each room of the plan.
func _rooms_of(c: MapCanvas, rooms: Dictionary, own: Dictionary, level: int) -> void:
	for letter: String in rooms:
		if letter == "O":
			continue
		for part in _parts(rooms[letter]):
			var room := Room.new()
			room.letter = letter
			room.area = part
			room.level = level
			room.house = own
			_furnish(c, room)
	if own.has("building") and c.chance(0.8) and level >= 0:
		c.place_against_wall(own.get("area", own["building"]).grow(-1), WallKind.LOCKER)


## The separate rooms with the same letter, as rectangles.
static func _parts(cells: Array) -> Array[Rect2i]:
	var left := {}
	for cell: Vector2i in cells:
		left[cell] = true
	var parts: Array[Rect2i] = []
	while not left.is_empty():
		var stack: Array[Vector2i] = [left.keys()[0]]
		left.erase(stack[0])
		var rect := Rect2i(stack[0], Vector2i.ONE)
		while not stack.is_empty():
			var at: Vector2i = stack.pop_back()
			rect = rect.merge(Rect2i(at, Vector2i.ONE))
			for step in MapCanvas.DIRECTIONS:
				if left.has(at + step):
					left.erase(at + step)
					stack.append(at + step)
		parts.append(rect)
	return parts


## A detached garage or a garden shed.
func _outhouse(c: MapCanvas, frame: Frame, rows: Array, paint := Color.TRANSPARENT) -> void:
	var plan := _draw_plan(c, frame, rows)
	var building := frame.rect(Rect2i(Vector2i.ZERO, frame.size))
	c.mark_indoor(building.grow(-1))
	for cell: Vector2i in plan["doors"]:
		if not WallKind.is_vault(c.get_kind(cell)):
			c.mark_indoor(Rect2i(cell, Vector2i.ONE))
	MapGenerator.floors.append({"rect": building.grow(-1), "kind": "concrete" if rows == GARAGE else "wood_floor", "inside": true})
	if paint.a > 0.0:
		MapGenerator.coats.append([building, paint])
	_keep_doors(c, plan["doors"])
	var room := Room.new()
	room.letter = "g" if rows == GARAGE else "s"
	room.area = building.grow(-1)
	_furnish(c, room)
	c.place_against_wall(building.grow(-1), WallKind.LOCKER)
	_reserve(c, building.grow(1))


## True if something big may stand on `rect` in the middle of a room: with a way all round it, but
## nearer to a doorway than what stands by a wall.
func _has_way_round(c: MapCanvas, room: Room, rect: Rect2i) -> bool:
	if not room.area.encloses(rect):
		return false
	for cell in MapPieces.rect_cells(rect.grow(1).intersection(room.area)):
		if not c.is_free(cell) or rect.has_point(cell) and (c.touched.has(cell) or c.kept_clear.has(cell) and _before_doors.get(cell, 0) < 2):
			return false
	return true


# --- What stands in the rooms ------------------------------------------------------------------------

func _furnish(c: MapCanvas, room: Room) -> void:
	var own := room.house
	var middle := Vector2(room.area.position) + Vector2(room.area.size) / 2.0
	match room.letter:
		"h":
			if room.level == 0:
				_by_the_wall(c, room, "coat_rack")
				if c.chance(0.7):
					_by_the_wall(c, room, "shoes")
				_mat(c, room)
			if c.chance(0.6):
				_by_the_wall(c, room, "plant", true)
			if room.level > 0 and c.chance(0.5):
				_by_the_wall(c, room, "bookshelf_small")
		"k", "e":
			var things := COUNTERS.duplicate()
			c.shuffle(things)
			things.erase("counter_sink")
			things.erase("counter_stove")
			_row(c, room, ["fridge", "counter_sink", things[0], "counter_stove"] if c.chance(0.5) else ["counter_stove", things[0], "counter_sink", "fridge"])
			_row(c, room, [things[1], things[2]])
			if room.letter == "e":
				_table(c, room, "dining_table_small")
			elif c.chance(0.4):
				_by_the_wall(c, room, "bin_green", true)
		"d":
			_table(c, room, "dining_table")
			_by_the_wall(c, room, "dresser")
			if c.chance(0.6):
				_by_the_wall(c, room, "bookshelf")
			_by_the_wall(c, room, "plant", true)
		"l":
			_living_room(c, room)
		"b", "c":
			_bedroom(c, room)
		"t":
			_by_the_wall(c, room, "bathtub", true)
			_by_the_wall(c, room, "washbasin")
			_by_the_wall(c, room, "toilet")
			if c.chance(0.5):
				_by_the_wall(c, room, "basket", true)
			_lay(c, "bath_mat", room.area)
		"u":
			_by_the_wall(c, room, "washer")
			_by_the_wall(c, room, "boiler", true)
			_by_the_wall(c, room, "basket")
			for look: String in ["shelf_small", "washbasin", "cartons", "bicycle"]:
				if c.chance(0.45):
					_by_the_wall(c, room, look)
		"g":
			var long := room.area.size.x if room.area.size.x > room.area.size.y else room.area.size.y
			if c.chance(0.7):
				_garage_car(c, room)
			_by_the_wall(c, room, "workbench" if long >= 9 else "tool_cabinet")
			for look: String in ["tool_cabinet", "tyre_stack", "tyre_stack", "bicycle", "mower", "shelf_small", "cartons"]:
				if c.chance(0.4):
					_by_the_wall(c, room, look)
		"s":
			_by_the_wall(c, room, "shelf_small")
			for look: String in ["mower", "tyre_stack", "carton", "barrel", "workbench"]:
				if c.chance(0.45):
					_by_the_wall(c, room, look)
		"p":
			if mini(room.area.size.x, room.area.size.y) >= 7:
				_table(c, room, "round_table")
				_by_the_wall(c, room, "flower_pots")
			elif c.chance(0.6):
				_by_the_wall(c, room, "flower_pots")
			if c.chance(0.4):
				_by_the_wall(c, room, "garden_bench")
	if room.letter == "p":
		return
	if room.letter in ["g", "u", "s"]:
		if c.chance(0.75):
			_light(middle, WHITE, "tube", c)
	elif c.chance(0.72):
		_light(middle, WARM if room.letter != "t" else WHITE, "room", c)


## A television and a sofa that faces it, a rug with a low table between them.
func _living_room(c: MapCanvas, room: Room) -> void:
	var color: String = room.house["sofa"]
	var area := room.area
	var lying := area.size.x >= area.size.y
	var ways: Array = [Vector2i.LEFT, Vector2i.RIGHT] if lying else [Vector2i.UP, Vector2i.DOWN]
	c.shuffle(ways)
	if room.house["fire"]:
		var hearth := _by_the_wall(c, room, "fireplace")
		if hearth.has_area():
			room.house["fire"] = false
			var out := _open_side(c, hearth)
			MapGenerator.decor.append(["hearth", (Vector2(hearth.position) + Vector2(hearth.size) / 2.0 + Vector2(out) * 0.5) * Rules.CELL_SIZE, Vector2(out)])
	for back: Vector2i in ways:
		var tv := _by_the_wall(c, room, "tv", false, back)
		if not tv.has_area():
			continue
		var out := -back
		var from := Vector2(tv.position) + Vector2(tv.size) / 2.0
		var turn := Vector2.DOWN.angle_to(Vector2(back)) # (the sofa looks at it)
		var deep := area.size.x if lying else area.size.y
		var far := 5.0 if deep >= 8 else 4.0
		var sofa := "sofa_grey" if color == "grey" else "sofa_" + color
		var size := SpriteBank.thing_size(sofa)
		for shift: float in [0.0, 1.0, -1.0, 2.0, -2.0]:
			var middle := from + Vector2(out) * (far + 1.5) + Vector2(absi(back.y), absi(back.x)) * shift
			var span := Vector2(size) if back.y != 0 else Vector2(size.y, size.x)
			var rect := Rect2i(Vector2i((middle - span / 2.0).round()), Vector2i(span))
			if _has_way_round(c, room, rect):
				MapGenerator.add_thing(c, sofa, (Vector2(rect.position) + span / 2.0) * Rules.CELL_SIZE, turn)
				break
		if c.chance(0.7):
			_under(c, c.pick(["rug_red", "rug_blue", "rug_green"]), from + Vector2(out) * (far / 2.0 + 0.4), turn, area)
		if far >= 5.0 and area.size.x * area.size.y > 100:
			_centered(c, room, "coffee_table", from + Vector2(out) * 3.0, turn)
		break
	_by_the_wall(c, room, "bookshelf")
	if c.chance(0.6):
		_by_the_wall(c, room, "armchair_" + color, true)
	if c.chance(0.35) and area.size.x * area.size.y > 90:
		_by_the_wall(c, room, "piano")
	if c.chance(0.6):
		var lamp := _by_the_wall(c, room, "standing_lamp", true)
		if lamp.has_area():
			_light(Vector2(lamp.position) + Vector2(0.5, 0.5), WARM, "candle", c)
	if c.chance(0.6):
		_by_the_wall(c, room, "plant", true)


func _bedroom(c: MapCanvas, room: Room) -> void:
	var kids := room.letter == "c"
	var look: String = c.pick(["bed_green", "bed_gold"]) if kids else c.pick(["bed_blue", "bed_rose"])
	var bed := _by_the_wall(c, room, look)
	if bed.has_area():
		var out := _open_side(c, bed)
		var turn := Vector2.DOWN.angle_to(Vector2(out))
		var size := SpriteBank.thing_size(look)
		var head := Vector2(bed.position) + Vector2(bed.size) / 2.0 - Vector2(out) * (size.y / 2.0 - 0.5)
		for side: float in [-1.0, 1.0]:
			if side < 0.0 or not kids:
				var at := head + Vector2(-out.y, out.x) * side * (size.x / 2.0 + 0.5)
				_centered(c, room, "nightstand", at, turn, 0)
		if c.chance(0.7):
			var rug := "rug_round" if kids else c.pick(["rug_green", "rug_blue", "rug_red"]) as String
			_under(c, rug, Vector2(bed.position) + Vector2(bed.size) / 2.0 + Vector2(out) * (size.y / 2.0), turn, room.area)
	_by_the_wall(c, room, "wardrobe")
	if kids:
		_by_the_wall(c, room, "desk")
		_by_the_wall(c, room, "bookshelf_small")
	else:
		_by_the_wall(c, room, "dresser")
		if c.chance(0.35):
			_by_the_wall(c, room, "desk")


## A table in the middle of the room, on a rug now and then, with room to go round it.
func _table(c: MapCanvas, room: Room, look: String) -> void:
	var size := SpriteBank.thing_size(look)
	var lying := room.area.size.x >= room.area.size.y
	var span := size if lying else Vector2i(size.y, size.x)
	var best := Rect2i()
	var nearest := INF
	for y in range(room.area.position.y, room.area.end.y - span.y + 1):
		for x in range(room.area.position.x, room.area.end.x - span.x + 1):
			var rect := Rect2i(x, y, span.x, span.y)
			var off := (Vector2(rect.position) + Vector2(span) / 2.0).distance_to(Vector2(room.area.position) + Vector2(room.area.size) / 2.0)
			if off < nearest and room.area.encloses(rect.grow(1)) and _has_way_round(c, room, rect):
				nearest = off
				best = rect
	if not best.has_area():
		return
	var middle := (Vector2(best.position) + Vector2(span) / 2.0) * Rules.CELL_SIZE
	if look == "dining_table" and c.chance(0.6):
		_under(c, "rug_big", middle / Rules.CELL_SIZE, 0.0 if lying else PI / 2.0, room.area)
	MapGenerator.add_thing(c, look, middle, 0.0 if lying else PI / 2.0)


## A car (or none, if it does not fit) in the middle of a garage, nose to the door or away.
func _garage_car(c: MapCanvas, room: Room) -> void:
	var look := _some_car(c)
	var size := SpriteBank.thing_size(look)
	# (The door is on the side where the wall is open widest.)
	for way in MapCanvas.DIRECTIONS:
		var along := Vector2i(absi(way.y), absi(way.x))
		var corner := room.area.position if way.x < 0 or way.y < 0 else room.area.end - Vector2i.ONE
		var open: Array[Vector2i] = []
		for k in (room.area.size.x if along.x != 0 else room.area.size.y):
			var cell := (Vector2i(room.area.position.x + k, corner.y) if along.x != 0 else Vector2i(corner.x, room.area.position.y + k)) + way
			if c.is_free(cell):
				open.append(cell)
		if open.size() < 4:
			continue
		var gate := (Vector2(open[0]) + Vector2(open[-1])) / 2.0 + Vector2(0.5, 0.5)
		var middle := gate - Vector2(way) * (size.y / 2.0 + 1.5)
		var span := Vector2(size) if along.x != 0 else Vector2(size.y, size.x)
		var rect := Rect2i(Vector2i((middle - span / 2.0).round()), Vector2i(span))
		if room.area.encloses(rect) and MapPieces.rect_cells(rect).all(func(cell: Vector2i) -> bool: return c.is_free(cell)):
			MapGenerator.add_thing(c, look, (Vector2(rect.position) + span / 2.0) * Rules.CELL_SIZE, Vector2.DOWN.angle_to(Vector2(way)) + (PI if c.chance(0.3) else 0.0))
		return


## A doormat behind the front door: before every opening of the hall that leads outside.
func _mat(c: MapCanvas, room: Room) -> void:
	for way in MapCanvas.DIRECTIONS:
		var along := Vector2i(absi(way.y), absi(way.x))
		for cell in MapPieces.rect_cells(room.area):
			var out := cell + way
			if room.area.has_point(out) or not c.is_free(out) or not c.is_free(out + along) or c.get_kind(out - along) != WallKind.BRICK:
				continue
			if room.area.has_point(cell + along):
				MapGenerator.add_thing(c, "doormat", (Vector2(cell) + Vector2(0.5, 0.5) + Vector2(along) * 0.5) * Rules.CELL_SIZE, Vector2.DOWN.angle_to(Vector2(way)))


## Something flat somewhere in `area`.
func _lay(c: MapCanvas, look: String, area: Rect2i) -> void:
	var spot := c.find_spot(SpriteBank.thing_size(look), area, 0)
	if spot.has_area():
		MapGenerator.add_thing(c, look, (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE)


## A rug around `middle`, moved a little so that it lies inside `area` and not under a wall or the
## stairs; none if there is no such place.
func _under(c: MapCanvas, look: String, middle: Vector2, turn: float, area: Rect2i) -> void:
	var size := Vector2(SpriteBank.thing_size(look))
	var half := (size if absf(sin(turn)) < 0.5 else Vector2(size.y, size.x)) / 2.0
	if half.x * 2.0 > area.size.x or half.y * 2.0 > area.size.y:
		return
	for shift: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.LEFT * 2.0, Vector2.RIGHT * 2.0, Vector2.UP * 2.0, Vector2.DOWN * 2.0]:
		var at := (middle + shift).clamp(Vector2(area.position) + half, Vector2(area.end) - half)
		var from := Vector2i((at - half + Vector2(0.05, 0.05)).floor())
		var cells := Rect2i(from, Vector2i((at + half - Vector2(0.05, 0.05)).ceil()) - from)
		if MapPieces.rect_cells(cells).all(func(cell: Vector2i) -> bool: return c.get_kind(cell) not in NO_RUG):
			MapGenerator.add_thing(c, look, at * Rules.CELL_SIZE, turn)
			return


## The thing `look` with its middle at `at` (cells), if all that is free.
func _centered(c: MapCanvas, room: Room, look: String, at: Vector2, turn: float, margin := 1) -> void:
	var size := SpriteBank.thing_size(look)
	var span := Vector2(size) if absf(sin(turn)) < 0.5 else Vector2(size.y, size.x)
	var rect := Rect2i(Vector2i((at - span / 2.0).round()), Vector2i(span))
	if room.area.encloses(rect) and c.is_empty(rect) and MapPieces.rect_cells(rect.grow(margin).intersection(room.area)).all(func(cell: Vector2i) -> bool: return c.is_free(cell)):
		_stand(c, look, rect, turn)


## Puts `look` onto the cells `rect`, moved up against a thin wall behind it.
func _stand(c: MapCanvas, look: String, rect: Rect2i, turn: float) -> void:
	var back := Vector2i(Vector2.UP.rotated(turn).round())
	var middle := Vector2(rect.position) + Vector2(rect.size) / 2.0
	var behind := Vector2i((middle + Vector2(back) * (Vector2(rect.size) * Vector2(back.abs())).length() / 2.0 + Vector2(back) * 0.5).floor())
	var shift := (Rules.CELL_SIZE - WallKind.thickness(WallKind.INTERIOR)) / 2.0 if c.get_kind(behind) == WallKind.INTERIOR else 0.0
	MapGenerator.add_thing(c, look, middle * Rules.CELL_SIZE + Vector2(back) * shift, turn)


## The side of `rect` (a thing against a wall) that looks into the room.
func _open_side(c: MapCanvas, rect: Rect2i) -> Vector2i:
	var best := Vector2i.DOWN
	var most := -1
	for piece: Dictionary in MapGenerator.free_pieces:
		if rect.has_point(Vector2i((piece["position"] / Rules.CELL_SIZE).floor())) and piece.has("look"):
			return Vector2i(Vector2.DOWN.rotated(piece["rotation"]).round())
	for way in MapCanvas.DIRECTIONS:
		var free := MapPieces.rect_cells(Rect2i(rect.position + way * rect.size, rect.size)).filter(func(cell: Vector2i) -> bool: return c.is_free(cell)).size()
		if free > most:
			most = free
			best = way
	return best


## The thing `look` with its back to one of the room's walls (`back`: that one), if it can be in
## a `corner`; with room to pass before it. Its cells, or none.
func _by_the_wall(c: MapCanvas, room: Room, look: String, corner := false, back := Vector2i.ZERO) -> Rect2i:
	var places := _wall_places(c, room, SpriteBank.thing_size(look), back)
	if places.is_empty():
		return Rect2i()
	c.shuffle(places)
	if corner: # (the nearest to one)
		places.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	_stand(c, look, places[0][0], places[0][1])
	return places[0][0]


## Where something `size` big may stand against a wall of the room: [cells, turn, how far from
## the nearest corner] each.
func _wall_places(c: MapCanvas, room: Room, size: Vector2i, wanted := Vector2i.ZERO) -> Array:
	var places: Array = []
	for back in MapCanvas.DIRECTIONS:
		if wanted != Vector2i.ZERO and back != wanted:
			continue
		var along := Vector2i(absi(back.y), absi(back.x))
		var span := size if along.x != 0 else Vector2i(size.y, size.x)
		var length := (room.area.size.x if along.x != 0 else room.area.size.y) - size.x
		var deep := room.area.size.y if along.x != 0 else room.area.size.x
		if deep < size.y + 2:
			continue
		for k in length + 1:
			var at := room.area.position + along * k
			if back.x > 0:
				at.x = room.area.end.x - span.x
			elif back.y > 0:
				at.y = room.area.end.y - span.y
			var rect := Rect2i(at, span)
			if not c.is_empty(rect):
				continue
			var behind := Rect2i(rect.position + back * (span if back.x + back.y < 0 else Vector2i.ZERO), span)
			behind = Rect2i(Vector2i(rect.position.x - 1 if back.x < 0 else rect.end.x if back.x > 0 else rect.position.x,
				rect.position.y - 1 if back.y < 0 else rect.end.y if back.y > 0 else rect.position.y), along * (size.x - 1) + Vector2i.ONE)
			if not MapPieces.rect_cells(behind).all(func(cell: Vector2i) -> bool: return c.get_kind(cell) in [WallKind.BRICK, WallKind.INTERIOR, WallKind.LOG_WALL]):
				continue
			var before := Rect2i(rect.position - back * span, span)
			before = Rect2i(Vector2i(rect.end.x if back.x < 0 else rect.position.x - 2 if back.x > 0 else rect.position.x,
				rect.end.y if back.y < 0 else rect.position.y - 2 if back.y > 0 else rect.position.y), along * size.x + back.abs() * 2)
			if not MapPieces.rect_cells(before).all(func(cell: Vector2i) -> bool: return c.is_free(cell)):
				continue
			places.append([rect, Vector2.UP.angle_to(Vector2(back)), mini(k, length - k)])
	return places


## Things side by side along one wall, as in a kitchen: as many of `looks` as fit.
func _row(c: MapCanvas, room: Room, looks: Array) -> void:
	for count in range(looks.size(), 0, -1):
		var wide := 0
		for look: String in looks.slice(0, count):
			wide += SpriteBank.thing_size(look).x
		var places := _wall_places(c, room, Vector2i(wide, 1))
		if places.is_empty():
			continue
		c.shuffle(places)
		places.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
		var rect: Rect2i = places[0][0]
		var turn: float = places[0][1]
		var along := Vector2(1, 0).rotated(turn).round()
		var at := Vector2(rect.position) + Vector2(rect.size) / 2.0 - along * wide / 2.0
		for look: String in looks.slice(0, count):
			var size := SpriteBank.thing_size(look)
			var middle := at + along * size.x / 2.0
			var span := Vector2(size) if along.x != 0.0 else Vector2(size.y, size.x)
			_stand(c, look, Rect2i(Vector2i((middle - span / 2.0).round()), Vector2i(span)), turn)
			at += along * size.x
		return


# --- The other floors ------------------------------------------------------------------------------------

func build_level(c: MapCanvas, request: Dictionary, area: Rect2i, offset: Vector2i) -> void:
	var known: Dictionary = _requests.get(request["stairs"], {})
	if known.is_empty():
		super(c, request, area, offset)
		if request["kind"] == "basement":
			MapGenerator.floors.append({"rect": area, "kind": "cellar_floor", "inside": true})
			_light(Vector2(area.position) + Vector2(area.size) * Vector2(0.25, 0.5), WARM, "room", c)
			_light(Vector2(area.position) + Vector2(area.size) * Vector2(0.75, 0.5), Color(1.0, 0.36, 0.28), "tube", c)
		return
	var shape: Dictionary = request["stairs"]
	var building := Rect2i(request["building"].position + offset, request["building"].size)
	var own: Dictionary = known["own"]
	own["area"] = building
	c.fill(area, WallKind.AIR if request["kind"] == "upper" else WallKind.BORDER)
	c.fill(building, WallKind.EMPTY)
	if request["kind"] == "upper":
		var ground: Frame = known["frame"]
		var rows: Array = known["rows"]
		var frame := Frame.new(building.position, Vector2i(rows[0].length(), rows.size()), ground.turns, ground.mirror)
		var plan := _draw_plan(c, frame, rows, false)
		c.mark_indoor(building.grow(-1))
		MapGenerator.coats.append([building, own["paint"]])
		for cell: Vector2i in plan["rooms"].get("O", []):
			c.set_kind(cell, WallKind.AIR)
			c.kept_clear[cell] = true
			for step in MapCanvas.DIRECTIONS + MapCanvas.DIAGONALS:
				c.kept_clear[cell + step] = true
		var steps: Array = []
		for key: String in plan["steps"]:
			steps.append_array(plan["steps"][key])
		plan["rooms"]["h"].append_array(steps)
		c.draw_stairs(shape, offset, true)
		var before := MapCanvas._bounds(MapCanvas.landing(shape, true))
		_reserve(c, Rect2i(before.position + offset, before.size).grow(1))
		_floors_of(c, plan["rooms"], own, 1)
		_around_hole(c, "hole_rim", plan["rooms"].get("O", []))
		_keep_doors(c, plan["doors"])
		_rooms_of(c, plan["rooms"], own, 1)
	else:
		_cellar(c, building, shape, offset, own)
	if known["generator"] and not _place_generator(c, building.grow(-1)):
		for attempt in 30: # (then on the ground after all)
			var at := Vector2i(c.rng.randi_range(6, layout["rows"][0].length() * MapLayouts.TILE_SIZE - 36), c.rng.randi_range(6, layout["rows"].size() * MapLayouts.TILE_SIZE - 36))
			if _place_generator(c, Rect2i(at, Vector2i(30, 30))):
				break


## A storeroom under the house: high shelves along the walls and in rows, boxes, wine, and in a
## corner where one washes.
func _cellar(c: MapCanvas, building: Rect2i, shape: Dictionary, offset: Vector2i, own: Dictionary) -> void:
	c.outline(building, WallKind.BRICK)
	c.mark_indoor(building.grow(-1))
	c.draw_stairs(shape, offset, true)
	_reserve(c, Rect2i(MapCanvas._bounds(shape["rails"]).position + offset, MapCanvas._bounds(shape["rails"]).size))
	MapGenerator.floors.append({"rect": building.grow(-1), "kind": "cellar_floor", "inside": true})
	# One wall across, clear of the stairs, with two ways through.
	var lying := building.size.x >= building.size.y
	var long := building.size.x if lying else building.size.y
	var wide := building.size.y if lying else building.size.x
	var along := Vector2i.RIGHT if lying else Vector2i.DOWN
	var side := Vector2i(along.y, along.x)
	var rooms: Array[Rect2i] = [building.grow(-1)]
	var cuts := range(9, long - 9)
	c.shuffle(cuts)
	for cut: int in cuts:
		var line := MapCanvas.line_cells(building.position + along * cut + side, building.position + along * cut + side * (wide - 2))
		if not line.all(func(cell: Vector2i) -> bool: return c.is_empty(Rect2i(cell, Vector2i.ONE).grow(1).intersection(building.grow(-1)))):
			continue
		var doors: Array[Vector2i] = []
		for k in line.size():
			if k in [2, 3, line.size() - 4, line.size() - 3]:
				doors.append(line[k])
			else:
				c.set_kind(line[k], WallKind.INTERIOR)
		_keep_doors(c, doors)
		rooms = [Rect2i(building.position + Vector2i.ONE, along * (cut - 1) + side * (wide - 2)),
			Rect2i(building.position + along * (cut + 1) + side, along * (long - cut - 2) + side * (wide - 2))]
		break
	for k in rooms.size():
		var room := Room.new()
		room.area = rooms[k]
		room.level = -1
		room.house = own
		if k == 0:
			for look: String in ["washer", "boiler", "basket"]:
				_by_the_wall(c, room, look)
		for look: String in ["shelf", "shelf", "wine_rack", "shelf_small", "cartons", "barrel", "barrel", "carton", "workbench"]:
			if c.chance(0.7):
				_by_the_wall(c, room, look)
		for n in 2:
			var spot := c.find_spot(Vector2i(4, 1) if c.chance(0.5) else Vector2i(1, 4), room.area.grow(-2), 2)
			if spot.has_area():
				MapGenerator.add_thing(c, "shelf", (Vector2(spot.position) + Vector2(spot.size) / 2.0) * Rules.CELL_SIZE, 0.0 if spot.size.x > 1 else PI / 2.0)
		var boxes := _drop(c, "cartons", room.area.grow(-1), 1)
		_light(Vector2(room.area.position) + Vector2(room.area.size) / 2.0 + (Vector2(0.0, 1.5) if boxes.has_area() else Vector2.ZERO), WARM, "room", c)
	c.place_against_wall(building.grow(-1), WallKind.LOCKER, 1)
	if c.chance(0.6):
		c.place_against_wall(building.grow(-1), WallKind.CHEST)


## The gates close the streets more often than not.
func _good_gates(c: MapCanvas, options: Array) -> Array:
	var ends := options.filter(func(gate: Array) -> bool:
		return _roads.any(func(road: Rect2i) -> bool: return road.has_point(gate[0] - gate[1]) and road.has_point(gate[0] + gate[1] * Rules.GATE_WIDTH)))
	return ends if ends.size() >= 2 and c.chance(0.65) else options


func _generators_elsewhere() -> int:
	return _generators_below
