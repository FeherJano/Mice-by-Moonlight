"""The look of the indoor maps (scripts/map/themes/indoor_theme.gd): every kind of
building has walls, furniture and a big thing of its own, and there are the floors.

    python tools/indoor_sprites.py [--preview FOLDER]    just this
    python tools/make_sprites.py                         everything, this too

sprites/indoor/<building>/tiles|fills|cars/: drawn instead of the ordinary picture of
the same wall kind (SpriteBank.skinned()). A "shed" is as high as a mouse can't look over
whether it is a shed, a rack or a bookcase: only the picture changes, never the rules.
So the shape (line or area, thickness) of a kind is that of make_sprites.TILE_KINDS.
sprites/indoor/hitboxes.json: the solid pixels of the big things ("cars").
sprites/ground/: the floors.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

import make_sprites as ms

OUT = os.path.join(ms.OUT, "indoor")
T = ms.T

ms.PALETTE.update({
    "steel_blue": ((44, 58, 76), (68, 88, 110), (98, 122, 146)),
    "rack_orange": ((140, 66, 20), (196, 98, 34), (232, 140, 62)),
    "rack_blue": ((30, 48, 90), (46, 70, 126), (78, 106, 166)),
    "card": ((112, 82, 50), (158, 120, 78), (190, 152, 106)),
    "card_dark": ((94, 68, 42), (134, 100, 64), (164, 128, 88)),
    "tape": ((150, 130, 92), (196, 176, 130), (220, 204, 164)),
    "sack": ((112, 100, 76), (156, 142, 110), (188, 174, 142)),
    "cinder": ((78, 80, 82), (112, 114, 116), (142, 144, 146)),
    "cinder_joint": ((58, 60, 62), (84, 86, 88), (104, 106, 108)),
    "concrete": ((74, 74, 78), (102, 102, 106), (132, 132, 136)),
    "concrete_dark": ((50, 50, 56), (72, 72, 78), (96, 96, 102)),
    "strip": ((120, 128, 96), (170, 178, 134), (206, 212, 172)),
    "tool_red": ((110, 24, 26), (164, 40, 40), (208, 78, 70)),
    "panel": ((138, 148, 156), (184, 194, 202), (222, 230, 236)),
    "panel_joint": ((104, 114, 124), (142, 152, 162), (170, 180, 190)),
    "cyan": ((26, 104, 116), (44, 154, 168), (104, 208, 216)),
    "rubber": ((30, 30, 34), (52, 52, 58), (82, 82, 90)),
    "rack_black": ((18, 20, 26), (32, 36, 44), (54, 60, 72)),
    "led": ((40, 160, 70), (70, 220, 100), (170, 255, 180)),
    "goo": ((30, 118, 58), (54, 176, 84), (134, 232, 142)),
    "goo_blue": ((20, 92, 118), (34, 142, 172), (110, 210, 226)),
    "flask_red": ((140, 36, 60), (200, 60, 90), (240, 130, 150)),
    "paper": ((176, 178, 172), (214, 216, 208), (240, 240, 234)),
    "wall_green": ((66, 88, 70), (96, 122, 98), (128, 154, 128)),
    "wall_cream": ((150, 138, 108), (194, 182, 148), (222, 212, 182)),
    "wallpaper_a": ((112, 66, 60), (150, 94, 84), (178, 122, 110)),
    "wallpaper_b": ((136, 98, 82), (178, 134, 112), (206, 164, 142)),
    "stucco": ((126, 106, 82), (166, 144, 114), (194, 174, 144)),
    "sofa": ((92, 40, 46), (134, 62, 66), (168, 92, 92)),
    "sofa_seam": ((70, 28, 34), (104, 44, 50), (130, 66, 68)),
    "sheet": ((160, 164, 176), (204, 208, 218), (234, 238, 244)),
    "quilt": ((40, 62, 100), (62, 92, 140), (96, 128, 176)),
    "quilt_grey": ((80, 82, 76), (112, 114, 106), (142, 144, 134)),
    "book_a": ((120, 40, 36), (166, 62, 54), (200, 96, 84)),
    "book_b": ((36, 70, 104), (56, 102, 146), (92, 140, 182)),
    "book_c": ((54, 92, 50), (82, 130, 76), (118, 166, 108)),
    "book_d": ((150, 116, 40), (196, 158, 64), (226, 194, 108)),
    "mat": ((28, 56, 118), (44, 84, 162), (84, 126, 200)),
    "table_green": ((20, 72, 52), (32, 104, 76), (62, 140, 106)),
    "school_brick": ((142, 104, 56), (184, 142, 84), (212, 174, 116)),
    "prison_wall": ((60, 64, 64), (88, 94, 92), (116, 122, 120)),
    "prison_joint": ((42, 46, 46), (62, 66, 66), (82, 86, 86)),
    "prison_green": ((66, 82, 76), (94, 114, 106), (122, 144, 134)),
    "bars": ((92, 98, 106), (146, 154, 164), (202, 208, 216)),
    "tile_white": ((128, 146, 154), (170, 190, 198), (208, 224, 230)),
    "car_blue": ((30, 52, 96), (48, 80, 140), (86, 122, 184)),
    "car_white": ((136, 140, 146), (184, 188, 194), (224, 228, 232)),
    "car_yellow": ((142, 108, 24), (194, 152, 44), (230, 194, 92)),
    "container_a": ((112, 44, 30), (156, 66, 46), (190, 98, 74)),
    "container_b": ((26, 74, 82), (42, 108, 116), (76, 146, 152)),
})


# --- Patterns: (material, height bump) at tile pixel (x, y); u along a wall, v across it ---

_mask = 15  # which sides of the tile being drawn are joined (see tile())


def _rim(x, y):
    """Pixels from the nearest open side of the tile."""
    return min(x if not _mask & 8 else 99, T - 1 - x if not _mask & 2 else 99,
               y if not _mask & 1 else 99, T - 1 - y if not _mask & 4 else 99)


def _blocks(u, v, wide, high, stone, joint, x, y, seed):
    row = v // high
    if v % high == high - 1 or (u + (row % 2) * (wide // 2)) % wide == wide - 1:
        return joint, -0.8
    return stone, ms._noise(x, y, seed) * 0.5


def _books(x, y):
    """Two rows of books back to back, their spines up, boards between and around."""
    if y in (0, 7, 8, 15) or x in (0,):
        return "wood_dark", 1.5
    book = x // 2 + (9 if y > 8 else 0)
    if ms._hash(book, 3, 51) > 0.86:
        return "void", -2.0
    name = ("book_a", "book_b", "book_c", "book_d")[int(ms._hash(book, 1, 52) * 4)]
    return name, (0.8 if x % 2 else 0.2) + (0.4 if y % 7 == 3 else 0.0)


def _ring(x, y, cx, cy, radius):
    return math.hypot(x + 0.5 - cx, y + 0.5 - cy) / radius


def corrugated(x, y, u, v):
    return "steel_blue", (1.4 if u % 4 in (1, 2) else 0.0) + (0.4 if v in (0, 15) else 0.0)


def cinder(x, y, u, v):
    return _blocks(u, v, 8, 5, "cinder", "cinder_joint", x, y, 61)


def concrete_panel(x, y, u, v):
    if u == 0:
        return "concrete_dark", -0.8
    if (u, v) in ((4, 4), (11, 4), (4, 11), (11, 11)):
        return "concrete_dark", -0.6
    return "concrete", ms._noise(x // 2, y // 2, 62) * 0.6


def hatch(x, y, u, v):
    if v <= 1 or v >= 14:
        return "metal_dark", 2.0
    return ("metal" if v % 4 else "metal_dark"), 0.8


def rack(x, y, u, v):
    """Shelves full of boxes: posts at the corners, a beam along both faces."""
    if x in (0, 15) and y in (0, 1, 14, 15):
        return "rack_orange", 3.0
    if y in (0, 15):
        return "rack_blue", 2.0
    box = ms._hash(x // 8, y // 8, 63)
    if x % 8 == 0 or y % 8 == 0:
        return "void", -1.5
    if y % 8 == 4 or x % 8 == 4 and box > 0.5:
        return "tape", 1.2
    return ("card" if box > 0.35 else "card_dark"), 1.0 + ms._noise(x, y, 64) * 0.3


def boxes(x, y, u, v):
    k = (x // 8) + (y // 8) * 2
    if x % 8 == 7 or y % 8 == 7:
        return "card_dark", -1.0
    if (y % 8 == 3 if k in (0, 3) else x % 8 == 3):
        return "tape", 0.6
    return ("card" if k != 1 else "card_dark"), (0.8 if k == 2 else 0.4) + ms._noise(x, y, 65) * 0.2


def sacks(x, y, u, v):
    row = y // 5
    at = (x + (row % 2) * 4) % 8
    round_ = 1.0 - abs(at - 3.5) / 3.5
    if y % 5 == 4 or at == 7:
        return "sack", -1.0
    return "sack", 0.6 + round_ * 1.2 + ms._noise(x, y, 66) * 0.3


def pallet_stack(x, y, u, v):
    if x % 4 == 3:
        return "wood_dark", -1.4
    if y in (1, 8, 14) and x % 4 == 1:
        return "metal_dark", 0.8
    return ("wood" if x // 4 % 2 else "wood_light"), 0.8 + ms._noise(x, y, 67) * 0.4


def pillar(x, y, u, v):
    """A post that holds the ceiling, a warning stripe round its foot."""
    if _rim(x, y) < 3:
        return ("hazard" if (x + y) % 8 < 4 else "black"), 0.0
    return "concrete", 1.5 + ms._noise(x, y, 68) * 0.5


def pillar_plain(x, y, u, v):
    return ("cinder_joint" if _rim(x, y) < 2 else "concrete"), (0.0 if _rim(x, y) < 2 else 1.5) + ms._noise(x, y, 69) * 0.4


def pillar_cream(x, y, u, v):
    return ("wood" if _rim(x, y) < 3 else "wall_cream"), (0.0 if _rim(x, y) < 3 else 1.5) + ms._noise(x, y, 69) * 0.4


def mesh(x, y, u, v):
    """A wire fence: a tube along both sides, the wire crossed between them."""
    if v in (0, 5) or u == 0:
        return "metal", 1.0
    return ("metal" if (u + v) % 4 == 0 or (u - v) % 4 == 0 else "metal_dark"), (0.4 if (u + v) % 4 == 0 else -0.6)


def strips(x, y, u, v):
    """Hanging strips of clear plastic."""
    return "strip", (0.9 if u % 4 in (1, 2) else -0.4)


def cabinet(x, y, u, v):
    if x in (0, 15) or y in (0, 15):
        return "tool_red", 0.4
    if y in (5, 10):
        return "black", -0.8
    if y in (3, 8, 13) and 5 <= x <= 10:
        return "metal", 1.4
    return "tool_red", 1.0


def bench(x, y, u, v):
    """A steel bench with tools lying on it."""
    if 3 <= x <= 5 and 3 <= y <= 11:
        return ("tool_red" if y < 7 else "metal_dark"), 1.6   # a screwdriver
    if 9 <= x <= 13 and y in (4, 5) or x in (10, 11) and 4 <= y <= 12:
        return "metal_dark", 1.4                             # a hammer
    return "metal", ms._noise(x, y, 70) * 0.3


def tyres(x, y, u, v):
    d = _ring(x % 8, y % 8, 4, 4, 4.0)
    if d > 1.0:
        return "black", -2.0
    if d < 0.42:
        return "metal_dark", -0.6
    return "rubber", 1.8 - abs(d - 0.7) * 3.0


def drums(x, y, u, v):
    d = _ring(x, y, 8, 8, 8.0)
    if d > 1.0:
        return "void", -3.0
    if d > 0.82:
        return "rack_blue", 1.6
    if (x, y) in ((5, 5), (6, 5), (5, 6), (6, 6)):
        return "metal", 1.4
    return "rack_blue", 0.6


def panels(x, y, u, v):
    if v in (7, 8):
        return "cyan", 0.4
    return ("panel_joint" if u == 0 else "panel"), (-0.6 if u == 0 else 0.3)


def panels_thin(x, y, u, v):
    return ("panel_joint" if u in (0, 8) else "panel"), (-0.5 if u in (0, 8) else 0.3)


def servers(x, y, u, v):
    if x in (0, 15):
        return "metal_dark", 0.5
    if y % 4 == 3:
        return "void", -0.6
    if x in (3, 5, 6, 12) and ms._hash(x, y // 4, 71) > 0.4 and y % 4 == 1:
        return ("led" if ms._hash(x, y, 72) > 0.25 else "flask_red"), 1.4
    return "rack_black", 0.8


def lab_bench(x, y, u, v):
    for cx, cy, r, name in ((4, 4, 2.6, "goo"), (11, 5, 2.2, "flask_red"), (6, 11, 2.2, "goo_blue")):
        d = _ring(x, y, cx, cy, r)
        if d <= 1.0:
            return (name if d < 0.75 else "white"), 2.0 - d
    if 10 <= x <= 14 and 9 <= y <= 14:
        return ("paper" if y % 2 else "panel_joint"), 0.5
    return "panel", 0.2


def device(x, y, u, v):
    if 3 <= x <= 12 and 3 <= y <= 8:
        return ("goo_blue" if (x + y) % 5 else "cyan"), 0.8  # a screen
    if y == 11 and x % 3 == 1:
        return ("led" if x < 8 else "hazard"), 1.2
    return "metal", 0.4


def cylinders(x, y, u, v):
    """Gas bottles lying side by side."""
    off = abs((y % 5) - 2)
    if y % 5 == 4 or y == 15:
        return "metal_dark", -1.4
    return ("goo" if x in (2, 3) else "panel" if y // 5 % 2 else "metal"), 1.8 - off * 0.8


def tank(x, y, u, v):
    """A tank of something that glows, in a steel frame."""
    if _rim(x, y) < 3:
        return "metal", 1.0
    n = ms._noise(x // 2, y // 2, 73)
    return "goo", (1.6 if n > 0.8 else 0.2)


def pool(x, y, u, v):
    return "goo_blue", (math.sin(x * 0.8 + math.sin(y * 0.6) * 2.0) + 1.0) * 0.3


def stucco(x, y, u, v):
    if v in (0, 1, 14, 15):
        return "wood_dark", 1.0
    return "stucco", ms._noise(x, y, 74) * 0.6


def wallpaper(x, y, u, v):
    return ("wallpaper_a" if u // 4 % 2 else "wallpaper_b"), ms._noise(x, y, 75) * 0.2


def counter(x, y, u, v):
    """A kitchen worktop: a hob on one cell's half, a sink on the other."""
    for cx, cy in ((4, 4), (4, 11)):
        d = _ring(x, y, cx, cy, 3.0)
        if d <= 1.0:
            return ("black" if d > 0.5 else "metal_dark"), 0.6
    if 9 <= x <= 13 and 4 <= y <= 11:
        return ("metal" if x in (9, 13) or y in (4, 11) else "metal_dark"), (0.6 if x in (9, 13) or y in (4, 11) else -0.8)
    return "paper", 0.2


