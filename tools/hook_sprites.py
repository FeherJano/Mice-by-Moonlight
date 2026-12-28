"""The hooks: a timber post bound in iron, and on every side a mouse can be hung from an arm with
a big steel hook on it. Below that side, and only there, the ground is bloody (decals/hook_ground.png).

    python tools/hook_sprites.py [PREVIEW.png]    draws only these
make_sprites.py uses the drawings, too. What stops who walks there is only the post and the
arm: body(), which is where the old, small hook was.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

import make_sprites as ms

SIZE = 56
FRONT, BACK, RIGHT, LEFT = (0, 1), (0, -1), (1, 0), (-1, 0)


def _along(side):
    """Points given as (ahead, aside), for an arm toward `side`."""
    dx, dy = side
    return lambda ahead, aside: (dx * ahead - dy * aside, dy * ahead + dx * aside)


def body(sides):
    """What one bumps into."""
    def draw(c):
        c.ellipse(0, 0, 4.2, 4.2, "metal", 15.0)
        for side in sides:
            at = _along(side)
            c.capsule([(0, 0), at(4.4, 0)], 1.8, "metal", 13.0)
            c.capsule([at(4.0, 1.2), at(6.7, 0.4), at(6.8, -2.8), at(5.2, -4.2), at(3.4, -3.8)], 1.1, "metal", 12.0)
    return draw


def _post(c, broken=False):
    c.box(-6, -6, 6, 6, "timber", 13.0)
    c.box(-4, -4, 4, 4, "timber_cut", 13.8)
    for a in (-6.4, 4.2):                                                    # two iron bands with bolts
        c.box(-6.4, a, 6.4, a + 2.2, "band", 14.6)
        for x in (-4.4, 4.4):
            c.ellipse(x, a + 1.2, 0.9, 0.9, "metal", 15.4)
    if broken:
        c.capsule([(-5, -4), (0, 0), (4, 6)], 0.9, "void", 15.8)            # split


def _arm(c, side):
    at = _along(side)
    c.capsule([at(6, 0), at(12.4, 0)], 2.7, "timber", 14.0)
    c.capsule([at(11.6, -2.6), at(11.6, 2.6)], 1.2, "band", 15.2)
    # The hook: a straight shank, a wide bend, and the bloody point coming back with its barb.
    c.capsule([at(12.6, 0), at(19.6, 0)], 1.9, "hook_steel", 16.4)
    bend = [at(19.6 + 5.0 * math.sin(a), -5.0 + 5.0 * math.cos(a)) for a in (k * math.pi / 8 for k in range(9))]
    c.capsule(bend, 1.9, "hook_steel", 16.4)
    c.capsule([bend[-1], at(16.4, -10.0)], 1.7, "hook_steel", 16.4)
    c.capsule([at(16.8, -10.0), at(12.6, -9.4)], 1.4, "hook_blood", 16.8)
    c.capsule([at(13.0, -9.4), at(15.8, -6.8)], 0.9, "hook_blood", 16.6)


def _stump(c, side):
    at = _along(side)
    c.capsule([at(5, 0), at(8.0, 0.4)], 2.5, "timber", 13.0)
    for aside in (-1.8, 0.2, 2.0):                                           # splinters
        c.capsule([at(7.6, aside), at(10.6 - abs(aside), aside * 1.5)], 0.7, "timber_cut", 12.4)


def hook(sides, used=False):
    def draw(c):
        for side in sides:
            (_stump if used else _arm)(c, side)
        _post(c, used)
    return draw


KINDS = {"hook": [FRONT], "hook_double": [FRONT, BACK], "hook_quad": [FRONT, BACK, RIGHT, LEFT]}
OBJECTS, BODIES = {}, {}
for _name, _sides in KINDS.items():
    for _used in (False, True):
        _key = _name + ("_used" if _used else "")
        OBJECTS[_key] = (hook(_sides, _used), (SIZE, SIZE))
        BODIES[_key] = (body(_sides), (SIZE, SIZE))


def ground():
    """What is below one side (64 x 64, the post in the middle, the side down): a pool of blood
    where the mouse hangs, drops round it, and the trail of those who were brought here."""
    side = 64
    img = np.zeros((side, side, 4), dtype=np.uint8)
    blobs = [(0, 17, 9), (5, 20, 6), (-6, 19, 6), (1, 25, 5)]
    for y in range(side):
        for x in range(side):
            px, py = x + 0.5 - 32, y + 0.5 - 32
            wet = max(1.0 - math.hypot(px - bx, py - by) / r for bx, by, r in blobs) + (ms._hash(x, y, 62) - 0.5) * 0.16
            if wet > 0.4:
                img[y, x] = (84, 8, 12, 235)
            elif wet > 0.08:
                img[y, x] = (112, 14, 18, 215)
    for k in range(12):
        angle, far = ms._hash(k, 1, 64) * math.tau, 11 + ms._hash(k, 2, 64) * 5
        x, y = int(32 + math.cos(angle) * far), int(51 + math.sin(angle) * far * 0.8)
        if y < side and y > 40:
            img[y, x] = (112, 14, 18, 200)
    return Image.fromarray(img)


def main(preview=None):
    """The pictures only (their bodies are written by make_sprites.py)."""
    sheets = {name: ms.object_sheet(draw, size) for name, (draw, size) in OBJECTS.items()}
    for name, sheet in sheets.items():
        sheet.save(os.path.join(ms.OUT, "objects", name + ".png"))
    below = ground()
    below.save(os.path.join(ms.OUT, "decals", "hook_ground.png"))
    if preview:
        out = Image.new("RGB", (1500, 1000), (52, 62, 50))
        for n, (name, sheet) in enumerate(sheets.items()):
            place = Image.new("RGBA", (64, 64))
            for side in KINDS[name.replace("_used", "")]:
                place.alpha_composite(below.rotate({FRONT: 0, BACK: 180, RIGHT: 90, LEFT: -90}[side]))
            place.alpha_composite(sheet.crop((0, 0, SIZE, SIZE)), ((64 - SIZE) // 2,) * 2)
            place = place.resize((448, 448), 0)
            out.paste(place, ((n // 2) * 490, (n % 2) * 480), place)
        out.save(preview)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
