"""Pixel-art UI pieces in light brown and beige (Pillow): window frames, buttons,
fields, check boxes, slider, progress bar, scroll bar, tooltip and icons.

Each piece is drawn small (1 art pixel) and saved twice as large (nearest), so
the pixels stay crisp; the game builds its Theme from them (scripts/ui/ui_theme.gd)
as nine-patch style boxes. Run from the Game folder:

    python tools/make_ui.py [--preview FOLDER]
"""
import os
import sys

from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui")
SCALE = 2

# Palette: from the darkest outline to cream paper.
INK = (52, 36, 24, 255)
DARK = (96, 66, 42, 255)
BROWN = (138, 98, 62, 255)
WOOD = (178, 134, 88, 255)
TAN = (206, 168, 118, 255)
SAND = (224, 198, 152, 255)
BEIGE = (236, 220, 186, 255)
CREAM = (246, 236, 212, 255)
GOLD = (232, 184, 92, 255)
GREY = (176, 162, 140, 255)
GREY_DARK = (130, 118, 100, 255)
CLEAR = (0, 0, 0, 0)
# Pieces also saved at 1x (icons of the compact theme: dev menu, map editor).
SMALL = {"check_on", "check_off", "radio_on", "radio_off", "arrow_down", "arrow_up", "grabber", "grabber_hover"}
# Icons of the match HUD (MatchHUD), 12 x 12; only the 1x files are used, 3 times as large.
ICON_COLORS = {"o": INK, "g": (168, 160, 158, 255), "l": (206, 198, 192, 255), "p": (226, 150, 150, 255), "e": INK,
               "r": (200, 44, 40, 255), "w": CREAM, "d": (96, 88, 84, 255), "s": (150, 156, 160, 255), "y": GOLD,
               "n": (92, 190, 96, 255), "b": BROWN, "t": TAN}
