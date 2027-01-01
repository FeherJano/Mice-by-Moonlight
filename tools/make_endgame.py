"""Generates what one hears at the end of a match: endgame.ogg, the toll that tells everyone the
collapse has begun, and music_collapse.ogg, the music of the collapse. Our own, no recording in it.

    python tools/make_endgame.py            (needs numpy and ffmpeg)

The music is as long as the collapse (Rules.COLLAPSE_TIME) and MatchMusic keeps it in step with the
time left, so it can build up to the last second: a clock ticks once a second, then twice, four
and eight times, over a bass that climbs by half steps.
"""
import numpy as np

from make_music import RATE, pitch, save, times

LENGTH = 84  # seconds, Rules.COLLAPSE_TIME
TAIL = 3.0
RNG = np.random.default_rng(31)
# From which second on, ticks a second, the chord held (low to high), notes of the bass (one every half second).
PARTS = [
    (0, 1, "A2 E3 A3", None),
    (12, 1, "A2 E3 C4", "A1 - - - A1 - - -"),
    (24, 2, "A2 F3 C4", "A1 - A1 - C2 - B1 -"),
    (36, 2, "A#2 F3 C#4", "A#1 - A#1 - C#2 - C2 -"),
    (48, 4, "B2 F#3 D4", "B1 B1 D2 B1 C#2 B1 D2 C#2"),
    (60, 4, "C3 G3 D#4", "C2 C2 D#2 C2 D2 C2 F2 D#2"),
    (70, 8, "C#3 G3 E4 A#4", "C#2 C#2 E2 C#2 D#2 C#2 G2 E2"),
    (78, 8, "D3 G#3 F4 B4", "D2 D2 F2 D2 G#2 D2 B2 D2"),
]


def noise(seconds, low, high):
    """Noise between two frequencies."""
    n = int(seconds * RATE)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    wave = np.fft.irfft(np.fft.rfft(RNG.normal(0.0, 1.0, n)) * np.exp(-(f / high) ** 4) * (1.0 - np.exp(-(f / low) ** 4)), n)
    return wave / np.abs(wave).max()


def tick(high):
    """The escapement of a big clock: a dry wooden click with a little metal."""
    t = times(0.16)
    f = 1900.0 if high else 1350.0
    return (noise(0.16, 900, 6000)[:len(t)] * np.exp(-t / 0.006) + 0.6 * np.sin(2 * np.pi * f * t) * np.exp(-t / 0.018)
            + 0.35 * np.sin(2 * np.pi * f * 0.37 * t) * np.exp(-t / 0.03)) * np.minimum(t / 0.0006, 1.0)


def bell(f, seconds, decay):
    """A church bell: its hum, strike and the partials that beat against each other."""
    t = times(seconds)
    parts = ((0.5, 0.7, 1.3), (1.0, 1.0, 0.9), (1.19, 0.75, 0.75), (1.5, 0.4, 0.55), (2.0, 0.8, 0.5), (2.01, 0.5, 0.45), (2.66, 0.35, 0.28), (3.01, 0.3, 0.22), (4.2, 0.2, 0.12))
    sound = sum(level * np.sin(2 * np.pi * f * part * t) * np.exp(-t / (decay * slow)) for part, level, slow in parts)
    return sound * np.minimum(t / 0.002, 1.0) * np.minimum((t[-1] - t) / 0.4, 1.0) / 3.0


def horn(name, seconds, rise):
    """Low brass that swells: the brighter, the louder."""
    f, t = pitch(name), times(seconds)
    swell = np.minimum(t / rise, 1.0) ** 1.6 * np.minimum((t[-1] - t) / (seconds * 0.35), 1.0)
    sound = np.zeros(len(t))
    for detune in (0.994, 1.0, 1.007):
        phase = RNG.uniform(0, 2 * np.pi)
        for k in range(1, 15):
            sound += np.sin(2 * np.pi * f * detune * k * t + phase * k) / k * np.clip(swell * 9.0 - k * 0.45, 0.0, 1.0)
    return sound / 3.0 * swell


def boom(f=46.0, decay=0.45):
    t = times(1.6)
    return np.sin(2 * np.pi * (f * t + 1.6 * (1.0 - np.exp(-t / 0.05)))) * np.exp(-t / decay) * np.minimum(t / 0.002, 1.0) * np.minimum((t[-1] - t) / 0.3, 1.0)


def bass(name):
    """A short, dark bowed stroke."""
    f, t = pitch(name), times(0.46)
    sound = sum(np.sin(2 * np.pi * f * k * t + k) / k ** 1.1 for k in range(1, 12))
    return sound * np.minimum(t / 0.012, 1.0) * np.exp(-t / 0.17) * np.minimum((t[-1] - t) / 0.05, 1.0) * 0.6


def held(name, seconds, tremble):
    """Strings that hold a note, trembling more and more."""
    f, t = pitch(name), times(seconds + 1.2)
    sound = np.zeros(len(t))
    for detune in (0.995, 1.0, 1.0055):
        phase = RNG.uniform(0, 2 * np.pi)
        sound += sum(np.sin(2 * np.pi * f * detune * k * t + phase * k) / k ** 1.5 for k in range(1, 8))
    shake = 1.0 - tremble * (0.5 + 0.5 * np.sin(2 * np.pi * 8.0 * t))
    return sound / 3.0 * shake * np.minimum(t / 1.2, 1.0) * np.minimum((t[-1] - t) / 1.2, 1.0)


