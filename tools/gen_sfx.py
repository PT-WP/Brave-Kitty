#!/usr/bin/env python3
"""Synthesises all BraveKitty sound effects + a small music loop as WAV files.

Run:  python3 tools/gen_sfx.py   -> assets/sfx/*.wav
"""
import math
import os
import random
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sfx")
SR = 22050
rnd = random.Random(42)


def write(name, samples, vol=0.8):
    peak = max(1e-6, max(abs(s) for s in samples))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s / peak * vol)) * 32000)) for s in samples))


def env(i, n, attack=0.01, release=0.3):
    t = i / SR
    a = min(1.0, t / attack) if attack > 0 else 1.0
    r = min(1.0, (n - i) / (release * SR)) if release > 0 else 1.0
    return a * r


def tone(freq_fn, dur, wave_fn=math.sin, attack=0.005, release=0.1):
    n = int(dur * SR)
    out, ph = [], 0.0
    for i in range(n):
        ph += freq_fn(i / n) / SR * math.tau
        out.append(wave_fn(ph) * env(i, n, attack, release))
    return out


def saw(ph):
    return ((ph / math.tau) % 1.0) * 2 - 1


def square(ph):
    return 1.0 if math.sin(ph) >= 0 else -1.0


def lowpass(x, a):
    y, out = 0.0, []
    for s in x:
        y += a * (s - y)
        out.append(y)
    return out


def noise(dur):
    return [rnd.uniform(-1, 1) for _ in range(int(dur * SR))]


def mixl(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]


def concat(*parts):
    out = []
    for p in parts:
        out += p
    return out


def silence(d):
    return [0.0] * int(d * SR)


