"""The things of the suburb (scripts/map/themes/neighborhood_theme.gd): cars of several makes and
colours, the furniture of its houses, what stands in the gardens, rugs, and the materials of stairs.

    python tools/suburb_sprites.py [--preview FOLDER]   just this
    python tools/make_sprites.py                        everything, this too

sprites/things/<name>.png: one picture, its front to the south, turned in the game
(MapGenerator.add_thing()). sprites/things/things.json: name -> its cells ("size": across, deep), its
solid pixels ("solid", from its middle), "tall" if one can't look over it, "flat" if one walks over it.
sprites/tiles|fills/stairs_<material>.png, railing_<material>.png: see WorldMap._stairs_look().
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

import indoor_sprites as ins
import make_sprites as ms

OUT = os.path.join(ms.OUT, "things")
_noise = ms._noise

ms.PALETTE.update({
    "car_red": ((104, 22, 24), (160, 38, 36), (208, 82, 72)),
    "car_blue": ((26, 48, 92), (42, 76, 138), (88, 126, 188)),
    "car_green": ((26, 62, 44), (42, 94, 66), (84, 140, 106)),
    "car_white": ((144, 148, 156), (194, 198, 204), (232, 236, 240)),
    "car_black": ((22, 22, 28), (40, 40, 48), (76, 78, 90)),
    "car_sand": ((112, 96, 66), (164, 144, 104), (206, 188, 148)),
    "car_teal": ((22, 78, 84), (36, 116, 122), (84, 164, 166)),
    "car_orange": ((132, 62, 18), (192, 98, 34), (230, 146, 78)),
    "lamp_red": ((130, 20, 20), (200, 40, 36), (240, 90, 80)),
    "chrome": ((104, 110, 118), (156, 162, 170), (210, 214, 220)),
    "screen_dark": ((12, 14, 20), (22, 26, 34), (48, 56, 70)),
    "sofa_green": ((44, 66, 48), (66, 96, 70), (100, 132, 102)),
    "sofa_rust": ((100, 48, 30), (146, 76, 50), (186, 114, 84)),
    "sofa_grey": ((66, 70, 80), (98, 102, 114), (136, 140, 152)),
    "quilt_blue": ((44, 62, 100), (70, 94, 142), (112, 136, 182)),
    "quilt_rose": ((112, 54, 66), (162, 86, 98), (204, 132, 140)),
    "quilt_green": ((52, 82, 60), (80, 120, 88), (124, 160, 126)),
    "linen": ((150, 148, 142), (198, 196, 188), (232, 230, 222)),
    "worktop": ((92, 88, 84), (136, 132, 126), (172, 168, 160)),
    "walnut": ((56, 34, 22), (86, 54, 34), (120, 80, 52)),
    "oak": ((112, 76, 42), (160, 114, 66), (200, 156, 100)),
    "enamel": ((150, 156, 160), (204, 210, 212), (240, 244, 244)),
    "bath_water": ((58, 96, 120), (92, 136, 160), (140, 180, 198)),
    "book_red": ((92, 28, 30), (140, 48, 46), (180, 84, 76)),
    "book_blue": ((30, 48, 84), (48, 74, 122), (84, 112, 162)),
    "book_gold": ((124, 92, 34), (178, 138, 58), (214, 180, 98)),
    "box_card": ((78, 56, 34), (116, 86, 54), (148, 114, 76)),
    "box_dull": ((66, 52, 38), (98, 78, 58), (128, 104, 80)),
    "box_red": ((74, 44, 32), (112, 68, 50), (144, 94, 70)),
    "box_tape": ((104, 92, 70), (138, 124, 98), (166, 152, 124)),
    "crate_wood": ((58, 42, 26), (92, 68, 42), (124, 94, 60)),
    "crate_edge": ((44, 30, 18), (70, 50, 30), (100, 74, 46)),
    "crate_grey": ((56, 54, 50), (86, 82, 76), (116, 112, 104)),
    "crate_green": ((34, 44, 32), (56, 70, 50), (82, 98, 72)),
    "drum_rust": ((74, 38, 24), (114, 62, 38), (150, 90, 58)),
    "drum_blue": ((26, 44, 66), (42, 70, 100), (72, 104, 136)),
    "drum_green": ((30, 50, 38), (48, 78, 58), (78, 110, 86)),
    "terracotta": ((112, 56, 34), (164, 88, 56), (204, 128, 90)),
    "slide_red": ((126, 28, 28), (188, 48, 42), (228, 98, 82)),
    "slide_blue": ((28, 66, 110), (46, 100, 158), (92, 146, 198)),
    "slide_yellow": ((158, 116, 24), (214, 166, 46), (244, 206, 104)),
    "sand_box": ((142, 118, 74), (188, 162, 108), (218, 196, 146)),
    "embers": ((120, 32, 12), (206, 82, 24), (252, 170, 72)),
    "petal_red": ((132, 24, 34), (196, 44, 52), (236, 106, 100)),
    "petal_white": ((160, 160, 168), (216, 216, 222), (248, 248, 250)),
    "petal_violet": ((78, 48, 118), (122, 82, 170), (168, 130, 210)),
})


# --- Shapes ------------------------------------------------------------------------------

def rbox(c, x0, y0, x1, y1, radius, material, top, dome=False):
    """A box with round corners."""
    def inside(x, y):
        dx, dy = max(x0 + radius - x, x - (x1 - radius), 0.0), max(y0 + radius - y, y - (y1 - radius), 0.0)
        if x < x0 or x > x1 or y < y0 or y > y1 or dx * dx + dy * dy > radius * radius:
            return -1.0
        return min(1.0, min(x - x0, x1 - x, y - y0, y1 - y) / 4.0 + 0.15)
    c.shape(inside, material, top, dome)


def grained(c, x0, y0, x1, y1, light, dark, top, along_x=True, plank=6, seed=300):
    """A board of planks."""
    for k in range(int(y1 - y0 if along_x else x1 - x0) // plank + 1):
        a = (y0 if along_x else x0) + k * plank
        b = min(a + plank - 1.0, y1 if along_x else x1)
        if b <= a:
            break
        name = light if ms._hash(k, 3, seed) > 0.35 else dark
        c.box(*((x0, a, x1, b) if along_x else (a, y0, b, y1)), name, top)


def wheels(c, hw, front, back):
    for x in (-hw, hw):
        for y in (front, back):
            c.box(x - 2.4, y - 7, x + 2.4, y + 7, "tyre", 3.0)


# --- Cars: the front to the south ---------------------------------------------------------

def car(make, paint):
    def draw(c, hw, hl):
        hw, hl = hw - 3.5, hl - 3
        nose = {"sedan": 26, "hatch": 20, "estate": 23, "pickup": 24, "van": 11, "cabrio": 28}[make]
        tail = {"sedan": 17, "hatch": 5, "estate": 4, "pickup": 44, "van": 3, "cabrio": 18}[make]
        wheels(c, hw - 0.5, hl - 17, -hl + 17)
        rbox(c, -hw, -hl, hw, hl, 8 if make != "van" else 5, paint, 6.0, True)
        c.box(-hw + 5, hl - nose + 3, -hw + 6, hl - 5, "black", 6.2)                     # the bonnet's edges
        c.box(hw - 6, hl - nose + 3, hw - 5, hl - 5, "black", 6.2)
        for side in (-1, 1):
            c.ellipse(side * (hw - 5), hl - 2.5, 3.6, 2.2, "light", 6.6)
            c.box(side * (hw - 5) - 3, -hl + 0.5, side * (hw - 5) + 3, -hl + 2.6, "lamp_red", 6.8)
            c.box(side * (hw + 1) - 1.6, hl - nose - 4, side * (hw + 1) + 1.6, hl - nose, paint, 7.0)   # mirrors
        c.box(-7, hl - 1.6, 7, hl, "chrome", 6.4)
        front, back = hl - nose, -hl + tail
        if make == "cabrio":
            rbox(c, -hw + 4, back, hw - 4, front - 5, 4, "walnut", 7.0)
            c.box(-hw + 4, front - 5, hw - 4, front - 2, "glass", 9.0)
            for y in (back + 8, back + 24):
                for side in (-1, 1):
                    rbox(c, side * 8.5 - 6.5, y - 6, side * 8.5 + 6.5, y + 5, 3, "sofa_rust", 8.4, True)
            c.ellipse(-8.5, front - 11, 4, 2, "black", 9.2)
            return
        rbox(c, -hw + 3, back, hw - 3, front, 5, "glass", 8.0)
        rbox(c, -hw + 5, back + (7 if tail > 6 else 5), hw - 5, front - 9, 4, paint, 10.0, True)
        for y in ((front + back) / 2 - 2,):                                                  # the posts of the doors
            c.box(-hw + 3, y - 1, hw - 3, y + 1, paint, 9.0 if make != "van" else 10.0)
        if make == "estate":
            for side in (-1, 1):
                c.box(side * 11 - 0.8, back + 8, side * 11 + 0.8, front - 12, "chrome", 11.4)
        elif make == "van":
            for k in range(5):
                c.box(-12, back + 12 + k * 13, 12, back + 14 + k * 13, paint, 11.6)
            c.box(-1, -hl + 0.4, 1, -hl + 8, "black", 10.6)
        elif make == "pickup":
            grained(c, -hw + 3.5, -hl + 4, hw - 3.5, -hl + tail - 4, "metal_dark", "black", 6.8, False, 5)
            c.box(-hw + 3, -hl + 2, hw - 3, -hl + 3.6, paint, 8.0)
            if paint in ("car_red", "car_green"):                                            # a load
                rbox(c, -11, -hl + 8, 2, -hl + 22, 1, "box_card", 9.0)
                c.ellipse(9, -hl + 28, 6, 6, "tyre", 9.0)
                c.ellipse(9, -hl + 28, 2.6, 2.6, "metal", 9.4)
        else:
            c.box(-hw + 6, back + 3, hw - 6, back + 4, "glass", 9.6)
    return draw


CARS = {"sedan": ((3, 6), ("car_red", "car_blue", "car_white", "car_black", "car_sand")), "hatch": ((3, 5), ("car_teal", "car_orange", "car_white", "car_green")),
        "estate": ((3, 6), ("car_green", "car_sand", "car_blue")), "pickup": ((3, 7), ("car_red", "car_black", "car_green")),
        "van": ((3, 7), ("car_white", "car_teal", "car_black")), "cabrio": ((3, 6), ("car_red", "car_white"))}


# --- The house -----------------------------------------------------------------------------

def _cabinet(c, hw, hl, top="worktop"):
    """A kitchen unit: a worktop over cupboard doors, seen at its front edge."""
    rbox(c, -hw, -hl, hw, hl, 1, "white", 4.0)
    c.box(-hw, -hl, hw, hl - 3, top, 5.4)
    for x in np.arange(-hw + 8, hw, 16):
        c.box(x - 2.5, hl - 1.6, x + 2.5, hl - 0.8, "chrome", 5.0)


def counter_sink(c, hw, hl):
    _cabinet(c, hw, hl)
    rbox(c, -11, -4, 5, 3, 2, "chrome", 6.2)
    rbox(c, -9.5, -2.6, 3.5, 1.8, 2, "metal_dark", 6.4)
    c.box(-4, -6, -2, -1, "chrome", 8.0)
    for k in range(3):                                                                         # plates in a rack
        c.box(8 + k * 2.4, -5, 9 + k * 2.4, 2, "cloth", 7.2)


def counter_stove(c, hw, hl):
    _cabinet(c, hw, hl, "black")
    for x, y, r in ((-9, -2.8, 3.4), (1, -2.8, 2.6), (-9, 2.4, 2.4), (1, 2.4, 2.4)):
        c.ellipse(x, y, r, r, "metal_dark", 6.0)
        c.ellipse(x, y, r - 1.2, r - 1.2, "rust", 6.2)
    c.ellipse(-9, -2.6, 4.4, 4.0, "chrome", 8.4)                                                # a pot and a pan
    c.ellipse(-9, -2.6, 3.2, 2.9, "terracotta", 8.6)
    c.ellipse(9, 0, 4.0, 4.0, "black", 8.0)
    c.box(8, 3, 10, 7, "walnut", 8.2)


def counter_board(c, hw, hl):
    _cabinet(c, hw, hl)
    rbox(c, -12, -4.5, 0, 3, 1.5, "oak", 6.4)
    c.ellipse(-8.5, -1, 2.2, 2.2, "petal_red", 7.6)
    c.ellipse(-4.8, 0.6, 1.8, 1.8, "petal_red", 7.4)
    c.box(-3, -3.6, -2, 1.8, "chrome", 7.4)
    c.box(5, -5, 11, -0.4, "walnut", 8.0)                                                       # a block of knives
    for k in range(3):
        c.box(6 + k * 1.8, -5.6, 6.8 + k * 1.8, -2.6, "black", 9.0)


def counter_toaster(c, hw, hl):
    _cabinet(c, hw, hl)
    rbox(c, -13, -4.6, -3, 1.4, 2, "chrome", 8.0, True)
    for y in (-3, -0.8):
        c.box(-11, y, -5, y + 0.8, "black", 9.0)
    rbox(c, 2, -5, 9, 2, 1.5, "black", 8.4)                                                      # a coffee maker
    c.ellipse(5.5, 0, 2.2, 2.2, "glass", 9.0)
    c.ellipse(12.4, 0, 1.8, 1.8, "petal_white", 7.4)


def counter_microwave(c, hw, hl):
    _cabinet(c, hw, hl)
    rbox(c, -13, -6, 6, 3, 1, "enamel", 8.6)
    c.box(-11.5, 1, 1, 2.6, "screen_dark", 9.2)
    c.ellipse(10.6, -2, 3.0, 3.0, "terracotta", 7.8)                                              # a bowl of fruit
    for x, y, m in ((9.6, -2.8, "petal_red"), (11.8, -1.8, "slide_yellow"), (10, -0.8, "leaf_light")):
        c.ellipse(x, y, 1.4, 1.4, m, 9.0)


def fridge(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 2, "enamel", 14.0)
    c.box(-hw + 1, hl - 3, hw - 1, hl - 2, "metal", 13.0)
    c.box(hw - 6, hl - 1.6, hw - 4, hl, "chrome", 14.6)
    for x, m in ((-9, "petal_red"), (-5, "slide_yellow"), (-2, "slide_blue")):
        c.box(x, hl - 1.6, x + 1.6, hl, m, 14.8)


def _chair(c, x, y, way, seat="sofa_rust"):
    """A chair whose back is on the side `way` points to."""
    c.box(x - 5.5, y - 5.5, x + 5.5, y + 5.5, "oak", 3.0)
    c.box(x - 4.2, y - 4.2, x + 4.2, y + 4.2, seat, 3.6)
    bx, by = x + way[0] * 5.0, y + way[1] * 5.0
    c.box(bx - (5.5 if way[1] else 1.2), by - (5.5 if way[0] else 1.2), bx + (5.5 if way[1] else 1.2), by + (5.5 if way[0] else 1.2), "walnut", 6.5)


def dining_table(c, hw, hl):
    for x in np.linspace(-hw + 22, hw - 22, max(int(hw * 2 - 32) // 16, 1)):
        _chair(c, x, -hl + 7, (0, -1))
        _chair(c, x, hl - 7, (0, 1))
    _chair(c, -hw + 7, 0, (-1, 0))
    _chair(c, hw - 7, 0, (1, 0))
    rbox(c, -hw + 11, -hl + 11, hw - 11, hl - 11, 3, "oak", 7.0)
    c.box(-hw + 14, -3, hw - 14, 3, "cloth", 7.4)                                                  # a runner, plates, a vase
    for x in np.linspace(-hw + 22, hw - 22, max(int(hw * 2 - 32) // 16, 1)):
        for y in (-hl + 16, hl - 16):
            c.ellipse(x, y, 3.0, 3.0, "petal_white", 8.0)
            c.ellipse(x, y, 1.6, 1.6, "enamel", 8.1)
    c.ellipse(0, 0, 2.6, 2.6, "slide_blue", 9.6)
    for x, y in ((-1.6, -1.2), (1.6, -0.6), (0, 1.6)):
        c.ellipse(x, y, 1.4, 1.4, "petal_red", 11.0)


def sofa(cloth):
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 4, cloth, 5.0, True)
        c.box(-hw + 1, -hl, hw - 1, -hl + 8, cloth, 9.0, True)
        for side in (-1, 1):
            c.box(side * (hw - 4) - 4, -hl + 1, side * (hw - 4) + 4, hl - 1, cloth, 8.0, True)
        count = max(int(hw * 2 - 16) // 24, 1)
        wide = (hw * 2 - 17.0) / count
        for k in range(count):
            x = -hw + 8.5 + k * wide
            rbox(c, x + 0.6, -hl + 9, x + wide - 0.6, hl - 1.5, 2.5, cloth, 6.4, True)
        if count > 1:
            rbox(c, -hw + 10, -hl + 8, -hw + 20, -hl + 17, 2, "book_gold", 8.6, True)
            rbox(c, hw - 21, -hl + 8, hw - 11, -hl + 17, 2, "linen", 8.6, True)
    return draw


def coffee_table(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 3, "walnut", 5.0)
    rbox(c, -hw + 3, -hl + 3, hw - 3, hl - 3, 2, "oak", 5.4)
    c.box(-hw + 6, -5, -hw + 15, 6, "cloth", 6.0)                                                   # a newspaper, a remote, a cup
    c.box(-hw + 7, -3.6, -hw + 14, -2, "black", 6.1)
    c.box(2, -5, 5, 4, "black", 6.4)
    c.ellipse(11, 1, 2.8, 2.8, "petal_white", 7.2)
    c.ellipse(11, 1, 1.6, 1.6, "walnut", 7.3)


def tv(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 1, "walnut", 4.0)
    c.box(-hw + 8, -4, hw - 8, 1, "screen_dark", 10.0)
    c.box(-hw + 9, 1, hw - 9, 2.4, "glass", 10.4)
    for side in (-1, 1):
        c.box(side * (hw - 4) - 2.6, -4, side * (hw - 4) + 2.6, 3, "black", 7.0)


def bookshelf(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "walnut", 13.0)
    x = -hw + 2.0
    k = 0
    while x < hw - 4:
        wide = 1.6 + ms._hash(k, 1, 301) * 2.2
        c.box(x, -hl + 5, x + wide, hl - 0.6, ("book_red", "book_blue", "book_gold", "sofa_green", "linen")[int(ms._hash(k, 2, 301) * 5)],
              13.6 + ms._hash(k, 3, 301))
        x += wide + 0.7
        k += 1


def fireplace(c, hw, hl):
    c.box(-hw, -hl, hw, hl - 5, "brick", 13.0)
    for x in np.arange(-hw + 6, hw, 8):
        c.box(x, -hl, x + 0.8, hl - 5, "mortar", 12.6)
    rbox(c, -hw + 2, -hl + 10, hw - 2, hl, 2, "stone", 6.0)
    rbox(c, -hw + 9, -hl + 8, hw - 9, hl - 3, 2, "void", 14.0)
    for x in (-6, 0, 6):
        c.box(x - 3, hl - 9, x + 3, hl - 6, "bark", 15.0)
        c.ellipse(x, hl - 7, 1.8, 1.2, "embers", 16.0)


def piano(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl - 5, 1, "black", 9.0)
    c.box(-hw + 2, hl - 9, hw - 2, hl - 1, "cloth", 6.4)
    for x in np.arange(-hw + 4, hw - 3, 3.4):
        c.box(x, hl - 9, x + 1.4, hl - 5, "black", 7.4)
    c.box(-8, -hl + 6, 8, -hl + 8, "cloth", 10.0)


def standing_lamp(c, hw, hl):
    c.ellipse(0, 0, 6.5, 6.5, "book_gold", 9.0)
    c.ellipse(0, 0, 4.0, 4.0, "light", 9.6)


def plant(c, hw, hl):
    c.ellipse(0, 0, 4.4, 4.4, "terracotta", 5.0)
    for k in range(9):
        a = k * math.tau / 9 + 0.3
        c.capsule([(math.cos(a) * 1.5, math.sin(a) * 1.5), (math.cos(a) * 5.6, math.sin(a) * 5.6)], 1.7, "leaf" if k % 2 else "leaf_dark", 8.0 + k % 3)


def coat_rack(c, hw, hl):
    c.box(-hw, -hl, hw, -hl + 4, "walnut", 9.0)
    for k, m in enumerate(("sofa_grey", "book_red", "sofa_green", "quilt_blue")[:int(hw // 4)]):
        x = -hw + 5 + k * 7.4
        rbox(c, x - 3.2, -hl + 2, x + 3.4, hl - 1 - (k % 2) * 2.5, 2.4, m, 8.0, True)


def shoes(c, hw, hl):
    c.box(-hw, -hl, hw, hl - 1, "oak", 5.0)
    for k, m in enumerate(("black", "book_red", "walnut")):
        for side in (0, 3.6):
            c.ellipse(-hw + 6 + k * 9.6 + side, -0.6, 1.5, 3.4, m, 6.6)


def bed(quilt, pillows):
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 1.5, "walnut", 4.0)
        c.box(-hw, -hl, hw, -hl + 4, "walnut", 9.0)
        rbox(c, -hw + 2, -hl + 4, hw - 2, hl - 2, 2, "linen", 5.0)
        wide = (hw * 2 - 6.0) / pillows
        for k in range(pillows):
            x = -hw + 3 + k * wide
            rbox(c, x + 1, -hl + 6, x + wide - 1, -hl + 17, 3, "cloth", 7.0, True)
        rbox(c, -hw + 1, -hl + 21, hw - 1, hl - 1, 3, quilt, 6.6, True)
        c.box(-hw + 1, -hl + 20, hw - 1, -hl + 25, "linen", 7.0)
        for y in range(int(-hl + 33), int(hl - 4), 9):
            c.box(-hw + 3, y, hw - 3, y + 0.9, "linen", 6.9)
    return draw


def wardrobe(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "oak", 13.0)
    c.box(-hw + 2, -hl + 2, hw - 2, hl - 4, "walnut", 13.4)
    c.box(-0.6, hl - 3, 0.6, hl, "black", 13.6)
    for side in (-1, 1):
        c.box(side * 3 - 0.8, hl - 1.6, side * 3 + 0.8, hl, "chrome", 14.0)
    rbox(c, -hw + 5, -4, -hw + 17, 2, 1, "book_red", 15.0)                                             # a suitcase on top


def nightstand(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 1, "oak", 5.0)
    c.ellipse(0, -1, 4.2, 4.2, "linen", 8.0)
    c.ellipse(0, -1, 2.4, 2.4, "light", 8.4)


def dresser(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 1, "oak", 6.0)
    c.box(-8, -hl, 8, -hl + 2.4, "glass", 11.0)
    for x, m in ((-11, "petal_violet"), (-7.5, "book_gold"), (10, "petal_red")):
        c.ellipse(x, 0.6, 1.5, 1.5, m, 8.0)
    c.box(-2, -1, 4, 3, "linen", 6.8)


def desk(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 1, "oak", 5.0)
    c.box(-8, -hl + 1, 7, -hl + 4, "screen_dark", 9.0)
    c.box(-7, 0, 5, 3.6, "metal_dark", 6.0)
    c.box(11, -4, 18, 4, "cloth", 5.8)
    c.ellipse(-hw + 5, -2, 2.6, 2.6, "slide_yellow", 8.0)


def bathtub(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 7, "enamel", 6.0, True)
    rbox(c, -hw + 4, -hl + 5, hw - 4, hl - 5, 6, "bath_water", 6.6)
    c.box(-1.5, -hl + 1, 1.5, -hl + 8, "chrome", 9.0)
    c.ellipse(4, hl - 14, 2.8, 2.2, "slide_yellow", 8.4)                                                # a rubber duck
    c.ellipse(4, hl - 11.6, 1.6, 1.5, "slide_yellow", 9.4)


def toilet(c, hw, hl):
    c.box(-hw + 1, -hl, hw - 1, -hl + 6, "enamel", 9.0)
    c.ellipse(0, 1.4, 5.6, 6.4, "enamel", 6.0)
    c.ellipse(0, 1.8, 3.4, 4.2, "bath_water", 6.2)


def washbasin(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 1.5, "oak", 5.0)
    c.ellipse(-3, 0.6, 7.4, 5.0, "enamel", 6.6)
    c.ellipse(-3, 1.0, 5.2, 3.4, "bath_water", 6.8)
    c.box(-4, -hl, -2, -2, "chrome", 8.4)
    c.box(-hw + 2, -hl, hw - 2, -hl + 1.4, "glass", 11.0)
    c.ellipse(9.4, -1, 1.8, 1.8, "slide_blue", 7.6)


def washer(c, hw, hl):
    for x, m in ((-8, "metal_dark"), (8, "sofa_grey")):
        rbox(c, x - 7.4, -hl, x + 7.4, hl, 1.5, "enamel", 7.0)
        c.ellipse(x, 1, 4.6, 4.4, "chrome", 7.8)
        c.ellipse(x, 1, 3.2, 3.0, m, 8.0)
        c.box(x - 5.6, -hl + 1.4, x + 1, -hl + 2.6, "black", 7.6)


def basket(c, hw, hl):
    c.ellipse(0, 0, 7.0, 6.2, "oak", 5.0)
    c.ellipse(-1.6, -0.8, 4.0, 3.2, "linen", 7.0)
    c.ellipse(2.2, 1.0, 3.2, 2.6, "quilt_blue", 7.4)


def boiler(c, hw, hl):
    c.ellipse(0, 0, 7.2, 7.2, "enamel", 14.0)
    c.ellipse(0, 0, 3.0, 3.0, "metal_dark", 15.0)
    c.ellipse(4, 4.6, 1.3, 1.3, "lamp_red", 15.0)


def workbench(c, hw, hl):
    grained(c, -hw, -hl, hw, hl, "oak", "wood", 5.0, True, 5)
    c.box(-hw + 4, -4, -hw + 12, 4, "metal", 8.0)                                                          # a vice
    c.box(-hw + 7, 3, -hw + 9, hl, "chrome", 7.0)
    c.capsule([(-4, 3), (4, -2)], 1.2, "walnut", 6.4)                                                      # a hammer, a saw, tins
    c.box(3, -4, 7, 0, "metal", 7.0)
    c.triangle((11, -4), (22, -1), (11, 2), "chrome", 6.6)
    for x, m in ((hw - 9, "slide_red"), (hw - 4, "slide_blue")):
        c.ellipse(x, 0, 2.3, 2.3, m, 8.0)


def tool_cabinet(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "slide_red", 13.0)
    c.box(-hw + 2, -hl + 2, hw - 2, hl - 4, "car_red", 13.6)
    c.box(-hw + 3, hl - 1.6, hw - 3, hl - 0.8, "chrome", 14.0)


def tyres(c, hw, hl):
    c.ellipse(0, 0, 7.4, 7.4, "tyre", 7.0)
    c.ellipse(0, 0, 3.4, 3.4, "void", 8.0)


def bicycle(c, hw, hl):
    for y in (-hl + 9, hl - 9):
        c.box(-1.4, y - 8, 1.4, y + 8, "tyre", 4.0)
    c.capsule([(0, -hl + 9), (0, hl - 9)], 1.5, "slide_red", 6.0)
    c.capsule([(-6, hl - 13), (6, hl - 13)], 1.2, "chrome", 8.0)
    c.ellipse(0, -hl + 15, 2.6, 3.4, "walnut", 8.0)
    c.capsule([(-4, 0), (4, 0)], 1.0, "metal", 5.0)


def mower(c, hw, hl):
    for x in (-hw + 1, hw - 1):
        for y in (0, hl - 4):
            c.box(x - 1.2, y - 2, x + 1.2, y + 2, "tyre", 4.0)
    rbox(c, -hw + 1.6, -2, hw - 1.6, hl - 0.6, 2.4, "slide_red", 6.0, True)
    c.ellipse(0, 5.5, 3.0, 3.0, "metal_dark", 9.0)
    c.capsule([(-4, -1), (-4, -hl + 1), (4, -hl + 1), (4, -1)], 0.8, "metal", 7.0)


def shelf(c, hw, hl):
    """High shelves with jars, tins and boxes."""
    grained(c, -hw, -hl, hw, hl, "wood", "wood_dark", 12.0, True, 8)
    x = -hw + 2.0
    k = int(hw)
    while x < hw - 5:
        kind = int(ms._hash(k, 4, 302) * 4)
        wide = (9, 5, 7, 4)[kind]
        if kind == 0:
            c.box(x, -5, x + wide, 5, "box_card", 14.0)
            c.box(x + 4, -5, x + 5, 5, "oak", 14.4)
        elif kind == 1:
            c.ellipse(x + 2.5, -2.6, 2.4, 2.4, "glass", 14.0)
            c.ellipse(x + 2.5, 3, 2.4, 2.4, "petal_red", 14.0)
        elif kind == 2:
            c.box(x, -4, x + wide, 4, "book_blue", 13.6)
        else:
            c.ellipse(x + 2, 0, 2.0, 2.0, "chrome", 14.0)
        x += wide + 1.2
        k += 1


def wine_rack(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "walnut", 12.0)
    for x in np.arange(-hw + 4, hw - 2, 6):
        for y in (-3.4, 3):
            c.ellipse(x, y, 2.4, 2.4, "void", 12.6)
            c.ellipse(x, y, 1.5, 1.5, "car_green", 13.4)


# What stands about in heaps: cartons, wooden crates, barrels. A heap is made of these three parts.

def _carton(c, x0, y0, x1, y1, card, top, lid="tape", along_x=False):
    """A cardboard box; lid: "tape" over its middle, "cross", "label" (tape and a paper on it), "open" or "worn"."""
    rbox(c, x0, y0, x1, y1, 1, card, top)
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    if lid == "open":                                                          # the flaps folded out, dark inside
        c.box(x0 + 3, y0 + 3, x1 - 3, y1 - 3, "void", top + 0.3)
        for x, y in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
            c.capsule([(x, y), (x + (3 if x == x0 else -3), y + (3 if y == y0 else -3))], 0.7, "crate_edge", top + 0.8)
        c.box(x0 + 4, my, mx, y1 - 4, "quilt_blue", top + 0.6)
        c.ellipse(mx + 2, my - 1, 2.0, 2.0, "box_tape", top + 0.7, False)
        return
    if lid in ("tape", "cross", "label"):
        if along_x or lid == "cross":
            c.box(x0, my - 1, x1, my + 1, "box_tape", top + 0.3)
        if not along_x or lid == "cross":
            c.box(mx - 1, y0, mx + 1, y1, "box_tape", top + 0.3)
    if lid == "label":
        c.box(x0 + 2, y0 + 2, x0 + 7, y0 + 5, "linen", top + 0.6)
        c.box(x0 + 3, y0 + 3, x0 + 6, y0 + 3.6, "walnut", top + 0.8)
    if lid == "worn":                                                          # its flaps gape, a corner is torn
        c.box(mx - 0.6, y0 + 1, mx + 0.6, y1 - 1, "void", top + 0.3)
        c.box(x1 - 3, y1 - 2, x1, y1, "crate_edge", top + 0.2)
        c.box(x0 + 2, my + 1, x0 + 4, my + 3, "crate_edge", top + 0.1)


def _crate(c, x0, y0, x1, y1, wood, top, lid="planks"):
    """A wooden crate; lid: "planks", "brace" (a slat across) or "slats" (one sees the dark between them)."""
    c.box(x0, y0, x1, y1, "void" if lid == "slats" else wood, top)
    step = 4 if lid == "slats" else 5
    y = y0 + 1.5
    while y < y1 - 1:
        if lid == "slats":
            c.box(x0 + 1, y, x1 - 1, min(y + 2, y1 - 1), wood, top + 0.4)
        else:
            c.box(x0 + 1, y + 2.6, x1 - 1, y + 3.4, "crate_edge", top + 0.1)
        y += step
    if lid == "brace":
        c.capsule([(x0 + 2, y0 + 2), (x1 - 2, y1 - 2)], 1.4, wood, top + 1.6)
    for a, b, d, e in ((x0, y0, x0 + 2, y1), (x1 - 2, y0, x1, y1), (x0, y0, x1, y0 + 2), (x0, y1 - 2, x1, y1)):
        c.box(a, b, d, e, "crate_edge", top + 1.0)
    for x in (x0 + 1, x1 - 1):
        for y in (y0 + 1, y1 - 1):
            c.ellipse(x, y, 0.8, 0.8, "metal", top + 1.6)


def _barrel(c, x, y, r, kind, top=7.0):
    """Seen from above: a wooden one with its lid of boards, "open" (rain water in it), or a steel drum of that paint."""
    if kind in ("wood", "open"):
        c.ellipse(x, y, r, r, "metal_dark", top)
        c.ellipse(x, y, r - 1.4, r - 1.4, "crate_wood", top + 0.5, False)
        if kind == "open":
            c.ellipse(x, y, r - 2.6, r - 2.6, "void", top + 0.9, False)
            c.ellipse(x + 0.5, y + 0.5, r - 3.4, r - 3.4, "drum_blue", top + 1.0, False)
        else:
            for k in (-0.38, 0.38):
                reach = (r - 1.6) * math.sqrt(1 - k * k)
                c.box(x - reach, y + k * r - 0.4, x + reach, y + k * r + 0.4, "crate_edge", top + 0.8)
            c.ellipse(x + r * 0.35, y, 0.9, 0.9, "void", top + 1.2)
        return
    c.ellipse(x, y, r, r, kind, top + 0.6)
    c.ellipse(x, y, r - 1.5, r - 1.5, "metal_dark", top + 0.9, False)
    c.ellipse(x, y, r - 2.3, r - 2.3, kind, top + 1.0, False)
    c.ellipse(x + r * 0.42, y - r * 0.2, 1.2, 1.2, "metal", top + 1.8)
    c.ellipse(x - r * 0.45, y + r * 0.3, 0.8, 0.8, "void", top + 1.8)


def heap(*parts):
    """Things drawn from the parts [function, its arguments], the coordinates from the middle."""
    def draw(c, hw, hl):
        for part, *rest in parts:
            part(c, *rest)
    return draw


# Each family is one thing to the maps (MapGenerator.VARIED picks one of them); all of a family are as big.
HEAPS = {
    "cartons": ((2, 2), [
        heap([_carton, -15, -15, 9, 11, "box_card", 6.0, "label"], [_carton, 0, 0, 15, 15, "box_dull", 9.0, "tape"]),
        heap([_carton, -15, -15, 3, 4, "box_red", 7.0, "open"], [_carton, 3, -13, 15, 1, "box_card", 5.0, "tape", True], [_carton, -13, 4, 15, 15, "box_dull", 6.0, "label", True]),
        heap([_carton, -15, -14, 15, 15, "box_dull", 6.0, "cross"], [_carton, -9, -9, 5, 3, "box_card", 10.0, "worn"]),
        heap([_crate, -15, -15, 15, 15, "crate_wood", 7.0, "brace"]),
        heap([_crate, -15, -15, 6, 8, "crate_grey", 7.0, "planks"], [_carton, 6, -12, 15, 6, "box_red", 5.0, "tape"], [_crate, -10, 2, 15, 15, "crate_wood", 9.0, "slats"]),
        heap([_barrel, -7.6, -7.6, 7.4, "wood"], [_barrel, 7.6, -7.6, 7.4, "drum_rust"], [_barrel, -7.6, 7.6, 7.4, "wood"], [_crate, 1, 1, 15, 15, "crate_wood", 6.0, "slats"]),
        heap([_barrel, -7.6, -7.6, 7.4, "drum_blue"], [_carton, 1, -15, 15, 0, "box_card", 6.0, "worn"], [_crate, -15, 1, 0, 15, "crate_green", 6.0, "brace"], [_barrel, 7.6, 7.6, 7.4, "drum_green"]),
    ]),
    "carton": ((1, 1), [
        heap([_carton, -7, -7, 7, 7, "box_card", 6.0, "label"]),
        heap([_carton, -7, -7, 7, 7, "box_red", 6.0, "open"]),
        heap([_carton, -7, -7, 7, 7, "box_dull", 5.0, "worn"]),
        heap([_crate, -7, -7, 7, 7, "crate_wood", 6.0, "slats"]),
        heap([_crate, -7, -7, 7, 7, "crate_green", 6.0, "brace"]),
    ]),
    "barrel": ((1, 1), [
        heap([_barrel, 0, 0, 7.4, "wood"]), heap([_barrel, 0, 0, 7.4, "open"]), heap([_barrel, 0, 0, 7.4, "drum_rust"]),
        heap([_barrel, 0, 0, 7.4, "drum_blue"]), heap([_barrel, 0, 0, 7.4, "drum_green"]),
    ]),
}


# --- The garden and the street ---------------------------------------------------------------

def doghouse(c, hw, hl):
    c.box(-hw + 2, -hl + 1, hw - 2, hl - 3, "wood", 5.0)
    for k in range(int(hw) - 1):                                                                             # a saddle roof
        for side in (-1, 1):
            x = side * (k + 0.5)
            c.box(x - 0.6, -hl, x + 0.6, hl - 5, "slide_red" if int(k) % 5 else "car_red", 14.0 - k * 0.42)
    c.box(-4, hl - 5, 4, hl - 3, "void", 7.0)
    c.ellipse(hw - 3.4, hl - 2.2, 2.6, 1.9, "chrome", 6.0)
    c.ellipse(hw - 3.4, hl - 2.2, 1.4, 0.9, "bark", 6.4)


def garden_bench(c, hw, hl):
    for y in (-3.4, 0.4, 4.2):
        c.box(-hw, y - 1.5, hw, y + 1.5, "oak", 5.0)
    c.box(-hw, -hl, hw, -hl + 2.4, "wood", 9.0)
    for side in (-1, 1):
        c.box(side * (hw - 3) - 1.2, -hl, side * (hw - 3) + 1.2, hl - 1, "metal_dark", 6.0)


def picnic_table(c, hw, hl):
    for side in (-1, 1):
        grained(c, -hw, side * (hl - 5) - 4, hw, side * (hl - 5) + 4, "wood", "wood_dark", 4.0, True, 4)
    grained(c, -hw, -10, hw, 10, "oak", "wood", 7.0, True, 5)
    c.ellipse(-8, 0, 3.4, 3.4, "petal_white", 8.0)
    c.ellipse(9, -3, 2.2, 2.2, "slide_red", 8.6)


def round_table(c, hw, hl):
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        c.ellipse(math.cos(a) * (hw - 7), math.sin(a) * (hl - 7), 6.0, 6.0, "linen", 5.0)
    c.ellipse(0, 0, hw - 10, hl - 10, "white", 8.0)
    c.ellipse(0, 0, 3.0, 3.0, "book_gold", 10.0)
    c.ellipse(0, 0, 1.7, 1.7, "light", 10.6)


def grill(c, hw, hl):
    c.ellipse(-4, 0, 8.4, 7.2, "black", 8.0)
    c.ellipse(-4, 0, 6.6, 5.4, "embers", 8.2)
    for x in range(-9, 3, 3):
        c.box(x, -5, x + 1, 5, "metal", 9.0)
    c.box(6, -5, hw, 5, "oak", 7.0)
    c.ellipse(10, 0, 2.2, 2.2, "slide_red", 8.4)


def sandbox(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 1, "wood", 3.4)
    rbox(c, -hw + 4, -hl + 4, hw - 4, hl - 4, 1, "sand_box", 3.8)
    c.ellipse(-9, 6, 5, 4, "sand_box", 6.4)
    c.ellipse(10, -8, 3.4, 3.4, "slide_blue", 6.4)
    c.ellipse(10, -8, 2.0, 2.0, "sand_box", 6.6)
    c.capsule([(2, 12), (9, 9)], 1.2, "slide_red", 5.6)


def slide(c, hw, hl):
    grained(c, -hw + 2, -hl, hw - 2, -hl + 20, "oak", "wood", 9.0, True, 5)
    for side in (-1, 1):
        c.box(side * (hw - 2) - 1.4, -hl, side * (hw - 2) + 1.4, hl - 2, "slide_yellow", 9.6)
    for k in range(int(hl * 2 - 24)):
        c.box(-hw + 3, -hl + 20 + k, hw - 3, -hl + 21.2 + k, "slide_red", 9.0 - k * 0.14)


def swing(c, hw, hl):
    c.box(-hw + 2, -1.6, hw - 2, 1.6, "slide_blue", 12.0)
    for side in (-1, 1):
        c.capsule([(side * (hw - 2), -hl + 2), (side * (hw - 4), 0), (side * (hw - 2), hl - 2)], 1.4, "slide_blue", 10.0)
    for x, y in ((-12, 5), (12, -4)):
        c.box(x - 5, y - 2, x + 5, y + 2, "slide_red", 5.0)
        for side in (-4, 4):
            c.box(x + side - 0.5, min(y, 0), x + side + 0.5, max(y, 0), "chrome", 6.0)


def seesaw(c, hw, hl):
    c.box(-3, -5, 3, 5, "metal_dark", 4.0)
    c.box(-hw + 2, -2.6, hw - 2, 2.6, "slide_yellow", 6.0)
    for side in (-1, 1):
        rbox(c, side * (hw - 7) - 5, -4.4, side * (hw - 7) + 5, 4.4, 2, "slide_red", 7.0)
        c.box(side * (hw - 15) - 0.8, -5, side * (hw - 15) + 0.8, 5, "chrome", 9.0)


def birdbath(c, hw, hl):
    c.ellipse(0, 0, 7.4, 7.4, "stone_light", 7.0)
    c.ellipse(0, 0, 5.2, 5.2, "bath_water", 7.4)


def flower_pots(c, hw, hl):
    for x, m in ((-8, "petal_red"), (8, "petal_white")):
        c.ellipse(x, 0, 6.6, 6.6, "terracotta", 5.0)
        c.ellipse(x, 0, 5.0, 5.0, "leaf", 7.0)
        for k in range(5):
            a = k * math.tau / 5
            c.ellipse(x + math.cos(a) * 3, math.sin(a) * 3, 1.5, 1.5, m, 9.0)


def mailbox(flag):
    def draw(c, hw, hl):
        c.box(-1.4, -3, 1.4, 3, "wood_dark", 5.0)
        rbox(c, -4.4, -6.4, 4.4, 6.4, 3, flag, 9.0, True)
        c.box(-4.4, 5, 4.4, 6.4, "metal_dark", 9.4)
        c.box(4.2, -3, 6.2, 2, "slide_red" if flag != "slide_red" else "slide_yellow", 10.0)
    return draw


def bin_(color):
    def draw(c, hw, hl):
        rbox(c, -6, -6, 6, 6, 1.5, color, 7.0)
        c.box(-6, -6.4, 6, -4.4, "black", 8.0)
        c.box(-4.4, -2.6, 4.4, 4.4, color, 8.0)
    return draw


def hydrant(c, hw, hl):
    c.box(-6, -1.6, 6, 1.6, "chrome", 5.0)
    c.ellipse(0, 0, 4.4, 4.4, "slide_red", 8.0)
    c.ellipse(0, 0, 1.8, 1.8, "slide_yellow", 9.0)


def street_lamp(c, hw, hl):
    """A post by the kerb, its arm out over the road (south)."""
    c.ellipse(0, -hl + 5, 3.4, 3.4, "metal_dark", 6.0)
    c.box(-1, -hl + 5, 1, hl - 9, "metal", 12.0)
    rbox(c, -4, hl - 12, 4, hl, 3, "metal", 13.0, True)
    rbox(c, -2.4, hl - 10, 2.4, hl - 2, 2, "light", 14.0)


def garden_lamp(c, hw, hl):
    c.ellipse(0, 0, 3.8, 3.8, "metal_dark", 8.0)
    c.ellipse(0, 0, 2.2, 2.2, "light", 9.0)


# name -> (cells, how it is drawn, "low" | "tall" | "flat" | "shaped": low, by its solid pixels)
def bean_poles(c, hw, hl):
    """Poles leaned together in a row, beans climbing on them."""
    c.box(-hw, -0.8, hw, 0.8, "oak", 10.0)
    for k in range(int(hw * 2) // 9):
        x = -hw + 5 + k * 9
        c.capsule([(x - 2, -hl), (x + 2, hl)], 0.9, "oak", 8.0)
        c.capsule([(x + 2, -hl), (x - 2, hl)], 0.9, "oak", 8.0)
        for n in range(6):
            a, r = ms._hash(k, n, 350) * math.tau, 2 + ms._hash(n, k, 351) * 4
            c.ellipse(x + math.cos(a) * r, math.sin(a) * r, 2.6, 2.2, "leaf" if n % 2 else "leaf_light", 7.0 + n * 0.5)
        c.capsule([(x + 1, 1), (x + 1.6, 4.5)], 0.7, "leaf_light", 10.5)


def scarecrow(c, hw, hl):
    c.capsule([(-hw + 2, 0), (hw - 2, 0)], 1.1, "oak", 6.0)
    c.box(-8, -3.4, 8, 3.4, "quilt_blue", 7.0, True)
    for side in (-1, 1):
        for k in (-1.6, 0, 1.6):
            c.capsule([(side * 8, k * 0.6), (side * 13, k * 1.6)], 0.6, "straw", 6.6)
    c.ellipse(0, 0, 6.6, 6.6, "straw", 9.0)
    c.ellipse(0, 0, 3.8, 3.8, "walnut", 11.5)


def compost(c, hw, hl):
    for x0, y0, x1, y1 in ((-hw, -hl, hw, -hl + 3), (-hw, hl - 3, hw, hl), (-hw, -hl, -hw + 3, hl), (hw - 3, -hl, hw, hl)):
        c.box(x0, y0, x1, y1, "oak", 7.0)
    for k in range(26):
        x, y = (ms._hash(k, 1, 352) * 2 - 1) * (hw - 6), (ms._hash(k, 2, 352) * 2 - 1) * (hl - 6)
        c.ellipse(x, y, 4, 3, ("bark", "earth", "leaf_dark", "earth", "terracotta")[k % 5], 4.0 + ms._hash(k, 3, 352) * 2)


THINGS = {
    "bean_poles": ((6, 1), bean_poles, "box"), "scarecrow": ((2, 1), scarecrow, "box"), "compost": ((3, 2), compost, "box"),
    "counter_sink": ((2, 1), counter_sink, "low"), "counter_stove": ((2, 1), counter_stove, "low"), "counter_board": ((2, 1), counter_board, "low"),
    "counter_toaster": ((2, 1), counter_toaster, "low"), "counter_microwave": ((2, 1), counter_microwave, "low"), "fridge": ((2, 1), fridge, "tall"),
    "dining_table": ((6, 5), dining_table, "low"), "dining_table_small": ((5, 5), dining_table, "low"),
    "sofa_green": ((5, 2), sofa("sofa_green"), "low"), "sofa_rust": ((5, 2), sofa("sofa_rust"), "low"), "sofa_grey": ((4, 2), sofa("sofa_grey"), "low"),
    "armchair_green": ((2, 2), sofa("sofa_green"), "low"), "armchair_rust": ((2, 2), sofa("sofa_rust"), "low"), "armchair_grey": ((2, 2), sofa("sofa_grey"), "low"),
    "coffee_table": ((3, 2), coffee_table, "low"), "tv": ((4, 1), tv, "low"), "bookshelf": ((3, 1), bookshelf, "tall"), "bookshelf_small": ((2, 1), bookshelf, "tall"),
    "fireplace": ((4, 2), fireplace, "tall"), "piano": ((4, 2), piano, "low"), "standing_lamp": ((1, 1), standing_lamp, "low"), "plant": ((1, 1), plant, "low"),
    "coat_rack": ((2, 1), coat_rack, "low"), "shoes": ((2, 1), shoes, "low"),
    "bed_blue": ((3, 4), bed("quilt_blue", 2), "low"), "bed_rose": ((3, 4), bed("quilt_rose", 2), "low"), "bed_green": ((2, 4), bed("quilt_green", 1), "low"),
    "bed_gold": ((2, 4), bed("book_gold", 1), "low"),
    "wardrobe": ((3, 1), wardrobe, "tall"), "nightstand": ((1, 1), nightstand, "low"), "dresser": ((2, 1), dresser, "low"), "desk": ((3, 1), desk, "low"),
    "bathtub": ((2, 4), bathtub, "low"), "toilet": ((1, 1), toilet, "low"), "washbasin": ((2, 1), washbasin, "low"),
    "washer": ((2, 1), washer, "low"), "basket": ((1, 1), basket, "low"), "boiler": ((1, 1), boiler, "tall"),
    "workbench": ((4, 1), workbench, "low"), "tool_cabinet": ((2, 1), tool_cabinet, "tall"), "tyre_stack": ((1, 1), tyres, "low"), "bicycle": ((1, 4), bicycle, "low"),
    "mower": ((1, 2), mower, "low"), "shelf": ((4, 1), shelf, "tall"), "shelf_small": ((3, 1), shelf, "tall"), "wine_rack": ((3, 1), wine_rack, "tall"),
    "doghouse": ((2, 2), doghouse, "low"), "garden_bench": ((3, 1), garden_bench, "low"), "picnic_table": ((3, 3), picnic_table, "low"),
    "round_table": ((4, 4), round_table, "low"), "grill": ((2, 1), grill, "low"), "sandbox": ((4, 4), sandbox, "low"), "slide": ((2, 5), slide, "low"),
    "swing": ((4, 2), swing, "low"), "seesaw": ((5, 1), seesaw, "low"), "birdbath": ((1, 1), birdbath, "low"),
    "flower_pots": ((2, 1), flower_pots, "low"), "hydrant": ((1, 1), hydrant, "low"),
    "bin_green": ((1, 1), bin_("car_green"), "low"), "bin_blue": ((1, 1), bin_("car_blue"), "low"),
    "mailbox_red": ((1, 1), mailbox("slide_red"), "low"), "mailbox_blue": ((1, 1), mailbox("slide_blue"), "low"), "mailbox_white": ((1, 1), mailbox("white"), "low"),
    "mailbox_green": ((1, 1), mailbox("sofa_green"), "low"), "garden_lamp": ((1, 1), garden_lamp, "low"), "street_lamp": ((1, 2), street_lamp, "lamp"),
}
for _make, (_cells, _paints) in CARS.items():
    for _paint in _paints:
        THINGS["%s_%s" % (_make, _paint[4:])] = (_cells, car(_make, _paint), "shaped")


for _name, (_cells, _heaps) in HEAPS.items():
    for _k, _heap in enumerate(_heaps):
        THINGS[_name + ("_%d" % (_k + 1) if _k else "")] = (_cells, _heap, "low")


# --- What lies on the ground: painted pixel by pixel -------------------------------------------

def _rug(wide, high, colors, round_=False):
    """A woven rug with a border and a pattern of lozenges; fringes at its two short ends."""
    dark, main, light = colors
    image = Image.new("RGBA", (wide * 16, high * 16))
    w, h = image.size
    for y in range(h):
        for x in range(w):
            edge = min(x - 3, w - 4 - x, y, h - 1 - y)
            if round_:
                edge = min(w, h) / 2.0 - math.hypot(x + 0.5 - w / 2.0, y + 0.5 - h / 2.0)
            elif edge < 0:
                if y % 2 == 0 and 0 < y < h - 1:
                    image.putpixel((x, y), (*light, 255))
                continue
            if edge < 0:
                continue
            across = (abs(x - w / 2.0) + abs(y - h / 2.0) * 1.0)
            tone = dark if edge < 2 or 5 <= edge < 7 else light if 2 <= edge < 5 and (x + y) % 6 < 3 else main
            if edge >= 9 and int(across) % 16 < 3:
                tone = light if int(across) % 32 < 16 else dark
            grain = int((_noise(x % 64, y % 64, 305, 64) - 0.5) * 14)
            image.putpixel((x, y), tuple(max(0, min(255, v + grain)) for v in tone) + (255,))
    return image


def _mat(wide):
    image = Image.new("RGBA", (wide * 16, 14))
    for y in range(image.height):
        for x in range(image.width):
            rim = min(x, image.width - 1 - x, y, image.height - 1 - y)
            tone = (52, 40, 28) if rim < 2 else (118, 92, 58) if (x + y * 3) % 4 else (94, 72, 46)
            image.putpixel((x, y), (*tone, 255))
    return image


def _flower_bed(wide, high, petals, seed, trampled):
    """Earth with rows of flowers; trampled: stems broken, petals strewn about."""
    image = Image.new("RGBA", (wide * 16, high * 16))
    w, h = image.size
    for y in range(h):
        for x in range(w):
            rim = min(x, w - 1 - x, y, h - 1 - y)
            if rim < 1 and (x in (0, w - 1)) and (y in (0, h - 1)):
                continue
            v = int((_noise(x, y, seed, 64) - 0.5) * 22)
            tone = (92 + v, 92 + v, 98 + v) if rim < 2 and (x // 4 + y // 4) % 2 else (70 + v, 72 + v, 78 + v) if rim < 2 else (58 + v, 42 + v, 30 + v)
            leaf = _noise(x, y, seed + 9, 64)
            if rim > 2 and leaf > (0.8 if trampled else 0.4):                                   # what covers the earth
                tone = (52, 60, 34) if trampled else (34, 68, 36) if leaf < 0.62 else (50, 98, 48) if leaf < 0.86 else (82, 134, 64)
            image.putpixel((x, y), (*tone, 255))
    spots = [(5 + k * 6 + int(ms._hash(k, r, seed) * 3), 6 + r * 6 + int(ms._hash(r, k, seed + 1) * 3)) for r in range((h - 6) // 6) for k in range((w - 6) // 6)]
    for i, (x, y) in enumerate(spots):
        petal = ms.PALETTE[petals[i % len(petals)]]
        if trampled:
            lean = 1 if ms._hash(i, 7, seed) > 0.5 else -1
            pixels = [((k * lean, (k + 1) // 2), (52, 74, 40)) for k in range(5)] + [((-lean * 2, 1), (74, 58, 38)), ((lean * 4, 3), petal[0]), ((-lean, -1), petal[0])]
        else:
            pixels = [((dx, dy), (44, 92, 46) if (dx + dy) % 2 else (64, 122, 58)) for dx, dy in ((-2, 1), (-1, 2), (0, 2), (1, 2), (2, 1), (-2, 0), (2, 0), (0, 3))]
            pixels += [((dx, dy), petal[1] if dx + dy >= 0 else petal[2]) for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1))] + [((dx, dy), petal[0]) for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1))] + [((0, 0), (232, 190, 70))]
        for (dx, dy), tone in pixels:
            if 1 < x + dx < w - 2 and 1 < y + dy < h - 2:
                image.putpixel((x + dx, y + dy), (*tone, 255))
    return image


def _gazebo():
    """The floor of a pavilion: boards in rings round the middle, eight-sided, its beams above in shadow."""
    image = Image.new("RGBA", (144, 144))
    for y in range(144):
        for x in range(144):
            dx, dy = x - 71.5, y - 71.5
            far = max(abs(dx), abs(dy), (abs(dx) + abs(dy)) * 0.7072)
            if far > 71:
                continue
            v = int((_noise(x % 64, y % 64, 313, 64) - 0.5) * 16)
            tone = (150 + v, 142 + v, 128 + v) if far > 67 else (74, 62, 50) if int(far) % 8 == 7 else (132 + v, 108 + v, 82 + v)
            if min(abs(dx), abs(dy), abs(abs(dx) - abs(dy))) < 1.5 and far > 6:
                tone = tuple(int(k * 0.72) for k in tone)
            image.putpixel((x, y), (*tone, 255))
    return image


def _vegetables(kind, trampled):
    """A bed of the kitchen garden, 6 x 2 cells: earth raked in rows, what grows in them."""
    image = Image.new("RGBA", (96, 32))
    for y in range(32):
        for x in range(96):
            if x in (0, 95) and y in (0, 31):
                continue
            v = int((_noise(x, y, 340, 96) - 0.5) * 18) + (10 if y % 10 in (4, 5) else -8 if y % 10 in (9, 0) else 0)
            image.putpixel((x, y), (70 + v, 50 + v, 34 + v, 255))
    step = {"cabbage": 11, "carrot": 5, "tomato": 10, "pumpkin": 15}[kind]
    greens = ((34, 70, 34), (56, 104, 48), (98, 148, 74))
    for row in range(3 if kind != "pumpkin" else 2):
        cy = 5 + row * 10 if kind != "pumpkin" else 8 + row * 16
        for k in range(1, 96 // step):
            cx = k * step + int(ms._hash(k, row, 341) * 3) - 1
            if ms._hash(k, row, 342) < 0.12:
                continue
            for dy in range(-6, 7):
                for dx in range(-6, 7):
                    far = math.hypot(dx, dy)
                    n = _noise(cx + dx, cy + dy, 343, 96)
                    tone = None
                    if kind == "cabbage" and far < 4.4:
                        tone = greens[0] if far > 3.6 else (124, 168, 96) if far < 1.4 else greens[1 + (n > 0.5)]
                    elif kind == "carrot" and far < 2.6:
                        tone = (206, 110, 40) if far < 0.8 else greens[1 + (n > 0.4)] if n > 0.3 else None
                    elif kind == "tomato" and far < 4.0:
                        tone = (198, 46, 38) if n > 0.86 else (120, 88, 52) if dx == 0 and dy < 0 else greens[int(n * 2.4)] if n > 0.2 else None
                    elif kind == "pumpkin" and dx * dx + dy * dy * 1.5 < 27:
                        tone = (92, 72, 34) if abs(dx) < 1 and abs(dy) < 1 else (150, 74, 20) if far > 4 or abs(dx) == 3 else (222, 130, 44) if dx < 0 and dy < 0 else (194, 102, 30)
                    elif kind == "pumpkin" and far < 7 and n > 0.72:
                        tone = greens[1]
                    if tone and trampled:
                        if n > 0.55:
                            continue
                        tone = tuple(int(c * 0.6 + e * 0.4) for c, e in zip(tone, (52, 38, 26)))
                    if tone and 0 < cx + dx < 95 and 0 < cy + dy < 31:
                        image.putpixel((cx + dx, cy + dy), (*tone, 255))
    return image


def _hole_rim(wide, high):
    """Round a hole in a floor `wide` x `high` cells big (it lies in the middle, a cell of floor round it):
    broken boards that reach into it, splinters, cracks that run out, crumbs."""
    w, h = (wide + 2) * 16, (high + 2) * 16
    image = np.zeros((h, w, 4), dtype=np.uint8)
    def dot(x, y, tone, alpha=255):
        if 0 <= int(x) < w and 0 <= int(y) < h:
            image[int(y), int(x)] = (*[max(0, min(255, int(c))) for c in tone], alpha)
    for y in range(16, h - 16):                                                                   # the depth: dark, more so under the edge
        for x in range(16, w - 16):
            near = min((x - 16) * 0.75, (y - 16) * 0.6, w - 17 - x, h - 17 - y) + (ms._hash(x // 2, y // 2, 359) - 0.5) * 2
            dot(x, y, (10, 8, 10), 232 if near < 2 else 190 if near < 5 else 150 if near < 9 else 118)
    for side in range(4):
        long = (wide if side % 2 == 0 else high) * 16
        def put(along, into, tone, alpha=255):                                                  # into: + over the hole, - over the floor
            x, y = {0: (16 + along, 15 + into), 2: (16 + along, h - 16 - into), 1: (w - 16 - into, 16 + along), 3: (15 + into, 16 + along)}[side]
            dot(x, y, tone, alpha)
        for along in range(-1, long + 1):                                                         # the shaded edge
            for into in range(-2, 1):
                put(along, into, (22, 15, 11), 200 + into * 60)
        at = 0
        while at < long:                                                                          # the ends of the boards
            board = 3 + int(ms._hash(at, side, 360) * 4)
            reach = 1 + int(ms._hash(at, side, 361) ** 1.6 * 10)
            tone = (118, 82, 54) if ms._hash(at, side, 362) > 0.4 else (94, 64, 42)
            for k in range(board - 1):
                far = reach - int(ms._hash(at + k, side, 363) * 4)
                for into in range(-3, max(far, 0) + 1):
                    light = 1.35 if into >= far - 1 else 0.8 if k == board - 2 else 1.0           # (fresh wood where it broke)
                    if 0 <= at + k < long:
                        put(at + k, into, [c * light for c in tone])
                put(at + k, max(far, 0) + 1, (16, 11, 9))
            at += board
        for n in range(max(2, long // 14)):                                                       # cracks
            a, b, way = ms._hash(n, side, 364) * long, -2.0, -1.4 + ms._hash(n, side, 365) * 1.1 - 0.25
            bend = (ms._hash(n, side, 366) - 0.5) * 1.6
            for s in range(6 + int(ms._hash(n, side, 367) * 9)):
                put(a, b, (18, 13, 11), 235)
                put(a + 1, b, (150, 116, 84), 60)
                bend += (ms._hash(n * 17 + s, side, 368) - 0.5) * 1.1
                a, b = a + max(-1, min(1, bend)), b - 0.9
    for n in range((wide + high) * 5):                                                            # crumbs on the floor
        x, y = ms._hash(n, 1, 369) * w, ms._hash(n, 2, 369) * h
        if 11 < x < w - 12 and 11 < y < h - 12:
            continue
        tone = (138, 128, 114) if n % 3 else (110, 78, 52)
        dot(x, y, tone)
        dot(x + 1, y, [c * 0.8 for c in tone])
        dot(x, y + 1, [c * 0.55 for c in tone])
    return Image.fromarray(image)


def _debris(wide, high):
    """What fell through the hole: broken boards, plaster, dust. One walks over it."""
    w, h = wide * 16, high * 16
    image = Image.new("RGBA", (w, h))
    def dot(x, y, tone, alpha=255):
        if 0 <= int(x) < w and 0 <= int(y) < h:
            image.putpixel((int(x), int(y)), (*[max(0, min(255, int(c))) for c in tone], alpha))
    for y in range(h):
        for x in range(w):
            far = math.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2)) + (_noise(x, y, 370, 128) - 0.5) * 0.7
            if far < 0.85:
                dot(x, y, (142, 134, 120), int(110 * min(1.0, (0.85 - far) * 2.5) // 14 * 14))
    for n in range(wide * high * 4):                                                              # plaster and brick
        a, r = ms._hash(n, 1, 371) * math.tau, ms._hash(n, 2, 371) ** 0.7
        cx, cy, s = w / 2 + math.cos(a) * r * w * 0.44, h / 2 + math.sin(a) * r * h * 0.44, 1 + int(ms._hash(n, 3, 371) * 3)
        tone = (168, 160, 146) if n % 3 else (128, 84, 68)
        for y in range(s + 1):
            for x in range(s + 1):
                dot(cx + x, cy + y, [c * (0.45 if y == s or x == s else 1.1 if y == 0 else 0.92) for c in tone])
    for n in range(wide + high):                                                                  # boards
        a, long = ms._hash(n, 1, 372) * math.pi, 8 + ms._hash(n, 2, 372) * 12
        cx, cy = w / 2 + (ms._hash(n, 3, 372) - 0.5) * w * 0.55, h / 2 + (ms._hash(n, 4, 372) - 0.5) * h * 0.55
        for s in range(int(long * 2)):
            for t in range(-2, 3):
                x, y = cx + math.cos(a) * (s / 2 - long / 2) - math.sin(a) * t * 0.7, cy + math.sin(a) * (s / 2 - long / 2) + math.cos(a) * t * 0.7
                dot(x, y, (34, 24, 18) if abs(t) == 2 or s < 2 or s > long * 2 - 3 else (132, 94, 62) if t < 1 else (104, 72, 48))
    return image


FLAT = {
    "gazebo_floor": _gazebo,
    "hole_rim_3x3": lambda: _hole_rim(3, 3), "hole_rim_2x3": lambda: _hole_rim(2, 3), "debris_3x3": lambda: _debris(3, 3), "debris_2x3": lambda: _debris(2, 3),
    **{"bed_" + kind + end: (lambda kind=kind, end=end: _vegetables(kind, end != "")) for kind in ("cabbage", "carrot", "tomato", "pumpkin") for end in ("", "_down")},
    "rug_red": lambda: _rug(5, 4, ((74, 26, 30), (122, 46, 46), (176, 138, 92))), "rug_blue": lambda: _rug(5, 4, ((30, 44, 72), (54, 74, 110), (164, 164, 156))),
    "rug_green": lambda: _rug(4, 3, ((38, 58, 44), (66, 92, 66), (170, 158, 116))), "rug_big": lambda: _rug(7, 5, ((66, 34, 38), (110, 60, 52), (182, 152, 108))),
    "rug_round": lambda: _rug(4, 4, ((60, 44, 78), (100, 76, 122), (176, 160, 176)), True), "doormat": lambda: _mat(2),
    "bath_mat": lambda: _rug(2, 1, ((120, 136, 148), (158, 174, 184), (206, 214, 218))),
    "flowers_red": lambda: _flower_bed(5, 2, ("petal_red", "petal_white"), 310, False), "flowers_red_down": lambda: _flower_bed(5, 2, ("petal_red", "petal_white"), 310, True),
    "flowers_violet": lambda: _flower_bed(5, 2, ("petal_violet", "slide_yellow"), 311, False), "flowers_violet_down": lambda: _flower_bed(5, 2, ("petal_violet", "slide_yellow"), 311, True),
    "flowers_mixed": lambda: _flower_bed(3, 3, ("petal_white", "petal_violet", "petal_red"), 312, False), "flowers_mixed_down": lambda: _flower_bed(3, 3, ("petal_white", "petal_violet", "petal_red"), 312, True),
}


# --- Floors, and what stairs are made of ----------------------------------------------------------

def hall_tiles(x, y):
    """Reddish tiles set cornerwise."""
    a, b = (x + y) % 16, (x - y) % 16
    if a == 0 or b == 0:
        return (66, 54, 48)
    k = ms._hash((x + y) // 16 % 8, (x - y) // 16 % 8, 320)
    v = int(k * 16) + ins._grain(x, y, 321, 6)
    return (112 + v, 74 + v, 56 + v)


def bedroom_carpet(x, y):
    v = ins._grain(x, y, 322, 14) + (4 if (x + y * 2) % 6 < 2 else 0)
    return (88 + v, 92 + v, 104 + v)


def kids_carpet(x, y):
    v = ins._grain(x, y, 323, 12)
    star = (x % 32 - 8) ** 2 + (y % 32 - 8) ** 2 < 10 or (x % 32 - 24) ** 2 + (y % 32 - 24) ** 2 < 10
    return (164 + v, 146 + v, 84 + v) if star else (62 + v, 84 + v, 88 + v)


# What the pavements and the drives are laid with: pictures of 128 pixels, drawn as one from cell to cell.

def sidewalk_slabs(x, y):
    """Worn slabs in rows, each of its own shade, some cracked, some mended, moss in the joints."""
    row = y // 16
    wide = (24, 32, 16, 32, 24)
    k, n = (x + (row % 4) * 20) % 128, 0
    while k >= wide[n]:
        k, n = k - wide[n], n + 1
    v = ins._grain(x // 2, y // 2, 380, 8) + ins._grain(x, y, 381, 8)
    if k == 0 or y % 16 == 0:
        return (56, 70, 44) if _noise(x, y, 382, 128) > 0.62 else (50, 48, 46)
    kind = ms._hash(n, row, 383)
    v += int(ms._hash(n, row, 384) * 26) - 12 + (5 if k == 1 or y % 16 == 1 else 0)
    if kind > 0.8 and abs(k - 5 - (y % 16) * 0.6 - (ms._hash(y, n, 385) - 0.5) * 3) < 0.8:
        return (58, 55, 52)
    if kind < 0.1:
        return (88 + v, 80 + v, 72 + v)
    return (108 + v, 104 + v, 98 + v)


def sidewalk_bricks(x, y):
    """Small stones laid cornerwise in twos, with a few pale ones."""
    a, b = x // 8, y // 8
    lying = (a // 2 + b // 2) % 2 == 0
    edge = (y % 8 == 0 or x % 16 == 0) if lying else (x % 8 == 0 or y % 16 == 0)
    if edge:
        return (54, 62, 44) if _noise(x, y, 386, 128) > 0.64 else (52, 46, 44)
    stone = (a // 2, b) if lying else (a, b // 2 + 40)
    v = int(ms._hash(*stone, 387) * 22) - 10 + ins._grain(x, y, 388, 10)
    return (124 + v, 116 + v, 106 + v) if ms._hash(*stone, 389) > 0.9 else (110 + v, 88 + v, 78 + v)


def drive_asphalt(x, y):
    """Old asphalt: a mended patch, cracks with weeds, oil."""
    v = ins._grain(x, y, 390, 16) + int(_noise(x // 2, y // 2, 391, 64) * 8)
    patch = 20 < x < 66 and 76 < y < 104
    if patch and (x in (21, 65) or y in (77, 103)):
        return (32, 32, 34)
    for n, at in enumerate((30, 92)):
        turn = y * math.tau / 128
        line = (at + math.sin(turn + n) * 14 + math.sin(turn * 3 + n * 2) * 6 + math.sin(turn * 8) * 2 + ms._hash(y // 2, n, 392)) % 128
        if abs(x - line) < 0.8 and not patch and ms._hash(y // 12, n, 393) > 0.25:
            return (60, 78, 44) if _noise(x, y, 394, 128) > 0.6 else (34, 34, 36)
    oil = math.hypot(x - 96, y - 40) + _noise(x, y, 395, 128) * 9
    v -= 12 if oil < 15 else 0
    return (50 + v, 50 + v, 53 + v) if patch else (64 + v, 63 + v, 64 + v)


def drive_bricks(x, y):
    """Red bricks in rows across."""
    row = y // 8
    k = (x + (row % 2) * 8) % 128
    if y % 8 == 0 or k % 16 == 0:
        return (58, 66, 42) if _noise(x, y, 396, 128) > 0.66 else (54, 42, 38)
    v = int(ms._hash(k // 16, row, 397) * 28) - 14 + ins._grain(x, y, 398, 10) + (7 if y % 8 == 1 else 0)
    return (112 + v, 68 + v, 54 + v)


def drive_gravel(x, y):
    """Gravel, a little grass coming through."""
    if math.sin(x * math.tau / 128 * 2 + 1) * math.sin(y * math.tau / 128 * 3) > 0.45 and ms._hash(x, y // 2, 400) > 0.72:
        return (62, 84, 46) if ms._hash(x, y, 401) > 0.4 else (48, 66, 38)
    near, tone = 9.0, 0.0
    for cy in range(y // 4 - 1, y // 4 + 2):
        for cx in range(x // 4 - 1, x // 4 + 2):
            i, j = cx % 32, cy % 32
            far = math.hypot(x - cx * 4 - ms._hash(i, j, 402) * 4, (y - cy * 4 - ms._hash(i, j, 403) * 4) * 1.1)
            if far < near:
                near, tone = far, ms._hash(i, j, 404)
    v = tone * 46 - 18 - (34 if near > 2.3 else 0)
    return (122 + v, 114 + v, 100 + v)


def drive_cobbles(x, y):
    """Round cobbles in dark joints."""
    row = y // 11 if y < 121 else 11
    k = (x + (row % 2) * 6) % 128
    dx, dy = k % 13 - 6.3 if k < 117 else k - 117 - 5.0, y - row * 11 - 5.2
    if (dx / 6.0) ** 2 + (dy / 4.8) ** 2 > 1.0:
        return (52, 62, 42) if _noise(x, y, 405, 128) > 0.6 else (42, 40, 40)
    v = int(ms._hash(k // 13, row, 406) * 30) - 14 - dx * 1.2 - dy * 2.4 + ins._grain(x, y, 407, 8)
    return (100 + v, 100 + v, 104 + v)


def driveway(x, y):
    if x % 32 == 0 or y % 32 == 0:
        return (62, 62, 60)
    crack = abs((x * 2 + y * 3 + int(_noise(x // 4, y // 4, 324) * 9)) % 64 - 31) == 0 and 10 < x < 40
    v = ins._grain(x // 2, y // 2, 325, 10) + ins._grain(x, y, 326, 8)
    return (66, 64, 62) if crack else (98 + v, 96 + v, 92 + v)


def cellar_floor(x, y):
    """Old flagstones."""
    row = y // 16
    k = (x + (row % 2) * 12) % 64
    if y % 16 == 0 or k % 22 == 0:
        return (34, 32, 32)
    v = int(ms._hash(k // 22, row % 4, 327) * 14) + ins._grain(x, y, 328, 10)
    grime = (_noise(x, y, 329, 64) - 0.35) * 26
    return tuple(int(max(20, tone + v - grime)) for tone in (66, 63, 60))


def garden_path(x, y):
    """Stepping stones in the grass (the grass left out)."""
    row = y // 16 % 4
    cx, cy = 8 + (3 if row % 2 else -2), 8
    d = math.hypot((x % 16 - cx) / 6.6, (y % 16 - cy) / 5.6)
    if d > 1.0:
        return (0, 0, 0, 0)
    v = ins._grain(x, y, 329, 14) - (16 if d > 0.82 else 0)
    return (118 + v, 116 + v, 110 + v, 255)


def terrace(x, y):
    """Brick laid in a basket pattern."""
    cell = (x // 16 + y // 16) % 2
    u, v = (x % 16, y % 16) if cell else (y % 16, x % 16)
    if v % 8 == 0 or u == 0:
        return (72, 60, 56)
    g = ins._grain(x, y, 330, 10) + int(ms._hash(x // 16, y // 8, 331) * 12)
    return (124 + g, 80 + g, 64 + g)


FLOORS = {"hall_tiles": hall_tiles, "bedroom_carpet": bedroom_carpet, "kids_carpet": kids_carpet, "driveway": driveway, "cellar_floor": cellar_floor, "garden_path": garden_path,
          "terrace": terrace}


STEPS = {"wood": (150, 108, 74), "log": (118, 80, 50), "stone": (112, 110, 108), "metal": (112, 120, 130)}  # (what the grey steps are multiplied by)
RAILS = {"wood": ((62, 40, 26), (112, 76, 48), (150, 108, 72)), "log": ((44, 28, 18), (86, 56, 34), (120, 82, 52)), "stone": ((58, 57, 58), (92, 90, 90), (122, 120, 118)), "metal": ((52, 58, 66), (112, 120, 130), (178, 186, 194))}


def _recolored(path, tones, out):
    """A grey-ish picture of make_sprites in the three `tones` of another material."""
    image = Image.open(path).convert("RGBA")
    data = np.array(image).astype(int)
    solid = data[:, :, 3] > 200
    value = data[:, :, :3].mean(axis=2)
    if solid.any():
        low, high = np.percentile(value[solid], (33, 72))
        for k, mask in enumerate((value <= low, (value > low) & (value <= high), value > high)):
            data[mask & solid, :3] = tones[k]
    Image.fromarray(data.astype(np.uint8)).save(out)


def _steps(material):
    """The grey steps of make_sprites in the colour and the grain of the material."""
    for kind in ("tiles", "fills"):
        data = np.array(Image.open(os.path.join(ms.OUT, kind, "stairs.png")).convert("RGBA")).astype(float)
        for y in range(data.shape[0]):
            for x in range(data.shape[1]):
                grain = 1.0
                if material in ("wood", "log"):
                    grain = 0.9 + ms._noise(x // 4 % 16, y % 16, 340) * 0.2
                elif material == "stone":
                    grain = 0.84 + ms._noise(x // 2 % 16, y // 2 % 16, 341) * 0.3
                elif (x + y) % 4 == 0 or (x - y) % 4 == 0:                                     # a grating
                    grain = 0.72
                data[y, x, :3] *= np.array(STEPS[material]) / 210.0 * grain
        Image.fromarray(data.clip(0, 255).astype(np.uint8)).save(os.path.join(ms.OUT, kind, "stairs_%s.png" % material))


def siding():
    """Painted boards along the outside of a house's wall: tinted in the game (MapGenerator.coats)."""
    image = Image.new("RGBA", (16, 16))
    for y in range(16):
        for x in range(16):
            v = 236 + int((_noise(x, y, 350) - 0.5) * 16) - (34 if x % 8 == 7 else 0)
            image.putpixel((x, y), (min(v, 255),) * 3 + (255,))
    return image


