"""Cuts the recorded sounds and the music in assets/sounds/ from their originals.

    python tools/import_sounds.py FOLDER     (needs ffmpeg)
    python tools/import_sounds.py FOLDER gate vault    only these
    python tools/import_sounds.py            only those made of others of ours (DERIVED)

FOLDER holds the originals under the names below (assets/sounds/CREDITS.md says where each
is from; all are CC0). They are not in the repository, only what is made of them.
make_sounds.py makes the other sounds, and none of these.
"""
import array
import math
import os
import subprocess
import sys
import wave

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
# name -> original, from (seconds), length, gain (dB), fade in, fade out (0: none),
# and what else ffmpeg does to it
EFFECTS = {
    "mouse_hurt": ("qubodupSqueakyRatPain.flac", 0.0, 0.3, -8, 0, 0),
    "mouse_down": ("qubodupSqueakyRatDeath.flac", 0.0, 0.45, -3, 0, 0, "atempo=0.5,aecho=0.9:0.8:110|230:0.35|0.2"), # it cries out
    "cat_stunned": ("cat_mewfood.wav", 0.5, 0.63, -3, 0.01, 0.1),
    "cat_purr": ("cat_purractive_loop.wav", 0.0, 2.2, -5, 0.3, 0.8),
    "amb_cricket": ("crickets_1.mp3", 2.0, 1.6, 14, 0.25, 0.5),
}
# Kenney's RPG Audio and Impact Sounds, from where each begins to sound: name -> original (or several:
# [original, delay in ms, and what ffmpeg does to it first] each), length (seconds), how loud (dB, its loudest 50 ms). The loudness is that of the generated sound it took over
# from: how far a step is heard is part of the game.
MATCHED = {"footstep_%s_%d" % (ground, k): ("footstep_%s_00%d.ogg" % (ground, k), 0.22, -26)
           for ground in ["grass", "wood", "concrete"] for k in range(5)}
MATCHED.update({"hit_%d" % k: ("impactPunch_heavy_00%d.ogg" % k, 0.4, -11) for k in range(3)})
MATCHED.update({
    "pallet": ([["impactPlank_medium_000.ogg", 0], ["impactWood_heavy_000.ogg", 0], ["impactPlank_medium_002.ogg", 90]], 0.5, -9),
    "pallet_break": ([["impactWood_heavy_001.ogg", 0], ["impactPlank_medium_001.ogg", 20], ["impactWood_medium_002.ogg", 110],
                      ["impactPlank_medium_003.ogg", 190], ["impactWood_light_001.ogg", 300], ["impactWood_light_003.ogg", 390]], 0.7, -12),
    "attack_blocked": ("impactSoft_heavy_000.ogg", 0.4, -7),
    "generator_kick": ("impactPlate_heavy_000.ogg", 0.5, -10),
    "door_open": ("doorOpen_1.ogg", 0.7, -19),
    "door_close": ("doorClose_4.ogg", 0.45, -17),
    "lid": ("metalLatch.ogg", 0.25, -14),
    "grab_0": ("cloth1.ogg", 0.5, -16),
    "grab_1": ("cloth2.ogg", 0.4, -16),
    "grab_2": ("cloth3.ogg", 0.45, -16),
    "hook": ("metalPot1.ogg", 1.1, -9),
    "vault": ("cloth4.ogg", 0.3, -20),
    "vault_clatter": ([["impactPlank_medium_004.ogg", 0], ["impactWood_light_000.ogg", 70], ["impactWood_medium_000.ogg", 130]], 0.32, -12),
    "vault_land": ([["impactSoft_medium_001.ogg", 0, "acompressor=threshold=-24dB:ratio=8:attack=0.5:release=60"], ["footstep_wood_002.ogg", 0, "acompressor=threshold=-24dB:ratio=8:attack=0.5:release=60"], ["dropLeather.ogg", 60, "volume=-9dB"]], 0.35, -7),
    "vault_dash": ([["cloth1.ogg", 0, "volume=8dB,atempo=1.7"], ["impactWood_light_002.ogg", 50, "volume=-7dB,acompressor=threshold=-24dB:ratio=8:attack=0.5:release=60"]], 0.25, -13),
    # The latch lets go, the bars creak along, and it falls against its post.
    "gate": ([["metalLatch.ogg", 0], ["creak2.ogg", 160, "asetrate=44100*0.62,aresample=44100,volume=7dB"], ["creak1.ogg", 620, "asetrate=44100*0.7,aresample=44100,volume=3dB"],
              ["impactPlate_heavy_001.ogg", 1350], ["impactMetal_heavy_002.ogg", 1350], ["metalPot3.ogg", 1370, "asetrate=44100*0.6,aresample=44100,volume=-8dB"]], 2.1, -10),
})
MATCHED["crows"] = ([["crow_caw.wav", 0], ["crow_caw.wav", 430, "asetrate=96000*0.88,aresample=44100,volume=-4dB"], ["crow_caw.wav", 760, "asetrate=96000*1.08,aresample=44100,volume=-2dB"],
                     ["crow_caw.wav", 1180, "asetrate=96000*0.94,aresample=44100,volume=-6dB"]], 1.75, -10)
