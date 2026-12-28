"""What grows and lies about outdoors: trees of several kinds and sizes, fallen and sawn trunks, camps
(tents, canoes, fires), kinds of bushes, water, the ground and the little things that cover it.

    python tools/nature_sprites.py [--preview FOLDER]   just this
    python tools/make_sprites.py                        everything, this too

sprites/things/: as in suburb_sprites.py (scripts/map/themes/woodland_theme.gd places them).
sprites/tiles/bush_<kind>.png: see WorldMap._bush_atlas(). tiles/water.png: the banks; what is KEY blue in
it is painted by the shader of scripts/map/map_water.gd. ground/grass, litter, dirt.png: mixed by
scripts/map/map_ground.gd. ground/cover.png: a row for each kind of COVER, scattered by ground_cover.gd.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

import make_sprites as ms
import suburb_sprites as sub

_hash = ms._hash
_noise = ms._noise
KEY = (0, 0, 255, 255)

ms.PALETTE.update({
    "oak_leaf": ((32, 54, 26), (54, 86, 36), (92, 126, 54)),
    "oak_deep": ((22, 40, 22), (38, 64, 30), (60, 92, 42)),
    "willow": ((70, 86, 34), (112, 130, 54), (162, 174, 88)),
    "willow_deep": ((40, 54, 26), (62, 78, 36), (92, 110, 52)),
    "pine": ((16, 40, 34), (28, 62, 50), (52, 92, 70)),
    "pine_tip": ((26, 58, 44), (44, 86, 62), (82, 126, 88)),
    "birch_leaf": ((82, 100, 34), (128, 146, 52), (178, 188, 88)),
    "birch_bark": ((150, 148, 142), (204, 202, 194), (238, 236, 228)),
    "autumn": ((110, 44, 18), (166, 74, 28), (212, 122, 52)),
    "autumn_deep": ((74, 28, 18), (114, 46, 24), (154, 76, 36)),
    "grey_wood": ((66, 62, 58), (98, 92, 86), (134, 128, 118)),
    "heartwood": ((150, 108, 62), (196, 152, 96), (224, 186, 130)),
    "moss": ((40, 60, 26), (66, 92, 38), (102, 128, 58)),
    "canvas_green": ((46, 62, 40), (72, 92, 58), (108, 130, 88)),
    "canvas_orange": ((138, 66, 22), (196, 104, 42), (232, 152, 84)),
    "canvas_blue": ((32, 58, 92), (52, 88, 130), (94, 134, 176)),
    "roof_shingle": ((58, 44, 36), (86, 68, 54), (116, 96, 78)),
    "fur_brown": ((50, 34, 24), (82, 58, 40), (120, 90, 62)),
    "fur_grey": ((70, 66, 64), (108, 102, 98), (152, 146, 138)),
    "fur_fox": ((106, 50, 22), (158, 82, 38), (204, 126, 66)),
    "bone": ((150, 140, 116), (204, 194, 166), (236, 230, 208)),
    "axe": ((120, 126, 134), (170, 176, 184), (222, 226, 232)),
})


# --- Shapes ------------------------------------------------------------------------------

def paint(c, x0, y0, x1, y1, at):
    """at(x, y) -> (material, height) or None for the pixels of a box around the middle."""
    for y in range(max(int(y0 + c.h / 2), 0), min(int(y1 + c.h / 2) + 1, c.h)):
        for x in range(max(int(x0 + c.w / 2), 0), min(int(x1 + c.w / 2) + 1, c.w)):
            found = at(x + 0.5 - c.w / 2, y + 0.5 - c.h / 2)
            if found and found[1] >= c.height[y, x]:
                c.material[y][x], c.height[y, x] = found


def lobe(c, cx, cy, r, material, top, seed, ragged=0.16):
    """A ball of leaves with a ragged rim."""
    def at(x, y):
        far, angle = math.hypot(x - cx, y - cy), math.atan2(y - cy, x - cx)
        rim = r * (1.0 - ragged + ragged * 2 * _hash(int((angle + 4) * r * 0.55), seed, 401))
        if far > rim:
            return None
        clump = _hash(int(x + 900) // 2, int(y + 900) // 2, seed) * 2.6 + _hash(int(x + 900) // 5, int(y + 900) // 5, seed + 1) * 2.0
        return material, top * (0.2 + 0.8 * math.sqrt(max(0.0, 1.0 - (far / r) ** 2))) + clump
    paint(c, cx - r * 1.2, cy - r * 1.2, cx + r * 1.2, cy + r * 1.2, at)


def crown(seed, leaf, deep, lobes=7, spread=0.52):
    """A broad crown of several balls of leaves, no two the same size: an oak, a maple."""
    def draw(c, hw, hl):
        lobe(c, 0, 0, hw * 0.62, deep, 12.0, seed)
        for k in range(lobes):
            a = (k + _hash(k, 1, seed) * 0.7) / lobes * math.tau
            r = hw * (0.3 + 0.17 * _hash(k, 2, seed))
            d = min(hw * (spread + 0.12 * _hash(k, 3, seed)), hw - r * 1.05)
            lobe(c, math.cos(a) * d, math.sin(a) * d, r, deep if k % 3 == 1 else leaf, 17.0 + 7 * _hash(k, 4, seed), seed + k)
        for k in range(max(lobes // 2, 2)):
            a = (k + 0.3) / max(lobes // 2, 2) * math.tau + seed
            lobe(c, math.cos(a) * hw * 0.24, math.sin(a) * hw * 0.24, hw * 0.3, leaf, 26.0, seed + 20 + k)
    return draw


def willow(seed):
    """Long strands that hang all round, light on top."""
    def draw(c, hw, hl):
        lobe(c, 0, 0, hw * 0.8, "willow_deep", 4.0, seed, 0.1)
        count = int(hw * 1.5)
        for k in range(count):
            a = k / count * math.tau + _hash(k, 1, seed) * 0.12
            far = hw * (0.82 + 0.17 * _hash(k, 2, seed))
            bend = (_hash(k, 3, seed) - 0.5) * 0.35
            points = [(math.cos(a + bend * t) * far * t, math.sin(a + bend * t) * far * t) for t in (0.18, 0.45, 0.72, 1.0)]
            c.capsule(points, 1.7, "willow" if k % 3 else "willow_deep", 8.0 + 3.0 * _hash(k, 4, seed))
        for k in range(count // 2):
            a = k / (count // 2) * math.tau + 0.1
            c.capsule([(0, 0), (math.cos(a) * hw * 0.4, math.sin(a) * hw * 0.4)], 1.6, "willow", 13.0 + _hash(k, 5, seed) * 2)
    return draw


def pine(seed):
    """Tier over tier of needles, pointed all round."""
    def draw(c, hw, hl):
        tiers = 4 if hw > 20 else 3
        for t in range(tiers):
            r = hw * (1.0 - t / (tiers + 0.35))
            points = max(int(r * 0.62), 6) | 1
            turn = _hash(t, 1, seed) * 2
            def at(x, y, r=r, points=points, turn=turn, t=t):
                far, angle = math.hypot(x, y), math.atan2(y, x) + turn
                wave = abs(((angle / math.tau * points) % 1.0) - 0.5) * 2 # 1 between two points
                rim = r * (1.0 - 0.3 * wave * (0.7 + 0.6 * _hash(int((angle + 9) / math.tau * points), t, seed)))
                if far > rim:
                    return None
                needle = 1.6 * (1 - wave) + _hash(int(x + 500), int(y + 500), seed) * 1.2
                return ("pine_tip" if rim - far < 2.2 and wave < 0.55 else "pine"), 4.0 + t * 4.0 + (1 - far / r) * 4.0 + needle
            paint(c, -r, -r, r, r, at)
        c.ellipse(0, 0, 2, 2, "pine_tip", 26.0)
    return draw


def birch(seed):
    """Light and airy: many small balls, the white trunk showing between them."""
    def draw(c, hw, hl):
        lobe(c, 0, 0, hw * 0.7, "oak_deep", 4.0, seed)
        for k in range(int(hw * 0.75)):
            a, d = _hash(k, 1, seed) * math.tau, math.sqrt(_hash(k, 2, seed)) * hw * 0.74
            lobe(c, math.cos(a) * d, math.sin(a) * d, hw * (0.16 + 0.08 * _hash(k, 3, seed)), "birch_leaf", 8.0 + 4 * _hash(k, 4, seed), seed + k, 0.22)
        for a in (0.6, 2.5, 4.4):
            x, y = math.cos(a + seed), math.sin(a + seed)
            c.capsule([(x * 2, y * 2), (x * hw * 0.42, y * hw * 0.42)], 1.3, "birch_bark", 13.5)
            c.ellipse(x * hw * 0.22, y * hw * 0.22, 0.9, 0.9, "black", 14.2)
    return draw


def dead_tree(seed):
    """Bare branches; only the trunk is in the way."""
    def draw(c, hw, hl):
        for k in range(7):
            a = k / 7 * math.tau + _hash(k, 1, seed) * 0.5
            far = hw * (0.7 + 0.28 * _hash(k, 2, seed))
            mid = (math.cos(a) * far * 0.55, math.sin(a) * far * 0.55)
            end = (math.cos(a + 0.25) * far, math.sin(a + 0.25) * far)
            c.capsule([(0, 0), mid], 1.7, "grey_wood", 7.0)
            c.capsule([mid, end], 1.0, "grey_wood", 6.0)
            c.capsule([mid, (math.cos(a - 0.4) * far * 0.85, math.sin(a - 0.4) * far * 0.85)], 0.8, "grey_wood", 5.4)
        c.ellipse(0, 0, 7, 7, "grey_wood", 9.0)
        c.ellipse(0.6, 0.4, 3.4, 3.2, "bark", 9.6)
        c.ellipse(0.6, 0.4, 1.6, 1.4, "black", 10.0)
    return draw


def rings(c, x, y, rx, ry, top, bark="bark"):
    """The sawn end of a trunk."""
    c.ellipse(x, y, rx, ry, bark, top, False)
    c.ellipse(x, y, rx - 1.3, ry - 1.3, "heartwood", top + 0.4, False)
    if min(rx, ry) > 4:
        c.ellipse(x, y, (rx - 1.3) * 0.62, (ry - 1.3) * 0.62, "wood_light", top + 0.7, False)
        c.ellipse(x, y, (rx - 1.3) * 0.44, (ry - 1.3) * 0.44, "heartwood", top + 0.9, False)
    c.ellipse(x, y, 0.9, 0.9, "wood_dark", top + 1.2, False)


def trunk(c, x, y0, y1, r, top, bark="bark", seed=0, ends=True):
    """A log lying along y, its bark cracked lengthwise, a sawn face at each end."""
    def at(px, py):
        off = (px - x) / r
        if abs(off) > 1 or not y0 <= py <= y1:
            return None
        crack = _hash(int(px - x + 40), int(py + 400) // 5, 410 + seed) < 0.2
        material = bark if not crack else "wood_dark" if bark == "bark" else "black" if bark == "birch_bark" and _hash(int(py + 400) // 3, 1, seed) > 0.5 else bark
        if _hash(int(px + 90) // 3, int(py + 400) // 4, 411 + seed) > 0.9 and bark == "bark" and off < 0.2:
            material = "moss"
        return material, top * (0.35 + 0.65 * math.sqrt(1 - off * off)) - (0.9 if crack else 0)
    paint(c, x - r, y0, x + r, y1, at)
    if ends:
        for y, side in ((y0, 1), (y1, -1)):
            c.box(x - r + 1, y if side > 0 else y - 2, x + r - 1, y + 2 if side > 0 else y, "heartwood", top * 0.8)


def fallen(bark, seed, roots=True):
    """A whole tree on the ground: torn roots at one end, stubs of its branches."""
    def draw(c, hw, hl):
        r = hw * 0.42
        trunk(c, 0, -hl + (8 if roots else 0), hl, r, 7.0, bark, seed, not roots)
        c.box(-r + 1, hl - 2, r - 1, hl, "heartwood", 5.4)
        for k in range(int(hl / 10)):
            side = 1 if k % 2 else -1
            y = -hl + 20 + k * 18 + _hash(k, 1, seed) * 6
            if y < hl - 6:
                c.capsule([(side * r * 0.6, y), (side * (hw - 1.5), y + 5)], 1.7, bark, 6.0)
                c.ellipse(side * (hw - 1.8), y + 5, 1.2, 1.2, "heartwood", 6.6)
        if roots:
            for k in range(9):
                a = math.pi + (k - 4) * 0.36 + math.pi / 2
                c.capsule([(0, -hl + 10), (math.cos(a) * (hw - 1), -hl + 10 + math.sin(a) * 9)], 1.8, "earth" if k % 2 else "bark", 6.4)
            c.ellipse(0, -hl + 9, r + 2, 6, "earth", 8.0)
    return draw


def cut_logs(c, hw, hl):
    """Pieces a trunk was sawn into, some on end."""
    trunk(c, -hw + 7, -hl, 1, 6.5, 6.0, "bark", 3)
    trunk(c, -hw + 7, 4, hl, 6.5, 6.0, "bark", 4)
    rings(c, hw - 9, -hl + 9, 8, 8, 8.0)
    rings(c, hw - 8, hl - 7.5, 6.6, 6.6, 7.0)
    for k in range(9):
        c.box(hw - 18 + _hash(k, 1, 420) * 16, -2 + _hash(k, 2, 420) * 5, hw - 16 + _hash(k, 1, 420) * 16, -1 + _hash(k, 2, 420) * 5, "wood_light", 0.6)


def log_stack(rows, bark="bark"):
    """Trunks piled on one another as timber waits by a road, held by posts."""
    def draw(c, hw, hl):
        r = hw / rows
        for level in range(3):
            count = rows - level
            for k in range(count):
                x = (k - (count - 1) / 2) * r * 2
                off = (_hash(k, level, 430) - 0.5) * 6
                short = 2 + level * 6
                trunk(c, x, -hl + short + off, hl - short + off, r - 0.6, 7.0 + level * 6.0, bark, k + level * 7)
        for side in (-1, 1):
            for y in (-hl * 0.6, hl * 0.6):
                c.box(side * hw - 1.6, y - 1.6, side * hw + 1.6, y + 1.6, "wood_dark", 17.0)
    return draw


def wood_rack(c, hw, hl):
    """Firewood for the winter under a little roof of shingles."""
    for x0 in range(int(-hw), int(hw), 6):
        for y, top in ((hl - 3, 7.0), (hl - 8, 7.6)):
            rings(c, x0 + 3 + (y > hl - 5) * 1.5, y, 2.8, 2.6, top)
    for k in range(5):
        c.box(-hw, -hl + k * 3.6, hw, -hl + k * 3.6 + 3.4, "roof_shingle", 13.0 - k * 0.8)
        for x in range(int(-hw) + (k % 2) * 4, int(hw), 8):
            c.box(x, -hl + k * 3.6, x + 0.9, -hl + k * 3.6 + 3.2, "wood_dark", 13.05 - k * 0.8)


def chopping_block(c, hw, hl):
    rings(c, -2, 1, 9, 9, 8.0)
    c.capsule([(1, -1), (13, -11)], 1.3, "wood_light", 10.0)
    c.triangle((-3, 1), (3, -5), (4, 2), "axe", 11.0)
    for x, y in ((9, 8), (12, 4), (6, 12), (-11, -9)):
        c.capsule([(x - 2, y), (x + 2, y + 1.5)], 1.7, "heartwood", 2.4)


def stump(c, hw, hl):
    r = hw - 3
    for k in range(6):
        a = k / 6 * math.tau + 0.4
        c.capsule([(0, 0), (math.cos(a) * (hw - 0.8), math.sin(a) * (hw - 0.8))], hw * 0.2, "bark", 3.4)
    rings(c, 0, 0, r, r, 6.0)
    if hw > 10:
        lobe(c, -r * 0.7, r * 0.6, 4, "moss", 7.0, 3)


def signpost(c, hw, hl):
    """Two arrows on a post."""
    c.box(-1.8, -1.8, 1.8, 1.8, "wood_dark", 12.0)
    c.box(-4, -5.5, hw - 5, -1.5, "wood_light", 9.0)
    c.triangle((hw - 5, -7), (hw, -3.5), (hw - 5, 0), "wood_light", 9.0)
    c.box(-hw + 5, 1, 5, 5, "wood", 7.0)
    c.triangle((-hw + 5, -0.6), (-hw, 3), (-hw + 5, 6.6), "wood", 7.0)
    for x in (2, 6, 10):
        c.box(x, -4, x + 2, -3, "wood_dark", 9.3)
        c.box(-x - 6, 2.6, -x - 3, 3.6, "wood_dark", 7.3)


def torch(c, hw, hl):
    c.ellipse(0, 0, 4.6, 4.6, "metal_dark", 9.0)
    c.ellipse(0, 0, 3.0, 3.0, "embers", 9.6)


def campfire(c, hw, hl):
    for k in range(10):
        a = k / 10 * math.tau
        c.ellipse(math.cos(a) * (hw - 3.4), math.sin(a) * (hw - 3.4), 3.3, 3.0, "stone" if k % 2 else "stone_light", 5.0)
    c.ellipse(0, 0, hw - 6, hw - 6, "black", 1.4)
    for a in (0.3, 1.35, 2.4):
        c.capsule([(-math.cos(a) * 8, -math.sin(a) * 8), (math.cos(a) * 8, math.sin(a) * 8)], 1.9, "bark", 4.0 + a)
    c.ellipse(0, 0, 3, 3, "embers", 7.0)


def log_bench(c, hw, hl):
    def at(x, y):
        off = y / (hl - 1)
        return ("bark" if _hash(int(x + 90) // 5, int(y + 30), 440) > 0.2 else "wood_dark", 6 * (0.4 + 0.6 * math.sqrt(1 - off * off))) if abs(off) <= 1 and abs(x) <= hw else None
    paint(c, -hw, -hl, hw, hl, at)
    c.box(-hw + 2, -2.4, hw - 2, 2.4, "heartwood", 6.4)


def tent(cloth):
    """Canvas over a ridge pole, open to the south, tied down with cords."""
    def draw(c, hw, hl):
        w = hw - 3
        def at(x, y):
            if abs(x) > w or not -hl + 2 <= y <= hl - 3:
                return None
            fold = 0.9 * (_hash(int(y + 200) // 6, int(x > 0), 450) - 0.5)
            seam = abs(y) % 13 < 1
            return cloth, 4 + 13 * (1 - abs(x) / w) - (0.8 if seam else 0) + fold
        paint(c, -w, -hl, w, hl, at)
        for y in range(9):                                                                          # the way in
            half = w * 0.52 * (1 - y / 9.5)
            c.box(-half, hl - 4 - y, half, hl - 3 - y, "void", 18.5)
        for side in (-1, 1):
            c.capsule([(side * w * 0.52, hl - 3.4), (side * 0.8, hl - 13)], 0.9, cloth, 19.5)
            for y in (-hl + 3, -1, hl - 4):
                c.capsule([(side * (w - 1), y), (side * hw, y + 1)], 0.6, "white", 3.0)
        c.capsule([(0, -hl + 1), (0, hl - 12)], 0.7, "wood_light", 19.0)
    return draw


def canoe(paint_name):
    def draw(c, hw, hl):
        def hull(x, y, shrink=0.0):
            half = (hw - shrink) * math.sqrt(max(0.0, 1 - (abs(y) / (hl - shrink)) ** 2.4))
            return abs(x) <= half
        paint(c, -hw, -hl, hw, hl, lambda x, y: (paint_name, 6.0) if hull(x, y) else None)
        paint(c, -hw, -hl, hw, hl, lambda x, y: ("wood" if int(y + 90) % 5 else "wood_dark", 6.0) if hull(x, y, 2.6) else None)
        for y in (-hl * 0.42, hl * 0.42):
            c.box(-hw * 0.7, y - 1.5, hw * 0.7, y + 1.5, "wood_light", 7.4)
        c.capsule([(-hw * 0.3, -hl * 0.3), (hw * 0.25, hl * 0.3)], 0.8, "heartwood", 8.0)
        c.ellipse(hw * 0.28, hl * 0.35, 1.8, 3.6, "heartwood", 8.2)
    return draw


def rowboat(c, hw, hl):
    def hull(x, y, shrink=0.0):
        t = (y + hl) / (2 * hl)
        half = (hw - shrink) * min(1.0, math.sqrt(max(0.0, (1 - t) * 2.4)))
        return abs(x) <= half and -hl + shrink <= y <= hl - shrink
    paint(c, -hw, -hl, hw, hl, lambda x, y: ("canvas_blue" if hull(x, y, 0) and not hull(x, y, 1.6) else "white", 7.0) if hull(x, y) else None)
    paint(c, -hw, -hl, hw, hl, lambda x, y: ("wood" if int(x + 90) % 4 else "wood_dark", 7.0) if hull(x, y, 3.4) else None)
    for y in (-hl * 0.5, 0, hl * 0.45):
        c.box(-hw * 0.72, y - 2.4, hw * 0.72, y + 2.4, "wood_light", 8.2)
    for side in (-1, 1):
        c.capsule([(side * (hw - 3), -hl * 0.55), (side * 4, hl * 0.35)], 0.9, "heartwood", 9.4)


def cooler(c, hw, hl):
    c.box(-hw + 1, -hl + 2, hw - 1, hl - 2, "canvas_blue", 6.0)
    c.box(-hw + 1, -hl + 2, hw - 1, -1, "white", 7.0)


def backpack(c, hw, hl):
    sub.rbox(c, -6, -6, 6, 5, 3, "canvas_orange", 6.0, True)
    sub.rbox(c, -4, 0, 4, 7, 2, "canvas_green", 7.0, True)
    c.capsule([(-6, -6.6), (6, -6.6)], 1.9, "quilt_blue", 7.0)


def cauldron(c, hw, hl):
    """A pot on three legs."""
    for a in (0.5, 2.6, 4.7):
        c.capsule([(0, 0), (math.cos(a) * 7, math.sin(a) * 7)], 0.9, "metal", 9.0)
    c.ellipse(0, 0, 5, 5, "metal_dark", 6.0)
    c.ellipse(0, 0, 3.6, 3.6, "terracotta", 6.6)


# --- The hunter's things ---------------------------------------------------------------------

def _hide_at(hw, hl, fur, dark, seed, height=1.2):
    """A hide spread out: the body, four legs, the darker back. For paint()."""
    def at(x, y):
        rag = (_noise(int(x) + 64, int(y) + 64, seed, 128) - 0.5) * 0.24
        inside = math.hypot(x / (hw * 0.62), (y - hl * 0.08) / (hl * 0.72)) < 1.0 + rag
        for sx in (-1, 1):
            for ax, ay, bx, by in ((0.3, -0.35, 0.86, -0.72), (0.3, 0.45, 0.84, 0.86)):
                px, py, qx, qy = sx * ax * hw, ay * hl, sx * bx * hw, by * hl
                t = max(0.0, min(1.0, ((x - px) * (qx - px) + (y - py) * (qy - py)) / ((qx - px) ** 2 + (qy - py) ** 2)))
                inside = inside or math.hypot(x - px - t * (qx - px), y - py - t * (qy - py)) < hl * (0.2 - 0.07 * t) * (1 + rag)
        if not inside:
            return None
        streak = _hash(int(x) + 64, (int(y) + 64) // 3, seed + 1)
        return (dark if abs(x) < hw * 0.14 + rag * 8 or streak > 0.86 else fur, height + streak * 0.3)
    return at


def pelt(wide, high, fur, dark, seed, head):
    """A pelt on the floor, with its head on or without."""
    def make():
        c = ms.Canvas((wide * 16, high * 16))
        hw, hl = wide * 8 - 2, high * 8 - 2
        paint(c, -hw, -hl, hw, hl, _hide_at(hw, hl, fur, dark, seed))
        if head:
            c.ellipse(0, -hl * 0.68, 6.4, 6.4, fur, 3.0)
            for side in (-1, 1):
                c.ellipse(side * 5, -hl * 0.68 + 3.4, 2.4, 2.4, dark, 3.6)
                c.ellipse(side * 2.4, -hl * 0.68 - 1.6, 0.9, 0.9, "black", 4.2)
            c.ellipse(0, -hl * 0.68 - 4.6, 2.8, 2.6, dark, 4.0)
            c.ellipse(0, -hl * 0.68 - 6.4, 1.2, 1.0, "black", 4.6)
        return Image.fromarray(c.render())
    return make


def gun_rack(c, hw, hl):
    """Two rifles on pegs."""
    c.box(-hw, -hl, hw, -hl + 3, "walnut", 9.0)
    for x in (-hw + 8, hw - 9):
        c.box(x - 1, -hl, x + 1, hl - 1, "wood", 8.0)
    for y, way in ((-1.6, 1), (3.6, -1)):
        c.capsule([(way * -20, y + 0.8), (way * -13, y)], 2.0, "oak", 10.0)
        c.capsule([(way * -13, y), (way * -2, y)], 1.4, "oak", 10.2)
        c.capsule([(way * -6, y - 0.4), (way * 20, y - 0.4)], 0.8, "metal_dark", 10.8)
        c.box(min(way * -9, way * -5), y - 0.8, max(way * -9, way * -5), y + 0.8, "metal", 11.2)


def trophy(c, hw, hl):
    """Antlers on a board."""
    sub.rbox(c, -5.5, -hl, 5.5, -hl + 6, 2, "walnut", 7.0)
    c.ellipse(0, -hl + 5, 2.8, 4.2, "bone", 9.0)
    for side in (-1, 1):
        c.capsule([(side * 2, -2), (side * 6, 1), (side * 11, 0), (side * 14, -4)], 1.0, "bone", 11.0)
        for x, y, u, v in ((6, 1, 7, 6), (10, 0.4, 12, 5), (8, 0.6, 8.4, -3.6)):
            c.capsule([(side * x, y), (side * u, v)], 0.8, "bone", 11.2)


def hide_frame(c, hw, hl):
    """A hide laced into a frame of poles to dry."""
    for y in (-hl + 2, hl - 2):
        c.capsule([(-hw + 1, y), (hw - 1, y)], 1.6, "bark", 5.0)
    for x in (-hw + 4, hw - 4):
        c.capsule([(x, -hl + 1), (x, hl - 1)], 1.6, "bark", 5.6)
    paint(c, -hw + 5, -hl + 3, hw - 5, hl - 3, _hide_at(hw - 5, hl - 3, "fur_fox", "fur_brown", 535, 4.0))
    for side in (-1, 1):
        for y in (-hl * 0.55, 0, hl * 0.55):
            c.capsule([(side * (hw - 5), y), (side * hw * 0.5, y * 0.8)], 0.5, "linen", 4.4)


def fur_bed(c, hw, hl):
    """A bed of trunks under furs."""
    for x in (-hw + 2.4, hw - 2.4):
        c.capsule([(x, -hl + 2), (x, hl - 2)], 2.2, "bark", 6.0)
    for y in (-hl + 2.6, hl - 2.6):
        c.capsule([(-hw + 2, y), (hw - 2, y)], 2.4, "bark", 8.0)
    c.box(-hw + 4, -hl + 4, hw - 4, hl - 4, "linen", 4.0)
    sub.rbox(c, -hw + 6, -hl + 6, hw - 6, -hl + 15, 3, "fur_grey", 7.0, True)
    def fur(x, y):
        edge = -hl + 19 + (_noise(int(x) + 64, 3, 536, 128) - 0.5) * 5
        if abs(x) > hw - 3 or y < edge or y > hl - 4:
            return None
        return ("fur_grey" if y < edge + 4 else "fur_brown" if _hash(int(x) + 64, (int(y) + 64) // 4, 537) < 0.8 else "walnut", 6.6 + _hash(int(x), int(y) // 3, 538) * 0.4)
    paint(c, -hw, -hl, hw, hl, fur)


def plank_table(c, hw, hl):
    """A table of planks between two logs to sit on."""
    for y in (-hl + 4, hl - 4):
        c.capsule([(-hw + 6, y), (hw - 6, y)], 3.4, "bark", 4.0)
        c.capsule([(-hw + 7, y - 0.8), (hw - 7, y - 0.8)], 1.4, "heartwood", 5.0)
    sub.grained(c, -hw, -10, hw, 10, "oak", "wood_dark", 7.0, True, 5)
    c.ellipse(-20, -2, 4, 4, "wood_light", 8.0)                                                 # a plate, a mug, a candle, a knife, a hide
    c.ellipse(-20, -2, 2.4, 2.4, "fur_fox", 8.6)
    c.ellipse(-10, 4, 2.2, 2.2, "metal", 9.0)
    c.ellipse(2, -1, 3, 3, "metal_dark", 8.0)
    c.ellipse(2, -1, 1.4, 1.4, "linen", 11.0)
    c.capsule([(12, 3), (15, 2)], 1.0, "walnut", 8.4)
    c.capsule([(16, 1.6), (22, -1)], 0.8, "axe", 8.4)


def fur_pile(c, hw, hl):
    """Hides one on top of the other, tied up."""
    for k, (fur, x, y) in enumerate((("fur_brown", 0, 0), ("fur_grey", 1.6, -1), ("fur_fox", -1, 0.6), ("fur_brown", 0.6, -0.8))):
        less = k * 1.7
        sub.rbox(c, -hw + 1 + less + x, -hl + 2 + less + y, hw - 2 - less + x, hl - 2 - less + y, 4, fur, 4.0 + k * 2, True)
    for x in (-4, 4):
        c.capsule([(x, -hl + 3), (x, hl - 3)], 0.7, "linen", 11.0)


THINGS = {
    "gun_rack": ((3, 1), gun_rack, "tall"), "trophy": ((2, 1), trophy, "box"), "hide_frame": ((3, 2), hide_frame, "box"), "bed_fur": ((3, 4), fur_bed, "box"),
    "plank_table": ((5, 3), plank_table, "box"), "fur_pile": ((2, 2), fur_pile, "box"),
    "oak_huge": ((7, 7), crown(11, "oak_leaf", "oak_deep", 9), "tree"), "oak_large": ((6, 6), crown(12, "oak_leaf", "oak_deep", 8), "tree"),
    "oak_wide": ((5, 5), crown(13, "oak_leaf", "oak_deep", 7), "tree"), "oak_young": ((3, 3), crown(14, "oak_leaf", "oak_deep", 5), "tree"),
    "maple_large": ((5, 5), crown(21, "autumn", "autumn_deep", 7), "tree"), "maple_young": ((3, 3), crown(22, "autumn", "autumn_deep", 5), "tree"),
    "willow_large": ((7, 7), willow(31), "tree"), "willow_young": ((4, 4), willow(32), "tree"),
    "pine_tall": ((5, 5), pine(41), "tree"), "pine_wide": ((4, 4), pine(42), "tree"), "pine_young": ((3, 3), pine(43), "tree"), "pine_small": ((2, 2), pine(44), "tree"),
    "birch_large": ((4, 4), birch(51), "tree"), "birch_young": ((3, 3), birch(52), "tree"),
    "dead_tree": ((5, 5), dead_tree(61), "trunk"), "dead_young": ((3, 3), dead_tree(62), "trunk"),
    "fallen_oak": ((3, 9), fallen("bark", 71), "shaped"), "fallen_pine": ((2, 7), fallen("bark", 72, False), "shaped"), "fallen_birch": ((2, 8), fallen("birch_bark", 73, False), "shaped"),
    "cut_logs": ((3, 3), cut_logs, "shaped"), "log_stack": ((4, 6), log_stack(4), "tall"), "log_stack_long": ((5, 9), log_stack(5), "tall"),
    "birch_stack": ((3, 6), log_stack(3, "birch_bark"), "tall"), "wood_rack": ((5, 2), wood_rack, "tall"),
    "chopping_block": ((2, 2), chopping_block, "box"), "stump_wide": ((2, 2), stump, "box"), "stump": ((1, 1), stump, "box"),
    "signpost": ((2, 1), signpost, "box"), "torch": ((1, 1), torch, "box"), "campfire": ((2, 2), campfire, "box"), "log_bench": ((4, 1), log_bench, "box"),
    "tent_green": ((4, 5), tent("canvas_green"), "tall"), "tent_orange": ((4, 5), tent("canvas_orange"), "tall"), "tent_blue": ((5, 6), tent("canvas_blue"), "tall"),
    "canoe_red": ((2, 6), canoe("car_red"), "shaped"), "canoe_green": ((2, 6), canoe("car_green"), "shaped"), "canoe_yellow": ((2, 6), canoe("slide_yellow"), "shaped"),
    "rowboat": ((3, 6), rowboat, "shaped"), "cooler": ((2, 1), cooler, "box"), "backpack": ((1, 1), backpack, "box"), "cauldron": ((1, 1), cauldron, "box"),
}


def lily(cells, seed):
    """Pads on the water, one in flower."""
    def make():
        image = Image.new("RGBA", (cells * 16, cells * 16))
        for k in range(2 + cells * 3):
            r = 2.6 + 2.4 * _hash(k, 1, seed)
            cx, cy = r + 1 + _hash(k, 2, seed) * (cells * 16 - 2 * r - 2), r + 1 + _hash(k, 3, seed) * (cells * 16 - 2 * r - 2)
            slit = _hash(k, 4, seed) * math.tau
            for y in range(cells * 16):
                for x in range(cells * 16):
                    dx, dy = x + 0.5 - cx, y + 0.5 - cy
                    far = math.hypot(dx, dy)
                    if far > r or far > 1 and abs((math.atan2(dy, dx) - slit + math.pi) % math.tau - math.pi) < 0.32:
                        continue
                    image.putpixel((x, y), ((30, 62, 36) if far > r - 1 else (66, 112, 58) if dx + dy < 0 else (48, 90, 48)) + (255,))
            if k == 1:
                for dx, dy, tone in ((0, 0, (240, 200, 90)), (1, 0, (236, 214, 224)), (-1, 0, (236, 214, 224)), (0, 1, (220, 170, 190)), (0, -1, (250, 236, 240))):
                    if 0 <= int(cx) + dx < cells * 16 and 0 <= int(cy) + dy < cells * 16:
                        image.putpixel((int(cx) + dx, int(cy) + dy), (*tone, 255))
        return image
    return make


def jetty():
    """Boards over the water: a way of 4 cells that widens to 8, on posts (9 x 15 cells)."""
    c = ms.Canvas((144, 240))
    parts = ((-37, -72, 37, 120), (-69, -121, 69, -39))                                    # (from the middle)
    parts = ((-37, -44, 37, 112), (-69, -118, 69, -36))
    for x0, y0, x1, y1 in parts:
        for y in range(int(y0), int(y1), 7):
            for x in range(int(x0) + int(_hash(y, 1, 520) * 3), int(x1) - int(_hash(y, 2, 520) * 3)):
                for k in range(7):
                    px, py = x + 72, y + k + 120
                    if 0 <= py < 240 and y + k < y1:
                        gap = k == 6
                        grain = _hash(x // 6, y + k, 521) < 0.22
                        c.material[py][px] = "wood_dark" if gap else "grey_wood" if _hash(y, 3, 520) > 0.72 else "wood"
                        c.height[py, px] = 0.4 if gap else 2.4 - (0.5 if grain else 0) + _hash(y, 4, 520) * 0.5
    for x, y in ((-34, 60), (34, 60), (-34, 10), (34, 10), (-66, -42), (66, -42), (-66, -115), (66, -115), (0, -115)):
        c.ellipse(x, y, 3.4, 3.4, "wood_dark", 7.0)
        c.ellipse(x, y, 1.8, 1.8, "wood_light", 7.6)
    return Image.fromarray(c.render())


FLAT = {
    "pelt_bear": pelt(4, 5, "fur_brown", "walnut", 531, True), "pelt_deer": pelt(3, 3, "fur_fox", "fur_brown", 533, False), "pelt_wolf": pelt(3, 4, "fur_grey", "black", 534, True),
    "jetty": jetty, "lily_1": lily(1, 81), "lily_2": lily(2, 82), "lily_3": lily(2, 83)}


# --- Bushes, reeds, water: tiles --------------------------------------------------------------

def _berries(x, y):
    n = _noise(x, y, 5) + _noise(x // 2, y // 2, 6) * 0.8
    if (x * 5 + y * 3) % 16 in (0, 1) and (x + y * 3) % 8 in (2, 3):
        return "petal_red", 2.6
    return ("leaf" if n > 0.5 else "leaf_dark"), n * 1.6


def _fern(x, y):
    """Fronds that bend away to both sides."""
    k, row = x % 8, y % 8
    if k == 4:
        return "moss", 2.4
    side = abs(k - 4)
    return (("moss" if (row + side) % 3 else "leaf_dark"), 2.0 - side * 0.35 if (row + side) % 3 else 0.0)


def _juniper(x, y):
    n = _noise(x, y, 460)
    return ("pine_tip" if (x + y) % 4 == 0 and n > 0.3 else "pine"), n * 1.8 + (1.0 if (x - y) % 5 == 0 else 0.0)


def _bramble(x, y):
    """Thorny canes across one another, dry leaves between them."""
    if (x + 2 * y) % 11 == 0 or (2 * x - y) % 13 == 0:
        return "wood_light", 2.6
    n = _noise(x, y, 461)
    return ("autumn_deep" if n > 0.82 else "oak_leaf" if n > 0.45 else "oak_deep"), n * 1.8


def _sedge(x, y):
    """Reeds with brown heads."""
    k = (x + (y // 5) * 3) % 5
    if k == 2 and y % 8 < 4:
        return "bark", 2.4
    return ("willow" if k in (1, 3) else "willow_deep"), (1.4 if k in (1, 3) else 0.2) + _noise(x, y, 462) * 0.5


def _thorns(x, y):
    """Bare grey canes with thorns, crossed and dense, dark between them, a few leaves."""
    cane = min((x + y) % 8, (x - y + 3) % 9, (x + 3 * y) % 13)
    if cane == 0:
        return ("birch_bark" if (x * 3 + y) % 11 == 0 else "grey_wood"), 2.8
    n = _noise(x, y, 463)
    return ("moss" if n > 0.86 else "pine" if n > 0.45 else "black"), n * 1.5


BUSHES = {"berry": _berries, "fern": _fern, "juniper": _juniper, "bramble": _bramble}


def bushes():
    ordinary = ms.pattern
    ms.pattern = lambda name, x, y, along_x=True: BUSHES[name](x, y) if name in BUSHES else _sedge(x, y) if name == "sedge" else ordinary(name, x, y, along_x)
    folder = os.path.join(ms.OUT, "outdoor", "forest")
    for part in ("tiles", "fills"):
        os.makedirs(os.path.join(folder, part), exist_ok=True)
    made = {}
    for name in BUSHES:
        ms.TILE_KINDS["bush_" + name] = ("area", 1, name, 5.0)
        made["bush_" + name] = image = ms.tile_atlas("bush_" + name)
        image.save(os.path.join(ms.OUT, "tiles", "bush_" + name + ".png"))
        del ms.TILE_KINDS["bush_" + name]
    BUSHES["thicket"] = _thorns
    ms.TILE_KINDS["thicket"] = ("area", 2, "thicket", 5.0)
    made["thicket"] = ms.tile_atlas("thicket")
    made["thicket"].save(os.path.join(ms.OUT, "tiles", "thicket.png"))
    ms.fill_texture("thicket").save(os.path.join(ms.OUT, "fills", "thicket.png"))
    del ms.TILE_KINDS["thicket"]
    kept = ms.TILE_KINDS["wheat"]
    ms.TILE_KINDS["wheat"] = ("line", 2, "sedge", 6.0)
    made["sedge"] = ms.tile_atlas("wheat")
    made["sedge"].save(os.path.join(folder, "tiles", "wheat.png"))
    ms.fill_texture("wheat").save(os.path.join(folder, "fills", "wheat.png"))
    ms.TILE_KINDS["wheat"] = kept
    ms.pattern = ordinary
    return made


def water():
    """The atlas of the water's cells: a bank of earth, wet at its foot, along each open side; the rest is KEY."""
    atlas = Image.new("RGBA", (64, 64))
    for mask in range(16):
        cover = ms._tile_shape("area", 16, mask) > 0
        for y in range(16):
            for x in range(16):
                if not cover[y, x]:
                    continue
                rim = min(x if not mask & 8 else 99, 15 - x if not mask & 2 else 99, y if not mask & 1 else 99, 15 - y if not mask & 4 else 99)
                for dy in range(-3, 4):
                    for dx in range(-3, 4):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < 16 and 0 <= ny < 16 and not cover[ny, nx]:
                            rim = min(rim, math.hypot(dx, dy) - 1)
                n = _noise(x, y, 470)
                v = int((n - 0.5) * 18)
                tone = (74 + v, 62 + v, 44 + v, 255) if rim < 1 else (54 + v, 46 + v, 34 + v, 255) if rim < 2 or rim < 3 and n > 0.55 else KEY
                atlas.putpixel(((mask % 4) * 16 + x, (mask // 4) * 16 + y), tone)
    return atlas


# --- The ground --------------------------------------------------------------------------------

SIDE = 128


def _wrap(image, x, y, tone):
    image[int(y) % SIDE, int(x) % SIDE] = tone


def _clouds(x, y, seed, sizes=(32, 16, 8)):
    """Smooth noise that repeats after SIDE pixels, 0..1."""
    total = 0.0
    for k, size in enumerate(sizes):
        n = SIDE // size
        gx, gy = x / size, y / size
        x0, y0 = int(gx), int(gy)
        fx, fy = gx - x0, gy - y0
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        at = lambda i, j: _hash((x0 + i) % n, (y0 + j) % n, seed + k)
        total += ((at(0, 0) * (1 - fx) + at(1, 0) * fx) * (1 - fy) + (at(0, 1) * (1 - fx) + at(1, 1) * fx) * fy) * (0.55, 0.3, 0.15)[k]
    return total


def grass():
    """Blades of grass, light and dark tussocks: grey, multiplied by the ground's colour in the game."""
    image = np.zeros((SIDE, SIDE, 3))
    for y in range(SIDE):
        for x in range(SIDE):
            image[y, x] = 176 + _clouds(x, y, 480) * 62 + (_noise(x, y, 481, SIDE) - 0.5) * 20
    for k in range(1500):
        x, y = _hash(k, 1, 482) * SIDE, _hash(k, 2, 482) * SIDE
        lean = (_hash(k, 3, 482) - 0.5) * 1.6
        light = 0.82 + _hash(k, 4, 482) * 0.4
        for step in range(2 + int(_hash(k, 5, 482) * 4)):
            px, py = int(x + lean * step * 0.6) % SIDE, int(y - step) % SIDE
            image[py, px] = np.clip(image[py, px] * (light + step * 0.04), 90, 255)
        px, py = int(x) % SIDE, int(y + 1) % SIDE
        image[py, px] *= 0.8
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8))


def litter():
    """Fallen leaves over one another."""
    image = np.zeros((SIDE, SIDE, 3))
    for y in range(SIDE):
        for x in range(SIDE):
            v = 0.75 + _clouds(x, y, 490) * 0.4 + (_noise(x, y, 491, SIDE) - 0.5) * 0.2
            image[y, x] = np.array((62, 46, 32)) * v
    tones = ((112, 70, 34), (92, 58, 32), (128, 88, 42), (84, 66, 38), (104, 50, 28), (70, 50, 34), (120, 102, 56))
    for k in range(820):
        cx, cy, a = _hash(k, 1, 492) * SIDE, _hash(k, 2, 492) * SIDE, _hash(k, 3, 492) * math.pi
        long, wide = 2.2 + _hash(k, 4, 492) * 1.8, 1.1 + _hash(k, 5, 492) * 0.8
        tone = np.array(tones[int(_hash(k, 6, 492) * len(tones))]) * (0.72 + 0.4 * _hash(k, 7, 492))
        for dy in range(-5, 6):
            for dx in range(-5, 6):
                u, v = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
                d = (u / long) ** 2 + (v / wide) ** 2
                if d <= 1:
                    _wrap(image, cx + dx, cy + dy, tone * (1.22 if abs(v) < 0.5 else 0.8 if v > 0.4 else 1.0))
                elif d <= 1.9 and v > 0:
                    image[int(cy + dy) % SIDE, int(cx + dx) % SIDE] *= 0.86
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8))


