#!/usr/bin/env python3
"""Synthesise Bastion's template_ sound effects (procedural, no samples).

Writes 16-bit mono WAV files under assets/audio/ (loops/ are seamless loops for
GameAudio's emitters; Operation 002 #007). Run from the project root:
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
    if not rel.startswith(("loops/", "ambient/")):
        f = min(N(0.03), len(x) // 4)
        x[-f:] *= np.linspace(1, 0, f)   # one-shots end cleanly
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


# --- Operation 002 #007 helpers (FFT filters; circular, so loops are seamless) ----


def band(x, lo, hi, soft=0.25):
    """Band-pass by spectral mask with soft (log-frequency) edges; circular."""
    n = len(x)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    lf = np.log2(np.maximum(f, 1.0))
    m = np.ones_like(f)
    if lo > 0:
        m *= np.clip((lf - np.log2(lo)) / soft + 0.5, 0, 1)
    if hi < SR / 2:
        m *= np.clip((np.log2(hi) - lf) / soft + 0.5, 0, 1)
    return np.fft.irfft(X * m, n)


def cnoise(n, lo, hi):
    return band(rng.uniform(-1, 1, n), lo, hi)


def slow(n, hz):
    """Smooth circular random modulation 0..1 (content below `hz`)."""
    x = cnoise(n, 0, hz)
    x -= x.min()
    return x / (x.max() or 1.0)


def place(out, ev, i):
    """Add event `ev` at sample i, wrapping around (circular, for loops)."""
    idx = (i + np.arange(len(ev))) % len(out)
    np.add.at(out, idx, ev)


def tone(f, d, decay=None, phase=0.0):
    tt = t(d)
    x = np.sin(2 * np.pi * f * tt + phase)
    return x * (np.exp(-tt / decay) if decay else 1.0)


def harmonics(f0, L, count=12, tilt=0.8, jitter_hz=1.5, jitter=0.02):
    """Periodic engine waveform with a little speed wobble (integer cycles over L)."""
    n = N(L)
    tt = np.arange(n) / SR
    wob = (slow(n, jitter_hz) - 0.5) * jitter
    ph = 2 * np.pi * f0 * (tt + np.cumsum(wob) / SR)
    # Keep the loop seamless: remove the wobble's net drift.
    ph -= np.linspace(0, ph[-1] + 2 * np.pi * f0 / SR - 2 * np.pi * f0 * L, n)
    x = np.zeros(n)
    for k in range(1, count + 1):
        x += np.sin(k * ph + rng.uniform(0, 2 * np.pi)) / k ** tilt
    return x


def clang(d, base, partials=(1.0, 2.32, 3.9, 5.1, 6.7), decay=0.25):
    x = np.zeros(N(d))
    for i, p in enumerate(partials):
        x += tone(base * p * rng.uniform(0.98, 1.02), d, decay / (1 + i * 0.5)) / (1 + i * 0.6)
    return x


def burst(d, lo, hi, decay):
    n = N(d)
    return band(rng.uniform(-1, 1, n), lo, hi) * np.exp(-np.arange(n) / SR / decay)


def echo(x, delays=((0.31, 0.32), (0.62, 0.14)), lo=60, hi=1100):
    """Desert slap-back off rock and plateau walls."""
    out = np.concatenate([x, np.zeros(N(max(d for d, _ in delays) + 0.2))])
    wet = band(np.concatenate([x, np.zeros(len(out) - len(x))]), lo, hi)
    for d, g in delays:
        i = N(d)
        out[i:] += wet[:len(out) - i] * g
    return out


def shot(d, body_hz, crack=1.0, body=1.0, rumble=1.0, decay=0.3):
    """Gun report: sharp crack, chest thump with falling pitch, rumbling tail."""
    n = N(d)
    tt = t(d)
    x = burst(d, 400, 7000, 0.008) * crack
    sweep = np.sin(2 * np.pi * body_hz * tt * (1.0 - 0.35 * np.minimum(tt / 0.4, 1))) * np.exp(-tt / (decay * 0.5))
    x += sweep * body
    x += band(rng.uniform(-1, 1, n), 25, 300) * np.exp(-tt / decay) * 1.2 * rumble
    return x


# --- weapons -------------------------------------------------------------------
mg = np.zeros(N(0.6))
for i in range(5):
    s0 = int(i * 0.075 * SR + rng.uniform(0, 0.006) * SR)
    sh = burst(0.06, 700, 7000, 0.006) * rng.uniform(0.7, 1.0) + burst(0.06, 90, 500, 0.02) * 0.8
    mg[s0:s0 + len(sh)] += sh
save("sfx/template_mg.wav", echo(mg, ((0.27, 0.18),)), 0.55)
save("sfx/template_cannon.wav", echo(shot(1.0, 75, 0.9, 1.0, 0.8, 0.28)), 0.85)
save("sfx/template_heavy_cannon.wav", echo(shot(1.4, 52, 1.0, 1.3, 1.2, 0.42), ((0.33, 0.36), (0.66, 0.16))), 0.95)
save("sfx/template_howitzer.wav", echo(shot(2.2, 38, 0.8, 1.4, 1.8, 0.8), ((0.38, 0.4), (0.8, 0.2))), 0.95)
fl = np.zeros(N(0.9))
for i in range(2):
    s0 = int(i * 0.16 * SR)
    pop = shot(0.5, 140, 1.2, 0.5, 0.4, 0.08)
    fl[s0:s0 + len(pop)] += pop
    ab = burst(0.3, 800, 6000, 0.05) * 0.5           # air burst a moment later
    j = s0 + N(0.22)
    fl[j:j + len(ab)] += ab
save("sfx/template_flak.wav", fl, 0.7)
d = 1.3
n = N(d)
tt = t(d)
roar = cnoise(n, 200, 4000) * np.minimum(tt / 0.05, 1) * np.exp(-tt / 0.6)
roar *= 0.7 + 0.3 * np.sin(2 * np.pi * 23 * tt)          # motor flutter
save("sfx/template_missile.wav", shot(d, 160, 0.8, 0.3, 0.3, 0.05) * 0.6 + roar, 0.6)
d = 0.8
tt = t(d)
save("sfx/template_rocket.wav", shot(d, 120, 0.6, 0.3, 0.3, 0.05) * 0.5
     + cnoise(N(d), 300, 5000) * np.minimum(tt / 0.02, 1) * np.exp(-tt / 0.3), 0.6)
# Shell striking armour (new in Operation 002).
save("sfx/template_impact_metal.wav", clang(0.7, 410, decay=0.22) * 0.8 + burst(0.7, 1500, 8000, 0.01), 0.7)

# --- explosions -------------------------------------------------------------------


def debris(d, count, start=0.08):
    x = np.zeros(N(d))
    for _ in range(count):
        i = int(rng.uniform(start, d * 0.7) * SR)
        c = burst(0.05, 1200, 7000, 0.006) * rng.uniform(0.1, 0.5)
        x[i:i + len(c)] += c[:len(x) - i]
    return x * np.exp(-t(d) / (d * 0.4))


save("sfx/template_explosion_small.wav", echo(shot(1.4, 58, 1.0, 1.1, 1.4, 0.35) + debris(1.4, 18)), 0.85)
big = shot(3.0, 32, 1.0, 1.5, 2.6, 1.1) + debris(3.0, 45) * 1.4
k = N(0.35)
sec = shot(1.2, 48, 0.6, 0.8, 0.8, 0.3) * 0.5          # secondary (ammunition / fuel)
big[k:k + len(sec)] += sec
save("sfx/template_explosion_large.wav", echo(big, ((0.4, 0.3), (0.85, 0.14))), 0.95)

# --- loops: engines, machinery, construction (Operation 002 #007) ----------------
# Each loop is built circularly (FFT filters, wrapped events, integer cycles), so
# it repeats without a click. Played by GameAudio's loop emitters.


def track_clank(L, rate, lo=1500, hi=6000, ring=2300):
    n = N(L)
    x = np.zeros(n)
    count = int(rate * L)
    for i in range(count):
        at = int((i + rng.uniform(-0.15, 0.15)) / rate * SR) % n
        c = burst(0.04, lo, hi, 0.004) * rng.uniform(0.3, 1.0)
        c[:N(0.03)] += tone(ring * rng.uniform(0.9, 1.1), 0.03, 0.006)[:N(0.03)] * 0.4
        place(x, c, at)
    return x


L = 4.0
n = N(L)
eng = harmonics(27, L, 14, 0.75)
eng *= 0.8 + 0.2 * slow(n, 6)
save("loops/template_engine_tracked.wav", band(eng, 20, 900) + cnoise(n, 20, 160) * 1.5
     + track_clank(L, 9) * 0.5 + cnoise(n, 300, 2000) * 0.12, 0.7)

eng = harmonics(38, L, 12, 0.8)
whine = tone(420, L) * 0.05 * (0.6 + 0.4 * slow(n, 1))
save("loops/template_engine_wheeled.wav", band(eng, 25, 1200) + cnoise(n, 60, 900) * 0.5 + whine, 0.65)

# Mech: two heavy footfalls with hydraulic hiss and servo whine.
L = 1.6
n = N(L)
mech = np.zeros(n)
for s_ in (0.0, 0.8):
    i = N(s_)
    step = tone(46, 0.35, 0.09) * 1.4 + burst(0.35, 30, 220, 0.08) * 1.2 + clang(0.35, 190, decay=0.05) * 0.2
    place(mech, step, i)
    hiss = burst(0.4, 2000, 7000, 0.15) * 0.18
    place(mech, hiss, i + N(0.12))
    sw = np.linspace(680, 960, N(0.5))
    servo = np.sin(2 * np.pi * np.cumsum(sw) / SR) * np.sin(np.linspace(0, np.pi, N(0.5))) * 0.08
    place(mech, servo, i + N(0.2))
save("loops/template_mech_walk.wav", mech + cnoise(n, 40, 300) * 0.15, 0.7)

# Gunship rotor: blade slap at 4.5 Hz over a turbine whine.
L = 2.0
n = N(L)
rot = np.zeros(n)
for i in range(9):
    slap = burst(0.09, 60, 900, 0.025) * 1.3 + tone(70, 0.09, 0.03) * 0.6
    place(rot, slap, int(i / 4.5 * SR))
tt = np.arange(n) / SR
save("loops/template_rotor.wav", rot + np.sin(2 * np.pi * 1240 * tt) * 0.05 + np.sin(2 * np.pi * 2100 * tt) * 0.02
     + cnoise(n, 30, 250) * 0.4, 0.7)

# Fighter jet: turbine roar and whine.
L = 3.0
n = N(L)
tt = np.arange(n) / SR
roar = cnoise(n, 90, 3000) * (0.8 + 0.2 * slow(n, 2)) + cnoise(n, 2000, 6500) * 0.25
save("loops/template_jet.wav", roar + np.sin(2 * np.pi * 3200 * tt) * 0.03, 0.6)

# Survey aircraft: turboprop buzz.
L = 2.0
n = N(L)
tt = np.arange(n) / SR
save("loops/template_turboprop.wav", band(harmonics(72, L, 10, 1.0, 0.5, 0.005), 50, 2500)
     + np.sin(2 * np.pi * 1600 * tt) * 0.04 + cnoise(n, 100, 1500) * 0.3, 0.6)

# Factory: mains hum, a press every 1.5 s, clanks, air hiss and a conveyor.
L = 6.0
n = N(L)
tt = np.arange(n) / SR
fac = (np.sin(2 * np.pi * 50 * tt) + 0.5 * np.sin(2 * np.pi * 100 * tt) + 0.25 * np.sin(2 * np.pi * 150 * tt)) * 0.18
for i in range(4):
    press = tone(55, 0.8, 0.12) * 1.2 + burst(0.8, 30, 250, 0.1) + clang(0.8, 310, decay=0.3) * 0.5
    place(fac, press, N(i * 1.5))
for _ in range(7):
    place(fac, clang(0.5, rng.uniform(500, 900), decay=0.12) * rng.uniform(0.15, 0.35), int(rng.uniform(0, L) * SR))
for _ in range(2):
    place(fac, burst(0.6, 3000, 8000, 0.25) * 0.25, int(rng.uniform(0, L) * SR))
fac += cnoise(n, 300, 3000) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 12 * tt))) * 0.06
save("loops/template_factory.wav", fac, 0.6)

# Refinery: ore crusher, conveyor rattle, hum.
L = 5.0
n = N(L)
tt = np.arange(n) / SR
crush = cnoise(n, 40, 420) * (0.4 + 0.6 * np.abs(np.sin(2 * np.pi * 1.2 * tt))) * 1.4
rattle = track_clank(L, 14, 800, 4000, 1100) * 0.3
for _ in range(10):
    place(crush, burst(0.2, 200, 2500, 0.04) * rng.uniform(0.2, 0.6), int(rng.uniform(0, L) * SR))
save("loops/template_refinery.wav", crush + rattle + np.sin(2 * np.pi * 60 * tt) * 0.12, 0.6)

# Power plant: generator hum with a slow beat, turbine whine, steam hiss.
L = 4.0
n = N(L)
tt = np.arange(n) / SR
hum = sum(np.sin(2 * np.pi * f * tt) * a for f, a in ((50, 0.5), (50.5, 0.3), (100, 0.35), (150, 0.15), (200, 0.08)))
save("loops/template_power_plant.wav", hum * 0.5 + np.sin(2 * np.pi * 900 * tt) * 0.04 + cnoise(n, 1000, 4500) * 0.08
     + cnoise(n, 25, 120) * 0.25, 0.55)

# Harvester: engine under load, bucket scraping and rock clatter.
L = 4.0
n = N(L)
har = band(harmonics(24, L, 12, 0.8), 20, 700) * 0.8 + cnoise(n, 20, 150)
scrape = cnoise(n, 300, 2600) * slow(n, 3) ** 2 * 0.9
for _ in range(14):
    place(har, burst(0.15, 400, 4000, 0.03) * rng.uniform(0.2, 0.7), int(rng.uniform(0, L) * SR))
save("loops/template_harvester.wav", har + scrape, 0.65)

# Construction welding: arc buzz and crackle in bursts, a little grinding.
L = 3.0
n = N(L)
tt = np.arange(n) / SR
arc_on = (slow(n, 1.5) > 0.35).astype(float)
arc_on = band(arc_on - arc_on.mean(), 0, 30) + arc_on.mean()
crackle = np.zeros(n)
for _ in range(900):
    i = int(rng.uniform(0, n))
    c = burst(0.004, 2000, 9000, 0.0008) * rng.exponential(0.4)
    place(crackle, c, i)
buzz = band(np.sign(np.sin(2 * np.pi * 100 * tt)), 90, 2000) * 0.08
save("loops/template_welding.wav", (crackle + buzz + cnoise(n, 3000, 8000) * 0.05) * np.clip(arc_on, 0, 1)
     + cnoise(n, 80, 600) * 0.04, 0.55)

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


def squelch(x):
    """Military radio: band-limited, with key-up and key-down noise."""
    k = burst(0.05, 1500, 4000, 0.012) * 0.5
    y = np.concatenate([k, band(x, 300, 3400), k[::-1] * 0.6])
    return y + rng.uniform(-1, 1, len(y)) * 0.015


save("ui/template_ack.wav", squelch(beep([660, 880], 0.05)), 0.45)
save("ui/template_ack_attack.wav", squelch(beep([880, 660, 880], 0.05)), 0.45)
# Selection (Operation 002 #007): a short, quiet radio chirp.
save("ui/template_select.wav", squelch(beep([1180, 1480], 0.025, 0.01, wave_="sine")), 0.3)
# Unit ready: factory release (air brakes) and a two-tone call.
ready = np.concatenate([burst(0.25, 2500, 7000, 0.07) * 0.4, squelch(beep([587, 880], 0.08, 0.02, wave_="sine"))])
save("ui/template_unit_ready.wav", ready, 0.45)
pl = beep([330, 495], 0.07, wave_="sine")
thud = lowpass(rng.uniform(-1, 1, len(pl)), 0.5) * env(len(pl), 0.001, 0.02)
save("ui/template_place.wav", pl + thud, 0.5)
save("ui/template_error.wav", beep([220, 180], 0.11), 0.45)
save("ui/template_click.wav", lowpass(noise(0.03), 0.6) * env(N(0.03), 0.0005, 0.008), 0.35)
alarm = np.concatenate([beep([740, 554], 0.16, 0.01, wave_="square") for _ in range(2)])
save("ui/template_alert.wav", squelch(alarm), 0.5)
chime = np.zeros(N(1.4))
for i, f in enumerate([523, 659, 784, 1047]):
    bell = tone(f, 0.9, 0.35) + tone(f * 2.76, 0.9, 0.12) * 0.25 + tone(f * 5.4, 0.9, 0.05) * 0.1
    chime[N(i * 0.11):N(i * 0.11) + len(bell)] += bell
save("ui/template_research.wav", chime, 0.5)
save("ui/template_discovery.wav", beep([392, 587, 784], 0.14, 0.02, wave_="sine") + 0, 0.5)
built = clang(0.6, 260, decay=0.18) * 0.6
built[N(0.12):N(0.12) + len(beep([440, 554, 659], 0.07, 0.01, wave_="sine"))] += beep([440, 554, 659], 0.07, 0.01, wave_="sine")
save("ui/template_built.wav", built, 0.45)
save("ui/template_victory.wav", beep([392, 523, 659, 784, 1047], 0.22, 0.04, wave_="sine"), 0.6)
save("ui/template_defeat.wav", beep([392, 330, 262, 196], 0.3, 0.05, wave_="sine"), 0.6)

# --- ambience -----------------------------------------------------------------------
# Desert wind with gusts and blowing sand (circular, 12 s).
L = 12.0
n = N(L)
gust = slow(n, 0.25)
wind = cnoise(n, 30, 420) * (0.45 + 0.55 * gust) + cnoise(n, 900, 4500) * 0.18 * gust ** 2 + cnoise(n, 15, 60) * 0.3
save("ambient/template_wind.wav", wind, 0.35)
