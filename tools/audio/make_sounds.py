"""Makes every sound in the game from nothing (numpy only), so there is nothing to license.
Usage: python make_sounds.py ../../game/assets/sound"""
import sys, os, wave, numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
SR = 32000; rng = np.random.default_rng(180); OUT = sys.argv[1]
t_ = lambda d: np.arange(int(d * SR)) / SR
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo / (SR / 2), min(hi, SR / 2 - 100) / (SR / 2)], "band", output="sos"), x)
def lp(x, f, o=2): return sosfilt(butter(o, f / (SR / 2), output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f / (SR / 2), "high", output="sos"), x)
nz = lambda d: rng.standard_normal(int(d * SR))
def late(x, at, n): y = np.zeros(n); p = int(at * SR); m = min(len(x), n - p); y[p:p + m] = x[:m]; return y
def norm(x, p=.9): return x / (np.abs(x).max() + 1e-9) * p
def save(n, x, p=.9, fade=True):
    x = norm(np.asarray(x), p)
    if fade: k = min(400, len(x) // 4); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(f"{OUT}/{n}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32000).astype("<i2").tobytes())
def yard(x, wet=.16, d=.5): # a stone yard answers back
    n = nz(d) * np.exp(-t_(d) * 9); n = lp(n, 3500); n[:200] = 0; y = np.concatenate([x, np.zeros(len(n))]); r = fftconvolve(x, n)[:len(y)]; r = r / (np.abs(r).max() + 1e-9) * np.abs(x).max(); y[:len(r)] += r * wet; return y
def metal(f0, d, bright=1., n=14):
    t = t_(d); x = np.zeros_like(t)
    for k in range(n): f = f0 * (1 + k * .73 + rng.uniform(-.12, .12) + .06 * k * k); a = np.exp(-t * (5 + k * 2.4 / bright)) / (1 + k * .5); x += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * (f < SR / 2 - 500)
    return x
def thud(f, d, drop=.5): t = t_(d); return np.sin(2 * np.pi * f * (t - drop * .03 * (1 - np.exp(-t / .03)) * -1)) * np.exp(-t * 16)
for i in range(3):
    d = .30 + i * .03; t = t_(d); e = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2.4; x = nz(d); c = 500 + 900 * np.sin(np.pi * t / d) ** 2; ph = np.cumsum(c) / SR; x = bp(x, 350 + i * 80, 2400) * e + .4 * bp(x * np.sin(2 * np.pi * ph), 300, 3000) * e; save(f"swing{i}", x, .5)
for i in range(4): x = metal(1150 + i * 210, .75, 1.2) + .5 * hp(nz(.75), 3000) * np.exp(-t_(.75) * 90) + .25 * late(metal(1700 + i * 130, .5), .012, int(.75 * SR)); save(f"clash{i}", yard(x, .2))
for i in range(3): t = t_(.35); x = thud(120 + i * 22, .35) + .8 * bp(nz(.35), 300, 1600) * np.exp(-t * 42) + .3 * bp(nz(.35), 1500, 5000) * np.exp(-t * 120); save(f"shield{i}", yard(x, .18))
for i in range(3): t = t_(.4); x = .6 * metal(520 + i * 90, .4, .5, 9) * np.exp(-t * 9) + .7 * thud(150, .4) + .6 * bp(nz(.4), 900, 5000) * np.exp(-t * 60); save(f"armor{i}", yard(x, .15))
for i in range(3): t = t_(.32); a = np.exp(-t * 24); x = 1.0 * lp(nz(.32), 900 + i * 150) * a + .5 * bp(nz(.32), 1200, 4200) * np.exp(-((t - .035) / .03) ** 2) + .7 * thud(85, .32); save(f"flesh{i}", x, .85)
for i in range(2): t = t_(.2); save(f"slap{i}", bp(nz(.2), 500, 3800) * np.exp(-t * 60) + .5 * thud(160, .2), .7)
for i in range(4): t = t_(.16); save(f"step_stone{i}", bp(nz(.16), 700 + 100 * i, 3600) * np.exp(-t * 70) + .7 * thud(95 + 9 * i, .16) + .25 * late(bp(nz(.1), 2000, 6000) * np.exp(-t_(.1) * 90), .03, len(t)), .5)
for i in range(3): t = t_(.24); save(f"step_mud{i}", lp(nz(.24), 700) * np.exp(-t * 26) + .45 * bp(nz(.24), 400, 1800) * np.exp(-((t - .08) / .03) ** 2), .5)
t = t_(.6); save("fall", yard(lp(nz(.6), 420) * np.exp(-t * 14) * 1.6 + thud(58, .6) * 1.2 + .3 * late(metal(700, .4, .5, 7), .05, len(t)), .12))
for i in range(2):
    x = np.zeros(int(.8 * SR))
    for k in range(26): p = int(rng.uniform(0, .32) ** 1.4 * SR); q = bp(nz(.08), 400 + 200 * i, 3200) * np.exp(-t_(.08) * rng.uniform(50, 130)) * rng.uniform(.2, 1); x[p:p + len(q)] += q
    x[:int(.35 * SR)] += thud(110, .35); save(f"break{i}", yard(x, .15))
t = t_(.9); save("sever", lp(nz(.9), 1100) * np.exp(-t * 16) + .7 * bp(nz(.9), 1800, 5200) * np.exp(-((t - .05) / .035) ** 2) + thud(70, .9) + .25 * lp(nz(.9), 600) * np.exp(-((t - .4) / .1) ** 2), .9)
t = t_(.9); b = lambda c: np.exp(-((t - c) / .035) ** 2) * np.sin(2 * np.pi * 52 * t); save("heart", b(.1) + .7 * b(.32), .9)
t = t_(1.1); e = np.sin(np.pi * np.clip(t / .5, 0, 1)) ** 2 + .8 * np.sin(np.pi * np.clip((t - .58) / .5, 0, 1)) ** 2; save("breath", bp(nz(1.1), 500, 1900) * e, .35)
t = t_(.05); save("tick", np.sin(2 * np.pi * 900 * t) * np.exp(-t * 120) + .4 * bp(nz(.05), 1500, 5000) * np.exp(-t * 160), .35)
def loop(x, k=.6): n = int(k * SR); y = x[:-n].copy(); w = np.linspace(0, 1, n); y[:n] = y[:n] * np.sqrt(w) + x[-n:] * np.sqrt(1 - w); return y
d = 7.6; x = bp(nz(d), 900, 9000) * .5 + lp(nz(d), 500) * .35
for k in range(700): p = rng.integers(0, len(x) - 900); f = rng.uniform(1200, 4200); q = np.sin(2 * np.pi * f * t_(.02)) * np.exp(-t_(.02) * 260) * rng.uniform(.1, 1.1); x[p:p + len(q)] += q
save("rain", loop(x), .6, False)
d = 11.; t = t_(d); s = lp(nz(d), .7, 1); s = s / np.abs(s).max(); x = bp(nz(d), 160, 700) * (.5 + .5 * s) + .4 * bp(nz(d), 500, 1300, 1) * np.clip(s, 0, 1) ** 2; save("wind", loop(x, 1.5), .6, False)
d = 5.6; x = lp(nz(d), 260) * .5 + bp(nz(d), 500, 2500) * .06
for k in range(90): p = rng.integers(0, len(x) - 1500); q = bp(nz(.03), 900, 6500) * np.exp(-t_(.03) * rng.uniform(120, 400)) * rng.uniform(.1, .9) ** 2 * 1.6; x[p:p + len(q)] += q
save("fire", loop(x), .6, False)
d = 14.; x = np.zeros(int(d * SR))
for k in range(17):
    p = int(rng.uniform(0, d - 1.4) * SR); f = rng.choice([2900, 3600, 4300, 5100]); n = rng.integers(2, 7); g = rng.uniform(.12, .7)
    for j in range(n): u = t_(.09); q = np.sin(2 * np.pi * (f * u + 900 * np.sin(u * 35) * u)) * np.sin(np.pi * u / .09) ** 2 * g; a = p + int(j * .13 * SR); x[a:a + len(q)] += q
save("birds", loop(lp(x, 7000), .3), .4, False)
def horn(f, d, rough=1., gl=0.): # long bronze war horn
    t = t_(d); e = np.clip(t / .18, 0, 1) * np.clip((d - t) / .5, 0, 1); f_ = f * (1 + gl * np.clip(1 - t / .25, 0, 1)) * (1 + .006 * np.sin(2 * np.pi * 5.2 * t)); ph = 2 * np.pi * np.cumsum(f_) / SR; x = sum(np.sin(k * ph + k) * np.exp(-((k - 4.5) / 4.) ** 2) / k ** .35 for k in range(1, 18)); return (x + rough * .3 * bp(nz(d), 200, 1800)) * e
save("horn_roman", yard(np.concatenate([horn(146.8, .7), horn(220., 1.9)]), .35, 1.2)); save("horn_north", yard(np.concatenate([horn(98., 1.1, 2., -.25), horn(116.5, 2.1, 2.4, -.12)]), .4, 1.4))
def pluck(f, d, g=.996): # string on a wooden box
    n = int(SR / f); b = lp(nz(n / SR + .001)[:n], 3200); y = np.zeros(int(d * SR)); y[:n] = b
    for i in range(n, len(y), n): s = y[i - n:i]; m = min(n, len(y) - i); y[i:i + m] = (g * .5 * (s + np.roll(s, 1)))[:m]
    return y
def score(notes, d, drone, g=.25):
    x = np.zeros(int((d + 3) * SR)); t = t_(d + 3)
    for f, a in drone: x += a * np.sin(2 * np.pi * f * t + .4 * np.sin(2 * np.pi * .11 * t)) * (.75 + .25 * np.sin(2 * np.pi * .07 * t + f))
    x *= g
    for at, f, v in notes: q = pluck(f, 2.8) * v; p = int(at * SR); x[p:p + len(q)] += q[:len(x) - p]
    return x
sc = {k: 146.83 * 2 ** (s / 12) for k, s in dict(D=0, E=2, F=3, G=5, A=7, B=8, C=10, d=12, e=14, f=15, g=17, a=19).items()}
m = [(0, "D"), (1.5, "A"), (2.25, "d"), (3, "f"), (4.5, "e"), (6, "C"), (7.5, "G"), (8.25, "A"), (9, "F"), (12, "D"), (13.5, "A"), (14.25, "d"), (15, "g"), (16.5, "f"), (17.25, "e"), (18, "d"), (19.5, "C"), (20.25, "A"), (21, "D")]
x = score([(a, sc[k], .5 + .2 * rng.random()) for a, k in m] + [(a, sc[k] / 2, .45) for a, k in [(0, "D"), (6, "C"), (9, "F"), (12, "D"), (18, "G"), (21, "D")]], 24., [(73.4, .5), (110., .28), (146.8, .16)]); x = yard(x, .3, 1.6)[:int(26 * SR)]; n = int(2 * SR); y = x[:int(24 * SR)].copy(); y[:n] += x[int(24 * SR):int(24 * SR) + n]; save("title", y, .6, False)
print(sum(os.path.getsize(f"{OUT}/{f}") for f in os.listdir(OUT)) // 1024, "KB")
# the alarm bell by the lamp: a small cast bell, struck hard, slightly out of true
b = sum(a * np.sin(2 * np.pi * 612 * r * t_(2.6)) * np.exp(-t_(2.6) * k) for r, a, k in ((.5, .5, 1.3), (1, 1, 1.9), (1.004, .7, 1.7), (1.19, .6, 2.4), (1.5, .5, 3.1), (2.02, .55, 4.2), (2.67, .4, 6.5), (3.01, .3, 8), (4.2, .25, 13)))
save("bell", yard(b + late(hp(rng.standard_normal(int(.03 * SR)), 2500) * np.exp(-t_(.03) * 160) * 1.6, 0, len(b)), .2, .8), .8)
# bows, slings and what they send
rng = np.random.default_rng(230)
for i in range(3): t = t_(.45); x = pluck(96 + 11 * i, .45, .955) * 1.2 + .5 * late(bp(nz(.05), 700, 3800) * np.exp(-t_(.05) * 110), .004, len(t)) + .5 * thud(190, .45) * np.exp(-t * 14); save(f"string{i}", yard(x, .10, .3), .7)
t = t_(1.15); w_ = np.clip(t / .25, 0, 1) * np.clip((1.15 - t) / .12, 0, 1); save("whirr", bp(nz(1.15), 260, 1500) * (.25 + np.clip(np.sin(2 * np.pi * np.cumsum(2.2 + .9 * t) / SR), 0, 1) ** 3) * w_, .5)
d = .85; t = t_(d); f = 2350 - 700 * t / d + 46 * np.sin(2 * np.pi * 31 * t); a = np.exp(-t * 3.2) * np.clip(t / .02, 0, 1) * (.7 + .3 * np.sin(2 * np.pi * 31 * t)); ph = 2 * np.pi * np.cumsum(f) / SR; save("whistle", yard((np.sin(ph) + .35 * np.sin(2.01 * ph) + .5 * bp(nz(d), 1700, 3600)) * a, .25, .8), .55) # a bored lead shot, spinning
for i in range(3): t = t_(.4); x = 1.1 * thud(210 + 40 * i, .4) * np.exp(-t * 10) + .8 * bp(nz(.4), 500, 3000) * np.exp(-t * 95) + .35 * np.sin(2 * np.pi * (58 + 8 * i) * t) * np.exp(-t * 11) * (.5 + .5 * np.sin(2 * np.pi * 29 * t)); save(f"stick{i}", yard(x, .10, .3), .75) # it goes in, and the shaft hums
# hot water coming down on stone and people: a slap of water, then steam
rng = np.random.default_rng(231)
t = t_(1.3); save("pour", yard(bp(nz(1.3), 350, 4200) * np.clip(t / .05, 0, 1) * np.exp(-t * 2.6) * (.7 + .3 * np.sin(2 * np.pi * (9 + 5 * t) * t)) + .8 * late(thud(120, .5), .02, len(t)), .15, .4), .7)
t = t_(.9); save("hiss", yard(hp(nz(.9), 2600) * np.clip(t / .01, 0, 1) * np.exp(-t * 4.2), .10, .3), .5)

# too close for the edge (8.3): bronze or brow on bone, a joint giving way, and somebody without air
t = t_(.3); save("knock", yard(.9 * thud(240, .3) * np.exp(-t * 20) + .8 * bp(nz(.3), 900, 3400) * np.exp(-t * 130) + .35 * np.sin(2 * np.pi * 610 * t) * np.exp(-t * 60), .12, .3), .8)
t = t_(.5); x = np.zeros(len(t))
for c, g_ in [(.0, 1.), (.028, .7), (.047, .9), (.085, .35)]: k = int(c * SR); x[k:] += g_ * (bp(nz(.5), 1100, 6000) * np.exp(-t * 210) + .5 * bp(nz(.5), 300, 900) * np.exp(-t * 60))[:len(t) - k]
save("snap", yard(x + .5 * thud(120, .5) * np.exp(-t * 14), .12, .3), .9)
t = t_(.7); f = 170 + 60 * np.sin(2 * np.pi * 5.5 * t) + 18 * np.cumsum(nz(.7)) / 60; v = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * .25; save("gasp", bp(v + .8 * nz(.7), 550, 2300) * np.sin(np.pi * np.clip(t / .7, 0, 1)) ** .6 * (.6 + .4 * np.sin(2 * np.pi * 23 * t)), .5)

# the river (6.7): somebody going in, somebody wading, and the water itself, which never stops
rng = np.random.default_rng(232)
def drops(x, n, a, b, g): # water breaking up: short falling chirps, each a bubble closing
    for _ in range(n): d_ = rng.uniform(.012, .05); u = t_(d_); f = rng.uniform(380, 2100); q = np.sin(2 * np.pi * (f * u + f * 6 * u * u)) * np.sin(np.pi * u / d_) ** 2 * rng.uniform(.1, 1) ** 2 * g; p = int(rng.uniform(a, b) * SR); m = min(len(q), len(x) - p); x[p:p + m] += q[:m]
    return x
for i in range(3): d = 1.15; t = t_(d); x = .9 * thud(82 + 14 * i, d) * np.exp(-t * 6) + bp(nz(d), 260, 3600) * np.clip(t / .012, 0, 1) * np.exp(-t * 8.5) + .25 * hp(nz(d), 2200) * np.clip((t - .05) / .12, 0, 1) * np.exp(-t * 5.5); save(f"splash{i}", yard(drops(x, 46, .1, .95, .55), .06, .3), .85)
for i in range(3): d = .55; t = t_(d); x = bp(nz(d), 220, 1500 + 300 * i) * np.sin(np.pi * np.clip(t / .3, 0, 1)) ** 2 * .8 + .07 * hp(nz(d), 2400) * np.exp(-((t - .16) / .07) ** 2); save(f"wade{i}", drops(x, 15, .05, .45, .5), .6)
d = 9.; t = t_(d); s = lp(nz(d), 1.1, 1); s = s / np.abs(s).max(); x = lp(nz(d), 420) * .8 + bp(nz(d), 380, 1700) * (.42 + .16 * s) + .05 * hp(nz(d), 2500) * (.6 + .4 * s); save("river", loop(drops(x, 900, 0, d - .1, .32), 1.2), .6, False)
