"""The later items (toy mouse, binoculars, flashlight) and the toy mouse on the ground, drawn
like the rest (make_sprites.py). Run from the Game folder:

    python tools/item_sprites.py
"""
import math
import os

from PIL import Image

import make_sprites as ms


def toy_mouse(c):
    """Seen from above, its nose forward: tin, red, with a big key on its back."""
    c.ellipse(0, 0, 3.4, 5.6, "red", 4.0)
    for x in (-2.6, 2.6):
        c.ellipse(x, 3.2, 1.5, 1.5, "hazard", 4.4)
    c.ellipse(0, 5.8, 0.9, 0.9, "black", 4.0)
    c.capsule([(0, -5.5), (1.5, -7)], 0.5, "metal_dark", 2.0)
    c.box(-3.2, -1.6, 3.2, -0.2, "metal", 6.0)                # the key
    c.box(-0.7, -2.5, 0.7, 0.8, "metal", 6.4)


def binoculars(c):
    """Two tubes side by side, the eyepieces up, the big lenses down."""
    for x in (-3.3, 3.3):
        c.box(x - 1.5, -6.6, x + 1.5, -3.8, "metal_dark", 3.6)   # the eyepiece
        c.box(x - 2.1, -4.0, x + 2.1, 0.6, "tyre", 4.0)
        c.box(x - 2.9, 0.4, x + 2.9, 4.6, "metal_dark", 4.4)     # the wide end
        c.ellipse(x, 5.0, 2.7, 1.9, "light", 4.8)
    c.box(-1.4, -3.0, 1.4, 0.4, "metal", 4.6)                  # the hinge with its wheel


def flashlight(c):
    c.capsule([(-4, -4.5), (1.5, 1.5)], 1.7, "metal_dark", 3.6)
    c.capsule([(1.5, 1.5), (3, 3)], 2.9, "metal", 4.4)
    c.ellipse(4.4, 4.4, 2.1, 2.1, "light", 4.8)
    c.box(-2.4, -2.8, -0.8, -1.2, "red", 5.2)                 # the switch


def on_the_ground(frame):
    """Local x is forward: running (two frames), fallen on its side, in pieces."""
    def draw(c):
        if frame == 3:
            c.ellipse(4, -3, 2.6, 2.0, "red", 2.4)
            c.ellipse(-3, 3, 2.8, 1.8, "red", 2.2)
            c.ellipse(5.5, 2.5, 1.3, 1.3, "hazard", 2.0)
            c.ellipse(-5.5, -3, 1.3, 1.3, "hazard", 2.0)
            c.capsule([(-1.5, -5), (1.5, -6)], 0.8, "metal", 2.4)
            c.capsule([(0.5, 5.5), (3, 6)], 0.5, "metal_dark", 1.6)
            c.ellipse(0, -0.5, 0.9, 0.9, "metal", 1.8)
            c.ellipse(1.5, 1.5, 0.7, 0.7, "tyre", 1.6)
            return
        lean = 1.2 if frame == 2 else 0.0
        side = 2.0 if frame == 2 else 2.8
        c.ellipse(0, 0, 5.0, side, "red", 3.4)
        if frame < 2:
            for y in (-2.4, 2.4):
                c.ellipse(2.6, y, 1.4, 1.4, "hazard", 3.8)
            wide = 2.6 if frame == 0 else 1.0                   # the key goes round
            c.box(-1.6, -wide, -0.4, wide, "metal", 5.2)
        else:
            c.ellipse(2.6, -2.2, 1.4, 1.2, "hazard", 3.2)
            c.box(-1.6, -5.0, -0.4, -1.5, "metal", 3.6)         # and sticks out to the side
            for x in (-2.4, 2.4):
                c.ellipse(x, 2.6, 1.3, 0.8, "tyre", 3.6)        # wheels in the air
        c.ellipse(5.2, lean, 0.8, 0.8, "black", 3.4)
        c.capsule([(-5, 0), (-7, 1.2 if frame == 1 else -1.2)], 0.5, "metal_dark", 1.6)
    return draw


def main():
    for name, draw in (("toy_mouse", toy_mouse), ("binoculars", binoculars), ("flashlight", flashlight)):
        ms.object_sheet(draw, (16, 16)).save(os.path.join(ms.OUT, "objects", name + ".png"))
    side = 20
    sheet = Image.new("RGBA", (side * 4, side * 8))
    for row in range(8):
        for frame in range(4):
            c = ms.Canvas((side, side), angle=row * math.pi / 4.0)
            on_the_ground(frame)(c)
            sheet.paste(Image.fromarray(c.render()), (frame * side, row * side))
    sheet.save(os.path.join(ms.OUT, "motion", "toy_mouse.png"))


if __name__ == "__main__":
    main()