def dirt():
    """Bare trodden earth with pebbles and cracks."""
    image = np.zeros((SIDE, SIDE, 3))
    for y in range(SIDE):
        for x in range(SIDE):
            v = 0.72 + _clouds(x, y, 500) * 0.5 + (_noise(x, y, 501, SIDE) - 0.5) * 0.16
            image[y, x] = np.array((86, 70, 50)) * v
    for k in range(90):
        cx, cy, r = _hash(k, 1, 502) * SIDE, _hash(k, 2, 502) * SIDE, 0.7 + _hash(k, 3, 502) * 1.5
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                if math.hypot(dx, dy) <= r:
                    _wrap(image, cx + dx, cy + dy, np.array((118, 108, 92)) * (1.15 if dx + dy < 0 else 0.85))
    return Image.fromarray(np.clip(image, 0, 255).astype(np.uint8))


# What covers the ground here and there, 8 of each, 16 x 16 pixels (GroundCover.Kind, in this order).
COVER = ("tuft", "tall", "leaves", "sticks", "daisies", "wildflowers", "pebbles", "mushrooms", "clover", "ferns", "dry", "branch", "dust", "damp", "crack", "rubble", "prairie", "straw", "seeds",
         "paper", "scrap", "splinters", "card", "wrap", "cans", "butts", "rag", "shards", "grit", "scuff")