MOUSE = """
.ooo....ooo.
oggpo..opggo
ogppooooppgo
.ooggggggoo.
.oggggggggo.
.ogeggggego.
.ogeggggego.
.oggggggggo.
..oglpplgo..
...ogllgo...
....oooo....
............"""
ICONS = {
    "healthy": MOUSE,
    "injured": """
.ooo....ooo.
oggpo..opggo
ogppooooppro
.ooggggggro.
.ogggggrrgo.
.ogegggrego.
.ogeggrgego.
.oggggggggo.
..oglppldo..
...orllgo...
....oroo....
.....r......""",
    "fleeing": """
.ooo....ooo.
oggpo..opggo
ogppooooppgo
.ooggggggoo.
sowwwggwwwo.
.owewggwewos
.owwwggwwwo.
.oggggggggo.
..ogoooogo..
..ogorrogo..
...ogoogo...
....oooo....""",
    "fleeing_hurt": """
.ooo....ooo.
oggpo..opggo
ogppooooppgo
.ooggrgggoo.
sowwwggwwwo.
.owewggwewos
.owwwggwwwo.
.ogggggggro.
..ogoooogo..
..rgorrogr..
...ogoogo...
....oooo....""",
    "dying": """
............
............
.ooo....ooo.
orgpo..oprgo
ogrpoooorpgo
.ooggggggoo.
.oeegggeego.
.oggggggggo.
..orlpplro..
.r.oooooo.r.
rrrrrrrrrrrr
.rrrrrrrrrr.""",
    "carried": """
.....yy.....
....yyyy....
...yyyyyy...
.....yy.....
.oo..yy..oo.
ogpooooooppo
.ogggggggoo.
.ogeggggego.
.oggggggggo.
..oglppldo..
...oooooo...
............""",
    "hooked": """
.....oo.....
.....ss.....
.....ss.....
.....sso....
......sso...
.oo....sso..
.oso...oso..
.osso..oso..
..osssssso..
...osssso.r.
....oooo.rrr
..........r.""",
    "dead": """
...oooooo...
..owwwwwwo..
.owwwwwwwwo.
.owwwwwwwwo.
.oweewweewo.
.oweewweewo.
.owwweewwwo.
..owwwwwwo..
...owowowo..
...owowowo..
....ooooo...
............""",
    "escaped": """
.ooooooo....
.obbbbbo....
.obtttbo.n..
.obtttbo.nn.
.obtttnnnnnn
.obtttnnnnnn
.obtytbo.nn.
.obtttbo.n..
.obtttbo....
.obtttbo....
.ooooooo....
............""",
    "generator": """
............
..oo..oo....
..oo..oo....
.oooooooooo.
.osssssssso.
.osyyosddso.
.osyyosddso.
.ossssssssoo
.oddddddddoo
.oooooooooo.
..oo....oo..
............""",
    "chest": """
............
............
..oooooooo..
.otttttttto.
.obbbbbbbbo.
oyyyyyyyyyyo
oooooyyooooo
obbbbyybbbbo
obtttootttbo
obbbbbbbbbbo
oyyyyyyyyyyo
.oooooooooo.""",
    "gate": """
.oooooooooo.
osssssssssso
osoooooooose
osodsoosdoso
osodsoosdoso
osodsoosdoso
osodsoosdoso
osodsnnsdoso
osodsoosdoso
osodsoosdoso
osodsoosdoso
oooooooooooo""".replace("e", "o"),
    "hatch": """
............
...oooooo...
..ossssssoo.
.osooooooso.
.osonnnnoso.
.osonoonoso.
.osonnnnoso.
.osonoonoso.
.osonnnnoso.
.osooooooso.
..osssssso..
...oooooo...""",
    "hook": """
....oooo....
....osso....
....osso....
....osso....
.....osso...
......osso..
.oo....oso..
.oso...oso..
.osso.osso..
..osssssso..
...oooooo...
............""",
    "clock": """
....oooo....
..oowwwwoo..
.owwwwwwwwo.
.owwwoowwwo.
owwwwoowwwwo
owwwwoowwwwo
owwwwoooowwo
owwwwwwwwwwo
.owwwwwwwwo.
.owwwwwwwwo.
..oowwwwoo..
....oooo....""",
    # Perks (Perks.ABOUT).
    "perk_self_care": """
............
..ooo..ooo..
.orrrooprro.
orrrrrprrrro
orrrrrrrrrro
orrrwwrrrrro
.orwwwwrrro.
..orwwrrro..
...orrrro...
....orro....
.....oo.....
............""",
    "perk_kindred": """
............
....oooo....
..ooyyyyoo..
.oyywwwwyyo.
oywwwoowwwyo
oywwoooowwyo
oywwoooowwyo
oywwwoowwwyo
.oyywwwwyyo.
..ooyyyyoo..
....oooo....
............""",
    "perk_teamwork": """
.oo......oo.
osso....osso
osdso..ossso
.oosso.sso..
...ossoso...
....osso....
...ososso...
..osso.osso.
.osso...osso
osdso...osdo
osso.....oso
.oo.......o.""",
    "perk_sprint": """
......oooo..
.....oyyo...
....oyyo....
...oyyo.....
..oyyyooo...
.oyyyyyyo...
.oooyyyo....
...oyyo.....
..oyyo......
..oyo.......
.oyo........
.oo.........""",
    "perk_insidious": """
....oooo....
..oowwwo....
.owwwoo.....
.owwo....o..
owwwo...owo.
owwo.....o..
owwo........
owwwo.......
.owwwo...oo.
.owwwwoooo..
..oowwwwo...
....oooo....""",
    "perk_claws": """
............
.oo..oo..oo.
.owo.owo.owo
.owo.owo.owo
..owoowoowo.
..owoowoowo.
..owoowoowo.
.owoowoowo..
.owoowoowo..
owoowoowo...
oo.oo.oo....
............""",
    "perk_paws": """
...oo..oo...
..oggooggo..
..oggooggo..
.ooggooggoo.
oggoo..ooggo
oggooooooggo
.ooogggggoo.
..oggppggo..
.oggppppggo.
.oggppppggo.
..oggooggo..
...oo..oo...""",
    "perk_bulldozer": """
......oo....
ooo..ooboo..
obbooobbto..
otbbboobbo..
.ootbbo.o...
...ooo.r....
..r...r.oo..
....oo.otbo.
.oootbo.otbo
obbbbtbo.obo
ottttbbo..oo
.oooooo.....""",
}


def icon(name, art):
    """An icon from its rows of letters (ICON_COLORS), saved at 1x only."""
    p = Pix(12, 12)
    rows = art.strip("\n").split("\n")
    assert len(rows) == 12 and all(len(row) == 12 for row in rows), name
    for y, row in enumerate(rows):
        for x, letter in enumerate(row):
            if letter != ".":
                p.put(x, y, ICON_COLORS[letter])
    p.image.save(os.path.join(OUT, "icon_" + name + "_small.png"))
    return p.image


