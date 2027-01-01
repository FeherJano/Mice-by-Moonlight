"""The laboratory under the ground: racks, consoles, barrels, the tank and the rift in its frame, its floors,
its walls, the burnt half of it, the wall round the map.

    python tools/laboratory_sprites.py [--preview FOLDER]      just this
    python tools/make_sprites.py                                everything, this too

sprites/things/: as in suburb_sprites.py (scripts/map/themes/laboratory_theme.gd places them), their backs to
the north. sprites/ground/: floors; sprites/fills/<look>.png: walls; sprites/edges/laboratory.png.
"""
import math
import os
import sys

from PIL import Image

import hospital_sprites as h
import indoor_sprites as ins
import make_sprites as ms
import suburb_sprites as sub
import warehouse_sprites as wh

_hash = ms._hash
_noise = ms._noise
rbox = sub.rbox

ms.PALETTE.update({
    "cabinet": ((52, 74, 80), (80, 108, 114), (118, 148, 152)),
    "cabinet_dark": ((30, 44, 50), (46, 64, 70), (70, 92, 98)),
    "rack_black": ((16, 20, 24), (28, 34, 40), (48, 56, 64)),
    "lamp_green": ((40, 130, 60), (90, 220, 110), (190, 255, 190)),
    "lamp_amber": ((150, 90, 20), (236, 166, 50), (255, 222, 130)),
    "screen_teal": ((16, 60, 62), (40, 124, 120), (130, 220, 204)),
    "tank_water": ((14, 60, 84), (28, 104, 134), (110, 200, 214)),
    "rift_deep": ((70, 6, 14), (124, 14, 18), (180, 36, 26)),
    "rift_mid": ((180, 40, 16), (236, 96, 28), (255, 160, 70)),
    "rift_hot": ((250, 190, 90), (255, 228, 150), (255, 250, 220)),
    "lab_teal": ((70, 102, 102), (102, 140, 138), (142, 178, 172)),
    "lab_pale": ((116, 136, 132), (152, 172, 166), (190, 206, 198)),
    "lab_burnt": ((30, 36, 42), (48, 56, 62), (70, 80, 86)),
    "lab_soot": ((14, 16, 20), (24, 26, 32), (38, 42, 48)),
    "pad": ((132, 128, 108), (174, 170, 148), (208, 204, 184)),
    "pad_seam": ((78, 74, 60), (104, 100, 84), (130, 126, 108)),
})


def _lamps(c, x0, x1, y, top, seed, step=2.6):
    for k in range(int((x1 - x0) / step)):
        luck = _hash(k, seed, 401)
        if luck > 0.25:
            c.box(x0 + k * step, y, x0 + k * step + 1.4, y + 1.4, "lamp_green" if luck > 0.5 else "lamp_amber" if luck > 0.36 else "warn_red", top)


# --- Machines -------------------------------------------------------------------------------------------------

def server_bank(seed):
    """4 x 2, high: three racks side by side, one door open in some of them."""
    def draw(c, hw, hl):
        for k in range(3):
            x0, x1 = -hw + k * hw * 2 / 3, -hw + (k + 1) * hw * 2 / 3 - 0.6
            c.box(x0, -hl, x1, hl - 5, "rack_black", 18.0)
            for i in range(4):                                                                                   # slots to let the heat out
                c.box(x0 + 3, -hl + 3 + i * 3.4, x1 - 3, -hl + 4.4 + i * 3.4, "void", 18.4)
            c.box(x0, hl - 5, x1, hl, "cabinet_dark", 14.0)                                                       # the front, to the south
            if (k + seed) % 3 == 1:
                c.box(x0 + 1.4, hl - 4.4, x1 - 1.4, hl - 0.8, "void", 14.4)
            _lamps(c, x0 + 2.4, x1 - 1.6, hl - 4, 15.0, seed * 7 + k)
            _lamps(c, x0 + 2.4, x1 - 1.6, hl - 1.8, 15.0, seed * 7 + k + 3)
    return draw


