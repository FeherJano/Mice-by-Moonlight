"""Plays many chases between two bots and tells how long the mouse lasts.

    python tools/duel.py                              every pair of levels, on every map
    python tools/duel.py --cat hard --mouse easy      one pair
    python tools/duel.py --maps -10 -11 --rounds 24   on these maps, so many chases on each
A longer time is a better mouse or a worse cat. The chases start the same way for every
pair, so the numbers of two pairs (or of two versions of the bots) can be compared.
"""
import argparse
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
LEVELS = ["easy", "normal", "hard"]  # (and "cheater" for the cat)
RESULT = re.compile(r"^DUEL (\d+) ([\d.]+) (-?[\d.]+) (.*)$", re.M)


def play(godot, cat, mouse, on, first, rounds, limit, tune=""):
    out = subprocess.run([godot, "--headless", "--fixed-fps", "60", "--path", GAME, "--", "--test=cat", "--scenario=duel", "--seed=7",
                          "--map=" + on, "--cat-level=" + cat, "--mouse-level=" + mouse, "--first=%d" % first,
                          "--rounds=%d" % rounds, "--limit=%d" % limit, "--seconds=38"] + (["--tune=" + tune] if tune else []),
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf8", errors="replace", timeout=600).stdout
    if "SCRIPT ERROR" in out:
        sys.exit(out[out.index("SCRIPT ERROR"):][:900])
    return (cat, mouse, on), [(float(time), float(hit), dict(re.findall(r'"(\w+)": (\d+)', tally)))
                              for _, time, hit, tally in RESULT.findall(out)]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--cat", nargs="*", choices=LEVELS + ["cheater"], default=LEVELS)
    parser.add_argument("--mouse", nargs="*", choices=LEVELS, default=LEVELS)
    parser.add_argument("--maps", nargs="*", default=["-10", "-11", "1"])
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--limit", type=int, default=60)
    parser.add_argument("--jobs", type=int, default=12)
    parser.add_argument("--tune", default="", help="other numbers for the bots (BotTuning), as name:1.5,other:2")
    parser.add_argument("--godot", default=os.environ.get("GODOT", r"C:\Program Files\Godot\Godot.exe"))
    options = parser.parse_args()
    part = 12 # chases in one run of the game; it starts no new one after 38 seconds
    found = {}
    with ThreadPoolExecutor(options.jobs) as pool:
        runs = [pool.submit(play, options.godot, cat, mouse, on, first, min(part, options.rounds - first), options.limit, options.tune)
                for cat in options.cat for mouse in options.mouse for on in options.maps
                for first in range(0, options.rounds, part)]
        for run in runs:
            key, chases = run.result()
            found.setdefault(key, []).extend(chases)
    for cat in options.cat:
        for mouse in options.mouse:
            everything = []
            for on in options.maps + ["all"]:
                chases = everything if on == "all" else found[(cat, mouse, on)]
                if on != "all":
                    everything += chases
                if not chases:
                    print("cat %-6s mouse %-6s map %-4s nothing played" % (cat, mouse, on))
                    continue
                times = sorted(time for time, _, _ in chases)
                mean = {deed: sum(int(tally[deed]) for _, _, tally in chases) / len(chases) for deed in chases[0][2]}
                print("cat %-6s mouse %-6s map %-4s %3d chases: %5.1f s on average, median %5.1f, %3d%% never caught, %s" % (
                    cat, mouse, on, len(times), sum(times) / len(times), times[len(times) // 2],
                    100 * sum(time >= options.limit for time in times) // len(times),
                    ", ".join("%s %.1f" % pair for pair in mean.items())))


if __name__ == "__main__":
    main()
