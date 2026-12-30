"""The game's icon: a black cat before the full moon, over a frightened mouse.

    python tools/make_icon.py [PREVIEW.png]

Writes assets/ui/app_icon.png (the project's and the window's), app_icon.ico (the exe's) and
boot_splash.png (shown while the game starts: the icon and the name). Pixel art, so
every size is drawn on a grid of its own, not shrunk; the smallest is drawn by hand (BY_HAND).
"""
import math
import os
import struct
import sys
from io import BytesIO

from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui")
FONT = os.path.join(OUT, "..", "fonts", "Raleway-Bold.ttf")
NIGHT = [(18, 18, 38), (24, 25, 52), (32, 34, 68), (42, 46, 86)]  # from the edge to the moon
FRAME, FRAME_LIGHT = (92, 60, 40), (136, 92, 58)
MOON = [(246, 232, 186), (228, 208, 156), (200, 176, 128)]
FUR, FUR_LIGHT, FUR_DARK = (30, 27, 40), (78, 74, 108), (16, 14, 24)
EYE, EYE_LIGHT, PUPIL = (244, 196, 40), (255, 236, 130), (20, 14, 16)
INK, GREY, GREY_LIGHT, PINK, PINK_DARK, WHITE = (40, 30, 34), (150, 144, 146), (196, 190, 190), (232, 150, 156), (178, 96, 108), (252, 248, 240)


# The smallest by hand (Godot takes only 16, 32, 48, 64, 128 and 256 into the exe): only the moon and the cat, no mouse. The left half, mirrored.
LETTERS = {".": None, "f": FRAME, "F": FRAME_LIGHT, "n": NIGHT[1], "N": NIGHT[3], "m": MOON[0], "M": MOON[1], "c": FUR, "l": FUR_LIGHT, "d": FUR_DARK, "p": (128, 70, 86), "y": EYE, "Y": EYE_LIGHT, "b": PUPIL, "o": PINK}
BY_HAND = {
    16: [".FFFFFFF", "FnNmmmmm", "FNmmmmmm", "Fllmmmmm", "Fclcmmmm", "Fcpclmmm", "fcppclll", "fccccccc", "fcYccccc", "fcyybycc", "fccyybyc", "fccccccc", "fnccccco", "fnnccccc", "fncccccc", ".fffffff"],
}


class Grid:
    """`side` pixels across; everything is given on a square of 64."""

    def __init__(self, side):
        self.side, self.unit = side, 64.0 / side
        self.image = Image.new("RGBA", (side, side))

    def paint(self, inside, color):
        """`color` (one, or a function of x and y) where `inside`(x, y)."""
        for y in range(self.side):
            for x in range(self.side):
                at = ((x + 0.5) * self.unit, (y + 0.5) * self.unit)
                if inside(*at):
                    picked = color(*at) if callable(color) else color
                    self.image.putpixel((x, y), (*picked, 255))


def round_square(margin, corner):
    def inside(x, y):
        dx = max(abs(x - 32) - (32 - margin - corner), 0)
        dy = max(abs(y - 32) - (32 - margin - corner), 0)
        return dx * dx + dy * dy <= corner * corner
    return inside


def oval(cx, cy, rx, ry):
    return lambda x, y: ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0


def polygon(*points):
    def inside(x, y):
        found = False
        for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
            if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
                found = not found
        return found
    return inside


def both(shape):
    """The shape and its mirror image."""
    return lambda x, y: shape(x, y) or shape(64 - x, y)


def any_of(*shapes):
    return lambda x, y: any(shape(x, y) for shape in shapes)


def cut(shape, frame):
    return lambda x, y: shape(x, y) and frame(x, y)


