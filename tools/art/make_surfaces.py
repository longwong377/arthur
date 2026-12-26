"""Makes the tiling surface maps for every material in data/materials.json, from nothing but noise.
Each layer: R,G = normal, B = roughness, A = tone (multiplies colour; 0.5 is neutral).
Writes game/assets/surfaces/surfaces.png (layers stacked downwards) and surfaces_low.png for the browser.
Usage: python make_surfaces.py [size]"""
import json, os, sys, numpy as np
from PIL import Image
R = os.path.dirname(os.path.abspath(__file__)); G = os.path.join(R, "../../game"); N = int(sys.argv[1]) if len(sys.argv) > 1 else 512
fx = np.fft.fftfreq(N) * N; FX, FY = np.meshgrid(fx, fx); FR = np.hypot(FX, FY) + 1e-6
X, Y = np.meshgrid(np.arange(N) / N, np.arange(N) / N)
def unit(a): a = a - a.mean(); return a / (a.std() + 1e-9)
def fft(seed, shape): r = np.random.default_rng(seed); return unit(np.real(np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * shape)))
def fbm(seed, lo=2, hi=200, slope=1.2): return fft(seed, (FR > lo) * np.exp(-(FR / hi) ** 2) / FR ** slope)                       # cloudy
def grain(seed, along=2, across=90, slope=.4): return fft(seed, np.exp(-(FY / along) ** 2) * np.exp(-(FX / across) ** 2) * (np.abs(FX) > 1) / (np.abs(FX) + 1) ** slope)  # streaks down Y
def cells(seed, n, jitter=1.): # distance to nearest and second nearest point
    r = np.random.default_rng(seed); p = r.random((n, n, 2)) * jitter + (1 - jitter) / 2; gx, gy = X * n, Y * n; ix, iy = gx.astype(int), gy.astype(int); d1 = np.full((N, N), 9.); d2 = d1.copy(); idn = np.zeros((N, N)); tag = r.random((n, n))
    for j in (-1, 0, 1):
        for i in (-1, 0, 1):
            a, b = (ix + i) % n, (iy + j) % n; d = np.hypot(ix + i + p[b, a, 0] - gx, iy + j + p[b, a, 1] - gy); m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); idn = np.where(m, tag[b, a], idn); d1 = np.minimum(d1, d)
    return d1, d2, idn
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def scratches(seed, n, L=.35, w=.7, ang=None):
    r = np.random.default_rng(seed); h = np.zeros((N, N))
    for _ in range(n):
        a = r.uniform(0, np.pi) if ang is None else ang + r.normal(0, .12); l = int(N * L * r.uniform(.2, 1)); x, y = r.random(2) * N; t = np.arange(l); b = r.normal(0, .0008); xs = (x + np.cos(a + b * t) * t).astype(int) % N; ys = (y + np.sin(a + b * t) * t).astype(int) % N; h[ys, xs] -= r.uniform(.3, 1) * w
    return h
def pits(seed, n, r0=.25): d, _, k = cells(seed, n); return -sm(r0, 0, d) * (k > .45) * k
def stone(s): b = fbm(s, 2, 60, 1.3); return b * .5 + fbm(s + 1, 8, 240, .75) * .35 + pits(s + 2, 26, .45) * 1.6 + pits(s + 3, 60, .5) * .9 - sm(.05, 0, cells(s + 4, 4)[1] - cells(s + 4, 4)[0]) * .5 * (fbm(s + 5, 1, 6) > .3)
def weave(n, fuzz=.35): u, v = X * n, Y * n; over = ((np.floor(u) + np.floor(v)) % 2) < 1; a = np.sqrt(np.clip(1 - ((u % 1) * 2 - 1) ** 2, 0, 1)) * (.55 + .45 * np.cos(((v % 1) - .5) * np.pi)); b = np.sqrt(np.clip(1 - ((v % 1) * 2 - 1) ** 2, 0, 1)) * (.55 + .45 * np.cos(((u % 1) - .5) * np.pi)); return np.where(over, a + .2, b) + fbm(3, 20, 250, .3) * .10 * fuzz * 3
def rings(n): # four-in-one mail, near enough at arm's length
    h = np.zeros((N, N))
    for ox, oy, z in ((0, 0, 0), (.5, .5, .25)):
        u = (X * n + ox) % 1 - .5; v = (Y * n * 1. + oy) % 1 - .5; d = np.abs(np.hypot(u, v * 1.05) - .37); t = np.sqrt(np.clip(1 - (d / .12) ** 2, 0, 1)) * (.8 + z + .5 * v * (1 if z else -1)); h = np.maximum(h, np.where(d < .12, t, 0))
    return h
