#!/usr/bin/env python3
"""Makes every texture in the demo from scratch, plus the star map.
Run from the game folder: python3 tools/make_textures.py [stars.6.json]
(needs numpy and pillow). The star list is only needed to remake art/stars.png:
it is data/stars.6.json from the npm package d3-celestial (BSD licence, Olaf Frohn),
which holds the real position, brightness and colour of every star you can see by eye."""
import json, sys
import numpy as np
from PIL import Image

rng = np.random.default_rng(11)

# --- tileable noise ------------------------------------------------------

def value(shape, cells, seed):
    """Smooth noise that repeats. shape and cells are per axis, any dimension."""
    r = np.random.default_rng(seed)
    out = r.random(cells)
    for ax, (n, c) in enumerate(zip(shape, cells)):
        x = np.arange(n) * c / n
        i = x.astype(int); f = x - i; f = f * f * f * (f * (f * 6 - 15) + 10)
        a = np.take(out, i % c, ax); b = np.take(out, (i + 1) % c, ax)
        s = [1] * out.ndim; s[ax] = n
        out = a + (b - a) * f.reshape(s)
    return out

def fbm(shape, cells, seed, octaves=5, gain=.5):
    out = 0; amp = 1; tot = 0
    for o in range(octaves):
        c = tuple(min(k * 2 ** o, n) for k, n in zip(cells, shape))
        out = out + amp * value(shape, c, seed + o); tot += amp; amp *= gain
    return out / tot

def worley(shape, cells, seed):
    """1 at a feature point, falling to 0 between them. Repeats."""
    r = np.random.default_rng(seed); d = len(shape)
    pts = r.random((cells,) * d + (d,))
    grid = np.stack(np.meshgrid(*[np.arange(n) * cells / n for n in shape], indexing="ij"), -1)
    base = grid.astype(int); best = np.full(shape, 9.0)
    for off in np.ndindex((3,) * d):
        o = np.array(off) - 1; c = base + o
        p = pts[tuple((c % cells)[..., k] for k in range(d))]
        best = np.minimum(best, (((c + p) - grid) ** 2).sum(-1))
    return 1 - np.clip(np.sqrt(best), 0, 1)

def norm(x): return (x - x.min()) / (x.max() - x.min())
def u8(x): return (np.clip(x, 0, 1) * 255 + .5).astype(np.uint8)
def save(name, *ch):
    Image.fromarray(np.stack([u8(c) for c in ch], -1)).save(f"art/{name}.png", optimize=True); print("made", name)

