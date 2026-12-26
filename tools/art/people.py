"""Builds voxel people: real anatomy inside, a face of their own, fitted gear outside (gear.py).

usage: people.py out_dir [name ...]   (people.json describes them; cast.py makes more of them from a seed)
PART=head builds only the head, for working on faces.
"""
import json, os, sys, time
import numpy as np
from scipy import ndimage as ndi
from human import Human, BONES, BI, PARENT
from cast import vary, taken
from vox import Grid, Palette, sample_tris, patch, noise, hash3, save_lvx

VC, VF = .006, .003
HERE = os.path.dirname(os.path.abspath(__file__))
sstep = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a + 1e-12), 0, 1))
unit = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)


def capsule(P, a, b, ra, rb=None):
    rb = ra if rb is None else rb
    ab = b - a; q = P - a; t = np.clip((q @ ab) / (ab @ ab + 1e-12), 0, 1); q = q - t[:, None] * ab
    return np.sqrt(np.einsum("ij,ij->i", q, q)) - (ra + (rb - ra) * t), t


def bez(ts, vs, x): return np.interp(x, ts, vs)


class Field:
    """One block of voxels round the body, and what every layer needs to know about each of them."""

    def __init__(self, b, grid, keep, near, name):
        self.b = b; self.g = grid; self.v = v = grid.v; self.name = name; self.fine = name != "body"
        ins = grid.solid(b.sp); ix = grid.idx(b.sp); ok = ((ix >= 0) & (ix < grid.n)).all(1); sel = np.nonzero(ok)[0]; ix = ix[ok]
        c = (ix + grid.o + .5) * v; o = np.argsort(-((b.sp[sel] - c) ** 2).sum(1), kind="stable"); first = np.full(grid.n, -1, np.int32); first[tuple(ix[o].T)] = sel[o]   # the sample nearest the middle of each skin voxel
        dist, near_i = ndi.distance_transform_edt(first < 0, return_indices=True); near_i = near_i.astype(np.int16 if max(grid.n) < 32000 else np.int32); dist = (dist * v).astype(np.float32)
        sd = np.where(ins, -dist - .5 * v, dist - .5 * v); sm = ndi.gaussian_filter(sd, .8); self.sd = sd = np.where(ins, np.minimum(sm, -.1 * v), np.maximum(sm, .1 * v)).astype(np.float32); del dist, sm
        want = near(sd, grid); i = np.argwhere(want); P = ((i + grid.o + .5) * v).astype(np.float32); k = keep(P); self.i = i = i[k]; self.P = P[k]
        self.at = np.full(grid.n, -1, np.int32); T = tuple(i.T); self.at[T] = np.arange(len(i)); self.d = sd[T]
        nn = first[tuple(near_i[a][T] for a in range(3))]; self.W = b.sw[nn].copy(); self.Q = b.sq[nn]; self.eye = b.seye[nn]; self.finger = b.sf[nn]; self.bone = b.sb[nn]
        self.x, self.y, self.z = self.P.T; self.ax = np.abs(self.x); self.pal = np.zeros(len(i), np.uint8); self.top = np.zeros(len(i), np.float32); self.D = self.d; self.keep_open = np.zeros(len(i), bool); self._al = {}; self._n = None
        self.T = np.isin(self.bone, [0, 1, 2]); self.ds = self.d
        if name == "head":
            m = ndi.gaussian_filter(ins.astype(np.float32), 5.0) > .5; q = np.where(m, -ndi.distance_transform_edt(m), ndi.distance_transform_edt(~m)) * v; self.ds = q[T].astype(np.float32)   # the skull without its nose and ears: helmets sit on this

    @property
    def N(self):
        if self._n is None:
            s = np.pad(self.sd, 1, mode="edge"); i = self.i + 1; X, Y, Z = i.T; self._n = unit(np.stack([s[X + 1, Y, Z] - s[X - 1, Y, Z], s[X, Y + 1, Z] - s[X, Y - 1, Z], s[X, Y, Z + 1] - s[X, Y, Z - 1]], 1))
        return self._n

    def is_b(self, *n): return np.isin(self.bone, [BI[k] for k in n])

    def along(self, n):
        """position along a bone 0..1, angle round it (0 = front), distance from it"""
        if n not in self._al:
            a, b = self.b.sk[n]; ab = b - a; L = np.linalg.norm(ab); u = ab / L; q = self.P - a.astype(np.float32); t = q @ u.astype(np.float32); r = q - t[:, None] * u.astype(np.float32)
            e = np.cross(u, [0, 0, 1.0]); e /= np.linalg.norm(e); f = np.cross(e, u); self._al[n] = (t / L, np.arctan2(r @ e.astype(np.float32), r @ f.astype(np.float32)), np.linalg.norm(r, axis=1))
        return self._al[n]

    def limb(self, n):
        """the same for whichever side a voxel is on: limb("uarm")"""
        k = n + "*"
        if k not in self._al: self._al[k] = tuple(np.where(self.x > 0, p, q) for p, q in zip(self.along(n + "_l"), self.along(n + "_r")))
        return self._al[k]

    def box(self, lo, hi):
        """indices of the voxels inside a box"""
        a = np.maximum(self.g.idx(np.asarray(lo, float)), 0); b = np.minimum(self.g.idx(np.asarray(hi, float)) + 1, self.g.n)
        if (b <= a).any(): return np.zeros(0, int)
        s = self.at[a[0]:b[0], a[1]:b[1], a[2]:b[2]].ravel(); return s[s >= 0]

    def tube(self, a, b, r, rb=None):
        a, b = np.asarray(a, float), np.asarray(b, float); R = max(r, rb or 0); I = self.box(np.minimum(a, b) - R - self.v, np.maximum(a, b) + R + self.v); q, t = capsule(self.P[I], a, b, r, rb); return I[q < 0]

    def put(self, m, ramp, size=.012, seed=0, bias=0.0, big=.05, amt=1.0):
        """colour a set of voxels (mask or indices) in patches from a ramp"""
        i = np.nonzero(m)[0] if m.dtype == bool else m
        if not len(i): return i
        if not np.ndim(ramp): self.pal[i] = ramp; return i
        n = len(ramp); P = self.P[i]; b = bias[i] if np.ndim(bias) and len(bias) == len(self.P) else bias
        q = .5 + amt * (.55 * patch(P, size, seed) + .45 * noise(P, big, seed + 3) - .5) + b; self.pal[i] = ramp[np.clip((q * n).astype(int), 0, n - 1)]; return i