class Pix:
    """A small pixel image with drawing helpers (inclusive coordinates)."""

    def __init__(self, w, h):
        self.image = Image.new("RGBA", (w, h), CLEAR)
        self.w, self.h = w, h

    def put(self, x, y, color):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.image.putpixel((x, y), color)

    def rect(self, x0, y0, x1, y1, color):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.put(x, y, color)

    def frame(self, x0, y0, x1, y1, color, cut_corners=False):
        """A one pixel ring; with cut corners the four corner pixels stay empty."""
        for x in range(x0, x1 + 1):
            if cut_corners and x in (x0, x1):
                continue
            self.put(x, y0, color)
            self.put(x, y1, color)
        for y in range(y0, y1 + 1):
            if cut_corners and y in (y0, y1):
                continue
            self.put(x0, y, color)
            self.put(x1, y, color)

    def save(self, name):
        big = self.image.resize((self.w * SCALE, self.h * SCALE), Image.NEAREST)
        big.save(os.path.join(OUT, name + ".png"))
        if name in SMALL:  # also at the art's own size, for the compact theme
            self.image.save(os.path.join(OUT, name + "_small.png"))
        return big


def bevel_box(w, h, body, light, shade, outline=INK, pressed=False):
    """A raised block: outline with cut corners, a light top edge, a two pixel
    shade at the bottom (pressed: shade on top, no bottom lip)."""
    p = Pix(w, h)
    p.frame(0, 0, w - 1, h - 1, outline, cut_corners=True)
    p.rect(1, 1, w - 2, h - 2, body)
    if pressed:
        p.rect(1, 1, w - 2, 2, shade)
    else:
        p.rect(1, 1, w - 2, 1, light)
        p.rect(1, 2, 1, h - 4, light)
        p.rect(1, h - 3, w - 2, h - 2, shade)
        p.rect(w - 2, 2, w - 2, h - 3, shade)
    return p


def window(fill, name, fill_alpha=255):
    """A window: a wooden frame (outline, light and shaded edges, studs at the
    corners) around paper. 24 x 24, nine-patch margins of 8."""
    p = Pix(24, 24)
    p.frame(0, 0, 23, 23, INK, cut_corners=True)
    p.rect(1, 1, 22, 22, WOOD)
    p.rect(1, 1, 22, 1, TAN)                 # lit top and left
    p.rect(1, 1, 1, 22, TAN)
    p.rect(1, 22, 22, 22, BROWN)             # shaded bottom and right
    p.rect(22, 1, 22, 22, BROWN)
    p.rect(2, 4, 21, 4, (*WOOD[:3], 255))
    p.frame(4, 4, 19, 19, DARK)              # inner line around the paper
    paper = (*fill[:3], fill_alpha)
    p.rect(5, 5, 18, 18, paper)
    p.rect(5, 5, 18, 5, (*SAND[:3], fill_alpha))   # the paper's shadow under the frame
    p.rect(5, 5, 5, 18, (*SAND[:3], fill_alpha))
    for cx, cy in ((2, 2), (20, 2), (2, 20), (20, 20)):   # brass studs
        p.put(cx, cy, GOLD)
        p.put(cx + 1, cy, DARK)
        p.put(cx, cy + 1, DARK)
        p.put(cx + 1, cy + 1, BROWN)
    return p.save(name)


def field(name, fill=CREAM, border=DARK):
    """A sunken field (text boxes, lists): dark border, inner shadow at the top
    and left. 12 x 12, margins 4."""
    p = Pix(12, 12)
    p.frame(0, 0, 11, 11, border, cut_corners=True)
    p.rect(1, 1, 10, 10, fill)
    p.rect(1, 1, 10, 1, SAND)
    p.rect(1, 1, 1, 10, SAND)
    return p.save(name)


def check_box(name, checked, round_box=False):
    p = Pix(12, 12)
    if round_box:
        for y in range(12):
            for x in range(12):
                d = ((x - 5.5) ** 2 + (y - 5.5) ** 2) ** 0.5
                if d <= 5.6:
                    p.put(x, y, DARK if d > 4.6 else (CREAM if d < 3.6 or y > 5 else SAND))
        if checked:
            for y in range(12):
                for x in range(12):
                    if ((x - 5.5) ** 2 + (y - 5.5) ** 2) ** 0.5 <= 2.3:
                        p.put(x, y, BROWN)
        return p.save(name)
    p.frame(0, 0, 11, 11, DARK, cut_corners=True)
    p.rect(1, 1, 10, 10, CREAM)
    p.rect(1, 1, 10, 1, SAND)
    p.rect(1, 1, 1, 10, SAND)
    if checked:
        for x, y in ((3, 6), (4, 7), (5, 8), (6, 7), (7, 6), (8, 5), (9, 4), (3, 5), (4, 6), (5, 7), (6, 6), (7, 5), (8, 4)):
            p.put(x, y, DARK)
        p.put(9, 3, DARK)
    return p.save(name)


def arrow(name, color=DARK, up=False):
    p = Pix(7, 5)
    for row in range(4):
        y = 3 - row if up else row
        p.rect(row, y + 0, 6 - row, y + 0, color)
    return p.save(name)


