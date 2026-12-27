"""The look of the outdoor styles (scripts/map/themes/style_theme.gd): snow, summer camp, farm,
fair and junkyard each have ground, trees, walls, things and big things of their own.

    python tools/outdoor_sprites.py [--preview FOLDER]   just this
    python tools/make_sprites.py                         everything, this too

sprites/outdoor/<style>/: drawn instead of the ordinary picture of the same name
(SpriteBank.skinned()). As indoors, only the picture changes, never the rules: a "shed" is a
thing one can't look over, whether it is a tent, a stall or a pressed car.
sprites/outdoor/hitboxes.json: the solid pixels of the big things ("cars") and the trees.
sprites/ground/: what is painted on the ground, and the floors of the buildings.
"""
import json
import math
import os
import sys

from PIL import Image

import indoor_sprites as ins
import make_sprites as ms

OUT = os.path.join(ms.OUT, "outdoor")
T = ms.T
_ring, _rim, _hash, _noise = ins._ring, ins._rim, ms._hash, ms._noise

ms.PALETTE.update({
    "snow": ((120, 134, 160), (164, 178, 202), (208, 218, 234)),
    "snow_blue": ((92, 108, 140), (130, 148, 182), (172, 190, 216)),
    "ice": ((74, 112, 142), (112, 154, 182), (166, 202, 222)),
    "ice_crack": ((150, 184, 206), (190, 216, 230), (222, 236, 244)),
    "log_warm": ((98, 56, 30), (146, 90, 50), (186, 126, 78)),
    "log_warm_dark": ((66, 36, 20), (98, 58, 32), (128, 80, 48)),
    "pine": ((14, 48, 40), (24, 72, 56), (44, 98, 74)),
    "pine_light": ((28, 74, 54), (46, 102, 72), (78, 136, 92)),
    "canvas": ((78, 84, 46), (112, 118, 68), (146, 152, 96)),
    "canvas_dark": ((56, 60, 34), (82, 88, 50), (108, 114, 70)),
    "canvas_orange": ((140, 70, 26), (194, 106, 44), (228, 148, 80)),
    "canvas_blue": ((36, 66, 100), (56, 96, 140), (92, 136, 182)),
    "moss": ((58, 76, 46), (84, 106, 64), (116, 140, 88)),
    "barn_red": ((94, 28, 24), (138, 44, 38), (176, 74, 62)),
    "barn_white": ((150, 146, 136), (196, 192, 180), (228, 224, 212)),
    "straw_dark": ((102, 76, 30), (152, 118, 50), (190, 156, 80)),
    "corn_leaf": ((44, 84, 32), (68, 116, 46), (102, 152, 66)),
    "corn": ((170, 128, 24), (222, 180, 50), (248, 218, 106)),
    "pumpkin": ((140, 62, 14), (202, 100, 26), (236, 146, 62)),
    "tin_green": ((36, 70, 56), (56, 100, 80), (88, 136, 114)),
    "mud_water": ((56, 52, 40), (82, 76, 58), (116, 110, 86)),
    "tractor": ((30, 80, 34), (46, 118, 50), (84, 156, 82)),
    "harvester": ((140, 34, 22), (196, 58, 36), (228, 102, 74)),
    "stripe_red": ((130, 26, 34), (190, 44, 50), (224, 90, 88)),
    "stripe_white": ((160, 152, 138), (212, 204, 188), (240, 234, 220)),
    "teal": ((18, 84, 88), (32, 124, 126), (72, 168, 166)),
    "sunny": ((168, 116, 20), (222, 166, 44), (248, 206, 98)),
    "violet": ((74, 40, 104), (112, 66, 152), (154, 108, 194)),
    "candy": ((160, 60, 104), (214, 100, 148), (242, 156, 192)),
    "bulb": ((214, 170, 80), (250, 220, 130), (255, 246, 206)),
    "speaker": ((18, 18, 22), (32, 32, 38), (54, 54, 62)),
    "rust_red": ((86, 40, 24), (126, 62, 36), (164, 92, 58)),
    "rust_dark": ((56, 30, 22), (82, 46, 32), (110, 66, 48)),
    "scrap_blue": ((34, 54, 72), (54, 80, 104), (86, 114, 140)),
    "scrap_green": ((44, 62, 44), (68, 92, 66), (100, 126, 96)),
    "scrap_yellow": ((116, 92, 34), (160, 130, 54), (196, 168, 90)),
    "dry": ((74, 66, 36), (108, 98, 56), (142, 132, 82)),
    "dry_dark": ((50, 44, 26), (76, 68, 40), (102, 92, 58)),
    "oil": ((16, 18, 26), (28, 32, 44), (58, 54, 84)),
    "appliance": ((124, 126, 122), (170, 172, 166), (206, 208, 200)),
    "coal": ((14, 12, 12), (28, 24, 24), (50, 42, 40)),
    "ember": ((150, 40, 12), (216, 86, 24), (252, 168, 70)),
})


# --- Patterns: (material, height bump) at tile pixel (x, y); u along a wall, v across it ---

def _logs_along(v, light, dark):
    row = v % 5
    return (light if row else dark), 1.2 - abs(row - 2.5) * 0.5