# A steady noise that goes round without a seam (its end runs over into its beginning): name -> original,
# from (seconds), length, overlap, gain (dB)
ENDLESS = {
    "generator": ("loop_generator_1.mp3", 0.5, 3.0, 0.3, -1.4),
}
# Made of another one of ours, no original needed: name -> source, what ffmpeg does to it.
# On the hook a mouse cries longer than when it goes down, a little higher at first, wavering.
DERIVED = {
    "mouse_hooked": ("mouse_down", "asetrate=22050*1.06,aresample=22050,atempo=0.62,vibrato=f=6.5:d=0.35,afade=t=out:st=1.35:d=0.45,atrim=0:1.8"),
    # The second stage of the hook begins: higher, shrill, breaking at the end.
    "hook_scream": ("mouse_down", "asetrate=22050*1.22,aresample=22050,atempo=0.5,atempo=0.9,vibrato=f=9:d=0.55,tremolo=f=17:d=0.35,volume=5dB,alimiter=limit=0.95,afade=t=out:st=1.7:d=0.7,atrim=0:2.4"),
}
# Loops, whole: name -> original, channels, gain (dB), quality
LOOPS = {
    "amb_forest": ("Forest_Ambience.mp3", 1, 20, 3),
    "music_calm": ("Insistent.ogg", 2, 0, 4),
    "music_chase": ("Vicegrip%20of%20Pursuit.mp3", 2, -6, 4),
}


def ffmpeg(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True)


def loudest(path):
    """The loudest 50 ms of a sound and its peak, both 0..1."""
    with wave.open(path) as f:
        window = f.getframerate() // 20
        samples = array.array("h", f.readframes(f.getnframes()))
    parts = [samples[i:i + window] for i in range(0, max(len(samples) - window, 1), window // 4)]
    return max(math.sqrt(sum(s * s for s in part) / len(part)) for part in parts) / 32768, max(abs(s) for s in samples) / 32768


def derive():
    for name, (source, filters) in DERIVED.items():
        ffmpeg("-i", os.path.join(OUT, source + ".wav"), "-af", filters, "-map_metadata", "-1",
               "-ac", "1", "-ar", "22050", "-c:a", "pcm_s16le", os.path.join(OUT, name + ".wav"))


def main(folder, only):
    def wanted(table):
        return [(name, how) for name, how in table.items() if not only or name in only]
    for name, (source, length, loud) in wanted(MATCHED):
        path = os.path.join(OUT, name + ".wav")
        cut = "silenceremove=start_periods=1:start_threshold=-32dB:start_silence=0.004,atrim=0:%g,afade=t=in:d=0.003,afade=t=out:st=%g:d=0.06" % (length, length - 0.06)
        def write(gain):
            parts = [[source, 0]] if isinstance(source, str) else source
            files = [argument for part in parts for argument in ["-i", os.path.join(folder, part[0])]]
            mixed = "".join("[%d]%s,volume=-12dB,adelay=%d:all=1[p%d];" % (k, part[2] if len(part) > 2 else "anull", part[1], k) for k, part in enumerate(parts)) \
                + "".join("[p%d]" % k for k in range(len(parts))) + "amix=inputs=%d:normalize=0,volume=12dB," % len(parts)
            ffmpeg(*files, "-filter_complex", "%s%s,volume=%gdB" % (mixed, cut, gain), "-map_metadata", "-1",
                   "-ac", "1", "-ar", "22050", "-c:a", "pcm_s16le", path)
        write(-12)
        now, peak = loudest(path)
        write(-12 + min(loud - 20 * math.log10(now), 20 * math.log10(0.95 / peak)))
    for name, (source, start, length, overlap, gain) in wanted(ENDLESS):
        ffmpeg("-i", os.path.join(folder, source), "-filter_complex",
               "asplit[a][b];[a]atrim=%g:%g,asetpts=N/SR/TB[body];[b]atrim=%g:%g,asetpts=N/SR/TB[head];[body][head]acrossfade=d=%g:c1=qsin:c2=qsin,volume=%gdB"
               % (start + overlap, start + overlap + length, start, start + overlap, overlap, gain),
               "-map_metadata", "-1", "-ac", "1", "-ar", "22050", "-c:a", "pcm_s16le", os.path.join(OUT, name + ".wav"))
    for name, (source, start, length, gain, rise, fall, *more) in wanted(EFFECTS):
        filters = more + ["volume=%ddB" % gain]
        if rise:
            filters.append("afade=t=in:d=%g" % rise)
        if fall:
            filters.append("afade=t=out:st=%g:d=%g" % (length - fall, fall))
        ffmpeg("-ss", str(start), "-t", str(length), "-i", os.path.join(folder, source), "-af", ",".join(filters),
               "-map_metadata", "-1", "-ac", "1", "-ar", "22050", "-c:a", "pcm_s16le", os.path.join(OUT, name + ".wav"))
    for name, (source, channels, gain, quality) in wanted(LOOPS):
        ffmpeg("-i", os.path.join(folder, source), "-vn", "-af", "volume=%ddB" % gain, "-map_metadata", "-1", "-ac", str(channels),
               "-ar", "44100", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(quality), os.path.join(OUT, name + ".ogg"))


if __name__ == "__main__":
    if len(sys.argv) > 1:
        main(sys.argv[1], sys.argv[2:])
    derive()
