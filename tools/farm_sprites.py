"""The farm: machines in several colours, hay in every shape, silos, what stands in a farmyard, the
old furniture of the farmhouse, the looks of its fences and walls, its crops, grass and mud.

    python tools/farm_sprites.py [--preview FOLDER]   just this
    python tools/make_sprites.py                       everything, this too

sprites/things/: as in suburb_sprites.py (scripts/map/themes/farm_theme.gd places them).
sprites/fills/<look>.png: walls and crops drawn with a picture of their own (MapGenerator.wall_looks);
objects/<window or fence_gap>_<look>.png: the vaults in them. outdoor/farm/ground/: grass and mud.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

import make_sprites as ms
import nature_sprites as nat
import outdoor_sprites as out
import suburb_sprites as sub

_hash = ms._hash
_noise = ms._noise
SIDE = nat.SIDE

ms.PALETTE.update({
    "farm_red": ((112, 26, 20), (168, 44, 34), (214, 92, 72)),
    "farm_green": ((24, 66, 32), (40, 102, 48), (82, 148, 80)),
    "farm_blue": ((26, 58, 102), (44, 90, 148), (92, 140, 194)),
    "farm_yellow": ((150, 104, 18), (208, 152, 34), (242, 200, 92)),
    "farm_orange": ((136, 62, 16), (194, 96, 30), (232, 146, 74)),
    "farm_grey": ((78, 80, 78), (116, 118, 114), (158, 160, 154)),
    "old_paint": ((86, 60, 48), (124, 88, 70), (160, 122, 98)),
    "hub": ((140, 118, 50), (196, 170, 82), (232, 214, 140)),
    "hay": ((120, 98, 42), (174, 146, 68), (216, 190, 108)),
    "hay_dark": ((88, 70, 30), (132, 108, 50), (166, 140, 72)),
    "hay_old": ((94, 84, 52), (138, 126, 82), (176, 164, 114)),
    "twine": ((98, 44, 28), (146, 70, 44), (182, 104, 70)),
    "wrap": ((138, 144, 146), (188, 194, 194), (228, 232, 230)),
    "zinc": ((92, 98, 102), (138, 146, 150), (188, 196, 198)),
    "zinc_dark": ((62, 66, 70), (94, 100, 104), (128, 134, 138)),
    "field_stone": ((74, 70, 64), (112, 106, 96), (150, 144, 130)),
    "field_stone_warm": ((84, 70, 54), (126, 106, 82), (164, 144, 114)),
    "whitewash": ((142, 140, 132), (196, 194, 184), (232, 230, 220)),
    "grey_board": ((74, 68, 60), (108, 100, 90), (144, 136, 124)),
    "wheat_ear": ((146, 106, 36), (206, 164, 70), (242, 212, 124)),
    "wheat_stem": ((104, 82, 36), (150, 122, 58), (184, 156, 86)),
    "maize_leaf": ((38, 66, 28), (64, 102, 42), (108, 146, 64)),
    "maize_dry": ((108, 98, 48), (150, 138, 70), (188, 176, 104)),
    "oxblood": ((58, 22, 20), (98, 38, 32), (142, 66, 52)),
    "sun_petal": ((168, 110, 14), (226, 168, 30), (252, 214, 84)),
    "sun_heart": ((44, 26, 16), (70, 44, 26), (102, 68, 40)),
    "sun_leaf": ((36, 62, 30), (58, 94, 44), (92, 132, 64)),
    "hide_white": ((156, 146, 134), (206, 198, 184), (236, 230, 218)),
    "hide_brown": ((70, 42, 26), (108, 68, 42), (146, 100, 66)),
    "brass": ((116, 84, 28), (172, 132, 52), (222, 188, 104)),
    "denim": ((38, 52, 78), (62, 82, 116), (98, 122, 158)),
})


# --- Machines: the front to the south -------------------------------------------------------------

def _wheel(c, x, y, wide, long, top, hub=None):
    """A wheel with lugs, seen from above."""
    sub.rbox(c, x - wide, y - long, x + wide, y + long, 2, "tyre", top, True)
    for k in range(int(long * 2) // 4):
        c.box(x - wide + 0.5, y - long + 2 + k * 4, x + wide - 0.5, y - long + 3 + k * 4, "black", top + 0.4)
    if hub:
        c.box(x - 1.2, y - long * 0.4, x + 1.2, y + long * 0.4, hub, top + 0.8)


def tractor(paint, cab=True):
    def draw(c, hw, hl):
        for side in (-1, 1):
            _wheel(c, side * (hw - 4), -hl + 15, 4, 13, 9.0, "hub")
            _wheel(c, side * (hw - 5), hl - 12, 2.8, 7, 6.0, "hub")
        c.box(-hw + 6, hl - 13, hw - 6, hl - 10, "metal_dark", 5.0)                              # the front axle
        c.box(-hw + 6, -hl + 13, hw - 6, -hl + 17, "metal_dark", 5.0)
        c.box(-2, -hl + 0.5, 2, -hl + 5, "metal", 4.0)                                            # the coupling
        sub.rbox(c, -6.5, -2, 6.5, hl - 1, 3, paint, 9.0, True)
        c.box(-0.7, 2, 0.7, hl - 5, "black", 9.6)
        for k in range(4):                                                                         # the grille's slits
            c.box(-5, 6 + k * 3.4, -3, 7.2 + k * 3.4, "black", 9.6)
            c.box(3, 6 + k * 3.4, 5, 7.2 + k * 3.4, "black", 9.6)
        c.box(-6, hl - 2.4, -3, hl - 0.6, "light", 9.8)
        c.box(3, hl - 2.4, 6, hl - 0.6, "light", 9.8)
        c.ellipse(4.6, 4, 1.7, 1.7, "metal", 13.0)                                                # the exhaust
        c.ellipse(4.6, 4, 0.9, 0.9, "black", 13.6, False)
        for side in (-1, 1):                                                                       # the mudguards
            sub.rbox(c, side * (hw - 6) - 3.4, -hl + 5, side * (hw - 6) + 3.4, -hl + 23, 2, paint, 10.6, True)
        if cab:
            sub.rbox(c, -9, -hl + 5, 9, 0, 2.5, "glass", 12.0)
            sub.rbox(c, -7.5, -hl + 7, 7.5, -4, 2, paint, 14.0, True)
            c.ellipse(0, -hl + 13, 1.6, 1.6, "farm_orange", 15.0)
        else:                                                                                      # an old one, open to the sky
            sub.rbox(c, -7, -hl + 5, 7, -2, 2, "metal_dark", 8.0)
            sub.rbox(c, -4.5, -hl + 7, 4.5, -hl + 15, 2.5, "walnut", 10.4, True)
            c.ellipse(0, -7, 4.4, 4.4, "black", 11.0, False)
            c.ellipse(0, -7, 3, 3, "metal_dark", 11.1, False)
            c.box(-0.6, -10, 0.6, -4, "black", 11.4)
    return draw


def combine(paint):
    def draw(c, hw, hl):
        c.box(-hw, hl - 13, hw, hl - 5, "metal_dark", 4.0)                                       # the cutter with its reel
        for k in range(int(hw * 2) // 7 + 1):
            x = -hw + 1.5 + k * 7
            c.triangle((x - 2.4, hl - 6), (x + 2.4, hl - 6), (x, hl), "zinc", 4.6)
        for k, y in enumerate((hl - 14, hl - 11, hl - 8)):
            c.box(-hw + 2, y, hw - 2, y + 1.5, "farm_yellow" if k == 1 else "hub", 6.4 + k % 2)
        for x in range(int(-hw) + 3, int(hw) - 1, 11):
            c.box(x, hl - 15, x + 1.4, hl - 6, "metal", 7.8)
        sub.rbox(c, -hw, hl - 20, hw, hl - 15, 1.5, paint, 7.0, True)
        body = hw - 13
        for side in (-1, 1):
            _wheel(c, side * (body + 3), hl - 39, 6, 14, 9.0, "hub")
            _wheel(c, side * (body - 1), -hl + 15, 4, 8, 7.0, "hub")
        c.box(-7, hl - 32, 7, hl - 18, "metal_dark", 8.0)                                         # the feeder
        for k in range(4):
            c.box(-7, hl - 30 + k * 3.4, 7, hl - 29 + k * 3.4, "metal", 8.6)
        sub.rbox(c, -body, -hl + 6, body, hl - 28, 4, paint, 11.0, True)
        sub.rbox(c, -body + 5, hl - 42, body - 5, hl - 27, 3, "glass", 14.0)                      # the cab
        sub.rbox(c, -body + 7, hl - 41, body - 7, hl - 31, 2, "whitewash", 16.0, True)
        c.box(-body + 5, -hl + 28, body - 5, hl - 47, "zinc_dark", 12.0)                          # the grain tank, full
        for y in range(int(-hl + 30), int(hl - 48), 2):
            for x in range(int(-body + 7), int(body - 7), 2):
                c.box(x, y, x + 1.9, y + 1.9, "wheat_ear" if _hash(x + 90, y + 90, 601) > 0.3 else "straw", 12.4 + _hash(x + 90, y + 90, 602))
        c.box(-body + 5, -hl + 10, body - 5, -hl + 23, "black", 11.4)                             # the fan's grating
        for k in range(5):
            c.box(-body + 6, -hl + 11 + k * 2.6, body - 6, -hl + 12 + k * 2.6, "metal", 11.8)
        c.capsule([(body - 2, hl - 48), (body + 5, -hl + 22), (body + 6, -hl + 8)], 2.6, "farm_yellow" if paint != "farm_yellow" else "zinc", 14.0)
        c.box(-body + 4, -hl, body - 4, -hl + 7, "metal_dark", 6.0)                               # where the straw comes out
        for k in range(9):
            c.capsule([(-body + 6 + k * 3.4, -hl + 5), (-body + 5 + k * 3.6, -hl + 0.6)], 1.0, "straw", 6.8)
    return draw


def hay_wagon(c, hw, hl):
    for y in (-hl + 13, hl - 27):
        for side in (-1, 1):
            _wheel(c, side * (hw - 2.6), y, 2.6, 7, 5.0)
    c.capsule([(0, hl - 14), (0, hl - 1)], 1.4, "metal_dark", 4.0)
    sub.grained(c, -hw + 4, -hl, hw - 4, hl - 14, "wood", "wood_dark", 6.0, False, 6)
    for k in range(int(hl * 2 - 18) // 13):                                                       # the bales on it, crosswise
        y = -hl + 2 + k * 13
        for side in (-1, 1):
            _bale(c, side * (hw - 5) / 2.0, y + 6, (hw - 6) / 2.0, 5.6, 10.0 + (k * 3 + side) % 3, False, k * 2 + side)
    _bale(c, 1, -6, hw - 9, 5.6, 16.0, False, 9)


def cart(c, hw, hl):
    """A wooden cart with spoked wheels, its shafts on the ground."""
    for side in (-1, 1):
        c.box(side * (hw - 1.6) - 1.4, -hl + 4, side * (hw - 1.6) + 1.4, -hl + 26, "wood_dark", 9.0, True)
        c.box(side * (hw - 1.6) - 1.8, -hl + 13, side * (hw - 1.6) + 1.8, -hl + 17, "metal", 9.6)
        c.capsule([(side * 7, 2), (side * 5, hl - 1)], 1.4, "wood", 5.0)
    sub.grained(c, -hw + 4, -hl, hw - 4, -hl + 31, "wood", "wood_dark", 5.0, False, 5)
    for x0, y0, x1, y1 in ((-hw + 4, -hl, hw - 4, -hl + 2), (-hw + 4, -hl + 29, hw - 4, -hl + 31), (-hw + 4, -hl, -hw + 6, -hl + 31), (hw - 6, -hl, hw - 4, -hl + 31)):
        c.box(x0, y0, x1, y1, "wood_light", 8.0)
    _heap(c, 0, -hl + 15, hw - 9, 11, "hay", "hay_dark", 9.0, 611)


def plough(paint):
    def draw(c, hw, hl):
        c.capsule([(-hw + 9, -hl + 4), (hw - 9, hl - 6)], 2.4, paint, 6.0)
        c.capsule([(hw - 9, hl - 7), (2, hl - 1)], 1.8, "metal_dark", 5.4)
        for k in range(4):
            t = (k + 0.4) / 4
            x, y = -hw + 9 + (hw * 2 - 18) * t, -hl + 4 + (hl * 2 - 10) * t
            c.capsule([(x, y), (x - 6, y + 3)], 1.6, paint, 5.0)
            c.triangle((x - 11, y + 9), (x - 1, y + 1), (x - 1, y + 8), "axe", 8.0)
            c.capsule([(x - 10, y + 9), (x - 1, y + 2)], 1.2, "rust_red", 8.6)
        _wheel(c, -hw + 4, hl - 12, 2.6, 6, 6.0)
    return draw


def harrow(paint):
    """Two rows of discs under a frame."""
    def draw(c, hw, hl):
        for row, y in enumerate((-hl + 6, hl - 15)):
            c.box(-hw + 2, y - 0.8, hw - 2, y + 0.8, "metal_dark", 5.0)
            for k in range(int(hw * 2 - 4) // 6):
                x = -hw + 5 + k * 6
                c.capsule([(x - 1, y - 5), (x + 1.4, y + 5)], 1.3, "axe" if (k + row) % 3 else "rust_red", 6.4)
        c.box(-hw + 9, -hl + 3, -hw + 12, hl - 11, paint, 8.0)
        c.box(hw - 12, -hl + 3, hw - 9, hl - 11, paint, 8.0)
        c.box(-hw + 9, -1.5 - 3, hw - 9, 1.5 - 3, paint, 8.0)
        for side in (-1, 1):
            c.capsule([(side * (hw - 12), hl - 14), (0, hl - 1)], 1.5, paint, 7.0)
    return draw


def seeder(paint):
    """A long box for the seed on two wheels, the pipes behind it."""
    def draw(c, hw, hl):
        for side in (-1, 1):
            _wheel(c, side * (hw - 3), 0, 2.8, 10, 7.0, "hub")
        for k in range(int(hw * 2 - 18) // 5):
            x = -hw + 11 + k * 5
            c.capsule([(x, -2), (x, -hl + 3)], 0.9, "black", 4.0)
            c.ellipse(x, -hl + 3, 1.6, 2, "axe", 4.6)
        sub.rbox(c, -hw + 8, -5, hw - 8, 6, 2, paint, 10.0, True)
        c.box(-hw + 10, 0, hw - 10, 0.9, "black", 10.6)
        for side in (-1, 1):
            c.capsule([(side * (hw - 14), 6), (0, hl - 1)], 1.4, "metal_dark", 5.0)
    return draw


def baler(paint):
    """Presses hay into bales: one is just coming out."""
    def draw(c, hw, hl):
        for side in (-1, 1):
            _wheel(c, side * (hw - 3), -4, 2.8, 8, 6.0, "hub")
        _bale(c, 0, -hl + 7, hw - 8, 6.4, 7.0, False, 21)
        sub.rbox(c, -hw + 6, -hl + 12, hw - 6, hl - 22, 3, paint, 11.0, True)
        for k in range(4):
            c.box(-hw + 9, -hl + 17 + k * 7, hw - 9, -hl + 18 + k * 7, "black", 11.6)
        c.box(-hw + 2, hl - 24, hw - 2, hl - 17, "metal_dark", 6.0)                               # the pickup with its tines
        for x in range(int(-hw) + 4, int(hw) - 2, 4):
            c.capsule([(x, hl - 20), (x, hl - 14)], 0.8, "hub", 7.0)
        c.capsule([(4, hl - 22), (0, hl - 1)], 1.5, "metal_dark", 5.0)
    return draw


# --- Hay -------------------------------------------------------------------------------------------

def _bale(c, x, y, hw, hl, top, along_y, seed):
    """A pressed bale with its two strings. `hw`, `hl`: half sizes."""
    def at(px, py):
        dx, dy = px - x, py - y
        ragged = 0.9 * _hash(int(px + 200), int(py + 200), 620 + seed)
        if abs(dx) > hw - ragged * 0.6 or abs(dy) > hl - ragged * 0.6:
            return None
        u, w = (dx, hw) if not along_y else (dy, hl)
        rim = min(hw - abs(dx), hl - abs(dy))
        if abs(abs(u) - w * 0.45) < 0.65:
            return "twine", top + 0.2
        n = _hash(int(px + 200) // (3 if not along_y else 1), int(py + 200) // (1 if not along_y else 3), 621 + seed)
        return ("hay_dark" if n < 0.26 else "hay"), top - max(0.0, 1.6 - rim) + n * 0.9
    nat.paint(c, x - hw, y - hl, x + hw, y + hl, at)


def _heap(c, x, y, rx, ry, light, dark, top, seed, ragged=0.1):
    """Loose hay thrown on a heap, blades every way."""
    def at(px, py):
        dx, dy = (px - x) / rx, (py - y) / ry
        far, angle = math.hypot(dx, dy), math.atan2(dy, dx)
        if far > 1.0 - ragged * _hash(int((angle + 4) * rx * 0.7), seed, 622):
            return None
        ring = _hash(int((angle + 4) * 9 + far * 4), int(far * rx / 3.0), seed)
        blade = _hash(int(px + 300), int(py + 300) // 2, seed + 1)
        return (dark if ring < 0.24 or blade > 0.9 else light), top * (0.35 + 0.65 * math.sqrt(max(0.0, 1 - far * far))) + ring * 1.4 + blade * 0.8
    nat.paint(c, x - rx, y - ry, x + rx, y + ry, at)


def bales(rows):
    """Bales laid as bricks: `rows` of [x, y, half wide, half long, height, whether its strings run across] in shares of the thing."""
    def draw(c, hw, hl):
        for k, (x, y, w, l, top, along) in enumerate(rows):
            _bale(c, x * hw, y * hl, w * hw - 0.2, l * hl - 0.2, top, along, k)
    return draw


BALE = bales([(0, 0, 1, 1, 7, False)])
BALE_PAIR = bales([(-0.32, -0.5, 0.66, 0.5, 7, False), (0.3, 0.5, 0.66, 0.5, 7.5, False)])
BALE_STACK = bales([(-0.5, -0.66, 0.5, 0.33, 8, False), (0.5, -0.66, 0.5, 0.33, 8.4, False), (-0.5, 0, 0.5, 0.33, 8.2, False), (0.5, 0, 0.5, 0.33, 7.9, False),
                    (-0.5, 0.66, 0.5, 0.33, 8.5, False), (0.5, 0.66, 0.5, 0.33, 8, False), (-0.32, -0.3, 0.24, 0.62, 14, True), (0.2, -0.3, 0.24, 0.62, 14.6, True)])
BALE_ROW = bales([(-0.67, 0, 0.33, 1, 10, False), (0, 0, 0.33, 1, 10.6, False), (0.67, 0, 0.33, 1, 10.2, False), (-0.33, 0, 0.3, 0.8, 15, False), (0.36, 0, 0.3, 0.8, 15.5, False)])
BALE_STEPS = bales([(-0.6, -0.5, 0.4, 0.5, 7, True), (-0.6, 0.5, 0.4, 0.5, 7.5, True), (0.1, 0, 0.3, 1, 11, True), (0.7, 0, 0.3, 1, 16, True)])


def round_bale(wrapped=False):
    """Rolled up and lying on its side: the roll runs across."""
    def draw(c, hw, hl):
        def at(x, y):
            if abs(x) > hw - 0.8 * _hash(int(y + 90), 1, 630) or abs(y) > hl:
                return None
            curve = math.sqrt(max(0.0, 1 - (y / hl) ** 2))
            if wrapped:
                return ("wrap" if (int(x + 90) + int(y + 90) // 3) % 9 else "zinc"), 3 + 9 * curve
            band = int(x + 90) % 7 == 0
            n = _hash(int(x + 90), int(y + 90) // 4, 631)
            return ("twine" if band and n > 0.3 else "hay_dark" if n < 0.24 else "hay"), 3 + 9 * curve + n
        nat.paint(c, -hw, -hl, hw, hl, at)
        for side in (-1, 1):
            c.box(side * hw - 1.6 if side > 0 else -hw, -hl + 5, side * hw if side > 0 else -hw + 1.6, hl - 5, "hay_dark" if not wrapped else "zinc", 6.0)
    return draw


def bale_on_end(c, hw, hl):
    """A round bale standing: the hay winds from the middle outward."""
    r = min(hw, hl)
    def at(x, y):
        far, angle = math.hypot(x, y), math.atan2(y, x) / math.tau
        if far > r - 0.9 * _hash(int((angle + 1) * 40), 2, 632):
            return None
        wind = (far / 3.6 - angle) % 1.0
        return ("hay_dark" if wind < 0.3 else "hay"), 10.0 + (0.0 if wind < 0.3 else 1.6) - max(0.0, far - r + 3) * 1.2 + _hash(int(x + 90), int(y + 90), 633) * 0.7
    nat.paint(c, -r, -r, r, r, at)


def round_bales(c, hw, hl):
    """Three side by side, two on top."""
    third = hw * 2 / 3
    for k in range(3):
        _roll(c, -hw + third * (k + 0.5), third / 2, hl, 10.0, 640 + k)
    for k in range(2):
        _roll(c, -hw + third * (k + 1), third / 2 - 0.6, hl - 3, 19.0, 645 + k)


def _roll(c, cx, r, hl, top, seed):
    def at(x, y):
        if abs(y) > hl - 0.8 * _hash(int(x + 90), 1, seed) or abs(x - cx) > r:
            return None
        curve = math.sqrt(max(0.0, 1 - ((x - cx) / r) ** 2))
        n = _hash(int(x + 90) // 3, int(y + 90), seed)
        return ("twine" if int(y + 90) % 9 == 0 and n > 0.25 else "hay_dark" if n < 0.25 else "hay"), top - 6 + 6 * curve + n
    nat.paint(c, cx - r, -hl, cx + r, hl, at)


def haystack(light="hay", dark="hay_dark", seed=650, pole=True):
    """Hay heaped round a pole, long ones over a rail."""
    def draw(c, hw, hl):
        _heap(c, 0, 0, hw, hl, dark, light, 9.0, seed, 0.12)
        _heap(c, 0, -1, hw * 0.8, hl * 0.78, light, dark, 16.0, seed + 3, 0.16)
        _heap(c, 0, -2, hw * 0.5, hl * 0.46, light, dark, 21.0, seed + 6, 0.2)
        if pole:
            if hw > hl * 1.3:
                c.capsule([(-hw * 0.55, -2), (hw * 0.55, -2)], 1.4, "wood_dark", 24.0)
            else:
                c.ellipse(0, -2, 2.2, 2.2, "wood_dark", 26.0)
                c.ellipse(-0.4, -2.4, 1.1, 1.1, "wood_light", 27.0)
    return draw


# --- The farmyard ------------------------------------------------------------------------------------

def silo(roof, dark):
    """A tower from above: the ribs of its dome, a hatch, the ladder down one side."""
    def draw(c, hw, hl):
        r = min(hw, hl)
        c.ellipse(0, 0, r, r, dark, 9.0, False)
        def at(x, y):
            far, angle = math.hypot(x, y) / (r - 2), math.atan2(y, x)
            if far > 1.0:
                return None
            rib = abs((angle / math.tau * 16) % 1.0 - 0.5) > 0.5 - 0.055 / max(far, 0.12)
            seam = abs(far - 0.62) < 0.02 or abs(far - 0.34) < 0.025
            return (dark if rib or seam else roof), 14 + 12 * math.sqrt(1 - far * far * 0.96) + (0.8 if rib else 0.0)
        nat.paint(c, -r, -r, r, r, at)
        c.ellipse(0, 0, 4.4, 4.4, dark, 28.0)
        c.ellipse(0, 0, 2.6, 2.6, "farm_red", 29.0)
        for side in (-1, 1):
            c.box(side * 3.4 - 0.7, r * 0.3, side * 3.4 + 0.7, r - 0.5, "metal_dark", 27.0)
        for k in range(int(r * 0.7 / 3)):
            c.box(-3.4, r * 0.32 + k * 3, 3.4, r * 0.32 + 1 + k * 3, "metal", 27.4)
    return draw


def coop(c, hw, hl):
    """A hen house: its roof, the plank they walk up on."""
    c.triangle((-4, hl - 9), (4, hl - 9), (0, hl), "wood_light", 3.0)
    c.box(-3.5, hl - 9, 3.5, hl, "wood_light", 3.0)
    for k in range(3):
        c.box(-3.5, hl - 8 + k * 3, 3.5, hl - 7 + k * 3, "wood_dark", 3.6)
    for side in (-1, 1):
        def at(x, y, side=side):
            if not (0 <= x * side <= hw and -hl <= y <= hl - 9):
                return None
            board = int(x * side) % 5 == 4
            return ("grey_board" if board or _hash(int(x + 90) // 5, int(y + 90) // 9, 661) > 0.75 else "old_paint"), 13.0 - x * side * 0.4 - (1.0 if board else 0.0)
        nat.paint(c, -hw, -hl, hw, hl, at)
    c.box(-0.9, -hl, 0.9, hl - 9, "grey_board", 14.4)


def outhouse(c, hw, hl):
    sub.grained(c, -hw, -hl, hw, hl - 2, "grey_board", "wood_dark", 12.0, False, 5)
    c.box(-hw, -hl, hw, -hl + 2, "wood_dark", 12.8)
    c.ellipse(1.4, 0, 4.2, 4.2, "wheat_ear", 13.2, False)                                       # the moon every one of them has
    c.ellipse(3.2, -1, 3.6, 3.6, "grey_board", 13.4, False)


def water_trough(c, hw, hl):
    sub.rbox(c, -hw, -hl, hw, hl, 3, "zinc", 6.0)
    sub.rbox(c, -hw + 2, -hl + 2, hw - 2, hl - 2, 2, "bath_water", 6.2)
    c.capsule([(-hw + 8, -2), (-hw + 17, -3)], 0.8, "linen", 6.6)
    c.capsule([(4, 2), (hw - 9, 1)], 0.8, "bath_water", 7.0)


def feed_trough(c, hw, hl):
    sub.rbox(c, -hw, -hl, hw, hl, 1.5, "wood_dark", 6.0)
    _heap(c, 0, 0, hw - 2.4, hl - 2.4, "hay", "hay_dark", 6.6, 671, 0.05)
    for x in (-hw + 1.4, 0, hw - 1.4):
        c.box(x - 1.2, -hl, x + 1.2, hl, "wood", 7.4)


def milk_cans(c, hw, hl):
    for x, y, r in ((-hw + 6, -1, 6), (hw - 6, 1, 5.6)):
        c.ellipse(x, y, r, r, "zinc", 9.0)
        c.ellipse(x, y, r * 0.55, r * 0.55, "zinc_dark", 11.0)
        c.capsule([(x - 1.8, y), (x + 1.8, y)], 0.9, "metal", 12.0)


def wheelbarrow(c, hw, hl):
    c.box(-1.4, hl - 7, 1.4, hl, "tyre", 5.0, True)
    for side in (-1, 1):
        c.capsule([(side * (hw - 2), -hl + 1), (side * 2, hl - 4)], 1.1, "wood", 6.0)
    sub.rbox(c, -hw + 1, -hl + 9, hw - 1, hl - 7, 2, "farm_green", 7.0)
    sub.rbox(c, -hw + 2.6, -hl + 10.6, hw - 2.6, hl - 8.6, 2, "earth", 7.4, True)


def crates(filled):
    """Two crates of what was picked."""
    colors = {"apples": ("farm_red", "slide_red"), "pumpkins": ("pumpkin", "farm_orange"), "corn": ("corn", "maize_leaf")}[filled]
    def draw(c, hw, hl):
        for side in (-1, 1):
            x0, x1 = (-hw, -0.6) if side < 0 else (0.6, hw)
            c.box(x0, -hl, x1, hl, "wood", 6.0)
            c.box(x0 + 1.6, -hl + 1.6, x1 - 1.6, hl - 1.6, "wood_dark", 3.0)
            c.box(x0 + 1.6, -hl + 1.6, x1 - 1.6, hl - 1.6, "wood_dark", 6.05)
            for k in range(14):
                px, py = x0 + 3.4 + _hash(k, side + 2, 681) * (x1 - x0 - 6.8), -hl + 3.4 + _hash(k, side + 5, 682) * (hl * 2 - 6.8)
                c.ellipse(px, py, 2.3, 2.1, colors[k % 5 == 0], 8.0 + _hash(k, side, 683))
    return draw


def well(c, hw, hl):
    """Ringed with field stones; a beam with the rope over it."""
    r = min(hw, hl)
    for k in range(14):
        a = k / 14 * math.tau
        c.ellipse(math.cos(a) * (r - 3.6), math.sin(a) * (r - 3.6), 4.6, 4.2, "field_stone" if k % 3 else "field_stone_warm", 8.0 + _hash(k, 1, 690))
    c.ellipse(0, 0, r - 7, r - 7, "black", 8.4, False)
    c.ellipse(-2, -3, r - 14, r - 15, "bath_water", 8.6, False)
    c.box(-hw, -2, hw, 2, "wood", 15.0, True)
    c.box(-3, -3, 3, 3, "hay_old", 16.0, True)
    c.ellipse(5, 8, 3.6, 3.6, "zinc", 11.0)
    c.ellipse(5, 8, 2.4, 2.4, "bath_water", 11.6, False)


def scarecrow(shirt, seed):
    """Arms out, a straw hat, straw at the cuffs."""
    def draw(c, hw, hl):
        c.capsule([(-hw + 2, -1), (hw - 2, -1)], 1.4, "wood_dark", 7.0)
        for side in (-1, 1):
            for k in range(5):
                c.capsule([(side * (hw - 8), -1), (side * (hw - 1), -5 + k * 2)], 0.8, "hay", 7.4)
            c.capsule([(side * 4, 0), (side * (hw - 8), -1)], 4.0, shirt, 8.4)
        sub.rbox(c, -7, -5, 7, 8, 3, shirt, 9.0, True)
        for k in range(3):
            c.box(-6 + k * 5, -5, -5 + k * 5, 8, "linen", 9.4)
        c.box(1, 2, 5, 6, "twine", 9.8)
        c.ellipse(0, -2, 8.4, 8, "hay_dark", 13.0)
        c.ellipse(0, -2, 7.2, 6.8, "hay", 13.4)
        c.ellipse(0, -2.4, 4.4, 4.2, "twine", 16.0)
        c.ellipse(0, -2.6, 3.8, 3.6, "hay", 17.0)
    return draw


def tree_swing(c, hw, hl):
    c.box(-hw, -2, hw, 2, "wood", 5.0, True)


def saddle_rack(c, hw, hl):
    c.box(-hw, -1.6, hw, 1.6, "wood_dark", 6.0)
    for x in (-hw / 2, hw / 2):
        sub.rbox(c, x - 5.6, -hl, x + 5.6, hl, 4, "walnut", 10.0, True)
        sub.rbox(c, x - 3.4, -hl + 3, x + 3.4, hl - 3, 3, "terracotta", 11.0, True)
        c.ellipse(x, -hl + 3, 1.7, 1.7, "brass", 12.6)


# --- The farmhouse: furniture of long ago, its back to the north ---------------------------------------

def iron_stove(c, hw, hl):
    c.box(-5, -hl, 5, -hl + 5, "black", 14.0)
    sub.rbox(c, -hw, -hl + 3, hw, hl, 2, "zinc_dark", 9.0)
    sub.rbox(c, -hw + 2, -hl + 5, hw - 2, hl - 4, 2, "black", 9.4)
    for x, y in ((-hw * 0.45, -2), (hw * 0.45, -2)):
        c.ellipse(x, y, 5, 5, "metal_dark", 10.0, False)
        c.ellipse(x, y, 3.4, 3.4, "black", 10.2, False)
    c.ellipse(-hw * 0.45, -2, 4.4, 4.4, "enamel", 13.0)                                          # a pot
    c.ellipse(-hw * 0.45, -2, 3, 3, "terracotta", 13.6)
    c.box(-4, hl - 3, 4, hl - 1.4, "embers", 9.8)
    c.ellipse(0, -hl + 3, 3.4, 3.4, "metal", 16.0)


def pump_sink(c, hw, hl):
    sub._cabinet(c, hw, hl, "oak")
    sub.rbox(c, -hw + 6, -hl + 3, 2, hl - 2, 2, "enamel", 8.6)
    sub.rbox(c, -hw + 8, -hl + 4.4, 0, hl - 3.4, 2, "zinc_dark", 8.8)
    c.capsule([(6, -3), (1, -2)], 1.4, "farm_green", 12.0)
    c.ellipse(7, -3, 2.4, 2.4, "farm_green", 13.0)
    c.capsule([(7, -3), (11, 3)], 1.0, "brass", 14.0)


def sideboard(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "walnut", 11.0)
    c.box(-hw + 1, -hl + 1, hw - 1, -hl + 5, "oak", 14.0)
    for k in range(5):
        x = -hw + 6 + k * (hw * 2 - 12) / 4
        c.ellipse(x, 1.4, 3, 3, "enamel" if k % 2 else "quilt_blue", 12.0)
        c.ellipse(x, 1.4, 1.6, 1.6, "linen", 12.4)


def clock(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "walnut", 14.0)
    c.box(-hw + 2, -hl + 2, hw - 2, hl - 2, "oak", 15.0)
    c.ellipse(0, 1, 3.6, 3.6, "brass", 15.8, False)
    c.ellipse(0, 1, 2.6, 2.6, "linen", 16.0, False)
    c.capsule([(0, 1), (0, -1)], 0.6, "black", 16.6)
    c.capsule([(0, 1), (1.6, 1.4)], 0.6, "black", 16.6)


def rocking_chair(c, hw, hl):
    for side in (-1, 1):
        c.capsule([(side * (hw - 2), -hl + 1), (side * (hw - 2), hl - 1)], 1.2, "walnut", 3.0)
        c.box(side * (hw - 4) - 1.4, -5, side * (hw - 4) + 1.4, 6, "oak", 8.0)
    sub.rbox(c, -hw + 5, -6, hw - 5, 8, 2, "quilt_rose", 6.6, True)
    for k in range(5):
        c.box(-hw + 4 + k * 4.6, -9, -hw + 6.4 + k * 4.6, -5, "oak", 11.0)
    c.box(-hw + 3, -11, hw - 3, -9, "walnut", 12.0)


def sewing_machine(c, hw, hl):
    c.box(-hw, -hl, hw, hl, "oak", 7.0)
    c.box(-hw + 1, -hl + 1, hw - 1, -hl + 2, "walnut", 7.4)
    sub.rbox(c, -6, -3, 9, 1.4, 1.5, "black", 11.0, True)
    c.ellipse(10, -1, 2, 3.4, "brass", 11.6)
    c.box(-7, -3, -4, 5, "black", 11.0)
    sub.rbox(c, -hw + 2, 0, -5, hl - 1, 2, "quilt_blue", 8.4, True)


def gramophone(c, hw, hl):
    c.box(-hw, -hl + 2, hw, hl, "walnut", 7.0)
    c.ellipse(-1, 2, 4.6, 4.6, "black", 8.0, False)
    c.ellipse(-1, 2, 1.4, 1.4, "farm_red", 8.4, False)
    c.ellipse(1.6, -2, 4.4, 4, "brass", 13.0)
    c.ellipse(1.6, -1.6, 2, 1.8, "black", 13.4, False)


def farm_table(c, hw, hl):
    """A long table with a bench on each side, laid for supper."""
    for y in (-hl + 3.4, hl - 3.4):
        sub.grained(c, -hw + 6, y - 3.2, hw - 6, y + 3.2, "oak", "walnut", 5.0, True, 4)
    sub.grained(c, -hw, -hl + 8, hw, hl - 8, "oak", "wood", 9.0, True, 5)
    c.box(-hw + 1, -2.6, hw - 1, 2.6, "quilt_rose", 9.4)
    for k in range(6):
        x = -hw + 11 + (k % 3) * (hw - 11)
        y = -hl + 13 if k < 3 else hl - 13
        c.ellipse(x, y, 4, 3.6, "enamel", 10.4)
        c.ellipse(x, y, 2.4, 2.1, ("terracotta", "corn", "linen")[k % 3], 10.9)
    c.ellipse(0, 0, 5, 3.4, "farm_red", 11.0)                                                    # a pie
    c.ellipse(0, 0, 3.8, 2.4, "wood_light", 11.6)
    c.ellipse(-20, 0, 1.7, 1.7, "brass", 13.0)
    c.ellipse(20, 0, 2.6, 2.6, "zinc", 12.6)


def quilt_bed(c, hw, hl):
    """A patchwork quilt, iron bars at head and foot."""
    sub.bed("quilt_blue", 2)(c, hw, hl)
    names = ("quilt_rose", "book_gold", "quilt_blue", "linen", "quilt_green", "farm_red")
    for j, y in enumerate(range(int(-hl + 26), int(hl - 3), 6)):
        for k, x in enumerate(range(int(-hw + 2), int(hw - 3), 6)):
            c.box(x, y, min(x + 5.4, hw - 2), min(y + 5.4, hl - 2), names[(j * 2 + k + j // 2) % 6], 7.6)
    for y in (-hl + 1, hl - 1):
        c.box(-hw, y - 1, hw, y + 1, "metal_dark", 10.0)
        for side in (-1, 1):
            c.ellipse(side * (hw - 1.6), y, 1.8, 1.4, "brass", 11.4)


def washtub(c, hw, hl):
    r = min(hw, hl)
    c.ellipse(0, 0, r, r - 1, "zinc", 7.0, False)
    c.ellipse(0, 0, r - 2, r - 3, "bath_water", 7.4, False)
    for x, y, s in ((-5, -3, 3.4), (2, 2, 4), (6, -4, 2.6), (-3, 5, 2.4)):
        c.ellipse(x, y, s, s, "linen", 8.4)
    c.box(3, -r + 2, 9, 3, "wood_light", 9.0)
    for k in range(4):
        c.box(4, -r + 5 + k * 3, 8, -r + 6 + k * 3, "zinc", 9.6)


def longhorn(c, hw, hl):
    """A skull with long horns, over a door or a hearth."""
    for side in (-1, 1):
        c.capsule([(side * 4, 0), (side * 13, 1), (side * (hw - 2), -hl + 2)], 1.7, "bone", 7.0)
        c.capsule([(side * (hw - 6), -hl + 4), (side * (hw - 1.4), -hl + 1.6)], 1.2, "walnut", 7.6)
    c.ellipse(0, 1, 5, 5.4, "bone", 9.0)
    c.ellipse(0, 5, 3, 2.4, "bone", 8.6)
    for side in (-1, 1):
        c.ellipse(side * 2.4, 0.6, 1.1, 1.1, "black", 10.0, False)


def chesterfield(c, hw, hl):
    """A sofa of buttoned leather: the arms as high as the back, rolled outwards."""
    sub.rbox(c, -hw, -hl, hw, hl, 4, "oxblood", 5.0, True)
    c.capsule([(-hw + 4, -hl + 4), (hw - 4, -hl + 4)], 4.4, "oxblood", 10.0)
    for side in (-1, 1):
        c.capsule([(side * (hw - 4), -hl + 4), (side * (hw - 4), hl - 4)], 4.2, "oxblood", 9.4)
        c.ellipse(side * (hw - 4), hl - 3, 1.5, 1.5, "brass", 10.6, False)
    count = max(int(hw * 2 - 18) // 22, 1)
    wide = (hw * 2 - 18.0) / count
    for k in range(count):
        x = -hw + 9 + k * wide
        sub.rbox(c, x + 0.7, -hl + 10, x + wide - 0.7, hl - 1.5, 2, "oxblood", 6.8, True)
        for dx in (0.25, 0.75):                                                                    # the buttons of the back
            c.ellipse(x + wide * dx, -hl + 5.4, 0.9, 0.9, "black", 11.0, False)


def writing_desk(c, hw, hl):
    """Of walnut with a top of green leather: papers, an open book, an inkpot, an oil lamp."""
    sub.rbox(c, -hw, -hl, hw, hl, 1.5, "walnut", 8.0)
    c.box(-hw + 4, -hl + 4, hw - 4, hl - 4, "quilt_green", 8.6)
    for side in (-1, 1):
        c.box(side * 5 - 4.6, -4, side * 5 + 4.6, 6, "linen", 9.4)
        for y in (-1.5, 1, 3.5):
            c.box(side * 5 - 3, y, side * 5 + 3, y + 0.7, "grey_board", 9.6)
    c.box(-hw + 6, -2, -hw + 14, 7, "bone", 9.0)
    c.capsule([(-hw + 8, 6), (-hw + 13, -1)], 0.6, "black", 9.8)
    c.ellipse(-hw + 18, -hl + 7, 1.8, 1.8, "black", 11.0)
    c.ellipse(hw - 9, -hl + 9, 4, 4, "brass", 11.0)
    c.ellipse(hw - 9, -hl + 9, 2.4, 2.4, "wheat_ear", 14.0)


def globe(c, hw, hl):
    c.ellipse(0, 0, hw, hl, "walnut", 5.0, False)
    c.ellipse(0, 0, hw - 1.6, hl - 1.6, "quilt_blue", 12.0)
    c.ellipse(-1.6, -1, 2.4, 1.9, "quilt_green", 12.6)
    c.ellipse(2, 2, 1.6, 1.3, "quilt_green", 12.4)
    c.capsule([(-hw + 1, 0), (hw - 1, 0)], 0.5, "brass", 12.8)


def four_poster(c, hw, hl):
    """A great bed with carved posts, its curtains drawn back to the head."""
    c.box(-hw + 2, -hl + 2, hw - 2, hl - 2, "walnut", 5.0)
    sub.rbox(c, -hw + 4, -hl + 5, hw - 4, hl - 4, 3, "linen", 6.4, True)
    sub.rbox(c, -hw + 4, -hl + 24, hw - 4, hl - 4, 2, "oxblood", 7.4, True)
    c.box(-hw + 4, -hl + 24, hw - 4, -hl + 29, "bone", 7.9)
    for y in range(int(-hl + 36), int(hl - 8), 9):
        for x in range(int(-hw + 11), int(hw - 7), 10):
            c.ellipse(x, y, 1.5, 1.5, "book_gold", 8.0, False)
    for side in (-1, 1):
        sub.rbox(c, side * 12 - 10, -hl + 8, side * 12 + 10, -hl + 19, 3, "linen", 8.4, True)
        c.capsule([(side * (hw - 4), -hl + 5), (side * (hw - 4), -hl + 21)], 3.2, "oxblood", 11.0)
        for y in (-hl + 3.4, hl - 3.4):
            c.ellipse(side * (hw - 3.4), y, 3.2, 3.2, "walnut", 14.0)
            c.ellipse(side * (hw - 3.4), y, 1.4, 1.4, "brass", 15.0, False)


def folding_screen(c, hw, hl):
    """Three painted leaves, set in a zigzag."""
    points = [(-hw + 1, 3), (-hw / 3, -3), (hw / 3, 3), (hw - 1, -3)]
    for k in range(3):
        c.capsule([points[k], points[k + 1]], 2.6, "walnut", 11.0)
        c.capsule([points[k], points[k + 1]], 1.2, ("quilt_green", "bone", "quilt_rose")[k], 11.8)


def billiard_table(c, hw, hl):
    sub.rbox(c, -hw, -hl, hw, hl, 4, "walnut", 9.0)
    c.box(-hw + 5, -hl + 5, hw - 5, hl - 5, "farm_green", 9.8)
    c.box(-hw + 7, -hl + 7, hw - 7, hl - 7, "quilt_green", 10.0)
    for x in (-hw + 5, 0, hw - 5):
        for y in (-hl + 5, hl - 5):
            c.ellipse(x, y, 2.6, 2.6, "black", 10.4, False)
    n = 0
    for k in range(4):                                                                             # the balls, still in their triangle
        for j in range(k + 1):
            c.ellipse(16 + k * 3.6, (j - k / 2) * 4, 1.8, 1.8, ("farm_red", "farm_yellow", "farm_blue", "farm_orange", "black")[n % 5], 10.4)
            n += 1
    c.ellipse(-20, 3, 1.8, 1.8, "linen", 10.4)
    c.capsule([(-hw + 12, 14), (-23, 4.6)], 0.8, "wood_light", 11.0)


def cue_rack(c, hw, hl):
    c.box(-hw, -hl, hw, hl - 4, "walnut", 11.0)
    c.box(-hw + 1, -hl + 1, hw - 1, -hl + 3, "oak", 13.0)
    for k in range(6):
        x = -hw + 5 + k * (hw * 2 - 10) / 5
        c.capsule([(x, -hl + 2), (x, hl - 3)], 1.0, "wood_light", 13.6)
        c.ellipse(x, hl - 3, 1.5, 1.5, "oxblood", 14.0, False)


def easel(paints):
    def draw(c, hw, hl):
        for side in (-1, 1):
            c.capsule([(side * 3, -hl + 3), (side * (hw - 3), hl - 2)], 1.2, "oak", 4.0)
        c.capsule([(0, -hl + 8), (0, -hl + 1)], 1.2, "oak", 5.0)
        c.box(-hw + 2, -4, hw - 2, 5, "bone", 12.0)
        for k, tone in enumerate(paints):                                                          # sky, hills, field
            c.box(-hw + 3.4, -2.8 + k * 2.3, hw - 3.4, -0.5 + k * 2.3, tone, 12.4)
        c.box(-hw + 1, 5, hw - 1, 7, "oak", 11.0)
    return draw


def paint_table(c, hw, hl):
    sub.grained(c, -hw, -hl, hw, hl, "oak", "wood", 7.0, True, 4)
    for k, tone in enumerate(("farm_red", "farm_yellow", "farm_blue", "farm_green", "linen")):
        c.ellipse(-hw + 6 + k * 5.4, -2 + (k % 2) * 3.4, 2.2, 2.2, "zinc", 9.0)
        c.ellipse(-hw + 6 + k * 5.4, -2 + (k % 2) * 3.4, 1.5, 1.5, tone, 9.6, False)
    c.ellipse(hw - 9, 0, 6, 4.4, "wood_light", 8.4)                                                # the palette
    for k, tone in enumerate(("farm_red", "sun_petal", "farm_blue", "linen")):
        c.ellipse(hw - 13 + k * 2.8, -1.6 + (k % 2) * 2.6, 1.1, 1.1, tone, 9.0, False)


def canvases(c, hw, hl):
    """Finished pictures leaning on the wall, one before the other."""
    for k, tone in enumerate(("quilt_blue", "quilt_rose", "book_gold")):
        x = -hw + 1 + k * 7
        c.box(x, -hl + k * 3.4, x + 15, -hl + 3 + k * 3.4, "oak", 9.0 + k)
        c.box(x + 1, -hl + 1.4 + k * 3.4, x + 14, -hl + 3 + k * 3.4, tone, 9.4 + k)


def telescope(c, hw, hl):
    for angle in (0.5, 2.6, 4.7):
        c.capsule([(0, 2), (math.cos(angle) * 11, 2 + math.sin(angle) * 11)], 1.2, "walnut", 4.0)
    c.capsule([(3, 8), (-2, -8)], 3.0, "brass", 13.0)
    c.capsule([(-2, -8), (-3.4, -12)], 4.0, "brass", 14.0)
    c.ellipse(-3.6, -12.6, 2.6, 2.0, "quilt_blue", 15.0, False)
    c.capsule([(3, 8), (4.4, 12)], 1.6, "black", 12.0)


def rocking_horse(c, hw, hl):
    for side in (-1, 1):
        c.capsule([(side * 6, -hl + 3), (side * 6.6, 0), (side * 6, hl - 2)], 1.4, "farm_red", 3.0)
    c.capsule([(0, -5), (0, 8)], 4.4, "whitewash", 8.0)
    c.box(-4.6, -1, 4.6, 5, "farm_blue", 9.6)
    c.capsule([(0, -6), (0, -11)], 2.8, "whitewash", 11.0)
    c.capsule([(0, -5), (0, -9)], 1.0, "walnut", 13.0)
    c.capsule([(-6, -7), (6, -7)], 0.9, "oak", 12.0)
    c.capsule([(0, 9), (0, 13)], 1.4, "walnut", 8.0)


def doll_house(c, hw, hl):
    c.box(-hw + 1, -hl + 1, hw - 1, hl - 3, "whitewash", 8.0)
    c.box(-hw, -hl, hw, -1, "farm_red", 12.0)
    c.box(-hw, -1, hw, hl - 7, "terracotta", 10.0)
    c.box(-hw, -1.6, hw, -0.4, "oxblood", 14.0)
    c.box(4, -hl + 3, 8, -hl + 7, "brick", 15.0)
    for x in (-8, 0, 8):
        c.box(x - 2, hl - 6, x + 2, hl - 3.4, "quilt_blue", 9.0)


def toy_railway():
    """An oval of rails on a green rug, a little train on it: flat, one walks over it."""
    image = rug_of((62, 84, 56), 7, 5)
    w, h = image.size
    middle, a, b = (w / 2, h / 2), w / 2 - 14, h / 2 - 13
    for n in range(1100):
        angle = n / 1100 * math.tau
        for far in (-2, 2):
            x, y = middle[0] + math.cos(angle) * (a + far), middle[1] + math.sin(angle) * (b + far)
            image.putpixel((int(x), int(y)), (168, 172, 176, 255))
        if n % 22 < 5:
            for far in range(-4, 5):
                image.putpixel((int(middle[0] + math.cos(angle) * (a + far)), int(middle[1] + math.sin(angle) * (b + far))), (96, 66, 42, 255))
    for k, tone in enumerate(((150, 40, 32), (44, 84, 140), (206, 156, 50), (56, 110, 58))):
        angle = -1.1 - k * 0.27
        x, y = middle[0] + math.cos(angle) * a, middle[1] + math.sin(angle) * b
        way = math.atan2(math.cos(angle) * b, -math.sin(angle) * a)
        for u in range(-5, 6):
            for v in range(-3, 4):
                edge = abs(u) == 5 or abs(v) == 3
                image.putpixel((int(x + u * math.cos(way) - v * math.sin(way)), int(y + u * math.sin(way) + v * math.cos(way))),
                    (*(int(t * (0.55 if edge else 1.0)) for t in tone), 255))
    for x, y, tone in ((40, 36, (190, 60, 48)), (62, 44, (210, 164, 58)), (56, 30, (70, 110, 170))):      # building blocks
        for dy in range(7):
            for dx in range(7):
                image.putpixel((x + dx, y + dy), (*(int(t * (0.6 if dx in (0, 6) or dy in (0, 6) else 1.0)) for t in tone), 255))
    return image


def rug_of(tone, wide, high):
    image = Image.new("RGBA", (wide * 16, high * 16))
    for y in range(image.height):
        for x in range(image.width):
            edge = min(x, y, image.width - 1 - x, image.height - 1 - y)
            light = 0.6 if edge < 2 else 1.25 if edge < 4 else 1.0
            grain = int((_noise(x % 64, y % 64, 811, 64) - 0.5) * 16)
            image.putpixel((x, y), (*(max(0, min(255, int(t * light) + grain)) for t in tone), 255))
    return image


def persian_rug(wide, high):
    """Deep red, a border of blue between lines of gold, a medallion and flowers in the field."""
    def make():
        image = Image.new("RGBA", (wide * 16, high * 16))
        w, h = image.size
        red, blue, gold, cream = (112, 34, 32), (38, 46, 78), (170, 130, 66), (190, 172, 134)
        for y in range(h):
            for x in range(w):
                edge = min(x - 3, w - 4 - x, y, h - 1 - y)
                if edge < 0:
                    if y % 2 == 0 and 0 < y < h - 1:
                        image.putpixel((x, y), (*cream, 255))
                    continue
                dx, dy = abs(x + 0.5 - w / 2), abs(y + 0.5 - h / 2)
                far = dx / (w * 0.26) + dy / (h * 0.34)
                if edge < 2 or edge in (9, 10):
                    tone = gold
                elif edge < 9:
                    tone = cream if (x + y) % 8 < 2 and edge in (4, 5, 6) else blue
                elif far < 1:
                    tone = gold if 0.88 < far or 0.5 < far < 0.58 else cream if far < 0.2 else blue if far < 0.5 else (138, 52, 42)
                elif dx / (w / 2) + dy / (h / 2) > 1.42:
                    tone = blue
                else:
                    tone = gold if int(dx) % 12 in (5, 6) and int(dy) % 12 in (5, 6) else cream if int(dx + 6) % 12 == 5 and int(dy + 6) % 12 == 5 else red
                grain = int((_noise(x % 64, y % 64, 755, 64) - 0.5) * 14)
                image.putpixel((x, y), tuple(max(0, min(255, v + grain)) for v in tone) + (255,))
        return image
    return make


def rag_rug(wide, high):
    """Braided in rings of all colours."""
    def make():
        image = Image.new("RGBA", (wide * 16, high * 16))
        tones = ((126, 54, 48), (178, 150, 104), (64, 84, 112), (150, 96, 58), (96, 108, 76), (188, 172, 140))
        for y in range(image.height):
            for x in range(image.width):
                far = math.hypot((x + 0.5 - image.width / 2) / (image.width / 2 - 1), (y + 0.5 - image.height / 2) / (image.height / 2 - 1))
                if far > 1.0:
                    continue
                ring = far * image.height / 6.4
                angle = math.atan2(y - image.height / 2, x - image.width / 2)
                light = 0.6 if ring % 1.0 < 0.2 else 0.92 + 0.14 * math.sin(angle * 40 * far + int(ring) * 2)
                image.putpixel((x, y), (*[max(0, min(255, int(v * light))) for v in tones[int(ring) % 6]], 255))
        return image
    return make


def cowhide():
    image = nat.pelt(4, 4, "hide_white", "hide_white", 535, False)()
    data = np.array(image)
    brown = ms.PALETTE["hide_brown"]
    for y in range(data.shape[0]):
        for x in range(data.shape[1]):
            if data[y, x, 3] and nat._clouds(x * 2, y * 2, 700) > 0.54 and data[y, x, :3].sum() > 200:
                light = data[y, x, :3].sum() / 3 / 200.0
                data[y, x, :3] = np.clip(np.array(brown[1]) * light, 0, 255)
    return Image.fromarray(data)


def puddle(wide, high, seed):
    """Water standing in the mud, the sky in it, wet earth round it."""
    def make():
        image = Image.new("RGBA", (wide * 16, high * 16))
        for y in range(image.height):
            for x in range(image.width):
                far = math.hypot((x - image.width / 2) / (image.width / 2), (y - image.height / 2) / (image.height / 2)) + (nat._clouds(x + seed * 9, y + seed * 5, 710) - 0.5) * 0.95
                n = int((_noise(x, y, 711 + seed, 128) - 0.5) * 8)
                if far < 0.6:
                    sky = nat._clouds(x + 40, y * 2 + seed * 7, 712)
                    tone = (96, 92, 80) if abs(sky - 0.56) < 0.012 and y % 5 < 2 else (50, 42, 33) if sky > 0.5 else (43, 35, 27)
                    image.putpixel((x, y), (*[v + n // 2 for v in tone], 225))
                elif far < 0.68:
                    image.putpixel((x, y), (38 + n, 29 + n, 21 + n, 235))
                elif far < 0.86:
                    image.putpixel((x, y), (54 + n, 41 + n, 29 + n, int(190 * (0.86 - far) / 0.18) // 24 * 24))
        return image
    return make


def ruts(seed):
    """What wheels pressed into the wet road, 3 cells across and 4 long: two tracks with the marks of the lugs."""
    def make():
        image = Image.new("RGBA", (48, 64))
        for y in range(64):
            for track in (0, 1):
                middle = 9 + track * 30 + math.sin((y / 64 + seed * 0.37) * math.tau) * 1.2
                if _noise(track * 40 + 7, (y // 5) + seed * 20, 720, 128) > 0.9:
                    continue
                for x in range(int(middle - 5), int(middle + 6)):
                    off = abs(x + 0.5 - middle)
                    lug = (y + int(abs(x - middle))) % 4 == 0
                    if off < 3.6:
                        image.putpixel((x, y), (36, 28, 20, 200 if lug else 150))
                    elif off < 5 and x > middle:
                        image.putpixel((x, y), (126, 102, 74, 120))
                    elif off < 5:
                        image.putpixel((x, y), (30, 23, 17, 110))
        return image
    return make


THINGS = {
    "tractor_red": ((3, 5), tractor("farm_red"), "shaped"), "tractor_green": ((3, 5), tractor("farm_green"), "shaped"), "tractor_blue": ((3, 5), tractor("farm_blue"), "shaped"),
    "tractor_orange": ((3, 5), tractor("farm_orange", False), "shaped"), "tractor_grey": ((3, 5), tractor("farm_grey", False), "shaped"),
    "combine_red": ((6, 8), combine("farm_red"), "tall"), "combine_green": ((6, 8), combine("farm_green"), "tall"), "combine_yellow": ((6, 8), combine("farm_yellow"), "tall"),
    "hay_wagon": ((3, 7), hay_wagon, "tall"), "cart": ((3, 5), cart, "shaped"),
    "plough_red": ((3, 4), plough("farm_red"), "shaped"), "plough_blue": ((3, 4), plough("farm_blue"), "shaped"),
    "harrow_green": ((5, 3), harrow("farm_green"), "box"), "harrow_red": ((5, 3), harrow("farm_red"), "box"),
    "seeder_yellow": ((5, 3), seeder("farm_yellow"), "shaped"), "seeder_blue": ((5, 3), seeder("farm_blue"), "shaped"),
    "baler_red": ((3, 5), baler("farm_red"), "shaped"), "baler_green": ((3, 5), baler("farm_green"), "shaped"),
    "hay_bale": ((2, 1), BALE, "box"), "hay_pair": ((3, 2), BALE_PAIR, "shaped"), "hay_blocks": ((4, 3), BALE_STACK, "tall"), "hay_row": ((6, 2), BALE_ROW, "tall"),
    "hay_steps": ((4, 2), BALE_STEPS, "tall"), "hay_roll": ((3, 2), round_bale(), "box"), "hay_wrapped": ((3, 2), round_bale(True), "box"),
    "hay_end": ((2, 2), bale_on_end, "shaped"), "hay_rolls": ((5, 3), round_bales, "tall"),
    "haystack": ((4, 4), haystack(), "tall"), "haystack_small": ((3, 3), haystack("hay_old", "hay_dark", 660), "tall"), "haystack_long": ((6, 4), haystack("hay", "hay_dark", 670), "tall"),
    "haystack_big": ((5, 5), haystack("hay", "hay_old", 680), "tall"),
    "silo_zinc": ((6, 6), silo("zinc", "zinc_dark"), "tree"), "silo_red": ((5, 5), silo("farm_red", "rust_dark"), "tree"), "silo_white": ((5, 5), silo("whitewash", "farm_grey"), "tree"),
    "coop": ((3, 4), coop, "low"), "outhouse": ((2, 2), outhouse, "tall"), "water_trough": ((4, 1), water_trough, "low"), "feed_trough": ((3, 1), feed_trough, "low"),
    "milk_cans": ((2, 1), milk_cans, "low"), "wheelbarrow": ((1, 2), wheelbarrow, "low"), "crates_apples": ((2, 1), crates("apples"), "low"),
    "crates_pumpkins": ((2, 1), crates("pumpkins"), "low"), "crates_corn": ((2, 1), crates("corn"), "low"), "stone_well": ((3, 3), well, "low"),
    "strawman_red": ((3, 2), scarecrow("farm_red", 1), "box"), "strawman_blue": ((3, 2), scarecrow("denim", 2), "box"), "saddle_rack": ((2, 1), saddle_rack, "low"),
    "iron_stove": ((2, 2), iron_stove, "low"), "pump_sink": ((2, 1), pump_sink, "low"), "sideboard": ((3, 1), sideboard, "tall"), "old_clock": ((1, 1), clock, "tall"),
    "rocking_chair": ((2, 2), rocking_chair, "low"), "sewing_machine": ((2, 1), sewing_machine, "low"), "gramophone": ((1, 1), gramophone, "low"),
    "farm_table": ((6, 4), farm_table, "low"), "bed_quilt": ((3, 4), quilt_bed, "low"), "washtub": ((2, 2), washtub, "low"), "longhorn": ((3, 1), longhorn, "low"),
    "chesterfield": ((6, 2), chesterfield, "low"), "chesterfield_small": ((4, 2), chesterfield, "low"), "chesterfield_chair": ((2, 2), chesterfield, "low"),
    "writing_desk": ((4, 2), writing_desk, "low"), "globe": ((1, 1), globe, "low"),
    "four_poster": ((4, 5), four_poster, "low"), "folding_screen": ((4, 1), folding_screen, "tall"), "billiard_table": ((6, 4), billiard_table, "low"), "cue_rack": ((3, 1), cue_rack, "low"),
    "easel_field": ((2, 2), easel(("quilt_blue", "quilt_green", "book_gold")), "low"), "easel_dusk": ((2, 2), easel(("farm_orange", "quilt_rose", "oxblood")), "low"),
    "paint_table": ((3, 1), paint_table, "low"), "canvases": ((2, 1), canvases, "low"), "telescope": ((2, 2), telescope, "low"),
    "rocking_horse": ((2, 2), rocking_horse, "low"), "doll_house": ((2, 2), doll_house, "low"),
}
FLAT = {"rug_rag": rag_rug(5, 4), "rug_rag_small": rag_rug(3, 2), "cowhide": cowhide, "rug_railway": toy_railway, "rug_persian": persian_rug(9, 7), "rug_persian_small": persian_rug(6, 5), "puddle_1": puddle(3, 2, 1), "puddle_2": puddle(4, 3, 2), "puddle_3": puddle(2, 2, 3),
        "ruts_1": ruts(1), "ruts_2": ruts(2)}


# --- Walls and crops: a picture of their own for some of a kind ---------------------------------------

def white_boards(x, y):
    """A close white fence from above: a post every cell, boards on both sides."""
    if x < 3:
        return "whitewash", 2.4
    if y in (3, 4):
        return "whitewash", 1.4
    return ("farm_grey" if x % 4 == 2 else "whitewash"), _noise(x, y, 730) * 0.4


def brown_rails(x, y):
    if x < 3:
        return "wood_light", 2.2
    return ("grey_board" if x % 5 == 4 else "wood" if (x // 5) % 2 else "wood_dark"), 0.5 + _noise(x, y, 731) * 0.4


def field_stones(x, y):
    """Stones laid dry on one another, no two the same."""
    best = (99.0, 0)
    for k in range(9):
        cx, cy = 2.6 + (k % 3) * 5.4 + _hash(k, 1, 732) * 2 - 1, 1.6 + (k // 3) * 5.2 + _hash(k, 2, 732) * 2 - 1
        for ox in (-16, 0, 16):
            for oy in (-16, 0, 16):
                d = math.hypot((x - cx - ox) * 0.86, y - cy - oy)
                best = min(best, (d, k))
    if best[0] > 2.9:
        return "black", -2.0
    return ("field_stone_warm" if best[1] % 4 == 1 else "field_stone"), 1.8 - best[0] * 0.5 + _noise(x, y, 733) * 0.5


def hay_wall(x, y):
    """Bales in two rows, one half a bale further."""
    row = y // 8
    u = (x + row * 8) % 16
    if u == 0 or y % 8 == 0:
        return "hay_dark", -1.2
    if u in (4, 12):
        return "twine", 1.0
    n = _noise(x // 3, y, 734)
    return ("hay_dark" if n < 0.25 else "hay"), 0.6 + n


def wire(x, y):
    """Wires from post to post: nearly nothing, seen from above."""
    if x < 3:
        return ("wood" if 0 < y < 5 else "void"), (2.0 if 0 < y < 5 else -9.0)
    if y in (1, 4):
        return ("zinc" if x % 5 else "rust_red"), 1.2
    return "void", -9.0


def wheat(x, y):
    """Ears close together, bent by their weight."""
    k = (x * 2 + y + (y // 5) * 3) % 5
    n = _noise(x, y, 735)
    if k in (1, 2):
        return "wheat_ear", 1.6 + (0.8 if k == 1 else 0.0) + n * 0.5
    return ("wheat_stem" if n > 0.3 else "wheat_ear"), 0.2 + n * 0.5


def maize(x, y):
    """Long leaves to both sides of every stalk, a cob here and there."""
    k, row = x % 8, (y + (x // 8) * 5) % 8
    if k in (3, 4) and row in (2, 3):
        return "corn", 2.6
    if (k + row) % 8 in (2, 3) or (k - row) % 8 in (5, 6):
        return ("maize_leaf" if _noise(x, y, 736) > 0.22 else "maize_dry"), 1.8
    return ("maize_leaf" if _noise(x, y, 737) > 0.5 else "black"), 0.0


def sunflowers(x, y):
    """Heads as big as plates, leaves between them."""
    for cx, cy, r in ((4, 4, 4.0), (12, 11, 4.2), (12, 3, 2.6), (4, 12, 2.8)):
        dx, dy = min(abs(x - cx), 16 - abs(x - cx)), min(abs(y - cy), 16 - abs(y - cy))
        d = math.hypot(dx, dy)
        if d < r * 0.52:
            return "sun_heart", 2.2 + _noise(x, y, 738) * 0.6
        if d < r * (0.86 + 0.2 * ((x * 3 + y * 5) % 2)):
            return "sun_petal", 2.6
    return ("sun_leaf" if _noise(x, y, 739) > 0.25 else "black"), _noise(x, y, 740) * 1.2


LOOKS = {"white_boards": (white_boards, 8.0), "brown_rails": (brown_rails, 8.0), "field_stones": (field_stones, 9.0), "hay_wall": (hay_wall, 12.0),
         "wire": (wire, 4.0), "crop_wheat": (wheat, 6.0), "crop_maize": (maize, 7.0), "crop_sunflowers": (sunflowers, 7.0)}


def look(at, top):
    """As make_sprites.fill_texture(); void is left out."""
    height, material = np.zeros((16, 16)), [[None] * 16 for _ in range(16)]
    for y in range(16):
        for x in range(16):
            name, bump = at(x, y)
            if name != "void":
                height[y, x], material[y][x] = max(0.3, top + bump), name
    return Image.fromarray(ms.shade(height, material))


def gaps_of(name, wood):
    """The vaults of a look: low, of its own stuff."""
    kept = {key: ms.PALETTE[key] for key in ("wood", "wood_dark", "wood_light")}
    ms.PALETTE.update(zip(kept, wood))
    for kind in ("window", "fence_gap"):
        for part in ("", "_1"):
            if name == "hay_wall" and kind == "window":
                draw = lambda c, half=8 if part else 16: _low_bales(c, half)
            elif name == "field_stones" and kind == "window":
                draw = lambda c, half=8 if part else 16: _low_stones(c, half)
            else:
                draw = ms.OBJECTS[kind + part][0]
            ms.object_sheet(draw, ms.OBJECTS[kind + part][1]).save(os.path.join(ms.OUT, "objects", "%s%s_%s.png" % (kind, part, name)))
    ms.PALETTE.update(kept)


def _frame(c, half):
    """The white frame every vault has, whatever it is of: posts at both ends, rails along both faces."""
    end = half - 1
    for y in (-7.0, 5.5):
        c.box(-end, y, end, y + 1.5, "white", 9.0)
    for x in (-end, end - 3):
        c.box(x, -7, x + 3, 7, "white", 12.0)


def _low_bales(c, half):
    """One low layer of bales to jump over."""
    south = ms.Canvas((c.w, c.h))
    for k in range(max(half * 2 // 16, 1)):
        _bale(south, -half + 8 + k * 16, 0, 7.8, 7.4, 4.0, False, k + 30)
    for y in range(c.h):                                       # (paint() knows no turns: turned here)
        for x in range(c.w):
            lx, ly = c._local(x, y)
            sx, sy = int(lx + c.w / 2), int(ly + c.h / 2)
            c.material[y][x], c.height[y, x] = south.material[sy][sx], south.height[sy, sx]
    for k in range(half):
        x, y = -half + 1 + _hash(k, 1, 751) * (half * 2 - 2), -7 + _hash(k, 2, 751) * 14
        c.capsule([(x, y), (x + 2, y + _hash(k, 3, 751) * 3 - 1.5)], 0.7, "wheat_ear", 5.6)
    _frame(c, half)


def _low_stones(c, half):
    """Where the wall has tumbled: a few flat stones, the rest lies about."""
    c.box(-half + 0.5, -5, half - 0.5, 5, "earth", 1.0)
    for k in range(half):
        x, y = -half + 2.5 + _hash(k, 1, 752) * (half * 2 - 5), -4 + _hash(k, 2, 752) * 8
        c.ellipse(x, y, 2.6, 2.1, "field_stone_warm" if k % 4 == 1 else "field_stone", 3.0 + _hash(k, 3, 752) * 1.4)
    _frame(c, half)


# --- The ground ------------------------------------------------------------------------------------------

def _strands(image, count, seed, tone, long, wind=0.9):
    """Long blades laid over by the wind, lighter toward their tips."""
    for k in range(count):
        x, y = _hash(k, 1, seed) * SIDE, _hash(k, 2, seed) * SIDE
        lean, high = wind * (0.4 + _hash(k, 3, seed)), long * (0.6 + 0.7 * _hash(k, 5, seed))
        light = 0.84 + _hash(k, 4, seed) * 0.34
        for s in range(int(high)):
            t = s / high
            px, py = int(x + lean * s * t) % SIDE, int(y - s * (1 - 0.3 * t)) % SIDE
            image[py, px] = np.clip(np.array(tone) * (light * (0.72 + 0.46 * t)), 0, 255)
        image[int(y + 1) % SIDE, int(x) % SIDE] *= 0.78


def grass():
    """The prairie: long, dry, leaning one way. Grey, multiplied by the ground's colour in the game."""
    image = np.zeros((SIDE, SIDE, 3))
    for y in range(SIDE):
        for x in range(SIDE):
            image[y, x] = 150 + nat._clouds(x, y, 760) * 60 + (_noise(x, y, 761, SIDE) - 0.5) * 18
    _strands(image, 900, 762, (206, 206, 206), 9)
    _strands(image, 420, 763, (240, 240, 236), 13, 1.1)
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8))