def white_gaps():
    """A gap in a white fence: its low stile is white too (the ordinary drawing in other colours)."""
    kept = {name: ms.PALETTE[name] for name in ("wood", "wood_dark", "earth")}
    ms.PALETTE.update({"wood": ((150, 154, 160), (206, 210, 214), (242, 244, 246)), "wood_dark": ((132, 136, 144), (190, 194, 200), (234, 238, 242)),
                       "earth": ((74, 70, 60), (96, 90, 76), (118, 112, 96))})
    for name in ("fence_gap", "fence_gap_1"):
        draw, size = ms.OBJECTS[name]
        ms.object_sheet(draw, size).save(os.path.join(ms.OUT, "objects", name + "_white.png"))
    ms.PALETTE.update(kept)


ROUND = 0.93  # A thing whose picture fills less of its box than this gets a shape of its own.


def _hull(image):
    """The picture without its notches: what lies between its solid pixels both across and down. (Nobody
    is caught between two chairs, but a round thing is round.)"""
    solid = np.array(image)[:, :, 3] > 200
    across, down = np.zeros_like(solid), np.zeros_like(solid)
    for y in np.where(solid.any(axis=1))[0]:
        xs = np.where(solid[y])[0]
        across[y, xs.min():xs.max() + 1] = True
    for x in np.where(solid.any(axis=0))[0]:
        ys = np.where(solid[:, x])[0]
        down[ys.min():ys.max() + 1, x] = True
    whole = np.zeros((*solid.shape, 4), dtype=np.uint8)
    whole[across & down] = 255
    return Image.fromarray(whole)


