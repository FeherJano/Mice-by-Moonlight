"""The warehouse: goods on pallets in many versions, racks, forklifts, a packing line, what is behind
the doors nobody talks about (a meat works, cold stores, a drug lab, chemicals, crates of guns),
machines, desks and screens, what lies on its floors, and its floors and walls.

    python tools/warehouse_sprites.py [--preview FOLDER]   just this
    python tools/make_sprites.py                            everything, this too

sprites/things/: as in suburb_sprites.py (scripts/map/themes/warehouse_theme.gd places them).
sprites/ground/: floors; sprites/fills/<look>.png: the walls of its blocks (MapGenerator.wall_looks).
"""
import math
import os
import sys

import numpy as np
from PIL import Image

import farm_sprites as farm
import indoor_sprites as ins
import make_sprites as ms
import suburb_sprites as sub

_hash = ms._hash
_noise = ms._noise
rbox = sub.rbox

ms.PALETTE.update({
    "drum_plastic": ((18, 52, 110), (30, 84, 164), (84, 142, 214)),
    "drum_lid": ((14, 38, 84), (22, 62, 126), (62, 112, 180)),
    "drum_yellow": ((140, 104, 18), (198, 152, 34), (238, 200, 88)),
    "drum_white": ((140, 146, 150), (190, 196, 200), (230, 234, 238)),
    "pallet_wood": ((84, 62, 38), (128, 98, 62), (168, 134, 90)),
    "pallet_dark": ((46, 33, 20), (70, 51, 32), (98, 74, 48)),
    "wrap_clear": ((92, 108, 118), (134, 152, 162), (186, 202, 212)),
    "sack_pale": ((132, 122, 98), (180, 168, 138), (216, 206, 178)),
    "sack_brown": ((96, 76, 50), (140, 114, 78), (180, 152, 112)),
    "steel_blue": ((28, 48, 78), (44, 74, 116), (86, 120, 164)),
    "beam_orange": ((140, 62, 16), (200, 94, 26), (236, 142, 70)),
    "lift_orange": ((150, 72, 14), (214, 112, 24), (246, 164, 74)),
    "lift_red": ((112, 24, 22), (164, 40, 36), (210, 84, 74)),
    "steel": ((104, 112, 120), (156, 164, 172), (210, 216, 222)),
    "steel_dark": ((58, 64, 72), (88, 96, 104), (126, 134, 142)),
    "meat": ((104, 26, 28), (158, 50, 48), (204, 98, 90)),
    "meat_fat": ((178, 140, 126), (218, 188, 172), (244, 222, 210)),
    "meat_dark": ((68, 14, 18), (106, 26, 30), (148, 54, 52)),
    "ice": ((136, 168, 184), (184, 212, 224), (226, 242, 248)),
    "murk": ((44, 50, 28), (74, 82, 46), (128, 138, 92)),
    "acid": ((58, 122, 20), (104, 184, 36), (176, 236, 92)),
    "amber": ((130, 74, 14), (188, 116, 26), (232, 172, 74)),
    "flask": ((104, 138, 146), (158, 192, 198), (214, 236, 240)),
    "pink_fluid": ((140, 40, 96), (200, 72, 144), (240, 140, 196)),
    "powder": ((170, 170, 166), (218, 218, 214), (246, 246, 244)),
    "banknote": ((54, 86, 58), (86, 124, 88), (134, 168, 132)),
    "gun": ((20, 22, 24), (38, 40, 44), (72, 76, 82)),
    "olive": ((46, 52, 30), (74, 82, 48), (108, 118, 76)),
    "belt": ((24, 24, 28), (40, 41, 46), (62, 64, 70)),
    "office_grey": ((98, 100, 100), (142, 146, 144), (184, 188, 186)),
    "desk_pale": ((128, 104, 74), (172, 146, 108), (208, 184, 146)),
    "crt": ((124, 118, 102), (168, 162, 144), (206, 200, 182)),
    "glow_blue": ((40, 96, 150), (70, 148, 210), (170, 220, 250)),
    "glow_green": ((30, 110, 60), (56, 172, 96), (150, 238, 170)),
    "warn_red": ((120, 18, 16), (190, 34, 28), (246, 96, 78)),
    "boiler_green": ((34, 62, 56), (54, 94, 84), (92, 134, 122)),
    "copper": ((112, 58, 34), (168, 94, 58), (220, 146, 104)),
    "locker_blue": ((46, 62, 82), (72, 92, 118), (108, 130, 156)),
    "locker_green": ((52, 72, 62), (80, 106, 92), (118, 144, 130)),
    "porcelain": ((160, 168, 172), (212, 218, 220), (242, 246, 246)),
    "cab_white": ((138, 142, 148), (190, 194, 200), (232, 236, 240)),
    "cargo_grey": ((92, 96, 100), (132, 138, 142), (174, 180, 184)),
    "cargo_green": ((36, 66, 50), (56, 98, 76), (94, 138, 114)),
})


# --- What goods are made of --------------------------------------------------------------------------

def drum(c, x, y, r=6.6, body="drum_plastic", top=9.0, lid=None):
    """A barrel standing: its rim, its lid and the two bungs in it."""
    c.ellipse(x, y, r, r, body, top, False)
    c.ellipse(x, y, r - 1.3, r - 1.3, lid or {"drum_plastic": "drum_lid"}.get(body, body), top - 0.9, False)
    c.ellipse(x, y, r - 2.4, r - 2.4, body, top - 0.4, False)
    c.ellipse(x - r * 0.36, y - r * 0.2, 1.2, 1.2, "black", top + 0.3, False)
    c.ellipse(x + r * 0.36, y + r * 0.2, 0.9, 0.9, "steel", top + 0.3, False)