def mud():
    """Wet earth, kneaded by wheels and hooves: dark hollows, glints of water, straw trodden in."""
    image = np.zeros((SIDE, SIDE, 3))
    for y in range(SIDE):
        for x in range(SIDE):
            deep = nat._clouds(x, y, 770, (16, 8, 4))
            v = 0.62 + deep * 0.62 + (_noise(x, y, 771, SIDE) - 0.5) * 0.14
            image[y, x] = np.array((98, 74, 52)) * v
            if deep < 0.3:
                image[y, x] = np.array((72, 66, 58)) * (0.9 + 0.5 * (nat._clouds(x + 1, y + 1, 770, (16, 8, 4)) < deep))
    for k in range(70):                                                                             # hoofprints
        cx, cy = _hash(k, 1, 772) * SIDE, _hash(k, 2, 772) * SIDE
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                d = math.hypot(dx, dy)
                if 1.0 < d < 2.6 and dy < 2:
                    image[int(cy + dy) % SIDE, int(cx + dx) % SIDE] *= 0.66
    for k in range(110):
        x, y, a = _hash(k, 1, 773) * SIDE, _hash(k, 2, 773) * SIDE, _hash(k, 3, 773) * math.pi
        for s in range(3 + int(_hash(k, 4, 773) * 4)):
            nat._wrap(image, x + math.cos(a) * s, y + math.sin(a) * s, np.array((168, 140, 82)) * (0.7 + 0.3 * _hash(k, 5, 773)))
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8))


