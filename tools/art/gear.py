"""What people wear, on top of the body people.py builds. Every garment is a small function driven by people.json.

Cloth hangs: it bridges hollows, bags over the belt, gathers in folds. Colours come as [r, g, b] or as a woven cloth:
{"c": [r, g, b], "check": [[r, g, b], ...], "sett": 0.09}. Layers stack by themselves: each one lies on what is already there.
"""
import numpy as np
from scipy import ndimage as ndi
from human import BI
from vox import patch, noise, hash3
from people import capsule, sstep, unit, VC, VF

LEA, IRON, BRZ, BRASS, WOOD = [92, 60, 38], [104, 106, 110], [128, 96, 60], [140, 116, 72], [120, 86, 54]
ARMS = ("uarm_l", "uarm_r", "farm_l", "farm_r")


class Cloth:
    """a dyed or woven stuff: gives every voxel a colour from its place in the weave and how it is lit by its folds"""

    def __init__(self, b, name, spec, mat="cloth", gloss=0., spread=.26, n=5):
        if not isinstance(spec, dict): spec = dict(c=spec)
        T = [spec["c"]] + spec.get("check", []); n = n if len(T) == 1 else 4; self.s = spec; self.n = n; self.sett = spec.get("sett", .085); self.R = np.zeros((len(T), len(T), n), int)
        for i, p in enumerate(T):
            for j, q in enumerate(T[:i + 1]):                              # where two threads cross the eye sees their mixture
                self.R[i, j] = self.R[j, i] = b.ramp(name if i == j == 0 else f"{name}_{i}{j}", [(x + y) / 2 for x, y in zip(p, q)], spec.get("m", mat), spec.get("g", gloss), spec.get("spread", spread), n)
        self.r = [self.R[0, 0]]

    def lane(self, u):
        """which thread colour runs here"""
        t = (u / self.sett) % 1; k = np.zeros(len(u), int); C = len(self.R)
        if C > 1: k[(t > .30) & (t < .66)] = 1
        if C > 2: k[(np.abs(t - .48) < .05)] = 2; k[(t < .05) | (t > .95)] = 2
        if C > 3: k[(np.abs(t - .80) < .04)] = 3
        return k

    def at(self, f, I, u, v, q):
        j = np.clip((q * self.n).astype(int), 0, self.n - 1)
        if len(self.R) == 1: f.pal[I] = self.R[0, 0][j]; return
        f.pal[I] = self.R[self.lane(u), self.lane(v + .013), j]


def waves(s, y, k, seed, warp=.5, tall=.35):
    """folds running along y and wandering sideways: 0 in the valley, 1 on the ridge"""
    P = np.stack([s * 1.0, y * tall, np.full(len(s), seed * .731)], 1); w = noise(P, .11, seed) - .5; a = np.abs(2 * ((s * k + w * warp * 2.4) % 1) - 1); b = np.abs(2 * ((s * k * .61 + .37 * seed + w * warp * 3.1) % 1) - 1); return np.clip(np.maximum(a, b * .92) ** 1.5, 0, 1)