def cover():
    sheet = Image.new("RGBA", (8 * 16, len(COVER) * 16))
    for row, kind in enumerate(COVER):
        for k in range(8):
            cell = np.zeros((16, 16, 4), dtype=np.uint8)
            h = lambda n, m=0: _hash(k * 31 + n, m, 510 + row)
            def dot(x, y, tone):
                if 0 <= x < 16 and 0 <= y < 16:
                    cell[int(y), int(x)] = (*[max(0, min(255, int(c))) for c in tone], 255)
            def blade(x, y, high, lean, tone):
                for s in range(high):
                    dot(x + lean * s * s / max(high, 1) * 0.5, y - s, [c * (0.65 + 0.5 * s / high) for c in tone])
            if kind in ("tuft", "tall", "dry"):
                tone = (92, 128, 62) if kind != "dry" else (150, 134, 86)
                count, high = (7, 5) if kind != "tall" else (13, 10)
                for n in range(count):
                    blade(3.5 + n * 9 / count + h(n) * 1.5, 13 - int(h(n, 1) * 3), int(high * (0.6 + 0.6 * h(n, 2))), (n / count - 0.5) * 1.5 + h(n, 3) * 0.4, [c * (0.8 + h(n, 4) * 0.4) for c in tone])
            elif kind in ("prairie", "straw", "seeds"): # long grass, laid over by the wind
                tone = {"prairie": (134, 138, 66), "straw": (186, 160, 88), "seeds": (156, 146, 74)}[kind]
                for n in range(17 if kind != "seeds" else 12):
                    x, high, lean = 1.0 + n * 12 / 17 + h(n) * 1.5, int(8 + h(n, 2) * 7), 0.5 + h(n, 3) * 0.7
                    y = 15 - int(h(n, 1) * 4)
                    blade(x, y, high, lean, [c * (0.74 + h(n, 4) * 0.46) for c in tone])
                    if kind == "seeds" and n % 2:
                        tip = x + lean * (high - 1) ** 2 / high * 0.5
                        for s in range(3):
                            dot(tip + s * 0.4, y - high + 1 - s, (206, 176, 112) if s % 2 else (168, 132, 78))
            elif kind == "leaves":
                for n in range(3 + int(h(9) * 4)):
                    cx, cy, a = 2 + h(n) * 12, 2 + h(n, 1) * 12, h(n, 2) * math.pi
                    tone = ((168, 98, 40), (142, 74, 34), (184, 138, 58), (122, 84, 44))[int(h(n, 3) * 4)]
                    for t in (-1.5, -0.7, 0, 0.7, 1.5):
                        dot(cx + math.cos(a) * t, cy + math.sin(a) * t, tone)
                    dot(cx - math.sin(a), cy + math.cos(a), [c * 0.75 for c in tone])
                    dot(cx + math.sin(a), cy - math.cos(a), [c * 1.15 for c in tone])
            elif kind in ("sticks", "branch"):
                for n in range(1 if kind == "branch" else 2 + int(h(9) * 2)):
                    a, long = h(n, 2) * math.pi, 14 if kind == "branch" else 4 + h(n, 3) * 5
                    cx, cy = (8, 8) if kind == "branch" else (4 + h(n) * 8, 4 + h(n, 1) * 8)
                    for s in range(int(long * 1.4)):
                        t = s / 1.4 - long / 2
                        x, y = cx + math.cos(a) * t, cy + math.sin(a) * t + math.sin(t * 0.6) * 0.6
                        dot(x, y + 1, (44, 32, 24))
                        dot(x, y, (124, 94, 62) if s % 5 else (96, 70, 46))
                    if kind == "branch":
                        for s, side in ((-3, 1), (1, -1), (4, 1)):
                            for t in range(4):
                                dot(cx + math.cos(a) * s + math.cos(a + side * 0.9) * t, cy + math.sin(a) * s + math.sin(a + side * 0.9) * t, (110, 82, 54))
            elif kind in ("daisies", "wildflowers"):
                for n in range(3 + int(h(9) * 3)):
                    x, y = int(2 + h(n) * 11), int(3 + h(n, 1) * 10)
                    petal = (226, 224, 212) if kind == "daisies" else ((150, 96, 190), (200, 74, 78), (222, 180, 76), (96, 124, 206))[int(h(n, 2) * 4)]
                    for s in range(1, 3):
                        dot(x, y + s, (62, 98, 46))
                    for dx, dy in ((0, -1), (1, 0), (-1, 0), (0, 1)):
                        dot(x + dx, y + dy, [c * (1.0 if dx + dy < 0 else 0.82) for c in petal])
                    dot(x, y, (232, 186, 70) if kind == "daisies" else [c * 0.55 for c in petal])
            elif kind == "pebbles":
                for n in range(2 + int(h(9) * 4)):
                    cx, cy, r = 2 + h(n) * 11, 3 + h(n, 1) * 10, 0.8 + h(n, 2) * 1.5
                    for dy in range(-3, 4):
                        for dx in range(-3, 4):
                            if math.hypot(dx, dy * 1.2) <= r:
                                dot(cx + dx, cy + dy, (136, 134, 130) if dx + dy < 0 else (92, 92, 94))
                    dot(cx + r, cy + r, (40, 40, 40))
            elif kind == "mushrooms":
                for n in range(2 + int(h(9) * 3)):
                    x, y = int(3 + h(n) * 9), int(4 + h(n, 1) * 8)
                    cap = (186, 54, 40) if k < 4 else (168, 122, 74)
                    for dx in range(-2, 3):
                        dot(x + dx, y, [c * (1.1 if dx < 0 else 0.85) for c in cap])
                        if abs(dx) < 2:
                            dot(x + dx, y - 1, [c * 1.1 for c in cap])
                    if k < 4:
                        dot(x - 1, y - 1, (236, 230, 220))
                        dot(x + 1, y, (236, 230, 220))
                    dot(x, y + 1, (222, 212, 192))
                    dot(x, y + 2, (184, 174, 154))
            elif kind == "clover":
                for n in range(26):
                    a, r = h(n) * math.tau, math.sqrt(h(n, 1)) * 6.5
                    dot(8 + math.cos(a) * r, 8 + math.sin(a) * r, [c * (0.75 + 0.5 * h(n, 2)) for c in (66, 104, 54)])
            elif kind in ("dust", "damp"):
                for y in range(16):
                    for x in range(16):
                        far = math.hypot(x - 7.5, y - 7.5) / 7.8 + (_noise(x + k * 16, y, 531 + row, 128) - 0.5) * 0.7
                        if far < 1.0:
                            tone, most = ((128, 118, 100), 76) if kind == "dust" else ((16, 18, 20), 110)
                            cell[y, x] = (*tone, int(most * min(1.0, (1.0 - far) * 2.0) // 12 * 12))
            elif kind == "crack":
                x, y, a = 1.0 + h(1) * 3, 2.0 + h(2) * 11, (h(3) - 0.5) * 1.2
                for s in range(15):
                    dot(x, y, (26, 26, 28))
                    if s == 7:
                        for t in range(1, 5):
                            dot(x + t * 0.6, y - t * (1 if h(4) > 0.5 else -1), (32, 32, 34))
                    a += (h(s, 5) - 0.5) * 1.1
                    x, y = x + max(math.cos(a), 0.3), y + math.sin(a)
            elif kind == "rubble":
                for n in range(4 + int(h(9) * 5)):
                    cx, cy = 2 + h(n) * 11, 2 + h(n, 1) * 11
                    tone = (112, 74, 60) if h(n, 2) > 0.6 else (104, 102, 98)
                    dot(cx, cy, tone)
                    dot(cx + 1, cy, [c * 0.8 for c in tone])
                    dot(cx, cy + 1, [c * 0.6 for c in tone])
            elif kind == "paper": # sheets, some crumpled
                for n in range(1 + int(h(9) * 2.4)):
                    cx, cy, a, crumpled = 4.5 + h(n) * 7, 4.5 + h(n, 1) * 7, h(n, 2) * math.pi, h(n, 3) > 0.7
                    tone = ((178, 174, 160), (164, 156, 134), (150, 156, 160))[int(h(n, 4) * 3)]
                    for y in range(16):
                        for x in range(16):
                            u, v = (x + 0.5 - cx) * math.cos(a) + (y + 0.5 - cy) * math.sin(a), -(x + 0.5 - cx) * math.sin(a) + (y + 0.5 - cy) * math.cos(a)
                            if crumpled and math.hypot(u, v) < 2.1:
                                dot(x, y, [c * (0.7 + 0.4 * h(x, y)) for c in tone])
                            elif not crumpled and abs(u) < 2.4 and abs(v) < 3.3:
                                dot(x, y, [c * (0.72 if int(v + 9) % 2 and abs(u) < 1.6 and abs(v) < 2.6 else 1.0) for c in tone])
            elif kind == "scrap": # nuts, bolts, washers, bits of wire
                for n in range(3 + int(h(9) * 4)):
                    x, y, what = int(2 + h(n) * 11), int(2 + h(n, 1) * 11), h(n, 2)
                    tone = (134, 138, 144) if h(n, 3) > 0.35 else (130, 92, 62)
                    if what < 0.35: # a nut
                        for dx, dy in ((0, 0), (1, 0), (2, 0), (0, 1), (2, 1), (0, 2), (1, 2), (2, 2)):
                            dot(x + dx, y + dy, [c * (1.1 if dx + dy < 2 else 0.7) for c in tone])
                    elif what < 0.75: # a bolt
                        for s in range(4):
                            dot(x + s, y + (s if h(n, 4) > 0.5 else 0), [c * (1.1 if s else 0.8) for c in tone])
                        dot(x, y + 1, tone)
                    else: # wire
                        for s in range(7):
                            dot(x + s * 0.8, y + math.sin(s * 0.9) * 1.6, ((150, 74, 34), (46, 46, 52), (52, 84, 124))[int(h(n, 5) * 3)])
            elif kind == "splinters": # off the pallets
                for n in range(3 + int(h(9) * 4)):
                    x, y, a, long = 3 + h(n) * 10, 3 + h(n, 1) * 10, h(n, 2) * math.pi, 2 + int(h(n, 3) * 5)
                    for s in range(long):
                        dot(x + math.cos(a) * s, y + math.sin(a) * s, [c * (0.8 + 0.4 * h(n, 4)) for c in (146, 110, 70)])
            elif kind == "card": # torn cardboard
                cx, cy, a = 7.5, 7.5, h(2) * math.pi
                for y in range(16):
                    for x in range(16):
                        u, v = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
                        if abs(u) < 3 + h(3) * 3 + (h(int(v) + 20, 6) - 0.5) * 2 and abs(v) < 2.4 + h(4) * 2.4:
                            dot(x, y, [c * (0.78 if abs(u) < 0.6 else 1.0 if v < 1 else 0.88) for c in (138, 106, 70)])
            elif kind == "wrap": # plastic foil and strapping
                if k % 2:
                    for y in range(16):
                        for x in range(16):
                            d = 1.0 - math.hypot((x - 7.5) / 6.5, (y - 7.5) / 4.5) + (_noise(x + k * 16, y, 560, 128) - 0.5) * 0.9
                            if d > 0.12:
                                cell[y, x] = (176, 190, 200, 120 if h(x + y, 7) > 0.75 else 52)
                else:
                    x, y, a = 2.0, 4 + h(2) * 8, (h(3) - 0.5)
                    for s in range(15):
                        dot(x, y, (156, 134, 52) if k % 4 else (74, 104, 134))
                        a += (h(s, 5) - 0.5) * 1.3
                        x, y = x + math.cos(a), y + math.sin(a)
            elif kind == "cans": # a crushed can, a cup, a bottle
                x, y = int(4 + h(1) * 6), int(4 + h(2) * 6)
                tone = ((150, 52, 46), (142, 148, 154), (62, 96, 132), (188, 182, 168), (66, 104, 70))[int(h(3) * 5)]
                wide, high = ((6, 3), (4, 4), (7, 3))[k % 3]
                for dy in range(high):
                    for dx in range(wide):
                        if (dx in (0, wide - 1)) and (dy in (0, high - 1)):
                            continue
                        dot(x + dx, y + dy, [c * (1.2 if dy == 0 else 0.65 if dy == high - 1 else 1.0) for c in (tone if 0 < dx < wide - 1 else (150, 152, 156))])
            elif kind == "butts": # cigarette ends, bottle caps, crumbs
                for n in range(3 + int(h(9) * 4)):
                    x, y = int(2 + h(n) * 11), int(2 + h(n, 1) * 11)
                    if h(n, 2) > 0.3:
                        dot(x, y, (186, 180, 166)); dot(x + 1, y + (n % 2), (178, 172, 158)); dot(x + 2, y + (n % 2), (172, 112, 58))
                    else:
                        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
                            dot(x + dx, y + dy, (150, 122, 52) if dx + dy < 2 else (96, 76, 34))
            elif kind == "rag": # a rag or a glove
                tone = ((116, 60, 54), (84, 96, 112), (126, 116, 92), (150, 112, 52))[k % 4]
                for y in range(16):
                    for x in range(16):
                        d = 1.0 - math.hypot((x - 7.5) / 5.4, (y - 7.5) / 4.0) + (_noise(x + k * 16, y, 565, 128) - 0.5) * 0.9
                        if d > 0.2:
                            dot(x, y, [c * (0.7 + 0.5 * _noise(x * 2 + k * 16, y, 566, 128)) for c in tone])
            elif kind == "shards": # glass
                for n in range(5 + int(h(9) * 5)):
                    x, y = int(2 + h(n) * 12), int(2 + h(n, 1) * 12)
                    tone = (126, 158, 168) if k % 3 else (84, 122, 84)
                    dot(x, y, [c * 1.25 for c in tone])
                    if h(n, 2) > 0.4:
                        dot(x + 1, y, tone); dot(x, y + 1, [c * 0.7 for c in tone])
            elif kind == "grit": # dust and crumbs: the floor is not clean anywhere
                for n in range(26):
                    x, y = int(h(n) * 16), int(h(n, 1) * 16)
                    light = h(n, 2) > 0.55
                    cell[y, x] = (*((150, 144, 130) if light else (16, 15, 14)), 74 if light else 96)
            elif kind == "scuff": # scratches of what was dragged about
                for n in range(2 + int(h(9) * 2)):
                    x, y, a = 2 + h(n) * 8, 2 + h(n, 1) * 12, (h(4) - 0.5) * 2.4 + (h(n, 5) - 0.5) * 0.3
                    for s in range(5 + int(h(n, 3) * 8)):
                        px, py = int(x + math.cos(a) * s), int(y + math.sin(a) * s)
                        if 0 <= px < 16 and 0 <= py < 16 and h(s, 30 + n) > 0.2:
                            cell[py, px] = (*((154, 154, 150) if n % 2 else (14, 14, 15)), 62)
            else: # ferns: fronds from the middle
                for n in range(6):
                    a = n / 6 * math.tau + h(1)
                    for s in range(1, 8):
                        x, y = 8 + math.cos(a) * s, 8 + math.sin(a) * s * 0.9
                        dot(x, y, (58, 92, 44))
                        if s % 2 and s < 7:
                            for side in (-1, 1):
                                for w in (1, 2) if s < 5 else (1,):
                                    dot(x - math.sin(a) * side * w, y + math.cos(a) * side * w, (88, 130, 60) if side < 0 else (70, 108, 50))
            sheet.paste(Image.fromarray(cell), (k * 16, row * 16))
    return sheet


def main(preview=None):
    images = sub.write(THINGS, FLAT)
    images.update(bushes())
    for name, make in (("tiles/water", water), ("ground/grass", grass), ("ground/litter", litter), ("ground/dirt", dirt), ("ground/cover", cover)):
        images[name] = image = make()
        image.save(os.path.join(ms.OUT, name + ".png"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        sub._preview(images, os.path.join(preview, "nature.png"))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
