#!/usr/bin/env python3
"""Makes every sound in the demo from scratch, so there is nothing to license.
Run from the game folder: python3 tools/make_sounds.py (needs numpy)."""
import wave
import numpy as np

R = 22050
rng = np.random.default_rng(7)

def t(d): return np.arange(int(R * d)) / R
def noise(d): return rng.uniform(-1, 1, int(R * d))
def low(x, f):
    a = 1 - np.exp(-2 * np.pi * f / R)
    out = np.empty_like(x); y = 0.0
    for i, s in enumerate(x):
        y += a * (s - y); out[i] = y
    return out
def high(x, f): return x - low(x, f)
def env(d, attack, decay): 
    q = t(d); return np.minimum(q / attack, 1) * np.exp(-np.maximum(q - attack, 0) / decay)
def sweep(d, f0, f1):
    f = np.geomspace(f0, f1, int(R * d)); return np.sin(2 * np.pi * np.cumsum(f) / R)
def save(name, x, peak=0.85, fade=True):
    x = x / (np.abs(x).max() + 1e-9) * peak
    if fade:
        n = min(300, len(x) // 4); x[-n:] *= np.linspace(1, 0, n)
    with wave.open(f"sounds/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype("<i2").tobytes())

save("pistol", low(noise(.35), 5000) * env(.35, .001, .05) + .8 * sweep(.35, 220, 45) * env(.35, .001, .06))
save("shotgun", low(noise(.7), 3000) * env(.7, .001, .12) + 1.1 * sweep(.7, 150, 30) * env(.7, .001, .12))
z = sweep(.4, 2600, 180) * env(.4, .002, .12)
save("zapper", z * (1 + .8 * np.sign(np.sin(2 * np.pi * 55 * t(.4)))) + .4 * high(noise(.4), 3000) * env(.4, .001, .07), .6)
save("swing", low(high(noise(.22), 500), 1800) * np.sin(np.pi * t(.22) / .22) ** 2, .5)
save("chop", low(noise(.18), 1400) * env(.18, .001, .03) + sweep(.18, 260, 110) * env(.18, .001, .04))
save("clang", sum(np.sin(2 * np.pi * f * t(.5)) * env(.5, .001, .13 / (i + 1)) for i, f in enumerate([523, 1307, 2210, 3170])) + .3 * noise(.5) * env(.5, .001, .01), .6)
save("thud", low(noise(.2), 500) * env(.2, .002, .04) + sweep(.2, 120, 50) * env(.2, .002, .05), .7)
save("flesh", low(noise(.2), 900) * env(.2, .002, .04) + .5 * sweep(.2, 180, 60) * env(.2, .001, .03), .7)
def voice(d, f0, f1, rough, formants, breath=.3):
    q = t(d)
    f = np.linspace(f0, f1, len(q)) * (1 + .05 * np.sin(2 * np.pi * 5.3 * q) + .04 * low(noise(d), 18) * 6)
    ph = np.cumsum(f) / R
    src = (2 * (ph % 1) - 1) * (1 - rough + rough * (low(noise(d), 40) * 10)) + breath * noise(d)
    out = np.zeros_like(src)
    for c, g in formants:
        out += g * (low(src, c * 1.25) - low(src, c * .75))
    return out * np.sin(np.pi * np.clip(q / d, 0, 1)) ** .6
save("groan1", voice(1.7, 82, 62, .5, [(420, 1), (900, .6), (2300, .2)]), .7)
save("groan2", voice(1.3, 98, 58, .6, [(520, 1), (1100, .5), (2400, .25)]), .7)
save("groan3", voice(2.1, 68, 88, .55, [(360, 1), (780, .7), (2100, .2)], .45), .7)
s = voice(1.9, 520, 760, .35, [(1000, 1), (1700, 1), (3100, .8)], .5) + .4 * voice(1.9, 780, 1010, .4, [(1500, 1), (3000, 1)], .3)
save("scream", s, .7)
save("hurt", voice(.35, 190, 120, .2, [(600, 1), (1200, .6)], .2), .6)
save("step", low(noise(.12), 700) * env(.12, .004, .025), .6)
save("build", np.concatenate([(low(noise(.13), 1500) + sweep(.13, 420, 200)) * env(.13, .001, .025) * k for k in (1, .8, 1)]), .6)
save("break", low(noise(.6), 2000) * env(.6, .001, .12) * (1 + low(noise(.6), 30) * 8) + sweep(.6, 160, 40) * env(.6, .001, .1))
save("door", voice(.5, 210, 300, .7, [(700, 1), (1600, .7)], .3), .35)
save("pickup", np.concatenate([np.sin(2 * np.pi * f * t(.07)) * env(.07, .003, .04) for f in (520, 780)]), .4)
save("craft", np.concatenate([np.sin(2 * np.pi * f * t(.09)) * env(.09, .003, .05) for f in (440, 587, 880)]), .4)
save("click", noise(.03) * env(.03, .0005, .006), .4)
c = lambda: high(noise(.06), 1200) * env(.06, .001, .012)
save("reload", np.concatenate([c(), np.zeros(int(R * .45)), c() * .8, np.zeros(int(R * .35)), c() * 1.2, c()]), .5)
save("eat", np.concatenate([low(noise(.1), 1800) * env(.1, .01, .03) * k for k in (1, .7, 1, .6)]), .4)
save("cloth", high(low(noise(.5), 3500), 900) * np.abs(np.sin(2 * np.pi * 3 * t(.5))), .35)
q = t(4.5)
siren = np.sin(2 * np.pi * np.cumsum(330 + 130 * np.sin(np.pi * q / 4.5) ** .7) / R)
save("siren", low(np.tanh(siren * 2.5), 1500) * np.minimum(q / .6, 1) * np.minimum((4.5 - q) / 1.2, 1), .55)
def loop(x, n):  # crossfade the end into the start so it repeats without a click
    x = x.copy(); k = np.linspace(0, 1, n); x[:n] = x[:n] * k + x[-n:] * (1 - k); return x[:-n]
q = t(9)
wind = low(noise(9), 420) * (.6 + .4 * np.sin(2 * np.pi * q / 4.0) * np.sin(2 * np.pi * q / 8.0))
night = .9 * wind + .035 * np.sin(2 * np.pi * 4200 * q) * (np.sin(2 * np.pi * 17 * q) > .2) * (np.sin(2 * np.pi * .75 * q) > 0)
save("night", loop(night, R), .35, False)
day = .5 * wind
for at in (1.2, 1.5, 4.4, 4.75, 5.1):   # a few bird calls
    b = sweep(.22, rng.uniform(1500, 2100), rng.uniform(900, 1300)) * np.sin(np.pi * t(.22) / .22)
    i = int(at * R); day[i:i + len(b)] += .1 * b
save("day", loop(day, R), .3, False)
q = t(7)
hiss = high(noise(7), 900) * .5 + low(high(noise(7), 300), 2500) * .5
drops = np.zeros(len(q))
for at in rng.integers(0, len(q) - 900, 900):      # single drops close by
    d = np.sin(2 * np.pi * rng.uniform(1200, 3800) * t(.04)) * env(.04, .001, .006) * rng.uniform(.05, .4); drops[at:at + len(d)] += d
save("rain", loop(hiss + drops, R), .5, False)
q = t(5.5)
roll = low(low(noise(5.5), 160), 240) * (np.exp(-q / 1.6) * np.minimum(q / .05, 1)) * (1 + 6 * np.abs(low(noise(5.5), 2.5)))
crack = low(noise(5.5), 1600) * np.exp(-q / .16) * .10
save("thunder", roll / np.abs(roll).max() + crack, .8)
shards = np.zeros(int(R * .9))
for at in rng.exponential(.12, 60):
    if at < .7:
        d = np.sin(2 * np.pi * rng.uniform(2800, 7500) * t(.12)) * env(.12, .0005, .025) * rng.uniform(.1, .6); i = int(at * R); shards[i:i + len(d)] += d
save("glass", shards + high(noise(.9), 2500) * env(.9, .001, .035) * 1.4, .7)

caw = np.zeros(int(R * 1.3))
for at, f in ((0, 620), (.42, 590), (.84, 560)):       # a crow, three times
    d = .32; q = t(d); saw = 2 * ((q * f * (1 + .08 * np.sin(np.pi * q / d))) % 1) - 1
    b = (high(low(saw, 3200), 500) + .5 * low(high(noise(d), 900), 3000)) * np.sin(np.pi * q / d) ** .6 * (1 + .5 * np.sin(2 * np.pi * 47 * q))
    i = int(at * R); caw[i:i + len(b)] += b
save("crow", caw, .6)

# --- version 0.4 ---
q = t(1.2)                                                # engine: a rough four-stroke chug, looped
f = 34
eng = sum(np.sin(2 * np.pi * f * k * q + k) / k ** .8 for k in (1, 2, 3, 4, 6, 8)) * (1 + .5 * np.sin(2 * np.pi * f / 2 * q)) + .5 * low(noise(1.2), 700) * (1 + np.sin(2 * np.pi * f * q))
save("engine", loop(np.tanh(eng * .7), int(R * .2)), .5, False)
st = np.zeros(int(R * 1.9)); q = t(1.0)                    # starter: whirr, whirr, then it catches
st[:len(q)] = np.sin(2 * np.pi * np.cumsum(170 + 45 * np.sin(2 * np.pi * 5.5 * q)) / R) * .5 * np.sign(np.sin(2 * np.pi * 5.5 * q) + 1.4) + .3 * low(noise(1.0), 1800)
q = t(.9); fr = np.geomspace(90, 40, len(q)); st[-len(q):] += np.tanh(3 * np.sin(2 * np.pi * np.cumsum(fr) / R)) * np.exp(-q / .5) + .4 * low(noise(.9), 900) * np.exp(-q / .4)
save("starter", st, .6)
q = t(.75); horn = np.tanh(2 * (np.sin(2 * np.pi * 349 * q) + np.sin(2 * np.pi * 440 * q))) * np.minimum(q / .02, 1) * np.minimum((.75 - q) / .06, 1)
save("horn", low(horn, 2600), .55)
q = t(1.1); crackk = low(noise(1.1), 6500) * env(1.1, .0005, .035) + 1.2 * sweep(1.1, 260, 34) * env(1.1, .001, .10) + .35 * low(noise(1.1), 700) * env(1.1, .02, .30)
save("rifle", crackk, .9)
save("turret", low(noise(.16), 4200) * env(.16, .0008, .025) + .6 * sweep(.16, 320, 80) * env(.16, .001, .03), .7)
save("whoosh", low(high(noise(1.3), 120), 1100) * np.minimum(t(1.3) / .08, 1) * np.exp(-t(1.3) / .45) * (1 + low(noise(1.3), 14) * 6), .8)
sp = low(noise(.55), 1300) * env(.55, .004, .07) + .7 * sweep(.55, 420, 70) * env(.55, .002, .06)
for at in (.09, .16, .21, .30): b = sweep(.08, 700, 220) * env(.08, .002, .02) * .5; i = int(at * R); sp[i:i + len(b)] += b
save("splat", sp, .75)
save("spit", voice(.45, 150, 90, .8, [(500, 1), (1500, .9)], 1.2) + .5 * low(high(noise(.45), 900), 3500) * env(.45, .1, .08), .6)
q = t(7.5); near = np.exp(-((q - 3.4) / 1.7) ** 2); fr = 92 - 14 * np.tanh((q - 3.4) / .9)     # a cargo plane going over
pl = sum(np.sin(2 * np.pi * np.cumsum(fr * k) / R + k) / k for k in (1, 2, 3, 5)) * (1 + .3 * np.sin(2 * np.pi * 9 * q)) + .8 * low(noise(7.5), 500)
save("plane", pl * (near + .03) * np.minimum((7.5 - q) / 1.0, 1), .75)
save("level", np.concatenate([np.sin(2 * np.pi * f * t(.12)) * env(.12, .004, .07) for f in (392, 494, 587, 784)]), .45)
save("bat", low(noise(.16), 1100) * env(.16, .001, .02) + sweep(.16, 520, 240) * env(.16, .001, .03), .75)

# --- version 0.5 ---
q = t(2.4)                                                # something blows up
bm = low(noise(2.4), 2600) * env(2.4, .0008, .06) * 1.1 + 1.5 * sweep(2.4, 120, 24) * env(2.4, .002, .28) + low(low(noise(2.4), 240), 300) * 3.0 * env(2.4, .01, .55)
save("boom", np.tanh(bm * 1.7), .95)
save("beep", (np.sin(2 * np.pi * 1760 * t(.09)) + .3 * np.sin(2 * np.pi * 3520 * t(.09))) * env(.09, .002, .04), .4)
save("crossbow", low(noise(.3), 2200) * env(.3, .0008, .012) + .7 * sweep(.3, 210, 120) * env(.3, .001, .05) * (1 + .6 * np.sin(2 * np.pi * 44 * t(.3))) + .25 * high(noise(.3), 2500) * env(.3, .03, .05), .6)
fr = loop(low(high(noise(5), 180), 900) * .35 + .35 * low(noise(5), 140), R // 2)      # a fire: a low roar, with crackles
for at in rng.integers(0, len(fr) - 1400, 95):
    d = high(noise(.03), 1200) * env(.03, .0004, .004) * rng.uniform(.15, .9); fr[at:at + len(d)] += d
save("fire", fr, .45, False)
save("splash", low(high(noise(.6), 350), 3200) * env(.6, .01, .10) + .5 * sweep(.6, 900, 260) * env(.6, .004, .05), .5)

# --- version 0.8: animals and bikes ---
save("bell", np.concatenate([sum(np.sin(2 * np.pi * f * t(.5)) * env(.5, .001, .16 / (i + 1)) for i, f in enumerate([2140, 3310, 4870])) * k for k in (1, .8)]), .4)
save("growl", voice(1.3, 74, 58, .9, [(260, 1), (620, .9), (1500, .25)], .7) * (1 + .7 * np.sin(2 * np.pi * 27 * t(1.3))), .7)
q = t(1.5); save("boom_bird", (np.sin(2 * np.pi * 62 * q) + .4 * np.sin(2 * np.pi * 124 * q)) * (np.sin(2 * np.pi * 2.6 * q).clip(0) ** .7) * np.sin(np.pi * q / 1.5), .8)
save("snort", np.concatenate([voice(.24, 130, 95, .9, [(420, 1), (1000, .9)], 1.6), np.zeros(int(R * .07)), voice(.42, 150, 80, .9, [(380, 1), (900, 1)], 1.5)]), .7)
q = t(2.2); save("croc", voice(2.2, 46, 38, .95, [(150, 1), (380, .8), (900, .2)], .6) * (1 + .9 * np.sin(2 * np.pi * 19 * q)), .85)
save("snap", low(noise(.22), 2600) * env(.22, .0005, .012) * 1.2 + .8 * sweep(.22, 300, 90) * env(.22, .001, .03), .8)
q = t(1.4); save("hiss", high(noise(1.4), 2400) * np.minimum(q / .08, 1) * np.exp(-((q - .5) / .55) ** 2) * (1 + .25 * np.sin(2 * np.pi * 23 * q)), .5)
mg = np.zeros(int(R * 1.9))                                # a magpie's warble
for at, a, b, d in ((0, 900, 1500, .2), (.18, 1500, 1050, .22), (.40, 1200, 1900, .16), (.55, 1750, 1100, .3), (.9, 1000, 1400, .18), (1.06, 1600, 850, .45)):
    w = sweep(d, a, b) + .45 * sweep(d, a * 1.5, b * 1.5); w *= np.sin(np.pi * t(d) / d) ** .7 * (1 + .4 * np.sin(2 * np.pi * 38 * t(d))); i = int(at * R); mg[i:i + len(w)] += w
save("magpie", mg, .5)
q = t(3.2); hf = 420 + 210 * np.minimum(q / .6, 1) - 130 * np.clip((q - 1.9) / 1.3, 0, 1) + 7 * np.sin(2 * np.pi * 5 * q)
save("howl", low(sum(np.sin(2 * np.pi * np.cumsum(hf * k) / R) / k ** 1.3 for k in (1, 2, 3)), 2200) * np.minimum(q / .3, 1) * np.minimum((3.2 - q) / .9, 1), .6)