def main():
    os.makedirs(OUT, exist_ok=True)
    write("pickup", concat(tone(lambda t: 880, 0.06), tone(lambda t: 1320 + 200 * t, 0.12, release=0.1)), 0.6)
    write("fish", concat(tone(lambda t: 600 + 900 * t, 0.08), tone(lambda t: 1000 + 1200 * t, 0.1)), 0.6)
    q = tone(lambda t: 520 - 180 * t, 0.16, saw, 0.005, 0.08)
    q = lowpass([s * (1 + 0.5 * math.sin(i / SR * math.tau * 40)) for i, s in enumerate(q)], 0.25)
    write("quack", concat(q, silence(0.03), q[: int(len(q) * 0.8)]), 0.7)
    m = tone(lambda t: 520 + 380 * math.sin(t * math.pi) - 120 * t + 12 * math.sin(t * 60), 0.55, saw, 0.03, 0.2)
    write("meow", lowpass(m, 0.18), 0.6)
    thump = tone(lambda t: 160 - 90 * t, 0.25, math.sin, 0.002, 0.2)
    nz = lowpass([s * env(i, int(0.15 * SR), 0.001, 0.14) for i, s in enumerate(noise(0.15))], 0.3)
    write("hit", mixl(thump, nz), 0.9)
    h1 = tone(lambda t: 392, 0.18, square, 0.01, 0.05)
    h2 = tone(lambda t: 494, 0.3, square, 0.01, 0.1)
    write("honk", lowpass(concat(mixl(h1, tone(lambda t: 494, 0.18, square, 0.01, 0.05)), silence(0.05), mixl(h2, tone(lambda t: 392, 0.3, square, 0.01, 0.1))), 0.2), 0.45)
    b = mixl(lowpass([s * env(i, int(0.12 * SR), 0.002, 0.1) for i, s in enumerate(noise(0.12))], 0.15),
             tone(lambda t: 320 - 140 * t, 0.12, saw, 0.002, 0.08))
    write("bark", lowpass(concat(b, silence(0.08), b), 0.4), 0.8)
    notes = [523.25, 659.25, 783.99, 1046.5]
    write("quest", concat(*[tone(lambda t, f=f: f, 0.11 if k < 3 else 0.35, math.sin, 0.005, 0.08 if k < 3 else 0.3) for k, f in enumerate(notes)]), 0.6)
    w = noise(0.25)
    w = [s * math.sin(i / len(w) * math.pi) for i, s in enumerate(w)]
    write("pounce", concat(lowpass(w, 0.08), []), 0.5)
    # claw scratch: three fast filtered noise swipes
    sw = []
    for k in range(3):
        n = noise(0.07)
        n = [x * math.sin(i / len(n) * math.pi) ** 2 for i, x in enumerate(n)]
        sw += lowpass(n, 0.5 - k * 0.1) + silence(0.025)
    write("scratch", sw, 0.7)
    # hiss: long breathy noise
    hn = noise(0.55)
    write("hiss", [x * env(i, len(hn), 0.05, 0.3) * 0.7 for i, x in enumerate(lowpass(hn, 0.6))], 0.55)
    # bite: short crunch
    write("bite", mixl(tone(lambda t: 220 - 120 * t, 0.08, square, 0.001, 0.06), lowpass([x * env(i, int(0.08 * SR), 0.001, 0.07) for i, x in enumerate(noise(0.08))], 0.5)), 0.7)
    # dog yelp
    y = tone(lambda t: 1100 - 500 * t, 0.16, saw, 0.005, 0.08)
    write("yelp", lowpass(concat(y, silence(0.05), y[: int(len(y) * 0.7)]), 0.3), 0.6)
    # pedestrian "Aua!" voices (vowel-ish: saw through two formant-like lowpasses + vibrato)
    for name, base in (("ouch_m", 150), ("ouch_f", 260)):
        v = tone(lambda t, b=base: b * (1.25 + 0.5 * math.sin(min(t / 0.35, 1) * math.pi) - 0.4 * t) + 6 * math.sin(t * 38), 0.42, saw, 0.02, 0.15)
        v = mixl(lowpass(v, 0.12), [x * 0.5 for x in lowpass(v, 0.35)])
        write(name, v, 0.75)
    # animal control siren
    sr = tone(lambda t: 700 + 250 * math.sin(t * math.tau * 1.6), 1.25, square, 0.05, 0.2)
    write("siren", lowpass(sr, 0.15), 0.35)
    # car engine loop: low rumble (exactly 1 s so it loops without a click)
    eng = []
    for i in range(SR):
        t = i / SR
        eng.append(0.5 * math.sin(t * math.tau * 55) + 0.3 * math.sin(t * math.tau * 110 + 0.4) + 0.15 * saw(t * math.tau * 165))
    write("engine", lowpass([e + 0.15 * n for e, n in zip(eng, noise(1.0))], 0.08), 0.6)
    write("gameover", concat(*[tone(lambda t, f=f: f, 0.22, math.sin, 0.005, 0.15) for f in (523.25, 466.16, 415.3, 349.23)]), 0.6)

    # tiny cheerful music loop: 8 bars, 110 bpm, C-G-Am-F
    bpm = 110
    beat = 60 / bpm
    chords = [(261.63, 329.63, 392.0), (196.0, 246.94, 293.66), (220.0, 261.63, 329.63), (174.61, 220.0, 261.63)] * 2
    melody = [659.25, 783.99, 659.25, 587.33, 523.25, 587.33, 659.25, 0,
              587.33, 659.25, 587.33, 493.88, 392.0, 493.88, 587.33, 0,
              523.25, 659.25, 783.99, 880.0, 783.99, 659.25, 523.25, 0,
              523.25, 587.33, 659.25, 698.46, 659.25, 587.33, 523.25, 0] * 2
    total = int(len(chords) * 4 * beat * SR)
    out = [0.0] * total
    for c, ch in enumerate(chords):
        start = int(c * 4 * beat * SR)
        n = int(4 * beat * SR)
        for k in range(4):  # bass on every beat
            f = ch[0] / 2
            s0 = start + int(k * beat * SR)
            nn = int(beat * 0.9 * SR)
            for i in range(nn):
                if s0 + i < total:
                    out[s0 + i] += 0.35 * math.sin(i / SR * math.tau * f) * env(i, nn, 0.005, 0.2)
        for f in ch:  # soft pad
            for i in range(n):
                out[start + i] += 0.07 * math.sin(i / SR * math.tau * f) * env(i, n, 0.2, 0.3)
    step = beat / 2
    for k, f in enumerate(melody):
        if not f:
            continue
        s0 = int(k * step * SR)
        nn = int(step * 0.95 * SR)
        for i in range(nn):
            if s0 + i < total:
                t = i / SR
                out[s0 + i] += 0.22 * (math.sin(t * math.tau * f) + 0.3 * math.sin(t * math.tau * f * 2)) * env(i, nn, 0.005, 0.15)
    write("music", out, 0.5)

    # poop (0.75 s, synced to the mess landing at 0.6 s in game3d._on_relieved):
    # a short straining "mmh", a little "prrt" and a soft "plop"
    strain = lowpass([x * (0.6 + 0.4 * math.sin(i / SR * math.tau * 7)) for i, x in
                      enumerate(tone(lambda t: 165 - 25 * t, 0.28, saw, 0.04, 0.12))], 0.12)
    n_prrt = int(0.22 * SR)
    buzz = tone(lambda t: 78 + 18 * math.sin(t * 9), 0.22, square, 0.01, 0.06)
    flutter = [b * (0.55 + 0.45 * math.sin(i / SR * math.tau * 26)) + 0.25 * nz
               for i, (b, nz) in enumerate(zip(buzz, noise(0.22)))]
    prrt = [x * env(i, n_prrt, 0.01, 0.08) for i, x in enumerate(lowpass(flutter, 0.22))]
    plop = mixl(tone(lambda t: 420 * (1 - t) + 110 * t, 0.1, math.sin, 0.002, 0.07),
                [0.3 * x * env(i, int(0.06 * SR), 0.001, 0.05) for i, x in enumerate(lowpass(noise(0.06), 0.35))])
    poop = concat(strain, silence(0.02), prrt, silence(0.6 - 0.28 - 0.02 - 0.22), plop)
    write("poop", poop, 0.7)
    print("sfx written to", OUT)


if __name__ == "__main__":
    main()