def _soil(x, y, seed):
    row = (y + int(1.2 * math.sin(x * math.tau / 64))) % 16
    v = (row in (6, 7, 8, 9)) * 14 - (row in (0, 1, 15)) * 14 + (_noise(x, y, seed, 128) - 0.5) * 16 + (nat._clouds(x, y, seed + 1) - 0.5) * 30
    return np.array((82 + v, 62 + v * 0.85, 43 + v * 0.7))


def field(kind):
    """The ground a crop stands on, 128 x 128: stalks and stubble, fallen leaves, weeds."""
    image = np.zeros((SIDE, SIDE, 3))
    for y in range(SIDE):
        for x in range(SIDE):
            image[y, x] = _soil(x, y, 780)
    if kind == "wheat":                                                                             # darker than the rows that stand on it
        _strands(image, 1500, 782, (118, 92, 46), 6, 0.5)
        _strands(image, 260, 783, (156, 124, 62), 7, 0.7)
    elif kind == "stubble":
        for k in range(1500):
            x, y = _hash(k, 1, 784) * SIDE, (int(_hash(k, 2, 784) * 32) * 4 + _hash(k, 3, 784) * 1.5)
            for s in range(2):
                nat._wrap(image, x, y - s, np.array((190, 158, 88)) * (0.75 + 0.3 * _hash(k, 4, 784) + s * 0.1))
        _strands(image, 160, 785, (196, 166, 96), 6, 1.6)
    else:
        tone = (74, 104, 48) if kind == "maize" else (66, 96, 48)
        _strands(image, 330, 786, tone, 6, 1.0)
        _strands(image, 120, 787, (150, 134, 74), 6, 1.4)
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8))


