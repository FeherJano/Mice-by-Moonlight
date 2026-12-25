"""The little things that only live on the map (scripts/game/ambience.gd): birds, frogs,
moths, leaves and the like, all in one sheet.

    python tools/ambient_sprites.py                  just this
    python tools/make_sprites.py                     everything, this too

sprites/ambient/critters.png: a row of 12 x 12 frames for each of ROWS, looking right.
They stay smaller than a third of a mouse, so that nobody takes one for a player. The
rows are in the order of Critter.Kind (scripts/game/critter.gd): change them together.
"""
import os

from PIL import Image

SIDE = 12
COLUMNS = 5
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites", "ambient")
COLORS = {
    "b": (104, 78, 56), "B": (74, 54, 40), "l": (176, 150, 116), "o": (226, 158, 60), "k": (22, 20, 24),
    "g": (92, 138, 62), "G": (62, 100, 46), "y": (190, 204, 112), "w": (196, 192, 176), "W": (150, 145, 132),
    "r": (72, 116, 124), "R": (46, 78, 92), "f": (206, 130, 52), "F": (160, 92, 40), "s": (54, 48, 52),
    "S": (92, 84, 88), "e": (246, 206, 74), "n": (128, 110, 82), "c": (200, 208, 220, 150),
}

ROWS = [
    # Bird: standing, pecking, hopping, wings up, wings down.
    [["..bb...", ".bbkbo.", "Bbbll..", "Bbll...", ".n.n..."],
     [".......", ".bbb...", "Bbblbb.", ".bllkbo", ".n.n..."],
     ["..bb...", ".bbkbo.", "Bbbll..", "BBll...", "n..n..."],
     ["B..B...", "BB.BB..", ".BbBbb.", "Bbbbbko", "..ll..."],
     [".......", "...bb..", "BbbbBko", ".bBBBb.", "..B.BB."]],
    # Frog: sitting, its throat blown up, stretched in a leap.
    [[".g..gk.", "gGggggy", "gGGgggy", "gGgggg.", ".g..gk."],
     [".g..gk..", "gGgggyyy", "gGGggyyy", "gGgggyyy", ".g..gk.."],
     ["gG..g.gk", "..ggggg.", "..gGGggy", "..ggggg.", "gG..g.gk"]],
    # Grasshopper: sitting, leaping.
    [[".y.G.", "gggGk", ".y.G."], ["y...y..", ".gggGk.", "y...y.."]],
    # Moth: wings open, half, shut.
    [["w.w", ".W.", "w.w"], ["...", "wWw", "..."], [".w.", ".W.", ".w."]],
    # Leaf: four ways it lies and turns.
    [[".ff.", "fFff", ".ffF"], [".f.", "fFf", ".F.", ".f."], ["....", "fFfF", "...."], ["F..", "fF.", ".ff"]],
    # Beetle: two steps, pulled in.
    [["s.s.s", ".rRr.", "rrRrk", ".rRr.", "s.s.s"], [".s.s.", "srRrs", "rrRrk", "srRrs", ".s.s."], [".rrr.", "rrRrr", ".rrr."]],
    # Spider: two steps.
    [["s..s.s.", ".s.s.s.", "..SSs..", ".s.s.s.", "s..s.s."], [".s.ss..", ".s.s..s", "..SSs..", ".s.s..s", ".s.ss.."]],
    # Paper: flat, lifted, crumpled over.
    [["wwwwww", "wWWWWw", "wwwwww", "wWWWww", "wwwwww"], [".wwwww", "wWWWww", "WwwwwW", ".WWWW."], ["..www.", ".wWWww", "wwwWw.", ".www.."]],
    # The owl in its tree: eyes open, half shut, shut, looking aside.
    [["eee.eee", "eke.eke", "eee.eee", "...o..."], [".......", "eke.eke", "eee.eee", "...o..."], [".......", "BBB.BBB", ".......", "...o..."],
     ["eee.eee", "eek.eek", "eee.eee", "...o..."]],
]


def sheet():
    picture = Image.new("RGBA", (SIDE * COLUMNS, SIDE * len(ROWS)))
    for row, frames in enumerate(ROWS):
        for column, lines in enumerate(frames):
            wide = max(len(line) for line in lines)
            left, top = column * SIDE + (SIDE - wide) // 2, row * SIDE + (SIDE - len(lines)) // 2
            for y, line in enumerate(lines):
                for x, letter in enumerate(line):
                    if letter != ".":
                        color = COLORS[letter]
                        picture.putpixel((left + x, top + y), color if len(color) == 4 else color + (255,))
    return picture


def main(preview=None):
    os.makedirs(OUT, exist_ok=True)
    picture = sheet()
    picture.save(os.path.join(OUT, "critters.png"))
    if preview:
        ground = Image.new("RGBA", picture.size, (52, 66, 46, 255))
        ground.alpha_composite(picture)
        ground.resize((picture.width * 8, picture.height * 8), Image.NEAREST).save(os.path.join(preview, "critters.png"))


if __name__ == "__main__":
    import sys
    main(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--preview" else None)
