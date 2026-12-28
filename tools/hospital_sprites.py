"""The abandoned hospital: beds and stretchers left everywhere, a theatre, X-rays, the machines of
somebody who went too far, waiting rooms, what lies broken on its floors, its floors and walls, and
the walls round the edge of every indoor map (scripts/map/map_edge.gd).

    python tools/hospital_sprites.py [--preview FOLDER]    just this
    python tools/make_sprites.py                            everything, this too

sprites/things/: as in suburb_sprites.py (scripts/map/themes/hospital_theme.gd places them), their
backs to the north. sprites/ground/: floors; sprites/fills/<look>.png: walls; sprites/edges/: see edge().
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
import warehouse_sprites as wh

_hash = ms._hash
_noise = ms._noise
rbox = sub.rbox

ms.PALETTE.update({
    "enamel": ((132, 138, 132), (184, 190, 180), (222, 226, 214)),
    "enamel_old": ((112, 112, 96), (158, 158, 138), (194, 194, 172)),
    "sheet": ((138, 144, 140), (188, 194, 186), (222, 226, 218)),
    "sheet_green": ((66, 100, 88), (98, 142, 124), (138, 180, 160)),
    "sheet_blue": ((66, 90, 110), (100, 130, 152), (142, 170, 188)),
    "mattress": ((116, 112, 92), (160, 154, 128), (190, 184, 158)),
    "mattress_stripe": ((78, 88, 102), (110, 122, 138), (140, 152, 166)),
    "blood": ((56, 8, 12), (92, 14, 18), (128, 28, 30)),
    "strap": ((56, 36, 20), (88, 58, 32), (122, 86, 52)),
    "scrub": ((44, 82, 76), (66, 116, 106), (100, 154, 142)),
    "specimen": ((60, 116, 44), (104, 170, 66), (178, 226, 122)),
    "brine": ((40, 96, 104), (64, 142, 148), (128, 204, 204)),
    "xray": ((20, 48, 72), (44, 96, 132), (150, 204, 228)),
    "plush": ((74, 24, 30), (110, 38, 44), (148, 64, 66)),
    "plaster_bit": ((112, 110, 98), (158, 154, 138), (194, 190, 172)),
    "rubble_brick": ((84, 44, 36), (122, 66, 52), (156, 96, 78)),
    "leaf_dark": ((22, 48, 28), (38, 76, 42), (70, 112, 62)),
    "pot": ((92, 50, 32), (136, 78, 50), (174, 112, 78)),
    "ember": ((120, 40, 14), (168, 66, 22), (214, 104, 36)),
    "ember_dark": ((70, 24, 12), (98, 34, 16), (132, 50, 22)),
    "fire": ((206, 108, 30), (240, 156, 48), (255, 212, 104)),
    "vend_red": ((104, 22, 22), (152, 38, 36), (194, 78, 70)),
})


def _spatter(c, x0, y0, x1, y1, seed, top, count=7):
    for k in range(count):
        r = 0.8 + _hash(k, 3, seed) * 2.4
        c.ellipse(x0 + _hash(k, 1, seed) * (x1 - x0), y0 + _hash(k, 2, seed) * (y1 - y0), r, r * 0.8, "blood", top, False)


def _castors(c, hw, hl):
    for x in (-hw + 2, hw - 2):
        for y in (-hl + 3, hl - 3):
            c.ellipse(x, y, 2, 2.4, "black", 2.0, False)


# --- Beds --------------------------------------------------------------------------------------------

def bed(seed):
    """2 x 4, the head to the north: made, thrown open, bloody, only a mattress, with straps."""
    def draw(c, hw, hl):
        _castors(c, hw, hl)
        c.box(-hw, -hl + 2, hw, hl - 2, "steel_dark", 4.0)
        for x in (-hw, hw - 1.6):                                                                      # the rails at its sides
            c.box(x, -hl + 10, x + 1.6, 4, "steel", 8.6)
        c.box(-hw, -hl, hw, -hl + 3, "enamel_old", 10.0)
        c.box(-hw, hl - 3, hw, hl, "enamel_old", 9.0)
        cloth = ("sheet", "sheet_green", "sheet", "mattress", "mattress", "sheet_blue")[seed]
        rbox(c, -hw + 2.4, -hl + 4, hw - 2.4, hl - 4, 2, "mattress" if seed in (1, 3, 4) else "sheet", 6.0, True)
        if seed in (3, 4):
            for k in range(5):
                c.box(-hw + 5 + k * 5, -hl + 5, -hw + 6.4 + k * 5, hl - 5, "mattress_stripe", 6.6)
        if seed != 3:
            rbox(c, -8, -hl + 6, 8, -hl + 14, 2.6, "sheet" if seed != 2 else "enamel_old", 8.0, True)
        if seed == 0:
            rbox(c, -hw + 1.8, -8, hw - 1.8, hl - 4, 2, cloth, 7.4, True)
            c.box(-hw + 2, -8, hw - 2, -4, "enamel", 8.6)
        elif seed in (1, 2, 5):                                                                        # the blanket thrown back
            rbox(c, -hw + 1.8, 6, hw - 1.8, hl - 4, 3, cloth, 7.4, True)
            c.capsule([(-hw + 4, 8), (2, 1), (hw - 4, 12)], 3.2, cloth, 9.4)
            c.capsule([(-4, 20), (hw - 5, 15)], 1.6, cloth, 9.4)
        if seed == 2:
            c.ellipse(1, -6, 8, 7, "blood", 6.9, False)
            c.ellipse(-3, 2, 5, 6, "blood", 6.9, False)
            _spatter(c, -10, -22, 10, 22, 21, 8.8, 10)
        if seed == 4:
            for y in (-12, 2, 17):
                c.box(-hw, y - 1.5, hw, y + 1.5, "strap", 8.4)
                c.box(-2.4, y - 2, 2.4, y + 2, "steel", 9.4)
            _spatter(c, -8, -10, 8, 12, 24, 8.8, 6)
    return draw


def bed_tipped(c, hw, hl):
    """3 x 4: on its side, the mattress sliding off."""
    c.box(-hw, -hl + 3, -hw + 5, hl - 3, "steel_dark", 12.0)
    for y in (-hl + 4, -hl / 3, hl / 3, hl - 6):
        c.box(-hw, y, -hw + 12, y + 2, "enamel_old", 11.0)
        c.ellipse(-hw + 12, y + 1, 2.2, 2.2, "black", 9.0, False)
    c.triangle((-hw + 8, -hl + 6), (hw - 3, -hl + 14), (-hw + 9, hl - 8), "mattress", 5.0)
    c.triangle((hw - 3, -hl + 14), (hw - 7, hl - 2), (-hw + 9, hl - 8), "mattress", 5.0)
    c.capsule([(-3, -10), (10, 0), (4, 16)], 3.0, "sheet_green", 7.4)
    _spatter(c, -4, -6, 14, 18, 33, 7.8, 8)


def gurney(seed):
    """2 x 4: a stretcher on wheels; a sheet over what lies on it, bare, with a bag of files."""
    def draw(c, hw, hl):
        _castors(c, hw - 1, hl)
        c.capsule([(-hw + 3, -hl + 1), (hw - 3, -hl + 1)], 1.0, "chrome", 7.0)
        c.capsule([(-hw + 3, hl - 1), (hw - 3, hl - 1)], 1.0, "chrome", 7.0)
        rbox(c, -hw + 2, -hl + 3, hw - 2, hl - 3, 3, "steel", 5.4)
        rbox(c, -hw + 4, -hl + 5, hw - 4, hl - 5, 2.6, "scrub" if seed != 1 else "black", 6.6, True)
        if seed == 0:
            c.box(-hw + 3, -9, hw - 3, -6.6, "strap", 8.4)
            c.box(-hw + 3, 9, hw - 3, 11.4, "strap", 8.4)
        elif seed == 1:                                                                                # somebody under a sheet
            c.ellipse(0, -20, 6, 6.4, "sheet", 11.0)
            rbox(c, -9, -16, 9, 22, 6, "sheet", 10.0, True)
            c.capsule([(-4, 4), (-4, 23)], 3.4, "sheet", 11.0)
            c.capsule([(4, 4), (4, 23)], 3.4, "sheet", 11.0)
            c.ellipse(2, -6, 4.6, 5.4, "blood", 10.8, False)
        else:
            rbox(c, -9, -22, 6, -8, 1.4, "box_dull", 9.0)
            c.box(-7, -20, 4, -10, "linen", 9.6)
            rbox(c, -4, 4, 9, 18, 4, "sheet", 9.0, True)
            _spatter(c, -8, -4, 8, 20, 44, 9.8, 6)
    return draw


def mattress(c, hw, hl):
    """2 x 3, thrown on the floor."""
    rbox(c, -hw + 1, -hl, hw - 1, hl, 3, "mattress", 5.0, True)
    for k in range(5):
        c.box(-hw + 4 + k * 5, -hl + 1, -hw + 5.4 + k * 5, hl - 1, "mattress_stripe", 5.8)
    c.ellipse(2, 3, 7, 8, "blood", 6.2, False)
    c.ellipse(-6, -12, 3, 2, "wood_dark", 6.2, False)


def screen(seed):
    """4 x 1: cloth on a frame with feet, between two beds."""
    def draw(c, hw, hl):
        for x in (-hw + 3, 0, hw - 3):
            c.capsule([(x, -hl), (x, hl)], 1.0, "steel_dark", 3.0)
        cloth = ("sheet_green", "sheet_blue", "sheet_green")[seed]
        for k in range(9):
            x = -hw + 3.4 + k * (hw * 2 - 6.8) / 8
            c.ellipse(x, 0, 3.6, 2.2 + k % 2, cloth, 13.0)
        c.box(-hw, -0.8, hw, 0.8, "chrome", 15.0)
        if seed == 2:                                                                                   # torn, stained
            c.box(5, -3.4, 13, 3.4, "void", 15.2)
            _spatter(c, -24, -2, 2, 3, 47, 15.6, 9)
    return draw


# --- By the beds -----------------------------------------------------------------------------------------

def iv_stand(c, hw, hl):
    for k in range(5):
        a = k * math.tau / 5
        c.capsule([(0, 0), (math.cos(a) * 6, math.sin(a) * 6)], 0.9, "steel_dark", 2.4)
    c.capsule([(-4, -2), (4, -2)], 0.8, "chrome", 12.0)
    c.ellipse(-3.6, -1, 2.4, 3.2, "brine", 13.0)
    c.ellipse(3.6, -1, 2.4, 3.2, "blood", 13.0)
    c.ellipse(0, 0, 1.3, 1.3, "chrome", 14.0)


def monitor(c, hw, hl):
    """1 x 1: a heart beats on it, somebody's."""
    c.box(-5, -5, 5, 6, "steel_dark", 4.0)
    rbox(c, -6, -6, 6, 3, 1.4, "crt", 11.0)
    c.box(-5, 3, 5, 5, "glow_green", 10.4)
    c.box(-3, -4, -1, -2, "warn_red", 12.0)