def features(rng, amt=.5):
    """a face of one's own: a random mix of features, a little uneven from left to right"""
    pairs = ["head/head-scale-horiz", "head/head-scale-vert", "head/head-fat", "nose/nose-hump", "nose/nose-scale-horiz", "nose/nose-scale-vert", "nose/nose-scale-depth", "nose/nose-volume", "nose/nose-width2", "nose/nose-point-width", "nose/nose-flaring", "mouth/mouth-scale-horiz", "mouth/mouth-upperlip-height", "mouth/mouth-lowerlip-height", "mouth/mouth-lowerlip-volume", "mouth/mouth-cupidsbow", "chin/chin-width", "chin/chin-height", "chin/chin-prominent", "chin/chin-bones", "chin/chin-prognathism", "forehead/forehead-scale-vert", "forehead/forehead-temple", "forehead/forehead-nubian", "neck/neck-scale-horiz"]; ud = ["nose/nose-point", "nose/nose-base", "nose/nose-trans", "mouth/mouth-angles", "mouth/mouth-trans", "eyebrows/eyebrows-angle", "eyebrows/eyebrows-trans"]; both = ["cheek/{}-cheek-bones", "cheek/{}-cheek-volume", "cheek/{}-cheek-inner", "eyes/{}-eye-scale", "eyes/{}-eye-bag", "eyes/{}-eye-height2", "ears/{}-ear-scale", "ears/{}-ear-wing"]; D, B = {}, {}
    for k in pairs + ud: x = np.clip(rng.normal() * amt, -1, 1); D[k + ((("-incr", "-decr") if k in pairs else ("-up", "-down"))[int(x < 0)])] = abs(x) * (1 if k in pairs else .7)
    for k in both: x = np.clip(rng.normal() * amt, -1, 1); B[k + ("-incr", "-decr")[int(x < 0)]] = abs(x) * .8
    D["head/" + rng.choice(["head-oval", "head-round", "head-rectangular", "head-square", "head-triangular", "head-invertedtriangular", "head-diamond"])] = rng.uniform(.2, .8) * min(1, amt * 2)
    x = rng.normal() * amt; D["nose/nose-curve-" + ("convex" if x > 0 else "concave")] = min(1, abs(x)); return D, B