def mainframe(seed):
    """5 x 1, high: cupboards with reels of tape."""
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, hl, "cabinet", 15.0)
        for k in range(5):
            x = -hw + 8 + k * (hw * 2 - 16) / 4
            if k:
                c.box(x - (hw * 2 - 16) / 8 - 0.4, -hl, x - (hw * 2 - 16) / 8 + 0.4, hl, "void", 15.2)
            if (k + seed) % 5 in (1, 3):
                c.ellipse(x, -1, 5.4, 5.0, "rack_black", 15.6, False)
                c.ellipse(x, -1, 3.8, 3.4, "steel", 16.0, False)
                c.ellipse(x, -1, 1.3, 1.2, "void", 16.4, False)
            else:
                c.box(x - 5.4, -5, x + 5.4, 0.4, "screen_teal" if (k + seed) % 5 == 0 else "rack_black", 15.6)
                _lamps(c, x - 5, x + 5, 2.2, 16.0, seed * 5 + k)
    return draw


def console_long(c, hw, hl):
    """6 x 2: a desk full of switches, slanting forward at its ends, screens along the back."""
    rbox(c, -hw, -hl, hw, hl - 2, 3, "cabinet", 7.0)
    c.box(-hw + 2, -hl, hw - 2, -hl + 6, "cabinet_dark", 12.0)
    for k in range(5):
        x = -hw + 11 + k * (hw * 2 - 22) / 4
        lit = k in (0, 2, 3)
        c.box(x - 7, -hl + 6, x + 7, -hl + 10, "cabinet_dark", 11.0)
        c.box(x - 5.6, -hl + 6.8, x + 5.6, -hl + 9.4, "screen_teal" if lit else "void", 11.6)
    for j in range(2):
        for k in range(17):
            luck = _hash(k, j, 402)
            c.box(-hw + 5 + k * 5, 0 + j * 4.4, -hw + 7.6 + k * 5, 2.4 + j * 4.4,
                  "lamp_amber" if luck > 0.84 else "lamp_green" if luck > 0.7 else "warn_red" if luck > 0.6 else "steel", 8.0)
    c.box(-6, 9, 8, 12, "linen", 7.6)


def eeg(c, hw, hl):
    """2 x 1: it writes down what somebody dreams."""
    rbox(c, -hw, -hl, hw, hl, 1.4, "cabinet", 8.0)
    c.box(-hw + 2, -hl + 2, 1, 2, "linen", 8.6)
    for k in range(3):
        c.capsule([(-hw + 3, -hl + 3.4 + k * 2), (-hw + 6, -hl + 2.8 + k * 2), (-hw + 8, -hl + 4.2 + k * 2), (0, -hl + 3.2 + k * 2)], 0.35, "black", 9.0)
    c.ellipse(7, -2, 4, 4, "steel", 9.0, False)
    c.ellipse(7, -2, 1.4, 1.4, "warn_red", 10.0)
    _lamps(c, -hw + 3, hw - 2, 4, 9.0, 3)


def fume_hood(c, hw, hl):
    """4 x 2, high: a cupboard with a pane, something still steaming in it."""
    c.box(-hw, -hl, hw, hl, "cabinet", 15.0)
    c.ellipse(-16, -hl + 8, 6, 6, "steel", 18.0, False)
    c.ellipse(-16, -hl + 8, 4, 4, "void", 18.4, False)
    c.box(-hw + 3, 1, hw - 3, hl - 1.4, "void", 15.4)
    c.box(-hw + 4, 2, hw - 4, hl - 2.4, "tank_water", 15.6)
    for x, m in ((-18, "acid"), (-4, "amber"), (10, "acid"), (20, "flask")):
        c.ellipse(x, 7.4, 3.2, 3.2, m, 16.4)
    c.box(-hw + 3, hl - 2.2, hw - 3, hl - 1, "steel", 17.0)


def lab_barrel(seed):
    """1 x 1: a pale drum with a sign on its lid."""
    def draw(c, hw, hl):
        _barrel(c, 0, 0, 7.0, seed)
    return draw


