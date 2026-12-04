#!/usr/bin/env python3
"""Synthesises every sound used by The Last Delivery.

All audio is generated from scratch with plain maths (no samples, no
downloads, no third-party code), so the assets are original and their
provenance is fully reproducible:

    python3 tools/audio/generate_audio.py

Output: 16-bit mono WAV files in assets/audio/. Standard library only.
"""

import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
TAU = 2 * math.pi


# ---------------------------------------------------------------- helpers

def silence(seconds):
    return [0.0] * int(seconds * RATE)


def mix(dst, src, at=0.0, gain=1.0):
    """Adds src into dst starting at `at` seconds (extends dst if needed)."""
    start = int(at * RATE)
    end = start + len(src)
    if end > len(dst):
        dst.extend([0.0] * (end - len(dst)))
    for i, s in enumerate(src):
        dst[start + i] += s * gain
    return dst


def env_adsr(n, a=0.005, d=0.05, s=0.6, r=0.1):
    """Attack/decay/sustain/release envelope over n samples."""
    a_n, d_n, r_n = int(a * RATE), int(d * RATE), int(r * RATE)
    out = []
    for i in range(n):
        if i < a_n:
            v = i / max(1, a_n)
        elif i < a_n + d_n:
            v = 1 - (1 - s) * (i - a_n) / max(1, d_n)
        elif i < n - r_n:
            v = s
        else:
            v = s * max(0.0, (n - i) / max(1, r_n))
        out.append(v)
    return out


def exp_decay(n, rate):
    return [math.exp(-rate * i / RATE) for i in range(n)]


def osc(freq, seconds, shape="sine", sweep_to=None, phase=0.0):
    """Oscillator with optional exponential pitch sweep."""
    n = int(seconds * RATE)
    out = []
    ph = phase
    for i in range(n):
        f = freq
        if sweep_to is not None:
            f = freq * (sweep_to / freq) ** (i / max(1, n - 1))
        ph += f / RATE
        x = ph % 1.0
        if shape == "sine":
            v = math.sin(TAU * x)
        elif shape == "square":
            v = 1.0 if x < 0.5 else -1.0
        elif shape == "saw":
            v = 2 * x - 1
        elif shape == "tri":
            v = 4 * abs(x - 0.5) - 1
        else:
            raise ValueError(shape)
        out.append(v)
    return out


def noise(seconds, rng):
    return [rng.uniform(-1, 1) for _ in range(int(seconds * RATE))]


def lowpass(sig, cutoff):
    """One-pole low-pass (cutoff may be a float or per-sample list)."""
    out = []
    y = 0.0
    for i, x in enumerate(sig):
        c = cutoff[i] if isinstance(cutoff, list) else cutoff
        a = 1 - math.exp(-TAU * c / RATE)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(sig, cutoff):
    low = lowpass(sig, cutoff)
    return [x - l for x, l in zip(sig, low)]


def mul(sig, env):
    return [s * e for s, e in zip(sig, env)]


def note(semitones_from_a4):
    return 440.0 * 2 ** (semitones_from_a4 / 12)


def tone(freq, seconds, shape="sine", a=0.004, d=0.08, s=0.5, r=0.08,
         cutoff=None, detune=0.0):
    sig = osc(freq, seconds, shape)
    if detune:
        sig2 = osc(freq * (1 + detune), seconds, shape, phase=0.3)
        sig = [(x + y) * 0.5 for x, y in zip(sig, sig2)]
    if cutoff:
        sig = lowpass(sig, cutoff)
    return mul(sig, env_adsr(len(sig), a, d, s, r))


def normalise(sig, peak=0.89):
    m = max(1e-9, max(abs(s) for s in sig))
    return [s * peak / m for s in sig]


def fade_edges(sig, ms=4):
    n = int(ms / 1000 * RATE)
    for i in range(min(n, len(sig))):
        k = i / n
        sig[i] *= k
        sig[-1 - i] *= k
    return sig


def write(name, sig, peak=0.89, fade=True):
    sig = normalise(sig, peak)
    if fade:
        sig = fade_edges(sig)
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in sig))
    print(f"{name:24s} {len(sig) / RATE:5.2f}s")


# ----------------------------------------------------------------- sounds

def sfx_coin():
    s = silence(0.22)
    mix(s, tone(note(15), 0.07, "square", s=0.4, r=0.03, cutoff=5000), 0.0, 0.5)
    mix(s, tone(note(22), 0.15, "square", s=0.35, r=0.1, cutoff=5000), 0.055, 0.55)
    return s