class Gear:
    def __init__(self, b):
        self.b = b; self.s = b.spec; self.F = b.F; self.sk = b.sk; self.n = 0; [setattr(f, 'hung', np.zeros(len(f.P), bool)) for f in b.F]; self.body = b.by.get("body"); self.head = b.by.get("head"); s = b.sk; self.y_hip, self.y_waist, self.y_chest, self.y_arm, self.y_neck = s["pelvis"][0][1], s["abdomen"][0][1] + .012, s["chest"][0][1], s["uarm_l"][0][1], s["head"][0][1]; self.y_knee = s["thigh_l"][1][1]; self.H = b.H; self.rng = b.rng; self.leather = b.ramp("leather", LEA, "leather", .1, .22)

    def cloth(self, spec, name=None, mat="cloth", **k):
        self.n += 1; return Cloth(self.b, name or f"c{self.n}", spec, mat, **k)

    def wear(self, g):
        k = g.pop("k")
        if self.body or k in ("helmet", "cap", "mask", "antlers", "hood", "scarf", "torc", "face_iron", "paint", "scar", "lash", "smear"): getattr(self, k)(**g)

    # ------------------------------------------------------------------ hair
    def roots(self, mask, per, seed=0, jitter=1.0):
        """evenly spread starting points on the skin where mask(rest place) says so; per = metres between them"""
        b = self.b; ok = np.nonzero((b.sb == 3) & ~b.seye)[0]; m = mask(b.sq[ok]); k = ok[m > .5]; rg = np.random.default_rng(seed + b.seed * 7); k = k[rg.permutation(len(k))]; c = np.floor(b.sp[k] / per).astype(int); _, i = np.unique(c, axis=0, return_index=True); return b.sp[k[i]], b.sq[k[i]]

    def head_hair(self):
        f = self.head; b = self.b; s = self.s
        if f is None: return
        style = s.get("hairstyle", "crop"); hc = b.hc; ramp = b.hair; hw = b.wv(head=1); f.hairless = f.pal == 0
        capped = any(g["k"] == "helmet" or g["k"] == "hood" and g.get("up", True) or g["k"] == "cap" and g.get("style") != "band" for g in s.get("gear", []))
        air = np.nonzero((f.pal == 0) & (f.d < .012) & (f.bone == 3))[0]; sm = b.scalp_mask(f.Q[air])
        if style not in ("none", "shorn"): k = air[(sm > .5) & (f.d[air] < .0035)]; f.pal[k] = ramp[(patch(f.P[k], .005, 5) * 2).astype(int)]
        P, Q = self.roots(b.scalp_mask, .0185 if style == "mane" else .0135 if style in ("long", "loose", "half") else .0098 if style == "limed" else .0085, 3) if style not in ("none", "shorn") else (np.zeros((0, 3)),) * 2; N = unit(P - hc); L = lambda a, c: a + (c - a) * np.random.default_rng(b.seed + 5).random(len(P))
        front = sstep(.02, .10, P[:, 2] - hc[2]) if len(P) else 0; back = np.array([0, .1, -1.0]); down = np.array([0, -1.0, 0]); fwd = np.array([0, 0, 1.0]); side = np.sign(P[:, :1]) * [[1, 0, 0]] if len(P) else 0
        if capped and style in ("limed", "curly", "shaggy", "crop", "mane"): b.strands(P, unit(N * .2 + down + side * .2), .010, .0045, .003, ramp, ["head"], W=hw, clear=.3)
        elif style == "crop": b.strands(P, unit(N * .25 + fwd * .55 * (Q[:, 1:2] > .78) + down * .7 + side * .25), L(.012, .022), .0052, .0028, ramp, ["head"], .4, W=hw, clear=.45)
        elif style == "curly": b.strands(P, unit(N + self.rng.normal(size=N.shape) * .5), L(.016, .032), .0055, .0048, ramp, ["head"], .3, curl=1.0, W=hw, clear=.4)
        elif style == "mane": b.strands(P, unit(N * .55 + down * .25 + back * .35 * (1 + front[:, None]) + side * .35), L(.09, .17), .0180, .0075, ramp, ["head", "body"], 1.5, wave=.16, W=lambda p: np.where((p[:, 1] > self.y_neck - .01)[:, None], hw, b.wv(head=.5, chest=.5)), clear=.8)
        elif style == "shaggy": b.strands(P, unit(N * .5 + down * .5 + side * .3 + fwd * front[:, None] * .5), L(.035, .075), .0062, .0026, ramp, ["head", "body"], 1.6, wave=.12, W=hw, clear=.7)
        elif style == "swept": b.strands(P, unit(N * .35 + back + side * .1), L(.05, .09), .006, .003, ramp, ["head", "body"], 1.0, wave=.08, W=hw, clear=.8)
        elif style == "limed":                                                # stiff with lime-wash, pulled back from the brow: Diodorus on the Gauls
            hd = sstep(.76, .84, Q[:, 1]); b.strands(P, unit(N * (.5 + .35 * hd[:, None]) + back * .95 + np.array([0, .35, 0]) * hd[:, None]), L(.045, .07) + .04 * hd * front + .02 * hd, .0082, .0040, ramp, ["head"], .12, wave=.05, W=hw, clear=.7, taper=1.0)
        elif style in ("long", "loose", "half"):
            part = (.5 if style != "half" else .06) * np.tanh(P[:, 0:1] / .01) * [[1, 0, 0]]; ln = s.get("hairlen", .26); w = lambda p: np.where((p[:, 1] > self.y_neck - .01)[:, None], hw, b.wv(head=.45, chest=.55)); sel = np.ones(len(P), bool) if style != "half" else (Q[:, 1] < .79) & (front < .30)     # half up: temples and crown go to the knot, the rest hangs
            b.strands(P[sel], unit(N * (.3 if style != "half" else .08) + part + down * (.25 if style != "half" else .7) + back * (.55 + .5 * front[:, None]))[sel], (L(ln * .75, ln * 1.1) * (.75 + .25 * (1 - front)))[sel], .0112, .0050, ramp, None, 2.2, wave=.10, W=w, clear=.9)
            if style == "half": self.topknot(P[~sel], N[~sel], ramp, hw)
        elif style in ("braids", "braid", "bun", "topknot"):                  # drawn back flat, then plaited or coiled
            tie = {"bun": [0, b.top - .035, hc[2] - .115], "braid": [0, b.ey - .02, hc[2] - .125], "topknot": [0, b.top + .012, hc[2] - .035]}.get(style); sd = np.where(P[:, 0] >= 0, 1, -1); tie = np.array([[x * .062, b.ey - .055, hc[2] - .055] for x in sd]) if tie is None else np.repeat([tie], len(P), 0)
            b.strands(P, unit(tie - P), np.minimum(np.linalg.norm(tie - P, axis=1) * 1.25, .17), .0055, .0040, ramp, ["head"], 0, W=hw, clear=.5, aim=tie)
            ln = s.get("hairlen", .28); wb = lambda p: np.where((p[:, 1] > self.y_neck)[:, None], hw, b.wv(head=.35, chest=.65))
            if style == "braids": t = np.array([[x * .066, b.ey - .05, hc[2] - .045] for x in (1, -1)]); b.strands(t, [[.1, -1, .55], [-.1, -1, .55]], ln, .0135, .008, ramp, None, 1.2, W=wb, clear=1.1, plait=95, tone=.5); self.bind(t, ln, ramp)
            if style == "braid": b.strands([tie[0]], [[0, -1, -.2]], ln, .017, .009, ramp, None, 1.0, W=wb, clear=1.1, plait=80, tone=.5)
            if style == "bun": self.coil(tie[0] + [0, 0, -.012], .030, .013, ramp, hw, unit(np.array([0, .3, -1.0])))
            if style == "topknot": self.coil(tie[0] + [0, .012, 0], .020, .012, ramp, hw, np.array([0, 1.0, -.2])); b.strands(np.repeat([tie[0] + [0, .03, 0]], 9, 0), self.rng.normal(size=(9, 3)) * .5 + [0, .6, -.7], .07, .006, .003, ramp, ["head"], 1.0, W=hw)
        elif style == "mohawk":
            k = np.abs(Q[:, 0]) < .022; b.strands(P[k], unit(N + back * .35)[k], L(.05, .08)[k], .0075, .004, ramp, ["head"], 0, W=hw, clear=.6)
        self.beard(ramp, hw)
        if style not in ("none", "shorn") or s.get("beard"): m = np.zeros(f.g.n, np.float32); T = tuple(f.i.T); m[T] = np.isin(f.pal, ramp); self.close(f, None, ramp, 5 if style == "mane" else 3, (ndi.uniform_filter(m, 5)[T] > .25) & (f.d > 0), 10 if style == "mane" else 5 if style in ("long", "loose", "half", "shaggy", "limed") else 0)

    def topknot(self, P, N, ramp, hw):
        b = self.b; t = np.array([0, b.top - .012, b.hc[2] - .085]); b.strands(P, unit(t - P), np.minimum(np.linalg.norm(t - P, axis=1) * 1.2, .14), .0055, .0040, ramp, ["head"], 0, W=hw, clear=.5, aim=t[None]); self.coil(t + [0, .004, -.01], .018, .011, ramp, hw, unit(np.array([0, .6, -1.0])))

    def coil(self, c, R, r, ramp, W, n):
        """a rope of hair or cord wound on itself"""
        b = self.b; a = unit(np.cross(n, [1.0, .1, 0])); e = np.cross(n, a)
        for k, (q, h) in enumerate(((1.0, 0), (.45, .6 * r))):
            t = np.linspace(0, 6.28, 40); p = c + (np.cos(t)[:, None] * a + np.sin(t)[:, None] * e) * R * q + n * h
            for f in self.F: b._stamp(f, p, np.full(40, r), t / 6.28, .35 + .3 * np.sin(t * 7), ramp, W, False, False)

    def bind(self, t, ln, ramp): pass

    def beard(self, ramp, hw):
        s = self.s; b = self.b; st = s.get("beard"); mo = s.get("moustache"); rg = np.random.default_rng(b.seed + 9)
        if not st and not mo: return
        bm = b.beard_mask; lip = lambda q: (np.abs(q[:, 0]) < .034) & (q[:, 1] > .665); chin = lambda q: (np.abs(q[:, 0]) < .026) & (q[:, 1] < .655)
        f = self.head; air = np.nonzero((f.pal == 0) & (f.d < .012) & (f.bone == 3))[0]; Q = f.Q[air]; m = bm(Q) > .5; wb = lambda p: np.where((p[:, 1] > b.chin[1] - .06)[:, None], hw, b.wv(head=.8, chest=.2))
        if st and st != "none":
            if st == "goatee": m &= chin(Q)
            k = air[m & (f.d[air] < .0035)]; f.pal[k] = ramp[(patch(f.P[k], .005, 6) * 2.4).astype(int)]
            P, R = self.roots(lambda q: (bm(q) > .55) & ~lip(q) & (chin(q) if st == "goatee" else True), .0068, 11); N = unit(P - b.hc - [0, -.05, 0]); low = sstep(.68, .63, R[:, 1]); mid = np.exp(-(R[:, 0] / .03) ** 2); ln = {"short": .008 + .010 * low, "trim": .006 + .006 * low, "full": .012 + .030 * low + .012 * mid * low, "long": .014 + .050 * low + .055 * mid * low, "goatee": .012 + .03 * mid, "fork": .012 + .035 * low, "braids": .012 + .03 * low}[st]
            out = unit(N * .7 + [0, -.75, 0] + np.sign(P[:, :1]) * [[.12, 0, 0]]); b.strands(P, out, ln * (.75 + .5 * rg.random(len(P))), .0050, .0026, ramp, None, .8, wave=.18, curl=s.get("beardcurl", .1), W=wb, clear=.5)
            if st in ("braids", "fork"): b.strands(b.chin + [[-.014, .004, -.004], [.014, .004, -.004]], [[-.12, -1, .22], [.12, -1, .22]], s.get("beardlen", .10), 0.0115, .007, ramp, None, .4, plait=110, tone=.5, W=wb, clear=1.0)
        if mo is None: mo = {"full": .030, "long": .036, "short": .016, "fork": .035, "braids": .035, "trim": .012}.get(st, 0)
        if mo:
            P, R = self.roots(lambda q: (np.abs(q[:, 0]) < .027) & (q[:, 1] > .6695) & (q[:, 1] < .680) & (q[:, 2] > .13), .0048, 13); sg = np.sign(P[:, :1] + 1e-6); a = np.abs(P[:, 0]) / .025
            tip = np.stack([sg[:, 0] * (.030 + .10 * max(0, mo - .03)), np.full(len(P), b.mouth[1] - mo * .9), np.full(len(P), b.mouth[2] - .012 - .15 * mo)], 1) + rg.normal(size=(len(P), 3)) * [.0055, .006, .003]; way = np.stack([sg[:, 0] * .024, np.full(len(P), b.mouth[1] + .006), np.full(len(P), b.mouth[2] + .001)], 1)
            ln = np.where(a < .8, np.linalg.norm(way - P, axis=1), 0) + .004; b.strands(P, unit(way - P + [0, 0, .004]), ln, .0050, .0046, ramp, None, 0, W=wb, clear=.35, aim=way); q = way + rg.normal(size=way.shape) * .0025; b.strands(q, unit(tip - q), np.linalg.norm(tip - q, axis=1) * (.7 + .4 * rg.random(len(P))), .0050, .0028, ramp, None, 0, W=wb, clear=.45, aim=tip, wave=.08)

    # ------------------------------------------------------------------ tools for cloth
    def lay(self, f, I, M, h, paint, W=None, sheet=None):
        """fill the air voxels I that lie under height h of metric M; remember the new outside. sheet: hollow below this thickness"""
        k = (M < h) & (f.pal[I] == 0)
        if sheet is not None: k &= M > h - sheet
        f.top[I] = np.maximum(f.top[I], h); J = I[k]
        if len(J): paint(J, k)
        if W is not None and len(J): f.W[J] = W(J) if callable(W) else W
        return J

    def shell(self, f, I, inside, n=2):
        """the outer n voxels of a filled shape: cloth without holes, whatever its folds do"""
        i = f.i[I]; lo = i.min(0); d = i.max(0) - lo + 1; g = np.zeros(d, bool); T = tuple((i - lo).T); g[T] = inside | (f.pal[I] > 0); e = ndi.binary_erosion(g, iterations=n, border_value=1); return inside & ~e[T]

    def dressed(self, f, m, ys, yh):
        """the shape a cloak takes over everything worn so far"""
        return self.b.drape(self.b.reach_of(f.P[(f.pal > 0) & m & ~f.hung]), ys, yh)

    def fold_lines(self, f, J, F, seed=0, at=.13):
        """thin broken ink where cloth folds over itself"""
        k = J[(F < at) & (noise(f.P[J], .035, seed + 6) > .40)]; f.pal[k] = self.b.dn[self.b.dn[f.pal[k]]]

    def close(self, f, W=None, ramp=None, n=2, m=None, deep=0):
        """fill the little gaps between locks: fewer faces, thicker hair"""
        T = tuple(f.i.T); g = np.zeros(f.g.n, np.float32)
        if deep: h = np.zeros(f.g.n, bool); h[T] = f.pal > 0; J = np.nonzero(ndi.binary_closing(h, iterations=deep)[T] & (f.pal == 0) & (f.Q[:, 2] < .05) & (f.d > 0))[0]; f.pal[J] = ramp[0]; f.W[J] = f.W[J] if W is None else W
        for _ in range(n):
            g[T] = f.pal > 0; J = np.nonzero((ndi.uniform_filter(g, 3)[T] > .56) & (f.pal == 0) & (m if m is not None else True))[0]; f.pal[J] = ramp[0]
            if W is not None: f.W[J] = W

    def shade(self, f, I, F=None, seed=0, amt=.62):
        q = .16 + amt * (F if F is not None else .5); return q + .22 * patch(f.P[I], .012, seed) + .18 * (noise(f.P[I], .06, seed + 2) - .3)

    def rough(self, f, I, a=.0030): return a * (noise(f.P[I], .013, 61) - .3)

    def rho(self, f, I):
        """distance from the axis of the neck, leaning with it"""
        n = self.b.neck; return np.hypot(f.x[I] / 1.12, f.z[I] - n[2] - .008 + .28 * (f.y[I] - n[1]))

    def pw(self, f, I):
        """how skirts and hanging things follow hips and thighs"""
        y, x = f.y[I], f.x[I]; wt = .82 * sstep(0, .22, self.y_hip - y) * sstep(0, .07, np.abs(x)); W = np.zeros((len(I), 16), np.float32); W[:, 0] = 1 - wt; W[x > 0, BI["thigh_l"]] = wt[x > 0]; W[x <= 0, BI["thigh_r"]] = wt[x <= 0]; return W

    def shell_at(self, th, y, off=0.0):
        """the point standing off from the stretched outline of the body at an angle round it"""
        y0, H = self.b.hulls(); d = np.array([np.sin(th), np.cos(th)]); c = np.array([0, -.012]); r = np.linspace(.02, .6, 600); s = ((c + r[:, None] * d) @ self.b.DIR.T - H[int(y / VC) - y0]).max(1); t = r[np.argmin(np.abs(s - off))]; return np.array([c[0] + t * d[0], y, c[1] + t * d[1]])

    def shirt(self, paint, hem, sleeve, th, amp, bag=.012, flare=.02, seed=0, neck=.066, edge=None, waist=True, skirt=True, hemwave=.010, k=9, sheet=.0085, split=None):
        """anything pulled over the head: tunic, mail, scale. paint(f, indices, u, v, fold, where) colours it"""
        yh, yw, yn = self.y_hip, self.y_waist, self.y_neck
        for f in self.F:
            if f.name.startswith("hand") and sleeve < 1.9: continue
            near = (f.pal == 0) & (f.D < th + amp + bag + .045 + f.top)
            I = np.nonzero(near & ~f.arm & (f.y > yw - .004) | near & (f.bone == 3) & (f.y < yn + .02))[0]
            if len(I):
                y = f.y[I]; r = self.rho(f, I); I = I[(r > neck) | (y < yn - .075)]; y, r = f.y[I], self.rho(f, I); up = sstep(yw, yw + .30, y); f.pal[I[np.isin(f.pal[I], self.b.hair) & (f.D[I] < f.top[I] + th + .004)]] = 0; F = waves(f.s[I], y, k, seed, .55); b = np.exp(-((y - yw - .042) / .032) ** 2) * (bag if waist else 0) * (.55 + .6 * F)
                h = f.top[I] + th + b + amp * F * (1 - .45 * up) + self.rough(f, I); self.lay(f, I, f.D[I], h, lambda J, m: paint(f, J, f.s[J], y[m], F[m], "body", np.where(y[m] > yn - .085, r[m] - neck, 1)))
            if f.name == "body" and skirt:                                              # below the belt
                L = max(.05, yw - hem); I = np.nonzero(~f.arm & (f.y <= yw - .003) & (f.y > hem - .03) & (f.ax < .42) & (f.hd < .3))[0]; y, s_ = f.y[I], f.s[I]; t = np.clip((yw - y) / L, 0, 1); F = waves(s_, y, k * .9, seed + 5, .30, .06); yy = hem + hemwave * (np.sin(s_ * 34 + seed) * .6 + (noise(f.P[I], .03, seed) - .5) * 1.6); M = f.hd[I]
                was = f.top[I]; h = np.maximum(was, .003) + th + flare * (1 - (1 - t) ** 3) + amp * (.35 + 1.5 * t ** .7) * F + self.rough(f, I); ins = M < h; m = self.shell(f, I, ins) | ins & ((t < .15) | (f.d[I] < .013) | (was > 0) & (M > was - .003)); m &= (y > yy) & (f.pal[I] == 0)
                if split: m &= ~((np.abs(s_) < .012 + .05 * (t - .35)) & (t > .35) & (f.z[I] * split > 0))
                f.top[I] = np.maximum(was, h); J = I[m]; paint(f, J, s_[m], y[m], F[m], "skirt", y[m] - yy[m]); f.W[J] = self.pw(f, J)
            for bn, t0, t1 in (("uarm", 0, min(sleeve, 1.0)), ("farm", -.15, sleeve - 1)):
                if t1 <= 0: continue
                t, a, rr = f.limb(bn); last = (sleeve <= 1) == (bn == "uarm"); I = np.nonzero(near & f.is_b(bn + "_l", bn + "_r", *(("hand_l", "hand_r") if bn == "farm" and t1 > .95 else ())) & (t < t1 + .01))[0]
                if not len(I): continue
                ln = np.linalg.norm(self.sk[bn + "_l"][1] - self.sk[bn + "_l"][0]); t, a = t[I], a[I]; m = t < t1 - .015 + .02 * np.sin(a * 3 + seed); I, t, a = I[m], t[m], a[m]; u, v = a * .048, t * ln; F = np.maximum(waves(u + v * .5, v, 14, seed + 9, .8, .6), .9 * waves(v + u * .35, u, 17, seed + 3, .5, .5) * np.exp(-((v - (0 if bn == "farm" else ln)) / .07) ** 2)); open_ = sstep(t1 - .5, t1, t) * last
                h = f.top[I] + th * .9 + amp * (.5 + .5 * open_) * F + .006 * open_ * (1 if sleeve <= 1.2 else .2); self.lay(f, I, f.d[I], h, lambda J, m: paint(f, J, u[m], v[m], F[m], "arm", (t1 - t[m]) * ln if last else np.ones(m.sum())))

    # ------------------------------------------------------------------ garments
    def tunic(self, c, hem=.08, sleeve=.62, amp=.013, bag=.016, flare=.012, th=.005, stripes=None, trim=None, patches=0, seed=0, neck=.064, split=None, skirt=True, belted=True):
        C = self.cloth(c); S = self.cloth(stripes) if stripes else None; T = self.cloth(trim) if trim else None; b = self.b; rg = np.random.default_rng(seed + b.seed); hemy = self.y_knee + hem * self.H; P = [(rg.uniform(-.4, .4), rg.uniform(hemy, self.y_arm - .05), rg.uniform(.018, .030), rg.uniform(.018, .034), rg.uniform(-.5, .5), self.cloth((lambda e, w: [min(235, v * e + w * k) for v, k in zip(C.s["c"], (8, 2, -10))])(rg.choice([.62, .75, 1.2, 1.3]), rg.uniform(-1, 1)))) for _ in range(patches)]

        def paint(f, I, u, v, F, part, e):
            q = self.shade(f, I, F, seed + 11); C.at(f, I, u, v, q); self.fold_lines(f, I, F, seed)
            if part != "arm":
                for pu, pv, hu, hv, an, K in P:                                                # patches, with their stitches
                    du, dv = u - pu, v - pv; a, c_ = du * np.cos(an) + dv * np.sin(an), dv * np.cos(an) - du * np.sin(an); m = (np.abs(a) < hu) & (np.abs(c_) < hv); K.at(f, I[m], u[m], v[m], q[m]); ed = m & ((np.abs(a) > hu - .0065) | (np.abs(c_) > hv - .0065)) & (np.floor((a + c_) / .009) % 2 == 0); f.pal[I[ed]] = b.line
                if S is not None: m = (np.abs(np.abs(u) - .062) < .0095) | (np.abs(np.abs(np.abs(f.th[I]) - np.pi) * .158 - .062) < .0095); S.at(f, I[m], u[m], v[m], q[m])
            m = (e < (.012 if part != "body" else .008)); (T or C).at(f, I[m], u[m], v[m], q[m] * (1 if T else .55))
        self.shirt(paint, hemy, sleeve, th, amp, bag if belted else 0, flare, seed + b.seed % 13, neck, waist=belted, split=split, skirt=skirt)

    def trousers(self, c, to=.97, loose=.6, tie=True, seed=0, th=.004, trim=None):
        """bracae: gathered at waist and ankle, sagging at the knee"""
        C = self.cloth(c); f = self.body; b = self.b; ts, asn, _ = f.limb("shin"); tt, at, _ = f.limb("thigh")
        if f is None: return
        leg = f.is_b("shin_l", "shin_r") | (f.is_b("foot_l", "foot_r") & (to > .9)); I = np.nonzero((f.pal == 0) & (f.d < .05) & (f.is_b("thigh_l", "thigh_r") | f.is_b("pelvis", "abdomen") & (f.y < self.y_waist + .015) | leg & (ts < to)))[0]
        shin = leg[I]; a = np.where(shin, asn[I], at[I]); L = np.linalg.norm(self.sk["shin_l"][1] - self.sk["shin_l"][0]); v = f.y[I]; u = a * np.where(shin, .058, .078); down = np.where(shin, ts[I] * L, -(1 - tt[I]) * L); side = np.where(f.x[I] > 0, 1, 5)
        V = waves(u, v, 11, seed + b.seed % 7, .6, .25); R = waves(v + .35 * np.abs(u) + .01 * side, u, 21, seed + 4, .7, .9); end = to * L; kn = np.exp(-(down / .075) ** 2) * (f.z[I] < .06) + 1.15 * np.exp(-((down - end + .055) / .055) ** 2) * (1 if to > .7 else .4); kn = np.clip(kn, 0, 1); F = V * (1 - kn) + R * kn; hip = sstep(self.y_hip + .06, self.y_hip - .06, v)
        h = th + loose * hip * (.005 + .014 * F * (.55 + .6 * kn) + .009 * kn) + .004 * F
        if tie: h = np.minimum(h, .004 + .22 * np.abs(end - .012 - down) + (down < end - .10) * 1.0)
        M = np.where(hip > .02, f.d[I], f.D[I]); q = self.shade(f, I, F, seed + 21); hi = (down > end - .012)

        def paint(J, m): C.at(f, J, u[m], v[m], q[m]); self.fold_lines(f, J, F[m], seed); f.pal[J[hi[m]]] = C.r[0][0]; f.pal[J[(np.abs(np.abs(a[m]) - 1.6) < .06) & ~shin[m] & (q[m] < .6)]] = C.r[0][0]
        self.lay(f, I, M, h, paint)
        if tie and to > .6: self.ring("shin", (end - .012) / L, .006, [150, 128, 92], .004)

    def ring(self, bn, t0, w, c, th, mat="leather", twist=False, side=None):
        """a cord or band tied round a limb"""
        R = self.b.ramp(f"band{c[0]}{c[1]}", c, mat, .1, .2)
        for f in self.F:
            t, a, _ = f.limb(bn); L = np.linalg.norm(self.sk[bn + "_l"][1] - self.sk[bn + "_l"][0]); I = np.nonzero((f.pal == 0) & (np.abs(t - t0) * L < w) & f.is_b(bn + "_l", bn + "_r") & (f.d < .05) & ((f.x > 0) if side == "l" else (f.x < 0) if side == "r" else True))[0]
            if len(I): e = np.sqrt(np.clip(1 - ((t[I] - t0) * L / w) ** 2, .1, 1)); self.lay(f, I, f.d[I], f.top[I] + th * e, lambda J, m: f.put(J, R, .006, 5))

    def wraps(self, c, t0=.12, t1=1.0, bn="shin", w=.046, th=.003):
        """strips of cloth wound round shin or forearm, each turn lying on the last"""
        C = self.cloth(c); b = self.b
        for f in self.F:
            t, a, _ = f.limb(bn); L = np.linalg.norm(self.sk[bn + "_l"][1] - self.sk[bn + "_l"][0]); I = np.nonzero((f.pal == 0) & (f.d < .045) & (f.is_b(bn + "_l", bn + "_r") | f.is_b("foot_l", "foot_r") * (bn == "shin") | f.is_b("hand_l", "hand_r") * (bn == "farm")) & (t > t0) & (t < t1))[0]
            if not len(I): continue
            d = t[I] * L; lane = ((d + a[I] * .013 * np.sign(f.x[I]) + .010 * noise(f.P[I], .05, 4)) / w) % 1; q = .35 + .5 * lane + .2 * patch(f.P[I], .01, 7); h = np.minimum(f.top[I], .012) + th + .0048 * (1 - lane) ** .6

            def paint(J, m): C.at(f, J, a[J * 0 + np.arange(len(J))] * 0 + a[J] * .05, d[m], q[m]); f.pal[J[(lane[m] > .88)]] = b.line if w > .03 else C.r[0][0]
            self.lay(f, I, f.d[I], h, paint)

    def shoes(self, c=LEA, kind="boot", height=.22, sock=None, laces=True):
        b = self.b; f = self.body; R = b.ramp(f"shoe{c[0]}", c, "leather", .12, .24); D = b.ramp(f"sole{c[0]}", [v * .45 for v in c], "leather", .05, .2, 2)
        if f is None: return
        t, a, _ = f.limb("shin"); foot = f.is_b("foot_l", "foot_r"); L = np.linalg.norm(self.sk["shin_l"][1] - self.sk["shin_l"][0]); up = (1 - t) * L; cx = np.where(f.x > 0, self.sk["foot_l"][0][0], self.sk["foot_r"][0][0]); ankle = self.sk["foot_l"][0]
        if sock: S = self.cloth(sock); I = np.nonzero((f.pal == 0) & (foot | f.is_b("shin_l", "shin_r") & (up < height + .035)) & (f.d < .03))[0]; F = waves(up[I], a[I] * .05, 40, 3, .3); self.lay(f, I, f.d[I], .005 + .004 * F, lambda J, m: S.at(f, J, a[J] * .05, up[J], .3 + .5 * F[m]))
        I = np.nonzero((f.pal == 0) & (foot | f.is_b("shin_l", "shin_r") & (up < height + .012 * np.sin(a * 2))) & (f.d < .035))[0]; lift = up[I]; z = f.z[I] - ankle[2]; inst = foot[I] & (z > .02) & (f.y[I] > .045); w = np.abs(f.x[I] - cx[I]); r = lift / max(height, .01)
        if kind == "sandal":                                                                # strips cut from one piece of hide, foot showing between
            s = np.where(inst, z, lift); on = ((s / .021) % 1 < .52) | (w < .007) & (f.z[I] > 0) | (f.y[I] < .028) | (foot[I] & (z < -.015) & (f.y[I] < .075)) & (np.abs(z + .05) < .035); on &= ~(foot[I] & (z > .115) & (f.y[I] > .026)); I = I[on]; lift, z, inst, w, r = (q[on] for q in (lift, z, inst, w, r))
        fold = waves(lift, a[I] * .05, 30, 5, .5) * (~foot[I]); h = f.top[I] + .0052 + .004 * fold * (kind in ("boot", "hide")) + .003 * (np.abs(r - .97) < .06) * (kind == "boot")

        def paint(J, m):
            f.put(J, R, .010, 70, .12 * (fold[m] - .4)); l, zz, ww, ii = lift[m], z[m], w[m], inst[m]
            if laces and kind in ("boot", "shoe"): seam = ((ww < .0035) & (f.z[J] > ankle[2]) & (ii | (l < height))); f.pal[J[seam]] = b.line; s = np.where(ii, .16 - zz, .10 + l); x = (np.abs(((s + ww * .8) / .024) % 1 - .5) < .13) & (ww < .017) & (f.z[J] > ankle[2] + .01); f.pal[J[x]] = R[3]
            if kind == "hide": x = (np.abs(((l + .5 * a[J] * .05) / .045) % 1 - .5) < .09) | (np.abs(((l - .5 * a[J] * .05) / .045) % 1 - .5) < .09); f.pal[J[x & ~foot[J]]] = D[0]
        self.lay(f, I, f.d[I], h, paint); J = np.nonzero((f.pal == 0) & foot & (f.y < .017) & (f.d < .0145))[0]; f.pal[J] = D[(hash3(*f.i[J].T, 3) * 2).astype(int)]
        q = np.nonzero(foot & (f.y < .006) & (f.pal > 0) & (hash3(*(f.i // 3).T, 8) > .55))[0]; f.pal[q] = b.ramp("hobnail", IRON, "iron", .4, .2, 2)[0] if kind != "hide" else D[0]

    # ---- metal
    def rings(self, f, I, u, v, F, bias=0.0):
        """woven rings: alternate rows lean opposite ways; rust gathers low and in the folds"""
        R = self.R_mail; a = np.floor(v / f.v).astype(int); c = np.floor(u / f.v + .5 * (a % 2)).astype(int); q = 1 + (c % 2) + (a % 3 == 0) * -1 + (F > .62) + (patch(f.P[I], .028, 80) > .74) - (noise(f.P[I], .05, 81) > .68) + bias; f.pal[I] = R[np.clip(q, 0, 4).astype(int)]; ru = noise(f.P[I], .022, 83) + .12 * (F < .3) + .30 * hash3(*f.i[I].T, 4) > 1.12 - self.rust * .22; f.pal[I[ru]] = self.R_rust[(c[ru] + a[ru]) % 2]
        gap = (a % 2 == 0) & (c % 2 == 0) & (patch(f.P[I], .020, 85) + .35 * (F < .3) > .30); f.pal[I[gap]] = self.R_gap[(hash3(*f.i[I[gap]].T, 6) * 2).astype(int)]          # the holes between the rings: not metal, or the game would draw them as bright as the rings

    def mail(self, hem=.20, sleeve=.62, c=[74, 74, 73], doubled=True, patches=1, dags=True, rust=.3, seed=0, trim=LEA, amp=.005, bag=.013):
        b = self.b; self.R_mail = b.ramp("mail", c, "mail", .55, .36, 5); self.R_gap = b.ramp("mailgap", [72, 68, 64], "leather", .1, .18, 2); self.R_rust = b.ramp("mailrust", [80, 68, 60], "mail", .15, .3, 2); self.rust = rust; T = b.ramp(f"trim{trim[0]}", trim, "leather", .1, .22); hemy = self.y_knee + hem * self.H; rg = np.random.default_rng(seed + b.seed + 40); P = [(rg.uniform(-.25, .25), rg.uniform(self.y_waist + .06, self.y_arm - .06), rg.uniform(.012, .020)) for _ in range(patches)]; Br = b.ramp("mailbronze", [150, 128, 88], "mail", .5, .3)

        def paint(f, I, u, v, F, part, e):
            self.rings(f, I, u, v, F)
            for pu, pv, r in P if part == "body" else []: m = np.hypot(u - pu, (v - pv) * .8) < r * (.8 + .5 * noise(f.P[I], .012, 7)); f.pal[I[m]] = Br[((np.floor(u[m] / f.v) + np.floor(v[m] / f.v)) % 2 + 1).astype(int)]
            if part == "body": m = e < .012; f.pal[I[m]] = T[1 + (hash3(*f.i[I[m]].T, 2) * 2).astype(int)]
            elif part == "arm": f.pal[I[e < .008]] = self.R_mail[0]
            elif dags: tooth = .020 * np.abs(2 * ((u / .036) % 1) - 1); f.pal[I[e < tooth]] = 0
        self.shirt(paint, hemy, sleeve, .0075, amp, bag, .018, seed + 3, .062, hemwave=.004, k=6, sheet=.0095)
        if doubled:                                                                          # the second thickness over the shoulders, hooked at the breast
            top = self.y_neck - .015
            for f in self.F[:2]:
                fr = f.z > .01; lo = np.where(fr, self.y_arm - .055, self.y_arm - .10); wide = np.where(fr, (f.ax > .040) & (f.ax < .118), f.ax < .150) | (f.y > self.y_arm + .055) & (f.ax < .15); I = np.nonzero((f.pal == 0) & (~f.arm | (f.limb("uarm")[0] < .16) & f.is_b("uarm_l", "uarm_r") | (f.bone == 3) & (f.y < self.y_neck)) & (f.D < .06) & (f.y > lo) & wide)[0]; r = self.rho(f, I); I = I[r > .066]; r = r[r > .066]
                y, ax = f.y[I], f.ax[I]; ed = (y < lo[I] + .0062) | np.where(fr[I], (ax < .046) & (y < self.y_arm + .05) | (ax > .1125), ax > .1445)

                def pt(J, m): self.rings(f, J, f.s[J], f.y[J], np.full(len(J), .5)); f.put(J[ed[m]], T, .008, 6, .1)
                self.lay(f, I, f.D[I], f.top[I] + .0062, pt)
            for x in (-.079, .079): self.boss([x, self.y_arm - .035, None], .009, BRASS)
            self.bar([-.079, self.y_arm - .035], [.079, self.y_arm - .035], .0055, BRASS)

    def front(self, x, y, f=None):
        """the outermost dressed point on the chest at (x, y)"""
        f = self.body if y < self.b.ycut else self.head; I = f.box([x - .006, y - .006, -.02], [x + .006, y + .006, .4]); I = I[f.pal[I] > 0]; return np.array([x, y, f.z[I].max() if len(I) else .1])

    def boss(self, p, r, c, mat="bronze", flat=.6, back=False):
        """a stud, disc or brooch lying on the chest"""
        q = np.array([p[0], p[1], 0.0]) if p[2] is None else np.array(p, float); q = self.front(q[0], q[1]) if p[2] is None else q; R = self.b.ramp(f"boss{c[0]}{c[2]}", c, mat, .7, .28)
        for f in self.F[:2]:
            I = f.box(q - r - .01, q + r + .01); d = f.P[I] - q.astype(np.float32); m = ((d / [r, r, max(r * flat, f.v * 1.3)]) ** 2).sum(1) < 1; J = I[m & (f.pal[I] == 0)]; f.put(J, R, .006, 3, .1); f.W[J] = self.b.wv(chest=1)

    def bar(self, a, b, r, c):
        n = 24; R = self.b.ramp(f"boss{c[0]}{c[2]}", c, "bronze", .7, .28); p = np.array([self.front(x, y) for x, y in zip(np.linspace(a[0], b[0], n), np.linspace(a[1], b[1], n))]); p[:, 2] = np.maximum(p[:, 2], p[:, 2].max() - .014)
        for f in self.F[:2]: self.b._stamp(f, p, np.full(n, max(r, f.v)), np.linspace(0, 1, n), .6, R, self.b.wv(chest=1), False, False)

    def scale(self, hem=.20, sleeve=.5, c=[112, 106, 92], c2=None, sz=.031, seed=0, amp=.004, split=None, trim=LEA, rust=.2):
        """rows of small plates wired to cloth, each row over the next"""
        b = self.b; A = [b.ramp("scale0", c, "plate", .45, .34, 5), b.ramp("scale1", c2 or [v * .82 for v in c], "bronze" if c2 else "plate", .4, .3, 5)]; T = b.ramp(f"trim{trim[0]}", trim, "leather", .1, .22); hemy = self.y_knee + hem * self.H

        def paint(f, I, u, v, F, part, e):
            row = np.floor(v / sz); w = sz * .78; cu = u / w + .5 * (row % 2); col = np.floor(cu); y = (v / sz) % 1; x = np.abs(cu % 1 - .5); r = hash3(row.astype(int), col.astype(int), row.astype(int) * 0, seed + 3); kind = (row % 3 == 1).astype(int) if c2 else (r > .88).astype(int); q = .50 + .18 * (y < .4) + .22 * (r * 3 % 1 - .5) + .16 * (F - .4); f.pal[I] = np.array(A)[kind, np.clip((q * 5).astype(int), 0, 4)]; gone = r < .012; f.pal[I[gone]] = T[0]
            f.pal[I[(y < .2) & (x < .40)]] = A[0][3]; sh = (y > .80) | (y < .22) & (x > .36) | (x > .43) & (y < .85) & (r > .35); f.pal[I[sh]] = np.array(b.ramp("scalegap", [62, 54, 46], "leather", .1, .2, 2))[(r[sh] * 2).astype(int)]; m = e < (.010 if part != "skirt" else .012); f.pal[I[m]] = T[1 + (hash3(*f.i[I[m]].T, 2) * 2).astype(int)]
        base = Gear.lay

        def lay(f, I, M, h, pt, W=None, sheet=None): h = h + .0035 * (((f.y[I] if f.name != "x" else 0) / sz) % 1 < .5) * ~f.arm[I]; return base(self, f, I, M, h, pt, W, sheet)
        self.lay = lay; self.shirt(paint, hemy, sleeve, .0075, amp, .008, .016, seed + 3, .062, hemwave=.002, k=5, sheet=.0095, split=split); del self.lay

    def segmentata(self, c=[112, 111, 108], rust=.35, seed=0, gone=()):
        """banded armour of the later kind: broad hoops on hidden straps, breast plates, shoulder guards that slide over each other"""
        b = self.b; S = b.ramp("plate", c, "plate", .55, .34, 5); Ru = b.ramp("platerust", [86, 64, 52], "plate", .15, .3, 3); Br = b.ramp("brass", BRASS, "bronze", .7, .26); lea = self.leather; w = self.y_waist - .035; top = self.y_chest + .175 * self.H; hh = .036

        def metal(f, J, lit, s): q = .40 + .30 * lit + .26 * (noise(f.P[J] * [.35, 1, .35], .02, s) - .3) + .18 * patch(f.P[J], .02, s + 1); f.pal[J] = S[np.clip((q * 5).astype(int), 0, 4)]; ru = noise(f.P[J], .03, s + 2) + .30 * (lit < .15) + .15 * (hash3(*f.i[J].T, 5) - .5) > .97 - rust * .3; f.put(J[ru], Ru, .008, s + 3)
        for f in self.F[:2]:
            I = np.nonzero((f.pal == 0) & ~f.arm & (f.y > w) & (f.y < top) & (f.D < .07))[0]
            if len(I):
                y, s = f.y[I], f.s[I]; k = (y - w) / hh; fr = k % 1; sag = np.where(f.z[I] > 0, .0, .0); h = f.top[I] + .0072 + .0056 * (fr < .52); ax = np.abs(np.abs(s) - 0); back = np.abs(np.abs(s) - .158 * np.pi)

                def pt(J, m):
                    metal(f, J, (fr[m] < .52) * .9 + .2 * (fr[m] > .3), 90); f.pal[J[(fr[m] > .84)]] = b.line; e = np.minimum(ax[m], back[m] + .004); f.pal[J[e < .0032]] = b.line; lp = (np.abs(e - .017) < .0065) & (np.abs(fr[m] - .38) < .17); f.put(J[lp], Br, .005, 91); lace = (e < .014) & (np.abs(fr[m] - .38) < .09); f.pal[J[lace]] = lea[2]
                self.lay(f, I, f.D[I], h, pt)
            I = np.nonzero((f.pal == 0) & (~f.arm | (f.bone == 3) & (f.y < self.y_neck + .01)) & (f.y >= top) & (f.D < .06))[0]; r = self.rho(f, I); m = (r > .070) | (f.y[I] < self.y_neck - .07); I, r = I[m], r[m]
            if len(I):                                                                    # breast and collar plates
                ax, y = f.ax[I], f.y[I]; hi = y > top + .050

                def pt(J, m): metal(f, J, .35 + .3 * hi[m], 96); q = r[m]; f.pal[J[(ax[m] < .0032) | (np.abs(y[m] - top - .050) < .003) | (np.abs(ax[m] - .112) < .003) | (q < .0755)]] = b.line; f.put(J[(np.abs(ax[m] - .055) < .015) & (np.abs(y[m] - top - .050) < .015)], Br, .006, 93); f.pal[J[(np.abs(ax[m] - .055) < .0032) & (np.abs(y[m] - top - .050) < .015)]] = b.line; f.put(J[(np.abs(ax[m] - .018) < .008) & (np.abs(y[m] - top - .022) < .008)], Br, .005, 92)
                self.lay(f, I, f.D[I], f.top[I] + .0075 + .003 * hi, pt)
            t, a, _ = f.limb("uarm"); arm = f.is_b("uarm_l", "uarm_r"); out = f.N[:, 1] + .75 * np.sign(f.x) * f.N[:, 0]; s = np.where(arm, .135 + t * .27, f.ax - .066); I = np.nonzero((f.pal == 0) & (arm | (~f.arm | (f.bone == 3)) & (f.y > top + .05) & (f.ax > .072)) & (s < .30) & (out > .12) & (f.d < .06))[0]; r = self.rho(f, I); I = I[r > .072]
            if len(I):
                s, o = s[I], out[I]; fr = (s / .043) % 1; zc = self.sk["uarm_l"][0][2]

                def pt(J, m): metal(f, J, (fr[m] > .5) * .9, 99); f.pal[J[(fr[m] < .13) | (o[m] < .19)]] = b.line; f.put(J[(np.abs(f.z[J] - zc) < .010) & (np.abs(fr[m] - .72) < .16)], Br, .005, 95); f.pal[J[(np.abs(np.abs(f.z[J] - zc) - .045) < .004) & (np.abs(fr[m] - .72) < .09)]] = lea[0]
                self.lay(f, I, f.d[I], f.top[I] + .0085 + .0065 * (fr > .42), pt)

    def greaves(self, c=[96, 94, 92], mat="plate"):
        b = self.b; R = b.ramp("greave", c, mat, .5, .3, 5); f = self.body; t, a, _ = f.limb("shin"); I = np.nonzero((f.pal == 0) & f.is_b("shin_l", "shin_r", "thigh_l", "thigh_r") & (t > -.10) & (t < .90) & (np.abs(a) < 1.9) & (f.d < .05))[0]; t, a = t[I], a[I]; kn = np.exp(-((t + .01) / .06) ** 2)

        def pt(J, m): f.put(J, R, .02, 60, .15 * (np.abs(a[m]) < .2) if False else 0); f.pal[J[(np.abs(a[m]) < .09)]] = R[4]; f.pal[J[(np.abs(a[m]) > 1.78) | (np.abs(t[m] - .09) < .012) | (t[m] > .885)]] = b.line; f.pal[J[(np.abs(np.abs(a[m]) - .55 - .3 * np.sin(t[m] * 9)) < .08) & (t[m] > .15)]] = R[0]
        self.lay(f, I, f.d[I], f.top[I] + .007 + .012 * kn * (np.abs(a) < .9) + .004 * (np.abs(a) < .12), pt)
        for q in (.25, .72): self.ring("shin", q, .007, LEA, .004)

    # ---- belts, straps and what hangs from them
    def belt(self, c=LEA, metal=BRASS, y=0.0, w=.048, th=.006, plates=True, buckle="ring", apron=0, tail=True, seed=0, mat="leather"):
        b = self.b; R = b.ramp(f"belt{c[0]}{c[1]}", c, mat, .15, .24); M = b.ramp(f"bronze{metal[0]}", metal, "bronze", .7, .28); f = self.body; y0 = self.y_waist + y
        if f is None: return
        I = np.nonzero((f.pal == 0) & ~f.arm & (np.abs(f.y - y0 - .010 * np.cos(f.th) * -1) < w / 2) & (f.D < .07))[0]; v = f.y[I] - y0 + .010 * np.cos(f.th[I]); s = f.s[I]; lane = (s / .062) % 1; pl = (np.abs(lane - .5) < .27) & (np.abs(v) < w * .36) if plates else np.zeros(len(I), bool); tp = np.minimum(f.top[I], np.percentile(f.top[I], 60) + .004); h = tp + th + .003 * pl

        def pt(J, m): f.put(J, R, .010, 72, .05); f.pal[J[np.abs(np.abs(v[m]) - w / 2 + .003) < .0032]] = R[0]; q = pl[m]; f.put(J[q], M, .008, 73, .08); f.pal[J[q & (np.abs(lane[m] - .5) < .07) & (np.abs(v[m]) < w * .2)]] = b.line; f.W[J] = b.wv(pelvis=.6, abdomen=.4)
        self.lay(f, I, f.D[I], h, pt); wt = b.wv(pelvis=.6, abdomen=.4); p = self.front(.012, y0 + .008)
        if buckle == "ring": t = np.linspace(0, 6.28, 30); b._stamp(f, p + np.stack([np.cos(t) * .021, np.sin(t) * .021, t * 0 + .003], 1), np.full(30, .0062), t / 6.28, .7, M, wt, True, False)
        elif buckle == "plate": self.block(p + [0, 0, .001], [.024, w * .52, .005], M, wt, th=0, over=True)
        if tail: q = self.front(-.030, y0 - .03); self.strap([q + [0, .03, .004], q + [-.006, -.04, .016], q + [-.012, -.12 - .03 * self.H, .020]], .0085, R, self.pw, tip=M)
        for k in range(apron): x = (k - (apron - 1) / 2) * .024; q = self.front(x, y0 - .03); self.strap([q + [0, .02, .006], q + [x * .1, -.08, .024], q + [x * .15, -.21, .030]], .0085, R, self.pw, studs=M, tip=M)

    def strap(self, pts, hw, ramp, W, studs=None, tip=None, th=.004, f=None):
        """a flat strap hanging through points, facing outward"""
        f = f or self.body; pts = np.array(pts, float); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]; n = int(L[-1] / .003) + 2; q = np.linspace(0, L[-1], n); p = np.stack([np.interp(q, L, pts[:, k]) for k in range(3)], 1); I = f.box(p.min(0) - hw - .01, p.max(0) + hw + .01); I = I[f.pal[I] == 0]
        if not len(I): return
        P = f.P[I]; k = np.abs(P[:, 1:2] - p[None, :, 1]).argmin(1); d = P - p[k]; m = (np.abs(d[:, 0]) < hw) & (np.abs(d[:, 2]) < th) & (P[:, 1] > p[-1, 1] - .003) & (P[:, 1] < p[0, 1] + .003); J, k, d = I[m], k[m], d[m]; f.put(J, ramp, .01, 75); f.pal[J[np.abs(np.abs(d[:, 0]) - hw + .002) < .002]] = ramp[0]
        if studs is not None: f.put(J[(q[k] / .026) % 1 < .42], studs, .006, 76, .1)
        if tip is not None: f.put(J[q[k] > L[-1] - .022], tip, .006, 77, .1)
        f.hung[J] = True; f.W[J] = W(f, J) if callable(W) else W

    def block(self, c, half, ramp, W, X=(1, 0, 0), Y=(0, 1, 0), r=.004, paint=None, over=False, th=0, fields=None, taper=0.0):
        """a rounded box standing anywhere: sheaths, pouches, buckles. paint(f, I, local) may recolour"""
        Y = unit(np.array(Y, float)); X = np.array(X, float); X = unit(X - Y * X.dot(Y)); Z = np.cross(X, Y); A = np.stack([X, Y, Z], 1).astype(np.float32); half = np.array(half, float); R = np.linalg.norm(half) + .01
        for f in fields or self.F[:2]:
            I = f.box(np.array(c) - R, np.array(c) + R); I = I if over else I[f.pal[I] == 0]
            if not len(I): continue
            q = (f.P[I] - np.array(c, np.float32)) @ A; hh = np.maximum(half, f.v * .75)[None] * np.stack([1 + taper * q[:, 1] / half[1], np.ones(len(q)), np.ones(len(q))], 1); d = np.abs(q) - hh + r; s = np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(1), 0) - r; m = s < 0; J = I[m]; f.put(J, ramp, .012, 31, 0)
            if paint: paint(f, J, q[m] / half)
            f.W[J] = W(f, J) if callable(W) else W; f.hung[J] = True

    def sheath(self, kind="spatha", side=1, c=[98, 62, 42], metal=BRASS, th=None, hilt=None):
        """an empty scabbard at the hip: the sword is in the hand"""
        b = self.b; L, w = dict(spatha=(.36, .026), gladius=(.27, .030), long=(.38, .024), knife=(.11, .017), pugio=(.13, .030))[kind]; an = (1.45 if kind != "pugio" else .75) * side if th is None else th; y = self.y_waist - .02 - (.02 if kind in ("knife", "pugio") else L * .55); p = self.shell_at(an, y, .034); Y = np.array([-.10 * side, 1, .30 if L > .2 else .1]); X = np.array([np.cos(an), 0, -np.sin(an)]); R = b.ramp(f"sheath{c[0]}", c, "leather", .1, .24); M = b.ramp(f"bronze{metal[0]}", metal, "bronze", .7, .28)

        def pt(f, J, q): y = q[:, 1]; f.pal[J[(np.abs(q[:, 0]) < .12) & (np.abs(y) < .75)]] = R[0]; m = (y > .90) | (y < -.86) | (np.abs(y - .55) < .035) | (np.abs(np.abs(q[:, 0]) - .95) < .14) & (y < -.55); f.put(J[m], M, .006, 32, .1)
        side_b = "thigh_l" if side > 0 else "thigh_r"; self.block(p, [w, L, .0095], R, b.wv(pelvis=.6, **{side_b: .4}), X, Y, paint=pt, taper=.10)
        if hilt: H = b.ramp("hilt", hilt, "horn", .2, .24); top = p + unit(Y) * (L + .045); self.block(top, [.012, .045, .011], H, b.wv(pelvis=.6, **{side_b: .4}), X, Y); self.block(top + unit(Y) * .045, [.022, .009, .012], M, b.wv(pelvis=.6, **{side_b: .4}), X, Y)

    def pouch(self, th=2.2, y=-.05, size=(.036, .040, .016), c=[112, 76, 48], flap=True):
        b = self.b; p = self.shell_at(th, self.y_waist + y, .030); R = b.ramp(f"pouch{c[0]}{c[2]}", c, "leather", .1, .24)
        def pt(f, J, q): f.pal[J[(np.abs(q[:, 1] - .05 - .3 * q[:, 0] ** 2) < .09) & (np.abs(q[:, 0]) < .97)]] = b.line if flap else R[0]; f.pal[J[(np.hypot(q[:, 0], (q[:, 1] + .1) * 1.0) < .2)]] = b.ramp(f"bronze{BRASS[0]}", BRASS, "bronze", .7, .28)[2]
        self.block(p, size, R, b.wv(pelvis=.85, abdomen=.15), [np.cos(th), 0, -np.sin(th)], [0, 1, 0], r=.012, paint=pt, taper=-.12)

    def sash(self, side=1, w=.030, c=LEA, th=.005, turns=1, gap=.0, rope=False, disc=None, y=0.0, mat="leather"):
        """a strap or coil worn over one shoulder and under the other arm. side: the shoulder it lies on (1 = left)"""
        b = self.b; R = b.ramp(f"sash{c[0]}{c[1]}", c, mat, .1, .26, 5); S = np.array([side * .098, self.y_neck - .02]); H = np.array([-side * .165, self.y_waist + .02 + y]); d = unit(S - H); n = np.array([d[1], -d[0]])
        for k in range(turns):
            for f in self.F[:2]:
                q = (f.x - S[0]) * n[0] + (f.y - S[1]) * n[1] - (k - (turns - 1) / 2) * gap; I = np.nonzero((f.pal == 0) & (np.abs(q) < w / 2) & (~f.arm | (f.bone == 3) & (f.y < self.y_neck) | f.is_b("uarm_l", "uarm_r") & (f.limb("uarm")[0] < .10) & (f.y > S[1] - .08)) & (f.D < .09) & (f.y > self.y_waist - .1))[0]; I = I[self.rho(f, I) > .062]; e = q[I] / (w / 2); al = f.y[I] * 1.0 + f.z[I] * .7
                h = f.top[I] + (w / 2 * np.sqrt(np.clip(1 - e * e, 0, 1)) + .003 if rope else th)

                def pt(J, m):
                    if rope: tw = ((al[m] + e[m] * .008) / .016) % 1; f.pal[J] = R[np.clip((1 + 3.2 * tw).astype(int), 0, 4)]
                    else: f.put(J, R, .010, 33); f.pal[J[np.abs(np.abs(e[m]) - .86) < .14]] = R[0]
                    f.W[J] = np.where((f.y[J] > self.y_chest + .06)[:, None], b.wv(chest=1), b.wv(chest=.5, abdomen=.5))
                self.lay(f, I, f.D[I], h, pt)
        if disc: self.boss([S[0] * .3 + H[0] * .3, S[1] * .5 + H[1] * .5, None], .021, disc)

    def phalerae(self, c=BRASS, c2=[150, 150, 146], n=(2, 3)):
        """decorations on a harness of straps, for a man who has been noticed"""
        y0 = self.y_chest + .015; X = [(i - (n[0] - 1) / 2) * .085 for i in range(n[0])]; Y = [y0 + .068 * j for j in range(n[1])]
        for x in X: self.sash_line([x, Y[0] - .05], [x, Y[-1] + .055])
        for y in Y: self.sash_line([X[0] - .06, y], [X[-1] + .06, y])
        for i, x in enumerate(X):
            for j, y in enumerate(Y): k = c if (i + j) % 2 else c2; self.boss([x, y, None], .023, k); self.boss([x, y, None], .010, c2 if k is c else c, flat=1.3)

    def sash_line(self, a, b, r=.0062):
        n = 30; p = np.array([self.front(x, y) for x, y in zip(np.linspace(a[0], b[0], n), np.linspace(a[1], b[1], n))]); [self.b._stamp(f, p, np.full(n, r), np.linspace(0, 1, n), .45, self.leather, self.b.wv(chest=1), False, False) for f in self.F[:2]]

    # ---- cloaks and hoods
    def cloak(self, c, pin="right", hem=.12, brooch=BRZ, trim=None, fringe=False, seed=0, wide=1.0, amp=.020, neckroll=True, fur=None, ragged=0.0, th=.005):
        """a heavy woollen rectangle: gathered at the brooch, over the shoulders, falling free from the shoulder blades"""
        b = self.b; C = self.cloth(c); T = self.cloth(trim) if trim else None; yh = self.y_knee + hem * self.H; ys = self.y_arm + .01; sg = -1 if pin == "right" else 1; BR = np.array([sg * .075, self.y_neck - .055]); out = []
        K = self.dressed(self.body, ~self.body.arm & (self.body.y < ys + .04) & (self.body.ax < .30), ys - .06, self.y_hip - .03) if self.body else None
        for f in self.F[:2]:
            back = np.arctan2(f.x, -(f.z + .012)); s = back * .17; g = np.zeros(f.g.n, bool); g[tuple(f.i[(f.pal > 0) & ~f.hung].T)] = True; e = ndi.gaussian_filter((ndi.distance_transform_edt(~g) * f.v).astype(np.float32), 1.2 * VC / f.v)[tuple(f.i.T)]; M = e
            if f.name == "body": m = ~f.arm & (f.y < ys + .02) & (f.ax < .42); hd = b.hang(f, K, m); k = sstep(ys - .10, ys - .01, f.y); M = np.where(m & (hd < .4), hd * (1 - k) + e * k, e)
            y = f.y; span = np.interp(y, [yh, self.y_hip, ys - .12, ys], [1.45 * wide, 1.40 * wide, 1.35 * wide, 1.62]); hang = ~f.arm & (np.abs(back) < span + .05 * np.sin(y * 31 + seed)) & (y <= ys)
            ut = f.limb("uarm")[0]; sh = (f.y > ys - .02) & (~f.arm | (f.bone == 3) & (f.y < self.y_neck + .03)) | f.is_b("uarm_l", "uarm_r") & (ut < np.where(np.sign(f.x) == sg, .10, .30) + .05 * np.sin(f.z * 60)); fr = f.z > .015
            drop = self.y_arm + .035 - .055 * sstep(-.09, .15, -sg * f.x) - .05 * np.exp(-((-sg * f.x - .02) / .05) ** 2); sh &= ~fr | (f.y > drop)
            I = np.nonzero((hang | sh | ~f.arm & (y <= ys)) & (M < .09) & (y > yh - .04 - ragged) & (f.ax < .42))[0]; r = self.rho(f, I); I = I[(r > .060) | (f.y[I] < ys)]
            if not len(I): continue
            y, r, bk, ss, Mi = f.y[I], self.rho(f, I), back[I], s[I], M[I]; t = np.clip((ys - y) / (ys - yh), 0, 1); dx, dy = f.x[I] - BR[0], y - BR[1]; pol = np.arctan2(dy, dx); Fb = waves(ss * (1 + .25 * t) + .04 * t * np.sin(ss * 9), y, 7.5, seed + 3, .45, .10); Ff = np.abs(np.sin(pol * 7 + 3 * noise(f.P[I], .1, seed))) ** .8; frn = (f.z[I] > .015) & (y > ys - .1); F = np.where(frn, Ff, Fb)
            yy = yh + .012 * np.sin(ss * 26 + seed) + (noise(np.stack([ss, ss * 0, ss * 0], 1), .02, seed) - .5) * (.012 + ragged * 2.2); h = th + .003 + self.rough(f, I) + .010 * sstep(0, .25, t) + (.004 + amp * t ** .5) * F; ins = Mi < h; kk = (self.shell(f, I, ins) | ins & ((y > self.y_hip + .04) | (Mi < .004))) & ((y > yy) | (y > ys - .15)) & (hang | sh)[I] & (f.pal[I] == 0); f.top[I] = np.maximum(f.top[I], .012 * (y > self.y_hip)); J = I[kk]; q = self.shade(f, J, F[kk], seed + 31, .68); C.at(f, J, ss[kk], y[kk], q)
            if T is not None: e = ((np.abs(y - yy) < .020) & (y < ys - .2) | (np.abs(np.abs(bk) - span[I]) < .11) & (y < ys - .03))[kk]; T.at(f, J[e], ss[kk][e], y[kk][e], q[e])
            self.fold_lines(f, J, np.where(t[kk] > .10, F[kk], 1), seed); W = np.zeros((len(J), 16), np.float32); yj = f.y[J]; a = sstep(self.y_chest - .02, self.y_chest + .14, yj); z = sstep(self.y_hip - .02, self.y_waist + .08, yj); low = yj < self.y_waist + .03; W[:, BI["chest"]] = np.where(low, 0, a); W[:, BI["abdomen"]] = np.where(low, z, 1 - a); W[:, BI["pelvis"]] = np.where(low, 1 - z, 0)
            wt = .42 * sstep(0, .30, self.y_hip - yj) * sstep(.0, .10, np.abs(f.x[J])); lg = yj < self.y_hip; W[lg] = 0; W[lg, 0] = 1 - wt[lg]; left = f.x[J] > 0; W[lg & left, BI["thigh_l"]] = wt[lg & left]; W[lg & ~left, BI["thigh_r"]] = wt[lg & ~left]; am = f.arm[J] & (f.bone[J] != 3); W[am] = f.W[J[am]] * .55; W[am, BI["chest"]] += .45; f.W[J] = W
            edge = J[(Mi[kk] > h[kk] - .007)]; out.append((f, edge))
        if neckroll: self.scarf(c, turns=3, r=.0125, C=C, knot=False, seed=seed, low=.012)
        if fur: self.tufts(out, fur, seed)
        if fringe: self.tassels(yh, C, seed)
        if brooch: self.brooch([BR[0], BR[1] + .004], brooch, .020 if pin else .02)

    def tufts(self, out, spec, seed=0, per=.031, ln=.046, down=.9):
        """shaggy hair standing on a surface already laid"""
        b = self.b; c = spec if isinstance(spec, dict) else dict(c=spec); R = b.ramp(f"fur{int(c['c'][0])}{int(c['c'][2])}", c["c"], c.get("m", "fur"), .02, c.get("spread", .42), 6); rg = np.random.default_rng(seed + 5); per, ln = c.get("per", per), c.get("ln", ln)
        for f, J in out:
            if not len(J): continue
            J = J[rg.permutation(len(J))]; k = np.floor(f.P[J] / per).astype(int); _, i = np.unique(k, axis=0, return_index=True); J = J[i]; N = f.N[J]; d = unit(N * .55 + [0, -down, 0] + rg.normal(size=N.shape) * .18); W = f.W[J]
            self._tuft(f, J, d, ln * (.6 + .8 * rg.random(len(J))), R, rg)

    def _tuft(self, f, J, d, L, R, rg):
        n = max(6, int(np.max(L) / .0065)); t = np.linspace(0, 1, n); p = f.P[J][:, None] + d[:, None] * (t[None, :, None] * L[:, None, None]) + np.array([0, -1, 0]) * (t[None, :, None] ** 2 * L[:, None, None] * .35); r = np.maximum((.0180 if not f.fine else .0140) * (1 - .62 * t[None]) * np.ones((len(J), 1)), f.v * .78); tone = rg.random(len(J)) * .55 + .12; q = p.reshape(-1, 3); base = np.repeat(J, n)
        before = f.pal.copy(); self.b._stamp(f, q, r.ravel(), np.tile(t, len(J)), np.repeat(tone, n) + np.tile(t, len(J)) * .25, R, None, False, False); g = np.zeros(f.g.n, np.float32); T = tuple(f.i.T); g[T] = np.isin(f.pal, R); self.close(f, None, R, 2, (f.D > .004) & (ndi.uniform_filter(g, 5)[T] > .22)); new = np.nonzero((before == 0) & (f.pal > 0))[0]
        if len(new): from scipy.spatial import cKDTree; _, i = cKDTree(f.P[J]).query(f.P[new]); f.W[new] = f.W[J[i]]

    def tassels(self, y, C, seed): pass

    def brooch(self, p, c, r=.02):
        """a ring with a pin through it"""
        b = self.b; q = self.front(p[0], p[1]); M = b.ramp(f"boss{c[0]}{c[2]}", c, "bronze", .7, .28); t = np.linspace(.5, 5.8, 36); W = b.wv(chest=1)
        for f in self.F[:2]: b._stamp(f, q + np.stack([np.cos(t) * r, np.sin(t) * r, t * 0 + .002], 1), np.full(36, max(.0045, f.v * .8)), t / 6.28, .6, M, W, True, False); s = np.linspace(-1.5, 1.5, 24)[:, None]; b._stamp(f, q + s * np.array([r * .75, r * .65, 0]) + [0, 0, .005], np.full(24, max(.0032, f.v * .75)), np.linspace(0, 1, 24), .8, M, W, True, False)

    def scarf(self, c, turns=4, r=.0115, C=None, knot=True, seed=0, low=0.0):
        """cloth wound round the neck"""
        b = self.b; C = C or self.cloth(c); R = C.r[0]; n = b.neck; rg = np.random.default_rng(seed + 3); t = np.linspace(0, 6.2832, 90); W = b.wv(chest=.7, head=.3)
        for k in range(turns):
            u = k / max(1, turns - 1); rad = .066 + .012 * (1 - u) + .004 * np.sin(t * 2 + k); y = n[1] - .030 - low + .036 * u - (.030 - .012 * u) * np.cos(t) + .006 * np.sin(t * 3 + rg.random() * 6); p = np.stack([np.sin(t) * rad * 1.10, y, n[2] + .010 + np.cos(t) * rad * 1.02 - .28 * (y - n[1])], 1)
            for f in self.F[:2]:
                before = f.pal.copy(); b._stamp(f, p, np.full(90, r * (1.1 - .15 * u)), np.full(90, .3), .42 + .2 * np.sin(t * 5 + k * 2) + .12 * (k % 2), R, W, False, False); J = np.nonzero((before == 0) & (f.pal > 0))[0]; gr = np.sin(np.arctan2(f.x[J], f.z[J] - n[2]) * 14 + (f.y[J]) * 260 + k) > .86; f.pal[J[gr]] = R[0]
        if knot:
            q = self.front(0.004, n[1] - .062)
            for f in self.F[:2]:
                b._stamp(f, q[None] + [[0, .004, .002]], np.array([.018]), np.array([.2]), .6, R, W, False, False)
                for sx, L in ((-.16, .085), (.22, .11)): s = np.linspace(0, 1, 30)[:, None]; b._stamp(f, q + s * [sx * L, -L, .012] + [0, -.008, .002], .011 + .007 * s[:, 0], s[:, 0], .55 - .2 * np.abs(np.sin(s[:, 0] * 4)), R, b.wv(chest=1), False, False)

    def hood(self, c, up=True, cape=.16, seed=0, trim=None, peak=.02, ragged=0.0, amp=.012, fur=None):
        """a hooded cape to the elbows: the British cucullus"""
        b = self.b; C = self.cloth(c); T = self.cloth(trim) if trim else None; hc, n = b.hc, b.neck; yb = self.y_arm - cape * self.H; ed = []
        for f in self.F[:2]:                                                                 # the cape, over shoulders and upper arms
            ut = f.limb("uarm")[0]; I = np.nonzero((f.pal == 0) & (~f.arm | (f.bone == 3) & (f.y < n[1] + .03) | f.is_b("uarm_l", "uarm_r")) & (f.y > yb - .05 - ragged) & (f.D < .075 + f.top) & (f.ax < .40))[0]; r = self.rho(f, I); I = I[r > .058]; y = f.y[I]; an = np.arctan2(f.x[I], f.z[I] + .01); s = an * .20; t = np.clip((n[1] - y) / (n[1] - yb), 0, 1); F = waves(s, y, 6.5, seed + 2, .5, .25); yy = yb + .012 * np.sin(s * 30 + seed) + (noise(np.stack([s, s * 0, s * 0], 1), .02, seed + 1) - .5) * (.01 + ragged * 2.4); m = y > yy; I, y, s, t, F, yy = I[m], y[m], s[m], t[m], F[m], yy[m]; h = f.top[I] + .006 + amp * (.3 + t) * F
            def pt(J, m): q = self.shade(f, J, F[m], seed + 41, .68); (C.at(f, J, s[m], y[m], q)); e = y[m] < yy[m] + .014; (T or C).at(f, J[e], s[m][e], y[m][e], q[e] * (1 if T else .55)); self.fold_lines(f, J, F[m], seed); am = f.is_b("uarm_l", "uarm_r")[J]; f.W[J[am]] = f.W[J[am]] * .6 + b.wv(chest=.4); ed.append((f, J[f.D[J] > h[m] - .007]))
            self.lay(f, I, f.D[I], h, pt)
        f = self.head
        if up:                                                                                # the hood, stiff with rain, falling to a point behind
            P = f.P; zz, yy = f.z - hc[2], f.y - hc[1]; pt_ = np.exp(-(((yy - .075) / .045) ** 2 + ((zz + .085) / .05) ** 2) - (f.x / .05) ** 2) * peak * 2; sag = .010 * np.abs(np.sin(np.arctan2(f.x, yy + .15) * 7 + zz * 30)); ho = .017 + sag + pt_ + .012 * sstep(0, -.12, yy) ; face = (zz > .058 - .20 * np.clip(-yy - .02, 0, .1)) & (np.hypot(f.x / .072, (yy + .035) / .112) < 1) | (zz > .100) & (yy < .055)
            I = np.nonzero((f.pal == 0) & (f.y > n[1] - .03) & ((f.bone == 3) | (f.y > n[1] + .01)) & (f.ds < ho) & ~face)[0]; rim = np.zeros(len(I), bool); q = np.hypot(f.x[I] / .072, (yy[I] + .035) / .112); rim = (q < 1.17) & (zz[I] > .03); F = sag[I] / .010; m = np.ones(len(I), bool); J = I[m]; C.at(f, J, f.x[J] + zz[J], f.y[J], self.shade(f, J, F[m], 44, .6)); (T or C).at(f, J[rim[m]], f.x[J][rim[m]], f.y[J][rim[m]], (.62 if not T else 1) * self.shade(f, J[rim[m]], None, 45)); f.pal[J[(F[m] < .06) & ~rim[m]]] = b.line; f.pal[J[(np.abs(f.x[J]) < .0025) & (zz[J] < .05)]] = b.line; f.W[J] = np.where((f.y[J] > n[1] + .03)[:, None], b.wv(head=1), b.wv(head=.5, chest=.5)); f.top[I] = ho[I]
        else: self.scarf(c, 4, .016, C, False, seed, .006); t = np.linspace(-1.1, 1.1, 24); [b._stamp(f, np.stack([np.sin(t) * .075, np.full(24, n[1] + .004 - k * .022), n[2] - .062 - .012 * np.cos(t * 1.4) * (1 + k)], 1), np.full(24, .018), np.full(24, .3), .5 - .1 * k, C.r[0], b.wv(chest=.8, head=.2), False, False) for k in range(3)]
        if fur: self.tufts(ed, fur, seed)

    # ---- the head
    def helmet(self, style="gallic", c=None, crest=None, trim=BRASS, wear=.3, cheeks=True, plume=None, dent=False, seed=0):
        """gallic: iron, eyebrows embossed, sloping neck guard. bars: the newer deep kind with crossed bars. cone: pointed, archers'. cavalry: embossed hair, small guard"""
        b = self.b; f = self.head
        if f is None: return
        ey, hc = b.ey, b.hc; ds = f.ds; M = b.ramp("helm", c or [116, 114, 110], "plate" if (c or [0, 0, 1])[2] > 90 else "bronze", .65, .30, 5); Br = b.ramp(f"bronze{trim[0]}", trim, "bronze", .7, .28); Ru = b.ramp("helmrust", [84, 64, 52], "plate", .1, .3, 2); lea = self.leather; zz = f.z - hc[2]; a = np.arctan2(f.x, zz); y = f.y; W = b.wv(head=1)
        deep = style in ("bars",); back = sstep(.02, -.06, zz); rim = ey + .030 - (.050 if not deep else .088) * back; f.pal[(y > rim - .006) & (f.d > 0) & (ds < .032) & (f.bone == 3)] = 0
        cone = np.zeros(len(y)) if style != "cone" else np.clip(y - ey - .055, 0, 1) * 0; H0 = .0135; hy = y - rim

        def metal(J, bias=0.0): f.put(J, M, .016, 110, bias, .035); ru = noise(f.P[J], .022, 115) + .12 * (hash3(*f.i[J].T, 5) - .5) > .98 - wear * .25; f.pal[J[ru]] = Ru[(hash3(*f.i[J[ru]].T, 6) * 2).astype(int)]
        bowl = (y > rim) & (ds >= .004) & (ds < H0) & (y > ey - .10)
        if style == "cone":                                                                   # plates riveted into a tall point
            ax_ = np.hypot(f.x, zz + .012); ht = np.interp(y - ey, [.03, .06, .10, .15, .20, .235], [.108, .106, .090, .055, .020, .006]) + .004; sh = (y > ey + .034) & (ax_ * (1 - .10 * np.abs(np.cos(a))) < ht) & (ds > .004) & (y < ey + .24); bowl = (bowl & (y < ey + .075)) | sh
        metal(np.nonzero(bowl & (f.pal == 0) | bowl)[0], .06); f.put(np.nonzero((y > rim) & (f.d > -.001) & (ds < .004) & (f.pal == 0))[0], lea, .01, 111); over = (ds >= H0) & (y > rim)
        def raise_(m, h, R, bias=.1, edge=True):
            J = np.nonzero(m & (ds >= H0 - .003) & (ds < H0 + h) & (f.pal * 0 == 0))[0]; f.put(J, R, .008, 112, bias)
        if style in ("gallic", "bars"):
            raise_((y > rim) & (hy < .010), .003, Br); f.pal[(ds >= H0 - .002) & (ds < H0 + .001) & (np.abs(hy - .0118) < .0016) & (y > rim)] = b.line
        if style == "gallic":
            for k in range(3): f.pal[bowl & (ds > H0 - .0035) & (zz < -.02) & (np.abs(hy - .020 - k * .009) < .0018)] = b.line
            br = np.abs(hy - .034 - .012 * np.cos((np.abs(a) - .45) * 3.2)) ; raise_((np.abs(np.abs(a) - .45) < .42) & (br < .0042) & (y > rim), .0035, M, .25); f.pal[(np.abs(np.abs(a) - .45) < .40) & (np.abs(hy - .026 - .012 * np.cos((np.abs(a) - .45) * 3.2)) < .0016) & bowl & (ds > H0 - .0035)] = b.line      # the pair of brows beaten into the front
        if style == "cavalry":                                                                # beaten to look like a head of curled hair
            cu = np.sin(a * 13 + 4 * np.sin((y - ey) * 42)) * np.sin((y - ey) * 105 + 2 * np.sin(a * 6)); raise_((y > rim + .012) & (cu > .05), .003, M, .2); f.pal[bowl & (ds > H0 - .0035) & (np.abs(cu) < .10) & (y > rim + .012)] = b.line; raise_((y > rim) & (hy < .012), .003, Br)
        if style == "cone":
            for k in range(6): m = (np.abs(np.sin((a - k * 1.047) / 1)) * np.hypot(f.x, zz + .012) < .006) & (np.cos(a - k * 1.047) > 0); J = np.nonzero(m & (y > ey + .05) & (y < ey + .238) & (np.abs(np.hypot(f.x, zz + .012) - np.interp(y - ey, [.03, .06, .10, .15, .20, .235], [.108, .106, .090, .055, .020, .006])) < .009) & (ds > .006))[0]; f.put(J, Br, .006, 112, .05)
            raise_((y > rim) & (hy < .018), .004, Br); f.pal[(ds > H0 + .0005) & (ds < H0 + .004) & (hy < .018) & (np.abs((a * 5) % 1 - .5) < .06) & (y > rim)] = b.line
        if style == "bars":                                                                   # two bars crossed over the crown
            for m in ((np.abs(f.x) < .0065), (np.abs(zz + .005) < .0065)): raise_(m & (y > ey + .055), .0062, Br, .15); f.pal[(np.abs(ds - H0) < .0022) & (y > ey + .055) & ((np.abs(np.abs(f.x) - .0085) < .0016) | (np.abs(np.abs(zz + .005) - .0085) < .0016)) & bowl] = b.line
        if style in ("gallic", "bars"):                                                       # brow guard and neck guard
            pk = (np.abs(a) < 1.15) & (np.abs(y - rim - .012 - .25 * np.clip(ds, 0, .03)) < .0045) & (ds > .008) & (ds < (.032 if style == "gallic" else .024) * np.cos(a * .9)); f.put(np.nonzero(pk)[0], Br, .01, 113)
        ng = .050 if style == "gallic" else .046 if deep else .026 if style == "cavalry" else 0
        if ng: slope = rim - .010 - .40 * np.clip(ds, 0, .1); reach = ng * sstep(.02, -.055, zz) + .008; g = (zz < .012) & (ds > .003) & (ds < reach); J = np.nonzero(g & (np.abs(y - slope) < .0062))[0]; metal(J); f.pal[J[(np.abs((ds[J] / .016) % 1 - .5) < .10) & (y[J] > slope[J])]] = b.line; f.put(J[ds[J] > reach[J] - .005], Br, .006, 114); metal(np.nonzero((zz < 0) & (ds > .003) & (ds < .0115) & (y > slope) & (y <= rim) & (f.pal == 0))[0])
        if style == "cone":                                                                   # a curtain of rings to the shoulders
            self.R_mail = b.ramp("mail", [84, 83, 81], "mail", .55, .36, 5); self.R_gap = b.ramp("mailgap", [72, 68, 64], "leather", .1, .18, 2); self.R_rust = b.ramp("mailrust", [80, 68, 60], "mail", .15, .3, 2); self.rust = .3; I = np.nonzero((f.pal == 0) & (y <= rim + .004) & (y > b.neck[1] + .008) & (np.abs(a) > .95) & (f.D < .06) & (ds < .017 + .10 * np.clip(rim - y, 0, .2) + .004 * np.sin(a * 11)) & (ds > .003))[0]; self.rings(f, I, a[I] * .1, y[I], .5 + .5 * np.sin(a[I] * 11)); f.W[I] = b.wv(head=.75, chest=.25)
        if cheeks:
            my = b.mouth[1]; full = 1.0 if deep else 0.0; edge = hc[2] + .064 + .012 * full - .030 * (1 - .6 * full) * np.exp(-((y - my) / .014) ** 2) - .034 * np.exp(-((y - ey) / .017) ** 2) - .3 * np.clip(my - .02 - y, 0, .05); ck = (f.ax > .02) & (f.z > hc[2] - .014 - .012 * full) & (f.z < edge) & (y <= rim + .004) & (y > my - .054) & (f.d > .0005) & (ds < .0125 + .003 * full) & (ds > -.012); J = np.nonzero(ck)[0]; J = J[(f.pal[J] == 0) | np.isin(f.pal[J], b.hair)]; metal(J); e = edge[J]; f.pal[J[(np.abs(f.z[J] - e) < .0030) | (f.z[J] < hc[2] - .010 - .012 * full)]] = M[0]; f.put(J[(np.abs(f.z[J] - e + .0075) < .0026)], Br, .005, 117); f.put(J[(np.hypot(f.z[J] - hc[2] - .022, y[J] - my - .012) < .0075)], Br, .005, 118)
            for sx in (-1, 1): t = np.linspace(0, 1, 20)[:, None]; b._stamp(f, b.chin + [sx * .045, .012, -.030] + t * [-sx * .043, -.024, .010], np.full(20, .0036), t[:, 0], .5, lea, W, False, False)
        if crest: self.crest(crest, f, zz, y - ey, a)
        if plume: self.plume(plume)
        g = (y > ey - .1) & (ds > .003) & (f.pal > 0) & (f.d > .001) & (f.D < .3); f.W[g & (y > b.neck[1] + .05)] = W

    def crest(self, spec, f, zz, y, a):
        """horsehair set in a wooden box. way: fore, across (a centurion's)"""
        b = self.b; s = spec if isinstance(spec, dict) else dict(c=spec); R = b.ramp("crest", s["c"], "hair", .05, .40, 5); Br = b.ramp(f"bronze{BRASS[0]}", BRASS, "bronze", .7, .28); across = s.get("way") == "across"; rg = np.random.default_rng(3); H = s.get("h", .055); th = np.linspace(-1.25, 1.25, 74) if across else np.linspace(-.80, 2.0, 84)
        for w in np.linspace(-.010, .010, 5):
            for q in th:
                d = np.array([np.sin(q), np.cos(q), 0]) if across else np.array([0, np.cos(q), -np.sin(q)]); o = np.array([0, b.ey + .022, b.hc[2] - .004]) + (np.array([0, 0, w]) if across else np.array([w, 0, 0])); r0 = .094 if across else .108; j = rg.normal() * .02; d2 = d + (np.array([j, 0, 0]) if across else np.array([0, 0, j])); t = np.linspace(0, 1, 16)[:, None]; L = H * (1 + .12 * rg.random()) * (1 - .25 * (abs(q) / 1.3) ** 3 if across else 1); b._stamp(f, o + d * r0 + d2 * t * L, np.full(16, .0034), t[:, 0], .30 + .5 * rg.random() + .10 * np.sign(w), R, b.wv(head=1), False, False)
        o = np.array([0, b.ey + .022, b.hc[2] - .004])
        for q in np.linspace(th[0], th[-1], 60): d = np.array([np.sin(q), np.cos(q), 0]) if across else np.array([0, np.cos(q), -np.sin(q)]); e = np.array([0, 0, 1.0]) if across else np.array([1.0, 0, 0]); t = np.linspace(-.010, .010, 8)[:, None]; b._stamp(f, o + d * (.092 if across else .106) + e * t, np.full(8, .0042), np.full(8, .3), .5, Br, b.wv(head=1), False, False)

    def plume(self, spec):
        """side feathers or a falling tail of horsehair"""
        b = self.b; s = spec if isinstance(spec, dict) else dict(c=spec); R = b.ramp("plume", s["c"], "hair", .05, .40, 5); hc = b.hc; rg = np.random.default_rng(4)
        if s.get("way") == "tail": p = np.array([0, b.top + .024, hc[2] - .02]); n = 34; b._stamp(self.head, p + np.linspace(-.03, .004, 12)[:, None] * [0, 1, 0], np.full(12, .009), np.zeros(12), .5, b.ramp(f"bronze{BRASS[0]}", BRASS, "bronze", .7, .28), b.wv(head=1), False, False); b.strands(p + rg.normal(size=(n, 3)) * .004 + [0, .004, 0], rg.normal(size=(n, 3)) * .16 + [0, .75, -.8], .19 + .06 * rg.random(n), .0062, .0034, R, ["head", "body"], 2.4, W=lambda q: np.where((q[:, 1] > self.y_neck)[:, None], b.wv(head=1), b.wv(head=.6, chest=.4)), clear=.8, lift=.016)
        else:
            for sx in (-1, 1): p = np.array([sx * .094, b.ey + .045, hc[2] - .002]); n = 9; b.strands(np.repeat([p], n, 0), np.stack([rg.normal(size=n) * .10 + sx * .18, np.ones(n), rg.normal(size=n) * .22 - .15], 1), .085 + .03 * rg.random(n), .0050, .0034, R, ["head"], 0, wave=.05, W=b.wv(head=1), clear=0)

    def face_iron(self, c=[136, 135, 133]):
        """a cavalry parade mask: a calm metal face with slits, worn into a real fight"""
        b = self.b; f = self.head; M = b.ramp("facemask", c, "plate", .7, .30, 5); Q = f.Q; x, y = np.abs(Q[:, 0]), Q[:, 1]; reg = (Q[:, 2] > .055) & (y > .612) & (y < .775) & (f.bone == 3) & (f.d < .0125) & (f.d > -.001); hole = (((x - .031) / .0125) ** 2 + ((y - .7285) / .0050) ** 2 < 1) | (x < .017) & (np.abs(y - .661) < .0026); f.pal[reg & ~hole & (f.d >= 0)] = 0; J = np.nonzero(reg & ~hole & (f.pal == 0))[0]; f.put(J, M, .014, 120, .08); qx, qy = x[J], y[J]
        # the game draws every bare metal equally bright, so hollows are painted in tarnish, which is not metal
        Ta = b.ramp("tarnish", [66, 62, 54], "leather", .15, .3, 4); bl = lambda a, h, rx, ry: np.exp(-(((qx - a) / rx) ** 2 + ((qy - h) / ry) ** 2)); sh = 1.0 * bl(.031, .7285, .021, .012) + .9 * bl(.0185, .700, .006, .020) + .8 * bl(.0, .680, .016, .005) + .7 * bl(.028, .672, .006, .016) + .9 * bl(0, .661, .026, .0045) + .7 * bl(0, .645, .016, .005) + .8 * bl(.078, .690, .016, .05) + .6 * bl(0, .616, .05, .010) + .5 * (noise(f.P[J], .012, 31) - .5) + .5 * (hash3(*f.i[J].T, 8) - .5); m = sh > .52; f.put(J[m], Ta, .008, 32); ey_ = np.nonzero(((x - .031) / .0125) ** 2 + ((y - .7285) / .0050) ** 2 < 1)[0]; ey_ = ey_[(Q[ey_, 2] > .10) & (f.pal[ey_] > 0)]; f.pal[ey_] = b.line
        f.pal[J[(np.abs(((qx - .031) / .0165) ** 2 + ((qy - .7285) / .0072) ** 2 - 1) < .32)]] = b.line; br = np.abs(qy - .749 - .0055 * np.sin((qx - .01) / .044 * 3.1)); f.pal[J[(br < .0022) & (qx > .010) & (qx < .054)]] = b.line; f.pal[J[(qx > .075) & (np.abs(qy % .010 - .005) < .0014)]] = b.line; f.pal[J[(qy > .765) & (np.sin(qx * 420) * np.sin(qy * 520) > .35)]] = b.line; f.W[J] = b.wv(head=1)

    def cap(self, style="felt", c=[120, 96, 70], trim=None, seed=0):
        """felt cap, pointed soft cap, head-wrap or a tied band"""
        b = self.b; f = self.head
        if f is None: return
        C = self.cloth(c); T = self.cloth(trim) if trim else None; ey, hc, ds = b.ey, b.hc, f.ds; y, zz = f.y, f.z - hc[2]; a = np.arctan2(f.x, zz); W = b.wv(head=1); rim = ey + .040 - .048 * sstep(.03, -.07, zz)
        if style == "band": J = np.nonzero((f.pal == 0) & (np.abs(y - rim - .010 - .003 * np.sin(a * 5)) < .0105) & (ds < .016) & (ds > -.01))[0]; C.at(f, J, a[J] * .09, y[J], self.shade(f, J, np.abs(np.sin(y[J] * 500 + a[J] * 3)), 5)); f.W[J] = W; k = np.array([0, rim.min() + .014, hc[2] - .098]); [b._stamp(f, k + np.linspace(0, 1, 24)[:, None] * [sx * .02, -.07, -.02], np.full(24, .0065), np.linspace(0, 1, 24), .45, C.r[0], W, False, False) for sx in (-1, 1)]; return
        f.pal[(y > rim) & (f.d > 0) & (ds < .025) & (f.bone == 3) & (style != "wrap" or True)] = 0
        if style == "pointed":                                                                # the soft forward-falling cap of the Danube peoples
            t = np.linspace(0, 1, 40); p = np.stack([t * 0, b.top - .035 + .085 * np.sin(t * 2.1) , hc[2] - .03 + .02 * np.cos(t * 3) + .085 * t ** 2], 1); r = .078 * (1 - t) ** .7 + .016; from scipy.spatial import cKDTree; I = f.box([-.12, ey + .02, hc[2] - .16], [.12, b.top + .12, hc[2] + .16]); q = np.linalg.norm(f.P[I][:, None] - p[None], axis=2) - r; on = I[(q.min(1) < 0)]; on = on[(f.d[on] > 0)]; J = np.union1d(on, np.nonzero((y > rim) & (ds < .015) & (f.d > 0))[0])
        elif style == "fur": J = np.nonzero((y > rim) & (ds < .020) & (f.d > 0))[0]
        else: J = np.nonzero((y > rim) & (ds < .0125 + .006 * np.abs(np.sin(a * 4 + y * 60)) * (style != "felt")) & (f.d > 0))[0]
        J = J[f.pal[J] == 0]; F = waves(a[J] * .09 + zz[J] * .3, y[J], 13, seed + 3, .8, .8); C.at(f, J, a[J] * .09, y[J], self.shade(f, J, F, 7, .55)); f.pal[J[(F < .05)]] = C.r[0][0]
        e = J[(y[J] < rim[J] + (.016 if style != "wrap" else .006))]; (T or C).at(f, e, a[e] * .09, y[e], np.full(len(e), .7) if T else np.full(len(e), .25)); f.W[J] = W
        if style == "wrap": self.coil(np.array([0, rim.min() + .02, hc[2] - .10]), .012, .011, C.r[0], W, np.array([0, 0, -1.0])); [b._stamp(f, np.array([0, rim.min() + .012, hc[2] - .10]) + np.linspace(0, 1, 26)[:, None] * [sx * .03, -.09, -.012], np.full(26, .010), np.linspace(0, 1, 26), .5, C.r[0], b.wv(head=.8, chest=.2), False, False) for sx in (-1, 1)]
        if style == "fur": self.tufts([(f, J[ds[J] > .013])], c, seed)

    # ---- marks on skin
    def skin_mask(self, f): b = self.b; return (f.d < .001) & (f.d > -1.9 * f.v) & np.isin(f.pal, np.r_[b.skin, b.red, b.deep])

    @staticmethod
    def spiral(u, v, R, arms=1, turn=1.0, w=.45, phase=0.0, pitch=None):
        r = np.hypot(u, v); p = pitch or R / 2.4; return (((r / p - turn * arms * np.arctan2(v, u) / 6.2832 + phase) % 1) < w) & (r < R)

    def paint(self, on, kind="spiral", c=[46, 66, 92], at=(0, 0), size=.06, side=0, w=.45, n=3, worn=.25, seed=0, dark=False):
        """woad drawn with a finger, or marks pricked in with soot (dark). on: face, chest, back, arm, forearm, leg"""
        b = self.b; Rm = b.ramp("soot" if dark else f"woad{c[2]}", [52, 56, 62] if dark else c, "skin", .04, .16, 3)
        for f in self.F:
            sk = self.skin_mask(f)
            if on == "face":
                if f.name != "head": continue
                I = np.nonzero(sk & (f.Q[:, 2] > .02) & (f.bone == 3))[0]; u, v = f.Q[I, 0], f.Q[I, 1] - .70
                m = {"half": lambda: u > .004 * np.sin(v * 160), "eyes": lambda: np.abs(v - .028 + .010 * np.cos(u * 30)) < .016 + .003 * np.sin(u * 260), "bars": lambda: (np.abs(((u + .10 * v) / .026) % 1 - .5) < .20) & (np.abs(u) > .012) & (v < .02), "tears": lambda: (np.abs(np.abs(u) - .031 - .25 * np.clip(.02 - v, 0, .1)) < .0052) & (v < .020), "brow": lambda: (np.abs(v - .068 - .010 * np.sin(np.abs(u) * 90)) < .0045) | (np.abs(v - .083) < .003) & (np.abs(u) < .04), "scroll": lambda: self.spiral(np.abs(u) - .050, v - .001, .024, w=.5, pitch=.011) | (np.abs(u) < .004) & (v > .055), "chin": lambda: (v < -.045) & (np.abs((u / .011) % 1 - .5) < .24), "dots": lambda: (np.hypot((np.abs(u) / .014) % 1 - .5, ((v) / .014) % 1 - .5) < .30) & (np.abs(u) > .028) & (np.abs(v - .0) < .022), "mask": lambda: v > -.008 + .012 * np.cos(u * 40) + .006 * np.sin(u * 190)}[kind]()
            else:
                bn = {"arm": "uarm", "forearm": "farm", "leg": "shin", "thigh": "thigh"}.get(on)
                if bn: t, a, _ = f.limb(bn); L = np.linalg.norm(self.sk[bn + "_l"][1] - self.sk[bn + "_l"][0]); I = np.nonzero(sk & f.is_b(bn + "_l", bn + "_r") & ((f.x * side > 0) if side else True))[0]; u, v = ((a[I] - at[0] + np.pi) % 6.2832 - np.pi) * .050, (t[I] - at[1]) * L
                else: I = np.nonzero(sk & ~f.arm & (f.y < self.y_neck) & ((f.z > -.01) if on == "chest" else (f.z < .0)))[0]; u, v = f.x[I] * (1 if on == "chest" else -1) - at[0], f.y[I] - self.y_chest - at[1]; u = np.abs(f.x[I]) - at[0] if side == 2 else u
                h = np.hypot(u, v)
                m = {"spiral": lambda: self.spiral(u, v, size, w=w), "triskele": lambda: self.spiral(u, v, size, 3, 1.4, w), "scroll": lambda: self.spiral(u, v - size * .8, size, w=w) | self.spiral(-u, size * .8 + v, size, w=w), "bands": lambda: (np.abs(v) < size) & (((v + .010 * np.sin(u * 60)) / (2 * size / n)) % 1 < w), "chevron": lambda: (np.abs(v) < size) & (((v + np.abs((u / .03) % 2 - 1) * .022) / (2 * size / n)) % 1 < w), "vine": lambda: (np.abs(u - .018 * np.sin(v * 48)) < .0052) & (np.abs(v) < size) | self.spiral(np.abs(u) - .030, ((v + size) % .10) - .05, .020, w=.5, pitch=.010) & (np.abs(v) < size), "hand": lambda: (h < size * .42) | (np.abs(((np.arctan2(v, u)) / .42) % 1 - .5) < .30) & (h < size) & (v > -.01), "beast": lambda: self.beast(u / size, v / size)}[kind]()
            m &= (noise(f.P[I], .014, seed + 50) + .3 * hash3(*f.i[I].T, 51)) > worn * .9 + (.10 if not dark else 0); f.put(I[m], Rm, .008, 52)

    @staticmethod
    def beast(u, v):
        """a running animal in three curved strokes, after the carved and cast beasts of the north"""
        L = lambda pts, r: np.min([np.hypot(u - x, v - y) for x, y in np.stack([np.interp(np.linspace(0, 1, 40), np.linspace(0, 1, len(pts)), [p[k] for p in pts]) for k in (0, 1)], 1)], 0) < r
        return L([(-.9, .25), (-.4, .42), (.2, .30), (.62, .55), (.95, .35)], .10) | L([(-.55, .35), (-.62, -.1), (-.85, -.5)], .075) | L([(-.35, .35), (-.25, -.15), (-.45, -.55)], .07) | L([(.35, .36), (.55, -.05), (.95, -.25)], .075) | L([(.2, .32), (.25, -.15), (.6, -.5)], .07) | L([(-.9, .25), (-1.05, .6), (-.8, .8), (-.6, .62)], .06)

    def scar(self, pts, on="face", w=.0022):
        """an old cut, given on the rest body"""
        b = self.b; pts = np.array(pts, float); P = b.ramp("scar", np.array(b.spec.get("skin")) * (1.08, .90, .88), "skin", .1, .1, 2)
        for f in self.F[:2]:
            I = np.nonzero(self.skin_mask(f) & (f.bone == 3 if on == "face" else ~f.arm) & (f.Q[:, 2] > 0))[0]; q = f.Q[I, :2]
            for a, c in zip(pts, pts[1:]): d, t = capsule(np.c_[q, q[:, 0] * 0], np.r_[a, 0], np.r_[c, 0], w * (1 if f.fine else 1.6)); f.pal[I[d < 0]] = P[1]; f.pal[I[(d < w * .9) & (d >= 0)]] = b.deep[1]

    def smear(self, c, amt=.5, top=3.0, bottom=-1.0, mat="cloth", scale=.05, seed=0, on=None):
        """peat, ash, mud: patches of another colour over everything between two heights"""
        b = self.b; R = b.ramp(f"smear{int(c[0])}{int(c[2])}", c, mat, .02, .22, 4)
        for f in self.F:
            s = np.zeros(f.g.n, bool); T = tuple(f.i.T); s[T] = f.pal > 0; I = np.nonzero((f.pal > 0) & ~ndi.binary_erosion(s)[T] & (f.y < top) & (f.y > bottom) & ~f.eye)[0]
            if on == "skin": I = I[self.skin_mask(f)[I]]
            fade = np.clip((top - f.y[I]) / max(.02, min(.3, top - bottom)), 0, 1) if top < 2.5 else 1.0; n = .75 * noise(f.P[I], scale, seed + 60) + .25 * noise(f.P[I], scale * .3, seed + 61) + .34 * (hash3(*f.i[I].T, 62) - .5); f.put(I[n < amt * fade], R, .010, 63)

    # ---- ornaments
    def torc(self, c=[176, 138, 66], r=.0088, ends=.0145, low=0.0, twist=16, mat="bronze", gap=.42):
        b = self.b; n = b.neck; R = b.ramp(f"torc{c[0]}", c, mat, .75, .34, 5); t = np.linspace(gap, 6.2832 - gap, 130); y = n[1] - .034 - low - .034 * np.cos(t); rad = .074; p = np.stack([np.sin(t) * rad * 1.12, y, n[2] + .012 + np.cos(t) * rad * 1.06 - .28 * (y - n[1])], 1); W = b.wv(chest=.85, head=.15); f = None
        for f in self.F[:2]:
            K = f.box(p.min(0) - .02, p.max(0) + .02); sel = (f.pal[K] > 0) & (f.d[K] > 0); q = f.P[K][sel]
            from scipy.spatial import cKDTree
            if len(q): d, _ = cKDTree(p).query(q); f.pal[K[sel][d < r]] = 0
            b._stamp(f, p, np.full(130, r), np.full(130, .3), .5 + .34 * np.sin(t * twist), R, W, False, False)
            for e in (p[0], p[-1]): b._stamp(f, e[None], np.array([ends]), np.array([.3]), .72, R, W, True, False)

    def armlet(self, bn="uarm", t=.55, w=.012, c=BRZ, th=.008, side=None, mat="bronze"): self.ring(bn, t, w, c, th, mat, side=side)

    def bracer(self, c=LEA, t0=.12, t1=.82, bn="farm", side=None, th=.006, laces=True):
        b = self.b; Rm = b.ramp(f"bracer{c[0]}", c, "leather", .12, .24)
        for f in self.F:
            t, a, _ = f.limb(bn); I = np.nonzero((f.pal == 0) & f.is_b(bn + "_l", bn + "_r") & (t > t0) & (t < t1) & (f.d < .04) & ((f.x > 0) if side == "l" else (f.x < 0) if side == "r" else True))[0]
            if len(I): e = np.minimum(t[I] - t0, t1 - t[I]); self.lay(f, I, f.d[I], f.top[I] + th + .002 * (e < .05), lambda J, m: (f.put(J, Rm, .010, 41), f.pal.__setitem__(J[(e[m] < .02) | (np.abs(np.abs(a[J]) - 3.0) < .10)], Rm[0]), f.pal.__setitem__(J[laces & (np.abs(np.abs(a[J]) - 2.75) < .13) & ((t[J] * 9) % 1 < .3)], b.line)))

    def antlers(self, c=[150, 128, 98], size=1.0, seed=0, broken=True):
        """a red stag's, lashed to the head"""
        b = self.b; f = self.head; Rm = b.ramp("antler", c, "horn", .1, .36, 5); rg = np.random.default_rng(seed + 8); W = b.wv(head=1); hc = b.hc
        for sx in (-1, 1):
            K = np.array([[.040, -.022, .010], [.062, .045, -.012], [.115, .120, -.050], [.165, .200, -.060], [.180, .285, -.025], [.160, .350, .020]]) * size; K[:, 0] *= sx; K += [0, b.top, hc[2]]; K += rg.normal(size=K.shape) * .006 * np.linspace(0, 1, 6)[:, None]; t = np.linspace(0, 5, 160); L = np.stack([ndi.map_coordinates(K[:, k], [t], order=2, mode="nearest") for k in range(3)], 1); n = 160 if not (broken and sx > 0) else 118
            tone = .45 + .25 * (np.sin(t * 40) > .3); b._stamp(f, L[:n], (.0170 - .0080 * t / 5)[:n] * size ** .5, t[:n] / 5, tone[:n], Rm, W, True, False)
            for k, d, ln in ((14, (.15, .10, 1.0), .105), (40, (.1, .35, .9), .085), (84, (.25, .75, .7), .100), (118, (.7, .7, .1), .075), (138, (-.5, .8, .35), .065)):
                if k >= n: continue
                q = np.linspace(0, 1, 44)[:, None]; dv = unit(np.array([d[0] * sx, d[1], d[2]])); b._stamp(f, L[k] + q * dv * ln * size + q ** 2 * np.array([0, .035, -.01]) * size, (.0122 - .0068 * q[:, 0]) * size ** .5, q[:, 0], .45 + .35 * q[:, 0], Rm, W, True, False)
        self.lash(c=[112, 84, 58])

    def lash(self, c, y=.075):
        """thongs round the crown and under the chin"""
        b = self.b; f = self.head; Rm = b.ramp("lash_", c, "leather", .1, .2, 3); q = f.y - b.ey; I = np.nonzero((np.abs(q - y) < .005) & (f.ds < .014) & (f.d > 0) & (f.pal == 0) | (np.abs(f.z - b.hc[2] - .004) < .0045) & (f.ds < .012) & (f.d > 0) & (f.pal == 0) & (q < y) & (f.y > b.chin[1] - .02))[0]; f.put(I, Rm, .006, 5); f.W[I] = b.wv(head=1)

    def mask(self, kind="bark", c=None, seed=0, paint=None):
        """hides the face: split bark, carved alder, a horse's skull. A mouth to howl through"""
        b = self.b; f = self.head; x, y, z = f.x, f.y - b.nose[1], f.z; ax = np.abs(x); z0 = b.nosez; g = lambda cx, cy, rx, ry: np.exp(-(((ax - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)); ell = lambda cx, cy, rx, ry: np.sqrt(((ax - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
        C = dict(bark=[104, 88, 72], wood=[126, 92, 60], bone=[198, 186, 154])[kind] if c is None else c; Rm = b.ramp("mask", C, dict(bark="wood", wood="wood", bone="bone")[kind], .06, .40, 5); ex, ey = b.ex, b.ey - b.nose[1]; my = b.mouth[1] - b.nose[1]; grain = noise(np.stack([x * 1.7, y * .22, x * 0], 1), .012, seed + 1); jag = noise(np.stack([x, y, x * 0], 1), .02, seed + 2)
        if kind == "bone": wide = np.interp(y, [-.175, -.15, -.10, -.02, .03, .07, .11, .125], [.026, .036, .034, .047, .070, .072, .050, .02]); edge = (ax < wide) & (y < .125) & (y > -.175); zs = z0 + .004 - 9 * x ** 2 - 2.2 * np.maximum(y, 0) ** 2 - .10 * np.maximum(-y - .02, 0) + .008 * g(.052, .048, .012, .012) - .010 * g(.044, .024, .014, .014); eye = ell(.045, .024, .0145, .0125) < 1; mouth = ell(.013, -.128, .007, .020) < 1
        elif kind == "bark": edge = (ax < .080 + .016 * (jag - .5) - .10 * np.maximum(-y - .06, 0)) & (y < .125 + .05 * (grain - .5)) & (y > -.120 + .05 * (grain - .5)); zs = z0 - 8 * x ** 2 - 1.4 * y ** 2 + .010 * (grain - .5) + .006 * g(.0, .0, .016, .06); eye = ell(ex, ey + .002, .0165, .0075 + .12 * ex) < 1; eye = np.abs(y - ey - .16 * (ax - ex)) < np.sqrt(np.clip(1 - ((ax - ex) / .018) ** 2, 0, 1)) * .0085; mouth = ell(0, my - .010, .015, .030) < 1
        else: edge = ell(0, .008, .087, .134) < 1; zs = z0 - 8.5 * x ** 2 - 2.0 * y ** 2 + .016 * g(0, .012, .011, .030) + .014 * np.exp(-((y - ey - .026 - .22 * (ax - .02)) / .0085) ** 2) * (ax < .068) - .009 * g(ex, ey, .020, .013) + .008 * g(.050, -.022, .017, .017) + .012 * np.exp(-((ell(0, my - .006, .031, .034) - 1) / .22) ** 2); eye = ell(ex, ey, .0150, .0082) < 1; mouth = ell(0, my - .006, .026, .028) < 1
        fr = (z > b.hc[2] + .012) & (f.y > b.neck[1] + .004); f.pal[edge & fr & (f.d > 0) & (z < zs + .035)] = 0; hole = eye | mouth; f.keep_open |= edge & hole; back = zs - .012; J = np.nonzero(edge & fr & ~hole & (f.d > 0) & ((z < zs) | (f.d < .0075)) & ((z > back) | (ell(0, 0, .076, .10) > 1)))[0]; f.W[J] = b.wv(head=1)
        q = .44 + .7 * (grain[J] - .5) + .20 * (patch(f.P[J], .006, seed) - .5); f.pal[J] = Rm[np.clip((q * 5).astype(int), 0, 4)]; u, v = ax[J], y[J]; skin = np.nonzero(edge & hole & (f.d < 0) & (f.d > -.012) & fr & ~f.eye)[0]; f.pal[skin] = b.ramp("inmask", np.array(self.s.get("skin", [200, 150, 120])) * .24, "skin", 0, .1, 2)[1]
        near = lambda e, k=1.12, w=.10: f.pal.__setitem__(J[(np.abs(e[J] - k) < w)], Rm[0])
        if kind == "bone": near(ell(.045, .024, .0145, .0125)); f.pal[J[(np.abs(x[J] + .004 * np.sin(v * 260)) < .0016) & (v > -.05)]] = Rm[0]; f.pal[J[(np.abs((x[J] / .0085) % 1 - .5) < .16) & (v < -.155)]] = b.line
        if kind == "wood": near(ell(ex, ey, .0150, .0082), 1.15, .14); near(ell(0, my - .006, .026, .028), 1.06, .05); sp = self.spiral(ax - .056, y + .030, .024, w=.34, pitch=.011)[J] | (np.abs((v / .012) % 1 - .5) < .13) & (v > .070) & (u < .05) | (np.abs((u / .013) % 1 - .5) < .13) & (v < my - .045); f.pal[J[sp]] = b.dn[f.pal[J[sp]]]; f.pal[J[sp]] = Rm[0]
        if kind == "wood": T = b.ramp("teeth", [206, 196, 164], "bone", .1, .2, 2); K = np.nonzero(edge & mouth & (z < zs - .006) & (z > zs - .016) & (np.abs(y - my + .006) > .014 + .006 * np.abs((x / .012) % 1 - .5)) & (f.d > 0))[0]; f.pal[K] = T[1]; f.W[K] = b.wv(head=1)
        if paint: Pn = b.ramp("maskpaint", paint, "wood", .05, .24, 4); m = ((np.abs(ell(ex, ey + .004, .030, .024)[J] - 1) < .26) | (np.abs(x[J]) < .007) & (v > .04) | (np.abs(v - my + .006) < .010) & (u > .036)) & (noise(f.P[J], .010, 9) > .28); f.put(J[m], Pn, .006, 8)
        self.lash([96, 72, 50], .060)

    # ---- things carried
    def apron(self, c=LEA, top=.10, hem=.06, w=.135, mat="leather", bib=True, seed=0):
        b = self.b; Rm = b.ramp(f"apron{c[0]}", c, mat, .12, .24, 5); f = self.body; yt = self.y_chest + top; yb = self.y_knee + hem; I = np.nonzero(~f.arm & (f.z > -.02) & (f.y < yt) & (f.y > yb - .03) & (np.abs(f.s) < w + .05) & (f.hd < .2))[0]; y, s = f.y[I], f.s[I]; ww = np.where(y > self.y_waist, w * .72 + .02 * np.cos((y - self.y_waist) * 9), w + .015); F = waves(s, y, 8, seed + 4, .4, .1); M = np.where(y > self.y_waist, f.D[I], f.hd[I]); h = np.minimum(f.top[I], .032) + .0065 + .010 * F * sstep(self.y_waist, yb, y) + self.rough(f, I, .003); ins = M < h; m = (self.shell(f, I, ins) | ins & (y > self.y_hip)) & (f.pal[I] == 0) & (np.abs(s) < ww) & (y > yb + .010 * np.sin(s * 40)); J = I[m]; f.pal[J] = Rm[np.clip((self.shade(f, J, F[m], 71, .5) * 5).astype(int), 0, 4)]; f.pal[J[(ww[m] - np.abs(s[m]) < .006) | (y[m] < yb + .012)]] = Rm[0]; f.W[J] = np.where((f.y[J] < self.y_waist)[:, None], self.pw(f, J), f.W[J]); f.top[I] = np.maximum(f.top[I], h * (np.abs(s) < ww))
        if bib: self.straps_up(yt, w * .55, Rm)

    def straps_up(self, yt, x, Rm):
        for f in self.F[:2]: I = np.nonzero((f.pal == 0) & (f.y > yt - .01) & (np.abs(f.ax - x) < .010) & (~f.arm | (f.bone == 3)) & (f.y < self.y_neck + .02) & (f.D < .06))[0]; self.lay(f, I, f.D[I], f.top[I] + .005, lambda J, m: f.put(J, Rm, .01, 3))

    def quiver(self, c=[104, 66, 44], n=9, side=-1, fletch=[196, 186, 164]):
        b = self.b; p = self.shell_at(np.pi - .30 * side * -1, self.y_chest - .015, .078); Y = np.array([side * .34, 1, 0.0]); W = b.wv(chest=1); Rm = b.ramp(f"quiver{c[0]}", c, "leather", .1, .26); T = b.ramp(f"bronze{BRASS[0]}", BRASS, "bronze", .7, .28)

        def pt(f, J, q): m = (np.abs(q[:, 1]) > .93) | (np.abs(np.abs(q[:, 1]) - .5) < .03); f.put(J[m], T, .006, 3); f.pal[J[(np.abs((q[:, 1] * 6 + np.abs(q[:, 0]) * 1.2) % 1 - .5) < .07) & (np.abs(q[:, 1]) < .45)]] = Rm[0]
        self.block(p, [.043, .235, .034], Rm, W, [1, 0, 0], Y, r=.022, paint=pt); top = p + unit(Y) * .235; rg = np.random.default_rng(6); wood = b.ramp("shaft", [168, 138, 96], "wood", .05, .2, 2); fl = b.ramp("fletch", fletch, "cloth", .02, .3, 4)
        for k in range(n): o = np.array([rg.uniform(-.030, .030), 0, rg.uniform(-.020, .020)]); d = unit(unit(Y) + rg.normal(size=3) * .05); L = rg.uniform(.085, .130); t = np.linspace(0, 1, 26)[:, None]; [(b._stamp(f, top + o + d * t * L, np.full(26, .004), t[:, 0], .5, wood, W, False, False), b._stamp(f, top + o + d * (.35 + .6 * t) * L, .0095 - .004 * np.abs(t[:, 0] - .3), t[:, 0], rg.random() * .7 + .1, fl, W, False, False)) for f in self.F[:2]]
        self.sash(-side, .022, c, disc=None)

    def horn(self, th=1.9, c=[186, 164, 122], y=-.03):
        """a cow horn for drinking or blowing"""
        b = self.b; f = self.body; p = self.shell_at(th, self.y_waist + y, .040); e = np.array([np.cos(th), 0, -np.sin(th)]); q = np.linspace(0, 1, 60)[:, None]; L = p + e * (.10 * np.sin(q * 2.2) - .02) + np.array([0, -1, 0]) * (.20 * q - .10 * q ** 2 * 1.6); Rm = b.ramp("horn", c, "horn", .3, .40, 5); M = b.ramp(f"bronze{BRASS[0]}", BRASS, "bronze", .7, .28); W = b.wv(pelvis=.8, abdomen=.2); b._stamp(f, L, .026 - .019 * q[:, 0], q[:, 0], .75 - .6 * q[:, 0], Rm, W, True, False); b._stamp(f, L[:4], np.full(4, .029), q[:4, 0], .5, M, W, True, False); f.hung[f.box(L.min(0) - .03, L.max(0) + .03)] |= False

    def satchel(self, side=1, c=[118, 84, 54], size=(.105, .080, .030), strap=True):
        b = self.b; th = 1.35 * side; p = self.shell_at(th, self.y_waist - .13, .055); Rm = b.ramp(f"satchel{c[0]}", c, "leather", .1, .26, 5); M = b.ramp(f"bronze{BRASS[0]}", BRASS, "bronze", .7, .28)

        def pt(f, J, q): flap = q[:, 1] > -.25 + .25 * q[:, 0] ** 2; f.pal[J[(np.abs(q[:, 1] + .25 - .25 * q[:, 0] ** 2) < .07) & (q[:, 2] > -.6)]] = b.line; f.put(J[(np.abs(np.abs(q[:, 0]) - .45) < .09) & (q[:, 1] > -.6) & (q[:, 2] > 0)], Rm[:2], .005, 4); f.put(J[(np.abs(np.abs(q[:, 0]) - .45) < .13) & (np.abs(q[:, 1] + .45) < .13) & (q[:, 2] > 0)], M, .005, 5)
        self.block(p, size, Rm, b.wv(pelvis=.8, abdomen=.2), [np.cos(th), 0, -np.sin(th)], [0, 1, 0], r=.018, paint=pt)
        if strap: self.sash(-side, .026, c)

    def rolls(self, th=2.9, c=[150, 140, 116], y=-.02):
        """a rolled blanket or bandages at the back of the belt"""
        b = self.b; C = self.cloth(c); p = self.shell_at(np.pi, self.y_waist + y, .055); f = self.body; t = np.linspace(-.13, .13, 60); [b._stamp(f, np.stack([t, np.full(60, p[1] + .004 * np.sin(t * 40)), np.full(60, p[2])], 1), np.full(60, .040), np.full(60, .3), .5, C.r[0], b.wv(pelvis=.7, abdomen=.3), False, False)]; I = f.box(p - [.14, .05, .05], p + [.14, .05, .05]); I = I[np.isin(f.pal[I], C.r[0])]; an = np.arctan2(f.y[I] - p[1], f.z[I] - p[2]); f.pal[I[np.abs(np.abs(f.x[I]) - .075) < .008]] = self.leather[0]; f.pal[I[(np.abs(f.x[I]) > .122) & (((np.hypot(f.y[I] - p[1], f.z[I] - p[2]) + an * .0025) / .0125) % 1 < .4)]] = b.line

    def bones(self, n=9, c=[206, 194, 160], low=.05, teeth=True):
        """teeth and beads on a thong round the neck"""
        b = self.b; Rm = b.ramp("beads", c, "bone", .1, .3, 4); thong = self.leather
        for a in np.linspace(-1, 1, 60): q = self.front(a * .085, self.y_neck - .055 - low * (1 - a * a)); [b._stamp(f, q[None], np.array([.0040]), np.array([.2]), .3, thong, b.wv(chest=1), False, False) for f in self.F[:2]]
        for k, a in enumerate(np.linspace(-.72, .72, n)): q = self.front(a * .085, self.y_neck - .062 - low * (1 - a * a)); t = np.linspace(0, 1, 9)[:, None]; [b._stamp(f, q + [0, 0, .003] + t * [a * .008, -(.020 + .010 * (k % 2)), .002], .0052 - .0025 * t[:, 0], t[:, 0], .75 - .3 * t[:, 0], Rm, b.wv(chest=1), False, False) for f in self.F[:2]]

    def last(self):
        """the road and the weather get into everything"""
        m = self.s.get("mud", .42)
        if m: self.smear([78, 64, 48], m + .12, self.y_knee * .72); self.smear([88, 74, 56], m * .62, self.y_knee * 1.55, scale=.03, seed=4)
        if self.s.get("dirt", .30): self.smear(np.array(self.s.get("skin", [214, 160, 124])) * (.82, .77, .72), self.s.get("dirt", .24), mat="skin", scale=.022, seed=7, on="skin")