def grabber(name, body, light, shade):
    """The slider's knob: a small raised block, 8 x 12."""
    p = bevel_box(8, 12, body, light, shade)
    p.rect(3, 4, 4, 4, DARK)                 # grip lines
    p.rect(3, 6, 4, 6, DARK)
    return p.save(name)


def bar(name, body, light, shade, w=10, h=8):
    """A filled bar (slider's done part, progress fill, scroll grabber)."""
    p = Pix(w, h)
    p.frame(0, 0, w - 1, h - 1, INK, cut_corners=True)
    p.rect(1, 1, w - 2, h - 2, body)
    p.rect(1, 1, w - 2, 1, light)
    p.rect(1, h - 2, w - 2, h - 2, shade)
    return p.save(name)


def ribbon(name):
    """A title ribbon: a dark wooden band with notched ends, 24 x 14, margins 8 x 4."""
    p = Pix(24, 14)
    p.rect(0, 0, 23, 13, INK)
    p.rect(1, 1, 22, 12, DARK)
    p.rect(1, 1, 22, 1, BROWN)
    p.rect(1, 11, 22, 12, (70, 48, 30, 255))
    for k in range(4):                       # notches
        p.put(0, 5 + k, CLEAR)
        p.put(23, 5 + k, CLEAR)
        p.put(1, 6 + (k % 2), INK)
        p.put(22, 6 + (k % 2), INK)
    p.put(3, 3, GOLD)
    p.put(20, 3, GOLD)
    return p.save(name)


def separator(name):
    p = Pix(8, 3)
    p.rect(0, 0, 7, 0, BROWN)
    p.rect(0, 1, 7, 1, CREAM)
    return p.save(name)


def main():
    os.makedirs(OUT, exist_ok=True)
    pieces = {}
    pieces["window"] = window(BEIGE, "window")
    pieces["window_hud"] = window(BEIGE, "window_hud", fill_alpha=225)
    for state, body, light, shade, pressed in (("normal", TAN, BEIGE, BROWN, False), ("hover", SAND, CREAM, WOOD, False),
                                               ("pressed", WOOD, TAN, BROWN, True), ("disabled", GREY, BEIGE, GREY_DARK, False)):
        pieces["button_" + state] = bevel_box(16, 16, body, light, shade, pressed=pressed).save("button_" + state)
    focus = Pix(16, 16)
    focus.frame(1, 1, 14, 14, GOLD, cut_corners=True)
    pieces["focus"] = focus.save("focus")
    pieces["field"] = field("field")
    pieces["field_focus"] = field("field_focus", border=BROWN)
    pieces["popup"] = field("popup", fill=BEIGE, border=INK)
    pieces["tooltip"] = field("tooltip", fill=CREAM, border=INK)
    pieces["item_selected"] = bar("item_selected", TAN, SAND, WOOD)
    pieces["item_hover"] = bar("item_hover", SAND, CREAM, TAN)
    for name, checked, round_box in (("check_off", False, False), ("check_on", True, False),
                                     ("radio_off", False, True), ("radio_on", True, True)):
        pieces[name] = check_box(name, checked, round_box)
    pieces["arrow_down"] = arrow("arrow_down")
    pieces["arrow_up"] = arrow("arrow_up", up=True)
    pieces["grabber"] = grabber("grabber", TAN, CREAM, BROWN)
    pieces["grabber_hover"] = grabber("grabber_hover", SAND, CREAM, WOOD)
    pieces["track"] = field("track", fill=SAND)
    pieces["track_fill"] = bar("track_fill", WOOD, TAN, BROWN)
    pieces["progress_fill"] = bar("progress_fill", GOLD, (246, 214, 140, 255), (190, 140, 60, 255))
    pieces["scroll_grabber"] = bar("scroll_grabber", WOOD, TAN, BROWN, w=8, h=10)
    pieces["scroll_grabber_hover"] = bar("scroll_grabber_hover", TAN, SAND, WOOD, w=8, h=10)
    pieces["ribbon"] = ribbon("ribbon")
    pieces["separator"] = separator("separator")
    for name, art in ICONS.items():
        pieces["icon_" + name] = icon(name, art)
    if "--preview" in sys.argv:
        folder = sys.argv[sys.argv.index("--preview") + 1]
        os.makedirs(folder, exist_ok=True)
        x, sheet = 8, Image.new("RGBA", (900, 120), (40, 46, 40, 255))
        for name, image in pieces.items():
            big = image.resize((image.width * 2, image.height * 2), Image.NEAREST)
            if x + big.width > sheet.width:
                break
            sheet.alpha_composite(big, (x, 8))
            x += big.width + 8
        sheet.save(os.path.join(folder, "ui_pieces.png"))
    print("ui pieces written to", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