def normal(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    k = 1 / np.sqrt(dx * dx + dy * dy + 1)
    return -dx * k * .5 + .5, -dy * k * .5 + .5

# --- clouds: 64 slices of 64 x 64, laid out 8 x 8 ------------------------

S = (64, 64, 64)
billow = worley(S, 4, 1) * .55 + worley(S, 8, 2) * .3 + worley(S, 16, 3) * .15
base = norm(fbm(S, (4, 4, 4), 5, 4) * .55 + billow * .6)
detail = norm(worley(S, 8, 7) * .6 + worley(S, 16, 8) * .3 + worley(S, 32, 9) * .1)
def sheet(v): return v.reshape(8, 8, 64, 64).transpose(0, 2, 1, 3).reshape(512, 512)
save("cloud_noise", sheet(base), sheet(detail), sheet(np.zeros(S)))

# --- one general noise sheet ---------------------------------------------

N = (256, 256)
save("noise", norm(fbm(N, (4, 4), 20, 6)), norm(worley(N, 9, 21) * .6 + worley(N, 20, 22) * .4), norm(fbm(N, (24, 24), 23, 4)))
w = fbm(N, (6, 6), 30, 5, .55); save("water_n", *normal(w, 9.0), w)

# --- surfaces: 16 layers of 512 x 512 in a 4 x 4 sheet -------------------
# red, green: normal map. blue: light and dark. alpha: rough and smooth.
# The order matches LAYER in shaders/surface.gdshaderinc.

N = (512, 512)
def layer(h, strength, tone, rough): return [*normal(norm(h), strength * 1.7), np.clip(tone, 0, 1), np.clip(rough, 0, 1)]
mid = np.full(N, .5)
y, x = np.mgrid[0:512, 0:512] / 512
layers = []
# 0 paint: brush marks, hairline cracks, flakes
p = fbm(N, (16, 16), 40, 5); m = norm(fbm(N, (3, 3), 41, 6)); br = fbm(N, (90, 4), 42, 3)
flake = np.clip((norm(fbm(N, (7, 7), 43, 6, .6)) - .70) * 14, 0, 1)
layers.append(layer(p * .7 + br * .5 - flake * .25, 2.2, .5 + (m - .5) * .26 - flake * .22, .5 + (p - .5) * .5 + flake * .3))
# 1 wood, grain running along x
g = fbm(N, (48, 3), 50, 4) * .7 + fbm(N, (160, 5), 51, 2) * .3
rings = .5 + .5 * np.sin((y * 9 + fbm(N, (4, 2), 52, 4) * 5) * 2 * np.pi)
knots = np.clip(worley(N, 3, 53) - .86, 0, 1) * 7
split = np.clip((fbm(N, (40, 2), 54, 4) - .66) * 12, 0, 1)
h = g * .8 + rings * .12 - knots * .3 - split * .5
layers.append(layer(h, 5.0, .5 + (norm(g * .8 + rings * .12 - knots * .3) - .5) * .75 - split * .25, .5 + (norm(g) - .5) * .4))
# 2 bare metal: fine scratches, a few dents
s = fbm(N, (120, 3), 60, 3) * .5 + fbm(N, (3, 120), 61, 3) * .3; d = norm(fbm(N, (4, 4), 62, 4))
layers.append(layer(s * .5 + d * 1.5, 2.2, .5 + (norm(s) - .5) * .35, .5 + (norm(s) - .5) * .6 + (d - .5) * .4))
# 3 rusty and pitted
r3 = norm(fbm(N, (6, 6), 70, 7, .6)); pits = worley(N, 34, 71)
layers.append(layer(r3 * 1.2 - pits * .35, 4.5, r3, .4 + r3 * .5))
# 4 asphalt: chips of stone in tar, cracks
a = worley(N, 60, 80) * .7 + worley(N, 110, 81) * .5; cr = np.abs(fbm(N, (3, 3), 82, 6) - .5); crack = np.clip(1 - cr * 70, 0, 1)
stone = norm(value(N, (110, 110), 83))
layers.append(layer(a - crack * 1.1, 3.0, .5 + (norm(a) - .5) * .45 + (stone - .5) * .2 - crack * .42, .55 - (norm(a) - .5) * .4))
# 5 cloth: weave and creases
wv = np.sin(x * 2 * np.pi * 64) * np.sign(np.sin(y * 2 * np.pi * 32)) * .4 + np.sin(y * 2 * np.pi * 64) * .4
crease = 1 - np.abs(fbm(N, (5, 5), 92, 5) - .5) * 4
layers.append(layer(wv + crease * 3.2, 4.5, .5 + (norm(fbm(N, (8, 8), 91, 6)) - .5) * .4 + (norm(crease) - .6) * .25, mid))
# 6 dirt with small stones
st = np.clip(worley(N, 20, 100) - .55, 0, 1) * 1.6; so = fbm(N, (10, 10), 101, 7, .62)
layers.append(layer(so * 1.3 + st, 5.0, .5 + (norm(so) - .5) * .7 + st * .25, .55 - st * .3))
# 7 bark, running along x
b = fbm(N, (22, 4), 110, 6, .58); b = np.abs(b - .5) * 2
layers.append(layer(b, 6.0, .28 + norm(b) * .6, mid))
# 8 brick, 12 courses of 4
row = np.floor(y * 12); bx = x * 4 + (row % 2) * .5; col = np.floor(bx) % 4
u = np.minimum(bx % 1, 1 - bx % 1) * 3; v = np.minimum(y * 12 % 1, 1 - y * 12 % 1)
rough_edge = (fbm(N, (40, 40), 121, 4) - .5) * .10
brick = np.clip((np.minimum(u, v) + rough_edge - .055) * 14, 0, 1)
shade = np.random.default_rng(122).random((12, 4))[row.astype(int), col.astype(int)]
face = fbm(N, (32, 32), 123, 5)
layers.append(layer(brick * .9 + face * .35, 6.5, np.where(brick > .5, .30 + shade * .34 + (face - .5) * .4, .86), .6 + (face - .5) * .5))
# 9 floor tiles, 8 x 8, chequered
tx, ty = x * 8, y * 8; e = np.minimum(np.minimum(tx % 1, 1 - tx % 1), np.minimum(ty % 1, 1 - ty % 1)); grout = np.clip(e * 32, 0, 1)
chk = (np.floor(tx) + np.floor(ty)) % 2; scuff = norm(fbm(N, (6, 6), 131, 6, .6))
layers.append(layer(grout * .5 + scuff * .1, 3.0, np.where(grout > .6, .32 + chk * .36 - (scuff > .68) * .10, .12), .22 + scuff * .5))
# 10 skin: pores, blotches, veins
po = worley(N, 70, 140); bl = norm(fbm(N, (5, 5), 141, 6, .6)); ve = np.clip(1 - np.abs(fbm(N, (4, 4), 142, 4) - .5) * 34, 0, 1)
layers.append(layer(po * .3 + bl * .9 + ve * .16, 3.4, .5 + (bl - .5) * .6 - ve * .16, .5 + (bl - .5) * .5))
# 11 old wallpaper: stripes and a small motif, peeling patches
stripe = (np.sin(x * 2 * np.pi * 8) > .55) * .10; mo = np.cos(x * 2 * np.pi * 8) * np.cos(y * 2 * np.pi * 8); mo = np.clip((np.abs(mo) - .82) * 12, 0, 1) * (np.cos(x * 2 * np.pi * 8) < 0) * .20
age = norm(fbm(N, (4, 4), 150, 7, .6)); peel = np.clip((age - .74) * 22, 0, 1)
layers.append(layer(mo * .15 - peel * .5 + age * .2, 3.0, np.where(peel > .5, .72, .44 + stripe + mo + (age - .5) * .24), mid))
# 12 concrete: form marks, pits, stains, a crack
ce = norm(fbm(N, (5, 5), 160, 7, .6)); pit = np.clip(worley(N, 26, 161) - .82, 0, 1) * 5; ck = np.clip(1 - np.abs(fbm(N, (2, 2), 162, 7, .58) - .5) * 110, 0, 1)
layers.append(layer(ce * .5 - pit * .4 - ck * .8 + fbm(N, (60, 60), 163, 3) * .3, 3.6, .5 + (ce - .5) * .5 - pit * .15 - ck * .35, .55 + (ce - .5) * .4))
# 13 carpet and rugs
tuft = value(N, (128, 128), 170); wear = norm(fbm(N, (4, 4), 171, 6)); band = (np.abs(((x * 4) % 1) - .5) + np.abs(((y * 4) % 1) - .5)); pat = ((band * 6) % 1 > .5)
layers.append(layer(tuft, 4.0, .40 + pat * .16 + (tuft - .5) * .3 + (wear - .5) * .3, np.full(N, .8)))
# 14 roof iron: long streaks of rust and dirt running along x
sk = fbm(N, (40, 2), 180, 5, .6); spots = np.clip((norm(fbm(N, (9, 9), 181, 6, .62)) - .68) * 9, 0, 1)
layers.append(layer(sk * .4 + spots * .4, 2.4, .5 + (norm(sk) - .5) * .5 - spots * .2, .4 + (norm(sk) - .5) * .4 + spots * .4))
# 15 hair and fur, strands along y
ha = fbm(N, (4, 90), 190, 4, .6)
layers.append(layer(ha, 6.0, .5 + (norm(ha) - .5) * .9, mid))
sheet8 = [np.concatenate([np.concatenate([layers[r * 4 + c][k] for c in range(4)], 1) for r in range(4)], 0) for k in range(4)]
save("surfaces", *sheet8)

# --- the real night sky --------------------------------------------------
# The sky is folded flat into a square (octahedral map). Each cell holds at most
# one star: where it sits in the cell, how bright it is, and its colour.

if len(sys.argv) > 1:
    G = 512; img = np.zeros((G, G, 4), np.uint8); mags = np.full((G, G), 99.0); lost = n = 0
    for f in json.load(open(sys.argv[1]))["features"]:
        ra, dec = np.radians(f["geometry"]["coordinates"]); mag = float(f["properties"]["mag"])
        try: bv = float(f["properties"]["bv"])
        except ValueError: bv = .6
        v = np.array([np.cos(dec) * np.cos(ra), np.cos(dec) * np.sin(ra), np.sin(dec)])
        v /= np.abs(v).sum(); p = v[:2].copy()
        if v[2] < 0: p = (1 - np.abs(v[1::-1])) * np.where(v[:2] >= 0, 1, -1)
        q = np.clip((p * .5 + .5) * G, 0, G - 1e-6); c = q.astype(int); n += 1
        if mag >= mags[c[1], c[0]]: lost += 1; continue
        if mags[c[1], c[0]] < 99: lost += 1
        mags[c[1], c[0]] = mag
        img[c[1], c[0]] = [round((q[0] - c[0]) * 255), round((q[1] - c[1]) * 255), round(np.clip((6.6 - mag) / 8.2, .02, 1) * 255), round(np.clip((bv + .4) / 2.4, 0, 1) * 255)]
    Image.fromarray(img).save("art/stars.png", optimize=True); print(f"stars: {n}, dropped for sharing a cell: {lost}")
