"""Runs the tests in parallel and prints only what failed.

    python tools/test.py                    everything (about half an hour)
    python tools/test.py unit               the tests in tests/ only
    python tools/test.py kick locker hill   these scenarios (every map) and unit tests
    python tools/test.py kick --map test    on one map: 0, 1, -1 (random), test, -20 to -26 (indoor), -30 to -34 (styles)
Options: --jobs N (8 at a time), --godot PATH (or the GODOT environment variable).

A scenario is a scripted run of the real game (scripts/dev/dev_scenario.gd). The whole
output of each run is kept in the folder named in the last line.
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor, as_completed

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
LOGS = os.path.join(tempfile.gettempdir(), "topview_dbd_tests")
MAPS = ["0", "1", "2", "3", "4", "5", "6", "-1", "test"]
INDOOR = ["-20", "-21", "-22", "-23", "-24", "-25", "-26"]  # (MapLayouts.INDOOR)
STYLED = ["-30", "-31", "-32", "-33", "-34", "-35"]  # (MapLayouts.STYLED)
TIMEOUT = 400
SHOWN = 6  # failed lines printed for a run

# Scenario -> the character it is played with.
SCENARIOS = {name: "cat" for name in "aim aimatch attack habits devswitch extras falls generator hud motions poses ambience sway chase daze indicators kick tactics wits".split()}
SCENARIOS.update({name: "mouse" for name in """auras eightways carry cheats heal news spectate cues devmenu dying edge editor free freemap hints hook hooked slip items locker perks toy binoculars flashlight itemrow
    indoor overhead plunge rollers screens flights styles ledges lookdown objectives pallet reveal snap sounds stain stairs start""".split()})
ONLY_ON = {"plunge": ["1", "3", "5", "6"], "overhead": ["1", "3", "4", "5", "6"], "indoor": INDOOR + ["4", "5", "6"], "rollers": ["3", "-20"], "screens": ["3"], "flights": ["-20"], "styles": STYLED, "free": ["test"], "freemap": ["0", "1", "test"], "hud": ["test"], "itemrow": ["test"], "poses": ["test"], "sway": ["test"], "chase": ["-10", "-11"], "wits": ["-10", "-11"], "start": ["-10", "-11"], "stain": ["0", "1", "-1"]}

# Unit test -> how it is started.
UNITS = {name: ["--script", "tests/%s_test.gd" % name] for name in
         "eight_directions map_file map_shape outdoor start_spots soft_walls stairs_room tight_gaps wall_heights warehouse hospital school laboratory pallets wall_joints online".split()}
UNITS.update({name: ["res://tests/%s_test.tscn" % name] for name in
              "diagonal infection loadout lobby map_options map_styles menus sight vault wall_speed window_block".split()})
UNITS.update({"tutorial_" + side: ["res://tests/tutorial_test.tscn", "--", "--only=" + side] for side in ("mouse", "cat")})
UNITS["hill"] = ["--fixed-fps", "60", "res://tests/hill_test.tscn"]
UNITS["ledge"] = ["--fixed-fps", "60", "res://tests/ledge_test.tscn"]

# Too long for one run on this map: so many side by side, each with its share (--part=).
PARTS = {("falls", "5"): 4}

FAILED_COUNT = re.compile(r"(\d+)(?: of \d+)? (?:checks|cases) failed")


def run(godot, name, args):
    log = os.path.join(LOGS, name.replace(" ", "_") + ".txt")
    problems = []
    with open(log, "w", encoding="utf8") as out:
        game = subprocess.Popen([godot, "--headless", "--path", GAME] + args, stdout=out, stderr=subprocess.STDOUT)
        end = time.time() + TIMEOUT
        try:
            while game.poll() is None:
                time.sleep(0.5)
                if time.time() > end:
                    problems.append("stopped after %d s" % TIMEOUT)
                    break
                with open(log, encoding="utf8", errors="replace") as text:
                    if "Failed to load script" in text.read(): # (the game would run on without it, forever)
                        problems.append("stopped: a script does not load")
                        break
        finally:
            if game.poll() is None:
                game.kill()
            game.wait()
        if game.returncode != 0 and not problems:
            problems.append("exit code %d" % game.returncode)
    with open(log, encoding="utf8", errors="replace") as text:
        lines = text.read().splitlines()
    problems += [line for line in lines if line.startswith("FAIL") or "SCRIPT ERROR" in line or "Failed to load script" in line]
    counts = [int(found[1]) for found in map(FAILED_COUNT.search, lines) if found]
    if any(counts) and not problems:
        problems.append("%d checks failed" % max(counts))
    if not counts and name not in ("unit vault", "unit wall_speed"):  # (these two only measure)
        problems.append("never got to its end")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--map", choices=MAPS + INDOOR + STYLED)
    parser.add_argument("--jobs", type=int, default=8)
    parser.add_argument("--godot", default=os.environ.get("GODOT", r"C:\Program Files\Godot\Godot.exe"))
    options = parser.parse_args()
    names = [name.removesuffix("_test") for name in options.names] or ["unit"] + list(SCENARIOS)
    unknown = [name for name in names if name != "unit" and name not in SCENARIOS and name not in UNITS]
    if unknown:
        sys.exit("unknown: %s\nscenarios: %s\nunit tests: %s" % (" ".join(unknown), " ".join(sorted(SCENARIOS)), " ".join(sorted(UNITS))))
    runs = {}
    for name in names:
        for unit in UNITS if name == "unit" else [name] if name in UNITS else []:
            runs["unit " + unit] = UNITS[unit]
        if name in SCENARIOS:
            for on in [options.map] if options.map else ONLY_ON.get(name, MAPS):
                args = ["--", "--test=" + SCENARIOS[name], "--scenario=" + name, "--map=" + on]
                parts = PARTS.get((name, on), 1)
                for part in range(1, parts + 1):
                    runs["%s map %s" % (name, on) + (" part %d" % part if parts > 1 else "")] = args + (["--part=%d/%d" % (part, parts)] if parts > 1 else [])
    os.makedirs(LOGS, exist_ok=True)
    start = time.time()
    failed = 0
    with ThreadPoolExecutor(options.jobs) as pool:
        waiting = {pool.submit(run, options.godot, name, args): name for name, args in runs.items()}
        for done in as_completed(waiting):
            problems = done.result()
            if problems:
                failed += 1
                print("FAILED %s" % waiting[done])
                for line in problems[:SHOWN]:
                    print("   " + line[:200])
                if len(problems) > SHOWN:
                    print("   ... and %d more" % (len(problems) - SHOWN))
                sys.stdout.flush()
    print("%d of %d runs failed, %d s, logs: %s" % (failed, len(runs), time.time() - start, LOGS))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