def icon(side):
    grid = Grid(side)
    if side in BY_HAND:
        for y, row in enumerate(BY_HAND[side]):
            for x, letter in enumerate(row + row[::-1]):
                if LETTERS[letter]:
                    grid.image.putpixel((x, y), (*LETTERS[letter], 255))
        return grid.image
    pixel = grid.unit
    small = side <= 32
    edge = 2.0 if not small else pixel
    inner = round_square(edge, 10.0)
    grid.paint(round_square(0.0, 12.0), lambda x, y: FRAME_LIGHT if y < 20 - x * 0.3 else FRAME)

    moon_at, moon_r = (32.0, 28.0), 25.0
    def sky(x, y):
        far = math.hypot(x - moon_at[0], y - moon_at[1])
        return NIGHT[max(0, min(3, int(3.99 - (far - moon_r) / 4.0)))]
    grid.paint(inner, sky)
    if not small:
        for x, y in ((8, 9), (56, 12), (6, 34), (58, 38), (12, 51)):
            grid.paint(cut(lambda px, py, x=x, y=y: abs(px - x) < pixel * 0.51 and abs(py - y) < pixel * 0.51, inner), (170, 176, 214))
    def moonlight(x, y):
        shade = (x - moon_at[0]) + (y - moon_at[1])
        return MOON[0] if shade < 8 else MOON[1] if shade < 25 else MOON[2]
    grid.paint(cut(oval(*moon_at, moon_r, moon_r), inner), moonlight)
    for crater in (oval(17, 17, 3.6, 3.0), oval(43, 9.5, 3.2, 2.6), oval(27, 7.5, 1.8, 1.6), oval(50.5, 24, 2.6, 3.2), oval(11.5, 29, 2.0, 2.6)):
        grid.paint(crater, MOON[1])

    # The cat: shoulders, head, ears; lit by the moon along its edge.
    ear = both(polygon((13, 34), (14.5, 10), (30, 23)))
    head = any_of(oval(32, 34, 20, 15), ear)
    cat = cut(any_of(head, oval(32, 66, 29, 21)), inner)
    grid.paint(cat, FUR)
    rim = 1.2 if not small else pixel
    grid.paint(lambda x, y: cat(x, y) and inner(x, y - rim) and not cat(x, y - rim) and y < 60, FUR_LIGHT)
    if not small:
        grid.paint(lambda x, y: oval(32, 66, 29, 21)(x, y) and oval(32, 37, 20, 15)(x, y) and not head(x, y), FUR_DARK)
    grid.paint(both(polygon((17, 28), (17.4, 16.5), (25, 23.5))), PINK_DARK if not small else (96, 58, 76))
    if not small:
        for stripe in (polygon((31, 20.5), (33, 20.5), (32.6, 27), (31.4, 27)), both(polygon((26, 21.5), (28, 21), (29, 25.5), (28, 26)))):
            grid.paint(stripe, FUR_DARK)

    # Its eyes glow, slit and slanting inward.
    grid.paint(both(polygon((14.5, 27.5), (28.5, 33), (27.5, 38.5), (22, 40), (16, 37))), FUR_DARK)
    grid.paint(both(polygon((16, 29.3), (27.5, 33.8), (26.3, 37.6), (22, 38.8), (17.4, 36))), lambda x, y: EYE_LIGHT if y < 33.5 else EYE)
    grid.paint(both(lambda x, y: abs(x - 22.5) < max(1.0, pixel * 0.51) and 30.5 < y < 38.8), PUPIL)

    # The mouse under its chin, seen from the front.
    low = 1.0 if small else 0.0
    face = any_of(oval(32, 54 + low, 8.4, 7.6), both(oval(23.6, 47.6 + low, 5.2, 5.0)))
    grid.paint(cut(lambda x, y: any(face(x + dx, y + dy) for dx, dy in ((pixel, 0), (-pixel, 0), (0, pixel), (0, -pixel))), inner), INK)
    grid.paint(cut(face, inner), lambda x, y: GREY_LIGHT if y < 50 + low else GREY)
    grid.paint(both(oval(23.4, 47.8 + low, 3.0, 2.9)), PINK)
    grid.paint(both(oval(28.2, 52.6 + low, 2.7, 3.1)), WHITE)
    grid.paint(both(oval(28.6, 52.6 + low, 1.1, 1.3) if not small else (lambda x, y: 28 <= x < 30 and 52 <= y < 54)), PUPIL)
    grid.paint(oval(32, 57.4, 1.6, 1.2), PINK_DARK)
    return grid.image


def write_ico(path, pictures):
    """As PNGs, each size as it was drawn (Pillow would shrink the largest)."""
    datas = []
    for picture in pictures:
        data = BytesIO()
        picture.save(data, "PNG")
        datas.append(data.getvalue())
    at = 6 + 16 * len(pictures)
    with open(path, "wb") as file:
        file.write(struct.pack("<HHH", 0, 1, len(pictures)))
        for picture, data in zip(pictures, datas):
            file.write(struct.pack("<BBBBHHII", picture.width % 256, picture.height % 256, 0, 0, 1, 32, len(data), at))
            at += len(data)
        for data in datas:
            file.write(data)


def splash(picture):
    """On the colour of boot_splash/bg_color (project.godot)."""
    image = Image.new("RGB", (640, 360), (5, 5, 10))
    image.paste(picture, (192, 20), picture)
    font = ImageFont.truetype(FONT, 44)
    ImageDraw.Draw(image).text((320, 322), "Mice by Moonlight", MOON[0], font, "mm")
    return image


def main():
    drawn = {side: icon(side) for side in (16, 32, 48, 64)}
    large = drawn[64].resize((256, 256), Image.NEAREST)
    pictures = [*drawn.values(), drawn[64].resize((128, 128), Image.NEAREST), large]
    large.save(os.path.join(OUT, "app_icon.png"))
    write_ico(os.path.join(OUT, "app_icon.ico"), pictures)
    splash(large).save(os.path.join(OUT, "boot_splash.png"))
    if len(sys.argv) > 1:
        sheet = Image.new("RGB", (1400, 620), (240, 240, 240))
        sheet.paste((32, 32, 36), (0, 420, 1400, 620))
        sheet.paste(large, (10, 10), large)
        x = 280
        for picture in pictures[:4]:
            big = picture.resize((picture.width * (208 // picture.width), ) * 2, Image.NEAREST)
            sheet.paste(big, (x, 10), big)
            for y in (300, 480):
                sheet.paste(picture, (x + 40, y), picture)
            x += 220
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
