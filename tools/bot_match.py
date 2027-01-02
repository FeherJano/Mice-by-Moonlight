"""Plays whole matches, four bot mice against a bot cat, and tells who wins.

    python tools/bot_match.py                             every level against its own
    python tools/bot_match.py --pairs hard:normal         a hard cat against normal mice
    python tools/bot_match.py --maps 1 4 --matches 8      on these maps, so many matches on each
"kills" is how many of the four mice die: two is an even match. The same matches are played every time,
so two versions of the bots can be compared; with 24 matches half a kill is still chance.
"""
import argparse
import collections
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
RESULT = re.compile(r"^MATCH (\d+) (\d+) (\d+) (\d+) (\d+) (\d+) (.*)$", re.M)


def play(godot, cat, mouse, on, number, seconds, tune="", show=False):
    out = subprocess.run([godot, "--headless", "--fixed-fps", "60", "--path", GAME, "--", "--test=cat", "--scenario=aimatch", "--seed=%d" % (100 + number),
                          "--map=" + on, "--cat-level=" + cat, "--mouse-level=" + mouse, "--first=%d" % number, "--speed=1",
                          "--seconds=%d" % seconds] + (["--tune=" + tune] if tune else []),
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf8", errors="replace", timeout=900).stdout
    if "SCRIPT ERROR" in out:
        sys.exit(out[out.index("SCRIPT ERROR"):][:900])
    if show:
        print(out[out.index("--- bot match"):])
    found = RESULT.search(out)
    spent = re.search(r"^SPENT (.*)$", out, re.M)
    return (cat, mouse, on), [int(part) for part in found.groups()[:6]] + [json.loads(found.group(7)), json.loads(spent.group(1)) if spent else {}] if found else None


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--pairs", nargs="*", default=["easy:easy", "normal:normal", "hard:hard"], help="cat:mice")
    parser.add_argument("--maps", nargs="*", default=["0", "1", "3", "4"])
    parser.add_argument("--matches", type=int, default=6)
    parser.add_argument("--seconds", type=int, default=600, help="of the match, at most")
    parser.add_argument("--jobs", type=int, default=10)
    parser.add_argument("--tune", default="", help="other numbers for the bots (BotTuning), as name:1.5,other:2")
    parser.add_argument("--show", action="store_true", help="what every mouse did")
    parser.add_argument("--time", action="store_true", help="what their seconds go by with")
    parser.add_argument("--godot", default=os.environ.get("GODOT", r"C:\Program Files\Godot\Godot.exe"))
    options = parser.parse_args()
    pool = ThreadPoolExecutor(options.jobs)
    runs = {pair: [pool.submit(play, options.godot, *pair.split(":"), on, number, options.seconds, options.tune, options.show)
                   for on in options.maps for number in range(options.matches)] for pair in options.pairs}
    for pair in options.pairs:
        mine = [result[1] for result in (run.result() for run in runs[pair]) if result]
        if not mine:
            print("%-16s nothing played" % pair)
            continue
        mean = [sum(result[k] for result in mine) / len(mine) for k in range(6)]
        deeds = collections.Counter()
        spent = collections.Counter()
        for result in mine:
            deeds.update(result[6])
            spent.update(result[7])
        print("%-16s %3d matches: kills %.2f, escaped %.2f, hooks %.1f, generators %.1f, wriggled free %.1f, %.0f s | a match: %s" % (
            pair, len(mine), mean[1], mean[0], mean[2], mean[3], mean[4], mean[5],
            ", ".join("%s %.1f" % (deed, count / len(mine)) for deed, count in deeds.most_common())), flush=True)
        if options.time:
            for cats in (False, True):
                print("    %s: %s" % ("cat" if cats else "mice", ", ".join("%s %.0f" % (what.removeprefix("cat: "), seconds / len(mine))
                                                                            for what, seconds in spent.most_common() if what.startswith("cat: ") == cats and seconds / len(mine) >= 2)), flush=True)


if __name__ == "__main__":
    main()
