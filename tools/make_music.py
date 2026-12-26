"""Generates the music of the menus, assets/sounds/music_menu.ogg: a small waltz for a
music box over plucked strings, sly and a little spooky. Our own piece, no recording in it.
And amb_indoor.ogg, what one hears in the building of an indoor map: air in the pipes, a hum.

    python tools/make_music.py            (needs numpy and ffmpeg)

The notes are written below as [note, beats]; change them and run it again. It loops
without a seam: what still rings at the end is laid over the beginning.
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

RATE = 44100
BEAT = 60.0 / 104.0  # seconds
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sounds")
RNG = np.random.default_rng(11)

NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

# Chords of a bar: bass note, then the three plucked on the second and third beat.
CHORDS = {
    "Am": ("A2", "A3 C4 E4"), "Dm": ("D3", "A3 D4 F4"), "F": ("F2", "A3 C4 F4"), "E7": ("E2", "G#3 D4 E4"),
    "C": ("C3", "G3 C4 E4"), "G/B": ("B2", "G3 B3 D4"), "E/G#": ("G#2", "B3 D4 E4"), "C/E": ("E3", "G3 C4 E4"),
    "Bdim": ("B2", "A3 D4 F4"), "F7": ("F2", "A3 C4 D#4"),
}
A_CHORDS = "Am Am Dm Am F Dm E7 E7"
A_END = "Am Am Dm Am F Dm E7 Am"
B_CHORDS = "C G/B Am E/G# F C/E Dm E7"
C_CHORDS = "Dm Am Bdim E7 Dm Am F7 E7"
A_TUNE = "E5 1 A5 1 C6 1 | B5 1.5 A5 .5 E5 1 | F5 1 A5 1 D6 1 | C6 2 E5 1 | F5 1 A5 1 C6 1 | D6 1.5 C6 .5 A5 1 |"
A_TUNE_1 = A_TUNE + " G#5 1 B5 1 E6 1 | D6 .5 C6 .5 B5 1 G#5 1"
A_TUNE_2 = A_TUNE + " G#5 .5 A5 .5 B5 1 D6 1 | A5 3"
B_TUNE = "G5 1 C6 1 E6 1 | D6 2 B5 1 | C6 1 A5 1 E6 1 | B5 2 G#5 1 | A5 1 C6 1 F6 1 | E6 1.5 D6 .5 C6 1 | D6 1 A5 1 F5 1 | E5 1 G#5 1 B5 1"
C_TUNE = "A4 2 D5 1 | C5 3 | B4 2 D5 1 | B4 3 | F5 2 E5 1 | E5 2 C5 1 | D#5 2 C5 1 | B4 3"
# The parts one after the other: chords, tune, who plays it, whether the strings hold the chords too.
SONG = [
    (A_CHORDS, A_TUNE_1, "box", False), (A_END, A_TUNE_2, "box", True), (B_CHORDS, B_TUNE, "both", True),
    (A_END, A_TUNE_2, "box", True), (C_CHORDS, C_TUNE, "reed", True), (A_CHORDS, A_TUNE_1, "box", False),
    (B_CHORDS, B_TUNE, "both", True), (A_END, A_TUNE_2, "both", True),
]


def pitch(name):
    """Hertz of a note like "G#4"."""
    step = NAMES[name[0]] + (1 if "#" in name else 0) + 12 * (int(name[-1]) + 1)
    return 440.0 * 2.0 ** ((step - 69) / 12.0)


def times(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def box(name, _beats):
    """A tooth of a music box: a bright strike, a long ring."""
    f, t = pitch(name), times(2.6)
    sound = sum(level * np.sin(2 * np.pi * f * part * t) * np.exp(-t / decay)
                for part, level, decay in ((1.0, 1.0, 0.75), (2.0, 0.32, 0.4), (3.01, 0.16, 0.2), (5.43, 0.12, 0.07)))
    return sound * np.minimum(t / 0.002, 1.0) * np.minimum((t[-1] - t) / 0.1, 1.0)


def pluck(name, _beats):
    """A plucked string (Karplus and Strong): noise going round, losing its edge."""
    period = int(round(RATE / pitch(name) - 0.5))  # (the averaging adds half a sample)
    n = int(1.1 * RATE)
    line = RNG.uniform(-1.0, 1.0, period)
    for _ in range(4):
        line = (line + np.roll(line, 1)) / 2.0
    rounds = []
    for _ in range(n // period + 1):
        rounds.append(line)
        line = (line + np.roll(line, 1)) * 0.4975
    t = np.arange(n) / RATE
    sound = np.concatenate(rounds)[:n] * np.exp(-t / 0.35) * np.minimum(t / 0.002, 1.0)
    return sound * np.minimum((t[-1] - t) / 0.05, 1.0) / max(np.abs(sound).max(), 1e-6)


def reed(name, beats):
    """Something like a clarinet far away: odd partials, a slow breath."""
    f, t = pitch(name), times(beats * BEAT + 0.25)
    swing = 2 * np.pi * f * t + 0.05 * np.minimum(t / 0.5, 1.0) * np.sin(2 * np.pi * 4.8 * t) * 5.0
    sound = sum(level * np.sin(part * swing) for part, level in ((1, 1.0), (3, 0.28), (5, 0.1), (7, 0.04)))
    return sound * np.minimum(t / 0.09, 1.0) * np.minimum((t[-1] - t) / 0.22, 1.0)


def strings(name, beats):
    """A soft held note: three voices slightly out of tune."""
    f, t = pitch(name), times(beats * BEAT + 0.7)
    sound = np.zeros(len(t))
    for detune in (0.9965, 1.0, 1.0035):
        phase = RNG.uniform(0, 2 * np.pi)
        sound += sum(np.sin(2 * np.pi * f * detune * k * t + phase * k) / k ** 1.8 for k in range(1, 6))
    return sound / 3.0 * np.minimum(t / 0.6, 1.0) * np.minimum((t[-1] - t) / 0.7, 1.0)


def add(track, at, sound, level):
    i = int(at * RATE)
    track[i:i + len(sound)] += sound * level


def room_tone():
    """Air in the pipes, the hum of the lamps, now and then a knock far away. It loops."""
    n = 24 * RATE
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    f[0] = 1.0
    out = []
    knocks = [(3.1, 210.0), (9.4, 160.0), (9.9, 158.0), (17.2, 240.0)]
    t = np.arange(n) / RATE
    for side in range(2):
        # (Noise made of whole waves: its end fits its beginning.)
        air = np.fft.irfft(np.exp(2j * np.pi * RNG.random(len(f))) * f ** -0.9 * np.exp(-(f / 700.0) ** 2) * (f > 40), n)
        air /= np.abs(air).max()
        air *= 1.0 + 0.35 * np.sin(2 * np.pi * t / 8.0 + side)
        hum = 0.10 * np.sin(2 * np.pi * 50 * t) + 0.05 * np.sin(2 * np.pi * 100 * t) + 0.012 * np.sin(2 * np.pi * 300 * t)
        both = 0.6 * air + hum
        for at, low in knocks:
            d = t - at
            both += np.where(d > 0, 0.10 * np.sin(2 * np.pi * low * d) * np.exp(-np.maximum(d, 0) / 0.16) * np.minimum(np.maximum(d, 0) / 0.004, 1.0), 0.0)
        out.append(both)
    save("amb_indoor", np.stack(out, axis=1), 0.16)


def main():
    room_tone()
    bars = sum(len(part[0].split()) for part in SONG)
    length = int(round(bars * 3 * BEAT * RATE))
    tail = 5 * RATE
    left, right = np.zeros(length + tail), np.zeros(length + tail)
    dry = {"box": [0.30, 0.42], "reed": [0.2, 0.13], "pluck": [0.30, 0.22], "bass": [0.42, 0.42], "strings": [0.05, 0.06]}

    def play(who, at, sound, level=1.0):
        at += RNG.uniform(0.0, 0.012)  # (no hand is that exact)
        level *= RNG.uniform(0.88, 1.0)
        add(left, at, sound, dry[who][0] * level)
        add(right, at, sound, dry[who][1] * level)

    start = 0.0
    for chords, tune, who, held in SONG:
        for k, chord in enumerate(chords.split()):
            bass, notes = CHORDS[chord]
            at = start + k * 3 * BEAT
            play("bass", at, pluck(bass, 1))
            for beat in (1, 2):
                for j, note in enumerate(notes.split()):
                    play("pluck", at + beat * BEAT + j * 0.012, pluck(note, 1), 0.55 if beat == 1 else 0.42)
            if held:
                for note in notes.split():
                    play("strings", at, strings(note, 3))
        at = start
        for bar in tune.split("|"):
            words = bar.split()
            assert abs(sum(float(w) for w in words[1::2]) - 3.0) < 1e-6, bar
            for note, beats in zip(words[::2], words[1::2]):
                beats = float(beats)
                if who in ("box", "both"):
                    play("box", at, box(note, beats), 0.8)
                if who == "reed":
                    play("reed", at, reed(note, beats))
                    play("box", at, box(note[:-1] + str(int(note[-1]) + 1), beats), 0.25)
                elif who == "both":
                    play("reed", at, reed(note[:-1] + str(int(note[-1]) - 1), beats), 0.55)
                at += beats * BEAT
        start += len(chords.split()) * 3 * BEAT

    # A big empty room around it.
    t = times(2.6)
    out = []
    for track in (left, right):
        room = RNG.normal(0.0, 1.0, len(t)) * np.exp(-t / 0.55)
        room = np.convolve(room, np.ones(9) / 9.0, "same")  # (soft walls)
        room[:int(0.018 * RATE)] = 0.0
        room /= np.sqrt((room ** 2).sum())
        size = len(track) + len(room)
        wet = np.fft.irfft(np.fft.rfft(track, size) * np.fft.rfft(room, size), size)[:len(track)]
        whole = track + 0.30 * wet
        loop = whole[:length].copy()
        loop[:tail] += whole[length:]
        out.append(loop)
    both = np.stack(out, axis=1)
    save("music_menu", both, 0.7)


def save(name, both, peak):
    both = both * peak / np.abs(both).max()
    print("%s: %.1f s, loudness %.1f dB" % (name, len(both) / RATE, 20 * np.log10(np.sqrt((both ** 2).mean()))))
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "menu.wav")
        with wave.open(path, "wb") as f:
            f.setnchannels(2)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((both * 32767).astype("<i2").tobytes())
        done = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-map_metadata", "-1", "-fflags", "+bitexact",
                               "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, name + ".ogg")])
    if done.returncode:
        sys.exit(done.returncode)


if __name__ == "__main__":
    main()