def _barrel(c, x, y, r, seed):
    c.ellipse(x, y, r, r, "drum_white" if seed != 1 else "steel", 11.0, False)
    c.ellipse(x, y, r - 1.4, r - 1.4, "steel" if seed != 1 else "steel_dark", 11.4, False)
    c.triangle((x - 5, y + 3.4), (x + 5, y + 3.4), (x, y - 5), "hazard", 13.0)
    c.box(x - 0.8, y - 1.6, x + 0.8, y + 1.6, "black", 14.0)
    if seed == 2:                                                                                                # it leaks
        c.ellipse(x + r - 2.4, y + 2.4, 1.8, 2.4, "acid", 11.8)


def lab_barrels(seed):
    """3 x 1: a row of them."""
    def draw(c, hw, hl):
        for k in range(3):
            _barrel(c, -15.6 + k * 15.6, (0, 0.4, -0.4)[(k + seed) % 3], 7.2, (k * 2 + seed) % 3)
    return draw


def cooling_crate(seed):
    """2 x 2: a chest with ribs, a fan on it or a frosted lid."""
    def draw(c, hw, hl):
        rbox(c, -hw, -hl, hw, hl, 2, "cabinet" if seed else "drum_white", 9.0)
        for x in (-hw + 1, hw - 4):
            for k in range(6):
                c.box(x, -hl + 3 + k * 4.6, x + 3, -hl + 5 + k * 4.6, "void", 9.3)
        if seed:
            c.ellipse(0, 0, 8.6, 8.6, "rack_black", 10.0, False)
            for k in range(4):
                a = k * math.pi / 2 + 0.4
                c.capsule([(0, 0), (math.cos(a) * 6.4, math.sin(a) * 6.4)], 1.5, "steel", 10.6)
            c.ellipse(0, 0, 2, 2, "steel_dark", 11.4)
        else:
            rbox(c, -8, -10, 8, 6, 1.4, "ice", 10.0)
            c.box(-6, 8, 6, 9.6, "steel_dark", 10.0)
            c.box(4, 11, 6, 12.6, "lamp_green", 10.0)
    return draw


def floodlight(c, hw, hl):
    """1 x 1: on three legs, shining to the south."""
    for a in (0.5, 2.6, 4.7):
        c.capsule([(0, 0), (math.cos(a) * 6.4, math.sin(a) * 6.4)], 0.9, "steel_dark", 3.0)
    rbox(c, -6, -4, 6, 3, 1, "drum_yellow", 12.0)
    c.box(-5, 1.6, 5, 4.4, "rift_hot", 13.0)


def barrier(c, hw, hl):
    """4 x 1: striped, somebody meant it to hold something back."""
    for x in (-hw + 5, hw - 5):
        c.box(x - 2, -hl, x + 2, hl, "steel_dark", 3.0)
    for k in range(10):
        x = -hw + k * hw / 5
        c.box(x, -3.4, x + hw / 5, 3.4, "hazard" if k % 2 else "black", 9.0)


def iso_tank(c, hw, hl):
    """6 x 6: a round tank of water, a ladder, hoses, a small shape floating in it."""
    c.ellipse(0, 0, hw, hl, "cabinet_dark", 12.0, False)
    for k in range(20):
        a = k * math.tau / 20
        c.ellipse(math.cos(a) * (hw - 2.6), math.sin(a) * (hl - 2.6), 1.2, 1.2, "steel", 13.0, False)
    c.ellipse(0, 0, hw - 5.4, hl - 5.4, "steel", 13.2, False)
    c.ellipse(0, 0, hw - 8, hl - 8, "tank_water", 13.6, False)
    for r, a0 in ((30, 0.4), (24, 2.2), (33, 3.6)):                                                               # ripples
        c.capsule([(math.cos(a0 + k * 0.16) * r, math.sin(a0 + k * 0.16) * r) for k in range(5)], 0.6, "flask", 13.9)
    c.ellipse(0, 4, 7.4, 10, "fur_dark", 14.4)                                                                   # a mouse, afloat, its helmet on
    c.ellipse(-6, -8, 4.4, 4.4, "fur_dark", 14.6)
    c.ellipse(6, -8, 4.4, 4.4, "fur_dark", 14.6)
    c.ellipse(0, -7, 6.4, 6.2, "drum_white", 15.4)
    c.ellipse(0, -5, 2.6, 2.0, "void", 16.4, False)
    c.capsule([(0, -13), (8, -24), (24, -34), (30, -40)], 1.3, "hazard", 17.0)
    c.capsule([(3, 13), (8, 20), (4, 27)], 0.8, "pink", 14.4)
    for x in (-6, 6):
        c.box(x - 1, hl - 12, x + 1, hl, "steel", 16.0)
    for k in range(3):
        c.box(-6, hl - 11 + k * 4, 6, hl - 9.4 + k * 4, "steel", 15.4)