class Track:
    def __init__(self, seconds):
        self.sides = np.zeros((2, int(seconds * RATE)))

    def put(self, at, sound, level, pan=0.0):
        """pan: -1 left, 1 right."""
        i = int(at * RATE)
        sound = sound[:self.sides.shape[1] - i]
        self.sides[0, i:i + len(sound)] += sound * level * (1.0 - 0.6 * max(pan, 0.0))
        self.sides[1, i:i + len(sound)] += sound * level * (1.0 + 0.6 * min(pan, 0.0))

    def in_a_hall(self, wet, decay):
        t = times(decay * 4.0)
        for side in range(2):
            room = np.convolve(RNG.normal(0.0, 1.0, len(t)) * np.exp(-t / decay), np.ones(9) / 9.0, "same")
            room[:int(0.02 * RATE)] = 0.0
            room /= np.sqrt((room ** 2).sum())
            size = self.sides.shape[1] + len(room)
            self.sides[side] += wet * np.fft.irfft(np.fft.rfft(self.sides[side], size) * np.fft.rfft(room, size), size)[:self.sides.shape[1]]


def finish(name, track, peak, fade):
    """Squeezes the loudest moments a little, fades the very end, saves."""
    both = track.sides.T
    both = np.tanh(both / np.abs(both).max() * 1.6)
    n = int(fade * RATE)
    both[-n:] *= np.linspace(1.0, 0.0, n)[:, None] ** 2
    save(name, both, peak)


def toll():
    """Two strokes of a great bell over a horn that swells, and a blow that shakes the ground."""
    track = Track(6.5)
    track.put(0.0, boom(40.0, 0.7), 1.1)
    for at, level in ((0.0, 1.0), (1.5, 0.9)):
        track.put(at, bell(pitch("A3"), 4.8, 1.5), level, -0.2)
        track.put(at, bell(pitch("D#3"), 4.8, 1.5), 0.55 * level, 0.3)
    track.put(1.5, boom(40.0, 0.7), 0.9)
    for name, pan in (("A1", 0.0), ("A2", -0.3), ("D#3", 0.3)):
        track.put(0.05, horn(name, 4.6, 1.5), 0.6, pan)
    track.in_a_hall(0.35, 0.8)
    finish("endgame", track, 0.9, 1.2)


def collapse():
    track = Track(LENGTH + TAIL)
    ends = [part[0] for part in PARTS[1:]] + [LENGTH]
    for (start, rate, chord, line), end in zip(PARTS, ends):
        far = start / LENGTH  # how far it has come, 0 to 1
        for k in range((end - start) * rate):
            at = start + k / rate
            on_beat = k % rate == 0
            track.put(at, tick(k % 2 == 0), (0.85 + 0.35 * far) * (1.0 if on_beat else 0.6), -0.35 if k % 2 == 0 else 0.35)
        for j, name in enumerate(chord.split()):
            track.put(start, held(name, end - start, 0.75 * far), (0.1 + 0.16 * far), (-0.5, 0.5, 0.0, 0.2)[j])
        if line:
            notes = line.split()
            for k in range((end - start) * 2):
                if notes[k % len(notes)] != "-":
                    track.put(start + k * 0.5, bass(notes[k % len(notes)]), 0.34 + 0.24 * far)
        # A heart of drums: every four seconds, every two, every one.
        every = 4.0 if start < 24 else 2.0 if start < 48 else 1.0
        for at in np.arange(start, end, every):
            track.put(at, boom(), 0.26 + 0.24 * far)
            if start >= 48:
                track.put(at + 0.75 * every, boom(58.0, 0.2), 0.18 + 0.16 * far)
        if start >= 24:  # each new part is announced
            track.put(start, bell(pitch("A3") * (1.0 + 0.06 * (PARTS.index((start, rate, chord, line)) - 2)), 4.0, 1.0), 0.14 + 0.16 * far)
    # The last seconds: a bell every second, everything rushes upwards, and the blow.
    for k in range(6):
        track.put(LENGTH - 6 + k, bell(pitch("D4"), 2.0, 0.5), 0.28)
    t = times(14.0)
    rush = noise(14.0, 300, 7000)[:len(t)] * (t / t[-1]) ** 3
    climb = np.sin(2 * np.pi * np.cumsum(110.0 * 2.0 ** (2.0 * t / t[-1])) / RATE) * (t / t[-1]) ** 2
    track.put(LENGTH - 14.0, rush, 0.3)
    track.put(LENGTH - 14.0, climb, 0.16)
    track.put(LENGTH, boom(38.0, 0.8), 0.9)
    track.put(LENGTH, bell(pitch("D3"), 3.0, 1.0), 0.6)
    track.in_a_hall(0.22, 0.5)
    finish("music_collapse", track, 0.85, 1.0)


if __name__ == "__main__":
    toll()
    collapse()
