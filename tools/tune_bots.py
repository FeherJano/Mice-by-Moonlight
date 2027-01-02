"""Lets the hard bots play against each other to find better numbers for them (scripts/ai/bot_tuning.gd).

    python tools/tune_bots.py cat                         all numbers of the cat, by chases
    python tools/tune_bots.py mouse --only dodge_range vault_detour --tries 8
    python tools/tune_bots.py mouse --dry                 only tells, writes nothing

It makes up some sets of numbers near the present ones, plays chases with each against the present other
side, throws the worse half away and plays twice as many with the rest, until one is left. That one is
written down only if it beats the present numbers by more than chance would (two standard errors).
"""
import argparse
import math
import os
import random
import re
from concurrent.futures import ThreadPoolExecutor

import duel

FILE = os.path.join(duel.GAME, "scripts", "ai", "bot_tuning.gd")
CAT = ["lunge_margin", "cut_late", "blind_time", "cat_turn_back", "cat_cut_back", "cat_hide_stain", "cat_false_stain", "cat_wait", "cat_fake_pallet", "cat_round_pallet"]
MOUSE = ["sneak_after", "dodge_range", "vault_detour", "weak_loop", "lead_away", "mouse_run", "mouse_walk", "mouse_locker", "mouse_fake_drop"]
WORTHS = ("cat_", "mouse_")  # these may be below zero, and change by steps rather than shares


def read():
    with open(FILE, encoding="utf8") as file:
        return {name: float(value) for name, value in re.findall(r'^\t"(\w+)": (-?[\d.]+),', file.read(), re.M)}


def write(numbers):
    with open(FILE, encoding="utf8") as file:
        text = file.read()
    for name, value in numbers.items():
        text = re.sub(r'^(\t"%s": )-?[\d.]+,' % name, r"\g<1>%s," % value, text, flags=re.M)
    with open(FILE, "w", encoding="utf8", newline="\n") as file:
        file.write(text)


def another(now, names, rng):
    made = {}
    for name in names:
        value = now[name] + rng.gauss(0, 0.25) if name.startswith(WORTHS) else now[name] * math.exp(rng.gauss(0, 0.45))
        made[name] = round(value, 2)
    return made


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("side", choices=["cat", "mouse"])
    parser.add_argument("--only", nargs="*")
    parser.add_argument("--tries", type=int, default=6, help="sets of numbers to begin with")
    parser.add_argument("--chases", type=int, default=48, help="with each of them in the first round")
    parser.add_argument("--maps", nargs="*", default=["-10", "-11", "1", "4"])
    parser.add_argument("--jobs", type=int, default=11)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--dry", action="store_true")
    parser.add_argument("--godot", default=os.environ.get("GODOT", r"C:\Program Files\Godot\Godot.exe"))
    options = parser.parse_args()
    now = read()
    names = options.only or (CAT if options.side == "cat" else MOUSE)
    rng = random.Random(options.seed)
    sets = [{}] + [another(now, names, rng) for _ in range(options.tries)]  # (the first: as it is)
    times = [[] for _ in sets]
    better = -1 if options.side == "cat" else 1
    left = list(range(len(sets)))
    each = max(options.chases // len(options.maps), 1)
    first = 1000
    with ThreadPoolExecutor(options.jobs) as pool:
        while len(left) > 1:
            runs = [(k, pool.submit(duel.play, options.godot, "hard", "hard", on, first + start, min(6, each - start), 60,
                                    ",".join("%s:%s" % pair for pair in sets[k].items())))
                    for k in left for on in options.maps for start in range(0, each, 6)]
            for k, run in runs:
                times[k].extend(time for time, _, _ in run.result()[1])
            first += each
            mean = {k: sum(times[k]) / len(times[k]) for k in left}
            for k in sorted(left, key=lambda k: -better * mean[k]):
                print("%5.1f s in %3d chases: %s" % (mean[k], len(times[k]), sets[k] or "as it is"), flush=True)
            print(flush=True)
            made = sorted((k for k in left if k), key=lambda k: -better * mean[k])
            left = [0] + made[:len(made) // 2]
            if len(made) > 1:
                last = made[0]
                each *= 2
    ours, theirs = times[last], times[0]
    spread = lambda some: sum((x - sum(some) / len(some)) ** 2 for x in some) / (len(some) - 1) / len(some)
    gain = better * (sum(ours) / len(ours) - sum(theirs) / len(theirs))
    error = math.sqrt(spread(ours) + spread(theirs))
    print("best: %s, %.1f s better (give or take %.1f)" % (sets[last], gain, error))
    if gain < 2 * error:
        print("that may be chance: nothing changed")
    elif options.dry:
        print("(not written)")
    else:
        write(sets[last])
        print("written to %s" % os.path.relpath(FILE, duel.GAME))


if __name__ == "__main__":
    main()
