"""What stands beyond the edge of the outdoor maps (EdgeWoods, EdgeStreet): sprites/edges/woods.png and street.png.

    python tools/edge_sprites.py [--preview OUT.png]

A picture is made of columns 48 wide and 96 high; row 0 is the foot. First come the trees and the slices of the
wood, in street.png the pieces of the suburb after them (PIECES). Alpha 200 is a light of its own (a lit window).
"""
import math
import os
import sys

import numpy as np
from PIL import Image

import hospital_sprites as h
from hospital_sprites import _hash, _n

W, H = h.WOOD
GLOW = 200
WHITE = (176, 172, 162)


def _boards(x, y, tone, seed):
    """Clapboard: a shadow under every board."""
    v = 0.66 if y % 5 == 0 else 1.04 if y % 5 == 4 else 1.0
    v *= 0.94 + 0.1 * _n(x, y // 5 * 7, seed, 22) + 0.05 * (_hash(x, y, seed + 1) - 0.5)
    if (x + y // 5 * 37) % 90 == 0:
        v *= 0.8
    return tuple(t * v for t in tone)


def _wall(x, y, tone, seed, brick):
    if y < 7:
        v = 74 + (_n(x, y, seed + 2, 6) - 0.5) * 22 - (26 if y == 6 else 0)
        return (v, v, v + 2)
    if brick:
        return h._bricks(x, y, tone, tuple(t * 0.55 for t in tone), 8, 4, seed)
    return _boards(x, y, tone, seed)


def _pane(x, y, at, low, wide, high, lit, seed, shutters=None):
    """A sash window with its frame and sill, lit or dark; None beside it."""
    u, v = x - at, y - low
    if shutters and 0 <= v < high and (-9 <= u < -1 or wide + 1 <= u < wide + 9):
        return tuple(t * (0.7 if v % 3 == 0 else 1.0) for t in shutters)
    if -2 <= u < wide + 2 and -4 <= v < -1:
        return tuple(t * 0.8 for t in WHITE)
    if not (0 <= u < wide and 0 <= v < high):
        return None
    if u < 2 or u >= wide - 2 or v < 2 or v >= high - 2 or abs(v - high // 2) < 1 or u == wide // 2:
        return WHITE
    curtain = min(u, wide - 1 - u) < 3 + (high - v) * 0.12 + (_hash(u // 2, 0, seed) > 0.6)
    if lit:
        c = (214, 156, 84) if curtain else (246, 206, 118)
        return c + (GLOW,)
    if curtain:
        return (70, 72, 82)
    return (62, 78, 96) if (u + v) % 17 < 3 else (26, 32, 44)


def _face(k):
    """The back of a house, 192 wide: no door, small windows and what hangs and leans there; above row 60 its gable."""
    tone, brick, lit, shutters = (
        ((186, 176, 140), False, (0,), (58, 80, 66)), ((110, 132, 150), False, (3,), None),
        ((136, 78, 62), True, (1,), None), ((150, 164, 138), False, (), (92, 62, 50)))[k]
    # (from the left, from below, wide, high), the last one of the bathroom: frosted
    windows = (((28, 22, 24, 26), (118, 22, 24, 26), (160, 32, 14, 14)), ((16, 26, 30, 22), (78, 30, 20, 18), (140, 32, 14, 14)),
               ((22, 26, 20, 22), (126, 24, 34, 24), (76, 32, 14, 14)), ((34, 22, 24, 26), (138, 22, 24, 26), (94, 34, 14, 12)))[k]
    meter, cooler, wood, pipe = ((90, 152, None, 182), (118, None, 60, 6), (104, None, 40, 182), (76, 100, None, 8))[k]

    def at(x, y):
        if pipe <= x < pipe + 3 and y < 58:                                     # the down-pipe
            return (118, 118, 116) if x == pipe + 1 else (74, 74, 76)
        if (x < 4 or x >= 188) and y >= 7 and not brick:
            return tuple(t * (0.7 if x in (3, 188) else 1.0) for t in WHITE)
        if 57 <= y < 61:
            return tuple(t * (0.6 if y == 57 else 0.95) for t in WHITE)
        for n, (left, low, wide, high) in enumerate(windows):
            c = _pane(x, y, left, low, wide, high, n in lit, 400 + n + k, shutters if n < 2 else None)
            if c:
                if n == 2 and c in ((26, 32, 44), (62, 78, 96), (70, 72, 82)):
                    return (92, 104, 108)
                return c
        c = _pane(x, y, 88, 68, 16, 13, 3 in lit, 410 + k)
        if c:
            return c
        u, v = x - meter, y - 20                                                # the meter and its cable
        if 0 <= u < 9 and 0 <= v < 12:
            return (52, 54, 56) if u in (0, 8) or v in (0, 11) else (170, 176, 174) if (u - 4) ** 2 + (v - 7) ** 2 < 8 else (116, 120, 122)
        if u == 4 and 12 <= v < 37:
            return (48, 48, 50)
        if cooler is not None and 0 <= x - cooler < 26 and 3 <= y < 20:         # the outdoor part of an air conditioner
            u, v = x - cooler, y - 3
            far = ((u - 10) ** 2 + (v - 8) ** 2) ** 0.5
            if u in (0, 25) or v in (0, 16):
                return (92, 92, 90)
            return (58, 60, 62) if far < 7 and int(far) % 2 == 0 else (84, 86, 88) if far < 7 else (150, 150, 144)
        if wood is not None and 0 <= x - wood < 30 and y < 19 - (3 if (x - wood) // 6 in (0, 4) else 0):    # firewood
            u, v = (x - wood + y // 6 * 3) % 6, y % 6
            far = ((u - 2.5) ** 2 + (v - 2.5) ** 2) ** 0.5
            return (44, 34, 28) if far > 2.9 else (176, 138, 92) if far < 2 else (108, 80, 54)
        if 8 <= (x - 100 - k * 9) < 14 and 50 <= y < 54:                        # a vent
            return (70, 72, 74) if y % 2 else (140, 140, 136)
        c = _wall(x, y, tone, 420 + k * 5, brick)
        grime = _n(x, 0, 440 + k, 9) * 16
        return tuple(t * (0.84 if 7 <= y < 7 + grime else 1.0) for t in c)
    return at


def _side(k):
    """The narrow side of the same house, 96 wide."""
    tone, brick = ((186, 176, 140), (110, 132, 150), (136, 78, 62), (150, 164, 138))[k], k == 2

    def at(x, y):
        if 57 <= y < 61:
            return tuple(t * (0.6 if y == 57 else 0.95) for t in WHITE)
        c = _pane(x, y, 34, 24, 24, 26, k == 0, 450 + k)
        if c:
            return c
        if 80 <= x < 83 and y < 58:                                             # the down-pipe
            return (118, 118, 116) if x == 81 else (74, 74, 76)
        return _wall(x, y, tone, 420 + k * 5, brick)
    return at


def _roof(k):
    tone = ((74, 66, 70), (92, 54, 46), (62, 70, 80), (84, 70, 56))[k]

    def at(x, y):
        row = y // 6
        if y % 6 == 0:
            return tuple(t * 0.45 for t in tone)
        u = (x + row % 2 * 4) % 48
        v = 0.86 + 0.3 * _hash(u // 8, row, 460 + k) - (0.3 if u % 8 == 0 else 0) + (0.1 if y % 6 == 1 else 0)
        return tuple(t * v for t in tone)
    return at


def _board_fence(x, y):
    """Tall boards, dog-eared; a post at the left."""
    if x < 5:
        return None if y >= 43 else tuple(t * (0.7 if x == 4 else 1.0) for t in (112, 84, 60))
    b, u = (x - 5) // 7, (x - 5) % 7
    top = 38 + int(_hash(b, 0, 470) * 4) - (2 if u in (0, 6) else 0)
    if y >= top or u == 6 and y > 1 or (_hash(b, 1, 471) > 0.86 and y > 27):
        return None if y >= top or u != 6 else (30, 24, 22)
    v = 0.84 + 0.26 * _hash(b, 2, 472) + (_n(x * 3, y * 0.5, 473, 5) - 0.5) * 0.3 - (0.24 if y < 3 else 0)
    if y in (10, 31):
        v *= 0.7
    if _n(x, y, 474, 8) > 0.7 and y < 14:
        return (60 * v, 78 * v, 48 * v)
    return tuple(t * v for t in (130, 98, 68))


def _pickets(x, y):
    """A white picket fence."""
    u = x % 8
    if y in (6, 7, 8, 18, 19, 20) and u >= 5:
        return tuple(t * 0.72 for t in WHITE)
    if u < 5 and y < 27 - abs(u - 2) * 1.5:
        v = 1.0 - (0.22 if u == 4 else 0) - (0.3 if y < 3 else 0) - 0.12 * _hash(x // 8, 0, 480) - (0.25 if _n(x, y, 481, 4) > 0.75 else 0)
        return tuple(t * v for t in WHITE)
    return None


def _barrier(x, y):
    """A road block: striped boards on legs, a lamp on it."""
    if 14 <= y < 22 or 27 <= y < 35:
        rim = y in (14, 21, 27, 34)
        c = (178, 62, 46) if (x + y) % 16 < 8 else (184, 178, 164)
        return tuple(t * (0.6 if rim else 1.0) for t in c)
    if x in (7, 8, 9, 38, 39, 40) and y < 37:
        return (92, 92, 94)
    if 21 <= x < 27 and 35 <= y < 42:
        return (252, 176, 60, GLOW) if 22 <= x < 26 and y >= 37 else (60, 58, 56)
    return None


def _asphalt(x, y):
    crack = abs(_n(x, y, 490, 14) - 0.5) < 0.012
    v = 52 + (_hash(x, y, 491) - 0.5) * 12 + (_n(x, y, 492, 12) - 0.5) * 10 - (22 if crack else 0)
    return (v, v, v + 5)


def _asphalt_line(x, y):
    return (150, 134, 78) if 22 <= x < 25 and y % 48 < 30 else _asphalt(x, y)


def _pavement(x, y):
    if x % 24 == 0 or (y + (x // 24) * 12) % 24 == 0:
        return (58, 56, 54)
    v = 104 + (_hash(x // 24, (y + (x // 24) * 12) // 24, 493) - 0.5) * 22 + (_hash(x, y, 494) - 0.5) * 9
    return (v, v - 3, v - 9)


# --- The farm --------------------------------------------------------------------------------------------------------------------------------

def _barn(x, y, boards=(112, 98, 82), door_tone=(120, 46, 38)):
    """The side of a barn: weathered boards on a footing of field stones, a barn door, tools, straw."""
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
        return tuple(t * 0.55 if half % 6 == 0 else t + grain * 0.6 for t in door_tone)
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
    return tuple(t + grain for t in boards)


def _barn_face(red):
    tones = ((128, 50, 42), (106, 92, 74)) if red else ((112, 98, 82), (120, 46, 38))
    return lambda x, y: _barn(x + 96, int(y * 1.34), *tones)


def _barn_side(red):
    tones = ((128, 50, 42), (106, 92, 74)) if red else ((112, 98, 82), (120, 46, 38))
    return lambda x, y: _barn(x, int(y * 1.34), *tones)


def _shed(x, y):
    """A low shed of upright boards: a window, a door on one hinge, a wheel leaning at it."""
    if y < 3:
        return (52, 46, 42)
    if 96 <= x < 116 and y < 32:
        if x in (96, 97, 114, 115) or y > 29 or abs((x - 98) * 1.6 - y) < 2:
            return (132, 122, 104)
        return (74, 62, 50) if x % 5 else (40, 34, 30)
    c = _pane(x, y, 30, 15, 22, 14, True, 500)
    if c:
        return c
    far = ((x - 72) ** 2 + (y - 11) ** 2) ** 0.5
    if 8 < far < 10.5 or far < 2 or far < 9 and (abs(x - 72) < 1 or abs(y - 11) < 1 or abs(abs(x - 72) - abs(y - 11)) < 1):
        return (96, 74, 52)
    if x % 7 == 0:
        return (28, 24, 24)
    v = 0.85 + 0.25 * _hash(x // 7, 0, 501) + (_n(x * 3, y * 0.4, 502, 5) - 0.5) * 0.3 - (0.2 if y in (8, 34) else 0)
    return tuple(t * v for t in (104, 96, 88))


def _tin(x, y):
    """Corrugated iron, rusty."""
    v = (1.12, 1.0, 0.78, 0.92)[x % 4] * (0.8 if y % 32 == 0 else 1.0)
    return tuple(t * v for t in ((112, 78, 58) if _n(x, y, 503, 11) > 0.6 else (98, 102, 106)))


def _silo(x, y):
    """The skin of a silo: rings of galvanised plates, a ladder."""
    if 20 <= x < 28 and y > 4 and (x in (20, 27) or y % 5 == 0):
        return (60, 62, 66)
    if y % 12 == 0:
        return (74, 78, 84)
    v = 1.0 + (0.1 if y % 12 == 1 else 0) - (0.12 if (x + y // 12 * 24) % 48 == 0 else 0)
    rust = _n(x, y, 505, 10) > 0.72 and y % 12 > 7
    return tuple(t * v for t in ((132, 96, 72) if rust else (142, 148, 152)))


def _rails(x, y):
    """A fence of posts and rails."""
    if x < 5 and y < 27:
        return tuple(t * (0.7 if x == 4 else 1.0) * (0.75 if y < 3 else 1) for t in (118, 104, 86))
    for low in (8, 18):
        sag = low + (1 if 14 < x < 36 else 0)
        if sag <= y < sag + 4:
            return tuple(t * (0.7 if y == sag else 1.0) * (0.9 + 0.2 * _n(x, low, 506, 6)) for t in (126, 112, 92))
    return None


def _farm_gate(x, y):
    """A wide gate over a track."""
    if x in (0, 1, 2, 45, 46, 47) and y < 27:
        return (150, 146, 136)
    if y in (4, 5, 6, 13, 14, 15, 22, 23, 24) or 4 <= y < 25 and abs(y - 4 - x * 0.44) < 1.6:
        return (172, 168, 156) if y % 9 != 4 else (110, 106, 100)
    return None


def _stalks(seed, step, high, make):
    """A row of a crop: one plant every `step` pixels, each with its own height, the later over the earlier."""
    def at(x, y):
        for k in range(x // step + 1, x // step - 2, -1):
            i = k % (W // step)
            c = make(x - k * step - step // 2 - int(_hash(i, 0, seed) * 3 - 1), y, high * (0.86 + 0.24 * _hash(i, 1, seed)), i)
            if c is not None:
                return tuple(t * (0.55 if y < 5 else 0.72 if y < 11 else 1.0) for t in c)
        return None
    return at


def _maize(u, y, high, i):
    lean = (_hash(i, 2, 510) - 0.5) * 0.08 * y
    a = u - lean
    if y > high:
        return None
    if y > high - 7:
        return (176, 150, 84) if abs(a) < 1 + (y - high + 7) * 0.4 and (int(a) + y) % 2 == 0 else None
    side = 1 if a > 0 else -1
    if 17 <= y < 26 and 0 < a * (1 if i % 2 else -1) < 4:
        return (206, 168, 62) if y < 23 else (150, 140, 74)
    if abs(a) < 1.2:
        return (96, 124, 58)
    for n in range(4):                                                          # long bent leaves
        root = 6 + n * 9 + (4 if side > 0 else 0)
        out = abs(a)
        if out < 8 and abs(y - (root + out * 1.1 - out * out * 0.13)) < 1.4 - out * 0.08:
            return (66 + n * 8, 108 + n * 8, 50) if (i + n) % 3 else (84, 112, 52)
    return None


def _sunflower(u, y, high, i):
    a, b = u, y - (high - 5)
    far = (a * a + b * b) ** 0.5
    if far < 2.6:
        return (74, 46, 30) if far < 1.8 else (104, 66, 36)
    if far < 6 - (1.2 if int((math.atan2(b, a) / math.tau + 0.5) * 12) % 2 else 0):
        return (222, 172, 48) if far > 4 or b > 0 else (196, 138, 38)
    if y < high - 7 and abs(a) < 1:
        return (86, 116, 56)
    for n in range(3):
        root = 7 + n * 8
        if 0 < a * (1 if n % 2 else -1) < 7 and abs(y - root - 2) < 3.2 - abs(abs(a) - 3.4) * 0.7:
            return (62 + n * 8, 100 + n * 8, 50)
    return None


def _wheat(u, y, high, i):
    a = u - (_hash(i, 2, 512) - 0.4) * 0.14 * y
    if y > high or abs(a) > 1.4:
        return None
    if y > high - 8:
        return (214, 178, 92) if (y + int(a)) % 3 else (164, 126, 60)
    return (168, 138, 74) if abs(a) < 0.9 else None


def _soil(x, y):
    """Ploughed ground, the furrows along the edge."""
    v = (0.72, 0.86, 1.05, 1.12, 1.0, 0.9)[y // 2 % 6] * (0.86 + 0.28 * _hash(x // 2, y // 2, 513))
    return tuple(t * v for t in (78, 56, 40))


def _track(x, y):
    v = 0.86 + 0.24 * _hash(x // 2, y // 2, 514) + (_n(x, y, 515, 12) - 0.5) * 0.3
    return tuple(t * v for t in (84, 66, 48))


def _hay(x, y):
    """The end of a rolled bale."""
    u, v = x + 0.5 - 24, y + 0.5 - 24
    far = math.hypot(u, v)
    if y >= 48 or far > 21:
        return None
    ring = math.sin(far * 1.5 + math.atan2(v, u))
    light = 0.9 + ring * 0.12 + 0.2 * (_hash(x // 2, y // 2, 516) - 0.5) - (u + v) * 0.006 - (0.3 if far > 19.5 else 0)
    return tuple(t * light for t in (184, 150, 78))


# name: (columns, how) in the order they stand in street.png (EdgeStreet.PIECES)
PIECES = [("face_%d" % k, 4, _face(k)) for k in range(4)] + [("side_%d" % k, 2, _side(k)) for k in range(4)] + [("roof_%d" % k, 1, _roof(k)) for k in range(4)] + \
    [("boards", 1, _board_fence), ("pickets", 1, _pickets), ("barrier", 1, _barrier), ("asphalt", 1, _asphalt), ("asphalt_line", 1, _asphalt_line), ("pavement", 1, _pavement)]


# The same for farm.png (EdgeFarm)
FARM = [("barn", 4, _barn_face(False)), ("barn_red", 4, _barn_face(True)), ("barn_side", 2, _barn_side(False)), ("barn_red_side", 2, _barn_side(True)), ("shed", 3, _shed)] + \
    [("roof_%d" % k, 1, _roof(k)) for k in (0, 1)] + [("tin", 1, _tin), ("silo", 1, _silo), ("rails", 1, _rails), ("boards", 1, _board_fence), ("gate", 1, _farm_gate),
     ("maize", 1, _stalks(520, 12, 44, _maize)), ("sunflowers", 1, _stalks(521, 12, 40, _sunflower)), ("wheat", 1, _stalks(522, 3, 25, _wheat)),
     ("soil", 1, _soil), ("track", 1, _track), ("hay", 1, _hay)]


def sheet(pieces):
    parts = [np.array(h.woods())]
    for _name, columns, make in pieces:
        out = np.zeros((H, columns * W, 4), dtype=np.uint8)
        for y in range(H):
            for x in range(columns * W):
                c = make(x, y)
                if c is not None:
                    out[y, x] = [int(max(0, min(255, v))) for v in c[:3]] + [c[3] if len(c) > 3 else 255]
        parts.append(out)
    return Image.fromarray(np.concatenate(parts, axis=1))


def main(preview=None):
    folder = os.path.join(h.ms.OUT, "edges")
    h.woods().save(os.path.join(folder, "woods.png"))
    sheet(PIECES).save(os.path.join(folder, "street.png"))
    made = sheet(FARM)
    made.save(os.path.join(folder, "farm.png"))
    if preview:
        first = len(h.WOODS) * W
        view = made.crop((first, 0, made.width, H)).transpose(Image.FLIP_TOP_BOTTOM)
        both = Image.new("RGB", (768 * 2, H * 2 * 2), (30, 36, 30))
        for k in range(2):
            part = view.crop((k * 768, 0, (k + 1) * 768, H)).resize((768 * 2, H * 2), 0)
            both.paste(part, (0, k * H * 2), part)
        both.save(preview)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