def sfx_shard():
    s = silence(0.95)
    for i, st in enumerate([10, 17, 22, 29, 34]):
        mix(s, tone(note(st), 0.45, "tri", s=0.3, r=0.35, detune=0.004),
            i * 0.07, 0.45)
    shimmer = mul(osc(note(41), 0.8, "sine"), exp_decay(int(0.8 * RATE), 5))
    mix(s, shimmer, 0.15, 0.15)
    return s


def sfx_pickup():
    s = silence(0.35)
    mix(s, tone(note(3), 0.12, "square", s=0.4, r=0.05, cutoff=3000), 0.0, 0.5)
    mix(s, tone(note(10), 0.22, "square", s=0.4, r=0.15, cutoff=3500), 0.09, 0.5)
    return s


def sfx_deliver():
    s = silence(0.95)
    for st in (3, 7, 10, 15):  # C major-ish stab around C5
        mix(s, tone(note(st), 0.8, "saw", a=0.005, d=0.2, s=0.25, r=0.5,
                    cutoff=2600, detune=0.006), 0.0, 0.22)
    mix(s, tone(note(27), 0.3, "sine", s=0.3, r=0.2), 0.08, 0.3)
    return s


def sfx_crash(rng):
    n = 0.7
    s = silence(n)
    burst = mul(noise(n, rng), exp_decay(int(n * RATE), 9))
    burst = lowpass(burst, [3000 * math.exp(-4 * i / RATE) + 300
                            for i in range(len(burst))])
    mix(s, burst, 0.0, 1.0)
    thud = mul(osc(90, 0.35, "sine", sweep_to=38), exp_decay(int(0.35 * RATE), 11))
    mix(s, thud, 0.0, 0.9)
    clang = mul(osc(1230, 0.5, "square"), exp_decay(int(0.5 * RATE), 14))
    mix(s, lowpass(clang, 4000), 0.01, 0.12)
    return s


def sfx_bump():
    s = mul(osc(140, 0.16, "sine", sweep_to=60), exp_decay(int(0.16 * RATE), 22))
    return s


def sfx_tick():
    return tone(note(12), 0.11, "square", a=0.002, d=0.04, s=0.3, r=0.05,
                cutoff=4000)


def sfx_go():
    s = silence(0.45)
    mix(s, tone(note(24), 0.42, "square", a=0.002, d=0.1, s=0.45, r=0.25,
                cutoff=4500, detune=0.005), 0, 0.7)
    mix(s, tone(note(12), 0.42, "square", a=0.002, d=0.1, s=0.45, r=0.25,
                cutoff=3000), 0, 0.4)
    return s


def sfx_warning():
    return tone(note(19), 0.07, "sine", a=0.001, d=0.03, s=0.3, r=0.03)


def sfx_ui():
    return mul(osc(1800, 0.04, "tri", sweep_to=900), exp_decay(int(0.04 * RATE), 60))


def jingle(steps, shape, length):
    s = silence(length)
    for at, st, dur, g in steps:
        mix(s, tone(note(st), dur, shape, a=0.004, d=0.1, s=0.45, r=dur * 0.6,
                    cutoff=3200, detune=0.006), at, g)
    return s


def sfx_complete():
    steps = [(0.00, 3, 0.18, 0.5), (0.12, 7, 0.18, 0.5), (0.24, 10, 0.18, 0.5),
             (0.36, 15, 0.7, 0.55), (0.36, 10, 0.7, 0.3), (0.36, 7, 0.7, 0.3)]
    return jingle(steps, "saw", 1.3)


def sfx_fail():
    steps = [(0.00, 7, 0.25, 0.5), (0.22, 3, 0.25, 0.5), (0.44, 0, 0.25, 0.5),
             (0.66, -5, 0.8, 0.55), (0.66, -2, 0.8, 0.3)]
    return jingle(steps, "tri", 1.6)


def sfx_thunder(rng):
    n = 3.2
    base = noise(n, rng)
    env = []
    for i in range(int(n * RATE)):
        t = i / RATE
        crack = math.exp(-10 * t)
        rumble = (1 - math.exp(-6 * t)) * math.exp(-1.1 * t)
        roll = 0.75 + 0.25 * math.sin(TAU * 1.7 * t) * math.sin(TAU * 0.6 * t)
        env.append(0.5 * crack + rumble * roll)
    sig = lowpass(mul(base, env), 420)
    sig = lowpass(sig, 260)
    return sig


