"""The abandoned school: desks, blackboards, cases of books, what came down from its ceiling, the things of
its court, the edges of the holes in its floors, its floors and walls, and the steps of rubble.

    python tools/school_sprites.py [--preview FOLDER]      just this
    python tools/make_sprites.py                            everything, this too

sprites/things/: as in suburb_sprites.py (scripts/map/themes/school_theme.gd places them), their backs to the
north. sprites/ground/: floors; sprites/fills/<look>.png: walls; fills|tiles/stairs_rubble.png: the way up on
the fallen ceiling (WorldMap, shape "material").
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

import farm_sprites as farm
import hospital_sprites as h
import indoor_sprites as ins
import make_sprites as ms
import suburb_sprites as sub
import warehouse_sprites as wh

_hash = ms._hash
_noise = ms._noise
rbox = sub.rbox

ms.PALETTE.update({
    "desk_wood": ((74, 44, 26), (112, 70, 42), (148, 98, 62)),
    "desk_dark": ((50, 30, 20), (78, 48, 32), (106, 70, 46)),
    "slate": ((22, 34, 30), (34, 50, 44), (50, 70, 62)),
    "chalk": ((120, 128, 122), (158, 164, 156), (196, 200, 192)),
    "locker_red": ((60, 24, 20), (96, 38, 30), (130, 58, 44)),
    "locker_rust": ((62, 38, 24), (100, 62, 38), (138, 90, 56)),
    "locker_brown": ((52, 38, 30), (82, 62, 48), (112, 88, 70)),
    "bus_yellow": ((120, 78, 20), (164, 112, 32), (200, 148, 58)),
    "old_glass": ((28, 36, 38), (44, 56, 58), (78, 94, 94)),
    "skin_bone": ((130, 122, 98), (178, 168, 138), (214, 206, 176)),
    "court_stone": ((62, 56, 52), (94, 86, 78), (126, 116, 104)),
    "court_brick": ((70, 36, 30), (104, 56, 44), (138, 82, 64)),
    "slab": ((74, 70, 64), (108, 102, 92), (140, 134, 122)),
})


# --- Class rooms ----------------------------------------------------------------------------------------------

def desk(seed):
    """2 x 2: a desk for one and its chair, the chair to the south."""
    def draw(c, hw, hl):
        shift = (0, -1.5, 1.5, 0)[seed]
        for x in (-5, 5):
            c.box(x - 0.9 + shift, 3, x + 0.9 + shift, hl - 2, "steel_dark", 2.6)
        if seed != 3:                                                                                           # (one has no chair)
            rbox(c, -6 + shift, 2.6, 6 + shift, hl - 2.4, 1.6, "desk_dark", 5.0)
            rbox(c, -6 + shift, hl - 3.2, 6 + shift, hl, 1.2, "desk_dark", 9.0)
        rbox(c, -hw, -hl, hw, 2, 1.2, "desk_wood", 7.0)
        c.box(-hw + 1.4, -hl + 1.4, hw - 1.4, -hl + 2.4, "desk_dark", 7.3)
        for k in range(3):                                                                                      # what was carved into it
            x, y = -10 + _hash(k, seed, 11) * 18, -9 + _hash(k, seed, 12) * 8
            c.box(x, y, x + 2 + _hash(k, seed, 13) * 4, y + 0.8, "desk_dark", 7.3)
        if seed in (0, 2):
            c.box(-9, -7, -1, -1, "linen", 7.5)
            c.box(-5.3, -7, -4.7, -1, "book_red" if seed else "steel_dark", 7.8)
        if seed == 1:
            c.box(2, -8, 9, -2, "book_red", 8.2)
    return draw


def desk_tipped(seed):
    """2 x 2: on its side, the legs in the air, its chair thrown over it."""
    def draw(c, hw, hl):
        c.triangle((-hw, -4), (-3, -hl), (2, 4), "desk_wood", 6.0)
        c.triangle((-hw, -4), (2, 4), (-6, 9), "desk_dark", 5.0)
        for a, b in (((-3, -hl + 1), (9, -9)), ((2, 4), (hw, -2)), ((-6, 8), (4, hl))):
            c.capsule([a, b], 1.0, "steel_dark", 7.0)
        rbox(c, 1 + seed * 2, 3, hw - 1, hl - 1, 1.4, "desk_dark", 6.6)
        c.capsule([(2, 5), (hw - 1, hl - 3)], 0.9, "steel", 8.4)
    return draw


def heap(c, hw, hl):
    """2 x 4: desks and chairs piled up against the door by somebody."""
    rbox(c, -hw, -hl, hw - 2, -10, 1, "desk_wood", 7.0)
    rbox(c, -hw + 3, -14, hw, 2, 1, "desk_dark", 9.0)
    rbox(c, -hw, 0, hw - 3, 16, 1, "desk_wood", 8.0)
    rbox(c, -hw + 2, 15, hw, hl, 1, "desk_dark", 7.0)
    for k in range(9):
        x, y = -hw + 3 + _hash(k, 1, 21) * 20, -hl + 5 + _hash(k, 2, 21) * 48
        a = _hash(k, 3, 21) * math.pi
        c.capsule([(x, y), (max(-hw + 1, min(hw - 1, x + math.cos(a) * 12)), max(-hl + 1, min(hl - 1, y + math.sin(a) * 12)))], 1.0, "steel_dark" if k % 3 else "steel", 10.0 + k * 0.4)
    rbox(c, -7, -9, 5, 1, 1.6, "desk_wood", 14.0)


def teacher_desk(c, hw, hl):
    """4 x 2."""
    rbox(c, -hw, -hl, hw, hl - 3, 1.2, "walnut", 7.4)
    for x in (-hw + 1.5, hw - 11):
        c.box(x, hl - 5, x + 9.5, hl - 1, "desk_dark", 6.0)
    c.box(-20, -9, -8, 0, "linen", 7.8)
    c.box(-18, -10, -7, -2, "chalk", 8.2)
    c.box(4, -10, 12, -2, "book_red", 9.0)
    c.box(5, -11, 14, -4, "book_blue", 10.2)
    c.ellipse(21, -7, 3, 3, "brass", 9.0)
    c.ellipse(21, -7, 1.4, 1.4, "book_red", 12.0)


def _board(c, x0, y0, x1, y1, top, seed):
    c.box(x0, y0, x1, y1, "desk_dark", top)
    c.box(x0 + 1.4, y0 + 1.2, x1 - 1.4, y1 - 1.2, "slate", top + 0.4)
    for k in range(int((x1 - x0) / 7)):                                                                         # half wiped off
        x = x0 + 4 + k * 7 + _hash(k, seed, 31) * 2
        if _hash(k, seed, 32) > 0.3 and x + 5 < x1:
            y = y0 + 2.4 + _hash(k, seed, 33) * max(0.1, y1 - y0 - 5)
            c.capsule([(x, y), (x + 1.6, y + 1), (x + 3, y - 0.2), (x + 4.4, y + 0.6)], 0.4, "chalk", top + 0.8)


def blackboard(c, hw, hl):
    """6 x 1: on the wall, its ledge below."""
    _board(c, -hw, -hl, hw, hl - 4, 12.0, 1)
    c.box(-hw + 2, hl - 4, hw - 2, hl - 2.4, "desk_wood", 9.0)
    for x in (-20, 5, 24):
        c.box(x, hl - 3.8, x + 3, hl - 2.8, "chalk", 9.6)


def board_stand(c, hw, hl):
    """4 x 1: one on wheels, high."""
    for x in (-hw + 2, hw - 2):
        c.box(x - 1.6, -hl, x + 1.6, hl, "steel_dark", 3.0)
    _board(c, -hw + 1, -4.4, hw - 1, 4.4, 14.0, 7)


def skeleton(c, hw, hl):
    """1 x 1: it had a name once."""
    c.ellipse(0, 0, 6.6, 6.6, "desk_dark", 3.0, False)
    c.capsule([(0, -4), (0, 5)], 0.8, "skin_bone", 10.0)
    for y in (-2.4, 0, 2.4):
        c.capsule([(-4.6 + abs(y) * 0.4, y + 1), (0, y - 0.6), (4.6 - abs(y) * 0.4, y + 1)], 0.6, "skin_bone", 11.0)
    c.capsule([(-6, 3), (-5, -3), (5, -3), (6, 3)], 0.7, "skin_bone", 12.0)
    c.ellipse(0, -4, 3, 3, "skin_bone", 15.0)
    c.ellipse(-1.2, -3.2, 0.8, 0.8, "void", 16.0, False)
    c.ellipse(1.2, -3.2, 0.8, 0.8, "void", 16.0, False)


# --- Corridors, the hall, the library ---------------------------------------------------------------------------------

def lockers(paint, seed):
    """5 x 1: narrow doors with slits, most of them hanging open; lower than those one can hide in."""
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, hl - 3, paint, 9.0)
        doors = 8
        for k in range(doors):
            x0, x1 = -hw + k * hw * 2 / doors, -hw + (k + 1) * hw * 2 / doors
            c.box(x0, -hl, x0 + 0.8, hl - 3, "void", 9.4)
            if _hash(k, seed, 41) < 0.4:                                                                         # open: dark inside, its door out
                c.box(x0 + 1.4, -hl + 3, x1 - 0.4, hl - 3.2, "void", 9.6)
                c.box(x0 + 0.6, hl - 4, x0 + 1.8, hl, paint, 10.0)
                if _hash(k, seed, 42) < 0.5:
                    c.box(x0 + 3, -1, x1 - 2, 2, "linen", 9.8)
            else:
                for i in range(3):
                    c.box(x0 + 2.6, hl - 9 + i * 1.8, x1 - 1.8, hl - 8.2 + i * 1.8, "void", 9.6)
                c.box(x1 - 2.4, hl - 4.6, x1 - 1.4, hl - 3.2, "steel", 10.0)
    return draw


def lockers_tipped(c, hw, hl):
    """2 x 4: a row of them fallen over."""
    c.box(-hw, -hl + 1, hw - 3, hl - 3, "locker_red", 7.0)
    for k in range(5):
        y = -hl + 1 + k * 12
        c.box(-hw, y, hw - 3, y + 0.9, "void", 7.4)
        if k in (1, 3):
            c.box(-hw + 3, y + 2.4, hw - 6, y + 10, "void", 7.6)
            c.triangle((hw - 5, y + 2), (hw, y + 12), (hw - 6, y + 10), "locker_rust", 8.4)
        else:
            for i in range(3):
                c.box(-hw + 4 + i * 2, y + 3, -hw + 4.9 + i * 2, y + 9, "void", 7.6)
    c.box(-6, 14, 3, 21, "linen", 8.4)
    c.box(-2, -6, 6, 0, "book_blue", 8.8)


def trophies(c, hw, hl):
    """4 x 1: behind glass, most of it broken."""
    c.box(-hw, -hl, hw, hl - 1, "walnut", 9.0)
    c.box(-hw + 1.6, -hl + 1.6, hw - 1.6, hl - 2, "old_glass", 9.4)
    for k, x in enumerate((-24, -15, -4, 8, 21)):
        if k == 2:
            c.capsule([(x - 3, 2), (x + 3, 0)], 1.4, "brass", 10.4)
            continue
        c.ellipse(x, -1, 2.6, 2.2, "brass", 11.0)
        c.ellipse(x, -1, 1.4, 1.1, "desk_dark", 11.4, False)
    c.triangle((-hw + 2, hl - 2), (-hw + 14, hl - 2), (-hw + 6, -2), "chalk", 10.0)


def hall_chairs(seed):
    """5 x 1: folding chairs hooked together, not all of them any more."""
    def draw(c, hw, hl):
        for k in range(5):
            if k == (3, 1, 2)[seed]:
                continue
            x = -hw + 8 + k * 15.6
            c.box(x - 5.4, -hl + 2, x - 4.4, hl, "steel_dark", 3.0)
            c.box(x + 4.4, -hl + 2, x + 5.4, hl, "steel_dark", 3.0)
            rbox(c, x - 5.6, -4, x + 5.6, hl - 1, 1.6, "desk_wood", 5.4)
            rbox(c, x - 6, -hl, x + 6, -4.4, 1.0, "desk_dark", 9.6)
    return draw


def lectern(c, hw, hl):
    rbox(c, -6.4, -6, 6.4, 5, 1, "walnut", 10.0)
    c.box(-5, -3, 5, 4, "desk_wood", 11.0)
    c.box(-4, -2, 4, 3, "linen", 11.4)


def drums(c, hw, hl):
    """3 x 3."""
    for x, y, r, tone in ((0, -4, 11, "locker_red"), (-14, 6, 6.4, "locker_red"), (13, 4, 7, "locker_red"), (4, 14, 6, "steel_dark")):
        c.ellipse(x, y, r, r, tone, 7.0, False)
        c.ellipse(x, y, r - 1.6, r - 1.6, "linen", 7.8, False)
    for x, y in ((-15, -13), (16, -12)):
        c.ellipse(x, y, 6.4, 6.4, "brass", 12.0)
        c.ellipse(x, y, 1, 1, "steel_dark", 13.0, False)
    c.triangle((-3, -7), (5, -5), (0, 2), "void", 8.0)


def music_stand(c, hw, hl):
    for a in (0.5, 2.6, 4.7):
        c.capsule([(0, 1), (math.cos(a) * 6, 1 + math.sin(a) * 5)], 0.8, "steel_dark", 2.0)
    c.box(-6.4, -4, 6.4, 2, "steel_dark", 10.0)
    c.box(-5, -3.4, -0.4, 1.2, "linen", 10.5)
    c.box(0.4, -3.4, 5, 1.2, "linen", 10.5)


def library_case(seed):
    """6 x 2, high: books on both sides, gaps between them."""
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, hl, "walnut", 14.0)
        for side in (-1, 1):
            x, k = -hw + 2, 0
            while x < hw - 4:
                wide = 1.8 + _hash(k, seed * 2 + side, 51) * 2.4
                if _hash(k, seed * 2 + side, 52) > 0.2:
                    tone = ("book_red", "locker_brown", "book_gold", "desk_wood", "linen", "locker_red")[int(_hash(k, seed + side, 53) * 6)]
                    y0, y1 = (hl - 9, hl - 0.8) if side > 0 else (-hl + 0.8, -hl + 9)
                    c.box(x, y0, x + wide, y1, tone, 14.5 + _hash(k, seed, 54))
                else:
                    c.box(x, 5 if side > 0 else -hl + 1, x + wide, hl - 1 if side > 0 else -5, "void", 14.2)
                x += wide + 0.6
                k += 1
        c.box(-hw, -1.4, hw, 1.4, "desk_wood", 15.6)
    return draw


def library_case_down(c, hw, hl):
    """6 x 3: one that fell, its books all round it."""
    c.triangle((-hw + 2, -hl + 4), (hw - 6, -hl), (hw - 2, 6), "walnut", 7.0)
    c.triangle((-hw + 2, -hl + 4), (hw - 2, 6), (-hw + 6, 10), "walnut", 7.0)
    for k in range(4):
        t = 0.14 + k * 0.23
        x = -hw + 4 + t * (hw * 2 - 10)
        c.capsule([(x, -hl + 5 - t * 4), (x + 3, 9 - t * 4)], 1.0, "desk_dark", 8.6)
    for k in range(24):
        x, y = -hw + 5 + _hash(k, 1, 61) * (hw * 2 - 14), -hl + 8 + _hash(k, 2, 61) * (hl * 2 - 14)
        s = 2 + _hash(k, 3, 61) * 1.8
        c.box(x, y, x + s * 1.7, y + s * 1.3, ("book_red", "locker_brown", "book_gold", "linen", "locker_red")[k % 5], 9.4 + k * 0.05)
    for x, y in ((-hw + 10, hl - 4), (8, hl - 4), (hw - 14, hl - 5)):
        rbox(c, x - 4, y - 3, x + 4, y + 3, 0.6, "linen", 3.0)
        c.box(x - 0.4, y - 3, x + 0.4, y + 3, "desk_dark", 3.4)


def beam(c, hw, hl):
    """6 x 2: of the ceiling, plaster and laths still on it."""
    c.capsule([(-hw + 4, 6), (hw - 4, -5)], 4.0, "desk_dark", 8.0)
    c.capsule([(-hw + 6, 4.6), (hw - 6, -6.4)], 1.2, "desk_wood", 9.6)
    for k in range(7):
        x = -hw + 8 + k * 12.5
        y = 6 - (x + hw) / (2 * hw) * 11 + (7 if k % 2 else -6)
        s = 2.6 + _hash(k, 1, 71) * 3
        c.triangle((x - s, y + s * 0.7), (x + s, y + s * 0.5), (x, y - s), ("slab", "rubble_brick", "plaster_bit")[k % 3], 4.6)
    for x in (-24, 2, 22):
        c.capsule([(x, -hl + 2), (x + 5, hl - 2)], 0.8, "wood_dark", 7.0)


# --- The court --------------------------------------------------------------------------------------------------

def tower(c, hw, hl):
    """8 x 8, very high: the clock tower from above, its roof stepped, the clock stands still."""
    c.box(-hw, -hl, hw, hl, "court_brick", 15.0)
    for y in np.arange(-hl, hl, 5):                                                                             # courses of its walls
        c.box(-hw, y, -hw + 7, y + 0.7, "mortar", 15.1)
        c.box(hw - 7, y, hw, y + 0.7, "mortar", 15.1)
    c.box(-hw + 6, -hl + 4, hw - 6, hl - 15, "court_stone", 20.0)
    c.box(-hw + 10, -hl + 8, hw - 10, hl - 19, "locker_brown", 23.0)
    for a, b in (((-hw + 10, -hl + 8), (0, -7)), ((hw - 10, -hl + 8), (0, -7)), ((-hw + 10, hl - 19), (0, -7)), ((hw - 10, hl - 19), (0, -7))):
        c.capsule([a, b], 1.2, "desk_dark", 25.0)
    c.ellipse(0, -7, 4, 4, "rust", 28.0)
    c.box(-22, hl - 14, 22, hl - 1, "court_stone", 17.0)                                                          # the face, to the south
    c.ellipse(0, hl - 7.5, 13, 6.4, "skin_bone", 18.4, False)
    c.ellipse(0, hl - 7.5, 11.4, 5.4, "linen", 18.8, False)
    for k in range(12):
        a = k * math.tau / 12
        c.ellipse(math.cos(a) * 9.6, hl - 7.5 + math.sin(a) * 4.4, 0.7, 0.6, "black", 19.2, False)
    c.capsule([(0, hl - 7.5), (6, hl - 9.6)], 0.7, "black", 19.8)
    c.capsule([(0, hl - 7.5), (-1, hl - 11.6)], 0.6, "black", 20.0)
    for k in range(5):
        x, y = -hw + 8 + _hash(k, 1, 81) * (hw * 2 - 16), -hl + 7 + _hash(k, 2, 81) * 70
        c.ellipse(x, y, 5, 3.6, "leaf_dark", 24.0)


def fountain(c, hw, hl):
    """6 x 6: dry, leaves and black water in it."""
    c.ellipse(0, 0, hw, hl, "court_stone", 6.0, False)
    for k in range(16):
        a = k * math.tau / 16
        c.capsule([(math.cos(a) * (hw - 8), math.sin(a) * (hl - 8)), (math.cos(a) * hw, math.sin(a) * hl)], 0.5, "void", 6.3)
    c.ellipse(0, 0, hw - 8, hl - 8, "void", 6.4, False)
    c.ellipse(3, 5, hw - 15, hl - 18, "old_glass", 6.6, False)
    for k in range(26):
        a, r = _hash(k, 1, 91) * math.tau, _hash(k, 2, 91) ** 0.5 * (hw - 11)
        c.ellipse(math.cos(a) * r, math.sin(a) * r, 2, 1.2, "straw" if k % 3 else "rust", 7.0, False)
    c.ellipse(0, 0, 11, 11, "court_stone", 10.0)
    c.ellipse(0, 0, 7.4, 7.4, "void", 11.0, False)
    c.capsule([(-3, 2), (0, -3), (3, 3)], 2.2, "court_stone", 15.0)
    c.triangle((hw - 12, 8), (hw, 16), (hw - 14, 22), "void", 6.8)                                                # a piece of the rim is gone


def bus(c, hw, hl):
    """3 x 7: the last one, on flat tyres."""
    for x in (-hw + 1, hw - 5):
        for y in (-34, 26):
            c.box(x, y, x + 4, y + 11, "black", 3.0)
    rbox(c, -hw + 1, -hl, hw - 1, hl, 3.4, "bus_yellow", 12.0)
    rbox(c, -hw + 4, -hl + 16, hw - 4, hl - 4, 2, "bus_yellow", 14.0)
    c.box(-hw + 3.6, -hl + 9, hw - 3.6, -hl + 15, "old_glass", 13.0)
    for x in (-hw + 1.2, hw - 3):
        for k in range(6):
            c.box(x, -hl + 20 + k * 13, x + 1.8, -hl + 29 + k * 13, "old_glass", 13.4)
    c.box(-hw + 2, -hl + 0.6, -hw + 7, -hl + 2.4, "linen", 12.6)
    c.box(hw - 7, -hl + 0.6, hw - 2, -hl + 2.4, "void", 12.6)
    for k in range(9):
        x, y = -hw + 6 + _hash(k, 1, 101) * 30, -hl + 20 + _hash(k, 2, 101) * 76
        c.ellipse(x, y, 2 + _hash(k, 3, 101) * 4, 2 + _hash(k, 4, 101) * 3, "rust" if k % 3 else "straw", 14.6, False)
    c.box(-8, -4, 8, 6, "bus_yellow", 16.0)


def bike_rack(c, hw, hl):
    """2 x 4: two bicycles were never fetched."""
    c.box(-hw, -hl, -hw + 2, hl, "steel_dark", 5.0)
    for k in range(6):
        y = -hl + 5 + k * 10.4
        c.capsule([(-hw + 1, y), (-2, y)], 1.0, "steel", 5.6)
    for y, tone in ((-18, "locker_red"), (12, "sheet_blue")):
        for x in (-6, 9):
            c.capsule([(x - 5, y), (x + 5, y + 1)], 1.2, "black", 7.0)
        c.capsule([(-6, y), (1, y + 1.4), (9, y)], 1.1, tone, 10.0)
        c.capsule([(-5, y - 5), (-5, y + 5)], 0.9, "steel_dark", 12.0)
        c.ellipse(5, y, 2.6, 1.6, "black", 12.0)


# --- Flat things ------------------------------------------------------------------------------------------------------------

def crumbs(seed, w=80, h_=48, much=34):
    """What a wall leaves when it breaks: bricks and plaster, thickest along its line."""
    def make():
        def at(x, y):
            for k in range(much):
                cx, cy = 3 + _hash(k, 1, 110 + seed) * (w - 6), h_ / 2 + (_hash(k, 2, 110 + seed) + _hash(k, 3, 110 + seed) - 1) * (h_ / 2 - 3)
                a, s = _hash(k, 4, 110 + seed) * 3, 1.2 + _hash(k, 5, 110 + seed) ** 2 * 4
                u, v = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
                if abs(u) < s * 1.4 and abs(v) < s * 0.8:
                    tone = ((116, 62, 48), (132, 124, 108), (92, 50, 40), (100, 96, 86))[k % 4]
                    lit = 1.2 if v < -s * 0.4 else 0.62 if v > s * 0.45 else 1.0
                    return tuple(int(min(255, t * lit)) for t in tone) + (255,)
                if abs(u - 1.4) < s * 1.4 and abs(v - 1.6) < s * 0.8:
                    return (12, 10, 10, 110)
            return (116, 106, 92, 60) if _hash(x // 2, y // 2, 111 + seed) > 0.9 else None
        return wh._paint(w, h_, at)
    return make


def water_stain(seed):
    """Brown rings under a leak."""
    def make():
        def at(x, y):
            d = wh._blot(x, y, 64, 64, 120 + seed, 0.9)
            if d <= 0:
                return None
            ring = d < 0.1 or 0.3 < d < 0.36
            return (46, 26, 16, 84 if ring else 50)
        return wh._paint(64, 64, at)
    return make


def leaves(seed):
    def make():
        def at(x, y):
            for k in range(30):
                cx, cy = 3 + _hash(k, 1, 130 + seed) * 58, 3 + _hash(k, 2, 130 + seed) * 42
                a = _hash(k, 3, 130 + seed) * 3.1
                u, v = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
                if (u / 3) ** 2 + (v / 1.5) ** 2 < 1:
                    if abs(v) < 0.4:
                        return (58, 34, 20, 255)
                    return ((118, 66, 30), (92, 50, 28), (132, 88, 40), (80, 58, 34))[k % 4] + (255,)
            return None
        return wh._paint(64, 48, at)
    return make


def chalk_marks(seed):
    """Drawn on the boards by somebody small: tallies, or a house and a cat."""
    def make():
        lines = []
        if seed == 0:
            for k in range(4):
                lines += [((8 + k * 6 + (k // 1) * 0, 10), (9 + k * 6, 26))]
            lines += [((5, 24), (32, 12)), ((40, 10), (41, 26)), ((46, 10), (47, 26))]
        else:
            lines += [((8, 40), (8, 22)), ((8, 22), (18, 12)), ((18, 12), (28, 22)), ((28, 22), (28, 40)), ((8, 40), (28, 40)), ((15, 40), (15, 31)), ((15, 31), (21, 31)), ((21, 31), (21, 40)),
                      ((40, 24), (42, 17)), ((42, 17), (45, 22)), ((45, 22), (50, 22)), ((50, 22), (53, 17)), ((53, 17), (55, 24)), ((55, 24), (52, 32)), ((52, 32), (43, 32)), ((43, 32), (40, 24)), ((44, 27), (45, 27)), ((50, 27), (51, 27))]

        def at(x, y):
            for (ax, ay), (bx, by) in lines:
                dx, dy = bx - ax, by - ay
                t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / max(dx * dx + dy * dy, 0.01)))
                if math.hypot(x - ax - dx * t, y - ay - dy * t) < 0.8 and _hash(x, y, 140 + seed) > 0.18:
                    return (170, 168, 156, 170)
            return None
        return wh._paint(64, 48, at)
    return make


def hopscotch():
    """3 x 7."""
    boxes = [(16, 94, 32, 110), (16, 78, 32, 94), (8, 62, 24, 78), (24, 62, 40, 78), (16, 46, 32, 62), (8, 30, 24, 46), (24, 30, 40, 46), (16, 10, 32, 30)]

    def at(x, y):
        for x0, y0, x1, y1 in boxes:
            if x0 <= x <= x1 and y0 <= y <= y1 and (x in (x0, x1) or y in (y0, y1)) and _noise(x, y, 150, 16) > 0.3:
                return (176, 168, 150, 150)
        return None
    return wh._paint(48, 112, at)


def hole(wide, high):
    """The edge of a hole in the floor of `wide` x `high` cells, as big as it: the floor breaks off a few pixels
    further in here and there, joists and bent iron stick out, and what is below lies in its shadow."""
    w, h_ = wide * 16, high * 16

    def make():
        def lip(at_, side):                                                                                      # how far in the floor reaches
            return 2 + int(_noise(at_ // 5, side * 9, 160 + wide, 16) * 7 + _noise(at_ // 2, side * 9, 161 + high, 16) * 4)

        def at(x, y):
            in_ = [(x - lip(y, 1), y), (w - 1 - x - lip(y, 2), y), (y - lip(x, 3), x), (h_ - 1 - y - lip(x, 4), x)]
            near, along = min(in_)
            side = in_.index((near, along))
            if near < 0:
                if near > -1.4:
                    return (172, 148, 116, 255) if side == 2 else (26, 18, 14, 255)
                v = 0.85 + _hash(x, y, 162) * 0.3
                return tuple(int(t * v) for t in ((104, 90, 76) if near > -3.4 else (78, 50, 34))) + (255,)
            if along % 32 < 5 and near < 7 + _hash(along // 32, side, 163) * 9:                                       # a joist
                return (30, 18, 12, 255) if along % 32 in (0, 4) or near > 5.5 + _hash(along // 32, side, 163) * 9 else (92, 60, 38, 255)
            if (along + 13) % 32 == 0 and near < 10 + _hash(along // 32, side, 164) * 6:
                return (96, 56, 38, 255)
            deep = 16 if side in (0, 2) else 7
            return (0, 0, 0, int(170 * (1 - near / deep))) if near < deep else None
        return wh._paint(w, h_, at)
    return make


# --- Floors and walls ------------------------------------------------------------------------------------------------------

def boards(x, y):
    """The rooms: narrow boards, once varnished, now grey where one walked."""
    row = y // 8
    joint = (x + int(_hash(row, 1, 170) * 64)) % 64 == 0
    if y % 8 == 0 or joint:
        return (30, 19, 14)
    v = 62 + _hash(row, (x + int(_hash(row, 1, 170) * 64)) // 64 % 1, 171) * 14 + ins._grain(x // 5, y, 172, 14) + ins._grain(x, y, 173, 5)
    worn = _noise(x // 4, y // 4, 174, 16)
    if worn > 0.74:
        return (v + 8, v - 2, v - 12)
    return (v + 20, v - 6, v - 22)


def hall_floor(x, y):
    """The corridors: red and ochre tiles, dull with dirt."""
    if x % 16 == 0 or y % 16 == 0:
        return (32, 24, 20)
    n = _hash(x // 16, y // 16, 180)
    v = 74 + (n - 0.5) * 12 + ins._grain(x, y, 181, 7) - (14 if _noise(x // 4, y // 4, 182, 16) > 0.68 else 0)
    if (x // 16 + y // 16) % 2 == 0:
        return (v + 18, v - 20, v - 30)
    return (v + 26, v + 8, v - 14)


def lino(x, y):
    worn = _noise(x // 3, y // 3, 185, 21) > 0.78
    v = 48 if x % 64 == 0 else 70 + ins._grain(x, y, 186, 9) + ins._grain(x // 8, y // 8, 187, 8)
    return (v - 6, v - 14, v - 22) if worn else (v + 14, v - 2, v - 18)


def court(x, y):
    """The court: bricks laid flat, moss between them."""
    row = y // 8
    u = x + (8 if row % 2 else 0)
    moss = _noise(x // 3, y // 3, 190, 21)
    if y % 8 == 0 or u % 16 == 0:
        return (40, 46, 28) if moss > 0.45 else (30, 26, 24)
    v = 62 + _hash(u // 16 % 4, row, 191) * 18 + ins._grain(x, y, 192, 8)
    if moss > 0.8:
        return (v - 16, v - 4, v - 26)
    return (v + 16, v - 6, v - 14)


def wash_floor(x, y):
    """Toilets, the infirmary: small tiles that were cream once, some gone."""
    n = _hash(x // 8, y // 8, 195)
    if x % 8 == 0 or y % 8 == 0 or n > 0.94:
        return (36, 30, 24)
    v = 92 + (n - 0.5) * 16 + ins._grain(x, y, 196, 6) - (22 if _noise(x // 4, y // 4, 197, 16) > 0.66 else 0)
    return (v - 6, v - 16, v - 32) if (x // 8 + y // 8) % 4 == 0 else (v + 8, v - 2, v - 20)


FLOORS = {"school_wash": wash_floor, "school_boards": boards, "school_tiles": hall_floor, "school_lino": lino, "school_yard": court}
WALLS = ("wall_school", "wall_school_tiles")


def _wall(name):
    def at(x, y):
        rim = y in (0, 15)
        gone = h._n(x, y, 201 if name == "wall_school" else 205, 10, (h.LONG, 16)) * 0.7 + h._n(x, y, 202, 4, (h.LONG, 16)) * 0.3
        if gone > 0.65:
            return ("rubble_brick", 3)
        if gone > 0.6:
            return ("plaster_bit", 4)
        if name == "wall_school_tiles":
            return ("desk_dark", 2) if x % 8 == 0 or y == 8 else ("locker_rust" if y in (3, 4, 11, 12) else "skin_bone", 3 if rim else 5)
        return ("locker_red" if y < 3 or y > 12 else "desk_dark" if y in (3, 12) else "locker_rust", 3 if rim else 5)
    return at


def rubble_steps():
    """The steps of the fallen ceiling: slabs and boards, no two alike."""
    for kind in ("tiles", "fills"):
        data = np.array(Image.open(os.path.join(ms.OUT, kind, "stairs.png")).convert("RGBA")).astype(float)
        for y in range(data.shape[0]):
            for x in range(data.shape[1]):
                bit = _hash(x // 5, y // 4, 210)
                tone = (118, 104, 86) if bit < 0.5 else (104, 62, 46) if bit < 0.75 else (92, 66, 44)
                crack = x % 5 == 0 and _hash(x, y // 4, 211) > 0.4
                data[y, x, :3] = [t * (0.55 if crack else 0.8 + _hash(x, y, 212) * 0.4) for t in tone]
        Image.fromarray(data.clip(0, 255).astype(np.uint8)).save(os.path.join(ms.OUT, kind, "stairs_rubble.png"))
        sub._recolored(os.path.join(ms.OUT, kind, "railing.png"), ((48, 34, 26), (92, 66, 48), (128, 98, 74)), os.path.join(ms.OUT, kind, "railing_rubble.png"))


THINGS = {
    "desk_heap": ((2, 4), heap, "shaped"), "teacher_desk": ((4, 2), teacher_desk, ""), "blackboard": ((6, 1), blackboard, "box"), "board_stand": ((4, 1), board_stand, "tall"), "skeleton": ((1, 1), skeleton, ""),
    "lockers_tipped": ((2, 4), lockers_tipped, ""), "trophy_case": ((4, 1), trophies, ""), "lectern": ((1, 1), lectern, ""), "drum_kit": ((3, 3), drums, "shaped"), "music_stand": ((1, 1), music_stand, ""),
    "library_case_down": ((6, 3), library_case_down, "shaped"), "fallen_beam": ((6, 2), beam, "shaped"), "clock_tower": ((8, 8), tower, "tall"), "dry_fountain": ((6, 6), fountain, "shaped"),
    "school_bus": ((3, 7), bus, ""), "bike_rack": ((2, 4), bike_rack, ""),
}


def _versions(name, cells, how, makes):
    for k, make in enumerate(makes):
        THINGS[name if k == 0 else "%s_%d" % (name, k + 1)] = (cells, make, how)


_versions("school_desk", (2, 2), "box", [desk(k) for k in range(4)])
_versions("school_desk_tipped", (2, 2), "shaped", [desk_tipped(k) for k in range(2)])
_versions("school_lockers", (5, 1), "", [lockers(paint, k) for k, paint in enumerate(("locker_red", "locker_rust", "locker_brown", "locker_red"))])
_versions("hall_chairs", (5, 1), "box", [hall_chairs(k) for k in range(3)])
_versions("library_case", (6, 2), "tall", [library_case(k) for k in range(2)])

SIGNS = {"class": "CLASS", "staff": "STAFF", "hall": "HALL", "music": "MUSIC", "infirmary": "INFIRMARY", "toilets": "TOILETS", "storage": "STORAGE", "reception": "RECEPTION"}
FLAT = {
    "wall_crumbs": crumbs(1), "wall_crumbs_2": crumbs(2), "rubble_spill": crumbs(5, 80, 64, 46), "rubble_spill_2": crumbs(6, 80, 64, 40), "water_stain": water_stain(0), "water_stain_2": water_stain(4),
    "dead_leaves": leaves(0), "dead_leaves_2": leaves(3), "chalk_marks": chalk_marks(0), "chalk_marks_2": chalk_marks(1), "hopscotch": hopscotch,
}
FLAT.update({"hole_%dx%d" % size: hole(*size) for size in ((10, 16), (6, 5), (4, 4), (11, 10))})
FLAT.update({"sign_" + key: h.sign(text, (96, 44, 32) if key in ("infirmary", "hall") else (78, 58, 38)) for key, text in SIGNS.items()})


def _close_rows():
    """Rows of chairs reach the ends of their cells: no slit between two of them, or to a wall."""
    path = os.path.join(ms.OUT, "things", "things.json")
    with open(path, encoding="utf-8") as file:
        table = json.load(file)
    for name in table:
        if name.startswith("hall_chairs"):
            (_x, y, _wide, deep), across = table[name]["solid"][0], table[name]["size"][0] * 16.0
            table[name]["solid"] = [[-across / 2, y, across, deep]]
    with open(path, "w", encoding="utf-8", newline="\n") as file:
        json.dump(table, file, separators=(",", ":"), sort_keys=True)


def main(preview=None):
    images = sub.write(THINGS, FLAT)
    for name, at in FLOORS.items():
        images["floor " + name] = image = ins._floor(at)
        image.save(os.path.join(ms.OUT, "ground", name + ".png"))
    for name in WALLS:
        images["fill " + name] = image = h._long_wall(_wall(name))
        image.save(os.path.join(ms.OUT, "fills", name + ".png"))
    rubble_steps()
    _close_rows()
    if preview:
        os.makedirs(preview, exist_ok=True)
        sub._preview(images, os.path.join(preview, "school.png"))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