def trolley(seed):
    """2 x 1: instruments on a cloth, some where they should not be."""
    def draw(c, hw, hl):
        for x in (-hw + 2, hw - 2):
            c.ellipse(x, 0, 1.8, 2.4, "black", 2.0, False)
        rbox(c, -hw, -hl, hw, hl, 1.2, "steel", 6.6)
        c.box(-hw + 1.6, -hl + 1.6, hw - 1.6, hl - 1.6, "sheet_green" if seed else "enamel", 7.2)
        for k in range(6):
            x = -11 + k * 4.2
            c.capsule([(x, -3.4), (x + _hash(k, 1, 50 + seed) * 2, 2 + _hash(k, 2, 50 + seed) * 2)], 0.6, "chrome", 8.6)
        c.ellipse(9, 0, 3.4, 3.2, "chrome", 8.6, False)
        c.ellipse(9, 0, 2.2, 2.0, "blood", 8.9, False)
        if seed:
            _spatter(c, -12, -4, 6, 4, 52, 8.4, 6)
    return draw


def cabinet(seed):
    """3 x 1, high: glass doors, bottles behind them; the second is smashed."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl - 2, 0.8, "enamel", 13.0)
        for k in range(3):
            x0 = -hw + 1.6 + k * (hw * 2 - 2) / 3
            broken = seed == 1 and k != 1
            c.box(x0, -hl + 1.6, x0 + 13.4, hl - 3.6, "void" if broken else "flask", 13.4)
            for i in range(4):
                if _hash(i, k, 55 + seed) > (0.65 if broken else 0.15):
                    c.ellipse(x0 + 2 + i * 3.1, -1.4, 1.3, 1.8, ("amber", "specimen", "warn_red", "brine")[(i + k) % 4], 14.0)
            c.box(x0 + 5.6, hl - 3.4, x0 + 7.8, hl - 1.6, "chrome", 14.0)
        c.box(-3, -hl, -1, -hl + 1.4, "warn_red", 14.4)
    return draw


def cabinet_fallen(c, hw, hl):
    """4 x 2: lies on its face, what was in it round it."""
    rbox(c, -hw + 2, -hl + 2, hw - 12, hl - 3, 1, "enamel_old", 7.0)
    c.box(-hw + 5, -hl + 5, hw - 16, hl - 6, "enamel", 7.6)
    c.capsule([(-hw + 8, hl - 6), (hw - 20, -hl + 6)], 0.6, "steel_dark", 8.8)
    for k in range(9):
        x, y = hw - 11 + _hash(k, 1, 60) * 10, -hl + 2 + _hash(k, 2, 60) * (hl * 2 - 4)
        c.ellipse(x, y, 1.6, 1.4, ("amber", "flask", "specimen")[k % 3], 3.0)


def wheelchair(tipped):
    def draw(c, hw, hl):
        if tipped:
            c.ellipse(-3, 3, 10, 10, "black", 4.0, False)
            c.ellipse(-3, 3, 8.4, 8.4, "void", 4.4, False)
            for k in range(6):
                a = k * math.tau / 6
                c.capsule([(-3, 3), (-3 + math.cos(a) * 8.6, 3 + math.sin(a) * 8.6)], 0.5, "chrome", 5.4)
            rbox(c, -4, -hl + 2, hw - 2, 0, 2, "black", 7.0, True)
            c.capsule([(hw - 3, -2), (hw - 1, 9)], 1.0, "chrome", 6.0)
            return
        for x in (-hw + 3, hw - 3):
            c.box(x - 1.6, -9, x + 1.6, 8, "black", 7.0)
            c.box(x - 0.6, -7, x + 0.6, 6, "chrome", 8.0)
        rbox(c, -8, -7, 8, 7, 1.6, "scrub", 6.0, True)
        c.box(-8, -10, 8, -6.6, "scrub", 10.0)
        c.capsule([(-7, -hl + 1), (-7, -8)], 0.9, "chrome", 10.4)
        c.capsule([(7, -hl + 1), (7, -8)], 0.9, "chrome", 10.4)
        for x in (-4.5, 4.5):
            rbox(c, x - 2.6, 9, x + 2.6, 14, 1, "steel_dark", 3.4)
    return draw


def nightstand(c, hw, hl):
    rbox(c, -hw, -hl, hw, hl, 1, "enamel", 7.0)
    c.box(-hw + 1, hl - 2, hw - 1, hl - 1, "steel_dark", 6.6)
    c.ellipse(-2.6, -2, 2, 2, "flask", 9.0)
    c.ellipse(3, 1.4, 1.6, 1.6, "amber", 8.6)


def linen_cart(c, hw, hl):
    """2 x 2: dirty sheets in a sack on wheels."""
    _castors(c, hw, hl)
    rbox(c, -hw + 1, -hl + 1, hw - 1, hl - 1, 3, "steel", 7.0)
    rbox(c, -hw + 3, -hl + 3, hw - 3, hl - 3, 3, "sheet_blue", 7.4)
    for x, y, r, m in ((-5, -5, 6, "sheet"), (5, -3, 6, "sheet_green"), (-2, 6, 7, "sheet"), (6, 6, 4, "enamel_old")):
        c.ellipse(x, y, r, r * 0.8, m, 9.6)
    c.ellipse(-3, 5, 3, 2.6, "blood", 11.8, False)


def medical_bin(c, hw, hl):
    c.ellipse(0, 0, 6.4, 6.4, "warn_red", 8.0, False)
    c.ellipse(0, 0, 5, 5, "void", 8.4, False)
    c.ellipse(-1, 0, 3, 2.4, "sheet", 8.8)
    c.ellipse(2, 2, 1.8, 1.4, "blood", 9.4)


# --- The theatre, X-rays --------------------------------------------------------------------------------------

def operating_table(c, hw, hl):
    """3 x 5: the table under its big lamp."""
    c.ellipse(0, 6, 9, 10, "steel_dark", 3.0, False)
    rbox(c, -10, -hl + 6, 10, hl - 3, 3, "steel", 7.0)
    rbox(c, -8, -hl + 8, 8, hl - 5, 2.6, "scrub", 8.0, True)
    for side in (-1, 1):
        c.capsule([(side * 9, -12), (side * 20, -7)], 2.4, "scrub", 7.4)                                 # arms, with straps
        c.box(side * 16 - 1.4, -13, side * 16 + 1.4, -5, "strap", 9.6)
    c.box(-10, 10, 10, 13, "strap", 10.0)
    c.ellipse(0, 0, 6, 8, "blood", 9.7, False)
    c.ellipse(3, 13, 3, 6, "blood", 9.7, False)
    c.capsule([(-hw + 2, -hl + 2), (-8, -20)], 1.4, "chrome", 16.0)
    c.ellipse(-3, -20, 11, 10, "enamel", 18.0, False)
    for k in range(6):
        a = k * math.tau / 6
        c.ellipse(-3 + math.cos(a) * 6.4, -20 + math.sin(a) * 6, 2.4, 2.2, "glow_blue" if k in (1, 4) else "flask", 19.0, False)


def xray_machine(c, hw, hl):
    """4 x 5: a table, the tube on its arm over it."""
    c.box(-9, -hl + 3, 9, hl - 2, "steel_dark", 5.0)
    rbox(c, -12, -hl + 4, 12, hl - 3, 2, "enamel", 7.0)
    rbox(c, -9, -hl + 7, 9, hl - 6, 2, "black", 7.6, True)
    c.box(-hw, -9, -hw + 8, 9, "enamel_old", 12.0)
    c.box(-hw + 6, -4, 6, 4, "enamel", 14.0)
    rbox(c, -7, -8, 8, 8, 2.4, "crt", 16.0)
    c.ellipse(0, 0, 4, 4, "xray", 17.0, False)
    c.capsule([(-hw + 4, 8), (-hw + 8, 20), (-10, 28)], 1.0, "black", 6.0)
    c.box(hw - 9, hl - 15, hw, hl - 3, "crt", 9.0)
    c.box(hw - 7, hl - 6, hw - 2, hl - 4, "glow_green", 9.6)


def light_box(c, hw, hl):
    """3 x 1: X-rays on a lit pane."""
    c.box(-hw, -hl, hw, hl - 3, "steel_dark", 10.0)
    for k in range(3):
        x0 = -hw + 1.6 + k * 15.2
        c.box(x0, -hl + 1.4, x0 + 13.4, hl - 4.4, "xray", 10.6)
    c.capsule([(-15, -3), (-15, 3)], 0.8, "ice", 12.0)
    for k in range(4):
        c.capsule([(-19, -3 + k * 1.7), (-11, -3 + k * 1.7)], 0.5, "ice", 11.8)
    c.ellipse(0, -1, 3.2, 2.6, "ice", 12.0)
    c.capsule([(12, -3), (17, 2)], 1.0, "ice", 12.0)


def scanner(c, hw, hl):
    """5 x 6: a ring one is pushed into."""
    rbox(c, -10, -6, 10, hl, 3, "enamel", 7.0)
    rbox(c, -8, -4, 8, hl - 2, 2.6, "scrub", 8.0, True)
    rbox(c, -hw, -hl, hw, 0, 7, "enamel", 14.0, True)
    c.ellipse(0, -8, 15, 13, "steel_dark", 17.0, False)
    c.ellipse(0, -6, 11, 10, "void", 17.4, False)
    for k in range(9):
        a = k * math.tau / 9
        c.ellipse(math.cos(a) * 13, -8 + math.sin(a) * 11.4, 1.2, 1.2, "glow_blue", 18.0, False)
    c.box(hw - 13, -6, hw - 3, -2, "glow_green", 16.0)
    _spatter(c, -7, 6, 7, 34, 71, 10.0, 8)


# --- What was tried here --------------------------------------------------------------------------------------------

def electric_chair(c, hw, hl):
    """3 x 3: straps, a helmet, wires."""
    rbox(c, -14, -12, 14, 14, 2, "walnut", 6.0)
    rbox(c, -10, -6, 10, 11, 2, "black", 7.0, True)
    rbox(c, -11, -16, 11, -7, 2, "walnut", 12.0)
    for side in (-1, 1):
        c.box(side * 12 - 2.4, -8, side * 12 + 2.4, 12, "oak", 9.0)
        c.box(side * 12 - 3.4, 4, side * 12 + 3.4, 7, "strap", 10.4)
        c.capsule([(side * 4, -13), (side * 14, -20), (side * 21, -10)], 1.0, "copper", 10.0)
        rbox(c, side * 20 - 2.6, -11, side * 20 + 2.6, 10, 1, "steel_dark", 8.0)
        c.ellipse(side * 20, -4, 1.6, 1.6, "warn_red", 9.4, False)
        c.ellipse(side * 20, 2, 1.6, 1.6, "glow_green", 9.4, False)
    c.ellipse(0, -12, 6, 6, "copper", 15.0)
    c.ellipse(0, -12, 2, 2, "steel", 17.0)


def coil(c, hw, hl):
    """2 x 2, high: copper wound round a pillar, a ball on top."""
    rbox(c, -hw, -hl, hw, hl, 3, "steel_dark", 5.0)
    for r, m in ((12, "copper"), (10, "black"), (8.6, "copper"), (7, "black")):
        c.ellipse(0, 0, r, r, m, 8.0 + (12 - r) * 1.2, False)
    c.ellipse(0, 0, 5.6, 5.6, "chrome", 19.0)
    c.ellipse(-1.4, -1.6, 1.8, 1.6, "glow_blue", 25.0, False)


def specimen_tank(seed):
    """2 x 2, high: something floats in it."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 3, "steel_dark", 6.0)
        c.ellipse(0, 0, 13, 13, "steel", 12.0, False)
        c.ellipse(0, 0, 11, 11, ("specimen", "brine", "specimen")[seed], 12.6, False)
        body = ("powder", "meat_fat", "mattress")[seed]
        c.ellipse(1, 0, 4.6, 5.6, body, 13.0)
        c.ellipse(-1, -5, 3.4, 3.2, body, 14.0)
        c.capsule([(3, 3), (6, 7), (2, 9)], 1.1, body, 13.4)
        if seed == 2:
            c.capsule([(-3, 2), (-7, 5)], 1.1, body, 13.4)
        c.ellipse(-6, -6, 1.6, 1.2, "ice", 16.0, False)
        for k in range(4):
            a = k * math.tau / 4 + 0.8
            c.ellipse(math.cos(a) * 12, math.sin(a) * 12, 1.2, 1.2, "brass", 14.0, False)
    return draw


