#!/usr/bin/env python3
"""Synthesise Bastion's template_ sound effects (procedural, no samples).

Writes 16-bit mono WAV files under assets/audio/. Run from the project root:
    python3 tools/gen_audio.py
Users replace any sound by dropping custom/audio/<dir>/<name>.ogg or .wav.
"""
import os
import wave
import numpy as np

SR = 22050
rng = np.random.default_rng(11)


def N(d):
    return int(round(SR * d))


def t(d):
    return np.arange(N(d)) / SR


def env(n, a=0.005, d=0.3, curve=4.0):
    x = np.arange(n) / SR
    att = np.clip(x / max(a, 1e-4), 0, 1)
    dec = np.exp(-curve * x / max(d, 1e-4))
    return att * dec


def noise(d):
    return rng.uniform(-1, 1, N(d))


def lowpass(x, k):
    # simple one-pole low-pass, k in 0..1 (smaller = darker)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += k * (v - acc)
        y[i] = acc
    return y


def brown(d, k=0.02):
    return lowpass(noise(d), k)


def norm(x, peak=0.9):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def save(rel, x, peak=0.9):
    path = os.path.join("assets/audio", rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    x = norm(x, peak)
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", path, f"{len(x) / SR:.2f}s")


def boom(d, body_hz, k, decay):
    n = N(d)
    x = lowpass(noise(d), k) * env(n, 0.002, decay, 3.0)
    tt = t(d)
    sweep = np.sin(2 * np.pi * body_hz * tt * (1.0 - 0.5 * tt / d)) * env(n, 0.001, decay * 0.6, 3.0)
    return x + sweep * 0.8


# --- weapons -------------------------------------------------------------------
mg = np.zeros(N(0.42))
for i in range(4):
    s = int(i * 0.1 * SR)
    shot = lowpass(noise(0.08), 0.35) * env(N(0.08), 0.001, 0.025, 3.0)
    mg[s:s + len(shot)] += shot
save("sfx/template_mg.wav", mg, 0.6)
save("sfx/template_cannon.wav", boom(0.7, 80, 0.12, 0.18) + lowpass(noise(0.7), 0.5) * env(N(0.7), 0.001, 0.03), 0.8)
save("sfx/template_heavy_cannon.wav", boom(1.0, 55, 0.08, 0.3), 0.9)
save("sfx/template_howitzer.wav", boom(1.4, 40, 0.05, 0.45) + brown(1.4, 0.01) * env(N(1.4), 0.05, 0.8) * 2, 0.9)
fl = np.zeros(N(0.5))
for i in range(2):
    s = int(i * 0.18 * SR)
    shot = boom(0.25, 140, 0.25, 0.06)
    fl[s:s + len(shot)] += shot
save("sfx/template_flak.wav", fl, 0.7)
n = N(0.9)
whoosh = lowpass(noise(0.9), 0.25) * (env(n, 0.02, 0.5, 2.0))
save("sfx/template_missile.wav", whoosh + boom(0.9, 200, 0.3, 0.03) * 0.5, 0.6)
save("sfx/template_rocket.wav", lowpass(noise(0.6), 0.3) * env(N(0.6), 0.01, 0.25, 2.0), 0.6)

# --- explosions -------------------------------------------------------------------
save("sfx/template_explosion_small.wav", boom(1.0, 60, 0.07, 0.25) + lowpass(noise(1.0), 0.4) * env(N(1.0), 0.001, 0.05) * 0.5, 0.85)
big = boom(2.4, 35, 0.03, 0.7) + brown(2.4, 0.008) * env(N(2.4), 0.01, 1.2, 2.0) * 3
crackle = np.zeros_like(big)
for i in range(40):
    s = rng.integers(0, len(big) - 600)
    crackle[s:s + 400] += lowpass(noise(400 / SR), 0.6) * env(400, 0.0005, 0.005) * rng.uniform(0.1, 0.4)
save("sfx/template_explosion_large.wav", big + crackle * env(len(big), 0.01, 1.0, 2.0), 0.95)

# --- interface ---------------------------------------------------------------------


def beep(freqs, d=0.08, gap=0.02, vol=0.5, wave_="square"):
    out = []
    for f in freqs:
        tt = t(d)
        if wave_ == "square":
            s = np.sign(np.sin(2 * np.pi * f * tt)) * 0.5 + np.sin(2 * np.pi * f * tt) * 0.5
        else:
            s = np.sin(2 * np.pi * f * tt)
        s = lowpass(s * env(len(tt), 0.003, d * 0.8, 2.0), 0.4)
        out.append(s)
        out.append(np.zeros(N(gap)))
    return np.concatenate(out) * vol


def radio(x):
    return x + lowpass(rng.uniform(-1, 1, len(x)), 0.8) * 0.04 * env(len(x), 0.001, len(x) / SR, 0.5)
save("ui/template_ack.wav", radio(beep([660, 880], 0.05)), 0.45)
save("ui/template_ack_attack.wav", radio(beep([880, 660, 880], 0.05)), 0.45)
pl = beep([330, 495], 0.07, wave_="sine")
thud = lowpass(rng.uniform(-1, 1, len(pl)), 0.5) * env(len(pl), 0.001, 0.02)
save("ui/template_place.wav", pl + thud, 0.5)
save("ui/template_error.wav", beep([220, 180], 0.11), 0.45)
save("ui/template_click.wav", lowpass(noise(0.03), 0.6) * env(N(0.03), 0.0005, 0.008), 0.35)
alarm = np.concatenate([beep([740, 554], 0.16, 0.01, wave_="square") for _ in range(2)])
save("ui/template_alert.wav", radio(alarm), 0.5)
save("ui/template_research.wav", beep([523, 659, 784, 1047], 0.09, 0.0, wave_="sine"), 0.5)
save("ui/template_discovery.wav", beep([392, 587, 784], 0.14, 0.02, wave_="sine") + 0, 0.5)
save("ui/template_built.wav", beep([440, 554, 659], 0.07, 0.01, wave_="sine"), 0.45)
save("ui/template_victory.wav", beep([392, 523, 659, 784, 1047], 0.22, 0.04, wave_="sine"), 0.6)
save("ui/template_defeat.wav", beep([392, 330, 262, 196], 0.3, 0.05, wave_="sine"), 0.6)

# --- ambience -----------------------------------------------------------------------
d = 8.0
n = N(d)
wind = brown(d, 0.004) * (0.6 + 0.4 * np.sin(2 * np.pi * t(d) / d * 2)) + lowpass(noise(d), 0.03) * 0.3
# seamless loop: crossfade the ends
f = N(0.5)
wind[:f] = wind[:f] * np.linspace(0, 1, f) + wind[-f:] * np.linspace(1, 0, f)
save("ambient/template_wind.wav", wind[:-f], 0.35)