def rift_gate(c, hw, hl):
    """12 x 4: a steel frame on a base with warning stripes, the rift torn open in it."""
    rbox(c, -hw, -hl, hw, hl, 3, "cabinet_dark", 5.0)
    for k in range(int(hw * 2 // 8)):
        for y in (-hl + 1, hl - 4):
            c.box(-hw + 3 + k * 8, y, -hw + 7 + k * 8, y + 3, "hazard", 5.4)
    c.box(-hw + 18, -hl + 7, hw - 18, hl - 7, "void", 5.6)
    for name, top, wide, reach in (("rift_deep", 6.4, 15.0, 70), ("rift_mid", 7.2, 9.0, 62), ("rift_hot", 8.0, 4.0, 50)):  # a tear, jagged
        points = 26
        for k in range(points):
            t0, t1 = k / points * 2 - 1, (k + 1) / points * 2 - 1
            def edge(t, side):
                return side * wide * (1 - t * t) ** 0.7 * (0.55 + 0.75 * _hash(round((t + 1) * points / 2), side + 3, 410))
            x0, x1 = t0 * reach, t1 * reach
            c.triangle((x0, edge(t0, -1)), (x1, edge(t1, -1)), (x0, edge(t0, 1)), name, top)
            c.triangle((x1, edge(t1, -1)), (x1, edge(t1, 1)), (x0, edge(t0, 1)), name, top)
    for side in (-1, 1):                                                                                          # what holds it open
        rbox(c, side * hw - (22 if side > 0 else 0), -hl + 2, side * hw + (0 if side > 0 else 22), hl - 2, 3, "steel_dark", 17.0)
        for y in (-14, 0, 14):
            c.ellipse(side * (hw - 11), y, 5.4, 5.4, "copper", 20.0)
            c.ellipse(side * (hw - 11), y, 2.4, 2.4, "glow_blue", 22.0)
        c.capsule([(side * (hw - 20), -hl + 8), (side * 40, -hl + 5), (0, -hl + 4)], 2.2, "steel", 19.0)
        c.capsule([(side * (hw - 20), hl - 8), (side * 40, hl - 5), (0, hl - 4)], 2.2, "steel", 19.0)
    for x in (-34, 0, 34):
        c.box(x - 3, -hl + 1, x + 3, -hl + 7, "drum_yellow", 21.0)
        c.box(x - 3, hl - 7, x + 3, hl - 1, "drum_yellow", 21.0)


# --- Rooms ----------------------------------------------------------------------------------------------------

def mouse_cages(seed):
    """4 x 1: four of them; one stands open."""
    def draw(c, hw, hl):
        c.box(-hw, -hl, hw, hl, "steel", 7.0)
        for k in range(4):
            x0 = -hw + 1 + k * (hw * 2 - 1) / 4
            x1 = x0 + (hw * 2 - 1) / 4 - 1.4
            out = k == (2, 0)[seed]
            c.box(x0, -hl + 1, x1, hl - 1, "straw", 7.6)
            if not out:
                x = x0 + 4 + _hash(k, seed, 420) * 5
                c.ellipse(x, 0.6, 2.6, 2.0, "white" if (k + seed) % 2 else "fur", 9.0)
                c.ellipse(x + 2.4, 0, 1.4, 1.2, "white" if (k + seed) % 2 else "fur", 9.4)
            for i in range(5):
                if not out or i in (0, 4):
                    c.box(x0 + i * (x1 - x0 - 0.7) / 4, -hl + 1, x0 + i * (x1 - x0 - 0.7) / 4 + 0.7, hl - 1, "steel_dark", 11.0)
            c.box(x0, hl - 2, x1, hl - 1, "steel_dark", 11.0)
    return draw


MAZE = ["########", "#..#...#", "#.##.#.#", "#....#.#", "####.###", "#.....c#", "#.######", "#.######"]


def maze_table(c, hw, hl):
    """4 x 4: a maze on a table, the cheese at its end; nobody has come for it."""
    rbox(c, -hw, -hl, hw, hl, 1.6, "desk_pale", 6.4)
    c.box(-hw + 3, -hl + 3, hw - 3, hl - 3, "linen", 6.8)
    s = (hw * 2 - 8) / 8
    for j, row in enumerate(MAZE):
        for i, cell in enumerate(row):
            x, y = -hw + 4 + i * s, -hl + 4 + j * s
            if cell == "#":
                c.box(x, y, x + s, y + s, "wood", 10.0)
            elif cell == "c":
                c.triangle((x + 1, y + s - 1.4), (x + s - 1, y + s - 1.4), (x + s - 1.4, y + 1), "hazard", 9.0)


def interrogation_table(c, hw, hl):
    """3 x 2: bolted down, a lamp on it, rings for paws."""
    rbox(c, -hw, -hl, hw, hl, 1, "steel", 7.0)
    c.box(-9, -4, 1, 6, "linen", 7.5)
    c.capsule([(-7, -1), (-1, -1)], 0.4, "black", 7.8)
    c.capsule([(-7, 2), (-2, 2)], 0.4, "black", 7.8)
    for x in (8, 14):
        c.ellipse(x, 5, 2.4, 2.4, "steel_dark", 8.4, False)
        c.ellipse(x, 5, 1.2, 1.2, "steel", 8.6, False)
    c.capsule([(18, -11), (12, -5)], 1.0, "black", 12.0)
    c.ellipse(11, -4, 4, 3.4, "rift_hot", 13.0)


def steel_chair(c, hw, hl):
    rbox(c, -6, -3, 6, 6.4, 1.4, "steel", 6.0)
    c.box(-6.4, -6.6, 6.4, -3.6, "steel_dark", 10.0)


def recorder(c, hw, hl):
    """2 x 1: it runs all by itself."""
    rbox(c, -hw, -hl, hw, hl, 1, "cabinet_dark", 8.0)
    for x in (-7, 6):
        c.ellipse(x, -1, 5.4, 5.2, "steel", 9.0, False)
        c.ellipse(x, -1, 3.8, 3.6, "rust", 9.4, False)
        c.ellipse(x, -1, 1.2, 1.2, "void", 9.8, False)
    _lamps(c, -4, 6, 4.4, 9.0, 2)


def whiteboard(c, hw, hl):
    """6 x 1: on the wall: tunnels, arrows, a cat with a question mark."""
    c.box(-hw, -hl, hw, hl - 4, "steel_dark", 12.0)
    c.box(-hw + 1.2, -hl + 1.2, hw - 1.2, hl - 5.2, "white", 12.4)
    c.capsule([(-40, 0), (-34, -3), (-26, 1), (-18, -2)], 0.5, "glow_blue", 13.0)
    c.capsule([(-12, 1), (-12, -4), (-10, -2), (-7, -2), (-5, -4), (-5, 1), (-12, 1)], 0.5, "black", 13.0)
    c.capsule([(2, 0), (10, 0)], 0.5, "warn_red", 13.0)
    c.ellipse(16, -1, 4, 2.8, "warn_red", 13.0, False)
    c.ellipse(16, -1, 3, 1.9, "white", 13.3, False)
    c.capsule([(24, -3), (40, -3)], 0.4, "black", 13.0)
    c.capsule([(24, 0), (36, 0)], 0.4, "black", 13.0)
    c.box(-hw + 6, hl - 4, hw - 6, hl - 2.4, "steel", 9.0)
    for x, m in ((-10, "warn_red"), (-4, "glow_blue")):
        c.box(x, hl - 3.8, x + 4, hl - 2.8, m, 9.8)


def _patch(x, y, w, high, seed):
    """How deep a point lies in a ragged patch, 0 to 1; 0 outside."""
    far = math.hypot((x - w / 2) / (w / 2), (y - high / 2) / (high / 2))
    return max(0.0, 1.0 - far - 0.55 * h._n(x, y, seed, 13, (w * 4, high)) - 0.12 * h._n(x, y, seed + 1, 4, (w * 4, high)))


# --- Flat things ------------------------------------------------------------------------------------------------

def scorch(seed):
    """4 x 4: burnt black, fine cracks that still glow a little."""
    def make():
        def at(x, y):
            d = _patch(x, y, 64, 64, 430 + seed)
            if d <= 0:
                return None
            crack = abs(_noise(x, y, 431 + seed, 16) - 0.5)
            if d > 0.42 and crack < 0.02:
                return (124, 44, 24, 200)
            return (10, 10, 14, int(min(150, 50 + d * 190)))
        return wh._paint(64, 64, at)
    return make


def ash_drift(seed):
    """4 x 3: pale ash the draught has swept together."""
    def make():
        def at(x, y):
            d = _patch(x, y, 64, 48, 440 + seed)
            if d <= 0:
                return None
            v = 92 + int(_hash(x // 2, y // 2, 441) * 26) + (10 if d > 0.4 else 0)
            return (v - 6, v, v + 6, int(min(150, 40 + d * 200)))
        return wh._paint(64, 48, at)
    return make


def hazard_line():
    """8 x 1: painted before a door."""
    return wh._paint(128, 16, lambda x, y: None if not 3 <= y <= 12 or _noise(x // 2, y // 2, 450, 16) > 0.78 else (188, 148, 40, 210) if (x + y) // 8 % 2 else (24, 24, 26, 210))


def drop_lip():
    """4 x 1: the end of the floor where one can drop: warning stripes, then the broken edge (at the bottom)."""
    def at(x, y):
        end = 13 + int(_hash(x // 4, 1, 451) * 3) # (broken off in steps)
        if y > end:
            return (6, 8, 10, 235)
        if y == end:
            return (176, 180, 172, 255)
        if y < 2:
            return None
        if y in (2, 3):
            return (24, 24, 26, 255)
        if _noise(x // 2, y // 2, 452, 32) > 0.86: # (worn)
            return None
        return (214, 164, 38, 255) if (x + y) // 8 % 2 else (24, 24, 26, 255)
    return wh._paint(64, 16, at)


def _depth(y):
    """The side of the floor as one looks down along it, then the dark under it; None where that ends."""
    if y < 5:
        return (58, 66, 70, 255) if y < 1 else (34, 40, 44, 255)
    return None


def drop_shaft():
    """8 x 8: down through a shaft: the thickness of the floor at the top, dark towards all its walls."""
    def at(x, y):
        side = _depth(y)
        if side:
            return side
        near = min((y - 5) / 40.0, x / 26.0, (127 - x) / 26.0, (127 - y) / 26.0)
        step = int(min(1.0, near) * 6) / 6.0 # (in bands, like the other shadows)
        return (3, 5, 9, int(218 - 104 * step))
    return wh._paint(128, 128, at)


def drop_side():
    """8 x 4: the same along the open side of a gallery."""
    def at(x, y):
        return _depth(y) or (3, 5, 9, int(205 * (1.0 - int((y - 5) / 59.0 * 8) / 8.0)))
    return wh._paint(128, 64, at)


# --- Floors and walls ---------------------------------------------------------------------------------------------

def _burn(tone, x, y, seed):
    """`tone` as it looks in the burnt half."""
    v = 0.54 - 0.16 * h._n(x, y, seed, 32, (64, 64))
    r, g, b = tone
    return (r * v + 5, g * v + 5, b * v + 11)


def hall(x, y):
    """The corridors: big blue-grey tiles, polished once."""
    if x % 32 == 0 or y % 32 == 0:
        return (38, 52, 58)
    if x % 32 == 1 or y % 32 == 1:
        return (92, 112, 116)
    v = 74 + (_hash(x // 32, y // 32, 460) - 0.5) * 9 + ins._grain(x, y, 461, 4)
    return (v - 12, v + 6, v + 11)


def white(x, y):
    """The laboratories: small pale tiles with a breath of green."""
    n = _hash(x // 16, y // 16, 465)
    if x % 16 == 0 or y % 16 == 0:
        return (72, 88, 84)
    v = 112 + (n - 0.5) * 9 + ins._grain(x, y, 466, 4)
    return (v - 12, v + 3, v - 2)


def blue(x, y):
    """Raised floor over the cables: dark plates with holes for the cold air."""
    if x % 32 in (0, 1) or y % 32 in (0, 1):
        return (18, 26, 34)
    plate = _hash(x // 32, y // 32, 470)
    if plate > 0.7 and 6 < x % 32 < 27 and 6 < y % 32 < 27 and x % 4 < 2 and y % 4 < 2:
        return (16, 24, 32)
    v = 50 + (plate - 0.5) * 7 + ins._grain(x, y, 471, 4)
    return (v - 12, v + 4, v + 16)


def concrete(x, y):
    v = 62 + (h._n(x, y, 475, 16, (64, 64)) - 0.5) * 14 + ins._grain(x, y, 476, 5) - (22 if x % 64 == 0 or y % 64 == 0 else 0)
    return (v - 5, v + 1, v + 4)


def grate(x, y):
    """Upstairs: steel mesh, dark below."""
    if x % 32 in (0, 1) or y % 32 in (0, 1):
        return (84, 96, 100) if x % 32 == 0 or y % 32 == 0 else (52, 62, 66)
    if (x + y) % 8 == 0 or (x - y) % 8 == 0:
        return (74, 86, 90)
    return (22, 30, 34)


def padded(x, y):
    """Cushions, buttoned."""
    a, b = x % 16, y % 16
    if a == 0 or b == 0:
        return (74, 70, 56)
    if a in (7, 8) and b in (7, 8):
        return (92, 86, 70)
    v = 136 - (abs(a - 8) ** 2 + abs(b - 8) ** 2) * 0.32 + (8 if a + b < 12 else 0) + ins._grain(x, y, 480, 4)
    return (v + 6, v, v - 22)


FLOORS = {"lab_hall": hall, "lab_white": white, "lab_blue": blue, "lab_concrete": concrete, "lab_grate": grate, "padded": padded,
          "lab_hall_burnt": lambda x, y: _burn(hall(x, y), x, y, 485), "lab_white_burnt": lambda x, y: _burn(white(x, y), x, y, 486)}


def _wall(name):
    def at(x, y):
        rim = y in (0, 15)
        if name == "wall_padded":
            return ("pad_seam", 2) if x % 16 == 0 or y == 8 else ("pad", 3 if rim else 6 - abs(x % 16 - 8) * 0.3)
        if name == "wall_lab_burnt":
            soot = h._n(x, y, 491, 12, (h.LONG, 16))
            return ("lab_soot", 2) if x % 32 == 0 or soot > 0.66 else ("lab_burnt" if 3 <= y <= 12 else "cabinet_dark", 3 if rim else 5)
        if x % 32 in (0, 1):                                                                                     # panels, a dark band along the middle
            return ("cabinet_dark", 2)
        return ("cabinet_dark", 5) if 7 <= y <= 8 else ("lab_pale" if 3 <= y <= 12 else "lab_teal", 3 if rim else 5)
    return at


def edge(x, y):
    """The wall round it all: poured concrete, a line of teal, pipes. No window: it is far below the ground."""
    if 26 < y < 34:
        return (38, 82, 84) if y not in (27, 33) else (20, 40, 42)
    if y in (70, 71, 72, 73, 80, 81, 82):                                                                         # pipes
        ring = x % 64 in (10, 11, 12)
        return (62, 72, 76) if ring else ((110, 122, 124) if y in (70, 80) else (78, 90, 94) if y in (71, 72, 81) else (44, 52, 56))
    if y in (74, 83):
        return (34, 40, 42)
    seam = x % 128 in (0, 1) or y in (54, 55)
    v = 50 if seam else 84 + (h._n(x, y, 500, 24) - 0.5) * 20 + (_hash(x, y, 501) - 0.5) * 5
    if h._n(x, 0, 502, 12) > 0.66 and y > 96 - 60 * h._n(x, 0, 503, 12):
        v *= 0.8
    if x % 64 in (20, 44) and y in (44, 45, 62, 63):
        v = 46
    return (v - 8, v, v + 2)


THINGS = {
    "console_long": ((6, 2), console_long, "box"), "eeg": ((2, 1), eeg, ""), "fume_hood": ((4, 2), fume_hood, "tall"), "floodlight": ((1, 1), floodlight, ""), "barrier": ((4, 1), barrier, ""),
    "iso_tank": ((6, 6), iso_tank, "shaped"), "rift_gate": ((12, 4), rift_gate, "box"), "maze_table": ((4, 4), maze_table, ""), "interrogation_table": ((3, 2), interrogation_table, ""),
    "steel_chair": ((1, 1), steel_chair, ""), "recorder": ((2, 1), recorder, ""), "whiteboard": ((6, 1), whiteboard, "box"),
}


def _versions(name, cells, how, makes):
    for k, make in enumerate(makes):
        THINGS[name if k == 0 else "%s_%d" % (name, k + 1)] = (cells, make, how)


_versions("server_bank", (4, 2), "tall", [server_bank(k) for k in range(3)])
_versions("mainframe", (5, 1), "tall", [mainframe(k) for k in range(3)])
_versions("lab_barrel", (1, 1), "", [lab_barrel(k) for k in range(3)])
_versions("lab_barrels", (3, 1), "box", [lab_barrels(k) for k in range(3)])
_versions("cooling_crate", (2, 2), "", [cooling_crate(k) for k in range(2)])
_versions("mouse_cages", (4, 1), "", [mouse_cages(k) for k in range(2)])

SIGNS = {"servers": "DATA LAB", "biology": "BIOLOGY", "medical": "MEDICAL", "no_entry": "NO ENTRY", "control": "CONTROL", "rift": "RIFT LAB", "isolation": "ISOLATION", "archive": "RECORDS"}
FLAT = {"scorch": scorch(0), "scorch_2": scorch(5), "ash_drift": ash_drift(0), "ash_drift_2": ash_drift(4), "hazard_line": hazard_line,
        "drop_lip": drop_lip, "drop_shaft": drop_shaft, "drop_side": drop_side}
FLAT.update({"sign_" + key: h.sign(text, (120, 34, 30) if key in ("no_entry", "rift", "isolation") else (34, 78, 82)) for key, text in SIGNS.items()})


def main(preview=None):
    images = sub.write(THINGS, FLAT)
    for name, at in FLOORS.items():
        images["floor " + name] = image = ins._floor(at)
        image.save(os.path.join(ms.OUT, "ground", name + ".png"))
    for name in ("wall_lab", "wall_lab_burnt", "wall_padded"):
        images["fill " + name] = image = h._long_wall(_wall(name))
        image.save(os.path.join(ms.OUT, "fills", name + ".png"))
    images["edge"] = h.edge(edge)
    images["edge"].save(os.path.join(ms.OUT, "edges", "laboratory.png"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        sub._preview(images, os.path.join(preview, "laboratory.png"))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
