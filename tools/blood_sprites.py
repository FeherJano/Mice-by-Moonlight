"""The blood on a hurt mouse, as pictures that lie over those of the mouse in any fur:
characters/blood1/mouse_<animation>.png when it is injured, blood2/ when it is down.

    python tools/blood_sprites.py

Each is what differs between a mouse drawn as make_sprites.py and motion_sprites.py do, and
the same with its fur bloody in places. Run it again after changing a pose of the mouse there.
(On the hook the blood is part of the poses, see hung() in motion_sprites.py.)
"""
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

import make_sprites as kit
import motion_sprites as motion
from skin_sprites import TURNED

plain_shape = kit.Canvas.shape


def _spot(x, y, cx, cy, r):
    return (x - cx) ** 2 + (y - cy) ** 2 < r * r


def claws(x, y, wide):
    """Three gashes across the back."""
    return -3.8 < y < 3.8 and any(abs(x + 1.4 - 0.55 * y - k * 2.7) < wide * (1.0 - abs(y) / 5.5) + 0.12 for k in (-1, 0, 1))


def injured(x, y):
    return claws(x, y, 0.62) or _spot(x, y, -4.8, 2.8, 1.5) or _spot(x, y, 1.6, 3.9, 1.1)


def down(x, y):
    return claws(x, y, 0.95) or _spot(x, y, -4.2, 2.6, 2.6) or _spot(x, y, 0.6, -3.4, 2.1) or _spot(x, y, 2.6, 3.4, 1.7) \
        or _spot(x, y, -6.0, -2.2, 1.6) or _spot(x, y, 7.6, 1.4, 1.8) or _spot(x, y, 5.0, -2.4, 1.3)


def _bloody(where):
    def shape(self, inside, material, top, dome=True):
        plain_shape(self, inside, material, top, dome)
        if material in ("fur", "fur_dark"):
            plain_shape(self, lambda x, y: inside(x, y) if where(x, y) else -1.0, "blood", top, dome)
    return shape


def _sheet(name):
    if name in motion.POSES:
        return motion.pose_sheet(*motion.POSES[name])
    animation = name.split("_", 1)[1]
    return kit.character_sheet(kit.CHARACTERS["mouse"][0], kit.CHARACTERS["mouse"][1], [animation])[animation]


def draw(name):
    kit.Canvas.shape = plain_shape
    clean = np.array(_sheet(name).convert("RGBA"))
    for folder, where in (("blood1", injured), ("blood2", down)):
        kit.Canvas.shape = _bloody(where)
        bloody = np.array(_sheet(name).convert("RGBA"))
        bloody[(bloody == clean).all(axis=2)] = 0
        os.makedirs(os.path.join(kit.OUT, "characters", folder), exist_ok=True)
        Image.fromarray(bloody).save(os.path.join(kit.OUT, "characters", folder, name + ".png"))


if __name__ == "__main__":
    names = ["mouse_" + animation for animation in kit.CHARACTERS["mouse"][2]] \
        + [name for name in motion.POSES if name.startswith("mouse") and name not in TURNED]
    with ProcessPoolExecutor(6) as pool:
        list(pool.map(draw, names))