def _coarse_rects(image):
    """The solid part of a picture as few rectangles: blocks of a few pixels that are at least half
    full. (What sees and walks past it has to try each of them.)"""
    side = 4 if max(image.size) > 48 else 2
    solid = np.array(image)[:, :, 3] > 200
    high, wide = (math.ceil(k / side) for k in solid.shape)
    padded = np.zeros((high * side, wide * side))
    padded[:solid.shape[0], :solid.shape[1]] = solid
    full = padded.reshape(high, side, wide, side).mean(axis=(1, 3)) >= 0.5
    small = np.zeros((high, wide, 4), dtype=np.uint8)
    small[full] = 255
    return [[k * side for k in rect] for rect in ms.solid_rects(Image.fromarray(small))]


def write(things, flat):
    """Draws `things` (name -> (cells, drawing, how its solid part is found)) and `flat` ones, and
    notes them in things.json beside those of the other tools. Returns the pictures."""
    os.makedirs(OUT, exist_ok=True)
    known = os.path.join(OUT, "things.json")
    table = json.load(open(known)) if os.path.exists(known) else {}
    images = {}
    for name, (cells, draw, how) in things.items():
        c = ms.Canvas((cells[0] * 16 + 8, cells[1] * 16 + 8))
        draw(c, cells[0] * 8 - 1.0, cells[1] * 8 - 1.0)
        images[name] = image = Image.fromarray(c.render())
        image.save(os.path.join(OUT, name + ".png"))
        solid = np.array(image)[:, :, 3] > 200
        if how in ("shaped", "tree"):
            rects = [[r[0] - image.width / 2, r[1] - image.height / 2, r[2], r[3]] for r in _coarse_rects(image)]
        elif how == "trunk":                                                                    # one passes under the rest
            rects = [[-7, -7, 14, 14]]
        elif how == "lamp":                                                                     # only its post
            rects = [[-3.5, -cells[1] * 8 + 2.5, 7, 7]]
        else:
            ys, xs = np.where(solid)
            rects = [[float(xs.min() + 1 - image.width / 2), float(ys.min() + 1 - image.height / 2), float(xs.max() - xs.min() - 1), float(ys.max() - ys.min() - 1)]]
            if solid[ys.min():ys.max() + 1, xs.min():xs.max() + 1].mean() < ROUND and how != "box":                  # its shadow would be a square
                rects = [[r[0] - image.width / 2, r[1] - image.height / 2, r[2], r[3]] for r in _coarse_rects(_hull(image))]
        table[name] = {"size": list(cells), "solid": rects}
        if how == "tall":
            table[name]["tall"] = True
        elif how == "lamp":
            table[name]["over"] = True                                                          # its arm too is over who walks there
        elif how in ("tree", "trunk"):
            table[name]["tree"] = True
            if how == "trunk":
                table[name]["over"] = True                                                      # its branches are drawn over who walks there
    for name, make in flat.items():
        images[name] = image = make()
        image.save(os.path.join(OUT, name + ".png"))
        table[name] = {"size": [math.ceil(image.width / 16), math.ceil(image.height / 16)], "flat": True}
        if name + "_down" in flat:
            table[name]["tramples"] = True
    with open(known, "w") as f:
        json.dump(table, f, separators=(",", ":"), sort_keys=True)
    return images


