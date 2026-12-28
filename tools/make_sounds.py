"""Generates most sound effects in assets/sounds/ (16-bit mono WAV); the recorded ones
come from import_sounds.py.

Pure Python (no numpy), seeded, so running it again gives the same files:
    python tools/make_sounds.py
Swap any file for a real recording with the same name later.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
random.seed(7)


# Recorded by now (import_sounds.py). Still computed, or the noise of those after them would change.
RECORDED = ["footstep", "door_open", "door_close", "lid", "grab", "hook", "pallet", "pallet_break", "hit", "attack_blocked", "generator_kick",
            "vault", "vault_clatter", "vault_land", "vault_dash", "gate", "crows", "generator"]


def save(name, samples):
    if name in RECORDED:
        return
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = 0.9 / peak if peak > 0.9 else 1.0
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767)) for s in samples))


def length(seconds):
    return int(seconds * RATE)


def envelope(i, n, attack=0.005, decay=None):
    t = i / RATE
    a = min(1.0, t / attack) if attack > 0 else 1.0
    d = math.exp(-t / decay) if decay else 1.0 - i / n
    return a * d


def lowpass(samples, amount):
    out, last = [], 0.0
    for s in samples:
        last += (s - last) * amount
        out.append(last)
    return out


def noise(n):
    return [random.uniform(-1, 1) for _ in range(n)]


def thump(seconds, freq, decay):
    n = length(seconds)
    return [math.sin(2 * math.pi * freq * (i / RATE) * (1 + 0.5 * math.exp(-i / RATE / 0.02))) * envelope(i, n, 0.003, decay) for i in range(n)]


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]


def delay(samples, seconds):
    return [0.0] * length(seconds) + samples


def tone(seconds, freq, decay=None, attack=0.005, volume=1.0):
    n = length(seconds)
    return [volume * math.sin(2 * math.pi * freq * i / RATE) * envelope(i, n, attack, decay) for i in range(n)]


os.makedirs(OUT, exist_ok=True)

# Footstep: a short, soft scuff.
n = length(0.09)
save("footstep", [s * envelope(i, n, 0.002, 0.02) * 0.5 for i, s in enumerate(lowpass(noise(n), 0.25))])

# Heartbeat: lub-dub, low, with overtones that small speakers can play, too (they have
# nothing below some 150 Hz: the low part alone cannot be heard there).
def heart(low):
    return mix(thump(0.25, low, 0.06), [0.75 * s for s in thump(0.25, low * 2.3, 0.045)], [0.55 * s for s in thump(0.2, low * 4.1, 0.03)],
               tone(0.12, low * 6.5, 0.018, volume=0.25))


save("heartbeat", mix(heart(58), [0.7 * s for s in delay(heart(50), 0.2)]))

# Generator: a one second loop of four pistons chugging (each beat a thump and a
# clack, the second and fourth lighter) over a low hum in whole cycles.
n = length(1.0)
rattle = lowpass(noise(n), 0.05)
hum = [0.16 * (math.sin(2 * math.pi * 55 * i / RATE) + 0.5 * math.sin(2 * math.pi * 110 * i / RATE)) + 0.2 * rattle[i] for i in range(n)]
beats = [delay([volume * s for s in mix(thump(0.2, 85, 0.045), tone(0.08, 330, 0.012, volume=0.45), tone(0.06, 870, 0.007, volume=0.25))], 0.25 * k)
         for k, volume in enumerate((0.75, 0.5, 0.65, 0.5))]
save("generator", mix(hum, *beats)[:n])

# Pallet: wooden crash.
n = length(0.5)
crack = [s * envelope(i, n, 0.001, 0.05) for i, s in enumerate(lowpass(noise(n), 0.6))]
save("pallet", mix(crack, thump(0.4, 70, 0.12)))

# Pallet break: splintering.
n = length(0.6)
save("pallet_break", [s * envelope(i, n, 0.001, 0.12) * (0.6 + 0.4 * math.sin(i / 40.0)) for i, s in enumerate(lowpass(noise(n), 0.8))])

# Vault: a quick whoosh.
n = length(0.3)
save("vault", [s * math.sin(math.pi * i / n) * 0.6 for i, s in enumerate(lowpass(noise(n), 0.15))])

# Hit: a slash.
n = length(0.18)
save("hit", mix([s * envelope(i, n, 0.001, 0.04) for i, s in enumerate(noise(n))], tone(0.18, 900, 0.03, volume=0.4)))

# Hook: metallic clank.
save("hook", mix(tone(0.8, 523, 0.25), tone(0.8, 1381, 0.15, volume=0.6), tone(0.8, 2217, 0.08, volume=0.4),
                 [s * envelope(i, length(0.05), 0.001, 0.01) for i, s in enumerate(noise(length(0.05)))]))

# Locker: a metal door.
save("locker", mix(tone(0.4, 180, 0.1), tone(0.4, 410, 0.07, volume=0.5), thump(0.3, 90, 0.05)))

# Its doors in use: a soft creak open, a quiet click shut, and thrown open or slamming
# behind someone in a hurry. (A generator of its own: the sounds after it stay the same.)
kept = random.getstate()
random.seed(11)
n = length(0.32)
creak = [0.16 * math.sin(2 * math.pi * (240 + 90 * i / n) * i / RATE + 2.2 * math.sin(2 * math.pi * 31 * i / RATE)) * math.sin(math.pi * i / n) for i in range(n)]
save("door_open", mix(creak, tone(0.08, 620, 0.012, volume=0.2)))
save("door_close", mix(tone(0.2, 190, 0.05, volume=0.25), tone(0.1, 520, 0.015, volume=0.15), [0.3 * s for s in thump(0.15, 95, 0.03)]))
n = length(0.3)
bang = [s * envelope(i, n, 0.001, 0.03) for i, s in enumerate(lowpass(noise(n), 0.5))]
save("door_slam", mix(bang, thump(0.4, 75, 0.09), tone(0.5, 210, 0.12, volume=0.6), tone(0.5, 467, 0.09, volume=0.4),
                      delay(tone(0.3, 215, 0.07, volume=0.3), 0.09)))

# A chest's lid, wood on wood; something pulled out of somewhere; the hatch's lid.
save("lid", mix([0.5 * s for s in thump(0.2, 130, 0.04)], [0.4 * s * envelope(i, length(0.1), 0.001, 0.015) for i, s in enumerate(lowpass(noise(length(0.1)), 0.5))]))
n = length(0.25)
save("grab", [s * math.sin(math.pi * i / n) ** 2 * 0.7 for i, s in enumerate(lowpass(noise(n), 0.3))])
save("hatch", mix(thump(0.5, 60, 0.12), tone(0.6, 147, 0.15, volume=0.7), tone(0.5, 330, 0.08, volume=0.4)))

# A reckless vault: it knocks against the boards and comes down hard. A fast one: a sharp
# rush of air with one tap on the ledge.
n = length(0.09)
knock = [s * envelope(i, n, 0.001, 0.02) for i, s in enumerate(lowpass(noise(n), 0.55))]
save("vault_clatter", mix(knock, thump(0.15, 160, 0.03), delay([0.6 * s for s in knock], 0.07), delay([0.5 * s for s in thump(0.12, 210, 0.02)], 0.13)))
save("vault_land", mix(thump(0.3, 85, 0.06), [0.4 * s for s in knock], delay([0.35 * s for s in thump(0.15, 110, 0.03)], 0.1)))
n = length(0.22)
rush = [s * math.sin(math.pi * (i / n) ** 0.6) * 0.8 for i, s in enumerate(lowpass(noise(n), 0.35))]
save("vault_dash", mix(rush, delay([0.4 * s for s in thump(0.1, 170, 0.02)], 0.05)))
random.setstate(kept)

# Crows: three caws.
caws = []
for k in range(3):
    n = length(0.18)
    caw = [math.sin(2 * math.pi * (700 - 900 * i / n) * i / RATE + 3 * math.sin(2 * math.pi * 90 * i / RATE)) * math.sin(math.pi * i / n) * 0.5 for i in range(n)]
    caws.append(delay(caw, 0.25 * k))
save("crows", mix(*caws))

# Exit gate: rising siren.
n = length(1.2)
save("gate", [0.5 * math.sin(2 * math.pi * (300 + 300 * i / n) * i / RATE) * min(1.0, i / 2000) * (1 - i / n) for i in range(n)])

# Generator done: a bright chord.
save("generator_done", mix(tone(1.0, 523, 0.4, volume=0.5), tone(1.0, 659, 0.4, volume=0.5), tone(1.0, 784, 0.4, volume=0.5)))

# Skill checks: warning ding, great chime, fail buzz with a bang.
save("skill_warning", tone(0.12, 1250, 0.04))
save("skill_great", mix(tone(0.3, 1050, 0.1), delay(tone(0.3, 1400, 0.1), 0.07)))
n = length(0.5)
save("skill_fail", mix([0.5 * (1 if math.sin(2 * math.pi * 110 * i / RATE) > 0 else -1) * envelope(i, n, 0.002, 0.12) for i in range(n)],
                       [s * envelope(i, n, 0.001, 0.15) for i, s in enumerate(lowpass(noise(n), 0.5))]))
# Attack blocked: the weapon hits a wall, a dull thud.
n = length(0.25)
save("attack_blocked", mix(thump(0.25, 75, 0.06), [s * envelope(i, n, 0.001, 0.03) * 0.5 for i, s in enumerate(lowpass(noise(n), 0.2))]))
# Generator kicked: a dull metal bang with a rattle.
n = length(0.45)
save("generator_kick", mix(thump(0.4, 80, 0.08), tone(0.45, 210, 0.09, volume=0.7), tone(0.45, 587, 0.05, volume=0.4),
                           [s * envelope(i, n, 0.001, 0.05) * 0.6 for i, s in enumerate(lowpass(noise(n), 0.5))]))

# Spark: a few short electric crackles (a regressing generator).
n = length(0.22)
crackle, level = [], 0.0
for i in range(n):
    if random.random() < 0.004:
        level = random.uniform(0.4, 1.0)
    level *= 0.985
    crackle.append(random.uniform(-1, 1) * level * (1 - i / n))
save("spark", crackle)
# The little sounds of the map (scripts/game/ambience.gd). They have their own dice too.
random.seed(23)


def chirp(seconds, start, end, wobble=0.0, rate=0.0):
    """A whistle gliding from one pitch to another."""
    n, phase, out = length(seconds), 0.0, []
    for i in range(n):
        t = i / n
        phase += 2 * math.pi * (start + (end - start) * t + wobble * math.sin(2 * math.pi * rate * i / RATE)) / RATE
        out.append(math.sin(phase) * math.sin(math.pi * t) ** 0.7)
    return out


save("amb_chirp", mix(chirp(0.07, 3100, 4300), delay(chirp(0.06, 4200, 3300), 0.1), delay(chirp(0.12, 3000, 3900, 250, 38), 0.2)))
flaps = []
for k in range(7):
    n = length(0.045)
    flaps.append(delay([s * math.sin(math.pi * i / n) * (1 - k / 9) for i, s in enumerate(lowpass(noise(n), 0.22))], 0.075 * k))
save("amb_flutter", mix(*flaps))
croaks = []
for k in range(2):
    n = length(0.26)
    croaks.append(delay([math.sin(2 * math.pi * (310 - 60 * i / n) * i / RATE) * max(0.0, math.sin(2 * math.pi * 34 * i / RATE)) ** 2
                         * math.sin(math.pi * i / n) * 0.8 for i in range(n)], 0.36 * k))
save("amb_croak", mix(*croaks))
save("amb_plop", mix(chirp(0.09, 260, 720), delay([0.4 * s for s in chirp(0.05, 500, 1100)], 0.08)))
save("amb_drip", mix([0.7 * s for s in chirp(0.035, 900, 1700)], delay([0.25 * s for s in chirp(0.05, 1500, 1900)], 0.05)))
n = length(0.9)
save("amb_buzz", [(2 * ((i * (190 + 22 * math.sin(2 * math.pi * 1.7 * i / RATE)) / RATE) % 1.0) - 1) * 0.4 * math.sin(math.pi * i / n) for i in range(n)])
save("amb_owl", lowpass(mix(chirp(0.32, 400, 375), delay([0.7 * s for s in chirp(0.12, 385, 380)], 0.55), delay(chirp(0.5, 395, 350, 9, 6), 0.75)), 0.5))
n = length(0.4)
save("amb_rustle", [s * math.sin(math.pi * i / n) * (0.4 + 0.6 * abs(math.sin(i / RATE * 60))) * 0.7 for i, s in enumerate(lowpass(noise(n), 0.6))])
n = length(4.5)
save("amb_wind", [s * math.sin(math.pi * i / n) ** 2 * (0.7 + 0.3 * math.sin(i / RATE * 5)) * 3.0 for i, s in enumerate(lowpass(lowpass(noise(n), 0.05), 0.08))])

# The mice cheer (a generator is done): a rising run of notes, and many small voices.
random.seed(31)
voices = [[0.5 * s for s in delay(tone(0.5, note, 0.14), 0.09 * k)] for k, note in enumerate((784, 988, 1175, 1568))]
for k in range(16):
    low = random.uniform(1500, 2500)
    voice = chirp(random.uniform(0.1, 0.17), low, low * random.uniform(1.25, 1.6), 90, 24)
    voices.append([random.uniform(0.16, 0.3) * s for s in delay(voice, 0.12 + 0.055 * k + random.uniform(0, 0.05))])
save("cheer", mix(*voices))

# Items: taken or put down, the toy mouse (wound up, whirring off; broken), the flashlight.
random.seed(47)


def click(freq, volume=1.0):
    n = length(0.03)
    return mix(tone(0.05, freq, 0.006, volume=0.7 * volume), [s * envelope(i, n, 0.0005, 0.004) * 0.6 * volume for i, s in enumerate(noise(n))])


n = length(0.14)
save("item", mix([s * math.sin(math.pi * i / n) * 0.8 for i, s in enumerate(lowpass(noise(n), 0.4))], delay(tone(0.09, 340, 0.02, volume=0.5), 0.07)))
ratchet = [delay(click(1500 + 90 * k, 0.5), 0.045 * k) for k in range(8)]
n = length(1.1)
whirr = [((i * (150 - 40 * i / n) / RATE) % 1.0 - 0.5) * (0.6 + 0.4 * math.sin(2 * math.pi * 27 * i / RATE)) * 0.7 * (1 - i / n) for i in range(n)]
save("toy", mix(*ratchet, delay(lowpass(whirr, 0.45), 0.36)))
parts = [mix(thump(0.12, 160, 0.02), click(900))]
for k in range(9):
    parts.append(delay(tone(0.25, random.uniform(900, 3200), random.uniform(0.02, 0.07), volume=random.uniform(0.2, 0.5)), 0.03 + 0.05 * k + random.uniform(0, 0.03)))
save("toy_break", mix(*parts))
save("light_on", mix(click(1900), delay(click(2600, 0.9), 0.09)))
save("light_off", mix(click(1500, 0.8)))
save("blind", mix(chirp(0.25, 900, 3400), delay(tone(0.6, 2637, 0.16, volume=0.5), 0.12), delay(tone(0.6, 3951, 0.12, volume=0.35), 0.12)))

# Infection Tag: a mouse gives itself away, and turns into a cat (squeaks sinking into a growl).
save("squeak", mix(chirp(0.13, 2100, 3300, 120, 30), delay(chirp(0.2, 2500, 3700, 160, 26), 0.17)))
n = length(1.5)
growl = [(2 * ((i * (58 + 34 * i / n) / RATE) % 1.0) - 1) * (0.6 + 0.4 * math.sin(2 * math.pi * 23 * i / RATE)) * math.sin(math.pi * i / n) for i in range(n)]
save("transform", mix(chirp(0.5, 3000, 1500, 200, 18), delay(chirp(0.6, 1900, 620, 160, 14), 0.45), delay(lowpass(growl, 0.25), 0.9), delay(chirp(0.7, 420, 760, 40, 7), 1.9)))

# Steps in snow: it is pressed together in many little crunches.
for k in range(5):
    n = length(0.2)
    crunch = [0.0] * n
    for _ in range(26):
        at, loud = int(random.random() ** 1.3 * n * 0.8), random.uniform(0.3, 1.0)
        for i in range(at, min(n, at + 90)):
            crunch[i] += random.uniform(-1, 1) * loud * math.exp(-(i - at) / 28)
    save("footstep_snow_%d" % k, [s * 0.34 * math.sin(math.pi * i / n) for i, s in enumerate(lowpass(crunch, 0.5))])

# What belongs to the places of a map (MapLife): quiet, and like nothing in the match.
n = length(1.4)
fire = [s * 0.5 * math.sin(math.pi * i / n) for i, s in enumerate(lowpass(noise(n), 0.06))]
for _ in range(9):
    at, loud = random.randrange(n - 400), random.uniform(0.2, 0.6)
    for i in range(300):
        fire[at + i] += random.uniform(-1, 1) * loud * math.exp(-i / 40)
save("amb_fire", fire)
n = length(0.7)
save("amb_creak", [0.35 * math.sin(math.pi * i / n) * (1.0 if math.sin(2 * math.pi * (26 + 30 * i / n) * i / RATE) > 0.6 else 0.0) * math.sin(2 * math.pi * (420 + 160 * i / n) * i / RATE) for i in range(n)])
save("amb_flap", [s * envelope(i, length(0.14), 0.004, 0.04) * 1.6 for i, s in enumerate(lowpass(noise(length(0.14)), 0.12))])
save("amb_cluck", mix(chirp(0.07, 620, 480), delay(chirp(0.06, 560, 430), 0.16), delay(chirp(0.14, 640, 880, 60, 24), 0.32)))
n = length(0.35)
save("amb_zap", [0.35 * random.uniform(-1, 1) * (1.0 if math.sin(2 * math.pi * 47 * i / RATE + 3 * math.sin(i / 500)) > 0.4 else 0.1) * envelope(i, n, 0.002, 0.12) for i in range(n)])
n = length(0.9)
save("amb_hiss", [s * 0.35 * math.sin(math.pi * i / n) ** 0.7 for i, s in enumerate(noise(n))])
save("amb_clank", mix(tone(0.5, 640, 0.1, volume=0.4), tone(0.5, 1130, 0.07, volume=0.3), tone(0.5, 1710, 0.05, volume=0.2)))
save("amb_bell", mix(tone(0.8, 1480, 0.2, volume=0.35), tone(0.8, 2210, 0.12, volume=0.2)))
notes = [659, 784, 988, 784, 880, 1047, 988, 784, 659, 587, 659, 784]
save("amb_tune", mix(*[delay(mix(tone(0.5, f, 0.16, volume=0.3), tone(0.4, f * 2, 0.08, volume=0.12)), 0.26 * k) for k, f in enumerate(notes)]))
# Beyond the walls of the basement: a deep breath with voices in it that never quite agree.
n = length(3.2)
save("amb_moan", [math.sin(math.pi * i / n) ** 1.5 * (0.3 * math.sin(2 * math.pi * 62 * i / RATE + 1.5 * math.sin(i / RATE * 3.1))
    + 0.16 * math.sin(2 * math.pi * (131 - 9 * i / n) * i / RATE) + 0.13 * math.sin(2 * math.pi * (139 - 14 * i / n) * i / RATE + 2 * math.sin(i / RATE * 4.7))
    + 1.6 * s) for i, s in enumerate(lowpass(lowpass(noise(n), 0.04), 0.06))])
# A roller door: the relay, a hooter twice, the motor strains and the slats rattle up, a bang at the top.
n = length(3.3)
door = [0.0] * n
for i in range(n):
    t = i / RATE
    if t < 0.5:
        door[i] = 0.22 * math.copysign(1, math.sin(2 * math.pi * 415 * t)) * (1.0 if t % 0.25 < 0.16 else 0.0)
    elif t < 3.15:
        run = min((t - 0.5) / 0.4, 1.0)
        door[i] = 0.2 * run * math.sin(2 * math.pi * (52 + 26 * run) * t + 1.4 * math.sin(2 * math.pi * 104 * t))
rattle = lowpass(noise(n), 0.35)
for i in range(length(0.55), length(3.15)):
    beat = (i / RATE * 15.0) % 1.0
    door[i] += rattle[i] * (0.55 * math.exp(-beat * 6) + 0.1)
save("roller", lowpass(mix(door, delay(thump(0.15, 70, 0.05), 3.12), delay(tone(0.17, 310, 0.05, volume=0.4), 3.12)), 0.6))
print("sounds written to", os.path.abspath(OUT))

# Somebody is hung on the hook: the blow, wet, and a rattling chain.
random.seed(23)


def links(n, seconds, loud):
    parts = []
    for k in range(n):
        at = seconds * (k / n) ** 1.3 + random.uniform(0, 0.02)
        high = random.uniform(1500, 3400)
        parts.append(delay(mix(tone(0.16, high, 0.022, volume=loud * (1 - 0.7 * k / n)), tone(0.12, high * 1.51, 0.014, volume=0.5 * loud * (1 - 0.7 * k / n))), at))
    return mix(*parts)


n = length(0.22)
wet = [s * envelope(i, n, 0.002, 0.05) * (0.6 + 0.4 * math.sin(i / 23.0)) for i, s in enumerate(lowpass(noise(n), 0.22))]
save("hook_slam", mix(thump(0.6, 52, 0.16), delay([1.6 * s for s in wet], 0.05), tone(0.9, 196, 0.2, volume=0.35), tone(0.9, 311, 0.14, volume=0.25), links(17, 0.9, 0.22)))