PLANT = 22


def plants(kind):
    """Four plants of a crop as one looks down on them, PLANT pixels each (SoftWalls draws the rows of them)."""
    sheet = np.zeros((PLANT, PLANT * 4, 4), dtype=np.uint8)
    for k in range(4):
        cell = np.zeros((PLANT, PLANT, 4), dtype=np.uint8)
        h = lambda n, m=0: _hash(k * 47 + n, m, 790 + len(kind))
        mid = (PLANT - 1) / 2

        def dot(x, y, tone):
            if 1 <= x < PLANT - 1 and 1 <= y < PLANT - 1:
                cell[int(y), int(x)] = (*[max(0, min(255, int(c))) for c in tone], 255)

        def leaf(angle, long, wide, dark, light, bend=0.0):
            for s in range(int(long * 2)):
                t = s / (long * 2)
                a = angle + bend * t
                x, y = mid + math.cos(a) * long * t, mid + math.sin(a) * long * t
                half = wide * math.sin(math.pi * min(t * 0.8 + 0.2, 1.0))
                for w in np.arange(-half, half + 0.1, 0.5):
                    tone = np.array(light if w < 0 else dark) * (0.72 + 0.4 * t)
                    dot(x - math.sin(a) * w, y + math.cos(a) * w, tone)

        if kind == "wheat":
            for n in range(30): # ears leaning out of the clump
                a, r = h(n) * math.tau, 1.5 + h(n, 1) * 7.0
                x, y, light = mid + math.cos(a) * r, mid + math.sin(a) * r, 0.7 + h(n, 2) * 0.42
                for s in range(5):
                    tone = (150, 112, 48) if s == 0 else (226, 184, 92) if s % 2 else (198, 152, 66)
                    dot(x + math.cos(a) * s * 0.8, y + math.sin(a) * s * 0.8 - s * 0.25, np.array(tone) * light)
                    dot(x + math.cos(a) * s * 0.8 + 1, y + math.sin(a) * s * 0.8 - s * 0.25, np.array(tone) * light * 0.84)
        elif kind == "maize":
            for n in range(8):
                leaf(n / 8 * math.tau + h(n) * 0.5, 8.0 + h(n, 1) * 2.4, 1.3, (52, 86, 34), (104, 142, 56), (h(n, 2) - 0.5) * 1.3)
            for n in range(5):
                a = n / 5 * math.tau + h(9)
                for s in range(4):
                    dot(mid + math.cos(a) * s, mid + math.sin(a) * s, (224, 194, 110) if s % 2 else (190, 150, 74))
            leaf(h(11) * math.tau, 6.0, 1.2, (206, 156, 48), (240, 204, 92))
        else: # sunflowers
            for n in range(5):
                leaf(n / 5 * math.tau + h(n), 9.4, 2.0, (44, 78, 34), (86, 124, 52))
            cx, cy = mid + (h(20) - 0.5) * 2, mid + (h(21) - 0.5) * 2
            for y in range(PLANT):
                for x in range(PLANT):
                    d, a = math.hypot(x - cx, y - cy), math.atan2(y - cy, x - cx)
                    if d < 3.4:
                        dot(x, y, np.array((96, 58, 30)) * (1.25 if (x + y) % 2 else 0.8) * (0.8 + d * 0.1))
                    elif d < 5.8 + 1.3 * math.cos(a * 11 + k):
                        dot(x, y, np.array((240, 186, 48)) * (1.06 if x + y < cx + cy else 0.86) * (0.82 + d * 0.03))
        solid = cell[:, :, 3] > 0
        near = np.zeros_like(solid)
        near[1:] |= solid[:-1]
        near[:-1] |= solid[1:]
        near[:, 1:] |= solid[:, :-1]
        near[:, :-1] |= solid[:, 1:]
        cell[near & ~solid] = (26, 22, 14, 255)
        sheet[:, k * PLANT:(k + 1) * PLANT] = cell
    return Image.fromarray(sheet)


