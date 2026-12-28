"""Pictures of a map in the real game, put together on one sheet: one look at one picture instead of many.

    python tools/map_shots.py OUT.png --map=4 --seed 1 --zoom 1.3 "24,14;95,37;52,44" [--fog] [--whole]
    python tools/map_shots.py OUT.png --plan=4:1,-26:1,-26:2      # only the plans (layout:seed), fast, without a window

Spots are cells; up to six to a sheet. --whole adds the whole map as the first picture. The project is the
one this file lies in, so a copy of the project makes pictures of the copy.
"""
import argparse
import glob
import os
import subprocess
import tempfile

from PIL import Image

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
GODOT = os.environ.get("GODOT", r"C:\Program Files\Godot\Godot.exe")


def run(args, seconds):
    done = subprocess.run([GODOT, "--path", GAME] + args, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=seconds)
    lines = (done.stdout + done.stderr).splitlines()
    for k, line in enumerate(lines):
        if "SCRIPT ERROR" in line or "SHADER ERROR" in line or "Parse Error" in line:
            print("\n".join(lines[k:k + 3]))
    return lines


def sheet(paths, out, wide):
    pictures = [Image.open(path).convert("RGB") for path in paths]
    columns = 1 if len(pictures) == 1 else 2 if len(pictures) < 5 else 3
    each = wide // columns
    pictures = [picture.resize((each, round(picture.height * each / picture.width))) for picture in pictures]
    rows = [pictures[k:k + columns] for k in range(0, len(pictures), columns)]
    whole = Image.new("RGB", (wide, sum(max(picture.height for picture in row) for row in rows)))
    y = 0
    for row in rows:
        for k, picture in enumerate(row):
            whole.paste(picture, (k * each, y))
        y += max(picture.height for picture in row)
    whole.save(out)
    print(out, whole.size, len(pictures), "pictures")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out")
    parser.add_argument("spots", nargs="?", default="")
    parser.add_argument("--map", default="4")
    parser.add_argument("--seed", default="1")
    parser.add_argument("--zoom", default="1.3")
    parser.add_argument("--other", default="-7,-2", help="where the cat stands from the spot, cells")
    parser.add_argument("--wide", type=int, default=1600)
    parser.add_argument("--fog", action="store_true")
    parser.add_argument("--whole", action="store_true")
    parser.add_argument("--plan")
    args = parser.parse_args()
    folder = tempfile.mkdtemp(prefix="map_shots_")
    if args.plan:
        for line in run(["--headless", "res://tests/map_preview.tscn", "--", "--out=" + folder, "--maps=" + args.plan], 110):
            if line.startswith(("seed", "  region", "  level", "  gate")):
                print(line)
        paths = [os.path.join(folder, "map_%s.png" % one.replace(":", "_")) for one in args.plan.split(",")]
    else:
        shot = os.path.join(folder, "shot.png")
        run(["--resolution", "1920x1080", "--", "--test=mouse", "--scenario=showcase", "--map=" + args.map, "--seed=" + args.seed, "--overview",
             "--zoom=" + args.zoom, "--shot=" + shot, "--spots=" + args.spots, "--other=" + args.other] + (["--fog"] if args.fog else []), 110)
        paths = sorted(glob.glob(os.path.join(folder, "shot_*.png")), key=lambda path: int(path.rsplit("_", 1)[1][:-4]))
        if not args.whole:
            paths = [path for path in paths if not path.endswith("shot_0.png")]
    paths = [path for path in paths if os.path.exists(path)]
    if not paths:
        raise SystemExit("no picture was made")
    sheet(paths[:6], args.out, args.wide)


if __name__ == "__main__":
    main()