def _snowed(under, least=0.45, seed=201):
    """`under` with snow lying on it in clumps."""
    def at(x, y, u, v):
        n = _noise(x // 2, y // 2, seed) * 0.6 + _noise(x, y, seed + 1) * 0.4
        return ("snow", 1.4 + n) if n > least else under(x, y, u, v)
    return at


def _of(name):
    """An ordinary pattern of make_sprites (called before ms.pattern is swapped)."""
    ordinary = ms.pattern
    return lambda x, y, u, v: ordinary(name, u, v, True) if name in ("planks", "picket", "log") else ordinary(name, x, y)


def snow_wall(x, y, u, v):
    """A log wall from above: snow along its top, the logs' faces on both sides."""
    if 4 + _noise(u, 1, 203) * 2 <= v <= 11 - _noise(u, 2, 203) * 2:
        return "snow", 2.4 + _noise(x, y, 204) * 0.4
    return _logs_along(v, "log_warm_dark", "wood_dark")


def boards(x, y, u, v):
    return ("wood" if u % 5 else "wood_dark"), (0.4 if u % 5 else -0.8) + _noise(x, y, 205) * 0.3


def ice_blocks(x, y, u, v):
    if x % 8 == 7 or y % 8 == 7:
        return "snow_blue", -0.8
    return ("ice_crack" if (x + y) % 8 == 2 else "ice"), 0.8 + _noise(x, y, 206) * 0.3


def snow_drift(x, y, u, v):
    return ("snow" if _rim(x, y) > 1 or _noise(x, y, 207) > 0.4 else "snow_blue"), _noise(x // 3, y // 3, 208) * 1.6


def snow_rock(x, y, u, v):
    if _rim(x, y) > 3 and _noise(x // 2, y // 2, 209) > 0.25 or _noise(x // 2, y // 2, 210) > 0.72:
        return "snow", 2.0 + _noise(x, y, 211) * 0.5
    return "stone", _noise(x // 2, y // 2, 8) * 1.4


def ice(x, y, u, v):
    crack = abs((x * 3 + y * 5 + int(_noise(x // 4, y // 4, 212) * 6)) % 32 - 16)
    return ("ice_crack" if crack == 0 or (x == 11 and 3 < y < 10) else "ice"), 0.1


def reeds(x, y, u, v):
    ear = (x + (y // 4) * 2) % 4
    return ("snow" if ear == 2 and y % 4 < 2 else "dry" if ear else "snow_blue"), 1.6 if ear == 2 else 0.4


def warm_logs(x, y, u, v):
    return _logs_along(v, "log_warm", "log_warm_dark")


def tent(x, y, u, v):
    """Canvas over a pole: it falls toward every open side, with seams and cords."""
    rim = _rim(x, y)
    if rim == 0:
        return "canvas_dark", -2.0
    return ("canvas_dark" if u % 8 == 0 else "canvas"), min(rim, 12) * 0.55 - 2.0 + _noise(x, y, 213) * 0.2


def picnic(x, y, u, v):
    """A table with a chequered cloth."""
    if _rim(x, y) < 2:
        return "wood_light", 0.0
    if _ring(x, y, 5, 5, 2.6) <= 1.0:
        return "white", 1.0
    return ("stripe_red" if (x // 2 + y // 2) % 2 else "cloth"), 0.5


def firewood(x, y, u, v):
    """Split logs in a stack, their cut ends up."""
    d = _ring((x + (y // 5) * 2) % 5, y % 5, 2.5, 2.5, 2.5)
    if d > 1.0:
        return "wood_dark", -1.6
    return ("wood_light" if d > 0.35 else "log_warm"), 1.2 - d * 0.8


def mossy(x, y, u, v):
    n = _noise(x // 2, y // 2, 214)
    return ("moss" if n > 0.55 else "stone"), n * 1.4 + _noise(x, y, 215) * 0.4


def barn(x, y, u, v):
    if v in (0, 1, 14, 15):
        return "barn_white", 1.0
    return ("barn_red" if u % 4 else "rust_dark"), (0.5 if u % 4 else -0.8) + _noise(x, y, 216) * 0.3


def rail_fence(x, y, u, v):
    if u < 3:
        return "barn_white", 2.2
    return ("barn_white" if v in (1, 2, 5, 6) else "earth"), (1.2 if v in (1, 2, 5, 6) else -2.4)


def hay(x, y, u, v):
    if y in (4, 11):
        return "wood_dark", 0.4
    n = _noise(x, y, 217)
    return ("straw" if n > 0.35 else "straw_dark"), n * 1.2


def tin(x, y, u, v):
    return ("tin_green" if u % 4 or _noise(x, y, 218) > 0.2 else "rust_red"), (1.4 if u % 4 in (1, 2) else 0.0)


def pumpkins(x, y, u, v):
    cx, cy = (4, 5) if x < 8 else (12, 11)
    d = _ring(x, y, cx, cy, 4.2)
    if d > 1.0:
        d = _ring(x, y, cx, (cy + 8) % 16, 3.2)
        if d > 1.0:
            return "corn_leaf", _noise(x, y, 219) * 0.8 - 1.0
    if d < 0.22:
        return "leaf_dark", 2.6
    return "pumpkin", 2.2 - d * 1.4 - (0.7 if x % 3 == 0 else 0.0)


def trough(x, y, u, v):
    if _rim(x, y) < 3:
        return "metal", 1.4
    return ("corn" if _noise(x, y, 220) > 0.4 else "straw"), -0.6 + _noise(x, y, 221)


def corn(x, y, u, v):
    """Maize: long leaves to both sides of each stalk, a cob here and there."""
    k, row = x % 8, y % 8
    if k in (3, 4) and row in (2, 3, 4):
        return "corn", 2.2
    if (k + row) % 8 in (3, 4) or (k - row) % 8 in (3, 4):
        return "corn_leaf", 1.6
    return ("leaf_dark" if _noise(x, y, 222) > 0.4 else "earth"), 0.0


def muddy(x, y, u, v):
    return "mud_water", (math.sin(x * 0.6 + math.sin(y * 0.5) * 2.0) + 1.0) * 0.25


def painted_planks(x, y, u, v):
    if v in (0, 15):
        return "sunny", 1.2
    return ("stripe_red" if u // 4 % 2 else "stripe_white"), (-0.6 if u % 4 == 0 else 0.3)


def cream_cloth(x, y, u, v):
    return "stripe_white", math.sin(u * 0.8) * 0.8


def fair_fence(x, y, u, v):
    if u < 2:
        return "sunny", 2.0
    return ("teal" if u // 4 % 2 else "sunny"), (0.8 if 1 < v < 6 else 0.0)


def awning(x, y, u, v):
    """The striped roof of a stall, scalloped along its open sides."""
    rim = _rim(x, y)
    if rim < 2:
        return ("stripe_white" if (x // 4 + y // 4) % 2 else "sunny"), -1.6
    return ("stripe_red" if x // 4 % 2 else "stripe_white"), min(rim, 8) * 0.35


def prizes(x, y, u, v):
    for cx, cy, r, name in ((4, 4, 3.0, "candy"), (12, 4, 2.6, "sunny"), (5, 12, 2.6, "teal"), (12, 12, 3.0, "violet")):
        d = _ring(x, y, cx, cy, r)
        if d <= 1.0:
            return name, 2.4 - d * 1.2
    return "wood_light", 0.0


def loudspeaker(x, y, u, v):
    d = _ring(x % 16, y % 16, 8, 8, 6.0)
    if d <= 1.0:
        return ("metal_dark" if 0.75 < d or d < 0.3 else "black"), 0.6 if d > 0.75 else 0.2
    return "speaker", 1.2


def fair_bench(x, y, u, v):
    return ("teal" if y // 5 % 2 else "sunny"), (-1.2 if y % 5 == 4 else 0.6)


def pedestal(x, y, u, v):
    """A drum the circus animals stood on: stars round its side."""
    rim = _rim(x, y)
    if rim < 3:
        return ("sunny" if (x + y) % 6 < 3 else "stripe_red"), 0.0
    return ("bulb" if _ring(x, y, 8, 8, 2.5) <= 1.0 else "violet"), 1.6


def pennants(x, y, u, v):
    k = u // 4 % 4
    return ("stripe_red", "sunny", "teal", "candy")[k], math.sin(u * 0.8) * 0.5


def rusty_sheets(x, y, u, v):
    sheet = ("rust_red", "scrap_blue", "rust_red", "scrap_green")[u // 8 % 2 * 2 + (v // 8)]
    return (sheet if _noise(x, y, 223) > 0.22 else "rust_dark"), (1.2 if u % 4 in (1, 2) else 0.0)


def sheet_fence(x, y, u, v):
    if u == 0:
        return "metal_dark", 1.8
    return ("scrap_blue" if u < 8 else "rust_red") if _noise(x, y, 224) > 0.25 else "rust_dark", (0.9 if u % 3 else 0.0)


def weeds(x, y, u, v):
    n = _noise(x, y, 5) + _noise(x // 2, y // 2, 6) * 0.8
    return ("dry" if n > 0.6 else "dry_dark" if n > 0.3 else "moss"), n * 1.6


def dead_grass(x, y, u, v):
    ear = (x + (y // 4) * 2) % 4
    return ("dry" if ear else "dry_dark"), (1.6 if ear == 2 else 0.4) + _noise(x, y, 225) * 0.5


def appliances(x, y, u, v):
    if x == 15 or y == 15:
        return "void", -1.6
    d = _ring(x, y, 7.5, 9, 4.6)
    if d <= 1.0:
        return ("metal" if d > 0.6 else "oil"), (1.2 if d > 0.6 else -0.4)   # a washing machine's door
    if y < 3 and x in (3, 5, 11):
        return "black", 0.4
    return ("appliance" if _noise(x, y, 226) > 0.12 else "rust_red"), 0.8


def pressed(x, y, u, v):
    """Cars pressed into cubes: crumpled sheet metal of all colours."""
    if x == 15 or y == 15:
        return "void", -2.0
    k = int(_noise(x // 5, y // 3, 227) * 5)
    fold = (x + y * 2) % 5 == 0
    return ("scrap_blue", "rust_red", "scrap_yellow", "scrap_green", "metal")[min(k, 4)], (-1.0 if fold else 0.9) + _noise(x, y, 228) * 0.8


def heap(x, y, u, v):
    k = int(_noise(x // 3, y // 3, 229) * 7)
    return ("rust_dark", "rust_red", "metal", "scrap_blue", "rubber", "scrap_yellow", "metal_dark")[min(k, 6)], _noise(x, y, 230) * 2.2


def pipes(x, y, u, v):
    row = y % 5
    if row == 4 or y == 15:
        return "void", -1.6
    if x < 2:
        return ("black" if row in (1, 2) else "metal"), 0.4
    return ("rust_red" if y // 5 % 2 else "metal"), 1.8 - abs(row - 1.5) * 0.9


def oily(x, y, u, v):
    n = math.sin(x * 0.7 + math.sin(y * 0.5) * 2.2)
    return ("violet" if n > 0.92 else "teal" if n < -0.94 else "oil"), 0.2


# style -> wall kind (as in make_sprites.TILE_KINDS) -> pattern
STYLES = {
    "snow": {"brick wall": snow_wall, "log wall": snow_wall, "interior wall": boards, "wooden fence": _snowed(_of("planks"), 0.5),
             "picket fence": _snowed(_of("picket"), 0.55), "hedge": _snowed(_of("leaf_dark"), 0.4), "tall hedge": _snowed(_of("leaf_dark"), 0.45),
             "bush": _snowed(_of("leaf_dark"), 0.35), "furniture": _snowed(_of("crates"), 0.55), "shed": ice_blocks, "rock": snow_rock,
             "low rock": snow_drift, "log pile": _snowed(_of("logs"), 0.5), "water": ice, "wheat": reeds},
    "camp": {"brick wall": warm_logs, "log wall": warm_logs, "interior wall": boards, "furniture": picnic, "shed": tent,
             "rock": mossy, "low rock": mossy, "log pile": firewood, "bush": _of("leaf"), "hedge": _of("leaf_dark")},
    "farm": {"brick wall": barn, "log wall": barn, "interior wall": boards, "wooden fence": rail_fence, "furniture": hay, "shed": tin,
             "low rock": pumpkins, "log pile": trough, "rock": mossy, "wheat": corn, "water": muddy, "bush": _of("leaf")},
    "fair": {"brick wall": painted_planks, "log wall": painted_planks, "interior wall": cream_cloth, "wooden fence": fair_fence,
             "furniture": prizes, "shed": awning, "low rock": loudspeaker, "log pile": fair_bench, "rock": pedestal, "laundry": pennants},
    "junkyard": {"brick wall": rusty_sheets, "log wall": rusty_sheets, "interior wall": ins.cinder, "wooden fence": sheet_fence,
                 "picket fence": ins.mesh, "hedge": weeds, "tall hedge": weeds, "bush": weeds, "furniture": appliances, "shed": pressed,
                 "rock": heap, "low rock": ins.tyres, "log pile": pipes, "water": oily, "wheat": dead_grass},
}


# --- The big things ------------------------------------------------------------------------

def thing(draw):
    """draw(c, hw, hl), the half sizes in pixels -> as `made` of indoor_sprites.look()."""
    return lambda wide, long: lambda c: draw(c, wide * 8 - 1.0, long * 8 - 1.0)


def snowman(c, hw, hl):
    c.ellipse(0, 3, hw - 2, hw - 2, "snow", 8.0)
    c.ellipse(0, -2, hw * 0.62, hw * 0.62, "snow", 11.0)
    c.capsule([(-hw, -4), (-6, 1)], 1.2, "bark", 10.0)
    c.capsule([(hw, -5), (6, 1)], 1.2, "bark", 10.0)
    c.box(-5, -8, 5, -2, "black", 13.0)
    c.box(-3, -9, 3, -4, "stripe_red", 13.5)
    c.capsule([(0, 0), (0, 6)], 1.2, "pumpkin", 13.0)
    for x in (-2.5, 2.5):
        c.ellipse(x, 0.5, 0.9, 0.9, "black", 14.0, False)


def snowed_car(c, hw, hl):
    ins.car("car_blue")(3, hl / 8.0 + 0.125)(c)
    c.box(-hw + 2, -hl * 0.3, hw - 2, hl * 0.18, "snow", 11.0, True)
    c.box(-hw + 2, hl * 0.5, hw - 3, hl - 4, "snow", 9.0, True)
    c.ellipse(0, -hl * 0.72, hw - 3, hl * 0.18, "snow", 9.0)
    c.ellipse(-hw * 0.3, hl * 0.35, hw * 0.4, 4, "snow_blue", 9.0)


def snowmobile(c, hw, hl):
    for x in (-hw + 3, hw - 3):
        c.capsule([(x, 4), (x, hl - 3), (x * 0.8, hl - 1)], 2.0, "metal", 3.0)
    c.box(-6, -hl, 6, 6, "rubber", 4.0)
    c.box(-8, -hl + 6, 8, 2, "speaker", 7.0, True)
    c.box(-hw + 6, 0, hw - 6, hl - 5, "stripe_red", 8.0, True)
    c.box(-6, 10, 6, 14, "glass", 9.5)
    c.capsule([(-hw + 3, 4), (hw - 3, 4)], 1.2, "black", 10.0)


def sledge(c, hw, hl):
    for x in (-hw + 3, hw - 3):
        c.capsule([(x, -hl + 2), (x, hl - 6), (x * 0.6, hl - 2)], 1.8, "wood_dark", 3.0)
    for k in range(5):
        c.box(-hw + 2, -hl + 4 + k * 10, hw - 2, -hl + 10 + k * 10, "wood_light", 5.0, True)
    c.box(-hw + 4, -hl + 8, hw - 4, 4, "quilt", 8.0, True)
    c.box(-hw + 4, -8, hw - 4, -6, "wood_dark", 9.0)


def igloo(c, hw, hl):
    r = hw - 1
    c.box(-13, 0, 13, hl, "ice", 8.0, True)
    c.box(-7, 14, 7, hl, "void", 9.0)
    for k, top in ((1.0, 10.0), (0.78, 13.0), (0.54, 15.0), (0.28, 16.0)):
        c.ellipse(0, -5, r * k, r * k * 0.88, "ice_crack" if k in (0.78, 0.28) else "snow", top)
    for k in range(10):
        a = k * math.tau / 10 + 0.2
        c.capsule([(math.cos(a) * r * 0.6, math.sin(a) * r * 0.55 - 5), (math.cos(a) * r * 0.9, math.sin(a) * r * 0.8 - 5)], 0.8, "snow_blue", 15.5)


def plough(c, hw, hl):
    ins.car("harvester")(4, 7)(c)
    c.box(-hw + 4, -hl + 4, hw - 4, 2, "metal_dark", 9.0)
    c.box(-hw + 6, -hl + 6, hw - 6, 0, "snow", 12.0, True)
    c.triangle((-hw, hl - 12), (hw, hl - 12), (0, hl), "hazard", 11.0)
    c.box(-hw, hl - 12, hw, hl - 7, "hazard", 12.0, True)
    c.box(-3, hl * 0.2, 3, hl * 0.28, "ember", 14.0)


def stump(c, hw, hl):
    c.ellipse(0, 0, hw - 2, hw - 2, "bark", 5.0)
    c.ellipse(0, 0, hw - 5, hw - 5, "wood_light", 6.5, False)
    c.ellipse(0, 0, 4, 4, "wood", 6.8, False)
    c.ellipse(0, 0, 2, 2, "wood_light", 7.0, False)
    c.capsule([(2, -2), (hw - 2, hl - 3)], 1.4, "wood_dark", 10.0)
    c.box(-3, -5, 4, 0, "metal", 11.0, True)


def canoe(color):
    def draw(c, hw, hl):
        for y in (-hl * 0.5, hl * 0.5):
            c.box(-hw + 1, y - 2.5, hw - 1, y + 2.5, "wood_dark", 3.0)
        c.ellipse(0, 0, hw - 5, hl - 1, color, 10.0)
        c.capsule([(0, -hl + 6), (0, hl - 6)], 1.3, "wood_light", 12.5)
        for y in (-hl * 0.4, 0, hl * 0.4):
            c.box(-hw + 7, y - 1, hw - 7, y + 1, "wood_dark", 11.6)
    return draw


def ridge_tent(color, seam):
    def draw(c, hw, hl):
        def inside(lx, ly):
            if abs(lx) > hw - 2 or abs(ly) > hl - 1:
                return -1.0
            return (1.0 - abs(lx) / (hw - 1)) ** 2
        c.shape(inside, color, 13.0)
        c.box(-1, -hl + 1, 1, hl - 1, seam, 14.0)
        for y in (-hl * 0.45, hl * 0.35):
            c.box(-hw + 3, y - 0.6, hw - 3, y + 0.6, seam, 5.0)
        c.triangle((-hw * 0.45, hl), (hw * 0.45, hl), (0, hl * 0.35), "void", 13.5)
        for x in (-hw + 1, hw - 1):
            for y in (-hl + 2, hl - 2):
                c.ellipse(x, y, 1.6, 1.6, "wood_light", 5.0)
    return draw


def hearth(c, hw, hl):
    """A ring of stones round charred logs: the flames are the game's (MapLife)."""
    for k in range(9):
        a = k * math.tau / 9
        c.ellipse(math.cos(a) * (hw - 5), math.sin(a) * (hw - 5), 5, 5, "stone" if k % 2 else "stone_light", 7.0)
    c.ellipse(0, 0, hw - 8, hw - 8, "coal", 2.5, False)
    for a in (0.3, 1.4, 2.5):
        c.capsule([(math.cos(a) * -10, math.sin(a) * -10), (math.cos(a) * 10, math.sin(a) * 10)], 2.4, "bark", 5.0)
    c.ellipse(0, 0, 5, 5, "ember", 5.5)


def oil_drum(c, hw, hl):
    """A drum with a fire in it, on a few bricks; the flames are the game's (MapLife)."""
    for k in range(4):
        a = k * math.tau / 4 + 0.78
        c.ellipse(math.cos(a) * (hw - 6), math.sin(a) * (hw - 6), 6, 6, "stone", 3.0)
    c.ellipse(0, 0, hw - 5, hw - 5, "rust_red", 11.0)
    c.ellipse(0, 0, hw - 8, hw - 8, "coal", 13.0, False)
    c.ellipse(0, 0, hw - 13, hw - 13, "ember", 14.0)


def log_seat(c, hw, hl):
    c.capsule([(0, -hl + 6), (0, hl - 6)], hw - 7, "log_warm", 6.0)
    c.capsule([(0, -hl + 7), (0, hl - 7)], 3.0, "wood_light", 6.6)


def tractor(c, hw, hl):
    for x in (-hw, hw - 8):
        c.box(x, -hl + 3, x + 8, -4, "tyre", 9.0, True)
        c.box(x + 2, -hl + 8, x + 6, -hl + 12, "corn", 9.5)
    for x in (-hw + 3, hw - 9):
        c.box(x, hl - 17, x + 6, hl - 3, "tyre", 6.0, True)
    c.box(-hw + 9, -4, hw - 9, hl, "tractor", 8.0, True)
    c.box(-hw + 8, -hl + 5, hw - 8, 0, "tractor", 11.0, True)
    c.box(-hw + 10, -hl + 8, hw - 10, -4, "glass", 12.5)
    c.box(-1.5, hl * 0.45, 1.5, hl * 0.55, "black", 12.0)
    c.box(-7, hl - 2.5, -4, hl, "light", 8.6)
    c.box(4, hl - 2.5, 7, hl, "light", 8.6)


def round_bale(c, hw, hl):
    c.box(-hw + 1, -hl + 1, hw - 1, hl - 1, "straw", 9.0, True)
    for y in range(int(-hl) + 4, int(hl), 5):
        c.box(-hw + 1, y, hw - 1, y + 1, "straw_dark", 9.6, True)
    c.ellipse(0, 0, 3, hl * 0.7, "corn", 9.4)


def hay_wagon(c, hw, hl):
    for y in (-hl + 10, hl - 22):
        for x in (-hw, hw - 5):
            c.box(x, y, x + 5, y + 13, "tyre", 5.0, True)
    c.box(-hw + 3, -hl, hw - 3, hl - 12, "wood_dark", 6.0)
    c.box(-1.5, hl - 14, 1.5, hl, "metal_dark", 5.0)
    for k in range(int(hl * 2 - 14) // 15):
        c.box(-hw + 5, -hl + 2 + k * 15, hw - 5, -hl + 15 + k * 15, "straw", 11.0, True)
        c.box(-hw + 5, -hl + 8 + k * 15, hw - 5, -hl + 9.5 + k * 15, "straw_dark", 11.6)


def scarecrow(c, hw, hl):
    c.capsule([(-hw + 1, 0), (hw - 1, 0)], 1.8, "wood_dark", 6.0)
    c.box(-hw + 4, -4, hw - 4, 7, "quilt", 8.0, True)
    c.box(-3, 1, 3, 6, "stripe_red", 9.0)
    for x in (-hw + 3, hw - 3):
        c.ellipse(x, 0, 3, 3, "straw", 7.5)
    c.ellipse(0, -2, 7, 7, "straw_dark", 11.0)
    c.ellipse(0, -2, 4, 4, "wood_dark", 14.0)


def well(c, hw, hl):
    c.ellipse(0, 0, hw - 1, hw - 1, "stone", 7.0)
    c.ellipse(0, 0, hw - 7, hw - 7, "void", 9.0, False)
    c.ellipse(-3, -3, 4, 3, "water", 9.2, False)
    c.box(-hw + 2, -2.5, hw - 2, 2.5, "wood", 13.0, True)
    c.box(-2.5, 1, 2.5, 8, "metal", 12.0, True)


def harvester(c, hw, hl):
    c.box(-hw, hl - 14, hw, hl, "metal_dark", 5.0)
    for k in range(int(hw * 2) // 6):
        c.box(-hw + 1 + k * 6, hl - 13, -hw + 4 + k * 6, hl, "corn", 7.0, True)
    c.box(-hw, hl - 19, hw, hl - 13, "harvester", 8.0, True)
    for x in (-hw + 4, hw - 14):
        c.box(x, 2, x + 10, hl - 18, "tyre", 7.0, True)
        c.box(x, -hl + 4, x + 10, -hl + 16, "tyre", 6.0, True)
    c.box(-hw + 9, -hl, hw - 9, hl - 16, "harvester", 10.0, True)
    c.box(-hw + 13, hl - 36, hw - 13, hl - 20, "glass", 13.0)
    c.box(-hw + 14, -hl + 8, hw - 14, -4, "corn", 12.0, True)
    c.box(hw - 12, -hl + 4, hw - 8, 6, "metal", 14.0, True)


def cart_plough(c, hw, hl):
    c.box(-2, -hl, 2, hl, "metal_dark", 5.0)
    for k in range(4):
        y = -hl + 8 + k * 14
        c.capsule([(-hw + 2, y), (hw - 2, y + 7)], 2.0, "rust_red", 6.0)
        for x in (-hw + 5, 0, hw - 5):
            c.triangle((x - 4, y + 2), (x + 4, y + 5), (x, y + 11), "metal", 8.0)


def food_truck(c, hw, hl):
    ins.car("sunny")(3, hl / 8.0 + 0.125)(c)
    c.box(-hw, -hl, hw, hl * 0.25, "sunny", 12.0, True)
    for k in range(8):
        c.box(-hw + 1, -hl + 3 + k * 7, hw * 0.1, -hl + 6.5 + k * 7, "stripe_red" if k % 2 else "stripe_white", 14.0)
        c.box(-hw + 1, -hl + 6.5 + k * 7, hw * 0.1, -hl + 10 + k * 7, "stripe_white", 14.0)
    c.ellipse(hw * 0.5, -hl * 0.4, 5, 5, "metal", 15.0)
    c.ellipse(hw * 0.5, -hl * 0.4, 3, 3, "metal_dark", 15.5, False)
    c.ellipse(hw * 0.5, 0, 4, 6, "pumpkin", 15.0)


def _awning(colors):
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, hl, "wood_dark", 4.0)
        wide = 2 * hw / 7.0
        for k in range(7):
            x = -hw + k * wide
            c.box(x, -hl, x + wide, hl - 9, colors[k % 2], 10.0, True)
            c.ellipse(x + wide / 2, hl - 9, wide / 2, 3, colors[k % 2], 9.0)
        c.box(-hw, -hl, hw, -hl + 2, colors[0], 11.0)
        for k, name in enumerate(("candy", "sunny", "teal", "violet", "pumpkin")):
            c.ellipse(-hw + 6 + k * (2 * hw - 12) / 4, hl - 3.5, 2.6, 2.4, name, 7.0)
    return draw


def booth(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "stripe_red", 7.0)
    for k in range(4):
        def inside(lx, ly, k=k):
            depth = (max(abs(lx), abs(ly))) / (hw - 1)
            wedge = int((math.atan2(ly, lx) + math.pi) / (math.pi / 4)) % 2
            return 1.0 - depth if depth <= 1.0 and wedge == k % 2 else -1.0
        c.shape(inside, "stripe_white" if k % 2 else "teal", 13.0)
    c.ellipse(0, 0, 3.5, 3.5, "sunny", 16.0)


def candy_cart(c, hw, hl):
    for x in (-hw, hw - 4):
        c.box(x, -6, x + 4, 6, "tyre", 5.0, True)
    c.box(-hw + 4, -hl + 4, hw - 4, hl - 8, "candy", 8.0, True)
    c.ellipse(0, -3, hw - 6, hw - 6, "stripe_white", 12.0)
    for k in range(6):
        a = k * math.tau / 6
        c.ellipse(math.cos(a) * 5, math.sin(a) * 5 - 3, 2.6, 2.6, "bulb" if k % 2 else "candy", 13.0)
    for x in (-hw + 6, hw - 6):
        c.capsule([(x, hl - 9), (x, hl - 1)], 1.3, "wood", 7.0)


def balloons(c, hw, hl):
    c.ellipse(0, 0, 4, 4, "metal_dark", 4.0)
    for x, y, name in ((-6, -5, "stripe_red"), (6, -6, "sunny"), (0, 1, "teal"), (-7, 6, "violet"), (7, 5, "candy"), (0, -9, "sunny"), (1, 9, "stripe_red")):
        c.ellipse(x, y, 5.5, 5.5, name, 13.0 + y * 0.1)
        c.ellipse(x - 1.6, y - 1.6, 1.4, 1.4, "white", 15.0)


def carousel(c, hw, hl):
    r = hw
    c.ellipse(0, 0, r, r, "wood_light", 5.0, False)
    for k in range(12):
        def inside(lx, ly, k=k):
            d = math.hypot(lx, ly) / (r * 0.86)
            wedge = int((math.atan2(ly, lx) + math.pi) / (math.pi / 6)) % 12
            return 1.0 - d if d <= 1.0 and wedge == k else -1.0
        c.shape(inside, ("stripe_red", "stripe_white", "teal", "stripe_white")[k % 4], 16.0)
    for k in range(12):
        a = k * math.tau / 12 + 0.26
        c.ellipse(math.cos(a) * r * 0.86, math.sin(a) * r * 0.86, 2.6, 2.6, "bulb", 12.0)
    for k in range(6):
        a = k * math.tau / 6
        c.ellipse(math.cos(a) * (r - 3), math.sin(a) * (r - 3), 3, 3, ("violet", "candy", "sunny")[k % 3], 9.0)
    c.ellipse(0, 0, 6, 6, "sunny", 18.0)


def wreck(color, open_hood):
    def draw(c, hw, hl):
        for x, y in ((-hw, hl * 0.5), (hw - 5, -hl * 0.6)):
            c.box(x, y, x + 5, y + 12, "tyre", 5.0, True)
        c.box(-hw + 1, -hl, hw - 1, hl, color, 6.0, True)
        c.box(-hw + 4, hl * 0.2, hw - 4, hl * 0.45, "void", 7.2)
        c.box(-hw + 4, -hl * 0.6, hw - 4, -hl * 0.35, "void", 7.2)
        c.box(-hw + 3, -hl * 0.32, hw - 3, hl * 0.18, color, 8.5, True)
        if open_hood:
            c.box(-hw + 4, hl * 0.52, hw - 4, hl - 3, "void", 8.0)
            c.box(-hw + 7, hl * 0.58, hw - 8, hl - 7, "metal_dark", 9.0, True)
            c.ellipse(3, hl * 0.72, 4, 4, "rust_red", 10.0)
        else:
            c.capsule([(-hw + 3, hl * 0.6), (hw - 5, hl * 0.86)], 2.0, "rust_dark", 7.0)
        for x, y, r in ((-6, 3, 5), (8, -hl * 0.8, 6), (5, 6, 3)):
            c.ellipse(x, y, r, r * 0.7, "rust_red", 8.9, False)
    return draw


def bus_wreck(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "scrap_yellow", 9.0, True)
    c.box(-hw + 3, hl - 10, hw - 3, hl - 4, "void", 10.0)
    for k in range(6):
        c.box(-hw + 6, -hl + 8 + k * 22, hw - 6, -hl + 9.5 + k * 22, "rust_dark", 10.0)
    for x, y, rx, ry in ((-10, -30, 9, 12), (12, 20, 8, 14), (-6, 50, 12, 8), (10, -60, 10, 7)):
        c.ellipse(x, y, rx, ry, "rust_red", 9.8, False)
    c.box(-12, -14, 10, 6, "void", 10.2)
    c.box(-hw - 1, -20, -hw + 3, -8, "void", 10.0)


def washer_heap(c, hw, hl):
    c.box(-hw, -hl, 2, 3, "appliance", 8.0, True)
    c.ellipse(-6, -5, 4.5, 4.5, "oil", 10.0, False)
    c.box(1, -hl + 4, hw, 7, "scrap_blue", 6.0, True)
    c.box(-hw + 3, 2, 8, hl, "metal", 7.0, True)
    c.box(-hw + 6, 5, 5, hl - 3, "speaker", 9.0)
    c.box(6, 6, hw - 1, hl - 1, "rust_red", 6.0, True)


def bathtub(c, hw, hl):
    c.box(-hw + 1, -hl + 1, hw - 1, hl - 1, "appliance", 6.0, True)
    c.ellipse(0, 1, hw - 5, hl - 6, "scrap_green", 7.5, False)
    c.ellipse(2, 6, 4, 6, "oil", 7.8, False)
    c.box(-2, -hl + 2, 2, -hl + 7, "metal", 10.0, True)


def skip(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "hazard", 7.0)
    c.box(-hw + 3, -hl + 3, hw - 3, hl - 3, "void", 7.5)
    for k in range(16):
        x, y = (_hash(k, 1, 231) * 2 - 1) * (hw - 8), (_hash(k, 2, 231) * 2 - 1) * (hl - 8)
        c.ellipse(x, y, 5, 4, ("rust_red", "metal", "scrap_blue", "wood", "rubber", "appliance")[k % 6], 8.0 + k % 4)


def crane(c, hw, hl):
    for x in (-hw, hw - 13):
        c.box(x, -hl + 6, x + 13, hl * 0.35, "tyre", 6.0)
        for k in range(8):
            c.box(x + 1, -hl + 8 + k * 9, x + 12, -hl + 11 + k * 9, "metal_dark", 7.5, True)
    c.ellipse(0, -hl * 0.3, hw - 9, hw - 9, "scrap_yellow", 11.0)
    c.box(-hw + 12, -hl, hw - 12, -hl * 0.35, "hazard", 12.0, True)
    c.box(-hw + 14, -hl * 0.35, 0, 2, "glass", 14.0)
    c.capsule([(6, -hl * 0.3), (6, hl - 12)], 4.0, "scrap_yellow", 16.0)
    c.ellipse(6, hl - 11, 11, 11, "metal_dark", 15.0)
    c.ellipse(6, hl - 11, 6, 6, "metal", 17.5)


# style -> [(wide, long, drawing)] in cells (StyleTheme.STYLES, "things", uses the same sizes); one
# of 3 x 6 in each: the "car" of the suburb's scenes.
BIG = {
    "snow": [(3, 6, thing(snowed_car)), (2, 2, thing(snowman)), (2, 4, thing(sledge)), (3, 4, thing(snowmobile)), (5, 5, thing(igloo)),
             (4, 8, thing(plough)), (3, 3, thing(hearth))],
    "camp": [(3, 6, thing(canoe("canvas_orange"))), (2, 2, thing(stump)), (2, 4, thing(log_seat)), (3, 3, thing(hearth)),
             (4, 5, thing(ridge_tent("canvas_blue", "sheet"))), (4, 6, thing(ridge_tent("canvas_orange", "stripe_white")))],
    "farm": [(3, 6, thing(tractor)), (3, 8, thing(hay_wagon)), (2, 2, thing(scarecrow)), (2, 3, thing(round_bale)), (3, 3, thing(well)),
             (3, 4, thing(cart_plough)), (5, 7, thing(harvester))],
    "fair": [(3, 6, thing(food_truck)), (4, 4, thing(_awning(("teal", "stripe_white")))), (5, 5, thing(_awning(("violet", "sunny")))),
             (3, 3, thing(booth)), (2, 3, thing(candy_cart)), (2, 2, thing(balloons)), (7, 7, thing(carousel))],
    "junkyard": [(3, 6, thing(wreck("scrap_blue", True))), (3, 5, thing(wreck("rust_red", False))), (4, 10, thing(bus_wreck)),
                 (2, 2, thing(washer_heap)), (2, 3, thing(bathtub)), (3, 4, thing(skip)), (5, 7, thing(crane)), (3, 3, thing(oil_drum))],
}


# --- Trees -----------------------------------------------------------------------------------

def _crown(r, c, dark, light):
    for k in range(7):
        a = k / 7.0 * math.tau
        c.ellipse(math.cos(a) * r * 0.45, math.sin(a) * r * 0.45, r * 0.5, r * 0.5, dark, 12.0)
    c.ellipse(0, 0, r * 0.62, r * 0.62, light, 14.0)


def _conifer(r, c, dark, light, tip):
    """Rings of branches from above, each smaller and higher; full to its edge like the round crowns."""
    c.ellipse(0, 0, r * 0.93, r * 0.93, dark, 5.0, False)
    for ring, (far, top, name) in enumerate(((1.0, 8.0, dark), (0.74, 11.0, light), (0.48, 14.0, dark), (0.26, 17.0, light))):
        count = 11 - ring * 2
        for k in range(count):
            a = (k + ring * 0.5) / count * math.tau
            c.triangle((math.cos(a - 0.34) * r * far * 0.45, math.sin(a - 0.34) * r * far * 0.45),
                       (math.cos(a + 0.34) * r * far * 0.45, math.sin(a + 0.34) * r * far * 0.45),
                       (math.cos(a) * r * far, math.sin(a) * r * far), name, top)
            if tip:
                c.ellipse(math.cos(a) * r * far * 0.78, math.sin(a) * r * far * 0.78, r * 0.13, r * 0.13, tip, top + 1.0)
    c.ellipse(0, 0, r * 0.12, r * 0.12, tip or "pine_light", 19.0)


def _dotted(r, c, name, count, seed, size, top=16.0):
    for k in range(count):
        a, d = _hash(k, 1, seed) * math.tau, math.sqrt(_hash(k, 2, seed)) * r * 0.8
        c.ellipse(math.cos(a) * d, math.sin(a) * d, size, size, name, top)


def tree(style, cells):
    r = cells * 8 - 0.5
    def draw(c):
        if style == "snow":
            _conifer(r, c, "pine", "pine_light", "snow")
        elif style == "camp":
            _conifer(r, c, "pine", "pine_light", None)
        elif style == "farm":
            _crown(r, c, "leaf", "leaf_light")
            _dotted(r, c, "tool_red", 4 + cells * 4, 232, 1.7)
        elif style == "fair":
            _crown(r, c, "leaf_dark", "leaf")
            for k in range(cells * 6):
                a = k / (cells * 6.0) * math.tau
                far = r * (0.66 + 0.16 * math.sin(a * 4))
                c.ellipse(math.cos(a) * far, math.sin(a) * far, 1.5, 1.5, ("bulb", "candy", "bulb", "teal")[k % 4], 17.0)
        else:
            _crown(r, c, "dry_dark", "dry")
            for k in range(6):
                a = k * math.tau / 6 + 0.4
                c.capsule([(0, 0), (math.cos(a) * r * 0.5, math.sin(a) * r * 0.5), (math.cos(a + 0.3) * r * 0.86, math.sin(a + 0.3) * r * 0.86)],
                          1.0 + cells * 0.3, "bark", 17.0)
    return draw


# --- The ground: grey, tinted by the ground colour of the style ----------------------------------

def _speckled(light, dark, tufts, seed, coarse=25, tuft=((0, 0), (1, -1), (-1, -1), (0, -2))):
    def picture():
        spots = set()
        for k in range(tufts):
            x, y = int(_hash(k, 1, seed) * 64), int(_hash(k, 2, seed) * 64)
            spots.update(((x + dx) % 64, (y + dy) % 64) for dx, dy in tuft)
        def at(x, y):
            n = _noise(x, y, seed + 1, 64)
            v = 230 + int(_noise(x // 4, y // 4, seed + 2, 16) * coarse)
            v = 255 if n > 1.0 - light or (x, y) in spots else 175 if n < dark else v
            return (v, v, v)
        return ins._floor(at)
    return picture


def _snow_ground():
    def at(x, y):
        wave = math.sin((x + 6 * math.sin(y * math.tau / 64)) * math.tau / 32) * 7 + math.sin(y * math.tau / 32 + x * math.tau / 64) * 6
        n = _noise(x, y, 233, 64)
        v = 232 + wave + (n - 0.5) * 6
        return (255, 255, 255) if n > 0.985 else (v, v, min(255, v + 4))
    return ins._floor(at)


GROUND = {
    "snow": _snow_ground,
    "camp": _speckled(0.05, 0.12, 60, 234, 30, ((0, 0), (1, 1), (2, 2))),           # pine needles
    "farm": _speckled(0.1, 0.08, 34, 235, 22, ((0, 0), (0, -1), (1, -2), (-1, -2))),
    "fair": _speckled(0.03, 0.1, 8, 236, 34),                                       # trodden bare
    "junkyard": _speckled(0.09, 0.2, 14, 237, 40, ((0, 0), (1, 0), (0, 1))),
}


def lawn(x, y):
    n = ins._grain(x, y, 240, 14) + ins._grain(x // 4, y // 4, 241, 8)
    return (46 + n, 66 + n, 42 + n * 0.8) if _noise(x, y, 242, 64) < 0.95 else (78, 100, 62)


def gravel(x, y):
    v = 74 + ins._grain(x // 2, y // 2, 243, 34) + ins._grain(x, y, 244, 10)
    return (v + 4, v + 1, v - 4)


def plough_land(x, y):
    """Furrows, each with its lit and its dark side."""
    row = (y + int(1.5 * math.sin(x * math.tau / 32))) % 8
    v = (18, 10, 2, -8, -16, -18, -8, 6)[row] + ins._grain(x, y, 245, 12)
    return (78 + v, 58 + v * 0.8, 40 + v * 0.6)


def straw_floor(x, y):
    n = _noise(x, y, 246, 64)
    blade = (x * 2 + y * 3 + int(_noise(x // 8, y // 8, 247, 8) * 9)) % 9 == 0
    v = ins._grain(x, y, 248, 18)
    return (152 + v, 122 + v, 66 + v * 0.7) if blade else (108 + v, 84 + v, 46 + v * 0.7) if n > 0.25 else (84, 64, 38)


def cave_floor(x, y):
    n = _noise(x // 5, y // 5, 249, 12)
    v = 44 + n * 14 + ins._grain(x, y, 250, 10)
    return (24, 23, 28) if _noise(x // 2, y // 2, 251, 32) > 0.95 else (v + 2, v - 1, v + 3)


def snow_path(x, y):
    """Trodden snow, footprints all over it."""
    k = x // 8 + (y // 8) * 8
    fx, fy = 4 + int(_hash(k, 1, 252) * 3) - 1, 4 + int(_hash(k, 2, 252) * 3) - 1
    step = abs(x % 8 - fx) <= 1 and abs(y % 8 - fy) <= 1 and _hash(k, 3, 252) > 0.35
    v = 112 + ins._grain(x, y, 253, 8) - (18 if step else 0)
    return (v - 12, v, v + 24)


def mud(x, y):
    v = ins._grain(x // 3, y // 3, 254, 16) + ins._grain(x, y, 255, 8)
    return (70 + v, 56 + v, 40 + v)


def deck(x, y):
    """The boards of a stage or a fairground."""
    if x % 8 == 7:
        return (52, 38, 28)
    n = _hash(x // 8, (y + (x // 8) * 21) // 32, 256) * 18 + ins._grain(x, y, 257, 8)
    return (52, 38, 28) if (y + (x // 8) * 21) % 32 == 0 else (106 + n, 80 + n, 54 + n * 0.8)


def sawdust(x, y):
    v = ins._grain(x, y, 258, 26) + ins._grain(x // 4, y // 4, 259, 10)
    bit = _noise(x, y, 260, 64)
    if bit > 0.985:
        return ((190, 70, 74), (60, 150, 150), (216, 170, 70))[int(_hash(x, y, 261) * 3)]   # confetti
    return (126 + v, 102 + v, 68 + v * 0.8)


def oily_ground(x, y):
    v = 58 + ins._grain(x // 2, y // 2, 262, 20) + ins._grain(x, y, 263, 8)
    return (v + 6, v, v - 6)


FLOORS = {"lawn": lawn, "gravel": gravel, "plough": plough_land, "straw": straw_floor, "cave": cave_floor, "snow_path": snow_path,
          "mud": mud, "deck": deck, "sawdust": sawdust, "oily": oily_ground}


# --- Hills, windows, fence gaps: the ordinary drawings in other colours ------------------------------

def _stage_top(x, y):
    return (58, 40, 28) if x % 8 == 7 else ((128, 92, 58), (116, 82, 50))[(x // 8) % 2]


def _scrap_top(x, y):
    k = int(_noise(x // 2, y // 2, 270) * 6)
    return ((74, 48, 36), (92, 64, 46), (70, 74, 78), (58, 72, 84), (50, 46, 44), (104, 88, 52))[min(k, 5)]


# style -> (grass, lip, earth, what lies on top or None)
HILLS = {
    "snow": (((132, 148, 176), (150, 166, 192), (176, 190, 212)), (206, 216, 232), ((78, 84, 100), (104, 112, 130), (134, 144, 164)), None),
    "camp": (((44, 62, 42), (52, 72, 48), (66, 88, 58)), (104, 126, 78), ((54, 52, 50), (80, 78, 76), (108, 106, 104)), None),
    "farm": (((82, 78, 40), (94, 90, 48), (114, 110, 62)), (152, 144, 84), ((70, 48, 30), (98, 70, 44), (124, 92, 60)), None),
    "fair": (((116, 82, 50), (128, 92, 58), (140, 104, 68)), (222, 166, 44), ((120, 30, 38), (176, 44, 50), (206, 78, 78)), _stage_top),
    "junkyard": (((74, 48, 36), (92, 64, 46), (104, 88, 52)), (132, 96, 66), ((52, 36, 30), (84, 54, 40), (92, 96, 100)), _scrap_top),
}
# style -> the wood of its windows and fence gaps (dark, middle, light)
WOOD = {"snow": ("log_warm_dark", "log_warm", "snow"), "farm": ("rust_dark", "barn_white", "barn_white"), "fair": ("stripe_red", "sunny", "stripe_white"),
        "junkyard": ("rust_dark", "rust_red", "metal"), "camp": ("log_warm_dark", "log_warm", "wood_light")}


def hills_of(style, folder):
    kept = ms.HILL_GRASS, ms.HILL_LIP, ms.HILL_EARTH, ms._hill_grass
    ms.HILL_GRASS, ms.HILL_LIP, ms.HILL_EARTH, top = HILLS[style]
    if top:
        ms._hill_grass = top
    ms.hill_tiles().save(os.path.join(folder, "tiles", "hill.png"))
    ms.hill_ramp().save(os.path.join(folder, "objects", "hill_ramp.png"))
    ms.HILL_GRASS, ms.HILL_LIP, ms.HILL_EARTH, ms._hill_grass = kept


def objects_of(style, folder):
    kept = {name: ms.PALETTE[name] for name in ("wood_dark", "wood", "wood_light")}
    own = [ms.PALETTE[name] for name in WOOD[style]]
    ms.PALETTE.update(zip(("wood_dark", "wood", "wood_light"), own))
    for name in ("window", "window_1", "fence_gap", "fence_gap_1"):
        draw, size = ms.OBJECTS[name]
        ms.object_sheet(draw, size).save(os.path.join(folder, "objects", name + ".png"))
    ms.PALETTE.update(kept)


def main(preview=None):
    boxes_of = {}
    for style in STYLES:
        folder = os.path.join(OUT, style)
        for part in ("objects", "trees", "ground"):
            os.makedirs(os.path.join(folder, part), exist_ok=True)
        boxes = ins.look(folder, STYLES[style], BIG[style])
        boxes["trees"] = {}
        for cells in (1, 2, 3, 4):
            c = ms.Canvas((cells * 16 + 16,) * 2)
            tree(style, cells)(c)
            crown = Image.fromarray(c.render())
            crown.save(os.path.join(folder, "trees", "canopy_%d.png" % cells))
            boxes["trees"][str(cells)] = ms.sheet_rects(crown)[0]
        boxes_of[style] = boxes
        hills_of(style, folder)
        objects_of(style, folder)
        GROUND[style]().save(os.path.join(folder, "ground", "grass.png"))
    with open(os.path.join(OUT, "hitboxes.json"), "w") as f:
        json.dump(boxes_of, f, separators=(",", ":"))
    for name, at in FLOORS.items():
        ins._floor(at).save(os.path.join(ms.OUT, "ground", name + ".png"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        _preview(os.path.join(preview, "outdoor.png"))


def _preview(path):
    """Every style in two rows: its kinds as blocks of 3 x 2 cells, its trees, then the big things."""
    tints = {"snow": (92, 104, 126), "camp": (38, 48, 36), "farm": (58, 56, 36), "fair": (66, 58, 44), "junkyard": (54, 48, 42)}
    out = Image.new("RGBA", (64 * 17, 220 * len(STYLES)))
    for row, style in enumerate(STYLES):
        folder = os.path.join(OUT, style)
        top = row * 220
        ground = Image.open(os.path.join(folder, "ground", "grass.png"))
        ground = Image.merge("RGBA", [band.point(lambda v, t=t: v * t // 255) for band, t in zip(ground.split(), tints[style])] + [ground.split()[3]])
        for x in range(17):
            for y in range(4):
                out.paste(ground.crop((0, 0, 64, min(64, 220 - y * 64))), (x * 64, top + y * 64))
        for k, name in enumerate(STYLES[style]):
            atlas = Image.open(os.path.join(folder, "tiles", name.replace(" ", "_") + ".png"))
            line = ms.TILE_KINDS[name][0] == "line"
            for y in range(1 if line else 2):
                for x in range(3):
                    mask = (0 if x == 0 else 8) + (0 if x == 2 else 2) + (0 if line or y == 0 else 1) + (0 if line or y == 1 else 4)
                    piece = atlas.crop(((mask % 4) * T, (mask // 4) * T, (mask % 4) * T + T, (mask // 4) * T + T))
                    out.alpha_composite(piece, (k * 64 + 8 + x * 16, top + 8 + y * 16))
        x = 4
        for cells in (2, 3):
            crown = Image.open(os.path.join(folder, "trees", "canopy_%d.png" % cells))
            out.alpha_composite(crown, (x, top + 60))
            x += crown.width
        for wide, long, _ in BIG[style]:
            sheet = Image.open(os.path.join(folder, "cars", "car_%dx%d.png" % (wide, long)))
            side = sheet.height
            out.alpha_composite(sheet.crop(((side - wide * 16) // 2, 0, (side + wide * 16) // 2, side)), (x, top + 50))
            x += wide * 16 + 6
        for k, name in enumerate(FLOORS):
            if x + 64 < out.width:
                out.paste(Image.open(os.path.join(ms.OUT, "ground", list(FLOORS)[(k + row * 3) % len(FLOORS)] + ".png")).convert("RGBA"), (x, top + 140))
                x += 68
    out.convert("RGB").save(path)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
