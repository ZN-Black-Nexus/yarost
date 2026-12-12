#!/usr/bin/env python3
"""Generates Yarost's placeholder sound effects (original, procedural; no third-party audio).
Usage: python3 tools/gen_sfx.py   -> writes assets/sfx/*.wav (22.05 kHz, 16-bit, mono)
Tweak the recipes below and re-run to retune the sounds."""
import math, random, struct, wave, os

SR = 22050
rnd = random.Random(1234)

def t_axis(seconds): return [i / SR for i in range(int(seconds * SR))]

def noise(n): return [rnd.uniform(-1, 1) for _ in range(n)]

def lowpass(x, a):  # one-pole; a in (0,1]: larger = brighter
    y, out = 0.0, []
    for s in x:
        y += a * (s - y)
        out.append(y)
    return out

def highpass(x, a): return [s - l for s, l in zip(x, lowpass(x, a))]

def sine_sweep(ts, f0, f1, decay):
    ph, out = 0.0, []
    T = ts[-1] if ts else 1
    for t in ts:
        f = f0 + (f1 - f0) * min(1.0, t / T)
        ph += 2 * math.pi * f / SR
        out.append(math.sin(ph) * math.exp(-t * decay))
    return out

def mix(*layers):
    n = max(len(l) for l in layers)
    return [sum(l[i] if i < len(l) else 0.0 for l in layers) for i in range(n)]

def gain(x, g): return [s * g for s in x]
def env(x, f): return [s * f(i / SR) for i, s in enumerate(x)]

def save(name, x, peak=0.85):
    m = max(abs(s) for s in x) or 1.0
    x = [max(-1.0, min(1.0, s / m * peak)) for s in x]
    path = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx", name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(s * 32767)) for s in x))
    print(f"{name}.wav  {len(x)/SR:.2f}s  peak {max(abs(s) for s in x):.2f}")

# gunshot: sharp crack + body noise + low thump
ts = t_axis(0.24)
crack = env(highpass(noise(len(ts)), 0.4), lambda t: math.exp(-t * 90))
body = env(lowpass(noise(len(ts)), 0.3), lambda t: math.exp(-t * 22))
thump = [s * 0.9 for s in sine_sweep(ts, 120, 45, 24)]
save("gun", mix(gain(crack, 0.7), body, thump))

# melee whoosh: noise whose brightness rises and falls, bell envelope
ts = t_axis(0.3); n = len(ts)
raw = noise(n); out = []; y = 0.0
for i, s in enumerate(raw):
    a = 0.04 + 0.32 * math.sin(math.pi * i / n)
    y += a * (s - y)
    out.append(y * math.sin(math.pi * i / n) ** 2)
save("swing", out)

# flesh hit: pitch-dropping thud + short crunch
ts = t_axis(0.16)
save("hit", mix(sine_sweep(ts, 190, 55, 28), gain(env(lowpass(noise(len(ts)), 0.5), lambda t: math.exp(-t * 55)), 0.8)))

# kill: heavy low thump, wet crunch, second burst
ts = t_axis(0.45)
crunch = env(lowpass(noise(len(ts)), 0.25), lambda t: math.exp(-t * 13))
burst2 = env(lowpass(noise(len(ts)), 0.45), lambda t: math.exp(-(t - 0.07) * 40) if t >= 0.07 else 0.0)
save("kill", mix(sine_sweep(ts, 110, 32, 9), gain(crunch, 0.8), gain(burst2, 0.6)))

# glory kill: huge boom, rumble, metallic ring, initial crack
ts = t_axis(0.9)
boom = sine_sweep(ts, 70, 22, 3.8)
rumble = env(lowpass(noise(len(ts)), 0.12), lambda t: math.exp(-t * 4.5))
ring = mix(*[gain(env([math.sin(2 * math.pi * f * t) for t in ts], lambda t: math.exp(-t * 9)), g)
             for f, g in ((520, 0.18), (780, 0.14), (1190, 0.10))])
crack = env(highpass(noise(len(ts)), 0.4), lambda t: math.exp(-t * 70))
save("glory", mix(gain(boom, 1.0), gain(rumble, 0.9), ring, gain(crack, 0.5)))

# dash: airy upward whoosh
ts = t_axis(0.24); n = len(ts)
raw = noise(n); out = []; y = 0.0
for i, s in enumerate(raw):
    a = 0.1 + 0.5 * (i / n)
    y += a * (s - y)
    out.append((s - y) * math.sin(math.pi * i / n) ** 1.5)
save("dash", out)

# player hurt: dissonant low buzz + thump, slightly distorted
ts = t_axis(0.32)
buzz = [math.sin(2 * math.pi * 110 * t) + math.sin(2 * math.pi * 117 * t) for t in ts]
sig = [math.tanh(2.2 * s * math.exp(-t * 7)) for s, t in zip(buzz, ts)]
save("hurt", mix(sig, gain(sine_sweep(ts, 90, 40, 18), 0.9)))

# stagger cue: short bright ping (the "glory-ready" signal)
ts = t_axis(0.28)
ping = [(math.sin(2 * math.pi * 1040 * t) + 0.5 * math.sin(2 * math.pi * 1560 * t)) * math.exp(-t * 13) for t in ts]
save("stagger", ping, peak=0.6)