def ambience_rain(rng, seconds=8.0):
    """Seamless rain loop: filtered noise bed + droplet ticks + low hum."""
    n = int(seconds * RATE)
    bed = highpass(lowpass(noise(seconds, rng), 5200), 400)
    sig = [b * 0.45 for b in bed]
    # Droplets: tiny filtered clicks scattered over the loop (wrapped).
    for _ in range(int(seconds * 55)):
        at = rng.random() * seconds
        f = rng.uniform(1800, 5200)
        d = mul(osc(f, 0.018, "sine"), exp_decay(int(0.018 * RATE), 260))
        start = int(at * RATE)
        for i, v in enumerate(d):
            sig[(start + i) % n] += v * rng.uniform(0.05, 0.22)
    # Distant city hum (integer cycles over the loop => seamless).
    hum_f = round(55 * seconds) / seconds
    for i in range(n):
        t = i / RATE
        sig[i] += 0.05 * math.sin(TAU * hum_f * t) + \
            0.025 * math.sin(TAU * 2 * hum_f * t)
    # Crossfade the tail into the head so the loop point is inaudible.
    xf = int(0.5 * RATE)
    tail = sig[-xf:]
    for i in range(xf):
        k = i / xf
        sig[i] = sig[i] * k + tail[i] * (1 - k)
    return sig[:n - xf]


def music_loop(rng):
    """Moody synthwave loop: 8 bars at 96 BPM in A minor."""
    bpm = 96
    beat = 60 / bpm
    bars = 8
    length = bars * 4 * beat
    s = silence(length)
    # Chord roots per bar (semitones from A4): Am F C G Am F G E
    prog = [(-24, [0, 3, 7]), (-28, [0, 4, 7]), (-33, [0, 4, 7]),
            (-26, [0, 4, 7]), (-24, [0, 3, 7]), (-28, [0, 4, 7]),
            (-26, [0, 4, 7]), (-29, [0, 4, 7])]
    for bar, (root, chord) in enumerate(prog):
        t0 = bar * 4 * beat
        # Pad: detuned saws, slow attack, sustained over the bar.
        for iv in chord:
            pad = tone(note(root + 24 + iv), 4 * beat, "saw", a=0.4, d=0.3,
                       s=0.8, r=0.5, cutoff=900, detune=0.008)
            mix(s, pad, t0, 0.07)
        # Pulsing eighth-note bass.
        for k in range(8):
            b = tone(note(root), beat / 2 * 0.9, "saw", a=0.003, d=0.08, s=0.5,
                     r=0.05, cutoff=520)
            mix(s, b, t0 + k * beat / 2, 0.32)
        # Arpeggio sparkle on the off-beats of bars 5-8.
        if bar >= 4:
            for k in range(8):
                iv = chord[k % 3] + (12 if k >= 4 else 0)
                a = tone(note(root + 36 + iv), beat / 2 * 0.6, "square",
                         a=0.002, d=0.05, s=0.3, r=0.08, cutoff=2400)
                mix(s, a, t0 + k * beat / 2 + beat / 4, 0.06)
    # Soft kick on each beat, closed hat on off-beats.
    for k in range(bars * 4):
        t = k * beat
        kick = mul(osc(120, 0.18, "sine", sweep_to=45),
                   exp_decay(int(0.18 * RATE), 18))
        mix(s, kick, t, 0.38)
        hat = mul(highpass(noise(0.05, rng), 6000), exp_decay(int(0.05 * RATE), 80))
        mix(s, hat, t + beat / 2, 0.12)
    return s[:int(length * RATE)]


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = random.Random(2077)  # deterministic output
    write("sfx_coin.wav", sfx_coin(), 0.6)
    write("sfx_shard.wav", sfx_shard(), 0.7)
    write("sfx_pickup.wav", sfx_pickup(), 0.65)
    write("sfx_deliver.wav", sfx_deliver(), 0.7)
    write("sfx_crash.wav", sfx_crash(rng), 0.85)
    write("sfx_bump.wav", sfx_bump(), 0.7)
    write("sfx_tick.wav", sfx_tick(), 0.55)
    write("sfx_go.wav", sfx_go(), 0.7)
    write("sfx_warning.wav", sfx_warning(), 0.4)
    write("sfx_ui.wav", sfx_ui(), 0.35)
    write("sfx_complete.wav", sfx_complete(), 0.7)
    write("sfx_fail.wav", sfx_fail(), 0.65)
    write("sfx_thunder.wav", sfx_thunder(rng), 0.8)
    # Loops: no edge fades (they would click at the loop point).
    write("amb_rain.wav", ambience_rain(rng), 0.5, fade=False)
    write("music_night_shift.wav", music_loop(rng), 0.6, fade=False)


if __name__ == "__main__":
    main()
