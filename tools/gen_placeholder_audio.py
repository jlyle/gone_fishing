#!/usr/bin/env python3
"""Generate placeholder sound effects into assets/audio/.

Standard library only. Re-run any time:  python3 tools/gen_placeholder_audio.py
To use a real sound, drop a file with the same name (e.g. plop.ogg or plop.wav)
into assets/audio/. An .ogg is picked before a .wav of the same name.
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rnd = random.Random(7)


def n(sec):
    return int(sec * SR)


def noise(count):
    return [rnd.uniform(-1.0, 1.0) for _ in range(count)]


def lowpass(x, alpha):
    """One-pole low-pass. alpha 0..1, lower = darker. alpha may be a function of i."""
    y, prev = [], 0.0
    for i, s in enumerate(x):
        a = alpha(i) if callable(alpha) else alpha
        prev += a * (s - prev)
        y.append(prev)
    return y


def highpass(x, alpha):
    lp = lowpass(x, alpha)
    return [a - b for a, b in zip(x, lp)]


def decay(count, rate):
    return [math.exp(-rate * i / SR) for i in range(count)]


def sweep(count, f0, f1, curve=1.0):
    out, phase = [], 0.0
    for i in range(count):
        t = (i / max(1, count - 1)) ** curve
        phase += 2 * math.pi * (f0 + (f1 - f0) * t) / SR
        out.append(math.sin(phase))
    return out


def mul(a, b):
    return [x * y for x, y in zip(a, b)]


def mix(*tracks):
    length = max(len(t) for t in tracks)
    out = [0.0] * length
    for t in tracks:
        for i, s in enumerate(t):
            out[i] += s
    return out


def pad(x, offset_sec, total):
    o = n(offset_sec)
    out = [0.0] * total
    for i, s in enumerate(x):
        if 0 <= o + i < total:
            out[o + i] = s
    return out


def fade(x, sec):
    k = n(sec)
    x = list(x)
    for i in range(min(k, len(x))):
        g = i / k
        x[i] *= g
        x[-1 - i] *= g
    return x


def write(name, x, peak=0.8):
    os.makedirs(OUT, exist_ok=True)
    top = max(1e-9, max(abs(s) for s in x))
    g = peak / top
    frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * g)) * 32767)) for s in x)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(frames)
    print(f"{name}.wav  {len(x) / SR:.2f}s")


# --- Effects -------------------------------------------------------------

def cast():
    c = n(0.35)
    env = [math.sin(math.pi * i / c) ** 2 for i in range(c)]
    return mul(lowpass(noise(c), lambda i: 0.05 + 0.35 * i / c), env)


def plop():
    c = n(0.22)
    tone = mul(sweep(c, 900, 220, 0.5), decay(c, 22))
    hiss = mul(lowpass(noise(c), 0.3), decay(c, 60))
    return mix(tone, [s * 0.3 for s in hiss])


def nibble():
    c = n(0.03)
    tick = mul(sweep(c, 1400, 900), decay(c, 150))
    total = n(0.12)
    return mix(pad(tick, 0.0, total), pad([s * 0.7 for s in tick], 0.07, total))


def bite():
    c = n(0.35)
    tone = mul(sweep(c, 420, 110, 0.6), decay(c, 10))
    splash = mul(lowpass(noise(c), 0.25), decay(c, 18))
    return mix(tone, [s * 0.6 for s in splash])


def hookset():
    c = n(0.18)
    env = [min(1.0, i / n(0.02)) for i in range(c)]
    swish = mul(mul(highpass(noise(c), 0.1), env), decay(c, 18))
    click = pad(mul(noise(n(0.01)), decay(n(0.01), 400)), 0.0, c)
    return mix(swish, click)


def reel_click():
    c = n(0.025)
    return mul(highpass(noise(c), 0.2), decay(c, 300))


def drag():
    c = n(0.4)
    buzz = [((i * 95 / SR) % 1.0) * 2 - 1 for i in range(c)]  # sawtooth
    am = [0.6 + 0.4 * math.sin(2 * math.pi * 30 * i / SR) for i in range(c)]
    env = [math.sin(math.pi * i / c) for i in range(c)]
    return mul(mul(mix(buzz, [s * 0.4 for s in noise(c)]), am), env)


def snap():
    c = n(0.25)
    crack = mul(highpass(noise(c), 0.05), decay(c, 70))
    ping = mul(sweep(c, 2400, 1800), decay(c, 25))
    return mix(crack, [s * 0.4 for s in ping])


def splash():
    total = n(0.9)
    out = [0.0] * total
    for off, amp in [(0.0, 1.0), (0.12, 0.6), (0.28, 0.35)]:
        c = n(0.6)
        burst = mul(lowpass(noise(c), 0.35), decay(c, 8))
        out = mix(out, pad([s * amp for s in burst], off, total))
    return out[:total]


def coin():
    c = n(0.14)
    a = mul(sweep(c, 988, 988), decay(c, 18))
    b = mul(sweep(n(0.3), 1319, 1319), decay(n(0.3), 10))
    total = n(0.4)
    return mix(pad(a, 0.0, total), pad(b, 0.09, total))


# --- Ambient loops -------------------------------------------------------

def ambient_day():
    total = n(8.0)
    water = lowpass(noise(total), 0.02)
    water = mul(water, [0.6 + 0.4 * math.sin(2 * math.pi * 0.35 * i / SR) for i in range(total)])
    out = [s * 3.0 for s in water]
    for _ in range(5):  # bird chirps
        start = rnd.uniform(0.3, 7.0)
        f = rnd.uniform(2400, 3400)
        for k in range(rnd.randint(2, 4)):
            c = n(0.07)
            chirp = mul(sweep(c, f, f * 1.35), [math.sin(math.pi * i / c) for i in range(c)])
            out = mix(out, pad([s * 0.25 for s in chirp], start + k * 0.11, total))
    return fade(out[:total], 0.08)


def ambient_night():
    total = n(8.0)
    out = [s * 1.5 for s in lowpass(noise(total), 0.015)]
    # Crickets: groups of three quick pulses
    t = 0.0
    while t < 7.6:
        for k in range(3):
            c = n(0.025)
            pulse = mul(sweep(c, 4300, 4300), [math.sin(math.pi * i / c) for i in range(c)])
            out = mix(out, pad([s * 0.12 for s in pulse], t + k * 0.05, total))
        t += rnd.uniform(0.45, 0.75)
    # Frogs: a few low croaks
    for _ in range(4):
        start = rnd.uniform(0.3, 7.2)
        c = n(0.3)
        croak = [math.copysign(1.0, math.sin(2 * math.pi * 115 * i / SR)) for i in range(c)]
        am = [max(0.0, math.sin(2 * math.pi * 22 * i / SR)) for i in range(c)]
        env = [math.sin(math.pi * i / c) for i in range(c)]
        croak = lowpass(mul(mul(croak, am), env), 0.15)
        out = mix(out, pad([s * 0.5 for s in croak], start, total))
    return fade(out[:total], 0.08)


if __name__ == "__main__":
    write("cast", cast(), 0.6)
    write("plop", plop())
    write("nibble", nibble(), 0.5)
    write("bite", bite())
    write("hookset", hookset(), 0.6)
    write("reel_click", reel_click(), 0.5)
    write("drag", drag(), 0.5)
    write("snap", snap())
    write("splash", splash())
    write("coin", coin(), 0.6)
    write("ambient_day", ambient_day(), 0.5)
    write("ambient_night", ambient_night(), 0.5)