def pallet(c, x0, y0, x1, y1):
    """Boards on bearers: what goods stand on."""
    c.box(x0 + 1, y0 + 1, x1 - 1, y1 - 1, "pallet_dark", 1.4)
    count = max(int((y1 - y0) // 6), 2)
    for k in range(count):
        a = y0 + k * (y1 - y0) / count
        c.box(x0, a + 0.5, x1, a + (y1 - y0) / count - 1.2, "pallet_wood" if _hash(k, int(x1), 500) > 0.3 else "wood_dark", 2.6)


def crate(c, x0, y0, x1, y1, top, wood="crate_wood", edge="crate_edge", seed=0, brace=True):
    """A wooden box: planks in a frame, a board nailed across."""
    sub.grained(c, x0, y0, x1, y1, wood, edge, top, seed % 2 == 0, 5, 510 + seed)
    for a in ((x0, y0, x1, y0 + 2), (x0, y1 - 2, x1, y1), (x0, y0, x0 + 2, y1), (x1 - 2, y0, x1, y1)):
        c.box(*a, edge, top + 0.8)
    if brace and x1 - x0 > 11:
        c.capsule([(x0 + 2, y0 + 2), (x1 - 2, y1 - 2)] if seed % 3 else [(x1 - 2, y0 + 2), (x0 + 2, y1 - 2)], 1.1, edge, top + 0.8)
    for x, y in ((x0 + 1, y0 + 1), (x1 - 1, y0 + 1), (x0 + 1, y1 - 1), (x1 - 1, y1 - 1)):
        c.ellipse(x, y, 0.6, 0.6, "steel", top + 1.1, False)


def sack(c, x, y, w, h, cloth="sack_pale", top=7.0, stamp=None):
    rbox(c, x - w, y - h, x + w, y + h, 2.4, cloth, top, True)
    c.box(x - w + 1, y - h + 0.6, x - w + 2, y + h - 0.6, "sack_brown", top)
    if stamp:
        c.box(x - 2.4, y - 1.2, x + 2.4, y + 1.2, stamp, top + 0.4)


CARDS = ("box_card", "box_dull", "box_red")
LIDS = ("tape", "cross", "label", "tape", "label")


def cards(c, x0, y0, x1, y1, cols, rows, top, seed, uneven=2.0):
    """A layer of cartons."""
    w, h = (x1 - x0) / cols, (y1 - y0) / rows
    for j in range(rows):
        for i in range(cols):
            k = _hash(i, j, 520 + seed)
            sub._carton(c, x0 + i * w + 0.4, y0 + j * h + 0.4, x0 + (i + 1) * w - 0.4, y0 + (j + 1) * h - 0.4, CARDS[int(k * 3)],
                        top + round(_hash(i, j, 530 + seed) * uneven), LIDS[int(_hash(j, i, 540 + seed) * 5)], (i + j + seed) % 2 == 0)


# --- Loads of a pallet, 2 x 2 cells: one looks over the low ones, not over the tall ------------------

def load_cartons(seed):
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        cards(c, -hw + 1, -hl + 1, hw - 1, hl - 1, *((2, 2), (3, 2), (2, 3), (3, 3))[seed % 4], 7.0, seed)
    return draw


def load_crates(seed):
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        wood, edge = (("crate_wood", "crate_edge"), ("crate_grey", "metal_dark"), ("crate_green", "crate_edge"))[seed % 3]
        if seed % 2:
            crate(c, -hw + 1, -hl + 1, hw - 1, hl - 1, 8.0, wood, edge, seed)
        else:
            for x, y in ((-hw + 1, -hl + 1), (0.2, -hl + 1), (-hw + 1, 0.2), (0.2, 0.2)):
                crate(c, x, y, x + hw - 1.4, y + hl - 1.4, 7.0 + round(_hash(int(x), int(y), seed) * 2), wood, edge, seed + int(x + y) % 5)
        c.box(-5, -2, 5, 2, "linen", 9.4)
        c.box(-3.6, -0.6, 3.6, 0.6, "black", 9.6)
    return draw


def load_sacks(seed):
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        cloth, stamp = (("sack_pale", "warn_red"), ("sack_brown", "black"), ("powder", "drum_plastic"))[seed % 3]
        for j in range(3):
            for i in range(2):
                sack(c, -7.2 + i * 14.4 + (_hash(i, j, seed) - 0.5) * 1.6, -9.6 + j * 9.6, 7.0, 4.6, cloth, 7.0 + (i + j) % 2, stamp)
        sack(c, 1, -3 + seed, 7.4, 4.8, cloth, 10.0, stamp)
    return draw


def load_drums(seed):
    bodies = (("drum_plastic",) * 4, ("drum_plastic", "drum_plastic", "drum_white", "drum_plastic"), ("drum_yellow", "drum_rust", "drum_yellow", "drum_green"),
              ("drum_plastic", "drum_yellow", "drum_plastic", "drum_plastic"))[seed % 4]
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        for k, (x, y) in enumerate(((-7.4, -7.4), (7.4, -7.4), (-7.4, 7.4), (7.4, 7.4))):
            drum(c, x, y, 7.0, bodies[k])
        c.capsule([(-hw + 1, 0), (hw - 1, 0)], 0.8, "black", 9.8)                                     # the strap round them
    return draw


def load_wrapped(seed):
    """Whatever it is, it is wound in foil."""
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        rbox(c, -hw + 1.4, -hl + 1.4, hw - 1.4, hl - 1.4, 3, ("wrap_clear", "black", "wrap_clear")[seed % 3], 8.0, True)
        if seed % 3 != 1:
            for x in (-6, 1, 8):
                c.box(x - 2.6, -hl + 4, x + 2.6, hl - 4, ("box_card", "drum_plastic", "warn_red")[(seed + x) % 3], 7.6)
        for k in range(4):                                                                              # the folds of the foil
            y = -hl + 4 + k * 7
            c.capsule([(-hw + 2, y), (hw - 2, y + (3 if k % 2 else -2))], 0.6, "wrap" if seed % 3 != 1 else "steel_dark", 9.4)
        c.box(3, 3, 10, 8, "linen", 9.6)
        for k in range(4):
            c.box(4 + k * 1.5, 4, 4.7 + k * 1.5, 7, "black", 9.8)
    return draw


def load_canisters(seed):
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        for j in range(3):
            for i in range(3):
                x, y = -9.6 + i * 9.6, -9.6 + j * 9.6
                body = ("powder", "drum_plastic", "powder")[(i + j + seed) % 3] if seed % 2 else "powder"
                rbox(c, x - 4.2, y - 4.2, x + 4.2, y + 4.2, 1.6, body, 7.0, True)
                c.ellipse(x + 2, y - 2, 1.4, 1.4, "warn_red", 9.0, False)
                c.box(x - 3, y + 0.6, x + 0.8, y + 1.6, "steel_dark", 8.4)
    return draw


def load_tins(seed):
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        for j in range(5):
            for i in range(5):
                x, y = -11.4 + i * 5.7, -11.4 + j * 5.7
                c.ellipse(x, y, 2.7, 2.7, "steel", 7.0, False)
                c.ellipse(x, y, 1.6, 1.6, ("warn_red", "banknote", "amber")[(i + j * 2 + seed) % 3], 7.4, False)
    return draw


def load_bricks(c, hw, hl):
    """Packets the size of a brick, taped up, under a tarpaulin somebody has thrown back."""
    pallet(c, -hw, -hl, hw, hl)
    for j in range(4):
        for i in range(3):
            rbox(c, -hw + 1.6 + i * 9.4, -hl + 1.6 + j * 7, -hw + 10.2 + i * 9.4, -hl + 7.8 + j * 7, 1, "powder" if (i + j) % 4 else "sack_brown", 7.0 + (i * j) % 2)
            c.box(-hw + 5.4 + i * 9.4, -hl + 1.8 + j * 7, -hw + 6.4 + i * 9.4, -hl + 7.6 + j * 7, "box_tape", 8.4)
    rbox(c, -hw, 3, hw, hl, 2, "olive", 9.4, True)
    c.capsule([(-hw + 2, 4), (hw - 2, 5)], 1.4, "olive", 10.8)


def tall(low):
    """The same twice as high: a second load on the first, a little out of line."""
    def draw(c, hw, hl):
        low(c, hw, hl)
        c.height[c.height > 0] += 8.0
        c.box(-hw, hl - 2.2, hw, hl, "pallet_dark", 6.0)
        for x in (-hw + 3, 0, hw - 3):
            c.box(x - 1.4, hl - 2.2, x + 1.4, hl - 0.6, "pallet_wood", 7.0)
    return draw


def empty_pallets(seed):
    def draw(c, hw, hl):
        for k in range(2 + seed):
            shift = (_hash(k, seed, 550) - 0.5) * 2.4
            c.height[c.height > 0] += 1.6
            pallet(c, -hw + 1.2 + shift, -hl + 1.2 - shift, hw - 1.2 + shift, hl - 1.2 - shift)
        for y in np.arange(-hl + 5, hl - 3, 6.8):
            c.box(-hw + 2.4, y, hw - 2.4, y + 1.3, "black", 9.0 + seed)
        c.height[c.height > 0] += 3.0
    return draw


def pallet_leaning(c, hw, hl):
    """Broken ones, thrown on a heap."""
    pallet(c, -hw + 1, -hl + 3, hw - 6, hl - 2)
    for k, (a, b) in enumerate((((-hw + 3, -hl + 2), (hw - 3, -hl + 9)), ((-hw + 3, 6), (hw - 2, -4)), ((-4, hl - 2), (hw - 4, 4)), ((-hw + 2, 0), (2, hl - 3)))):
        c.capsule([a, b], 2.0, "pallet_wood" if k % 2 else "wood_dark", 6.0 + k)


# --- Boxes on their own ---------------------------------------------------------------------------------

def single_crate(seed):
    def draw(c, hw, hl):
        wood, edge = (("crate_wood", "crate_edge"), ("crate_grey", "metal_dark"), ("wood", "wood_dark"), ("crate_green", "crate_edge"))[seed % 4]
        if seed == 4:                                                                                    # the lid gone, straw in it
            crate(c, -hw, -hl, hw, hl, 6.0, "crate_wood", "crate_edge", 0, False)
            c.box(-hw + 2.4, -hl + 2.4, hw - 2.4, hl - 2.4, "straw", 7.2)
            c.ellipse(0, 1, 2.6, 2.6, "amber", 8.4)
            return
        crate(c, -hw, -hl, hw, hl, 7.0, wood, edge, seed)
    return draw


def big_crate(seed):
    def draw(c, hw, hl):
        crate(c, -hw, -hl, hw, hl, 9.0, *(("crate_wood", "crate_edge"), ("wood", "crate_edge"), ("crate_grey", "metal_dark"))[seed % 3], seed + 1)
        if seed % 3 == 0:                                                                                # this side up
            for x in (-4, 4):
                c.box(x - 0.7, -4, x + 0.7, 5, "black", 10.6)
                c.triangle((x - 3, -3), (x + 3, -3), (x, -8), "black", 10.6)
        elif seed % 3 == 1:
            c.ellipse(0, 0, 5, 5, "warn_red", 10.6, False)
            c.ellipse(0, 0, 3.6, 3.6, "wood", 10.8, False)
            c.capsule([(-3.4, 3.4), (3.4, -3.4)], 0.8, "warn_red", 11.6)
        else:
            c.box(-hw + 3, -3, hw - 3, 3, "steel_dark", 10.4)
    return draw


def gun_crate(open_):
    """3 x 2: an army box; open, there are rifles in the straw."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 1, "olive", 7.0)
        for x in (-hw + 6, hw - 6):
            c.box(x - 1.4, -hl, x + 1.4, hl, "metal_dark", 7.8)
        if not open_:
            c.box(-hw, -0.5, hw, 0.5, "crate_edge", 7.4)
            for k in range(5):
                c.box(-8 + k * 3.6, -7, -6 + k * 3.6, -4, "linen", 8.0)
            return
        c.box(-hw + 2.6, -hl + 2.6, hw - 2.6, hl - 2.6, "straw", 7.6)
        for y in (-7, 0, 7):
            c.capsule([(-hw + 6, y), (hw - 7, y)], 0.9, "gun", 9.4)
            c.box(-hw + 5, y - 1.6, -hw + 14, y + 1.9, "walnut", 9.0)
            c.box(-hw + 14, y - 1.2, -hw + 24, y + 1.6, "gun", 9.2)
            c.capsule([(-hw + 19, y + 1), (-hw + 21, y + 4.4)], 1.2, "gun", 9.6)
    return draw


def money_table(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 1, "desk_pale", 6.0)
    for i in range(6):
        for j in range(3):
            if _hash(i, j, 560) < 0.2:
                continue
            x, y = -hw + 5 + i * 7, -hl + 5.4 + j * 7
            c.box(x - 2.8, y - 1.8, x + 2.8, y + 1.8, "banknote", 7.6 + round(_hash(j, i, 561) * 3))
            c.box(x - 0.7, y - 1.8, x + 0.7, y + 1.8, "linen", 8.2 + round(_hash(j, i, 561) * 3))
    rbox(c, hw - 14, -hl + 3, hw - 3, 2, 1.4, "black", 9.0)                                              # it counts them
    c.box(hw - 12, -hl + 5, hw - 6, -hl + 7.4, "glow_green", 9.8)


def safe(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl - 1, 1.6, "steel_dark", 13.0)
    c.box(-hw + 2, hl - 6, hw - 2, hl, "steel", 12.4)
    c.ellipse(0, hl - 3, 2.6, 2.4, "black", 14.0, False)
    c.box(-hw + 4, -hl + 4, hw - 4, hl - 9, "metal_dark", 13.4)


# --- Barrels ------------------------------------------------------------------------------------------------

def one_drum(body, rusty=False):
    def draw(c, hw, hl):
        drum(c, 0, 0, hw, body)
        if rusty:
            for x, y in ((-2, 2.6), (3, -3)):
                c.ellipse(x, y, 1.6, 1.2, "rust", 9.3, False)
        if body == "drum_yellow":                                                                        # one should not open it
            c.triangle((-2.6, 2), (2.6, 2), (0, -2.8), "black", 9.4)
    return draw


def drums(seed):
    """2 x 2: three or four standing together."""
    def draw(c, hw, hl):
        places = ((-7.6, -7.4), (7.4, -7.6), (-7.2, 7.4), (7.6, 7.2))[: 4 if seed % 2 else 3]
        bodies = ("drum_plastic", "drum_plastic", "drum_yellow", "drum_plastic", "drum_rust")
        for k, (x, y) in enumerate(places):
            drum(c, x, y, 7.2, bodies[(k * 2 + seed) % 5], 9.0)
        if seed % 2 == 0:
            rbox(c, 2.4, 2.4, 12, 12, 1.6, "powder", 6.0, True)
            c.ellipse(9, 5, 1.4, 1.4, "warn_red", 7.6, False)
    return draw


def drum_tipped(body, fluid):
    """2 x 1, lying: it has run out."""
    def draw(c, hw, hl):
        rbox(c, -hw + 1, -hl + 0.6, hw - 4, hl - 0.6, 1.6, body, 7.0, True)
        for x in (-hw + 6, 0, hw - 9):
            c.box(x - 0.8, -hl + 0.6, x + 0.8, hl - 0.6, body, 8.0)
        c.ellipse(hw - 4.4, 0, 2.0, hl - 1.0, fluid, 7.6, False)
        c.ellipse(hw - 2.6, 1.6, 2.4, 2.4, fluid, 3.4, False)
    return draw


def ibc_tank(fluid):
    """A white cube in a cage on a pallet, a tonne of something."""
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        rbox(c, -hw + 1.4, -hl + 1.4, hw - 1.4, hl - 1.4, 2.6, fluid, 11.0, True)
        for k in range(5):
            a = -hw + 1.6 + k * (hw * 2 - 3.2) / 4
            c.box(a - 0.6, -hl + 1, a + 0.6, hl - 1, "steel", 12.4)
            c.box(-hw + 1, a - 0.6, hw - 1, a + 0.6, "steel", 12.4)
        c.ellipse(0, 0, 4.2, 4.2, "black", 13.2, False)
        c.ellipse(0, 0, 2.6, 2.6, "warn_red", 13.6, False)
    return draw


# --- Racks -------------------------------------------------------------------------------------------------

def rack(seed, frame="beam_orange", what="mixed", post="steel_blue"):
    """4 x 2, high: a bay of a pallet rack and what stands on top of it."""
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, hl, "metal_dark", 8.0)
        for k in range(11):
            c.box(-hw + 2 + k * 6, -hl + 2, -hw + 3 + k * 6, hl - 2, "steel_dark", 8.8)
        for side in (-1, 1):                                                                             # two pallets on it
            x0, x1 = (-hw + 3, -1) if side < 0 else (1, hw - 3)
            kind = int(_hash(side, seed, 570) * 6) if what == "mixed" else {"meat": 6, "cold": 7, "tins": 8, "paint": 9}[what]
            if kind == 0:
                cards(c, x0, -hl + 3, x1, hl - 3, 2, 2, 11.0, seed + side)
            elif kind == 1:
                cards(c, x0, -hl + 3, x1, hl - 3, 3, 2, 11.0, seed + side + 9)
            elif kind == 2:
                crate(c, x0 + 1, -hl + 3, x1 - 1, hl - 3, 12.0, "crate_wood", "crate_edge", seed)
            elif kind == 3:
                for x in (x0 + 7, x1 - 7):
                    for y in (-6, 6):
                        drum(c, x, y, 5.8, "drum_plastic" if (seed + side) % 2 else "drum_rust", 12.0)
            elif kind == 4:
                rbox(c, x0 + 1, -hl + 3, x1 - 1, hl - 3, 3, "wrap_clear", 12.0, True)
                for y in (-7, 0, 7):
                    c.capsule([(x0 + 2, y), (x1 - 2, y - 2)], 0.6, "wrap", 13.0)
            elif kind == 5:
                for j in range(3):
                    sack(c, (x0 + x1) / 2, -8 + j * 8, 11, 4, "sack_pale" if seed % 2 else "sack_brown", 11.0 + j % 2)
            elif kind == 6:                                                                               # sides of meat in trays
                for j in range(3):
                    c.box(x0 + 1, -11 + j * 8, x1 - 1, -5 + j * 8, "steel", 10.6)
                    c.capsule([(x0 + 5, -8 + j * 8), (x1 - 6, -8 + j * 8)], 2.6, "meat", 13.0)
                    c.capsule([(x0 + 7, -9 + j * 8), (x1 - 9, -9 + j * 8)], 0.8, "meat_fat", 14.0)
            elif kind == 7:                                                                               # frozen, in crates of ice
                for j in range(2):
                    rbox(c, x0 + 1, -hl + 3 + j * 12, x1 - 1, -hl + 13 + j * 12, 1.4, "drum_plastic", 10.6)
                    for i in range(4):
                        c.ellipse(x0 + 6 + i * 5.4, -hl + 8 + j * 12, 2.7, 3.2, "ice" if (i + j) % 3 else "meat_dark", 13.0)
            elif kind == 8:
                for j in range(4):
                    for i in range(5):
                        c.ellipse(x0 + 3.5 + i * 5.4, -9.6 + j * 6.4, 2.5, 2.5, ("steel", "amber", "warn_red", "banknote")[(i * 2 + j + seed) % 4], 11.5, False)
            else:
                for j in range(3):
                    for i in range(4):
                        x, y = x0 + 4.6 + i * 6.6, -8.4 + j * 8.4
                        c.ellipse(x, y, 3.0, 3.0, "steel", 11.5, False)
                        c.ellipse(x, y, 2.0, 2.0, ("drum_plastic", "warn_red", "drum_yellow", "farm_green")[(i + j * 3 + seed) % 4], 11.8, False)
        for y in (-hl + 1.2, hl - 1.2):
            c.box(-hw, y - 1.2, hw, y + 1.2, frame, 14.0)
        for x in (-hw + 1.4, 0, hw - 1.4):
            c.box(x - 1.4, -hl, x + 1.4, hl, post, 13.0)
            for y in (-hl + 1.6, hl - 1.6):
                c.box(x - 1.8, y - 1.6, x + 1.8, y + 1.6, post, 15.0)
    return draw


def shelf(kind):
    """4 x 1, high, by a wall."""
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, hl, "steel_dark", 11.0)
        c.box(-hw + 1, -hl + 1, hw - 1, hl - 1, "metal_dark", 10.6)
        x, k = -hw + 3.4, 0
        while x < hw - 3:
            pick = _hash(k, 7, 580 + len(kind))
            if kind == "bottles":
                c.ellipse(x, -2 + pick * 3, 2.0, 2.0, ("amber", "flask", "acid", "drum_plastic", "amber")[int(pick * 5)], 13.0)
                c.ellipse(x, -2 + pick * 3, 0.9, 0.9, "black", 15.0, False)
                x += 4.6
            elif kind == "folders":
                c.box(x - 1.4, -4.4, x + 1.3, 4, ("book_red", "book_blue", "linen", "black", "book_gold")[int(pick * 5)], 12.6 + pick)
                c.box(x - 0.6, 1, x + 0.5, 3, "linen", 14.0)
                x += 3.4
            elif kind == "parts":
                rbox(c, x - 2.6, -4, x + 3.6, 4, 1, ("warn_red", "drum_plastic", "drum_yellow")[int(pick * 3)], 12.0)
                for i in range(3):
                    c.ellipse(x - 1 + i * 1.7, pick * 3 - 1, 1.0, 1.0, "steel", 13.4)
                x += 7.4
            else:                                                                                          # parts of machines, wound cable
                c.ellipse(x + 1, 0, 3.4, 3.4, "black" if pick < 0.5 else "copper", 12.4)
                c.ellipse(x + 1, 0, 1.4, 1.4, "steel", 14.0, False)
                x += 7.8
            k += 1
        for x in (-hw + 1, hw - 1):
            c.box(x - 1, -hl, x + 1, hl, "steel_blue", 14.0)
    return draw


# --- Vehicles ----------------------------------------------------------------------------------------------

def forklift(paint, load=None):
    """2 x 4: the forks to the south."""
    def draw(c, hw, hl):
        back, front = -hl, hl - 18
        for side in (-1, 1):
            c.box(side * (hw - 2.4) - 2.4, back + 5, side * (hw - 2.4) + 2.4, back + 15, "tyre", 4.0)
            c.box(side * (hw - 2.4) - 2.4, front - 14, side * (hw - 2.4) + 2.4, front - 2, "tyre", 4.0)
            c.box(side * 6 - 1.6, front, side * 6 + 1.6, hl, "steel_dark", 4.0)                            # the forks
        rbox(c, -hw + 2, back, hw - 2, front - 2, 3, paint, 7.0, True)
        rbox(c, -hw + 3, back, hw - 3, back + 9, 3.5, "metal_dark", 8.6, True)                              # its counterweight
        rbox(c, -6.4, back + 13, 6.4, back + 23, 2, "black", 8.4, True)                                     # the seat, the wheel
        c.ellipse(0, back + 28, 3.4, 3.4, "black", 9.4, False)
        c.ellipse(0, back + 28, 2.0, 2.0, "metal", 9.6, False)
        for y in (back + 11, back + 32):                                                                    # the cage over it
            c.box(-hw + 2, y - 0.9, hw - 2, y + 0.9, "black", 13.0)
        for x in (-hw + 3, -3.4, 3.4, hw - 3):
            c.box(x - 0.8, back + 11, x + 0.8, back + 32, "black", 13.0)
        c.box(-hw + 1, front - 2, hw - 1, front + 1.6, "steel_dark", 12.0)                                   # the mast
        for x in (-6, 6):
            c.box(x - 1.4, front - 3, x + 1.4, front + 2.4, "steel", 13.4)
        c.ellipse(-hw + 6, back + 4, 1.8, 1.8, "beam_orange", 12.0)
        if load == "crate":
            crate(c, -hw + 1, front + 3, hw - 1, hl, 9.0, "crate_wood", "crate_edge", 1)
    return draw


def pallet_jack(c, hw, hl):
    """2 x 3: the yellow barrow for pallets."""
    for side in (-1, 1):
        rbox(c, side * 7 - 3, -8, side * 7 + 3, hl, 1.4, "drum_yellow", 4.0)
        c.ellipse(side * 7, hl - 3, 1.8, 1.8, "tyre", 5.0, False)
    rbox(c, -10, -13, 10, -5, 2, "drum_yellow", 6.0)
    c.ellipse(0, -11, 4, 4, "black", 7.0)
    c.capsule([(0, -11), (3, -hl + 3)], 1.4, "black", 9.0)
    c.capsule([(-2, -hl + 2), (8, -hl + 3)], 1.4, "tyre", 10.0)


def hand_truck(c, hw, hl):
    for side in (-1, 1):
        c.capsule([(side * 4.4, -hl + 1), (side * 4.4, hl - 3)], 1.0, "warn_red", 5.0)
        c.ellipse(side * 6, hl - 2.6, 1.4, 2.4, "tyre", 5.0, False)
    for y in (-3, 1):
        c.box(-4.4, y - 0.7, 4.4, y + 0.7, "warn_red", 5.4)
    c.box(-5, hl - 2, 5, hl, "steel", 4.0)


def lorry(cab, cargo, long_nose=False):
    """5 x 12: the cab to the south, the box behind it."""
    def draw(c, hw, hl):
        nose = 30
        for side in (-1, 1):
            for y in (-hl + 16, -hl + 32, hl - 15):
                c.box(side * (hw - 2) - 3, y - 8, side * (hw - 2) + 3, y + 8, "tyre", 3.0)
        rbox(c, -hw + 1, -hl, hw - 1, hl - nose, 2, cargo, 13.0)
        for k in range(int((hl * 2 - nose) // 12)):                                                          # the ribs of its box
            c.box(-hw + 1, -hl + 6 + k * 12, hw - 1, -hl + 7.4 + k * 12, cargo, 14.0)
        c.box(-hw + 3, -hl, hw - 3, -hl + 2.4, "steel_dark", 13.6)
        c.box(-0.6, -hl, 0.6, -hl + 2.4, "black", 14.0)
        c.box(-hw + 6, hl - nose, hw - 6, hl - nose + 4, "metal_dark", 6.0)
        rbox(c, -hw + 2.4, hl - nose + 3, hw - 2.4, hl, 5, cab, 9.0, True)
        rbox(c, -hw + 5, hl - 13, hw - 5, hl - 5, 2, "glass", 10.6)
        rbox(c, -hw + 6, hl - nose + 6, hw - 6, hl - 14, 3, cab, 12.0, True)
        for side in (-1, 1):
            c.ellipse(side * (hw - 7), hl - 2.4, 3, 2, "light", 10.0)
            c.box(side * (hw + 0.4) - 1.4, hl - 14, side * (hw + 0.4) + 1.4, hl - 8, "black", 10.0)
            c.box(side * (hw - 6) - 3, -hl + 0.4, side * (hw - 6) + 3, -hl + 2, "lamp_red", 14.6)
        c.box(-9, hl - nose + 9, 9, hl - nose + 11, "black", 13.0)
    return draw


def lorry_open(c, hw, hl):
    """The same with its box open at the top: half unloaded."""
    lorry("lift_red", "metal_dark")(c, hw, hl)
    rbox(c, -hw + 3, -hl + 3, hw - 3, hl - 33, 1, "pallet_dark", 15.0)
    sub.grained(c, -hw + 4, -hl + 4, hw - 4, hl - 34, "crate_grey", "crate_edge", 15.4, False, 6)
    cards(c, -hw + 5, hl - 68, hw - 5, hl - 36, 3, 2, 18.0, 3)
    crate(c, -hw + 6, hl - 96, 4, hl - 72, 18.0, "crate_green", "crate_edge", 1)
    for y in (-hl + 16, -hl + 32):
        drum(c, 12, y, 7, "drum_plastic", 18.0)
    drum(c, -6, -hl + 14, 7, "drum_yellow", 18.0)


# --- The packing line ----------------------------------------------------------------------------------------

def conveyor(seed):
    """6 x 2: rollers between two rails, and what comes along on them."""
    def draw(c, hw, hl):
        for x in (-hw + 8, 0, hw - 8):
            c.box(x - 2, -hl, x + 2, hl, "metal_dark", 3.0)
        c.box(-hw, -hl + 3, hw, hl - 3, "belt", 6.0)
        for x in np.arange(-hw + 1.5, hw, 4):
            c.box(x, -hl + 4, x + 1.2, hl - 4, "steel_dark" if seed != 1 else "belt", 6.8)
        for y in (-hl + 3, hl - 3):
            c.box(-hw, y - 1.4, hw, y + 1.4, ("beam_orange", "steel_blue", "steel")[seed % 3], 8.4)
        x = -hw + 11 + seed * 5
        k = 0
        while x < hw - 7:
            pick = _hash(k, seed, 590)
            if pick < 0.62:
                sub._carton(c, x - 6, -7, x + 6, 6, CARDS[int(pick * 9) % 3], 11.0 + k % 2, LIDS[k % 5], k % 2 == 0)
            elif pick < 0.8:
                rbox(c, x - 5, -4, x + 5, 4, 1.4, "powder", 9.4)
                c.box(x - 1, -4, x + 1, 4, "box_tape", 9.8)
            else:
                for dy in (-4, 4):
                    c.ellipse(x, dy, 3, 3, "steel", 10.0, False)
                    c.ellipse(x, dy, 1.8, 1.8, "warn_red", 10.3, False)
            x += 15 + pick * 12
            k += 1
    return draw


def packing_machine(c, hw, hl):
    """4 x 4, high: it winds foil round whatever is put in."""
    rbox(c, -hw, -hl, hw, hl, 2, "steel_dark", 10.0)
    for k in range(int(hw * 2 // 8)):
        c.box(-hw + k * 8, hl - 3, -hw + 4 + k * 8, hl, "hazard" if k % 2 else "black", 10.6)
    c.ellipse(-4, -4, 20, 20, "metal_dark", 11.0, False)
    c.ellipse(-4, -4, 18, 18, "steel", 11.4, False)
    cards(c, -15, -15, 7, 7, 2, 2, 14.0, 5)
    c.box(18, -18, 25, 12, "beam_orange", 16.0)
    c.ellipse(21, -3, 5.6, 5.6, "wrap_clear", 18.0)
    c.ellipse(21, -3, 1.8, 1.8, "black", 19.0, False)
    rbox(c, 13, 17, 27, 27, 1, "office_grey", 14.0)
    for i, m in enumerate(("glow_green", "warn_red", "drum_yellow")):
        c.ellipse(16.4 + i * 4, 22, 1.3, 1.3, m, 15.0, False)


def packing_table(c, hw, hl):
    """4 x 2: half packed boxes, tape, a pair of scales."""
    rbox(c, -hw, -hl, hw, hl, 1, "desk_pale", 6.4)
    c.box(-hw, -hl, hw, -hl + 2, "steel_dark", 7.2)
    sub._carton(c, -hw + 4, -9, -hw + 18, 5, "box_card", 9.0, "open")
    sub._carton(c, 14, -9, 27, 2, "box_dull", 9.0, "label")
    c.ellipse(-6, 4, 3, 3, "box_tape", 8.4)
    c.ellipse(-6, 4, 1.4, 1.4, "black", 8.8, False)
    rbox(c, 0, -8, 10, 2, 1, "steel", 8.0)
    c.box(1.6, 3, 8.4, 5.4, "black", 8.4)
    c.box(2.6, 3.8, 6, 4.6, "glow_green", 8.8)
    c.box(16, 6, 24, 11, "linen", 7.0)
    c.capsule([(-14, 9), (-7, 10.5)], 0.8, "steel", 8.0)


# --- Meat ------------------------------------------------------------------------------------------------------

def _joint(c, x, y, r, seed, top=9.0):
    """A lump of meat with a rim of fat and a bone in it."""
    c.ellipse(x, y, r, r * 0.8, "meat_fat", top - 0.8)
    c.ellipse(x + 0.5, y + 0.4, r - 1.3, r * 0.8 - 1.2, "meat" if seed % 3 else "meat_dark", top)
    c.ellipse(x + r * 0.2, y - 0.4, 1.4, 1.2, "bone", top + 0.6, False)
    c.capsule([(x - r * 0.5, y + 0.6), (x - r * 0.1, y - r * 0.4)], 0.5, "meat_fat", top + 0.6)


def carcass(c, x, y, half, top, side=1):
    """Half a pig on a hook, from above: its back to one side."""
    c.capsule([(x, y - half), (x + side, y), (x, y + half)], 5.4, "meat_fat", top)
    c.capsule([(x + 2 * side, y - half + 2), (x + 3 * side, y + half - 2)], 3.2, "meat", top + 1.6)
    for k in range(4):
        c.capsule([(x + 0.4 * side, y - half + 4 + k * half * 0.45), (x + 4.8 * side, y - half + 5.4 + k * half * 0.45)], 0.5, "bone", top + 3.0)
    c.ellipse(x, y, 1.4, 1.4, "steel", top + 5.0, False)


def meat_rail(seed):
    """6 x 2, high: carcasses on hooks along a rail."""
    def draw(c, hw, hl):
        for k in range(5):
            if (k + seed) % 6 != 5:
                carcass(c, -hw + 8 + k * 19.4 * (hw * 2 - 16) / 78, (_hash(k, seed, 600) - 0.5) * 3, 8.5, 11.0, 1 if (k + seed) % 2 else -1)
        c.box(-hw, -1.4, hw, 1.4, "steel", 17.0)
        for x in (-hw + 2, hw - 2):
            c.box(x - 2, -3, x + 2, 3, "steel_dark", 18.0)
    return draw


def meat_table(seed):
    """4 x 2: a steel table with a gutter, knives, and work half done."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 1.5, "steel", 6.4)
        c.box(-hw + 3, -hl + 3, hw - 3, hl - 3, "steel_dark", 6.6)
        c.box(-hw + 4.4, -hl + 4.4, hw - 4.4, hl - 4.4, "steel", 6.8)
        rbox(c, -hw + 7, -9, -3 + seed * 6, 8, 1, "linen", 7.6)
        if seed == 0:
            carcass(c, 16, 0, 8, 9.0)
            _joint(c, -14, -2, 6.5, 1)
            c.box(-9, 3, -2, 6, "steel", 9.4)                                                              # a cleaver
            c.box(-2, 3.6, 4, 5.2, "walnut", 9.6)
        elif seed == 1:
            for k in range(3):
                _joint(c, -18 + k * 12, -3 + (k % 2) * 5, 5.4, k)
            for k in range(3):
                c.capsule([(17 + k * 4, -7), (17 + k * 4, 2)], 0.8, "steel", 9.0)
                c.box(16 + k * 4, 2, 18 + k * 4, 7, "black", 9.4)
        else:
            for k in range(6):
                c.capsule([(-20 + k * 4, -6), (-19 + k * 4, 5)], 1.6, "meat", 9.4)
            rbox(c, 13, -8, 26, 7, 1.4, "drum_plastic", 8.6)
            for x, y in ((17, -4), (22, -2), (18, 3), (23, 4)):
                c.ellipse(x, y, 2.8, 2.4, "meat_dark", 10.6)
        c.ellipse(-hw + 9, hl - 5, 2.6, 1.6, "blood", 7.8, False)
        c.ellipse(hw - 12, hl - 6, 3.4, 1.8, "blood", 7.8, False)
    return draw


def meat_blocks(seed):
    """2 x 2 on a pallet: blocks of it, wrapped or not."""
    def draw(c, hw, hl):
        pallet(c, -hw, -hl, hw, hl)
        for j in range(2 + seed % 2):
            for i in range(2):
                h = (hl * 2 - 3) / (2 + seed % 2)
                x0, y0 = -hw + 1.4 + i * 14.4, -hl + 1.4 + j * h
                rbox(c, x0, y0, x0 + 13.6, y0 + h - 1, 2, "meat" if (i + j + seed) % 3 else "meat_dark", 8.0 + (i + j) % 2, True)
                for k in range(3):
                    c.capsule([(x0 + 2 + k * 4, y0 + 2), (x0 + 4 + k * 4, y0 + h - 4)], 0.6, "meat_fat", 10.0)
        if seed == 2:
            rbox(c, -hw + 1, -hl + 1, 2, hl - 1, 3, "wrap_clear", 9.6, True)
    return draw


def meat_tub(c, hw, hl):
    """2 x 2: a steel trolley full of what is left over."""
    rbox(c, -hw, -hl, hw, hl, 3, "steel", 7.4)
    rbox(c, -hw + 2.4, -hl + 2.4, hw - 2.4, hl - 2.4, 2, "blood", 7.0)
    for k in range(9):
        x, y = (_hash(k, 1, 610) - 0.5) * 18, (_hash(k, 2, 610) - 0.5) * 18
        c.ellipse(x, y, 3.4, 2.6, ("meat", "meat_fat", "meat_dark")[k % 3], 9.0)
    c.capsule([(-6, 4), (6, -5)], 1.0, "bone", 10.5)


def grinder(c, hw, hl):
    """2 x 3."""
    rbox(c, -hw + 1, -hl, hw - 1, hl - 10, 2, "steel", 10.0)
    c.ellipse(0, -hl + 13, 11.5, 11.5, "steel_dark", 12.0, False)
    c.ellipse(0, -hl + 13, 9.4, 9.4, "meat_dark", 11.4, False)
    c.capsule([(-6, -hl + 13), (6, -hl + 13)], 1.6, "steel", 13.0)
    c.capsule([(0, -hl + 7), (0, -hl + 19)], 1.6, "steel", 13.0)
    c.box(-5, 4, 5, hl - 12, "steel_dark", 11.0)
    rbox(c, -9, hl - 13, 9, hl, 2, "drum_plastic", 6.0)
    for k in range(7):
        c.capsule([(-6 + k * 2, hl - 11), (-5 + k * 2, hl - 3)], 1.0, "meat", 7.6)
    c.ellipse(hw - 5, -hl + 4, 1.6, 1.6, "warn_red", 13.0)


def band_saw(c, hw, hl):
    """2 x 2, high."""
    rbox(c, -hw, -hl + 2, hw, hl, 1.6, "steel", 7.0)
    rbox(c, -hw + 1, -hl, 3, -hl + 13, 3, "drum_white", 14.0, True)
    c.box(-0.6, -hl + 12, 0.6, hl - 3, "black", 7.8)
    _joint(c, 6, 4, 6, 1, 10.0)
    c.ellipse(-6, 6, 4, 2.6, "blood", 7.6, False)
    c.ellipse(-hw + 5, -hl + 4, 1.5, 1.5, "warn_red", 17.0)


def freezer(c, hw, hl):
    """3 x 2: a chest freezer, frost round its lid."""
    rbox(c, -hw, -hl, hw, hl, 2.4, "drum_white", 8.0)
    rbox(c, -hw + 2, -hl + 2, hw - 2, hl - 4, 1.4, "ice", 8.8)
    rbox(c, -hw + 4, -hl + 4, 0, hl - 6, 1, "glass", 9.2)
    rbox(c, 1, -hl + 4, hw - 4, hl - 6, 1, "drum_white", 9.6)
    for x, y in ((-15, -4), (-9, 2), (-5, -5)):
        c.ellipse(x, y, 2.8, 2.2, "meat_dark", 9.5, False)
    c.box(-5, hl - 3, 5, hl - 1.6, "steel_dark", 9.4)
    c.ellipse(hw - 5, hl - 2.4, 1.1, 1.1, "glow_blue", 9.8, False)


def cooler_unit(c, hw, hl):
    """4 x 1, high: fans that blow the cold."""
    rbox(c, -hw, -hl, hw, hl, 1, "steel", 13.0)
    for x in (-20, 0, 20):
        c.ellipse(x, 0.6, 5.8, 5.8, "black", 13.6, False)
        for k in range(3):
            a = k * math.tau / 3 + x
            c.capsule([(x, 0.6), (x + math.cos(a) * 4.6, 0.6 + math.sin(a) * 4.6)], 1.2, "steel_dark", 15.0)
        c.ellipse(x, 0.6, 1.4, 1.4, "steel", 16.0, False)
    for x in (-10, 10):
        c.box(x - 2, hl - 2.4, x + 2, hl, "ice", 14.0)


def ice_blocks(c, hw, hl):
    pallet(c, -hw, -hl, hw, hl)
    for x, y, t in ((-hw + 2, -hl + 2, 9), (1, -hl + 3, 8), (-hw + 1, 1, 8), (0, 1, 10)):
        rbox(c, x, y, x + 13, y + 12.4, 2, "ice", t, True)
        c.capsule([(x + 3, y + 9), (x + 8, y + 4)], 0.7, "powder", t + 1)


# --- The laboratory nobody knows of --------------------------------------------------------------------------------

def _flask(c, x, y, r, fluid, top=10.0):
    c.ellipse(x, y, r, r, "flask", top, False)
    c.ellipse(x, y, r - 1.1, r - 1.1, fluid, top + 0.4)
    c.ellipse(x, y, 1.4, 1.4, "flask", top + 2.4, False)


def _tray(c, x0, y0, x1, y1, what, top=7.6):
    c.box(x0, y0, x1, y1, "steel", top)
    c.box(x0 + 1, y0 + 1, x1 - 1, y1 - 1, what, top + 0.4)


def lab_table(seed):
    """4 x 2: glass, burners, powder: whoever works here is no chemist."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 1, ("steel", "desk_pale", "steel", "pallet_wood")[seed % 4], 6.4)
        c.box(-hw + 1, -hl, hw - 1, -hl + 2, "steel_dark", 7.0)
        if seed == 0:                                                                                       # something is distilled
            _flask(c, -18, -2, 7, "acid")
            _flask(c, 4, -3, 5, "amber")
            _flask(c, 20, 3, 6, "flask")
            c.capsule([(-18, -2), (-8, -9), (4, -3)], 0.9, "flask", 14.0)
            c.capsule([(4, -3), (12, 6), (20, 3)], 0.9, "flask", 14.0)
            c.box(-14, 6, -6, 11, "linen", 7.2)
            for k in range(4):
                c.ellipse(-2 + k * 3.4, 9, 1.2, 1.2, ("acid", "pink_fluid", "amber", "glow_blue")[k], 9.0)
        elif seed == 1:                                                                                     # it is cut and weighed
            _tray(c, -hw + 4, -9, -9, 5, "powder")
            c.capsule([(-hw + 8, -4), (-14, 0)], 1.0, "steel", 9.6)
            rbox(c, -4, -8, 7, 3, 1, "black", 8.0)
            c.box(-2.6, -6.6, 5.6, -1, "steel", 8.6)
            c.ellipse(1.4, -4, 2.4, 1.8, "powder", 9.6)
            c.box(-2, 0.4, 3, 1.8, "warn_red", 8.8)
            for j in range(3):
                for i in range(3):
                    rbox(c, 11 + i * 5.6, -9 + j * 5.4, 15.4 + i * 5.6, -5 + j * 5.4, 0.8, "powder", 8.0 + (i * j) % 2)
            c.box(-6, 7, 6, 11, "glow_blue", 7.4)                                                             # rubber gloves
        elif seed == 2:
            for x, m in ((-20, "acid"), (-8, "pink_fluid"), (4, "acid")):
                c.ellipse(x, -3, 5, 5, "steel_dark", 8.0, False)                                              # on their burners
                _flask(c, x, -3, 4.4, m, 9.0)
                c.ellipse(x, 4.6, 1.4, 1.4, "embers", 8.6)
            rbox(c, 12, -9, 26, 5, 1, "steel_dark", 9.0)
            c.ellipse(19, -2, 5.4, 5.4, "steel", 10.0, False)
            c.ellipse(19, -2, 1.6, 1.6, "black", 10.6, False)
            c.capsule([(-20, 9), (8, 10)], 0.8, "beam_orange", 7.6)
        else:                                                                                               # a bench of plants, dried
            for k in range(5):
                x = -22 + k * 11
                _tray(c, x - 4.4, -9, x + 4.4, 4, "leaf_dark" if k % 2 else "banknote")
                for j in range(5):
                    c.ellipse(x + (_hash(k, j, 620) - 0.5) * 6, -7 + j * 2.4, 1.7, 1.4, "leaf_light" if j % 2 else "leaf", 9.4)
            c.capsule([(-14, 9), (-4, 9)], 0.7, "steel", 8.0)
            c.ellipse(8, 9, 2, 2, "banknote", 8.0)
    return draw


def still(fluid):
    """3 x 3, high: a kettle on legs, coils and gauges."""
    def draw(c, hw, hl):
        for x in (-hw + 4, hw - 4):
            for y in (-hl + 4, hl - 4):
                c.ellipse(x, y, 2.6, 2.6, "metal_dark", 4.0, False)
        c.ellipse(0, 0, hw - 1, hl - 1, "copper" if fluid == "copper" else "steel", 14.0)
        c.ellipse(0, 0, 8, 8, "steel_dark", 14.6, False)
        c.ellipse(0, 0, 6, 6, "glass", 15.2, False)
        for k in range(8):
            a = k * math.tau / 8
            c.ellipse(math.cos(a) * 11.6, math.sin(a) * 11.6, 1.2, 1.2, "black", 15.0, False)
        c.capsule([(0, -4), (12, -16), (hw - 2, -6), (hw - 2, 8)], 1.6, "copper", 18.0)
        c.ellipse(-14, 11, 3.4, 3.4, "linen", 15.0, False)
        c.capsule([(-14, 11), (-12.4, 9)], 0.5, "warn_red", 16.0)
    return draw


def reactor(c, hw, hl):
    """4 x 3, high: two tanks and the pipes between them, one of them glowing."""
    c.box(-hw, -hl, hw, hl, "metal_dark", 4.0)
    for k in range(int(hw * 2 // 6)):
        c.box(-hw + k * 6, hl - 2.6, -hw + 3 + k * 6, hl, "hazard" if k % 2 else "black", 4.6)
    for x, m in ((-15, "acid"), (15, "drum_plastic")):
        c.ellipse(x, -1, 14.5, 14.5, "steel", 13.0, False)
        c.ellipse(x, -1, 12, 12, "steel_dark", 12.0, False)
        c.ellipse(x, -1, 10.6, 10.6, m, 12.4)
    c.capsule([(-15, -14), (0, -19), (15, -14)], 2.0, "steel", 17.0)
    c.capsule([(-6, 12), (6, 12)], 2.4, "copper", 16.0)
    c.ellipse(0, 12, 3.2, 3.2, "warn_red", 17.0, False)
    c.ellipse(0, 12, 1.6, 1.6, "black", 17.6, False)


def gas_bottles(seed):
    """2 x 1."""
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, -hl + 2.6, "steel_dark", 8.0)
        for k in range(3):
            x = -9.6 + k * 9.6
            c.ellipse(x, 1, 4.6, 4.6, ("warn_red", "drum_plastic", "boiler_green", "drum_yellow")[(k + seed) % 4], 12.0)
            c.ellipse(x, 1, 1.6, 1.6, "brass", 14.0, False)
        c.capsule([(-hw + 1, 3.4), (hw - 1, 3.4)], 0.6, "steel", 13.6)
    return draw


def packets(seed):
    """2 x 2: bricks of it, ready to go."""
    def draw(c, hw, hl):
        if seed == 1:                                                                                          # in bags
            for x, y, m in ((-7, -6, "black"), (7, -7, "olive"), (-6, 7, "olive"), (7, 6, "black")):
                rbox(c, x - 7, y - 6.4, x + 7, y + 6.4, 4, m, 7.0, True)
                c.capsule([(x - 4, y), (x + 4, y)], 0.9, "steel_dark", 9.0)
            rbox(c, -11, 3, -2, 9, 1, "powder", 9.0)
            return
        pallet(c, -hw, -hl, hw, hl)
        for j in range(4):
            for i in range(3):
                x, y = -hw + 2 + i * 9.2, -hl + 2 + j * 6.8
                m = "powder" if seed == 0 else "banknote"
                rbox(c, x, y, x + 8.4, y + 6, 1, m, 6.4 + int(_hash(i, j, 630 + seed) * 3))
                c.box(x + 3.6, y, x + 4.8, y + 6, "box_tape" if seed == 0 else "linen", 9.4)
    return draw


def drying_rack(c, hw, hl):
    """4 x 1, high: leaves hung up to dry."""
    for x in (-hw + 1.4, hw - 1.4):
        c.box(x - 1.4, -hl, x + 1.4, hl, "wood_dark", 10.0)
    for k in range(8):
        x = -hw + 6 + k * 7.2
        for j in range(4):
            c.ellipse(x + (_hash(k, j, 640) - 0.5) * 3, -5 + j * 3.2, 2.6, 2.0, ("leaf", "leaf_dark", "banknote")[(k + j) % 3], 9.0)
    c.box(-hw, -0.8, hw, 0.8, "wood", 12.0)


def heat_lamp_bed(c, hw, hl):
    """4 x 3: plants in pots under a lamp."""
    rbox(c, -hw, -hl, hw, hl, 2, "drum_white", 5.0)
    c.box(-hw + 2, -hl + 2, hw - 2, hl - 2, "earth", 5.2)
    for j in range(3):
        for i in range(5):
            x, y = -24 + i * 12, -14 + j * 14
            for k in range(6):
                a = k * math.tau / 6 + i
                c.capsule([(x, y), (x + math.cos(a) * 5, y + math.sin(a) * 5)], 1.4, "leaf_light" if (i + j + k) % 3 else "leaf", 8.0 + k % 2)
    for y in (-7, 7):
        c.box(-hw + 4, y - 2.6, hw - 4, y + 2.6, "steel_dark", 14.0)
        c.box(-hw + 6, y - 1, hw - 6, y + 1, "pink_fluid", 14.6)


# --- Machines ------------------------------------------------------------------------------------------------------

def boiler_big(c, hw, hl):
    """4 x 5, high."""
    c.box(-hw + 2, -hl, hw - 2, hl, "metal_dark", 4.0)
    rbox(c, -hw, -hl + 3, hw, hl - 5, 12, "boiler_green", 14.0, True)
    for y in (-22, -4, 14):
        c.box(-hw + 1, y - 1.2, hw - 1, y + 1.2, "steel_dark", 14.6)
    c.ellipse(0, -13, 6, 6, "steel", 17.0, False)
    c.ellipse(0, -13, 4, 4, "black", 17.4, False)
    c.capsule([(14, -26), (14, 4), (-10, 6)], 2.4, "copper", 18.0)
    c.ellipse(14, -10, 4.2, 4.2, "warn_red", 19.5, False)
    c.ellipse(14, -10, 2.4, 2.4, "black", 20.0, False)
    for x in (-15, -7):
        c.ellipse(x, 24, 3.2, 3.2, "linen", 16.0, False)
        c.capsule([(x, 24), (x + 1.6, 22)], 0.5, "warn_red", 17.0)
    rbox(c, 2, hl - 9, 16, hl, 1, "black", 15.0)
    c.box(4, hl - 6, 14, hl - 3, "embers", 16.0)


def compressor(c, hw, hl):
    """3 x 2."""
    rbox(c, -hw, -hl + 8, hw, hl, 6, "drum_plastic", 7.0, True)
    rbox(c, -14, -hl, 2, 2, 2, "steel_dark", 10.0)
    for k in range(5):
        c.box(-13, -hl + 1.4 + k * 2.8, 1, -hl + 2.6 + k * 2.8, "steel", 10.8)
    c.ellipse(11, -5, 7, 7, "black", 10.0, False)
    c.ellipse(11, -5, 5, 5, "steel_dark", 10.6, False)
    c.ellipse(11, -5, 1.8, 1.8, "steel", 11.4, False)
    c.ellipse(-hw + 6, hl - 6, 2.4, 2.4, "linen", 9.4, False)


def transformer(c, hw, hl):
    """3 x 3, high: one does not touch it."""
    rbox(c, -hw, -hl, hw, hl, 1.4, "office_grey", 11.0)
    for k in range(6):
        c.box(-hw + 1, -hl + 4 + k * 5, -hw + 9, -hl + 6 + k * 5, "black", 11.6)
        c.box(hw - 9, -hl + 4 + k * 5, hw - 1, -hl + 6 + k * 5, "black", 11.6)
    for y in (-12, 0, 12):
        c.ellipse(0, y, 5.4, 5.4, "copper", 14.0)
        c.ellipse(0, y, 3.4, 3.4, "porcelain", 16.0)
        c.ellipse(0, y, 1.4, 1.4, "steel", 18.0, False)
    c.triangle((-hw + 11, hl - 2), (-hw + 19, hl - 2), (-hw + 15, hl - 9), "hazard", 13.0)
    c.box(-hw + 14.4, hl - 6.4, -hw + 15.6, hl - 3, "black", 13.6)


def control_panel(c, hw, hl):
    """4 x 1, high: dials, switches and lamps."""
    c.box(-hw, -hl, hw, hl, "steel_dark", 11.0)
    c.box(-hw, hl - 6, hw, hl, "office_grey", 10.4)
    for k in range(5):
        c.ellipse(-hw + 7 + k * 12, -2, 2.8, 2.8, "linen", 12.0, False)
        c.capsule([(-hw + 7 + k * 12, -2), (-hw + 8.4 + k * 12, -3.6)], 0.5, "warn_red", 13.0)
    for k in range(13):
        c.ellipse(-hw + 4 + k * 4.6, hl - 3, 1.0, 1.0, ("glow_green", "warn_red", "drum_yellow", "black")[int(_hash(k, 3, 650) * 4)], 11.6, False)


def pump(c, hw, hl):
    """2 x 2."""
    c.box(-hw, -hl + 4, hw, hl - 2, "metal_dark", 4.0)
    rbox(c, -hw + 1, -4, 4, 9, 4, "beam_orange", 9.0, True)
    for k in range(4):
        c.box(-hw + 3 + k * 4, -4, -hw + 4.4 + k * 4, 9, "steel_dark", 9.8)
    c.ellipse(8, 2, 6, 6, "steel", 10.0)
    c.capsule([(8, 2), (8, -hl + 1)], 2.4, "copper", 9.0)
    c.capsule([(8, 2), (8, hl - 1)], 2.4, "copper", 9.0)
    c.ellipse(8, 2, 2, 2, "warn_red", 12.0, False)


def pipes(c, hw, hl):
    """6 x 1: along a wall, valves on them."""
    for k, y in enumerate((-4.4, 0, 4.4)):
        c.capsule([(-hw + 2, y), (hw - 2, y)], 1.9, ("steel", "copper", "boiler_green")[k], 7.0)
    for x in (-hw + 5, -10, 14, hw - 5):
        c.box(x - 1.4, -hl, x + 1.4, hl, "steel_dark", 8.4)
    for x, y in ((-24, 0), (2, -4.4), (28, 4.4)):
        c.ellipse(x, y, 3.0, 3.0, "warn_red", 10.6, False)
        c.ellipse(x, y, 1.7, 1.7, "black", 10.9, False)
        c.box(x - 0.5, y - 2.8, x + 0.5, y + 2.8, "warn_red", 11.2)


def fuse_box(c, hw, hl):
    """2 x 1, high; its door open, a wire hanging out."""
    c.box(-hw, -hl, hw - 6, hl - 3, "office_grey", 11.0)
    c.box(-hw + 2, -hl + 2, hw - 8, hl - 5, "black", 11.4)
    for k in range(5):
        c.box(-hw + 3.4 + k * 3.6, -2.6, -hw + 5.4 + k * 3.6, 1, "drum_yellow" if k % 2 else "linen", 12.0)
    c.box(hw - 6, -hl, hw - 4, hl, "office_grey", 11.6)
    c.capsule([(0, 2), (3, 5), (8, 5)], 0.7, "copper", 12.6)


def server_rack(c, hw, hl):
    """2 x 2, high."""
    rbox(c, -hw, -hl, hw, hl, 1, "black", 12.0)
    for k in range(6):
        c.box(-hw + 2, -hl + 2.6 + k * 4.6, hw - 2, -hl + 5.6 + k * 4.6, "steel_dark", 12.8)
        for i in range(4):
            c.ellipse(-8 + i * 3, -hl + 4.2 + k * 4.6, 0.7, 0.7, ("glow_green", "glow_blue", "warn_red", "black")[int(_hash(i, k, 660) * 4)], 13.4, False)


# --- Offices, the gatehouse ------------------------------------------------------------------------------------------

def _screen(c, x, y, wide, lit="glow_blue", flat=True):
    """A screen from above, facing south."""
    if flat:
        c.box(x - wide, y - 1.2, x + wide, y + 1.2, "black", 11.0)
        c.box(x - wide + 0.8, y + 1.2, x + wide - 0.8, y + 2.2, lit, 10.6)
        c.box(x - 2, y - 3.4, x + 2, y - 1, "steel_dark", 8.6)
    else:
        rbox(c, x - wide, y - 6, x + wide, y + 2, 1.6, "crt", 11.0)
        c.box(x - wide + 1, y + 2, x + wide - 1, y + 3.4, lit, 10.8)


def desk_screens(c, hw, hl):
    """4 x 2: where one watches the cameras."""
    rbox(c, -hw, -hl, hw, hl, 1, "office_grey", 6.4)
    for x, m in ((-21, "glow_blue"), (-7, "glow_green"), (7, "glow_blue"), (21, "glow_blue")):
        _screen(c, x, -8, 6, m)
    c.box(-10, 0, 8, 5, "black", 7.4)
    for k in range(4):
        c.box(-9 + k * 4, 1, -6.4 + k * 4, 4, "steel_dark", 7.8)
    c.ellipse(15, 3, 2.6, 2.6, "porcelain", 8.0)
    c.ellipse(15, 3, 1.5, 1.5, "walnut", 8.4, False)
    c.box(-hw + 4, 0, -hw + 13, 8, "linen", 7.0)
    c.ellipse(20, 8, 3, 2.4, "black", 8.0)


def office_desk(seed):
    """3 x 2."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 1, ("desk_pale", "walnut", "office_grey")[seed % 3], 6.4)
        _screen(c, -6 + seed * 6, -6, 6.5, ("glow_blue", "black", "glow_green")[seed % 3], seed != 1)
        c.box(-12 + seed * 6, 1, 0 + seed * 6, 5, "black", 7.2)
        for k in range(3):
            c.box(hw - 13 + k, -hl + 4 + k * 2, hw - 5 + k, hl - 12 + k * 2, "linen", 7.0 + k * 0.5)
        c.ellipse(-hw + 5, 6, 2.2, 2.2, "porcelain", 8.0)
        c.capsule([(-hw + 5, -9), (-hw + 11, -4)], 1.0, "black", 10.0)
        c.ellipse(-hw + 12, -3, 3, 3, "boiler_green", 11.0)
    return draw


def office_chair(c, hw, hl):
    for k in range(5):
        a = k * math.tau / 5
        c.capsule([(0, 0), (math.cos(a) * 6, math.sin(a) * 6)], 1.0, "steel_dark", 2.6)
    rbox(c, -4.8, -4, 4.8, 5, 2, "black", 6.0, True)
    rbox(c, -4.8, -6.6, 4.8, -3.6, 1.4, "steel_dark", 8.6, True)


def filing(seed, count):
    """`count` x 1, high: drawers, some of them open."""
    def draw(c, hw, hl):
        wide = hw * 2 / count
        for k in range(count):
            x0 = -hw + k * wide
            rbox(c, x0 + 0.4, -hl, x0 + wide - 0.4, hl - 3, 0.8, ("office_grey", "boiler_green", "office_grey")[(k + seed) % 3], 12.0)
            if _hash(k, seed, 670) < 0.4:                                                                  # pulled out: papers in it
                c.box(x0 + 1.6, hl - 5, x0 + wide - 1.6, hl, "steel_dark", 11.0)
                for i in range(4):
                    c.box(x0 + 3 + i * 2.6, hl - 4.4, x0 + 4 + i * 2.6, hl - 1, "linen", 11.6)
            else:
                c.box(x0 + 1.4, hl - 3, x0 + wide - 1.4, hl - 2, "steel_dark", 11.0)
            c.box(x0 + wide / 2 - 2, hl - 3.6, x0 + wide / 2 + 2, hl - 2.4, "chrome", 12.6)
        if seed == 1:
            c.box(-6, -4, 5, 2, "linen", 13.0)
    return draw


def archive_boxes(c, hw, hl):
    """2 x 2: papers nobody was to find."""
    for x, y, t in ((-hw, -hl, 7), (0.6, -hl + 1, 8), (-hw + 1, 0.8, 7), (0.4, 1, 6)):
        rbox(c, x, y, x + 14, y + 13, 0.8, "desk_pale" if t % 2 else "box_dull", t)
        c.box(x + 1.6, y + 1.6, x + 12.4, y + 11.4, "void", t + 0.2)
        for k in range(5):
            c.box(x + 2.4 + k * 2, y + 2.4, x + 3.6 + k * 2, y + 10.6, ("linen", "book_gold", "linen", "book_red")[k % 4], t + 0.6)


def counter(c, hw, hl):
    """5 x 2: where the porter sits: a bell, a book, keys on hooks."""
    rbox(c, -hw, -hl, hw, hl, 1.4, "walnut", 8.0)
    c.box(-hw + 2, -hl + 2, hw - 2, 3, "desk_pale", 6.8)
    c.box(-hw, 4, hw, hl, "oak", 9.0)
    _screen(c, 18, -5, 6)
    c.box(-14, -8, 0, 0, "linen", 8.0)
    c.box(-7.4, -8, -6.6, 0, "book_red", 8.4)
    for k in range(4):
        c.box(-13, -7 + k * 1.8, -9, -6.4 + k * 1.8, "steel_dark", 8.3)
    c.ellipse(-24, 9, 2.4, 2.4, "brass", 11.0)
    rbox(c, 4, -8, 9, -1, 1, "black", 8.4)                                                                 # the telephone
    c.capsule([(-hw + 4, -10), (-hw + 12, -10)], 0.8, "brass", 9.0)


def clothes_lockers(paint, seed):
    """4 x 1, high: where the workers change."""
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, hl - 2, paint, 13.0)
        for k in range(5):
            x0 = -hw + k * hw * 2 / 5
            c.box(x0, -hl, x0 + 0.9, hl - 2, "black", 13.4)
            for i in range(3):
                c.box(x0 + 3, -hl + 3 + i * 2, x0 + 9.4, -hl + 3.8 + i * 2, "steel_dark", 13.6)
            c.box(x0 + 9, hl - 3.4, x0 + 10.4, hl - 1, "steel", 14.0)
            if _hash(k, seed, 680) < 0.22:                                                                  # one stands ajar
                c.capsule([(x0 + 1.6, hl - 2), (x0 + 5, hl)], 0.9, paint, 14.2)
                c.box(x0 + 2, hl - 4, x0 + 10, hl - 2, "void", 13.8)
    return draw


def bench(c, hw, hl):
    """4 x 1: a towel and boots under it."""
    for x in (-hw + 6, hw - 6):
        c.box(x - 1.4, -hl + 2, x + 1.4, hl - 2, "steel_dark", 4.0)
    for y in (-3.6, 0, 3.6):
        c.box(-hw, y - 1.5, hw, y + 1.5, "oak", 5.4)
    rbox(c, -18, -4.6, -8, 4.6, 1.2, "quilt_blue", 6.4)
    c.ellipse(16, 1, 3.4, 2.4, "black", 7.0)


# --- Electronics, tools -------------------------------------------------------------------------------------------------

def electronics(seed):
    """4 x 2: boards, an oscilloscope, a soldering iron."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 1, "office_grey" if seed else "desk_pale", 6.4)
        c.box(-hw + 2, -hl + 2, hw - 2, -hl + 5, "steel_dark", 9.0)
        for k in range(9):
            c.box(-hw + 4 + k * 6.6, -hl + 2.4, -hw + 7.4 + k * 6.6, -hl + 4.6, ("warn_red", "drum_plastic", "drum_yellow")[k % 3], 9.6)
        if seed == 0:
            for x in (-22, -9):
                c.box(x - 5, -6, x + 5, 4, "banknote", 7.4)
                for i in range(5):
                    c.box(x - 4 + i * 1.9, -5 + (i * 3) % 7, x - 2.8 + i * 1.9, -3 + (i * 3) % 7, ("black", "steel", "copper")[i % 3], 8.4)
            rbox(c, 4, -7, 19, 5, 1, "office_grey", 10.0)
            c.box(5.6, 2.6, 13, 5.6, "glow_green", 10.6)
            c.ellipse(16, 3.4, 1.4, 1.4, "black", 10.8, False)
            c.capsule([(22, 6), (27, -2)], 0.9, "drum_plastic", 8.4)
        else:
            _screen(c, -20, -2, 7.5, "glow_blue", False)
            rbox(c, -8, -7, 7, 7, 1, "crt", 8.0)                                                               # one with its lid off
            c.box(-6.6, -5.6, 5.6, 5.6, "banknote", 8.2)
            c.box(-5, -4, 0, 1, "steel", 9.4)
            c.ellipse(3, 2, 2, 2, "copper", 9.4)
            for k in range(4):
                c.box(12 + k * 4, -6, 14.6 + k * 4, 4, "black", 8.0 + k % 2)
                c.box(12.4 + k * 4, -5, 14.2 + k * 4, 1.6, "glow_blue" if k == 2 else "steel_dark", 9.6)
    return draw


def crt_pile(c, hw, hl):
    """2 x 2: old screens."""
    for x, y, t, m in ((-7.4, -7, 8, "black"), (7.4, -6.6, 9, "glow_blue"), (-7, 7, 8, "black"), (7.6, 7.4, 7, "black")):
        rbox(c, x - 7, y - 6.6, x + 7, y + 6, 1.6, "crt" if t != 8 else "black", t)
        c.box(x - 5, y + 4.4, x + 5, y + 6.6, "glass" if m == "black" else m, t + 0.4)
        c.box(x - 3, y - 5, x + 3, y - 1, "steel_dark", t + 0.5)


def cable_drum(c, hw, hl):
    """2 x 2."""
    c.ellipse(0, 0, hw, hl, "pallet_wood", 7.0, False)
    for k in range(4):
        c.capsule([(-hw + 3 + k * 7, -9 + (k % 2) * 2), (-hw + 3 + k * 7, 9)], 0.5, "pallet_dark", 7.8)
    c.ellipse(0, 0, 9.4, 9.4, "black", 9.0, False)
    for r in (8, 6.2):
        c.ellipse(0, 0, r, r, "beam_orange", 9.6 + (8 - r) * 0.2, False)
        c.ellipse(0, 0, r - 0.9, r - 0.9, "copper", 9.8 + (8 - r) * 0.2, False)
    c.ellipse(0, 0, 3, 3, "steel_dark", 11.0, False)


def engine_hoist(c, hw, hl):
    """2 x 3: an engine on a chain."""
    for side in (-1, 1):
        c.capsule([(side * 3, -hl + 3), (side * (hw - 3), hl - 2)], 1.7, "warn_red", 4.0)
    rbox(c, -10, -8, 10, 9, 2, "steel_dark", 8.0)
    for k in range(3):
        for side in (-1, 1):
            c.ellipse(side * 5, -4 + k * 5, 2.4, 2.2, "steel", 9.6)
    c.box(-2, -hl, 2, 2, "warn_red", 13.0)
    c.ellipse(0, 1, 1.6, 1.6, "black", 14.0, False)


def car_lift(paint):
    """4 x 7, high: a car up on two posts, with no plates on it."""
    def draw(c, hw, hl):
        c.box(-hw, -7, -hw + 5, 7, "beam_orange", 15.0)
        c.box(hw - 5, -7, hw, 7, "beam_orange", 15.0)
        for y in (-13, 13):
            c.capsule([(-hw + 3, y / 3), (-10, y)], 1.4, "steel_dark", 6.0)
            c.capsule([(hw - 3, y / 3), (10, y)], 1.4, "steel_dark", 6.0)
        sub.car("sedan", paint)(c, 22, hl)
        rbox(c, -14, hl - 24, 14, hl - 6, 3, "void", 12.0)                                                     # the bonnet is off
        rbox(c, -9, hl - 21, 9, hl - 9, 2, "steel_dark", 13.0)
        for x in (-5, 0, 5):
            c.ellipse(x, hl - 15, 1.6, 4, "steel", 14.0)
    return draw


def tool_wall(c, hw, hl):
    """4 x 1, high: a bench with a board of tools behind it."""
    c.box(-hw, -hl, hw, -hl + 4, "boiler_green", 13.0)
    for k in range(9):
        x = -hw + 5 + k * 6.6
        c.capsule([(x, -hl + 1), (x + (k % 3 - 1), -hl + 4.6)], 0.8, ("steel", "warn_red", "chrome")[k % 3], 14.6)
    c.box(-hw, -hl + 4, hw, hl, "pallet_wood", 7.0)
    rbox(c, -hw + 4, -1, -hw + 11, 5, 1, "steel_dark", 9.4)                                                     # a vice
    c.capsule([(-hw + 7, 5), (-hw + 13, 6)], 0.7, "steel", 10.0)
    c.ellipse(2, 1.6, 2.4, 2.4, "drum_yellow", 9.0)
    c.capsule([(10, 3), (18, 0)], 1.0, "steel", 8.6)


# --- The washroom ----------------------------------------------------------------------------------------------------------

def basins(c, hw, hl):
    """4 x 1: three in a row, taps and a long mirror."""
    c.box(-hw, -hl, hw, -hl + 2.4, "glass", 12.0)
    c.box(-hw, -hl + 2.4, hw, hl, "porcelain", 7.0)
    for x in (-20, 0, 20):
        c.ellipse(x, 1.4, 7, 4.6, "steel", 7.4, False)
        c.ellipse(x, 1.6, 5.8, 3.6, "water", 7.7, False)
        c.capsule([(x, -4.6), (x, -0.6)], 0.9, "chrome", 9.6)


def urinals(c, hw, hl):
    """3 x 1."""
    c.box(-hw, -hl, hw, -hl + 2, "steel", 9.0)
    for x in (-15, 0, 15):
        c.ellipse(x, -1, 5, 6, "porcelain", 9.0)
        c.ellipse(x, 0.4, 3.0, 4, "steel_dark", 9.6, False)
        c.ellipse(x, 0.8, 2.4, 3.2, "drum_yellow" if x == 0 else "porcelain", 9.8, False)


def shower(c, hw, hl):
    """1 x 1, on a wall: a rose on its pipe, soap."""
    c.box(-3, -hl, 3, -hl + 2.4, "steel", 9.0)
    c.capsule([(0, -hl + 1), (0, 0)], 0.9, "chrome", 10.0)
    c.ellipse(0, 1, 3.4, 3.4, "chrome", 12.0)
    for a in range(5):
        c.ellipse(math.cos(a * 1.26) * 1.8, 1 + math.sin(a * 1.26) * 1.8, 0.5, 0.5, "black", 13.4, False)


# --- What lies on the floor ---------------------------------------------------------------------------------------------------

def _paint(w, h, at):
    """A flat picture: at(x, y) -> (r, g, b, a) or None."""
    image = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        for x in range(w):
            colour = at(x, y)
            if colour:
                image[y, x] = [int(max(0, min(255, v))) for v in colour]
    return Image.fromarray(image)


def _blot(x, y, w, h, seed, much=0.42):
    """How far inside an uneven patch a pixel is: < 0 outside."""
    dx, dy = (x + 0.5 - w / 2) / (w / 2), (y + 0.5 - h / 2) / (h / 2)
    a = math.atan2(dy, dx)
    edge = 0.72 + much * 0.35 * (math.sin(a * 3 + seed) + 0.7 * math.sin(a * 5 + seed * 2.3) + 0.4 * math.sin(a * 9 + seed * 0.7))
    return edge - math.hypot(dx, dy)


def blood_stain(w, h, seed):
    def make():
        def at(x, y):
            d = _blot(x, y, w, h, seed, 0.5)
            if d < 0:
                return (92, 14, 18, 210) if _hash(x // 2, y // 2, 700 + seed) > 0.988 and d > -0.3 else None
            streak = _noise(x // 5, y, 701, 8) * 16
            return (76 + streak, 12, 16, 214) if d > 0.1 else (58 + streak, 12, 14, 190)
        return _paint(w, h, at)
    return make


def drag_marks():
    """Something heavy was pulled this way."""
    def at(x, y):
        middle = 16 + math.sin(y / 17) * 4
        off = abs(x - middle)
        if off < 9 and _noise(x, y // 5, 702, 16) > 0.3 + off * 0.04 + abs(y - 48) / 150:
            return (70 + _hash(x, 1, 703) * 22, 12, 16, 180)
        return None
    return _paint(32, 96, at)


def puddle(kind, w, h, seed):
    """Fluid on the floor, which shows through: several pools run into one another, a damp edge round
    them, drops beside, a dull sheen. "water" only darkens the floor, "chemical" is murky."""
    deep, rim, shine = {"water": ((20, 27, 34), (12, 16, 20), (150, 168, 180)), "chemical": ((46, 50, 36), (30, 32, 24), (128, 134, 108))}[kind]
    h01 = lambda n, m: _hash(n, m, 710 + seed)
    pools = [(w * (0.27 + 0.46 * h01(k, 1)), h * (0.32 + 0.36 * h01(k, 2)), min(w, h) * (0.11 + 0.1 * h01(k, 3)), 1.0 + 0.6 * h01(k, 4)) for k in range(5)]
    pools += [(w * (0.1 + 0.8 * h01(k, 5)), h * (0.12 + 0.76 * h01(k, 6)), 0.9 + 1.2 * h01(k, 7), 1.0) for k in range(6)]

    def wet(x, y):
        return sum((r / max(math.hypot((x - cx) / long, y - cy), 0.5)) ** 4 for cx, cy, r, long in pools)

    def make():
        def at(x, y):
            if min(x, y, w - 1 - x, h - 1 - y) < 1:
                return None
            v = wet(x + 0.5, y + 0.5) + (_noise(x, y, 711 + seed, 64) - 0.5) * 0.24
            if v < 0.62:
                return None
            if v < 1.0:                                                                                   # damp
                return (*rim, 46) if (x + y) % 2 or v > 0.82 else None
            if v < 1.16:
                return (*rim, 118)
            wave = math.sin(y * 0.62 + 1.7 * math.sin(x * 0.13 + seed)) + 0.55 * math.sin(x * 0.21 - y * 0.17 + seed * 2)
            if v > 1.7 and wave > 1.3:                                                                    # what it mirrors
                return (*shine, 70 if kind == "water" else 84)
            return (*deep, 100 if kind == "water" else 132) if v < 2.6 else (*deep, 124 if kind == "water" else 158)
        return _paint(w, h, at)
    return make


def dried(kind, w, h, seed):
    """What is left of a puddle that dried up: the edges it had while it shrank, one within the other,
    broken here and there, and the floor hardly another colour inside."""
    mark, stain = {"water": ((16, 18, 20), (20, 22, 24)), "chemical": ((36, 34, 22), (40, 38, 24))}[kind]
    h01 = lambda n, m: _hash(n, m, 730 + seed)
    pools = [(w * (0.3 + 0.4 * h01(k, 1)), h * (0.34 + 0.32 * h01(k, 2)), min(w, h) * (0.13 + 0.1 * h01(k, 3))) for k in range(5)]

    def make():
        def at(x, y):
            if min(x, y, w - 1 - x, h - 1 - y) < 1:
                return None
            d = max(1 - math.hypot(x - cx, y - cy) / (r * 1.7) for cx, cy, r in pools) + (_noise(x // 4, y // 4, 731 + seed, 64) - 0.5) * 0.12
            if d <= 0:
                return None
            gone = _noise(x // 2, y // 2, 732 + seed, 64) < 0.34
            if (d < 0.07 or 0.24 < d < 0.29 or 0.46 < d < 0.5) and not gone:
                return (*mark, 150 if d < 0.07 else 104)
            return (*stain, 62) if (x + y) % 2 or d > 0.3 else (*stain, 38)
        return _paint(w, h, at)
    return make


def grime(seed):
    """Old dirt trodden into the floor: soft, big, hardly darker than it."""
    def make():
        def at(x, y):
            spots = [(14 + 36 * _hash(k, 1, 717 + seed), 14 + 36 * _hash(k, 2, 717 + seed), 8 + 9 * _hash(k, 3, 717 + seed)) for k in range(5)]
            d = max(1 - math.hypot(x - cx, y - cy) / r for cx, cy, r in spots) * 0.7 + (_noise(x, y, 715 + seed, 64) - 0.5) * 0.3
            if d <= 0.08 or _hash(x, y, 716 + seed) > 0.4 + d:
                return None
            return (22, 20, 17, 40 + int(min(d, 0.6) * 60) // 12 * 12)
        return _paint(64, 64, at)
    return make


def oil_stain(seed):
    def make():
        def at(x, y):
            spots = [(12 + 16 * _hash(k, 1, 718 + seed), 12 + 16 * _hash(k, 2, 718 + seed), 5 + 7 * _hash(k, 3, 718 + seed)) for k in range(4)]
            d = max(1 - math.hypot(x - cx, y - cy) / r for cx, cy, r in spots) * 0.8 + (_noise(x, y, 719 + seed, 64) - 0.5) * 0.2
            return (24, 22, 26, 90 + min(d * 260, 110)) if d > 0 else None
        return _paint(40, 40, at)
    return make


def drain():
    """A round gully with a grid."""
    def at(x, y):
        r = math.hypot(x - 7.5, y - 7.5)
        if r > 7.4:
            return None
        if r > 6:
            return (70, 74, 80, 255)
        return (96, 100, 108, 255) if x % 3 == 1 else (14, 16, 18, 255)
    return _paint(16, 16, at)


def manhole():
    def at(x, y):
        r = math.hypot(x - 15.5, y - 15.5)
        if r > 14.6:
            return None
        if r > 12.8:
            return (46, 48, 52, 255)
        if r > 12:
            return (12, 12, 14, 255)
        return (92, 94, 98, 255) if (x // 3 + y // 3) % 2 else (68, 70, 74, 255)
    return _paint(32, 32, at)


def gully():
    """A long one, 4 cells of grating."""
    def at(x, y):
        if not 3 <= y <= 12:
            return None
        if y in (3, 12) or x in (0, 63) or x % 16 == 0:
            return (74, 78, 84, 255)
        return (104, 108, 116, 255) if x % 4 < 2 else (12, 14, 16, 255)
    return _paint(64, 16, at)


def threshold(cells):
    """Under a roller door, `cells` wide: a rail worn bright between two bands of yellow and black."""
    def at(x, y):
        if y in (6, 7, 8, 9):
            return (118, 122, 130, 255) if y == 7 else (58, 60, 66, 255)
        if y < 1 or y > 14:
            return None
        worn = _noise(x, y, 720, 32) < 0.24
        band = (x + y) // 5 % 2 == 0
        return None if worn else (188, 146, 34, 235) if band else (26, 25, 26, 235)
    return lambda: _paint(cells * 16, 16, at)


def ramp():
    """The way up to the street, 7 x 9 cells: it gets lighter toward the gate (to the north)."""
    def at(x, y):
        kerb = x < 5 or x >= 107
        light = 92 - y * 0.32
        if kerb:
            return (196, 156, 40, 255) if (y // 8) % 2 == 0 else (30, 29, 30, 255)
        if y % 9 == 0:
            return (light - 26, light - 26, light - 24, 255)
        v = light + (_noise(x, y, 730, 32) - 0.5) * 12
        for track in (34, 78):
            if abs(x - track) < 8:
                v -= 12 * (1 - abs(x - track) / 8)
        arrow = abs(x - 56) < 3 and 60 <= y < 104 or 40 <= y < 62 and abs(x - 56) < (y - 40) * 0.8
        if arrow and _noise(x, y, 731, 32) > 0.2:
            return (176, 172, 150, 255)
        return (v, v, v + 2, 255)
    return _paint(112, 144, at)


def tyre_marks():
    def at(x, y):
        for track in (8, 40):
            bend = track + math.sin(y / 38) * 5
            if abs(x - bend) < 4 and (x + y // 2) % 3 and _noise(x, y // 4, 740, 32) > 0.25:
                return (22, 22, 25, 120)
        return None
    return _paint(56, 112, at)


def papers():
    def at(x, y):
        for k in range(6):
            a = _hash(k, 1, 750) * 1.4
            cx, cy = 7 + _hash(k, 2, 750) * 34, 7 + _hash(k, 3, 750) * 20
            u = (x - cx) * math.cos(a) + (y - cy) * math.sin(a)
            v = -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
            if abs(u) < 3.6 and abs(v) < 5:
                return (150, 150, 146, 255) if int(v + 5) % 2 and abs(u) < 2.6 and abs(v) < 4 else (206, 204, 196, 255)
        return None
    return _paint(48, 32, at)


def cables(k):
    """Lying about, each picture otherwise: a bundle run straight, one coiled up, a single one with its
    plug, a tangle, one torn off, two side by side round a corner, thin wires."""
    dark, grey, rust, blue, red, dull = (24, 24, 28), (70, 72, 76), (118, 66, 34), (40, 58, 82), (98, 40, 34), (108, 96, 52)
    h = lambda n, m: _hash(n, m, 740 + k)
    ends, lines = [], [] # [colour, half width, points]
    if k == 0: # a bundle, tied together now and then
        lines = [[tone, 1.1, [(x, 14 + n * 2.6 + math.sin(x / 17 + n * 0.3) * 4 + (math.sin(x / 5 + n * 2) * 1.6 if x > 44 else 0)) for x in range(3, 62)]] for n, tone in enumerate((dark, rust, grey))]
        ends = [(x, 16.6 + math.sin(x / 17 + 0.3) * 4, dull) for x in (14, 32)]
    elif k == 1: # coiled up, an end sticking out
        lines = [[dark, 1.2, [(26 + math.cos(t / 9) * (11 - t * 0.024) * 1.15, 16 + math.sin(t / 9) * (11 - t * 0.024)) for t in range(0, 200)]],
                 [dark, 1.2, [(38.6 + t, 16 + math.sin(t / 5) * 3) for t in range(0, 22)]]]
    elif k == 2: # an extension lead with its sockets
        lines = [[dull, 1.2, [(4 + t, 16 + math.sin(t / 7) * 7 * math.exp(-t / 60)) for t in range(0, 46)]]]
        ends = [(50 + n * 3, 16 + math.sin(46 / 7) * 3.2, (60, 60, 64) if n % 2 else (150, 146, 136)) for n in range(4)]
    elif k == 3: # a tangle
        for n, tone in enumerate((dark, blue, dark, red)):
            lines.append([tone, 0.9, [(32 + math.sin(t / 13 + h(n, 1) * 6) * (17 + 10 * h(n, 2)), 16 + math.sin(t / 9 + h(n, 3) * 6) * (6 + 7 * h(n, 4))) for t in range(0, 70 + int(50 * h(n, 5)))]])
    elif k == 4: # torn off: the copper shows
        lines = [[dark, 1.6, [(2 + t, 20 - math.sin(t / 19) * 9) for t in range(0, 44)]]]
        end = lines[0][2][-1]
        lines += [[(150, 92, 52), 0.5, [(end[0] + t, end[1] + (n - 1) * t * 0.5) for t in range(0, 7)]] for n in range(3)]
    elif k == 5: # two round a corner
        lines = [[tone, 1.2, [(4 + t, 6 + n * 4) for t in range(0, 34 - n * 4)] + [(38 - n * 4 + math.sin(t / 8) * 5, 6 + n * 4 + math.sin(t / 8 - 1.57) * 5 + 5) for t in range(0, 13)] + [(43 - n * 4, 10 + n * 4 + t) for t in range(0, 20 - n * 4)]] for n, tone in enumerate((dark, grey))]
    else: # thin wires, going apart
        lines = [[tone, 0.6, [(4 + t, 16 + math.sin(t / (9 + 5 * h(n, 1)) + h(n, 2) * 2) * (n - 1.5) * t * 0.12) for t in range(0, 34 + int(24 * h(n, 3)))]] for n, tone in enumerate((red, dark, blue, dull))]

    def make():
        def at(x, y):
            for ex, ey, tone in ends:
                if abs(x - ex) < 1.6 and abs(y - ey) < 3.6:
                    return (*tone, 255)
            best = None
            for tone, half, points in reversed(lines):
                far = min((x - px) ** 2 + (y - py) ** 2 for px, py in points) ** 0.5
                if far <= half:
                    light = 1.35 if min((x - px) ** 2 + (y + 0.9 - py) ** 2 for px, py in points) ** 0.5 > far and half > 1 else 0.95
                    return (*(min(255, int(c * light)) for c in tone), 255)
                if far <= half + 1 and best is None:
                    best = (8, 8, 10, 90)                                                                 # its shadow
            return best
        return _paint(64, 32, at)
    return make


def hole_rim(wide, high):
    """The edge of an opening in the floor (`wide` x `high` cells): a striped border round nothing."""
    def make():
        w, h = (wide + 2) * 16, (high + 2) * 16
        def at(x, y):
            out = min(x, y, w - 1 - x, h - 1 - y)
            if out < 8 or out >= 16:
                return None
            if out >= 14:
                return (18, 18, 20, 255)
            return (198, 154, 36, 255) if (x + y) // 7 % 2 == 0 else (28, 27, 28, 255)
        return _paint(w, h, at)
    return make


def parking_box():
    """5 x 12 cells: a bay for a lorry."""
    def at(x, y):
        edge = min(x, 95 - x) < 3 or y < 3
        hatch = y > 178 and (x + y) // 6 % 2 == 0
        if (edge or hatch) and _noise(x, y, 760, 32) > 0.22:
            return (188, 184, 164, 200)
        return None
    return _paint(96, 192, at)


# --- Floors and walls -------------------------------------------------------------------------------------------------------------

def epoxy(base, seed, tint):
    """A painted floor, worn to the concrete where one drives."""
    def at(x, y):
        worn = _noise(x // 5, y // 5, seed, 12) > 0.8 and _noise(x, y, seed + 1, 64) > 0.4
        v = base + ins._grain(x, y, seed + 2, 7) + (3 if y % 32 == 0 else 0)
        if worn:
            return (v - 6, v - 6, v - 4)
        return (v + tint[0], v + tint[1], v + tint[2])
    return at


def meat_tiles(x, y):
    joint = x % 12 == 0 or y % 12 == 0
    if x >= 60 or y >= 60:
        joint = joint or x == 60 or y == 60
    dirty = _noise(x // 4, y // 4, 770, 16) > 0.84
    v = 92 if joint else 138 + ins._grain(x // 12, y // 12, 771, 14) + ins._grain(x, y, 772, 5)
    return (v - 8, v - 26, v - 28) if dirty else (v - 4, v - 2, v - 4)


def cold_floor(x, y):
    """Steel sheets, frost creeping over them."""
    joint = x % 32 == 0 or y % 32 == 0
    frost = _noise(x // 3, y // 3, 775, 21)
    v = 66 if joint else 92 + ins._grain(x, y, 776, 6) + (26 if frost > 0.78 else 10 if frost > 0.6 else 0)
    return (v - 14, v, v + 10)


def tread_plate(x, y):
    """The machine room's: raised diamonds."""
    a, b = (x // 8 + y // 8) % 2, (x % 8, y % 8)
    bump = abs((b[0] - b[1]) if a else (b[0] + b[1] - 7)) < 1.4 and 1 <= b[0] <= 6
    v = (84 if bump else 54) + ins._grain(x, y, 780, 7)
    return (v, v, v + 5)


FLOORS = {"epoxy_grey": epoxy(76, 790, (-2, 1, 4)), "epoxy_green": epoxy(70, 793, (-14, 8, -6)), "epoxy_red": epoxy(66, 796, (18, -10, -10)),
          "meat_tiles": meat_tiles, "cold_floor": cold_floor, "tread_plate": tread_plate}


def _wall(name):
    """A wall 16 pixels thick from above, its pattern along x: see make_sprites.py, fills."""
    def at(x, y):
        rim = y in (0, 15)
        if name == "wall_tiles":
            joint = x % 8 == 0 or y == 8
            return ("office_grey", 1) if joint else ("porcelain", 3 if rim else 5)
        if name == "wall_panel":                                                                        # the cold store: insulated
            joint = x % 32 in (0, 1)
            return ("steel_dark", 1) if joint else ("ice" if y in (3, 12) else "drum_white", 3 if rim else 5)
        if name == "wall_rusty":
            wave = x % 6
            return ("rust" if _noise(x, y // 4, 800, 32) > 0.55 else "steel_dark", 2 + (wave in (1, 2, 3)) * 2)
        if name == "wall_green":
            joint = y == 8 or (x + (8 if y > 8 else 0)) % 16 == 0
            return ("metal_dark", 1) if joint else ("locker_green", 3 if rim else 5)
        joint = y == 8 or (x + (8 if y > 8 else 0)) % 16 == 0                                             # wall_red
        return ("mortar", 1) if joint else ("oxblood", 3 if rim else 5)
    return at


WALLS = ("wall_tiles", "wall_panel", "wall_rusty", "wall_green", "wall_red")


# name: (cells across and deep, how it is drawn, "" / "tall": no looking over it / "shaped")
THINGS = {
    "pallet_heap": ((2, 2), pallet_leaning, "shaped"), "load_bricks": ((2, 2), load_bricks, ""),
    "gun_crate": ((3, 2), gun_crate(False), ""), "gun_crate_open": ((3, 2), gun_crate(True), ""), "money_table": ((3, 2), money_table, ""), "safe": ((2, 2), safe, ""),
    "pallet_jack": ((2, 3), pallet_jack, "shaped"), "hand_truck": ((1, 1), hand_truck, "shaped"),
    "lorry_white": ((5, 12), lorry("cab_white", "cargo_grey"), "tall"), "lorry_red": ((5, 12), lorry("lift_red", "cab_white"), "tall"),
    "lorry_green": ((5, 12), lorry("car_teal", "cargo_green"), "tall"), "lorry_open": ((5, 12), lorry_open, "tall"),
    "packing_machine": ((4, 4), packing_machine, "tall"), "packing_table": ((4, 2), packing_table, ""),
    "meat_tub": ((2, 2), meat_tub, ""), "grinder": ((2, 3), grinder, ""), "band_saw": ((2, 2), band_saw, ""), "freezer": ((3, 2), freezer, ""),
    "cooler_unit": ((4, 1), cooler_unit, "tall"), "ice_blocks": ((2, 2), ice_blocks, ""),
    "still_steel": ((3, 3), still("steel"), "tall"), "still_copper": ((3, 3), still("copper"), "tall"), "reactor": ((4, 3), reactor, "tall"),
    "drying_rack": ((4, 1), drying_rack, "tall"), "plant_bed": ((4, 3), heat_lamp_bed, ""),
    "boiler_big": ((4, 5), boiler_big, "tall"), "compressor": ((3, 2), compressor, ""), "transformer": ((3, 3), transformer, "tall"),
    "control_panel": ((4, 1), control_panel, ""), "pump": ((2, 2), pump, ""), "pipes": ((6, 1), pipes, ""), "fuse_box": ((2, 1), fuse_box, "tall"),
    "server_rack": ((2, 2), server_rack, "tall"), "desk_screens": ((4, 2), desk_screens, ""), "office_chair": ((1, 1), office_chair, ""),
    "archive_boxes": ((2, 2), archive_boxes, "box"), "counter": ((5, 2), counter, ""), "locker_bench": ((4, 1), bench, ""),
    "crt_pile": ((2, 2), crt_pile, ""), "cable_drum": ((2, 2), cable_drum, "shaped"), "engine_hoist": ((2, 3), engine_hoist, ""),
    "car_lift_blue": ((4, 7), car_lift("car_blue"), "tall"), "car_lift_black": ((4, 7), car_lift("car_black"), "tall"), "tool_wall": ((4, 1), tool_wall, ""),
    "basins": ((4, 1), basins, ""), "urinals": ((3, 1), urinals, ""), "shower": ((1, 1), shower, ""),
    "ibc_white": ((2, 2), ibc_tank("drum_white"), ""), "ibc_green": ((2, 2), ibc_tank("acid"), ""),
    "drum_tipped_blue": ((2, 1), drum_tipped("drum_plastic", "murk"), ""), "drum_tipped_yellow": ((2, 1), drum_tipped("drum_yellow", "murk"), ""),
    "drum_tipped_rust": ((2, 1), drum_tipped("drum_rust", "murk"), ""),
    "forklift_yellow": ((2, 4), forklift("drum_yellow"), ""), "forklift_orange": ((2, 4), forklift("lift_orange", "crate"), ""), "forklift_red": ((2, 4), forklift("lift_red"), ""),
}


def _versions(name, cells, how, makes):
    """Several of the same size: name, name_2 and so on (MapGenerator.VARIED picks one of them)."""
    for k, make in enumerate(makes):
        THINGS[name if k == 0 else "%s_%d" % (name, k + 1)] = (cells, make, how)


_low = [load_cartons(k) for k in range(4)] + [load_crates(k) for k in range(4)] + [load_sacks(k) for k in range(3)] + [load_drums(k) for k in range(4)] \
    + [load_wrapped(k) for k in range(3)] + [load_canisters(k) for k in range(2)] + [load_tins(0), load_tins(1)]
_versions("load", (2, 2), "", _low)
_versions("load_tall", (2, 2), "tall", [tall(_low[k]) for k in (0, 1, 2, 3, 4, 5, 7, 8, 10, 15, 16, 17)])
_versions("load_drums", (2, 2), "", [load_drums(k) for k in range(4)] + [load_canisters(1)])
_versions("empty_pallets", (2, 2), "", [empty_pallets(k) for k in range(3)])
_versions("crate", (1, 1), "", [single_crate(k) for k in range(5)])
_versions("crate_big", (2, 2), "", [big_crate(k) for k in range(3)])
_versions("drum", (1, 1), "", [one_drum("drum_plastic"), one_drum("drum_plastic", True), one_drum("drum_yellow"), one_drum("drum_white"), one_drum("drum_rust", True)])
_versions("drums", (2, 2), "", [drums(k) for k in range(5)])
_versions("rack", (4, 2), "tall", [rack(k) for k in range(7)])
_versions("rack_cold", (4, 2), "tall", [rack(1, "steel", "meat", "steel_dark"), rack(2, "steel", "cold", "steel_dark"), rack(3, "steel", "cold", "steel_dark")])
_versions("rack_tins", (4, 2), "tall", [rack(1, "steel_blue", "tins"), rack(2, "steel_blue", "paint"), rack(3, "steel_blue", "paint")])
_versions("conveyor", (6, 2), "", [conveyor(k) for k in range(3)])
_versions("meat_rail", (6, 2), "tall", [meat_rail(k) for k in range(3)])
_versions("meat_table", (4, 2), "", [meat_table(k) for k in range(3)])
_versions("meat_blocks", (2, 2), "", [meat_blocks(k) for k in range(3)])
_versions("lab_table", (4, 2), "", [lab_table(k) for k in range(4)])
_versions("packets", (2, 2), "box", [packets(k) for k in range(3)])
_versions("gas_bottles", (2, 1), "tall", [gas_bottles(k) for k in range(3)])
_versions("office_desk", (3, 2), "", [office_desk(k) for k in range(3)])
_versions("filing", (3, 1), "", [filing(k, 3) for k in range(3)])
_versions("clothes_lockers", (4, 1), "tall", [clothes_lockers("locker_blue", 1), clothes_lockers("locker_green", 2), clothes_lockers("office_grey", 3)])
_versions("electronics", (4, 2), "", [electronics(k) for k in range(2)])
for _kind in ("bottles", "folders", "parts", "reels"):
    THINGS["shelf_" + _kind] = ((4, 1), shelf(_kind), "tall")

FLAT = {
    "blood_stain_1": blood_stain(48, 32, 1), "blood_stain_2": blood_stain(32, 32, 4), "blood_stain_3": blood_stain(64, 48, 7), "drag_marks": drag_marks,
    "puddle_water": puddle("water", 64, 48, 2), "puddle_water_2": puddle("water", 48, 48, 9), "puddle_water_3": puddle("water", 80, 48, 14),
    "puddle_chemical": puddle("chemical", 64, 48, 4), "puddle_chemical_2": puddle("chemical", 48, 32, 6), "puddle_chemical_3": puddle("chemical", 64, 64, 11),
    "dried_water": dried("water", 64, 48, 21), "dried_water_2": dried("water", 48, 48, 26),
    "dried_chemical": dried("chemical", 64, 48, 23), "dried_chemical_2": dried("chemical", 48, 32, 28), "dried_chemical_3": dried("chemical", 64, 64, 33),
    "grime_1": grime(1), "grime_2": grime(4), "grime_3": grime(8),
    "oil_stain_1": oil_stain(1), "oil_stain_2": oil_stain(5), "drain": drain, "manhole": manhole, "gully": gully, "door_sill_12": threshold(12), "door_sill_16": threshold(16), "door_sill_20": threshold(20),
    "ramp": ramp, "tyre_marks": tyre_marks, "papers": papers, "cables": cables(0), "cables_2": cables(1), "cables_3": cables(2), "cables_4": cables(3), "cables_5": cables(4), "cables_6": cables(5), "cables_7": cables(6), "lorry_bay": parking_box,
    "hatch_rim_5x5": hole_rim(5, 5), "hatch_rim_4x6": hole_rim(4, 6), "hatch_rim_10x8": hole_rim(10, 8),
}


def main(preview=None):
    images = sub.write(THINGS, FLAT)
    for name, at in FLOORS.items():
        images["floor " + name] = image = ins._floor(at)
        image.save(os.path.join(ms.OUT, "ground", name + ".png"))
    for name in WALLS:
        images["fill " + name] = image = farm.look(_wall(name), 14.0)
        image.save(os.path.join(ms.OUT, "fills", name + ".png"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        sub._preview(images, os.path.join(preview, "warehouse.png"))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