class Body:
    def __init__(self, spec, only=None):
        q = dict(spec["body"]); D, B = features(np.random.default_rng(spec.get("seed", 1) + 900), q.get("vary", .55)); q["detail"] = {**D, **q.get("detail", {})}; q["both"] = {**B, **q.get("both", {})}; self.spec = spec; self.h = h = Human(q); self.sk = sk = h.skeleton(); self.pal = Palette(); self.up, self.dn = np.arange(256, dtype=np.uint8), np.arange(256, dtype=np.uint8); self.rng = np.random.default_rng(spec.get("seed", 1)); self.seed = spec.get("seed", 1)
        T = h.tris("body"); TE = h.tris("helper-l-eye", "helper-r-eye"); p, ti, u = sample_tris(h.V, T, .0024); pe, tie, ue = sample_tris(h.V, TE, .0016); u, ue = u.astype(np.float32), ue.astype(np.float32)
        self.sp = np.concatenate([p, pe]); mix = lambda A: np.concatenate([np.einsum("ij,ijk->ik", u, A[T[ti]]), np.einsum("ij,ijk->ik", ue, A[TE[tie]])])
        self.sw = mix(h.W.astype(np.float32)); self.sq = mix(h.R.astype(np.float32)); self.sb = self.sw.argmax(1).astype(np.int8); self.seye = np.concatenate([np.zeros(len(p), bool), np.ones(len(pe), bool)])
        k = np.argmax(u, 1); self.sf = np.concatenate([h.finger[T[ti, k]], np.zeros(len(pe), int)]).astype(np.int8)
        self.eyec = np.array([h.V[np.unique(np.array(h.groups[g]))].mean(0) for g in ("helper-l-eye", "helper-r-eye")]); self.ex, self.ey = self.eyec[0, 0], self.eyec[:, 1].mean(); self.ez = pe[:, 2].max()
        w = self.sw[:len(p)]; hd = p[(w[:, 3] > .8) & (p[:, 1] > self.ey)]; self.top = hd[:, 1].max(); self.hc = np.array([0, self.ey + .01, (hd[:, 2].max() + hd[:, 2].min()) / 2]); m = p[w[:, 3] > .8]; self.nosez = m[:, 2].max()
        near = lambda q: self.sp[np.argmin(((self.sq - np.array(q, np.float32)) ** 2).sum(1))]; self.mark = near     # a point on this body, given on the rest body
        self.mouth = near([0, .661, .156]); self.chin = near([0, .622, .147]); self.nose = near([0, .694, .168]); self.neck = sk["head"][0]; self.nz = self.neck + [0, 0, .004]
        self.ycut = np.round((self.neck[1] - .022) / .012) * .012; self.H = self.top / 1.75                          # H: size next to an ordinary man
        hd_ = {}
        for s in ("_l", "_r"): a, b = sk["farm" + s]; q = (b - a) / np.linalg.norm(b - a); hd_[s] = (b - q * .012, q)

        self.hw = .24 if spec.get("hairstyle") in ("mane", "loose", "long", "half") else .192     # half the width of the head's box: big hair needs room

        def which(P):
            c = (np.floor(P / VC) + .5) * VC                      # decided per coarse cell, so both grids agree
            r = np.zeros(len(P), np.int8); r[(c[:, 1] > self.ycut) & (np.abs(c[:, 0]) < self.hw)] = 1
            for k, s in ((2, "_l"), (3, "_r")): q = c - hd_[s][0]; r[(q @ hd_[s][1] > 0) & (np.linalg.norm(q, axis=1) < .2)] = k
            return r
        self.which = which; lo, hi = self.sp.min(0) - .16, self.sp.max(0) + .16; lo[1] = -.012; wide = .14 if any(g["k"] in ("cloak", "hood", "pelt") for g in spec.get("gear", [])) else .1; tall = spec.get("tall", .12); hips = self.sk["pelvis"][0][1]

        def near_body(sd, g):
            Y = (np.arange(g.n[1]) + g.o[1]) * g.v; X = np.abs((np.arange(g.n[0]) + g.o[0]) * g.v); return (sd < .05) | (sd < wide) & ((Y > hips * .28) & (Y < self.neck[1] + .1))[None, :, None] & (X < .42)[:, None, None]

        def near_head(sd, g): Y = (np.arange(g.n[1]) + g.o[1]) * g.v; return (sd < .1) | ((Y > self.top - .02) & (Y < self.top + tall))[None, :, None]
        G = [("body", lambda: Grid(lo, hi, VC), near_body), ("head", lambda: Grid([-self.hw, self.ycut - .012, self.hc[2] - .25], [self.hw, self.top + max(.13, tall), self.nosez + .09], VF), near_head)]
        for s in ("_l", "_r"): c = (sk["hand" + s][0] + sk["hand" + s][1]) / 2; G.append(("hand" + s, lambda c=c: Grid(c - .15, c + .15, VF), lambda sd, g: sd < .025))
        self.F = [Field(self, g(), lambda P, k=k: which(P) == k, nr, n) for k, (n, g, nr) in enumerate(G) if only in (None, n)]; self.by = {f.name: f for f in self.F}
        for f in self.F: self._trunk(f)

    # ------------------------------------------------------------------ how cloth hangs
    AN = np.linspace(-np.pi, np.pi, 72, endpoint=False); DIR = np.stack([np.sin(AN), np.cos(AN)], 1)          # directions round the body, 0 = front

    def reach_of(self, P, y0=-4, y1=None):
        """how far a set of points reaches in every direction, slice by slice: the shape a stretched cloth takes"""
        y1 = y1 or int(self.top / VC); k = np.floor(P[:, 1] / VC).astype(int) - y0; ok = (k >= 0) & (k < y1 - y0); P, k = P[ok], k[ok]; o = np.argsort(k, kind="stable"); k = k[o]; q = P[o][:, [0, 2]] @ self.DIR.T; u, st = np.unique(k, return_index=True); R = np.full((y1 - y0, 72), np.nan); R[u] = np.maximum.reduceat(q, st, 0)
        i = np.arange(len(R)); g = ~np.isnan(R[:, 0]); return (y0, np.stack([np.interp(i, i[g], R[g, j]) for j in range(72)], 1))

    def hulls(self):
        if not hasattr(self, "_hull"):
            ok = np.isin(self.sb, [0, 1, 2, 10, 11, 13, 14]); y0, R = self.reach_of(self.sp[ok]); self._hull = (y0, np.maximum(ndi.gaussian_filter1d(R, 1.5, axis=0), R - .001))
        return self._hull

    def drape(self, H, ys, yh):
        """cloth hanging from ys: straight from one high place to the next, plumb below yh"""
        y0, R = H; R = R.copy(); a, b = int(yh / VC) - y0, int(ys / VC) - y0
        R[:a + 1] = np.maximum(R[:a + 1], R[a] - np.arange(a, -1, -1)[:, None] * VC * .05)
        for j in range(72):                                                   # upper envelope of the profile between shoulders and hips
            y = np.arange(a, b + 1); v = R[a:b + 1, j]; h = []
            for q in zip(y, v):
                while len(h) > 1 and (h[-1][0] - h[-2][0]) * (q[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (q[0] - h[-2][0]) >= 0: h.pop()
                h.append(q)
            h = np.array(h); R[a:b + 1, j] = np.interp(y, h[:, 0], h[:, 1])
        return y0, np.maximum(ndi.gaussian_filter1d(R, 1.5, axis=0), R - .001)

    def hang(self, f, H, m):
        """distance to such a shape for the masked voxels"""
        y0, R = H; out = np.full(len(f.P), .5, np.float32); I = np.nonzero(m)[0]; k = np.clip(f.y[I] / VC - .5 - y0, 0, len(R) - 1.001); i = k.astype(int); t = (k - i).astype(np.float32)[:, None]; D = self.DIR.T.astype(np.float32); R = R.astype(np.float32)
        for a in range(0, len(I), 100000): e = slice(a, a + 100000); out[I[e]] = (f.P[I[e]][:, [0, 2]] @ D - R[i[e]] * (1 - t[e]) - R[i[e] + 1] * t[e]).max(1)
        return out

    def _trunk(self, f):
        """D: distance for clothes. Skin distance on limbs and shoulders, stretched-cloth distance round trunk and skirt."""
        ya = self.sk["uarm_l"][0][1]; f.th = np.arctan2(f.x, f.z + .012).astype(np.float32); f.s = f.th * .158
        arm = f.is_b("uarm_l", "uarm_r", "farm_l", "farm_r", "hand_l", "hand_r", "head"); f.arm = arm
        if f.name != "body": return
        m = ~arm & (f.y < ya + .02) & (f.ax < .42) & (f.y > self.sk["pelvis"][0][1] * .25); hd = self.hang(f, self.hulls(), m); k = sstep(ya - .10, ya - .01, f.y); hd = np.where(m, np.minimum(hd, f.d), hd); f.hd = hd; f.D = np.where(m & (hd < .4), hd * (1 - k) + f.d * k, f.d).astype(np.float32)

    # ------------------------------------------------------------------ flesh
    def ramp(self, name, rgb, mat="cloth", gloss=0., spread=.18, n=4):
        r = self.pal.ramp(name, rgb, mat, gloss, spread, n)
        for a, b in zip(r, r[1:]): self.up[a] = b; self.dn[b] = a
        return r

    def flesh(self):
        s = self.spec; pal = self.pal; sk = self.sk; h = self.h; sc = np.array(s.get("skin", [214, 160, 124]), float)
        self.skin = skin = self.ramp("skin", sc, "skin", .05, .10); self.red = self.ramp("skin_ruddy", sc * (.99, .84, .80), "skin", .05, .09, 3); self.deep = self.ramp("skin_deep", sc * (.80, .72, .70), "skin", .05, .1, 3)
        self.line = pal("line", [26, 20, 20], "cloth"); self.crease = pal("skin_line", sc * (.40, .29, .27), "skin")
        fat = pal.ramp("fat", [226, 186, 104], "fat", .3, .12); mus = pal.ramp("muscle", [146, 26, 26], "muscle", .45, .3)
        bone = pal.ramp("bone", [226, 214, 182], "bone", .1, .1); guts = pal.ramp("guts", [186, 98, 92], "organ", .6, .28)
        lung = pal.ramp("lung", [176, 84, 88], "organ", .5, .2); heart = pal.ramp("heart", [112, 14, 20], "heart", .6, .2)
        brain = pal.ramp("brain", [204, 150, 140], "brain", .5, .16); vess = pal.ramp("vessel", [96, 6, 12], "vessel", .7, .15); liver = pal.ramp("liver", [98, 30, 26], "organ", .6, .15); K = np.array([.16, 1, 1], np.float32)
        for f in self.F:
            P, d = f.P, f.d; ins = np.nonzero(d < 0)[0]; sd = max(f.v * 1.05, .0032); Pi, di, bi = P[ins], d[ins], f.bone[ins]
            f.pal[ins] = mus[np.clip((4 * (.55 * patch(Pi * K, .009, 1) + .45 * noise(Pi, .05, 4))).astype(int), 0, 3)]
            k = (di > -sd - .0058) & ~np.isin(bi, [BI[q] for q in ("head", "hand_l", "hand_r", "foot_l", "foot_r")]); q = ins[k]; f.pal[q] = fat[np.clip((3 * (.5 * patch(P[q] * K, .02, 2) + .5 * noise(P[q], .06, 5))).astype(int), 0, 2)]

            def B(a, b, r, rb=None, c=bone): I = f.tube(a, b, r, rb); f.put(I[d[I] < 0], c, .014, 4)
            for n, r in (("uarm", .012), ("thigh", .0155), ("shin", .0135)):
                for S in ("_l", "_r"): a, b = sk[n + S]; B(a, b, r); B(a, a, r * 1.75); B(b, b, r * 1.8); side = np.array([0, 0, -.016]); B(a + side, b + side, .0045, c=vess)
            for S in ("_l", "_r"):
                a, b = sk["farm" + S]; e = np.cross(b - a, [0, 1, 0]); e = e / np.linalg.norm(e) * .012; B(a + e, b + e, .0085); B(a - e, b - e, .0085); B(a, b, .004, c=vess)
                a, b = sk["hand" + S]; fw, ac, pm = h.palm[S[1].upper()]
                for k in (-1.4, -.5, .5, 1.4): B(a, b + ac * k * .017, .0055)
                a, b = sk["foot" + S]
                for k in (-1, 0, 1): B(a - [0, .03, .02], b + np.array([k * .016, 0, 0]), .008)
            pv, ab, ch, hd = (np.array(sk[k][0]) for k in ("pelvis", "abdomen", "chest", "head"))                          # trunk
            for a, b in ((pv, ab), (ab, ch), (ch, hd), (hd, np.array([0, self.ey - .015, self.hc[2] - .02]))): B(a - [0, 0, .022], b - [0, 0, .022], .0185)
            y0, y1 = ch[1] - .04, hd[1] - .05
            if f.name == "body":
                t = ins[np.isin(bi, [0, 1, 2]) & (di < -.015)]; x, y, z, dt = f.x[t], f.y[t], f.z[t], d[t]; rib = (y > y0) & (y < y1); lane = ((y + .35 * np.abs(z) - y0) / .026) % 1; f.put(t[rib & (dt < -.017) & (dt > -.027) & (lane < .52)], bone, .014, 4)
                cav = rib & (y < y1 - .02) & (dt < -.027); f.put(t[cav], lung, .016, 5); f.put(t[cav & (np.linalg.norm((P[t] - [.02, (y0 + y1) / 2 - .02, .03]) / [.045, .06, .04], axis=1) < 1)], heart, .012, 6)
                bel = (dt < -.026) & (y > pv[1] - .06) & (y <= y0) & (np.linalg.norm(P[t][:, [0, 2]] - [0, -.052], axis=1) > .024); coil = np.sin(x * 170 + 3 * np.sin(y * 70)) + np.sin(y * 190 + 2 * np.sin(x * 60 + z * 50)); f.pal[t[bel]] = guts[np.clip((coil[bel] + 2).astype(int), 0, 3)]; f.put(t[bel & (y > y0 - .075) & (x < .02)], liver, .014, 9)
                B(pv - [0, 0, .035], hd - [0, .05, .02], .008, c=vess); f.put(t[(np.abs(y - pv[1] + .01) < .05) & (dt < -.018) & (dt > -.032) & ((np.abs(x) > .045) | (z < -.04))], bone, .014, 4)
            if f.name == "head":
                hm = ins[bi == 3]; y, z, dh = f.y[hm], f.z[hm], d[hm]; sku = y > self.ey - .02; f.put(hm[sku & (dh < -.0055) & (dh > -.0135)], bone, .012, 4); br = hm[sku & (dh <= -.0135)]; f.put(br, brain, .01, 10); f.pal[br[np.sin(f.x[br] * 420 + 4 * np.sin(f.y[br] * 160 + f.z[br] * 190)) > .75]] = brain[0]
                f.put(hm[~sku & (y > self.mouth[1] - .045) & (z > self.hc[2] - .02) & (dh < -.009) & (dh > -.019)], bone, .012, 4)
                for sgn in (-1, 1): a = hd + np.array([sgn * .028, -.05, .018]); b = a + np.array([sgn * .006, .11, .005]); I = f.tube(a, b, .0052); f.put(I[d[I] < -.004], vess)
            sf = ins[di >= -sd]; f.put(sf, skin, .010, 11, 0, .06, .8)
            if f.name.startswith("hand"): self._hand(f, sf)
            elif f.name == "head": self._face(f, sf)
            else: q = f.Q[sf]; el = np.zeros(len(sf)); [np.maximum(el, sstep(.05, .015, np.linalg.norm(P[sf] - sk[n][1], axis=1)), out=el) for n in ("uarm_l", "uarm_r", "thigh_l", "thigh_r")]; k = noise(P[sf], .05, 21) + .5 * el > .95; f.put(sf[k], self.red, .01, 12); self._torso(f, sf)

    def _torso(self, f, I):
        """what a bare chest shows: hair, navel, collar bones"""
        s = self.spec; q = f.Q[I]; hair = s.get("chest_hair", 0)
        if hair: m = (hash3(*f.i[I].T, 5) < hair * np.exp(-(q[:, 0] / .07) ** 2 - ((q[:, 1] - .37) / .075) ** 2)) & (q[:, 2] > .02) & np.isin(f.bone[I], [1, 2]); f.pal[I[m]] = self.ramp("bodyhair", np.array(s.get("skin")) * .45 + np.array(s.get("hair", [70, 48, 32])) * .35, "skin", 0, .15, 2)[(hash3(*f.i[I[m]].T, 6) * 2).astype(int)]

    def _hand(self, f, I):
        """gaps between fingers, knuckles, nails, dirt in the folds"""
        g = np.zeros(f.g.n, np.int8); T = tuple(f.i[I].T); g[T] = f.finger[I] + 1; hi = ndi.maximum_filter(g, 3); lo = -ndi.maximum_filter(np.where(g > 0, -g, -9).astype(np.int8), 3); e = (hi != lo)[T] & (f.finger[I] > 0); f.put(I[noise(f.P[I], .02, 8) + .15 * (f.finger[I] > 0) > .80], self.red, .008, 12)
        two = e & (hi[T] - f.finger[I] - 1 > 0) & (hi[T] > 2); f.pal[I[two]] = self.crease

    # ------------------------------------------------------------------ faces, painted on the rest face so features land where they belong
    def _face(self, f, I):
        s = self.spec; pal = self.pal; sc = np.array(s.get("skin", [214, 160, 124]), float); hc = np.array(s.get("hair", [70, 48, 32]), float); q = f.Q[I]; x, y, z = q.T; ax = np.abs(x); old = np.clip((s["body"].get("age", 28) - 30) / 35, 0, 1); hs = hash3(*f.i[I].T, 3); woman = s["body"].get("gender", 1) < .5
        self.hair = hair = self.ramp("hair", hc, "hair", .05, .34, 5); blob = lambda a, b, c, r, w=1.0: w * np.exp(-((ax - a) ** 2 + (y - b) ** 2 + (z - c) ** 2) / r ** 2)
        fr = z > .05; face = I[fr]
        ruddy = blob(0, .693, .165, .016, .85) + blob(.050, .693, .125, .026, .46) + blob(.083, .72, .04, .035, .8) + blob(0, .628, .145, .016, .3) + s.get("flush", 0) * .4; k = ruddy * (.45 + .8 * noise(q, .012, 22)) + .22 * (hs - .5) > .47; f.put(I[k], self.red, .008, 23)
        sock = blob(.030, .7275, .138, .0165, 1.0) + blob(.018, .741, .14, .009, .7) + blob(.036, .712, .138, .010, .35 + .5 * old) + blob(.062, .675, .105, .022, .55 * old + s.get("gaunt", 0)); f.put(I[(sock + .35 * (hs - .5) > .62) & fr], self.deep, .008, 24, .2)
        mark = lambda m, c=None: f.pal.__setitem__(I[m], self.deep[0] if c is None else c)
        # lips: skin, only redder; the mouth is a dark brown line, not black
        lm = np.array(s.get("lips", sc * ((.88, .66, .64) if not woman else (.90, .60, .60)))); lip = self.ramp("lip", lm, "skin", .12, .1, 3); w = .0245; u = ax / w; yl = .6612 + .0016 * np.clip(u, 0, 1.1) ** 2 * s.get("smile", 0) + .0009 * np.cos(u * 6)
        up = (y > yl) & (y < yl + .0098 * np.clip(1 - u ** 2.2, 0, 1) * (1 - .22 * np.exp(-(ax / .004) ** 2))); dn = (y <= yl) & (y > yl - .0108 * np.clip(1 - u ** 2.4, 0, 1)); fz = fr & (z > .12); f.put(I[(up | dn) & fz & (u < 1)], lip, .007, 25); f.pal[I[up & fz & (u < 1)]] = lip[0]
        mk = fz & (np.abs(y - yl) < .0017) & (u < 1.02); mark(mk, pal("mouth", sc * (.30, .17, .16), "skin"))
        mark(fz & (np.abs(y - yl + .0125) < .0016) & (ax < .011), self.deep[1])                                                               # under the lower lip
        mark((np.abs(ax - .0085) < .0034) & (y < .6835) & (y > .679) & (z > .148), pal("nostril", sc * (.22, .14, .13), "skin")); mark((np.abs(ax - .0195) < .0018) & (np.abs(y - .688) < .006) & (z > .14), self.deep[0])   # nostrils and their wings
        fold = .0205 + .55 * np.clip(.686 - y, 0, 1); mark((np.abs(ax - fold) < .0014 + .0006 * old) & (y < .686) & (y > .661 - .012 * old) & fz & (hs < .35 + .8 * old), self.deep[0])
        if old > .1:
            for c in (.775, .786, .797): mark(fr & (np.abs(y - c - .003 * np.sin(x * 90 + c * 900)) < .0013) & (ax < .043) & (hs < .25 + .75 * old), self.deep[0])
            for c in (-.5, .1, .7): mark((ax > .050) & (ax < .050 + .017 * old) & (np.abs(y - .7285 - c * (ax - .046)) < .0013) & (z > .08), self.deep[0])
        if s.get("frown", .3) > 0: mark((np.abs(ax - .0062) < .0013) & (y > .7475) & (y < .7475 + .016 * s.get("frown", .3) + .01 * old) & (z > .13), self.deep[0])
        if s.get("freckles"): mark((hash3(*f.i[I].T, 9) < s["freckles"] * (blob(.03, .70, .14, .035) + blob(0, .715, .155, .02))) & fr, self.red[0])
        # eyes: the ball, a lash line above, a soft rim below
        e = np.nonzero(f.eye & (f.d < .001) & (f.d > -.006))[0]; c = self.eyec[(f.x[e] < 0).astype(int)]; look = s.get("look", .0); dx, dy = f.x[e] - c[:, 0] - look * .004, f.y[e] - c[:, 1] - .0004; r = np.hypot(dx, dy); f.pal[e] = pal("eyewhite", [206, 196, 180], "skin", .4)
        f.pal[e[dy > .0032]] = pal("eyeshade", [140, 122, 110], "skin", .4); f.pal[e[r < .0064]] = pal("iris", s.get("eyes", [92, 70, 44]), "skin", .5); f.pal[e[(r < .0064) & (dy > .002)]] = pal("irisdark", np.array(s.get("eyes", [92, 70, 44])) * .55, "skin", .5); f.pal[e[r < .0029]] = pal("pupil", [14, 12, 12], "skin", .6)
        g = np.zeros(f.g.n, bool); g[tuple(f.i[e].T)] = True; near = ndi.binary_dilation(g, iterations=1); m = near[tuple(f.i[I].T)] & ~f.eye[I] & fr; ey = self.eyec[:, 1].mean(); hi = f.y[I] > ey - .0005 - .15 * np.abs(np.abs(f.x[I]) - self.ex); f.pal[I[m & ~hi]] = self.deep[0]; f.pal[I[m & hi]] = pal("lash", hc * .22 + 8 if not s.get("kohl") else [16, 14, 16], "skin")
        # brows: hair that thins toward the temple
        t = (ax - .0105) / .044; by = .7485 + s.get("brow", 0) + np.interp(t, [0, .3, .65, 1], [0, .0035, .0062, .0005]) - .003 * (1 - np.clip(t, 0, 1)) * s.get("frown", .3); th = np.interp(t, [0, .15, .6, 1], [.0032, .0044, .0034, .0012]) * s.get("browy", 1.0); al = np.nonzero((f.d < .0034) & (f.d > -.0034) & (f.Q[:, 2] > .08))[0]
        bx, byy = np.abs(f.Q[al, 0]), f.Q[al, 1]; t = (bx - .0105) / .044; yb = .7485 + s.get("brow", 0) + np.interp(t, [0, .3, .65, 1], [0, .0035, .0062, .0005]) - .003 * (1 - np.clip(t, 0, 1)) * s.get("frown", .3); th = np.interp(t, [0, .15, .6, 1], [.0032, .0044, .0034, .0012]) * s.get("browy", 1.0)
        m = (t > 0) & (t < 1) & (np.abs(byy - yb) < th) & ((f.d[al] < 0) | (np.abs(byy - yb) < th * .7)); m &= patch(f.P[al] * [.5, 1, 1], .003, 31) > .10; f.put(al[m], hair[:3], .004, 32, -.05)
        # stubble and shorn scalp
        jaw = pal.ramp("stubble", sc * .60 + hc * .22, "skin", 0, .12, 2); self.up[jaw[0]] = jaw[1]; self.dn[jaw[1]] = jaw[0]; bm = self.beard_mask(q); m = hs < bm * s.get("stubble", .4); f.pal[I[m]] = jaw[(hash3(*f.i[I[m]].T, 4) * 2).astype(int)]
        if s.get("shorn"): m = (self.scalp_mask(q) > .5) & (hs < .8); f.pal[I[m]] = jaw[(hash3(*f.i[I[m]].T, 4) * 2).astype(int)]

    @staticmethod
    def beard_mask(q):
        """0..1 on the rest face: where a beard grows"""
        x, y, z = q.T; ax = np.abs(x); top = np.interp(ax, [0, .012, .026, .034, .046, .060, .070, .076], [.681, .680, .676, .668, .672, .690, .715, .735]); lips = (np.abs(y - .6605) < .0125 * np.clip(1.05 - (ax / .026) ** 2, 0, 1) ** .6) & (ax < .026)
        m = sstep(.004, -.004, y - top) * sstep(.598, .632, y + .25 * np.clip(z - .05, 0, .05)) * sstep(.045, .060, z + .35 * (.66 - y)) * (z > .03); bare = (np.abs(ax - .017) < .006) & (np.abs(y - .646) < .006); return m * ~lips * (1 - .6 * bare)

    def scalp_mask(self, q):
        x, y, z = q.T; ax = np.abs(x); b = self.spec.get("receding", 0.0); hl = np.interp(ax, [0, .022, .038, .055, .068, .075], [.803, .803, .806, .794, .770, .752]) + b * np.interp(ax, [0, .03, .05, .07], [.022, .034, .030, .008])
        front = y > hl; side = (z < .072 + .5 * np.clip(y - .755, 0, .03)) & (y > np.interp(z, [-.05, -.01, .02, .045, .06, .075], [.655, .655, .690, .745, .735, .718])); ear = (ax > .0745) & (z > .005) & (z < .085) & (y < .768) & (y > .650)
        crown = np.hypot(ax, (z - .035) * 1.0) < .055 + .02 * b; m = np.where(z > .072 + .5 * np.clip(y - .755, 0, .03), front, side) & ~ear
        if self.spec.get("bald"): m &= ~((y > .765) & (z > -.035 + .0) | (y > .79))
        return m.astype(np.float32)

    # ------------------------------------------------------------------ strands: hair, beards, fur, crests, reeds, ropes. One system, many uses
    def strands(self, roots, dirs, length, r0, r1, ramp, fields=None, grav=0.0, curl=0.0, step=.005, W=None, clear=.6, plait=0, seed=0, over=False, tone=None, stiff=0.0, gd=(0, -1, 0), skin_d=False, wave=0.0, taper=1.4, aim=None, lift=0.0):
        """grow locks from points along directions; they fall, curl, and slide over the body. Sizes in metres."""
        rg = np.random.default_rng(seed + 17); n = len(roots)
        if not n: return
        F = [f for f in self.F if fields is None or f.name in fields]; L = np.broadcast_to(length, n).astype(float); m = int(np.ceil(L.max() / step)) + 1; p = np.array(roots, float); d = unit(np.array(dirs, float)); path = np.zeros((m, n, 3)); ph = rg.random(n) * 6.28; e = unit(np.cross(d, rg.normal(size=(n, 3)))); gd = unit(np.array(gd, float)); r0 = np.broadcast_to(r0, n).astype(float)
        hf = self.by.get("head"); bf = self.by.get("body")
        for k in range(m):
            path[k] = p; t = k * step / L
            if aim is not None: d = unit(unit(aim - p) + .15 * d)
            d = unit(d + gd * grav * step * 100 * .1 * (1 - stiff * (1 - t))[:, None] + (e * np.cos(ph + k * step * 160)[:, None] + np.cross(d, e) * np.sin(ph + k * step * 160)[:, None]) * curl + e * (wave * np.sin(ph + k * step * 95))[:, None]); p = p + d * step
            for f in (hf, bf):                                              # keep out of the body
                if f is None: continue
                q = p / f.v - f.g.o - .5; ok = ((q >= 1) & (q < f.g.n - 2)).all(1) & ((f.name == "body") == (p[:, 1] < self.ycut))
                if not ok.any(): continue
                j = np.nonzero(ok)[0]; c = q[j].T; sd = ndi.map_coordinates(f.sd, c, order=1); need = r0[j] * clear + lift - sd; h = need > 0
                if h.any(): c = c[:, h]; gr = unit(np.stack([ndi.map_coordinates(f.sd, c + np.eye(3)[a][:, None], order=1) - ndi.map_coordinates(f.sd, c - np.eye(3)[a][:, None], order=1) for a in range(3)], 1)); jj = j[h]; p[jj] += gr * need[h][:, None]; dn = (d[jj] * gr).sum(1); d[jj] = unit(d[jj] - gr * np.minimum(dn, 0)[:, None])
        t = (np.arange(m)[:, None] * step) / L[None]; ok = t <= 1; r = r0[None] + (r1 - r0[None]) * np.clip(t, 0, 1) ** taper; tone = rg.random(n) * .7 + .12 if tone is None else np.broadcast_to(tone, n); S = [(path, r, ok, 0.0)]
        if plait:
            D = np.gradient(path, axis=0) if m > 1 else np.zeros_like(path); D = unit(D); a = unit(np.cross(D, np.array([0.13, .2, 1.0]))); b = np.cross(D, a); S = []
            for k in range(3): w = np.arange(m)[:, None] * step * plait + k * 2.094; S.append((path + (a * np.cos(w)[..., None] + b * np.sin(w)[..., None] * .6) * (r * .62)[..., None], r * .72, ok, .16 * (k - 1)))
        for q, rr, ok, dt in S:
            c = q[ok]; rad = rr[ok]; tt = np.clip(t[ok], 0, 1); tn = np.broadcast_to(tone + dt, t.shape)[ok]
            for f in F: self._stamp(f, c, np.maximum(rad, f.v * (.80 if f.fine else .75)), tt, tn, ramp, W, over, skin_d)

    def _stamp(self, f, c, rad, tt, tn, ramp, W, over, skin_d):
        c = np.asarray(c, float); rad, tt, tn = (np.broadcast_to(np.asarray(q, float), len(c)) for q in (rad, tt, tn)); lo = (f.g.o - 3) * f.v; hi = (f.g.o + f.g.n + 3) * f.v; k = ((c > lo) & (c < hi)).all(1)
        if not k.any(): return
        c, rad, tt, tn = c[k], rad[k], tt[k], tn[k]; R = int(np.ceil(rad.max() / f.v)); o = np.stack(np.meshgrid(*[np.arange(-R, R + 1)] * 3, indexing="ij"), -1).reshape(-1, 3); base = np.floor(c / f.v).astype(int) - f.g.o
        for s in range(0, len(c), 20000):
            e = slice(s, s + 20000); j = base[e][:, None] + o[None]; ok = ((j >= 0) & (j < f.g.n)).all(2); w = ((j + f.g.o + .5) * f.v - c[e][:, None]); u = np.sqrt((w ** 2).sum(2)) / rad[e][:, None]; ok &= u < 1; a, b = np.nonzero(ok); vi = f.at[tuple(j[a, b].T)]; g = vi >= 0; vi, a, uu = vi[g], a[g], u[ok][g]
            if not over: g = f.pal[vi] == 0; vi, a, uu = vi[g], a[g], uu[g]
            else: g = f.d[vi] > -.001 if not skin_d else np.ones(len(vi), bool); vi, a, uu = vi[g], a[g], uu[g]
            if not len(vi): continue
            od = np.argsort(-uu, kind="stable"); vi, a, uu = vi[od], a[od], uu[od]; q = tn[e][a] + .10 * (tt[e][a] - .3) - .34 * (uu > .74) + .10 * (hash3(*f.i[vi].T, 77) - .5); f.pal[vi] = ramp[np.clip((q * len(ramp)).astype(int), 0, len(ramp) - 1)]
            if W is not None: f.W[vi] = W(f.P[vi]) if callable(W) else W

    def wv(self, **k):
        w = np.zeros(16, np.float32)
        for b, x in k.items(): w[BI[b]] = x
        return w

    # ------------------------------------------------------------------ out
    def tidy(self, f, n=2):
        """fill one-voxel pits, drop loose crumbs: nobody sees them and each costs a dozen triangles"""
        T = tuple(f.i.T)
        if f.name in ("body", "head"):                                       # hidden hollows between layers
            g = np.zeros(f.g.n, bool); g[T] = f.pal > 0; J = np.nonzero(ndi.binary_closing(g, iterations=3 if f.name == "head" else 2)[T] & (f.pal == 0) & (f.D > 0) & ~f.keep_open & ((f.y > self.sk["pelvis"][0][1]) if f.name == "body" else ((f.Q[:, 2] < .05) | (f.y < self.chin[1]))))[0]; k = np.full(f.g.n, False); k[tuple(f.i[J].T)] = True
            if len(J): near = ndi.distance_transform_edt(~g, return_distances=False, return_indices=True); a = np.zeros(f.g.n, np.uint8); a[T] = f.pal; f.pal[J] = self.dn[a[tuple(near[q][tuple(f.i[J].T)] for q in range(3))]]
        p = np.zeros(np.array(f.g.n) + 2, np.uint8); at = tuple(f.i.T + 1); D = [(a, d) for a in range(3) for d in (-1, 1)]
        for k in range(n):
            p[at] = f.pal; g = p > 0; c = sum(np.roll(g, d, a).astype(np.int8) for a, d in D)[at]; f.pal[(f.pal > 0) & (c <= 1)] = 0; J = np.nonzero((f.pal == 0) & (c >= 4) & ~f.keep_open)[0]; q = np.stack([np.roll(p, d, a)[at][J] for a, d in D], 1); s = np.sort(q, 1); f.pal[J] = s[:, 3] if len(J) else 0

    def finish(self):
        """dry-brush: hollows a shade darker, edges a shade lighter"""
        for f in self.F:
            self.tidy(f)
            s = np.zeros(f.g.n, np.float32); T = tuple(f.i.T); s[T] = f.pal > 0; own = (f.at >= 0).astype(np.float32); inner = ndi.minimum_filter(s, 3); q = np.nonzero((f.pal > 0) & (inner[T] < .5))[0]; sig = 1.7 if not f.fine else 2.4; o = (ndi.gaussian_filter(s, sig) / np.maximum(ndi.gaussian_filter(own, sig), .02))[tuple(f.i[q].T)]
            f.pal[q] = np.where(o > .70, self.dn[self.dn[f.pal[q]]], np.where(o > .63, self.dn[f.pal[q]], np.where(o < .43, self.up[f.pal[q]], f.pal[q])))

    def dress(self):
        from gear import Gear
        g = Gear(self); g.head_hair(); [g.wear(dict(k)) for k in self.spec.get("gear", [])]; g.last(); self.gear = g

    def sweep(self, small=60):
        """drop small pieces that touch nothing, in their own part or in the next one: lock ends and tufts left hanging in the air"""
        from scipy.spatial import cKDTree
        full = [np.nonzero(f.pal > 0)[0] for f in self.F]
        for f, I in zip(self.F, full):
            g = np.zeros(f.g.n, bool); g[tuple(f.i[I].T)] = True; lab, k = ndi.label(g, np.ones((3, 3, 3)))
            if k < 2: continue
            l = lab[tuple(f.i[I].T)]; c = np.bincount(l); bad = I[c[l] < small]
            if not len(bad): continue
            P = np.concatenate([h.P[J] for h, J in zip(self.F, full) if h is not f and len(J)] or [np.full((1, 3), 9.)]); near = cKDTree(P).query(f.P[bad], distance_upper_bound=VC * 1.3)[0] < 9; lb = lab[tuple(f.i[bad].T)]; f.pal[bad[~np.isin(lb, lb[near])]] = 0

    def build(self, out):
        self.flesh(); self.dress(); self.finish(); self.sweep(); parts = []
        for f in self.F:
            m = f.pal > 0; W = f.W[m]; o = np.argpartition(-W, 1, axis=1)[:, :2]; w = np.take_along_axis(W, o, 1); sw = w[:, 1] > w[:, 0]; o[sw] = o[sw][:, ::-1]; w[sw] = w[sw][:, ::-1]; st = np.where(f.d[m] < -3 * f.v, 16, 4); w1 = np.minimum(np.round(127 * w[:, 1] / (w.sum(1) + 1e-9) / st) * st, 127).astype(np.uint8)
            A = [np.zeros(f.g.n, np.uint8) for _ in range(3)]; i = f.i[m]; b1 = np.where(w1 > 2, o[:, 1], o[:, 0]); w1 = np.where(w1 > 2, w1, 0)
            for arr, val in zip(A, (f.pal[m], o[:, 0] | (b1 << 4), w1)): arr[tuple(i.T)] = val
            parts.append(dict(grid=f.g, pal=A[0], bones=A[1], w=A[2], name=f.name))
        bones = []
        for b in BONES:
            a, c = (np.array(q) for q in self.sk[b]); q = self.sp[self.sw[:, BI[b]] > .6]; u = (c - a) / np.linalg.norm(c - a); r = q - a; r = r - (r @ u)[:, None] * u
            bones.append(dict(name=b, parent=BI[PARENT[b]] if PARENT[b] else -1, head=a.round(4).tolist(), tail=c.round(4).tolist(), radius=round(float(np.percentile(np.linalg.norm(r, axis=1), 60)), 4), lo=np.percentile(q, 2, 0).round(4).tolist(), hi=np.percentile(q, 98, 0).round(4).tolist()))
        meta = dict(kind="person", grips={}, eye=[0, float(self.ey), float(self.ez)])
        for S, s in (("L", "l"), ("R", "r")):
            fw, ac, pm = self.h.palm[S]; k = (self.h.head(f"finger2-1.{S}") + self.h.head(f"finger5-1.{S}")) / 2; meta["grips"][s] = dict(pos=(k + pm * .026 - fw * .002).round(4).tolist(), axis=ac.round(4).tolist(), fwd=fw.round(4).tolist(), palm=pm.round(4).tolist())
        self.parts = parts; return save_lvx(out, self.pal, parts, bones, meta)


if __name__ == "__main__":
    out = sys.argv[1]; defs = json.load(open(f"{HERE}/people.json")); os.makedirs(out, exist_ok=True)
    for name in sys.argv[2:] or [k for k in defs if k[0] != "_"]:
        t = time.time(); kind, _, seed = name.partition(":"); bare = kind.endswith("_taken"); kind = kind.removesuffix("_taken"); d = vary(defs, kind, int(seed)) if seed else defs[kind]; d = taken(d) if bare else d; name = name.replace(":", "_"); b = Body(d, os.environ.get("PART")); n = b.build(f"{out}/{name}.lvx"); print(name, f"{n/1e6:.2f} MB", f"{time.time()-t:.1f}s", len(b.pal.e), "colours", flush=True)
