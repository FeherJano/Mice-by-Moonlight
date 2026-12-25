"""The other looks of the characters (Skins in scripts/match/skins.gd): the same drawings as
make_sprites.py and motion_sprites.py, in other furs, some with patches.

    python tools/skin_sprites.py [--preview FOLDER]

Writes assets/sprites/characters/<skin>/<role>_<animation>.png. The first look of each role is
characters/<role>_<animation>.png itself. Run it again after changing a pose there.
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image

import make_sprites as kit
import motion_sprites as motion

## Heads that are drawn by themselves around the middle: where they are on the body.
HEADS = {"cat_head": 20.0, "cat_licking": 20.0}
## Drawn with the head at the other end: patches are turned round there.
TURNED = ("mouse_hang", "mouse_struggle", "mouse_hang_bad", "mouse_impaled", "mouse_hook_death", "mouse_hook_dead")


def hooded(x, y):
    """Dark over the head and shoulders and on the rump, light between."""
    return x > 2.6 or x < -4.6 and abs(y) < 3.4


def points(x, y):
    """A Siamese: dark face, paws and tail."""
    return x > 7.4 or x < -9.4 or abs(y) > 6.0


def calico(x, y):
    """White with dark patches here and there: over an ear, the shoulder, the rump."""
    return (x - 9.0) ** 2 + (y + 4.0) ** 2 < 13.0 or (x - 0.5) ** 2 + (y - 3.6) ** 2 < 11.0 or (x + 7.0) ** 2 + (y + 2.2) ** 2 < 12.0 \
        or (x - 19.0) ** 2 + (y + 4.0) ** 2 < 11.0 # (a head by itself, see HEADS)


# skin: (role, colours, where the "patch" colour goes or None)
SKINS = {
    "brown": ("mouse", {"fur": ((92, 58, 36), (142, 96, 60), (188, 140, 94)), "fur_dark": ((62, 40, 26), (98, 66, 42), (128, 90, 60))}, None),
    "cream": ("mouse", {"fur": ((164, 146, 122), (212, 196, 170), (240, 230, 210)), "fur_dark": ((126, 110, 92), (164, 146, 122), (190, 172, 148)),
                        "eye": ((96, 16, 26), (150, 28, 40), (220, 90, 90))}, None),
    "hooded": ("mouse", {"fur": ((150, 146, 142), (200, 196, 190), (232, 228, 222)), "patch": ((30, 28, 34), (52, 48, 56), (86, 80, 90))}, hooded),
    "ginger": ("cat", {"cat": ((146, 76, 30), (200, 114, 48), (236, 162, 88)), "cat_stripe": ((106, 50, 20), (150, 74, 30), (180, 98, 46)),
                       "cat_eye": ((40, 110, 40), (90, 180, 70), (170, 230, 130))}, None),
    "siamese": ("cat", {"cat": ((160, 140, 114), (208, 188, 158), (236, 222, 198)), "cat_stripe": ((160, 140, 114), (200, 180, 150), (226, 210, 184)),
                        "patch": ((42, 30, 28), (70, 52, 46), (104, 80, 70)), "cat_eye": ((40, 90, 170), (80, 150, 230), (170, 215, 255))}, points),
    "calico": ("cat", {"cat": ((172, 164, 156), (224, 218, 208), (246, 242, 234)), "cat_stripe": ((150, 78, 30), (208, 122, 52), (238, 168, 92)),
                       "patch": ((34, 28, 30), (58, 48, 50), (92, 78, 78)), "cat_eye": ((120, 90, 20), (200, 160, 40), (245, 220, 110))}, calico),
}


def dress(skin, sheet):
    """From here on this process draws everything in `skin`."""
    role, colours, where = SKINS[skin]
    kit.PALETTE.update(colours)
    if where is None:
        return
    fur, ahead = "fur" if role == "mouse" else "cat", HEADS.get(sheet, 0.0)
    if sheet in TURNED:
        ahead_of = where

        def where(x, y):
            return ahead_of(0.4 - x, y)
    plain = kit.Canvas.shape

    def shape(self, inside, material, top, dome=True):
        if material not in (fur, fur + "_stripe"):
            return plain(self, inside, material, top, dome)
        plain(self, lambda x, y: -1.0 if where(x + ahead, y) else inside(x, y), material, top, dome)
        plain(self, lambda x, y: inside(x, y) if where(x + ahead, y) else -1.0, "patch", top, dome)
    kit.Canvas.shape = shape


def draw(job):
    skin, name = job
    dress(skin, name)
    role, animation = name.split("_", 1)
    if name in motion.POSES:
        sheet = motion.pose_sheet(*motion.POSES[name])
    else:
        size = kit.CHARACTERS[role][1]
        sheet = kit.character_sheet(kit.CHARACTERS[role][0], size, [animation])[animation]
    folder = os.path.join(kit.OUT, "characters", skin)
    os.makedirs(folder, exist_ok=True)
    sheet.save(os.path.join(folder, name + ".png"))
    return job


def main(preview=None):
    names = {role: [role + "_" + animation for animation in kit.CHARACTERS[role][2]]
             + [name for name in motion.POSES if name.startswith(role)] for role in ("mouse", "cat")}
    jobs = [(skin, name) for skin in SKINS for name in names[SKINS[skin][0]]]
    with ProcessPoolExecutor(8, max_tasks_per_child=1) as pool: # (a process keeps its first skin)
        list(pool.map(draw, jobs))
    if preview:
        os.makedirs(preview, exist_ok=True)
        for role in names:
            looks = [""] + [skin for skin in SKINS if SKINS[skin][0] == role]
            show = ["mouse_run", "mouse_work", "mouse_hang"] if role == "mouse" else ["cat_run", "cat_head", "cat_body", "cat_strike"]
            rows = []
            for look in looks:
                parts = [Image.open(os.path.join(kit.OUT, "characters", look, name + ".png")) for name in show]
                rows.append([part.crop((0, 0, part.width // (part.width * 8 // part.height), part.height)) for part in parts])
            wide = sum(part.width for part in rows[0])
            high = max(part.height for part in rows[0])
            sheet = Image.new("RGBA", (wide * len(rows), high))
            for k, row in enumerate(rows):
                x = k * wide
                for part in row:
                    sheet.paste(part, (x, 0))
                    x += part.width
            kit._on_ground(sheet, 2, (74, 92, 62, 255)).save(os.path.join(preview, "skins_%s.png" % role))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None)