def strands(s, n=5): return grain(s, 1.2, 160, .15) + .7 * grain(s + 1, 3, 60, .3)
def dents(s): d, _, _ = cells(s, 9); return -np.exp(-(d / .55) ** 2) * .9
#        name: (height, bump, roughness, rough spread, tone spread, extra tone)
M = {
 "skin":   lambda: (-sm(.35, 0, cells(1, 74)[0]) * .7 + fbm(2, 6, 120, .9) * .22 + (-sm(.06, 0, cells(5, 30)[1] - cells(5, 30)[0])) * .35, .55, .48, .07, .05, fbm(6, 2, 24) * .05),
 "fat":    lambda: (fbm(11, 3, 40), .7, .30, .06, .08, 0), "muscle": lambda: (strands(12) * .8 + fbm(13, 3, 30) * .4, .9, .27, .06, .14, 0), "vessel": lambda: (fbm(14, 3, 30), .4, .22, .04, .06, 0), "organ": lambda: (fbm(15, 2, 26) + .3 * fbm(16, 10, 80), .7, .2, .05, .10, 0), "heart": lambda: (fbm(15, 2, 26), .7, .2, .05, .10, 0), "brain": lambda: (np.sin(fbm(17, 2, 12) * 5), .9, .25, .05, .12, 0),
 "bone":   lambda: (pits(18, 50) * .8 + grain(19, 4, 40) * .3, .6, .50, .06, .07, 0),
 "hair":   lambda: (strands(20), 1.25, .46, .10, .16, 0), "fur": lambda: (strands(22) + fbm(23, 3, 14) * .8, 1.5, .85, .06, .18, 0),
 "cloth":  lambda: (weave(44), .95, .88, .06, .10, fbm(24, 2, 40) * .06), "leather": lambda: (-sm(.16, 0, cells(25, 30)[1] - cells(25, 30)[0]) * 1.1 + fbm(26, 3, 120, 1) * .4 + scratches(27, 40) * .5, .8, .56, .10, .10, fbm(28, 2, 14) * .07),
 "mail":   lambda: (rings(12) * 2.4, 1.6, .34, .10, .34, 0), "plate": lambda: (dents(29) * .8 + fbm(30, 10, 200, .6) * .10 + scratches(31, 150) * .5, .55, .33, .10, .08, fbm(32, 2, 30) * .09),
 "bronze": lambda: (dents(33) * .7 + fbm(34, 10, 200, .6) * .12 + scratches(35, 70) * .4, .55, .36, .12, .08, fbm(36, 2, 40) * .12), "steel": lambda: (grain(37, 1.5, 200, 0) * .10 + scratches(38, 60, .25) * .5, .35, .24, .07, .04, fbm(39, 2, 20) * .04),
 "iron":   lambda: (fbm(40, 5, 120, .9) * .5 + pits(41, 34) * 1.2 + dents(42) * .5, .9, .52, .14, .14, fbm(43, 2, 30) * .10), "horn": lambda: (grain(44, 2, 60), .5, .40, .08, .12, 0),
 "wood":   lambda: (grain(45, 1.4, 120, .35) * .8 + grain(46, 3, 30, .8) * .7 - sm(1.35, 2.6, grain(47, 2, 34, .2)) * 2.2, 1.15, .74, .10, .20, 0),
 "clay":   lambda: (grain(48, 40, 2, .2) * .1 + fbm(49, 8, 200, .7) * .4 + pits(50, 40) * .6, .6, .72, .08, .10, 0), "straw": lambda: (strands(51), 1.4, .82, .06, .24, 0), "coal": lambda: (-cells(52, 9)[0] * 2 + fbm(53, 6, 200, .7) * .4, 1.5, .78, .16, .3, 0), "ember": lambda: (-cells(52, 9)[0] * 2 + fbm(53, 6, 200, .7) * .4, 1.4, .8, .1, .3, 0),
 "stone":  lambda: (stone(54), 1.35, .84, .08, .15, fbm(58, 2, 20) * .07), "earth": lambda: (fbm(60, 4, 200, .8) * .7 + sm(.55, .1, cells(61, 15)[0]) * (cells(61, 15)[2] > .6) * 1.5 + fbm(62, 2, 14) * .8, 1.4, .94, .05, .09, 0),
 "grass":  lambda: (fbm(63, 14, 200, .5) * .6 + fbm(64, 3, 40) * .7 + cells(67, 26)[2] * .8, 1.2, .84, .08, .10, 0), "tile": lambda: (fbm(65, 6, 220, .7) * .5 + pits(66, 44) * 1.1 + scratches(67, 30), .95, .76, .09, .14, fbm(68, 2, 24) * .08), "thatch": lambda: (strands(69) * 1.2 + fbm(70, 3, 20) * .5, 1.9, .90, .05, .30, 0), "snow": lambda: (fbm(71, 3, 40, 1.2) * .6 + fbm(72, 30, 250, .2) * .35, .8, .58, .16, .03, 0)}
mats = [k for k in json.load(open(G + "/data/materials.json"))]; out = np.zeros((N * (len(mats) + 1), N, 4), np.uint8); out[:N] = (128, 128, 200, 128)
for i, k in enumerate(mats):
    h, bump, ro, rs, ts, extra = M[k.rstrip("xz") if k in ("woodx", "woodz") else k](); h = np.asarray(h) * 1.; s = max(h.std(), 1e-6); g = N / 512 * bump * 1.1; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * g / max(s, .25); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * g / max(s, .25); l = np.sqrt(gx ** 2 + gy ** 2 + 1); u = np.clip(unit(h), -2.5, 2.5)
    rough = np.clip(ro - u * rs * .55 + fbm(200 + i, 2, 30) * rs * .6, .04, 1); tone = np.clip(.5 * (1 + u * ts * .5 + extra), 0, 1)
    out[N * (i + 1):N * (i + 2)] = np.stack([(-gx / l * .5 + .5) * 255, (-gy / l * .5 + .5) * 255, rough * 255, tone * 255], -1).round().astype(np.uint8)
os.makedirs(G + "/assets/surfaces", exist_ok=True); Image.fromarray(out).save(G + "/assets/surfaces/surfaces.png", optimize=False, compress_level=6)
k = N // 2; Image.fromarray(np.concatenate([out[N * i:N * (i + 1)].reshape(k, 2, k, 2, 4).mean((1, 3)) for i in range(len(mats) + 1)]).round().astype(np.uint8)).save(G + "/assets/surfaces/surfaces_low.png")
print(len(mats), "materials", os.path.getsize(G + "/assets/surfaces/surfaces.png") // 1024, "KB")