WIDE_FLOORS = {"sidewalk_slabs": sidewalk_slabs, "sidewalk_bricks": sidewalk_bricks, "drive_asphalt": drive_asphalt, "drive_bricks": drive_bricks,
    "drive_gravel": drive_gravel, "drive_cobbles": drive_cobbles}


def main(preview=None):
    images = write(THINGS, FLAT)
    for name, at in WIDE_FLOORS.items():
        images["floor " + name] = image = Image.new("RGB", (128, 128))
        for y in range(128):
            for x in range(128):
                image.putpixel((x, y), tuple(int(max(0, min(255, v))) for v in at(x, y)))
        image.save(os.path.join(ms.OUT, "ground", name + ".png"))
    for name, at in FLOORS.items():
        if name == "garden_path":
            image = Image.new("RGBA", (64, 64))
            for y in range(64):
                for x in range(64):
                    image.putpixel((x, y), tuple(int(v) for v in at(x, y)))
        else:
            image = ins._floor(at)
        image.save(os.path.join(ms.OUT, "ground", name + ".png"))
        images["floor " + name] = image
    siding().save(os.path.join(ms.OUT, "fills", "siding.png"))
    white_gaps()
    for material in STEPS:
        _steps(material)
        for kind in ("tiles", "fills"):
            _recolored(os.path.join(ms.OUT, kind, "railing.png"), RAILS[material], os.path.join(ms.OUT, kind, "railing_%s.png" % material))
    if preview:
        os.makedirs(preview, exist_ok=True)
        _preview(images, os.path.join(preview, "suburb.png"))


def _preview(images, path):
    out = Image.new("RGBA", (1100, 1000), (52, 58, 52, 255))
    x = y = 4
    row = 0
    for image in sorted(images.values(), key=lambda i: -i.height):
        if x + image.width > out.width:
            x, y, row = 4, y + row + 4, 0
        out.alpha_composite(image.convert("RGBA"), (x, y))
        x += image.width + 4
        row = max(row, image.height)
    out.crop((0, 0, out.width, min(y + row + 4, out.height))).resize((out.width * 3 // 2, min(y + row + 4, out.height) * 3 // 2), Image.NEAREST).convert("RGB").save(path)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