def main(preview=None):
    images = sub.write(THINGS, FLAT)
    for name, (at, top) in LOOKS.items():
        images["fill " + name] = image = look(at, top)
        image.save(os.path.join(ms.OUT, "fills", name + ".png"))
    woods = {"white_boards": ("whitewash", "farm_grey", "whitewash"), "brown_rails": ("wood", "wood_dark", "wood_light"),
             "field_stones": ("field_stone", "field_stone_warm", "field_stone"), "hay_wall": ("hay", "hay_dark", "hay"), "wire": ("grey_board", "wood_dark", "grey_board")}
    for name, wood in woods.items():
        gaps_of(name, [ms.PALETTE[key] for key in wood])
    folder = os.path.join(ms.OUT, "outdoor", "farm", "ground")
    os.makedirs(folder, exist_ok=True)
    for name, make in (("grass", grass), ("dirt", mud)):
        images["farm " + name] = image = make()
        image.save(os.path.join(folder, name + ".png"))
    for kind in ("wheat", "maize", "sunflowers", "stubble"):
        images["field " + kind] = image = field(kind)
        image.save(os.path.join(ms.OUT, "ground", "field_%s.png" % kind))
        image.transpose(Image.Transpose.TRANSPOSE).save(os.path.join(ms.OUT, "ground", "field_%s_across.png" % kind))
    for kind in ("wheat", "maize", "sunflowers"):
        images["plants " + kind] = image = plants(kind)
        image.save(os.path.join(ms.OUT, "fills", "plants_%s.png" % kind))
    if preview:
        os.makedirs(preview, exist_ok=True)
        sub._preview(images, os.path.join(preview, "farm.png"))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