def mad_bench(seed):
    """4 x 2: jars, a head under glass, a saw."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 1, "enamel_old", 6.6)
        c.box(-hw + 2, -hl + 2, hw - 2, -hl + 5, "steel_dark", 9.0)
        for k in range(8):
            c.ellipse(-hw + 5 + k * 7.4, -hl + 4, 2.4, 2.4, ("specimen", "amber", "brine", "blood")[(k + seed) % 4], 11.0)
        if seed == 0:
            c.ellipse(-14, 4, 7, 7, "flask", 9.0, False)
            c.ellipse(-14, 4, 5, 4.4, "meat_fat", 10.0)                                                  # (it thinks)
            c.capsule([(-17, 3), (-14, 5), (-11, 3)], 0.7, "meat", 14.4)
            c.capsule([(-8, 4), (4, 7), (10, 2)], 0.8, "copper", 8.0)
            rbox(c, 10, -3, 24, 10, 1.4, "crt", 11.0)
            c.box(12, 7, 20, 10, "glow_green", 11.8)
        else:
            c.capsule([(-20, 6), (-2, 2)], 0.9, "chrome", 8.6)
            c.box(-26, 4, -19, 8, "walnut", 9.0)
            rbox(c, 2, -4, 16, 10, 1, "sheet", 7.6)
            c.ellipse(9, 3, 4, 3.4, "blood", 8.4, False)
            for k in range(4):
                c.capsule([(20 + k * 2.4, -2), (20 + k * 2.4, 6)], 0.6, "chrome", 8.4)
        _spatter(c, -20, -4, 20, 12, 80 + seed, 7.4, 8)
    return draw


def dials(c, hw, hl):
    """4 x 1: switches, needles in the red."""
    c.box(-hw, -hl, hw, hl - 2, "boiler_green", 11.0)
    for k in range(5):
        x = -24 + k * 12
        c.ellipse(x, -2.4, 3.6, 3.2, "enamel", 12.0, False)
        c.capsule([(x, -1.4), (x + 2 - k, -4.4)], 0.5, "warn_red", 13.4)
        c.ellipse(x - 2, 3.2, 1.2, 1.2, ("warn_red", "glow_green", "amber")[k % 3], 12.6, False)
        c.capsule([(x + 2, 4), (x + 2, 1.6)], 0.8, "copper", 13.0)


def morgue(c, hw, hl):
    """5 x 3, high: drawers, one pulled out."""
    rbox(c, -hw, -hl, hw, 2, 1, "steel", 14.0)
    for k in range(4):
        x0 = -hw + 2 + k * 19.2
        c.box(x0, -hl + 3, x0 + 17, 0, "enamel_old", 14.6)
        c.box(x0 + 6, -3, x0 + 11, -1.4, "chrome", 15.6)
    c.box(-16, 0, 0, hl, "steel_dark", 7.0)
    c.box(-14, 1, -2, hl - 2, "steel", 7.4)
    rbox(c, -13, 2, -3, hl - 3, 4, "sheet", 9.0, True)
    c.capsule([(-10, hl - 5), (-10, hl - 1)], 1.2, "meat_fat", 9.0)


# --- Waiting rooms, offices ---------------------------------------------------------------------------------------------

def reception(c, hw, hl):
    """6 x 3: a counter with a corner, one screen still on."""
    rbox(c, -hw, -hl + 6, hw, 6, 1.4, "walnut", 9.0)
    c.box(-hw + 2, -hl + 8, hw - 2, 1, "desk_pale", 7.6)
    c.box(-hw, 3, hw, 7.4, "oak", 10.6)
    for x in (-hw, hw - 14):
        rbox(c, x, -hl, x + 14, 7, 1.4, "walnut", 9.0)
        c.box(x + 2, -hl + 2, x + 12, 2, "desk_pale", 9.6)
    wh._screen(c, -14, -9, 6.5, "glow_green")
    wh._screen(c, 15, -9, 6.5, "black", False)
    c.box(-4, -13, 6, -4, "linen", 8.6)
    c.box(0.6, -13, 1.4, -4, "book_red", 9.0)
    c.ellipse(-30, 5, 2.4, 2.4, "brass", 13.0)
    rbox(c, 26, -10, 32, -3, 1, "black", 10.6)
    _spatter(c, 2, 2, 30, 7, 90, 11.4, 6)


def chairs(seed):
    """5 x 1: a row screwed to one bar; one is missing."""
    def draw(c, hw, hl):
        c.box(-hw, 1, hw, 3, "steel_dark", 3.4)
        for k in range(5):
            if k == (3, 9, 1)[seed]:
                continue
            x = -hw + 8 + k * 15.6
            paint = ("sheet_green", "plush", "sheet_blue")[seed]
            rbox(c, x - 6.4, -5, x + 6.4, hl, 2, paint, 6.0, True)
            rbox(c, x - 6.4, -hl, x + 6.4, -3.6, 1.4, paint, 10.0, True)
    return draw


def vending(c, hw, hl):
    """2 x 2, high."""
    rbox(c, -hw, -hl, hw, hl - 5, 1.4, "vend_red", 15.0)
    c.box(-hw + 1, hl - 8, hw - 1, hl - 4, "steel_dark", 13.0)
    c.box(-hw + 2.4, hl - 7.4, 5, hl - 4.6, "flask", 14.0)
    for k in range(5):
        c.box(-hw + 4 + k * 3.4, hl - 7, -hw + 6 + k * 3.4, hl - 5, ("amber", "warn_red", "drum_plastic")[k % 3], 14.6)
    c.box(8, hl - 7, 12, hl - 5, "glow_blue", 14.4)
    c.box(-10, -hl + 4, 8, -2, "enamel", 15.4)


def water_cooler(c, hw, hl):
    rbox(c, -5, -6, 5, 6, 1.4, "enamel", 8.0)
    c.ellipse(0, -1, 4.6, 4.6, "brine", 13.0)
    c.box(-3, 5, 3, 7, "steel_dark", 6.0)


def big_plant(seed):
    """2 x 2: a pot with much green, or what is left of it."""
    def draw(c, hw, hl):
        c.ellipse(0, 0, 8, 8, ("pot", "enamel_old", "pot")[seed], 6.0, False)
        c.ellipse(0, 0, 6.4, 6.4, "wood_dark", 6.4, False)
        for k in range(11 if seed != 2 else 6):
            a = k * 2.4 + seed
            long = 9 + _hash(k, seed, 95) * 5.4
            tip = (math.cos(a) * long, math.sin(a) * long)
            mid = (tip[0] * 0.55 + tip[1] * 0.12, tip[1] * 0.55 - tip[0] * 0.12)
            c.capsule([(0, 0), mid, tip], 1.6 if seed == 1 else 2.2, "leaf_dark" if seed != 2 else "straw", 8.0 + k % 4)
            if seed == 0:
                c.ellipse(tip[0] * 0.9, tip[1] * 0.9, 2.8, 2.4, "leaf", 9.6 + k % 3)
    return draw


def low_bookcase(c, hw, hl):
    """4 x 1: one looks over it."""
    c.box(-hw, -hl, hw, hl, "walnut", 8.0)
    c.box(-hw + 1.4, -1, hw - 1.4, hl - 1, "void", 8.4)
    for k in range(17):
        if _hash(k, 1, 97) < 0.16:
            continue
        x = -hw + 2 + k * 3.5
        c.box(x, 0, x + 2.8, hl - 1.4, ("book_red", "book_gold", "scrub", "drum_lid")[int(_hash(k, 2, 97) * 4)], 8.8 + _hash(k, 3, 97))
    c.box(-8, -hl + 1, 2, -2, "linen", 9.0)


def cot(c, hw, hl):
    """2 x 3: a small bed with bars, a toy in it."""
    rbox(c, -hw + 2, -hl + 1, hw - 2, hl - 1, 1.4, "enamel_old", 6.0)
    c.box(-hw + 4, -hl + 3, hw - 4, hl - 3, "sheet", 6.6)
    for k in range(7):
        y = -hl + 2 + k * (hl * 2 - 4) / 6
        for x in (-hw + 2, hw - 2):
            c.ellipse(x, y, 1.2, 1.2, "enamel", 10.0, False)
    c.ellipse(1, -3, 3.4, 3.8, "strap", 9.0)
    c.ellipse(1, -8, 2.8, 2.6, "strap", 10.0)


def torture_chair(c, hw, hl):
    """8 x 8: the big electric chair on its round stage: shackles, a cap on wires, four coils around it."""
    ring = lambda r, wide, m, z, n=56: [c.capsule([(math.cos(k * math.tau / n) * r, math.sin(k * math.tau / n) * r),
        (math.cos((k + 1) * math.tau / n) * r, math.sin((k + 1) * math.tau / n) * r)], wide, m, z) for k in range(n)]
    c.ellipse(0, 0, 60, 60, "steel_dark", 4.0, False)                                                            # the stage
    c.ellipse(0, 0, 55, 55, "stone", 5.0, False)
    for k in range(16):                                                                                          # its plates
        a = k * math.tau / 16
        c.capsule([(math.cos(a) * 30, math.sin(a) * 30), (math.cos(a) * 55, math.sin(a) * 55)], 0.5, "black", 5.3)
    ring(43, 0.5, "black", 5.3)
    c.ellipse(0, 0, 30, 30, "steel_dark", 5.6, False)
    ring(30, 1.0, "steel", 6.2)
    for k in range(24):                                                                                          # rivets
        a = (k + 0.5) * math.tau / 24
        c.ellipse(math.cos(a) * 57.5, math.sin(a) * 57.5, 1.1, 1.1, "steel", 5.6, False)
    for k in range(34):                                                                                          # what ran down from it
        a, r = 0.9 + _hash(k, 1, 190) * 1.5, 18 + _hash(k, 2, 190) * 34
        c.ellipse(math.cos(a) * r, math.sin(a) * r, 2 + _hash(k, 3, 190) * 4.5, 1.6 + _hash(k, 4, 190) * 3.6, "blood", 5.7 + k * 0.005, False)
    for sx in (-1, 1):
        for sy in (-1, 1):                                                                                       # a coil, and its cable to the cap
            x, y = sx * 38, sy * 38
            c.capsule([(x, y), (sx * 27, sy * 38 if sy < 0 else 30), (sx * 24, sy * 14 - 8), (sx * 9, -17)], 1.3, "copper", 8.0)
            c.ellipse(x, y, 9.5, 9.5, "black", 7.0, False)
            for r, m in ((8.4, "copper"), (7, "black"), (6, "copper"), (4.8, "black")):
                c.ellipse(x, y, r, r, m, 8.0 + (9 - r) * 1.2, False)
            c.ellipse(x, y, 4, 4, "chrome", 16.0)
            c.ellipse(x - 1, y - 1, 1.5, 1.4, "glow_blue", 21.0, False)
    rbox(c, -19, -14, 19, 20, 3, "wood_dark", 8.0)                                                                # the chair
    rbox(c, -14, -7, 14, 17, 2, "strap", 9.4, True)
    c.capsule([(0, -5), (0, 16)], 0.5, "black", 10.4)
    rbox(c, -17, -25, 17, -9, 3, "walnut", 14.0)
    for x in (-9, 0, 9):
        c.capsule([(x, -24), (x, -10)], 0.5, "black", 15.0)
    rbox(c, -13, 20, 13, 27, 2, "wood_dark", 7.0)                                                                 # where the feet go
    for side in (-1, 1):
        rbox(c, side * 18 - 4, -11, side * 18 + 4, 18, 2, "oak", 12.0)
        for y in (-3, 10):                                                                                       # shackles
            c.box(side * 18 - 5, y - 2, side * 18 + 5, y + 2, "steel", 13.6)
            c.ellipse(side * 18, y, 1.2, 1.2, "black", 14.6, False)
        c.box(side * 7 - 4, 22, side * 7 + 4, 25, "steel", 9.0)
    c.box(-14, 2, 14, 5, "strap", 11.0)                                                                         # the belt
    c.box(-2.4, 1, 2.4, 6, "chrome", 12.0)
    c.ellipse(4, 11, 6, 4, "blood", 10.6, False)
    c.ellipse(-5, -3, 3.4, 2.6, "blood", 10.6, False)
    c.ellipse(0, -16, 9, 9, "copper", 17.0)                                                                       # the cap
    c.ellipse(0, -16, 5.4, 5.4, "steel", 21.0)
    c.ellipse(0, -16, 2, 2, "glow_blue", 25.0, False)


# --- Broken things -----------------------------------------------------------------------------------------------------------

def rubble(seed):
    """Plaster, laths and bricks that came down."""
    def draw(c, hw, hl):
        for k in range(int(hw * hl / 9)):
            a, r = _hash(k, 1, 100 + seed) * math.tau, _hash(k, 2, 100 + seed) ** 0.6
            x, y = math.cos(a) * r * (hw - 5), math.sin(a) * r * (hl - 5)
            s = 2 + _hash(k, 3, 100 + seed) * 4.4
            top = 3 + (1 - r) * 6 + _hash(k, 4, 100 + seed) * 2
            if _hash(k, 5, 100 + seed) < 0.35:
                c.box(x - s, y - s * 0.55, x + s, y + s * 0.55, "rubble_brick", top)
            else:
                c.triangle((x - s, y + s * 0.6), (x + s, y + s * 0.4), (x - s * 0.2, y - s), "plaster_bit", top)
        for k in range(3):
            a = _hash(k, 6, 100 + seed) * math.tau
            c.capsule([(-math.cos(a) * hw * 0.7, -math.sin(a) * hl * 0.7), (math.cos(a) * hw * 0.8, math.sin(a) * hl * 0.8)], 1.3, "wood_dark", 9.0 + k)
    return draw


def desk_broken(c, hw, hl):
    """3 x 2: two legs gone, its drawers out."""
    c.triangle((-hw, -hl + 2), (hw - 6, -hl), (-hw + 4, hl - 4), "desk_pale", 7.0)
    c.triangle((hw - 6, -hl), (hw - 2, hl - 7), (-hw + 4, hl - 4), "desk_pale", 5.0)
    c.capsule([(-6, -hl + 3), (2, 0), (-1, hl - 6)], 0.7, "black", 8.0)
    rbox(c, 4, 2, 15, hl, 1, "walnut", 5.6)
    c.box(6, 4, 13, hl - 2, "linen", 6.2)


# --- Flat things --------------------------------------------------------------------------------------------------------------------

def _broken_floor(w, h, seed):
    """Tiles cracked and gone: the screed under them, bits of them round it."""
    def make():
        def at(x, y):
            d = wh._blot(x // 8 * 8 + 4, y // 8 * 8 + 4, w, h, seed, 0.6) + (_hash(x // 8, y // 8, 110 + seed) - 0.5) * 0.3
            crack = abs(_noise(x, y, 111 + seed, 32) - 0.5) < 0.03
            if d > 0:
                if (x % 8 == 0 or y % 8 == 0) and d < 0.2:
                    return (30, 29, 27, 235)
                v = 50 + _noise(x, y, 112 + seed, 64) * 20
                return (v + 6, v + 2, v - 4, 235)
            if d > -0.34 and crack:
                return (24, 24, 24, 200)
            if d > -0.3 and _hash(x // 3, y // 3, 113 + seed) > 0.93:
                return (150, 152, 142, 235) if (x + y) % 3 else (96, 98, 92, 235)
            return None
        return wh._paint(w, h, at)
    return make


def _claws(seed):
    """Four deep scratches side by side, twice."""
    def make():
        def at(x, y):
            for n in range(2):
                a = 0.5 + seed * 0.7 + n * 0.5
                cx, cy = 18 + n * 14, 16 + n * 12
                u, v = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a) + ((x - cx) / 14) ** 2 * 1.6
                for k in range(4):
                    off = abs(v - (k - 1.5) * 4.2)
                    reach = 13 - abs(k - 1.5) * 2.4
                    if abs(u) < reach and off < 1.3 * (1 - (abs(u) / reach) ** 2) + 0.35:
                        return (14, 12, 12, 230) if off < 0.8 else (112, 106, 96, 170)
            return None
        return wh._paint(48, 48, at)
    return make


def _handprints(seed):
    """Somebody held on here, and was pulled away."""
    def make():
        def at(x, y):
            for n in range(2):
                cx, cy = 11 + n * 15, 12 + n * 5 + seed * 2
                px, py = x - cx, y - cy
                palm = math.hypot(px / 4.2, py / 4.6) < 1
                finger = any(math.hypot((px - (k - 1.5) * 2.7) / 1.1, (py + 7.4 - abs(k - 1.4)) / 3.4) < 1 for k in range(4))
                thumb = math.hypot((px - (5 if n else -5)) / 2.2, (py + 0.4) / 1.4) < 1
                smear = abs(px) < 4 and 0 < py < 26 and _noise(x, y // 6, 120 + seed, 16) > 0.35 + py / 44
                if palm or finger or thumb or smear:
                    return (88, 12, 16, 220 if not smear else 150)
            return None
        return wh._paint(40, 48, at)
    return make


def _splash(seed):
    """Blood thrown across the floor."""
    def make():
        def at(x, y):
            for k in range(26):
                r = 7 * (1 - k / 30) * (0.4 + _hash(k, 1, 130 + seed) * 0.7)
                t = _hash(k, 2, 130 + seed)
                cx, cy = 14 + t * 48, 24 + (_hash(k, 3, 130 + seed) - 0.5) * (10 + t * 30)
                if math.hypot((x - cx) / (1 + t), y - cy) < r:
                    return (74 + _noise(x, y, 131, 32) * 22, 11, 15, 212)
            return None
        return wh._paint(72, 48, at)
    return make


def _glass():
    def at(x, y):
        for k in range(26):
            cx, cy = 3 + _hash(k, 1, 140) * 42, 3 + _hash(k, 2, 140) * 26
            a, s = _hash(k, 3, 140) * 3, 1 + _hash(k, 4, 140) * 2.4
            u, v = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
            if abs(u) < s and abs(v) < (s - abs(u)) * 0.7 + 0.2:
                return (206, 226, 228, 230) if u < 0 else (120, 146, 150, 210)
        return None
    return wh._paint(48, 32, at)


def _syringes():
    def at(x, y):
        for k in range(5):
            a = _hash(k, 1, 150) * 3.1
            cx, cy = 6 + _hash(k, 2, 150) * 20, 5 + _hash(k, 3, 150) * 20
            u, v = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
            if abs(v) < 1.2 and -4 < u < 3:
                return (120, 180, 176, 235) if u < 0 else (222, 226, 220, 240)
            if abs(v) < 0.5 and 3 <= u < 7:
                return (180, 186, 190, 230)
            if abs(v) < 2 and -5.2 < u <= -4:
                return (222, 226, 220, 240)
        return None
    return wh._paint(32, 32, at)


def _plaster(seed):
    """Paint and plaster flaked off the ceiling."""
    def make():
        def at(x, y):
            for k in range(34):
                cx, cy = 32 + (_hash(k, 1, 160 + seed) - 0.5) * 56, 24 + (_hash(k, 2, 160 + seed) - 0.5) * 40
                s = 1 + _hash(k, 3, 160 + seed) * 3.4
                if abs(x - cx) + abs(y - cy) * 1.3 < s:
                    return ((172, 170, 152, 240), (142, 158, 146, 240), (118, 116, 104, 240))[k % 3] if y <= cy else (84, 84, 76, 230)
            return (168, 164, 150, 40) if wh._blot(x, y, 64, 48, seed) > 0.2 and _hash(x, y, 161) > 0.6 else None
        return wh._paint(64, 48, at)
    return make


def _double_door():
    """7 x 3 cells: two leaves standing open outwards (to the north)."""
    def at(x, y):
        for side in (0, 1):
            u = x if side == 0 else 111 - x
            if 2 <= u < 8:
                if y < 2 or y > 45 or u in (2, 7):
                    return (30, 34, 34, 255)
                if 10 < y < 24:
                    return (120, 158, 164, 255) if (y + u) % 7 else (196, 220, 222, 255)
                if 33 < y < 40 and u in (6,):
                    return (190, 194, 196, 255)
                return (74, 104, 96, 255) if _noise(x, y, 170, 32) < 0.7 else (54, 74, 68, 255)
        return (24, 26, 26, 90) if y > 40 else None
    return wh._paint(112, 48, at)


GLYPHS = {"A": ("010", "101", "111", "101", "101"), "B": ("110", "101", "110", "101", "110"), "C": ("011", "100", "100", "100", "011"), "D": ("110", "101", "101", "101", "110"),
          "E": ("111", "100", "110", "100", "111"), "G": ("011", "100", "101", "101", "011"), "H": ("101", "101", "111", "101", "101"), "I": ("1", "1", "1", "1", "1"),
          "F": ("111", "100", "110", "100", "100"), "K": ("101", "101", "110", "101", "101"), "L": ("100", "100", "100", "100", "111"), "M": ("10001", "11011", "10101", "10001", "10001"), "N": ("1001", "1101", "1011", "1001", "1001"),
          "O": ("010", "101", "101", "101", "010"), "P": ("110", "101", "110", "100", "100"), "R": ("110", "101", "110", "101", "101"), "S": ("011", "100", "010", "001", "110"),
          "T": ("111", "010", "010", "010", "010"), "U": ("101", "101", "101", "101", "111"), "W": ("10001", "10001", "10101", "11011", "10001"), "X": ("101", "101", "010", "101", "101"),
          "Y": ("101", "101", "010", "010", "010"), "-": ("00", "00", "11", "00", "00"), "?": ("110", "001", "010", "000", "010"), " ": ("00",) * 5}
SIGNS = {"ward": "WARD", "surgery": "SURGERY", "xray": "X-RAY", "lab": "LAB", "office": "OFFICES", "library": "LIBRARY", "showers": "SHOWERS", "exit": "EXIT", "waiting": "WAITING", "morgue": "MORGUE",
         "pharmacy": "DRUGS", "therapy": "THERAPY"}


def sign(text, paint):
    """A board on the wall, its foot to the north side of a corridor: 3 cells wide at most, half a cell deep."""
    def make():
        width = sum(len(GLYPHS.get(g, GLYPHS["-"])[0]) + 1 for g in text) - 1
        dots = {}
        at_x = (48 - width) // 2
        for g in text:
            rows = GLYPHS.get(g, GLYPHS["-"])
            for j, row in enumerate(rows):
                for i, bit in enumerate(row):
                    if bit == "1":
                        dots[(at_x + i, 4 + j)] = True
            at_x += len(rows[0]) + 1
        left, right = (48 - width) // 2 - 4, (48 + width) // 2 + 3
        def at(x, y):
            if not left <= x <= right or y > 13:
                return None
            if y > 11:
                return (8, 8, 10, 90)
            if x in (left, right) or y in (0, 11):
                return (22, 24, 24, 255)
            if (x, y) in dots:
                return (232, 232, 214, 255)
            worn = _noise(x, y, 180 + len(text), 16) > 0.8
            return tuple(v - (24 if worn else 0) for v in paint) + (255,)
        return wh._paint(48, 16, at)
    return make


# --- Floors and walls -------------------------------------------------------------------------------------------------------------------

def ward_tiles(x, y):
    """The corridors: large pale tiles, every other one mint, all of them dirty and some cracked."""
    joint = x % 16 == 0 or y % 16 == 0
    n = _hash(x // 16, y // 16, 200)
    crack = (x // 16, y // 16) == (1, 0) and abs((x % 16) - 8 + ((y % 16) - 8) * (0.7 if n > 0.9 else -0.5) + math.sin(y) * 1.2) < 0.7
    v = 60 if joint else 46 if crack else 104 + ins._grain(x, y, 201, 9) - (14 if _noise(x // 4, y // 4, 202, 16) > 0.72 else 0) + (n - 0.5) * 9
    mint = (x // 16 + y // 16) % 2 == 0 and not joint
    return (v - 14, v + 1, v - 7) if mint else (v - 1, v, v - 9)


def ward_lino(x, y):
    """The rooms: green linoleum in sheets, worn through to brown."""
    worn = _noise(x // 3, y // 3, 205, 21) > 0.8
    v = 64 if x % 64 == 0 else 86 + ins._grain(x, y, 206, 10) + ins._grain(x // 8, y // 8, 207, 8)
    return (v + 2, v - 8, v - 20) if worn else (v - 18, v + 2, v - 8)


def surgery_tiles(x, y):
    joint = x % 8 == 0 or y % 8 == 0
    old = _noise(x // 4, y // 4, 210, 16)
    v = 76 if joint else 128 + ins._grain(x // 8, y // 8, 211, 12) + ins._grain(x, y, 212, 5) - (20 if old > 0.8 else 0)
    return (v - 16, v - 3, v - 3) if old <= 0.8 else (v - 4, v - 8, v - 18)


def plush_carpet(x, y):
    """The offices: a dark red carpet with a small pattern, trodden bare in places."""
    figure = (x % 16 - 8) ** 2 + (y % 16 - 8) ** 2 in (4, 5, 8, 9, 10, 25, 26)
    bare = _noise(x // 4, y // 4, 215, 16) > 0.82
    v = 66 + ins._grain(x, y, 216, 10)
    if bare:
        return (v - 2, v - 16, v - 22)
    return (v + 26, v - 2, v - 26) if figure else (v + 6, v - 34, v - 30)


FLOORS = {"ward_tiles": ward_tiles, "ward_lino": ward_lino, "surgery_tiles": surgery_tiles, "plush_carpet": plush_carpet}


def _wall(name):
    def at(x, y):
        rim = y in (0, 15)
        if name == "wall_plush":                                                                          # panels of dark wood
            return ("wood_dark", 1) if x % 16 in (0, 15) or y in (4, 11) else ("walnut", 3 if rim else 5)
        if name == "wall_surgery":
            return ("office_grey", 1) if x % 8 == 0 or y == 8 else ("sheet_green" if y in (3, 4, 11, 12) else "porcelain", 3 if rim else 5)
        gone = _n(x, y, 221, 10, (LONG, 16)) * 0.7 + _n(x, y, 222, 4, (LONG, 16)) * 0.3                       # wall_ward: the paint comes off
        if gone > 0.66:
            return ("rubble_brick", 3)
        if gone > 0.61:
            return ("enamel_old", 4)
        return ("enamel_old" if y in (4, 11) else "enamel", 3 if rim else 5)
    return at


WALLS = ("wall_ward", "wall_surgery", "wall_plush")
LONG = 160 ## Pixels along the wall until the flaking of wall_ward repeats.


def _long_wall(at):
    """As farm.look(), for a pattern of LONG pixels."""
    height, material = np.zeros((16, LONG)), [[None] * LONG for _ in range(16)]
    for y in range(16):
        for x in range(LONG):
            name, bump = at(x, y)
            height[y, x], material[y][x] = 14.0 + bump, name
    return Image.fromarray(ms.shade(height, material))


# --- The edge of the indoor maps --------------------------------------------------------------------------------------------------------------

EDGE = (384, 96) ## Pixels along the wall and up it.


def edge(make):
    """The inside of the outer wall as one sees it from above, its foot at the top of the picture (row 0
    meets the floor) and rising downwards: EDGE. The shader lets it end in the dark."""
    w, h = EDGE
    out = np.zeros((h, w, 3), dtype=np.uint8)
    for y in range(h):
        for x in range(w):
            r, g, b = make(x, y)
            if y < 7:                                                                                      # skirting, the dirt in the corner
                r, g, b = r * 0.55, g * 0.55, b * 0.55
            if y in (7, 8) or y == 0:
                r, g, b = 16, 16, 18
            out[y, x] = [int(max(0, min(255, v))) for v in (r, g, b)]
    return Image.fromarray(out)


def _n(x, y, seed, size, period=(384, 96)):
    """Smooth noise that repeats along the wall."""
    px = max(period[0] // size, 1)
    gx, gy = x / size, y / size
    x0, y0 = int(gx), int(gy)
    fx, fy = gx - x0, gy - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    at = lambda i, j: _hash(i % px, j, seed)
    return (at(x0, y0) * (1 - fx) + at(x0 + 1, y0) * fx) * (1 - fy) + (at(x0, y0 + 1) * (1 - fx) + at(x0 + 1, y0 + 1) * fx) * fy


def _bricks(x, y, tone, joint, w=16, h=8, seed=230):
    row = y // h
    if y % h == 0 or (x + (w // 2 if row % 2 else 0)) % w == 0:
        return joint
    v = (_hash((x + (w // 2 if row % 2 else 0)) // w % (EDGE[0] // w), row, seed) - 0.5) * 18 + (_hash(x, y, seed + 1) - 0.5) * 8
    return tuple(t + v for t in tone)


def _window(x, y, at, wide, low, high, bars, frame):
    """A window into the night, or None beside it."""
    if not (at <= x < at + wide and low <= y < high):
        return None
    u, v = x - at, y - low
    if u < 3 or u >= wide - 3 or v < 3 or v >= high - low - 3 or abs(u - wide // 2) < 1 or v == (high - low) // 2:
        return tuple(f * (0.7 + 0.5 * _hash(x, y, 240)) for f in frame)
    if bars and u % 6 == 0:
        return (30, 32, 34)
    if _n(x, y, 241 + at, 9) > 0.66 and _hash(at, 1, 242) > 0.3:                                              # broken out
        return (7, 9, 15)
    shine = (u + v) % 23 < 3
    moon = 26 * max(0.0, 1 - v / (high - low))
    return (46 + shine * 40, 62 + shine * 44 + moon * 0.4, 86 + shine * 44 + moon)


def edge_hospital(x, y):
    """Mint below, cream above; the plaster runs down and falls off the bricks, windows with bars."""
    pane = _window(x, y, 34, 54, 30, 78, True, (150, 152, 138)) or _window(x, y, 168, 40, 30, 78, False, (150, 152, 138)) or _window(x, y, 292, 54, 30, 78, True, (150, 152, 138))
    if pane:
        return pane
    fall = _n(x, y, 250, 24) * 0.65 + _n(x, y, 251, 8) * 0.35
    if fall > 0.66:
        return _bricks(x, y, (112, 66, 54), (66, 60, 54))
    if fall > 0.625:
        return (60, 58, 52)
    run = _n(x, 0, 252, 6) > 0.62 and y < 90 * _n(x, 0, 253, 6) + 12                                          # what ran down it
    line = 25 < y < 29
    v = (_hash(x, y, 254) - 0.5) * 7 + (_n(x, y, 255, 16) - 0.5) * 26
    tone = (58, 70, 64) if line else (94, 122, 108) if y <= 25 else (156, 152, 128)
    if run:
        tone = tuple(t * 0.74 for t in tone)
    if _n(x, y, 256, 32) > 0.72 and y > 40:                                                                    # mould
        tone = (tone[0] * 0.6, tone[1] * 0.68, tone[2] * 0.6)
    if 292 > x > 226 and 48 < y < 62 and fall < 0.6 and _n(x, y * 3, 257, 8) > 0.5 and (x + y) % 9 < 3:        # clawed
        return (52, 46, 42)
    return tuple(t + v for t in tone)


def edge_warehouse(x, y):
    """The wall of a cellar: bare concrete with the marks of its boards, damp, a pipe along it."""
    if 40 <= y < 46:
        return (92 - abs(y - 42) * 16, 56 - abs(y - 42) * 9, 44 - abs(y - 42) * 8) if x % 96 > 5 else (54, 54, 58)
    joint = x % 128 == 0 or y % 32 == 0
    hole = (x % 128 - 20) ** 2 + (y % 32 - 16) ** 2 < 7 or (x % 128 - 108) ** 2 + (y % 32 - 16) ** 2 < 7
    v = 40 if joint or hole else 84 + (_n(x, y, 260, 16) - 0.5) * 34 + (_hash(x, y, 261) - 0.5) * 8 - (10 if y % 8 == 0 else 0)
    if _n(x, 0, 262, 12) > 0.6 and y < 90 * _n(x, 0, 263, 12):
        v *= 0.72
    if abs(_n(x, y, 264, 24) - 0.5) < 0.012:
        v = 34
    return (v, v, v + 4)


def edge_laboratory(x, y):
    seam = x % 48 in (0, 1) or y in (46, 47)
    if 20 < y < 24:
        return (40, 96, 110)
    v = 70 if seam else 142 + (_n(x, y, 270, 24) - 0.5) * 20 + (_hash(x, y, 271) - 0.5) * 5
    return _window(x, y, 148, 88, 34, 70, False, (96, 104, 110)) or (v - 12, v - 2, v)


def edge_garage(x, y):
    if 20 < y < 34:
        return (170, 134, 36) if (x + y) // 12 % 2 else (32, 32, 34)
    v = 78 + (_n(x, y, 275, 20) - 0.5) * 30 + (_hash(x, y, 276) - 0.5) * 8 - (30 if x % 64 == 0 else 0)
    return (v, v, v - 2)


def edge_apartments(x, y):
    pane = _window(x, y, 60, 46, 32, 80, False, (92, 66, 44)) or _window(x, y, 298, 46, 32, 80, False, (92, 66, 44))
    if pane:
        return pane
    if y < 24:                                                                                                # panels, wallpaper over them
        return (52, 34, 24) if x % 24 in (0, 23) or y in (11, 22, 23) else (90, 60, 40)
    if _n(x, y, 281, 20) > 0.76:
        return (122, 114, 98)
    v = (_hash(x, y, 280) - 0.5) * 6
    return (112 + v, 88 + v, 66 + v) if x % 16 < 7 else (96 + v, 74 + v, 58 + v)


def edge_school(x, y):
    pane = _window(x, y, 24, 72, 34, 84, False, (150, 146, 130)) or _window(x, y, 284, 72, 34, 84, False, (150, 146, 130))
    if pane:
        return pane
    if 130 < x < 190 and 32 < y < 66:                                                                          # a notice board
        if x in (131, 189) or y in (33, 65):
            return (88, 60, 34)
        return (196, 192, 178) if (x // 12 + y // 14) % 3 == 0 and x % 12 > 1 and y % 14 > 1 else (134, 100, 64)
    return _bricks(x, y, (134, 88, 62) if y > 24 else (74, 100, 92), (82, 74, 64), 16, 8, 285)


def edge_prison(x, y):
    pane = _window(x, y, 80, 30, 52, 76, True, (70, 72, 70)) or _window(x, y, 272, 30, 52, 76, True, (70, 72, 70))
    return pane or _bricks(x, y, (92, 98, 94), (50, 54, 54), 32, 16, 290)


def edge_yard(x, y):
    """Outside: an old brick wall under the night, ivy on it."""
    ivy = _n(x, y, 295, 14) * 0.6 + _n(x, y, 296, 6) * 0.4
    if ivy > 0.6:
        v = _hash(x // 2, y // 2, 297) * 26
        return (24 + v * 0.7, 44 + v, 26 + v * 0.6)
    return _bricks(x, y, (92, 58, 50), (50, 46, 44), 16, 8, 298)


def edge_suburb(x, y):
    """The high brick wall around the estate: pillars, ivy, old posters, a rusty iron gate for the carts."""
    bay, u = x // 128, x % 128
    pillar = u % 64 < 10
    if y < 9:                                                                  # its footing of concrete
        v = 78 + (_n(x, y, 300, 9) - 0.5) * 26 - (24 if y == 8 else 0)
        return (v, v, v - 2)
    ivy = _n(x, y, 301, 13) * 0.6 + _n(x, y, 302, 5) * 0.4 + (0.1 if _n(x, 0, 303, 26) > 0.55 else -0.1)
    if ivy > 0.62:
        v = _hash(x // 2, y // 2, 304) * 34
        return (26 + v * 0.7, 48 + v, 26 + v * 0.5)
    if bay == 1 and 14 <= u < 60 and y < 78:                                   # the gate, shut for good
        if u in (14, 15, 58, 59) or y >= 75 or u in (36, 37):
            return (44, 40, 40)
        rust = (_n(x, y, 305, 7) - 0.5) * 40
        rib = u % 5 == 0 or y in (30, 31, 54, 55)
        return (62 + rust, 52 + rust * 0.5, 48 + rust * 0.3) if rib else (84 + rust, 66 + rust * 0.5, 56 + rust * 0.3)
    for at, low, tone, seed in ((212, 24, (176, 164, 132), 306), (104, 30, (150, 146, 140), 307)):
        a, b = x - at, y - low
        if 0 <= a < 15 and 0 <= b < 20 and not (a + 20 - b < 5 + bay * 2) and _n(x, y, seed, 4) < 0.86:     # a mouse is missing
            if 4 <= a < 11 and 8 <= b < 15:
                return (70, 62, 58)
            return tuple(t * (0.55 if b in (3, 5) and 2 <= a < 13 else 1.0) for t in tone)
    c = _bricks(x, y, (112, 66, 54), (62, 54, 50), 16, 8, 308)
    if pillar:
        c = _bricks(x + 3, y, (128, 80, 64), (70, 60, 54), 10, 8, 309)
        return tuple(t * (1.12 if u % 64 < 2 else 0.62 if u % 64 == 9 else 1.0) for t in c)
    return tuple(t * (0.7 if u % 64 < 13 else 1.0) * (0.86 if _n(x, y, 310, 20) > 0.62 else 1.0) for t in c)


# --- The wood around the forest (EdgeWoods) ------------------------------------------------------------------------------------------------

WOOD = (48, 96)


def _trunk(seed, thick, tone, bend=0.0, moss=0.62, white=False, forks=0):
    """A tree, its foot in row 0: roots, bark, moss on one side, broken branches."""
    def at(x, y):
        mid = 24 + bend * (y / 96.0) ** 1.5 * 14 + (_n(seed * 50, y, 340, 26) - 0.5) * 5
        half = thick * (1.0 - y / 300.0) / 2 + max(0.0, 12 - y) ** 1.5 * 0.13
        if y < 9:                                                              # roots
            half += 2.2 * (_n(x, 0, 341 + seed, 3) - 0.4)
        a = (x + 0.5 - mid) / max(half, 0.5)
        if y < 5 * a * a and abs(a) < 1:                                       # (it is round, and so is its foot)
            return None
        if -1 <= a < 1:
            v = 1.14 - 0.52 * abs(a + 0.3) - (0.25 if a > 0.7 else 0)
            v *= 0.74 if _n(x * 3 + seed * 31, y * 0.45, 342, 4) > 0.58 else 1.0
            if white:
                v = 1.05 - 0.3 * abs(a + 0.3)
                if _n(x, y * 2.4, 343 + seed, 5) > 0.72 or y < 8 and _hash(x, y, 344) > 0.4:
                    return (46, 42, 40)
            elif a < 0.15 and _n(x, y, 345 + seed, 9) + max(0, 20 - y) * 0.012 > moss:
                return tuple(t * v for t in (66, 92, 48))
            return tuple(t * v for t in tone)
        side = 1 if a > 0 else -1
        for k in range(forks):                                                 # bare branches
            root, long = 34 + k * 15 + int(_hash(seed, k, 346) * 8), 9 + _hash(seed, k, 347) * 9
            out = abs(x + 0.5 - mid) - half
            if side == (1 if (k + seed) % 2 else -1) and 0 <= out < long and abs(y - root - out * 0.75) < 1.7 - out / long:
                return tuple(t * 0.8 for t in tone)
        return None
    return at


# Things that are no pillars are piles of flat slices, each seen straight from above (EdgeWoods.PILES): so they
# have a body, and never turn. A slice lies in the first 48 rows of its column.

def _slice(seed, tone, rough, spikes=0, fleck=None, grain=0.4):
    """One slice: a round patch with a rough or a spiky rim, light from the top left, dark at the rim."""
    def at(x, y):
        if y >= 48:
            return None
        u, v = x + 0.5 - 24, y + 0.5 - 24
        far, turn = math.hypot(u, v), math.atan2(v, u) / math.tau + 0.5
        if spikes:
            tip = abs((turn * spikes + _hash(int(turn * spikes), seed, 350) * 0.3) % 1.0 - 0.5) * 2
            rim = 22 * (0.98 - 0.42 * tip)
        else:
            k = turn * 12
            i, w = int(k), k - int(k)
            w = w * w * (3 - 2 * w)
            rim = 21 * (1 - rough * (_hash(i % 12, seed, 351) * (1 - w) + _hash((i + 1) % 12, seed, 351) * w))
        if far > rim:
            return None
        if fleck and _hash(x // 2, y // 2, 352 + seed) > 0.988 and far < rim - 3:
            return fleck
        light = 0.86 + grain * (_hash(x // 2, y // 2, 353 + seed) - 0.5) - (u + v) * 0.008 - (0.32 if far > rim - 1.6 else 0)
        if spikes:
            light += 0.14 * (1 if int(turn * spikes * 2) % 2 else -1)
        return tuple(c * light for c in tone)
    return at


_BARK = (104, 76, 54)
WOODS = [_trunk(1, 13, _BARK), _trunk(2, 12, (96, 74, 58), 0.4), _trunk(3, 8, (92, 66, 50), -0.2, moss=0.7),
         _trunk(4, 8, (196, 190, 176), 0.3, white=True, forks=2), _trunk(5, 17, (92, 80, 66), -0.25, moss=0.5, forks=3),
         _trunk(6, 9, (92, 88, 86), 0.5, moss=0.8, forks=4),
         _slice(1, (38, 82, 56), 0, spikes=13), _slice(2, (34, 74, 52), 0, spikes=11), _slice(3, (44, 78, 44), 0.3, fleck=(136, 44, 46)), _slice(4, (50, 76, 40), 0.38),
         _slice(5, (84, 86, 92), 0.3, grain=0.16), _slice(6, (60, 82, 50), 0.34, grain=0.3)]


def woods():
    """All that stands there, side by side, the feet at the top as in the walls."""
    w, h = WOOD
    out = np.zeros((h, w * len(WOODS), 4), dtype=np.uint8)
    for k, make in enumerate(WOODS):
        for y in range(h):
            for x in range(1, w - 1):
                c = make(x, y)
                if c is not None:
                    dim = 0.6 if y < 3 and k < 6 else 1.0
                    out[y, k * w + x] = [int(max(0, min(255, v * dim))) for v in c] + [255]
        if k >= 6:
            continue
        block = out[:, k * w:(k + 1) * w]                                      # a dark outline, so that one stands out from the next
        solid = block[..., 3] > 0
        near = np.zeros_like(solid)
        near[1:] |= solid[:-1]; near[:-1] |= solid[1:]; near[:, 1:] |= solid[:, :-1]; near[:, :-1] |= solid[:, 1:]
        block[near & ~solid] = (12, 14, 16, 255)
    return Image.fromarray(out)


def edge_farm(x, y):
    """The back of the great barn's yard: weathered boards on a footing of field stones, a barn door, tools, straw."""
    bay, u = x // 128, x % 128
    if y < 17:
        a, b = (x + (y // 8 % 2) * 7) % 14, y % 8
        if a == 0 or b == 0 or (a in (1, 13) and b in (1, 7)):
            return (48, 44, 40)
        v = _hash((x + (y // 8 % 2) * 7) // 14 % 28, y // 8, 321) * 36 + (12 if b > 5 else 0) + (_hash(x, y, 322) - 0.5) * 8
        straw = _n(x, y, 323, 5) > 0.66 and y < 7
        return (150, 124, 62) if straw else (86 + v, 82 + v, 76 + v)
    door = bay == 1 and 28 <= u < 100 and y < 82
    if door:
        half, b = (u - 28) % 36, y - 17
        rim = half < 4 or half > 31 or b < 4 or b > 60 or abs(b - 32) < 2
        cross = abs(half - 4 - (b % 32) * 27 / 32) < 2.2
        grain = (_hash(half // 5, bay, 324) - 0.5) * 16 + (_n(x * 3, y * 0.6, 325, 5) - 0.5) * 16
        if half in (0, 35):
            return (26, 20, 20)
        if rim or cross:
            return (150 + grain, 140 + grain, 122 + grain)
        return (70, 26, 24) if half % 6 == 0 else (120 + grain, 46 + grain * 0.5, 38 + grain * 0.4)
    beam = u % 64 < 6 or 50 <= y < 55
    if bay != 1 and 84 <= u < 88 and 22 <= y < 50:                             # a pitchfork left leaning, a horseshoe
        return (156, 120, 74) if u < 86 else (112, 84, 52)
    if bay != 1 and 80 <= u < 92 and 55 <= y < 66 and (y < 57 or u in (80, 81, 85, 86, 90, 91)):
        return (120, 122, 128)
    shoe = (u - 32) ** 2 / 20.0 + (y - 40) ** 2 / 26.0
    if bay == 2 and 0.5 < shoe < 1.3 and y > 36:
        return (118, 112, 112)
    grain = (_n(x * 3, y * 0.4, 326, 6) - 0.5) * 26 + (_hash(x // 8, y // 60, 327) - 0.5) * 26
    if beam:
        edge_line = u % 64 == 5 or y == 50
        return tuple(t + grain * 0.5 - (34 if edge_line else 0) for t in (106, 82, 58))
    if x % 8 == 0 or _hash(x // 8, y // 40, 328) > 0.93:
        return (24, 20, 20)                                                    # gaps, a board that is gone
    if y % 40 in (24, 25) and x % 8 in (2, 5):
        return (54, 48, 46)
    return (112 + grain, 98 + grain, 82 + grain)


def edge_cellar(x, y):
    """A cellar under a house: rough stones, damp climbing up them."""
    row = y // 12
    shift = int(_hash(row, 0, 329) * 24)
    a, b = (x + shift) % 24, y % 12
    cut = 10 + int(_hash((x + shift) // 24, row, 330) * 8)
    if b == 0 or a in (0, cut):
        return (36, 34, 36)
    v = _hash(((x + shift) // 24 % 16) * 2 + (a > cut), row, 331) * 26 + (_n(x, y, 332, 5) - 0.5) * 16 + (9 if b > 9 else 0)
    if y < 34 * _n(x, 0, 333, 16):
        return (48 + v * 0.7, 58 + v * 0.7, 50 + v * 0.7)
    return (74 + v, 70 + v, 68 + v)


EDGES = {"suburb": edge_suburb, "farm": edge_farm, "cellar": edge_cellar, "hospital": edge_hospital, "warehouse": edge_warehouse, "laboratory": edge_laboratory, "garage": edge_garage, "apartments": edge_apartments,
         "school": edge_school, "prison": edge_prison, "yard": edge_yard}


# name: (cells across and deep, how it is drawn, "" / "tall": no looking over it / "shaped")
THINGS = {
    "bed_tipped": ((3, 4), bed_tipped, "shaped"), "old_mattress": ((2, 3), mattress, ""), "iv_stand": ((1, 1), iv_stand, "box"), "heart_monitor": ((1, 1), monitor, ""),
    "cabinet_fallen": ((4, 2), cabinet_fallen, "shaped"), "wheelchair": ((2, 2), wheelchair(False), ""), "wheelchair_tipped": ((2, 2), wheelchair(True), "shaped"),
    "ward_nightstand": ((1, 1), nightstand, ""), "linen_cart": ((2, 2), linen_cart, ""), "medical_bin": ((1, 1), medical_bin, ""),
    "operating_table": ((3, 5), operating_table, "shaped"), "xray_machine": ((4, 5), xray_machine, "shaped"), "light_box": ((3, 1), light_box, ""), "scanner": ((5, 6), scanner, "shaped"),
    "electric_chair": ((3, 3), electric_chair, "shaped"), "tesla_coil": ((2, 2), coil, "tall"), "dials": ((4, 1), dials, ""), "morgue_drawers": ((5, 3), morgue, "shaped"),
    "reception_desk": ((6, 3), reception, "shaped"), "vending_machine": ((2, 2), vending, "tall"), "water_cooler": ((1, 1), water_cooler, ""), "low_bookcase": ((4, 1), low_bookcase, ""),
    "torture_chair": ((8, 8), torture_chair, "shaped"), "cot": ((2, 3), cot, "box"), "desk_broken": ((3, 2), desk_broken, "shaped"),
    "rubble": ((2, 2), rubble(0), "shaped"), "rubble_2": ((2, 2), rubble(4), "shaped"), "rubble_big": ((4, 3), rubble(8), "shaped"),
}


def _versions(name, cells, how, makes):
    """As in warehouse_sprites.py (MapGenerator.VARIED)."""
    for k, make in enumerate(makes):
        THINGS[name if k == 0 else "%s_%d" % (name, k + 1)] = (cells, make, how)


_versions("hospital_bed", (2, 4), "", [bed(k) for k in range(6)])
_versions("gurney", (2, 4), "", [gurney(k) for k in range(3)])
_versions("ward_screen", (4, 1), "tall", [screen(k) for k in range(3)])
_versions("instrument_trolley", (2, 1), "", [trolley(k) for k in range(2)])
_versions("medicine_cabinet", (3, 1), "tall", [cabinet(k) for k in range(2)])
_versions("specimen_tank", (2, 2), "tall", [specimen_tank(k) for k in range(3)])
_versions("mad_bench", (4, 2), "", [mad_bench(k) for k in range(2)])
_versions("waiting_chairs", (5, 1), "", [chairs(k) for k in range(3)])
_versions("big_plant", (2, 2), "", [big_plant(k) for k in range(3)])

_BLUE, _RED, _GREEN = (52, 82, 112), (124, 40, 38), (48, 96, 76)
FLAT = {
    "broken_tiles": _broken_floor(80, 64, 3), "broken_tiles_2": _broken_floor(64, 64, 8), "broken_tiles_3": _broken_floor(112, 64, 13),
    "claw_marks": _claws(0), "claw_marks_2": _claws(2), "hand_prints": _handprints(0), "hand_prints_2": _handprints(3), "blood_splash": _splash(0), "blood_splash_2": _splash(7),
    "broken_glass": _glass, "syringes": _syringes, "fallen_plaster": _plaster(1), "fallen_plaster_2": _plaster(5), "double_door": _double_door,
}
FLAT.update({"sign_" + key: sign(text, _RED if key in ("surgery", "exit", "morgue") else _GREEN if key in ("office", "library", "waiting") else _BLUE) for key, text in SIGNS.items()})


def main(preview=None):
    images = sub.write(THINGS, FLAT)
    for name, at in FLOORS.items():
        images["floor " + name] = image = ins._floor(at)
        image.save(os.path.join(ms.OUT, "ground", name + ".png"))
    for name in WALLS:
        images["fill " + name] = image = _long_wall(_wall(name)) if name == "wall_ward" else farm.look(_wall(name), 14.0)
        image.save(os.path.join(ms.OUT, "fills", name + ".png"))
    os.makedirs(os.path.join(ms.OUT, "edges"), exist_ok=True)
    for name, make in EDGES.items():
        images["edge " + name] = image = edge(make)
        image.save(os.path.join(ms.OUT, "edges", name + ".png"))
    images["edge woods"] = image = woods()
    image.save(os.path.join(ms.OUT, "edges", "woods.png"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        sub._preview(images, os.path.join(preview, "hospital.png"))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