def table(x, y, u, v):
    if _ring(x, y, 8, 8, 3.4) <= 1.0:
        return ("sheet" if _ring(x, y, 8, 8, 2.2) > 1.0 else "paper"), 1.0  # a plate
    return ("wood_dark" if y % 5 == 4 else "wood"), ms._noise(x // 3, y, 76) * 0.4


def sofa(x, y, u, v):
    if _rim(x, y) < 4:
        return "sofa", 2.0
    return ("sofa_seam" if x == 0 or y == 0 else "sofa"), (-1.0 if x == 0 or y == 0 else 0.4)


def bookcase(x, y, u, v):
    return _books(x, y)


def curtain(x, y, u, v):
    return "sofa", math.sin(u * 1.2) * 0.8


def school_brick(x, y, u, v):
    return _blocks(u, v, 8, 4, "school_brick", "wall_cream", x, y, 77)


def two_tone(x, y, u, v):
    return ("wall_green" if 3 <= v <= 6 else "wall_cream"), ms._noise(x, y, 78) * 0.3


def school_desk(x, y, u, v):
    if 3 <= x <= 7 and 4 <= y <= 11:
        return ("paper" if x != 5 else "panel_joint"), 0.8  # an open book
    if x == 11 and 4 <= y <= 9:
        return "book_a", 1.0                                # a pencil
    return "wood_light", ms._noise(x // 4, y, 79) * 0.3


def gym_mat(x, y, u, v):
    return ("mat" if x and y else "steel_blue"), (0.8 if x and y else -0.6) + ms._noise(x, y, 80) * 0.2


def plank_bench(x, y, u, v):
    return ("wood_dark" if y in (4, 10) else "wood_light"), (-1.0 if y in (4, 10) else 0.6)


def prison_blocks(x, y, u, v):
    return _blocks(u, v, 16, 8, "prison_wall", "prison_joint", x, y, 81)


def prison_paint(x, y, u, v):
    return ("prison_green" if v >= 4 else "prison_wall"), (0.0 if v != 4 else -0.5) + ms._noise(x, y, 82) * 0.3


def bars(x, y, u, v):
    """Bars from above: thick rods between two flat rails."""
    if u % 4 in (1, 2):
        return "bars", 1.6 if 1 <= v <= 4 else 0.8
    return ("metal_dark", 0.2) if v in (2, 3) else ("void", -3.0)


def steel_locker(x, y, u, v):
    if x in (0, 8) or y in (0, 15):
        return "metal_dark", 0.0
    if y in (4, 6, 8) and x % 8 in (3, 4, 5):
        return "black", -0.4
    return "steel_blue", 0.8


def flaking(x, y, u, v):
    """Enamel paint coming off the bricks."""
    if ms._noise(x // 3, y // 3, 86, 5) > 0.78:
        return "brick", -0.6
    return ("wall_green" if v >= 9 else "stucco"), (-0.5 if v in (8, 9) else 0.0) + ms._noise(x, y, 87) * 0.2


def steel_table(x, y, u, v):
    if 3 <= x <= 12 and 4 <= y <= 11:
        if x in (3, 12) or y in (4, 11) or x == 8:
            return "metal", 1.0                             # a tray
        return ("sack" if x < 8 else "wall_green"), 0.4
    return "metal", ms._noise(x, y, 83) * 0.3


# building -> wall kind (as in make_sprites.TILE_KINDS) -> pattern
BUILDINGS = {
    "warehouse": {"brick wall": corrugated, "interior wall": cinder, "window": hatch, "shed": rack, "furniture": boxes,
                  "low rock": sacks, "log pile": pallet_stack, "rock": pillar, "glass": mesh, "curtain": strips},
    "garage": {"brick wall": concrete_panel, "interior wall": cinder, "window": hatch, "shed": cabinet, "furniture": bench,
               "low rock": tyres, "log pile": drums, "rock": pillar, "glass": mesh, "curtain": strips},
    "laboratory": {"brick wall": panels, "interior wall": panels_thin, "window": hatch, "shed": servers, "furniture": lab_bench,
                   "low rock": device, "log pile": cylinders, "rock": tank, "curtain": strips, "water": pool},
    "apartments": {"brick wall": stucco, "interior wall": wallpaper, "shed": bookcase, "furniture": table,
                   "low rock": sofa, "log pile": counter, "rock": pillar_cream, "curtain": curtain},
    "school": {"brick wall": school_brick, "interior wall": two_tone, "shed": bookcase, "furniture": school_desk,
               "low rock": gym_mat, "log pile": plank_bench, "rock": pillar_cream, "curtain": curtain},
    "prison": {"brick wall": prison_blocks, "interior wall": prison_paint, "window": hatch, "shed": steel_locker,
               "furniture": steel_table, "low rock": sacks, "log pile": plank_bench, "rock": pillar_plain, "glass": bars,
               "curtain": strips},
    "hospital": {"brick wall": flaking, "interior wall": flaking, "window": hatch, "curtain": curtain},
}


def tile(name, pattern, mask):
    global _mask
    _mask = mask
    return Image.fromarray(ms.map_tile(name, mask))


def tiles_of(kinds, folder):
    ordinary = ms.pattern
    for name, own in kinds.items():
        file_name = name.replace(" ", "_") + ".png"
        ms.pattern = lambda _pat, x, y, along_x=True: own(x, y, *((x, y) if along_x else (y, x)))
        atlas = Image.new("RGBA", (T * 4, T * 4))
        for mask in range(16):
            atlas.paste(tile(name, own, mask), ((mask % 4) * T, (mask // 4) * T))
        atlas.save(os.path.join(folder, "tiles", file_name))
        globals()["_mask"] = 15
        ms.fill_texture(name).save(os.path.join(folder, "fills", file_name))
    ms.pattern = ordinary


# --- The big things, in place of the cars ----------------------------------------------

def container(color):
    def made(wide, long):
        hw, hl = wide * 8 - 1.0, long * 8 - 1.0
        def draw(c):
            c.box(-hw, -hl, hw, hl, color, 6.0)
            for k in range(int(hl * 2) // 5):
                c.box(-hw + 2, -hl + 2 + k * 5, hw - 2, -hl + 4 + k * 5, color, 8.5, dome=True)
            for x in (-hw, hw - 2.5):
                for y in (-hl, hl - 2.5):
                    c.box(x, y, x + 2.5, y + 2.5, "metal_dark", 9.0)
            c.box(-1, hl - 1.5, 1, hl, "metal", 9.0)
        return draw
    return made


def car(color):
    def made(wide, long):
        ordinary = ms.make_car(wide, long)
        def draw(c):
            kept = ms.PALETTE["paint"]
            ordinary(c)
            for row in c.material:
                for k, name in enumerate(row):
                    if name == "paint":
                        row[k] = color
            ms.PALETTE["paint"] = kept
        return draw
    return made


def scanner(wide, long):
    """A table running into a big ring."""
    hw, hl = wide * 8 - 1.0, long * 8 - 1.0
    def draw(c):
        c.box(-hw, -hl, hw, hl, "metal_dark", 3.0)
        c.box(-hw + 1, -hl + 1, hw - 1, -hl * 0.15, "panel", 9.0, dome=True)
        c.box(-hw + 3, -hl * 0.62, hw - 3, -hl * 0.52, "cyan", 9.5)
        c.box(-hw * 0.5, -hl * 0.2, hw * 0.5, hl - 2, "sheet", 6.0, dome=True)
        c.box(-hw * 0.4, hl - 9, hw * 0.4, hl - 4, "goo_blue", 7.0, dome=True)
        c.box(hw - 5, 2, hw - 2, 8, "led", 5.0)
        c.box(-hw + 2, 2, -hw + 5, 12, "metal", 5.0)
    return draw


def bed(quilt, frame, pillows):
    def made(wide, long):
        hw, hl = wide * 8 - 1.0, long * 8 - 1.0
        def draw(c):
            c.box(-hw, -hl, hw, hl, frame, 4.0)
            c.box(-hw, -hl, hw, -hl + 2.5, frame, 7.5)
            c.box(-hw + 1.5, -hl + 3, hw - 1.5, hl - 1.5, "sheet", 5.0, dome=True)
            each = (2 * hw - 4) / pillows
            for k in range(pillows):
                left = -hw + 2 + k * each
                c.box(left + 1, -hl + 4, left + each - 1, -hl + 10, "cloth", 6.5, dome=True)
            c.box(-hw + 1, -hl + 13, hw - 1, hl - 1, quilt, 6.0, dome=True)
            c.box(-hw + 1, -hl + 12, hw - 1, -hl + 15, "sheet", 7.0, dome=True)
            for y in range(int(-hl + 20), int(hl - 2), 7):
                c.box(-hw + 2, y, hw - 2, y + 0.8, "sheet" if quilt == "quilt_grey" else "steel_blue", 6.2)
        return draw
    return made


def ping_pong(wide, long):
    hw, hl = wide * 8 - 1.0, long * 8 - 1.0
    def draw(c):
        c.box(-hw, -hl, hw, hl, "cloth", 5.0)
        c.box(-hw + 1.5, -hl + 1.5, hw - 1.5, hl - 1.5, "table_green", 5.2)
        c.box(-0.5, -hl, 0.5, hl, "cloth", 5.4)
        c.box(-hw, -1.2, hw, 1.2, "metal_dark", 8.0)
        c.box(-hw + 1, -0.5, hw - 1, 0.5, "cloth", 8.5)
        c.ellipse(hw * 0.5, hl * 0.6, 3.2, 3.2, "tool_red", 7.0)
        c.ellipse(-hw * 0.5, -hl * 0.55, 3.2, 3.2, "mat", 7.0)
    return draw


# building -> [(wide, long, drawing)] in cells (IndoorTheme.BIG uses the same sizes)
BIG = {
    "warehouse": [(3, 8, container("container_a")), (3, 6, container("container_b"))],
    "garage": [(3, 6, car("car_blue")), (3, 5, car("car_white")), (3, 8, car("car_yellow"))],
    "laboratory": [(3, 6, scanner)],
    "apartments": [(3, 4, bed("quilt", "wood_dark", 2))],
    "school": [(3, 5, ping_pong)],
    "prison": [(2, 4, bed("quilt_grey", "metal_dark", 1))],
    "hospital": [(2, 4, bed("quilt_grey", "metal_dark", 1))],
}


# --- Floors (64 x 64, repeated) ----------------------------------------------------------

def _floor(at):
    image = np.zeros((64, 64, 4), dtype=np.uint8)
    for y in range(64):
        for x in range(64):
            image[y, x] = (*[int(max(0, min(255, v))) for v in at(x, y)], 255)
    return Image.fromarray(image)


def _grain(x, y, seed, much):
    return (ms._noise(x, y, seed, 64) - 0.5) * much


def _grey(v, tint=(0, 0, 0)):
    return (v + tint[0], v + tint[1], v + tint[2])


def concrete(x, y):
    stain = ms._noise(x // 8, y // 8, 90, 8)
    joint = x == 0 or y == 0
    v = 50 if joint else 74 + _grain(x, y, 91, 9) - (6 if stain > 0.75 else 0) + (4 if stain < 0.2 else 0)
    return _grey(v, (0, 0, 2))


def parking(x, y):
    oil = _ring(x, y, 40, 22, 9.0)
    v = 54 + _grain(x, y, 92, 12) - (9 * (1.0 - oil) if oil < 1.0 else 0)
    return _grey(v, (0, 1, 4))


def lab_tiles(x, y):
    joint = x % 16 == 0 or y % 16 == 0
    shine = (x % 16) + (y % 16) in (7, 8) and (x // 16 + y // 16) % 3 == 0
    v = 84 if joint else 112 + _grain(x, y, 93, 5) + (10 if shine else 0)
    return _grey(v, (-8, 0, 5))


def linoleum(x, y):
    speck = ms._noise(x, y, 94, 64)
    v = 82 + (12 if speck > 0.93 else 0) - (12 if speck < 0.05 else 0) + _grain(x // 4, y // 4, 95, 4)
    return (v - 6, v + 6, v - 8) if (x // 32 + y // 32) % 2 else (v + 2, v + 8, v - 6)


def checker(x, y):
    joint = x % 16 == 0 or y % 16 == 0
    light = (x // 16 + y // 16) % 2
    v = (104 if light else 58) - (14 if joint else 0) + _grain(x, y, 96, 6)
    return (v + 8, v, v - 12) if light else (v + 6, v - 2, v - 6)


def parquet(x, y):
    """Blocks of four staves each, turned by turns."""
    turned = (x // 16 + y // 16) % 2
    a, b = (x, y) if turned else (y, x)
    stave = a // 4 + (b // 16) * 16
    if a % 4 == 3 or b % 16 == 15:
        return (80, 57, 36)
    v = ms._hash(stave, turned, 97) * 12 + _grain(x, y, 98, 5)
    return (104 + v, 75 + v, 47 + v * 0.7)


def carpet(x, y):
    """A runner's worn red, a small pattern in it."""
    dot = abs(x % 16 - 8) + abs(y % 16 - 8)
    v = _grain(x, y, 99, 12)
    return (112 + v, 72 + v, 46 + v) if dot == 4 else (86 + v, 38 + v * 0.7, 38 + v * 0.7)


def carpet_blue(x, y):
    v = _grain(x, y, 100, 14) + (4 if (x + y) % 4 == 0 else 0)
    return (48 + v, 58 + v, 80 + v)


def bathroom(x, y):
    joint = x % 8 == 0 or y % 8 == 0
    v = 74 if joint else 106 + _grain(x // 8, y // 8, 101, 12)
    return (v - 18, v, v + 8)


def cell_floor(x, y):
    joint = x % 32 == 0 or y % 32 == 0
    v = 46 if joint else 66 + _grain(x, y, 102, 10) + _grain(x // 6, y // 6, 103, 8)
    return _grey(v, (0, 2, 0))


def vinyl(x, y):
    seam = x == 0 or y == 32
    v = 70 if seam else 88 + _grain(x, y, 104, 6)
    return (v - 22, v + 4, v - 4)


def raised(x, y):
    """Metal plates over the cables, with holes for the air."""
    joint = x % 16 == 0 or y % 16 == 0
    hole = (x // 16 + y // 16) % 4 == 0 and x % 4 == 2 and y % 4 == 2
    v = 30 if joint else 22 if hole else 56 + _grain(x, y, 105, 5)
    return (v - 4, v, v + 6)


FLOORS = {"vinyl": vinyl, "raised": raised, "concrete": concrete, "parking": parking, "lab_tiles": lab_tiles, "linoleum": linoleum, "checker": checker,
          "parquet": parquet, "carpet": carpet, "carpet_blue": carpet_blue, "bathroom": bathroom, "cell_floor": cell_floor}


def windows_of(building, folder):
    """The window one vaults through: its frame and sill in steel, in a flat in wood as elsewhere."""
    if building == "apartments":
        return
    kept = {name: ms.PALETTE[name] for name in ("wood_light", "wood", "wood_dark")}
    ms.PALETTE["wood_light"] = ms.PALETTE["hazard"]
    ms.PALETTE["wood"], ms.PALETTE["wood_dark"] = ms.PALETTE["metal"], ms.PALETTE["metal_dark"]
    os.makedirs(os.path.join(folder, "objects"), exist_ok=True)
    for name in ("window", "window_1"):
        draw, size = ms.OBJECTS[name]
        ms.object_sheet(draw, size).save(os.path.join(folder, "objects", name + ".png"))
    ms.PALETTE.update(kept)


def look(folder, kinds, big):
    """The pictures of a kind of building (or of an outdoor style, outdoor_sprites.py): its walls and
    things, and the big things. Returns the solid pixels of those."""
    for part in ("tiles", "fills", "cars"):
        os.makedirs(os.path.join(folder, part), exist_ok=True)
    tiles_of(kinds, folder)
    boxes = {"sizes": [], "cars": {}}
    for wide, long, made in big:
        sheet = ms.object_sheet(made(wide, long), (wide * 16, long * 16))
        sheet.save(os.path.join(folder, "cars", "car_%dx%d.png" % (wide, long)))
        boxes["sizes"].append([wide, long])
        boxes["cars"]["%dx%d" % (wide, long)] = ms.sheet_rects(sheet)
    return boxes


def main(preview=None):
    boxes_of = {}
    for building in BUILDINGS:
        folder = os.path.join(OUT, building)
        boxes_of[building] = look(folder, BUILDINGS[building], BIG[building])
        windows_of(building, folder)
    with open(os.path.join(OUT, "hitboxes.json"), "w") as f:
        json.dump(boxes_of, f, separators=(",", ":"))
    for name, at in FLOORS.items():
        _floor(at).save(os.path.join(ms.OUT, "ground", name + ".png"))
    if preview:
        os.makedirs(preview, exist_ok=True)
        _preview(os.path.join(preview, "indoor.png"))


def _preview(path):
    """Every building in a row: its kinds as blocks of 3 x 2 cells on one of its floors."""
    floors = ["concrete", "parking", "lab_tiles", "parquet", "linoleum", "cell_floor"]
    kinds = ["brick wall", "interior wall", "window", "shed", "furniture", "low rock", "log pile", "rock", "glass", "curtain", "water"]
    out = Image.new("RGBA", (64 * 13, 80 * len(BUILDINGS)))
    for row, building in enumerate(BUILDINGS):
        ground = Image.open(os.path.join(ms.OUT, "ground", floors[row] + ".png"))
        for x in range(13):
            for y in (0, 64):
                out.paste(ground.crop((0, 0, 64, 64 if y == 0 else 16)), (x * 64, row * 80 + y))
        for k, name in enumerate(kinds):
            file = os.path.join(OUT, building, "tiles", name.replace(" ", "_") + ".png")
            if not os.path.exists(file):
                continue
            atlas = Image.open(file)
            line = ms.TILE_KINDS[name][0] == "line"
            for y in range(1 if line else 2):
                for x in range(3):
                    mask = (0 if x == 0 else 8) + (0 if x == 2 else 2) + (0 if line or y == 0 else 1) + (0 if line or y == 1 else 4)
                    piece = atlas.crop(((mask % 4) * T, (mask // 4) * T, (mask % 4) * T + T, (mask // 4) * T + T))
                    out.alpha_composite(piece, (k * 64 + 8 + x * 16, row * 80 + 16 + y * 16))
        wide, long, _ = BIG[building][0]
        big = Image.open(os.path.join(OUT, building, "cars", "car_%dx%d.png" % (wide, long)))
        big = big.crop((0, 0, big.height, big.height))
        out.alpha_composite(big.resize((min(80, big.height),) * 2) if big.height > 80 else big, (11 * 64 + 20, row * 80))
    out.convert("RGB").resize((out.width * 2, out.height * 2), Image.NEAREST).save(path)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
