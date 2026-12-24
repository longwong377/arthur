"""Builds voxel people: real anatomy inside, fitted gear outside.

usage: people.py out_dir [name ...]   (definitions in people.json)
"""
import json, os, sys, time
import numpy as np
from scipy import ndimage as ndi
from scipy.spatial import cKDTree, ConvexHull
from human import Human, BONES, BI, PARENT
from vox import Grid, Palette, sample_tris, patch, noise, hash3, save_lvx, preview

VC, VF = .006, .003
sstep = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a + 1e-12), 0, 1))


def capsule(P, a, b, ra, rb=None):
    rb = ra if rb is None else rb
    ab = b - a; q = P - a; t = np.clip((q @ ab) / (ab @ ab + 1e-12), 0, 1); q -= t[:, None] * ab
    return np.sqrt(np.einsum("ij,ij->i", q, q)) - (ra + (rb - ra) * t), t


class Field:
    """Everything a layer needs to know about a set of voxels."""

    def __init__(self, b, grid, keep, reach, fine):
        h = b.h; self.b = b; self.g = grid; self.v = grid.v; self.fine = fine
        ins = grid.solid(b.sp)
        dout = ndi.distance_transform_edt(~ins) * grid.v; din = ndi.distance_transform_edt(ins) * grid.v
        sd = np.where(ins, -din + grid.v * .5, dout - grid.v * .5)
        near = sd < reach
        if not fine:                                                # skirts and belts stand off the body; nothing else does
            Y = (np.arange(grid.n[1]) + grid.o[1]) * grid.v; X = np.abs((np.arange(grid.n[0]) + grid.o[0]) * grid.v)
            near &= (sd < .046) | ((Y > .5) & (Y < 1.2))[None, :, None] & (X < .36)[:, None, None]
        i, P = grid.centers(near); k = keep(P, grid.v); i, P = i[k], P[k]
        self.i, self.P, self.d = i, P, sd[i[:, 0], i[:, 1], i[:, 2]]
        dist, nn = (b.tree if fine else b.tree_c).query(P, eps=.15 if fine else .4, workers=-1)
        if not fine: nn = b.csel[nn]
        self.W = b.sw[nn].copy(); self.eye = b.seye[nn]; self.bone = self.W.argmax(1); self.S = b.sp[nn]
        N = P - self.S; self.N = N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-9) * np.where(self.d < 0, -1, 1)[:, None]
        self.ds = self.d
        if fine == "head":
            m = ndi.gaussian_filter(ins.astype(np.float32), 5.0) > .5
            q = np.where(m, -ndi.distance_transform_edt(m), ndi.distance_transform_edt(~m)) * grid.v
            self.ds = q[i[:, 0], i[:, 1], i[:, 2]]
        self.pal = np.zeros(len(P), np.uint8)
        self.x, self.y, self.z = P.T; self.ax = np.abs(self.x); self.side = np.where(self.x > 0, 0, 1)
        self.T = np.isin(self.bone, [0, 1, 2]); self._al = {}

    def put(self, m, ramp, size=.012, seed=0, bias=0.0, big=.05):
        if not np.ndim(ramp): self.pal[m] = ramp; return
        i = np.nonzero(m)[0]
        if not len(i): return
        n = len(ramp); P = self.P[i]; b = bias[i] if np.ndim(bias) else bias
        q = .55 * patch(P, size, seed) + .45 * noise(P, big, seed + 3) + b
        self.pal[i] = ramp[np.clip((q * n).astype(int), 0, n - 1)]

    def is_b(self, *n): return np.isin(self.bone, [BI[k] for k in n])

    def along(self, n):
        if n not in self._al: self._al[n] = self._along(n)
        return self._al[n]

    def _along(self, n):
        a, b = self.b.sk[n]; ab = b - a; L = np.linalg.norm(ab); u = ab / L
        q = self.P - a; t = q @ u; r = q - t[:, None] * u
        e = np.cross(u, [0, 0, 1.0]); e /= np.linalg.norm(e); f = np.cross(e, u)
        return t / L, np.arctan2(r @ f, r @ e), np.linalg.norm(r, axis=1)


class Body:
    def __init__(self, spec):
        self.spec = spec; self.h = h = Human(spec["body"]); self.sk = h.skeleton(); self.pal = Palette()
        T = h.tris("body"); TE = h.tris("helper-l-eye", "helper-r-eye")
        p, ti, u = sample_tris(h.V, T, .0026); pe, tie, ue = sample_tris(h.V, TE, .0016)
        self.sp = np.concatenate([p, pe])
        w = (h.W[T[ti]] * u[:, :, None]).sum(1); we = (h.W[TE[tie]] * ue[:, :, None]).sum(1)
        self.sw = np.concatenate([w, we]); self.seye = np.concatenate([np.zeros(len(p), bool), np.ones(len(pe), bool)])
        self.tree = cKDTree(self.sp); self.csel = np.arange(0, len(self.sp), 6); self.tree_c = cKDTree(self.sp[self.csel])
        self.eyes = [h.V[np.unique(np.array(h.groups[g]))] for g in ("helper-l-eye", "helper-r-eye")]
        self.eyec = np.array([e.mean(0) for e in self.eyes])
        # front of the cornea
        self.ez = max(e[:, 2].max() for e in self.eyes); self.ey = self.eyec[:, 1].mean(); self.ex = self.eyec[0, 0]
        self.mouth = (h.head("oris01") + h.head("oris05")) / 2 if "oris01" in h.rig["bones"] else self.eyec.mean(0) - [0, .07, 0]
        hd = p[(w[:, 3] > .8) & (p[:, 1] > self.ey)]; self.top = hd[:, 1].max(); self.hc = np.array([0, self.ey + .01, (hd[:, 2].max() + hd[:, 2].min()) / 2])
        self.nosez = p[(w[:, 3] > .8)][:, 2].max(); m = p[(w[:, 3] > .8)]; self.nosey = m[m[:, 2].argmax(), 1]
        f = m[(np.abs(m[:, 0]) < .012) & (m[:, 2] > self.hc[2])]
        self.mz = f[np.abs(f[:, 1] - self.mouth[1]) < .012][:, 2].max()
        self.ycut = np.round((self.sk["head"][0][1] - .022) / .012) * .012

        sk = self.sk; hd_ = {}
        for s, S in (("_l", "L"), ("_r", "R")):
            a, b = sk["farm" + s]; u_ = (b - a) / np.linalg.norm(b - a); hd_[s] = (b - u_ * .012, u_)

        def which(P, v):
            c = (np.floor(P / VC) + .5) * VC                      # decide per coarse cell, so both grids agree
            r = np.zeros(len(P), np.int8); r[(c[:, 1] > self.ycut) & (np.abs(c[:, 0]) < .19)] = 1
            for k, s in ((2, "_l"), (3, "_r")): r[((c - hd_[s][0]) @ hd_[s][1] > 0) & (np.linalg.norm(c - hd_[s][0], axis=1) < .2)] = k
            return r
        lo, hi = self.sp.min(0) - .16, self.sp.max(0) + .16; lo[1] = -.012
        self.F = [Field(self, Grid(lo, hi, VC), lambda P, v: which(P, v) == 0, .1, "")]
        self.F.append(Field(self, Grid([-.19, self.ycut - .012, self.hc[2] - .27], [.19, self.top + .2, self.nosez + .1], VF), lambda P, v: which(P, v) == 1, .13, "head"))
        for k, s in ((2, "_l"), (3, "_r")):
            c = (sk["hand" + s][0] + sk["hand" + s][1]) / 2
            self.F.append(Field(self, Grid(c - .16, c + .16, VF), lambda P, v, k=k: which(P, v) == k, .03, "hand"))

    # ------------------------------------------------------------------ flesh
    def flesh(self):
        s = self.spec; pal = self.pal; sk = self.sk; h = self.h
        skin = pal.ramp("skin", s.get("skin", [214, 160, 124]), "skin", .05, .13)
        ruddy = pal.ramp("skin_ruddy", [min(255, c * f) for c, f in zip(s.get("skin", [214, 160, 124]), (.99, .88, .84))], "skin", .05, .12)
        self.line = pal("line", [26, 20, 20], "cloth")
        fat = pal.ramp("fat", [226, 186, 104], "fat", .3, .12); mus = pal.ramp("muscle", [146, 26, 26], "muscle", .45, .3)
        bone = pal.ramp("bone", [226, 214, 182], "bone", .1, .1); guts = pal.ramp("guts", [186, 98, 92], "organ", .6, .28)
        lung = pal.ramp("lung", [176, 84, 88], "organ", .5, .2); heart = pal.ramp("heart", [112, 14, 20], "heart", .6, .2)
        brain = pal.ramp("brain", [204, 150, 140], "brain", .5, .16); vess = pal.ramp("vessel", [96, 6, 12], "vessel", .7, .15); liver = pal.ramp("liver", [98, 30, 26], "organ", .6, .15)
        for f in self.F:
            P, d = f.P, f.d; ins = d < 0; sd = max(f.v * 1.05, .0032)
            f.put(ins, mus, .009, 1)
            leg = f.is_b("thigh_l", "thigh_r", "shin_l", "shin_r"); arm = f.is_b("uarm_l", "uarm_r", "farm_l", "farm_r")
            f.put(ins & (d > -sd - .0058) & ~f.is_b("head", "hand_l", "hand_r", "foot_l", "foot_r"), fat, .009, 2)
            B = lambda a, b, r, rb=None: f.put(ins & (capsule(P, np.asarray(a, float), np.asarray(b, float), r, rb)[0] < 0), bone, .01, 4)
            for n, r in (("uarm", .012), ("thigh", .0155), ("shin", .0135)):
                for S in ("_l", "_r"):
                    a, b = sk[n + S]; B(a, b, r); B(a, a, r * 1.75); B(b, b, r * 1.8)
                    side = np.array([0, 0, -.016]); q = capsule(P, a + side, b + side, .0045)[0]; f.put(ins & (q < 0), vess)
            for S in ("_l", "_r"):
                a, b = sk["farm" + S]; e = np.cross(b - a, [0, 1, 0]); e = e / np.linalg.norm(e) * .012; B(a + e, b + e, .0085); B(a - e, b - e, .0085)
                f.put(ins & (capsule(P, a, b, .004)[0] < 0), vess)
                a, b = sk["hand" + S]; fw, ac, pm = h.palm[S[1].upper()]
                for k in (-1.4, -.5, .5, 1.4): B(a, b + ac * k * .017, .0055)
                a, b = sk["foot" + S]
                for k in (-1, 0, 1): B(a - [0, .03, .02], b + np.array([k * .016, 0, 0]), .008)
            # trunk
            pv, ab, ch, hd = (np.array(sk[k][0]) for k in ("pelvis", "abdomen", "chest", "head"))
            for a, b in ((pv, ab), (ab, ch), (ch, hd), (hd, np.array([0, self.ey - .015, self.hc[2] - .02]))): B(a - [0, 0, .022], b - [0, 0, .022], .0185)
            y0, y1 = ch[1] - .04, hd[1] - .05; rib = f.T & (f.y > y0) & (f.y < y1)
            cage = rib & (d < -.017) & (d > -.027); lane = ((f.y + .35 * np.abs(f.z) - y0) / .026) % 1
            f.put(cage & (lane < .52), bone, .01, 4)
            cav = f.T & (d < -.027) & (f.y > y0) & (f.y < y1 - .02); f.put(cav, lung, .012, 5)
            f.put(cav & (np.linalg.norm((P - [.02, (y0 + y1) / 2 - .02, .03]) / [.045, .06, .04], axis=1) < 1), heart, .01, 6)
            bel = f.T & (d < -.026) & (f.y > pv[1] - .06) & (f.y <= y0) & (np.linalg.norm(P[:, [0, 2]] - [0, -.052], axis=1) > .024)
            coil = np.sin(f.x * 170 + 3 * np.sin(f.y * 70)) + np.sin(f.y * 190 + 2 * np.sin(f.x * 60 + f.z * 50)); f.put(bel, guts, .008, 8)
            f.pal[bel] = guts[np.clip((coil[bel] + 2).astype(int), 0, 3)]; f.put(bel & (f.y > y0 - .075) & (f.x < .02), liver, .01, 9)
            f.put(f.T & (d < -.02) & (capsule(P, pv - [0, 0, .035], hd - [0, .05, .02], .008)[0] < 0), vess)
            f.put(f.T & ins & (np.abs(f.y - pv[1] + .01) < .05) & (d < -.018) & (d > -.032) & ((np.abs(f.x) > .045) | (f.z < -.04)), bone, .01, 4)
            # head
            hm = f.is_b("head"); sku = hm & (P[:, 1] > self.ey - .02)
            f.put(sku & (d < -.0055) & (d > -.0135), bone, .01, 4); f.put(sku & (d <= -.0135), brain, .006, 10)
            f.pal[sku & (d <= -.0135) & (np.sin(f.x * 420 + 4 * np.sin(f.y * 160 + f.z * 190)) > .75)] = brain[0]
            jaw = hm & (P[:, 1] <= self.ey - .02) & (P[:, 1] > self.mouth[1] - .045) & (P[:, 2] > self.hc[2] - .02); f.put(jaw & (d < -.009) & (d > -.019), bone, .01, 4)
            for sgn in (-1, 1):
                a = hd + np.array([sgn * .028, -.05, .018]); b = a + np.array([sgn * .006, .11, .005]); f.put(hm & ins & (d < -.004) & (capsule(P, a, b, .0052)[0] < 0), vess)
            f.put(ins & (d >= -sd), skin, .01, 11)
            red = noise(P, .05, 21) + .25 * f.is_b("hand_l", "hand_r") + .22 * ((np.abs(f.ax - .036) < .02) & hm & (np.abs(f.y - self.nosey) < .02)) + .3 * (hm & (f.z > self.nosez - .02))
            f.put(ins & (d >= -sd) & (red > .93), ruddy, .008, 12)
        self._face(skin, ruddy)

    def _face(self, skin, ruddy):
        f = self.F[1]; pal = self.pal; s = self.spec; P = f.P; ex, ey = self.ex, self.ey; srf = (f.d < 0) & (f.d > -.0034)
        e = f.eye & (f.d < .001) & (f.d > -.006); f.pal[e] = pal("eyewhite", [226, 220, 206], "skin", .4)
        r = np.hypot(f.ax - ex, f.y - ey); iris = s.get("eyes", [92, 70, 44])
        f.pal[e & (r < .0062)] = pal("iris", iris, "skin", .5); f.pal[e & (r < .003)] = pal("pupil", [14, 12, 12], "skin", .6)
        fr = srf & (f.z > self.hc[2] + .03) & ~f.eye; u = (f.ax - ex) / .017; vv = f.y - ey
        lid = fr & (np.abs(u) < 1.05) & (np.abs(vv - (.0068 - .0042 * u * u)) < .0019); f.pal[lid] = self.line
        low = fr & (np.abs(u) < .9) & (np.abs(vv + .0062 - .003 * u * u) < .0014); f.pal[low] = ruddy[0]
        hair = pal.ramp("hair", s.get("hair", [70, 48, 32]), "hair", .05, .3); self.hair = hair
        bu = (f.ax - ex) / .021; arch = .0195 + s.get("brow", 0) - .0035 * bu * bu - .002 * bu
        br = (np.abs(bu + .05) < 1.05) & (np.abs(vv - arch) < .0044 * (1 - .35 * np.clip(bu, 0, 1))) & (f.d < .0032) & (f.d > -.0034) & (f.z > self.hc[2]); f.put(br, hair, .005, 31)
        mx, my, mz = self.mouth; mv = f.y - my; mu = f.x / .0255; face = srf & (f.z > self.mz - .034)
        lip = pal.ramp("lip", [170, 92, 80], "skin", .15, .1)
        f.put(face & (np.abs(mu) < 1) & (np.abs(mv) < .0085 * np.sqrt(np.clip(1 - mu * mu, 0, 1))), lip, .006, 32)
        f.pal[(f.d < 0) & (f.d > -.0065) & (f.z > self.mz - .034) & (np.abs(mu) < 1.08) & (np.abs(mv - .0015 * mu * mu) < .0016)] = self.line
        # stubble and beards
        k = s.get("beard", 0.0); jawl = (f.y < my + .021 - .012 * np.clip(1 - f.ax / .02, 0, 1)) | ((f.ax > .046) & (f.y < ey - .012))
        area = f.is_b("head") & jawl & (f.y > my - .065) & (f.z > self.hc[2] - .004) & ~((np.abs(mu) < 1.15) & (np.abs(mv) < .0085)) & ~((f.ax < .05) & (f.y > my + .014))
        st = area & srf & (patch(P, .003, 40) < s.get("stubble", .4)); f.put(st, skin * 0 + pal("stubble", [c * .62 + h_ * .2 for c, h_ in zip(s.get("skin", [214, 160, 124]), s.get("hair", [70, 48, 32]))], "skin"), .01)
        if k > 0:
            ln = k * (.55 + .45 * noise(P * [1, .35, 1], .012, 41)) * (.55 + .8 * sstep(my + .02, my - .05, f.y))
            m = area & (f.d >= -.002) & (f.d < ln); f.put(m, hair, .004, 42); f.pal[m & (np.sin(f.x * 700 + f.y * 60 + 3 * noise(P, .02, 4)) > .72)] = hair[0]
        if s.get("moustache"):
            for sg in (-1, 1):
                a = np.array([sg * .004, my + .0135, self.mz + .004]); b = np.array([sg * .03, my - .004, self.mz - .008]); c = np.array([sg * .036, my - s["moustache"], self.mz - .016])
                q = np.minimum(capsule(P, a, b, .0072, .0066)[0], capsule(P, b, c, .0066, .003)[0]); m = (q < 0) & (f.d > -.002); f.put(m, hair, .004, 43, .12)
                f.pal[m & (np.sin(f.x * 500 * sg + f.y * 620) > .8)] = hair[0]
        # hair on the scalp
        style = s.get("hairstyle", "short"); hl = ey + .062 - .9 * np.clip(self.hc[2] + .055 - f.z, 0, .075) + .1 * f.ax
        sc = f.is_b("head") & (f.y > hl) & (f.y > ey - .035) & ~((f.ax > .068) & (f.y < ey + .012) & (f.z > self.hc[2] - .03))
        Dr = P - self.hc; Dr /= np.linalg.norm(Dr, axis=1, keepdims=True)
        if style == "short": L = .006 + .006 * noise(P, .014, 51)
        elif style == "limed":
            a = np.arctan2(Dr[:, 0], np.hypot(Dr[:, 1], Dr[:, 2])); b = np.arctan2(-Dr[:, 2], Dr[:, 1]); q = np.stack([a * 13, b * 1.6, a * 0], 1)
            lock = noise(q, 1.0, 56); tip = noise(np.stack([a * 26, b * 7, a * 0], 1), 1.0, 57); sweep = np.clip(.42 - .75 * Dr[:, 2] + .45 * Dr[:, 1], 0, 1.2)
            L = .007 + sweep * (.012 + .075 * np.clip(lock - .22, 0, 1) + .016 * (tip - .5))
        elif style == "long": L = .013 + .009 * noise(P, .02, 52)
        else: L = np.zeros(len(P))
        m = sc & (f.d >= -.002) & (f.d < L); f.put(m, hair, .004, 53); f.pal[m & (np.sin(np.arctan2(Dr[:, 0], np.hypot(Dr[:, 1], Dr[:, 2])) * 62 + 5 * noise(P, .05, 5)) > .8)] = hair[0]
        if style == "long":
            for f2 in self.F[:2]:
                a = np.array([0, ey + .03, self.hc[2] - .06]); b = np.array([0, self.sk["head"][0][1] - .1, self.hc[2] - .135]); q, t = capsule((f2.P * [.62, 1, 1]), a, b, .046, .03)
                m = (q + .006 * noise(f2.P, .012, 54) < 0) & (f2.d > -.001) & (f2.z < self.hc[2] - .02); f2.put(m, hair, .005, 55); f2.pal[m & (np.sin(f2.x * 520 + f2.y * 40) > .75)] = hair[0]; f2.W[m] = np.eye(16)[3] * .75 + np.eye(16)[2] * .25

    # ------------------------------------------------------------------ gear
    def skirt_field(self):
        f = self.F[0]
        if hasattr(self, "_sk"): return self._sk
        g = f.g; m = np.zeros(g.n, bool); q = (f.d < 0) & (f.ax < .33) & (f.y < 1.2) & ~f.is_b("uarm_l", "uarm_r", "farm_l", "farm_r", "hand_l", "hand_r"); ii = f.i[q]; m[ii[:, 0], ii[:, 1], ii[:, 2]] = True
        D = np.full(g.n, 9., np.float32); X, Z = np.meshgrid(np.arange(g.n[0]), np.arange(g.n[2]), indexing="ij"); XZ = np.stack([X.ravel(), Z.ravel()], 1)
        for y in range(g.n[1]):
            pts = np.argwhere(m[:, y])
            if len(pts) < 10: continue
            eq = ConvexHull(pts).equations; ins = ((XZ @ eq[:, :2].T + eq[:, 2]) <= .01).all(1).reshape(X.shape)
            D[:, y] = np.where(ins, -ndi.distance_transform_edt(ins), ndi.distance_transform_edt(~ins)) * g.v
        D = ndi.gaussian_filter1d(D, 2.5, axis=1); i = f.i
        c = f.P - self.sk["pelvis"][0]; th = np.arctan2(c[:, 0], c[:, 2] + .01)
        self._sk = D[i[:, 0], i[:, 1], i[:, 2]], th; return self._sk

    def skirt(self, y0, y1, ramp, thick=.007, base=.004, amp=.012, k=11, flare=.02, seed=60, hem=None, solid=False):
        f = self.F[0]; hd, th = self.skirt_field(); t = np.clip((y1 - f.y) / (y1 - y0), 0, 1)
        w = np.sin(th * k + 2.2 * np.sin(th * 3 + seed) + 1.5 * noise(f.P, .09, seed)); off = base + flare * t + amp * t ** .7 * (.5 + .5 * w)
        yy = y0 + .012 * np.sin(th * 5 + seed) * (0 if solid else 1)
        m = (f.y > yy) & (f.y < y1) & (hd > off) & (hd < off + thick) & (f.ax < .36); f.put(m, ramp, .014, seed, .1 * 0 + 0)
        f.pal[m & (w < -.72)] = ramp[0]
        if not solid: f.pal[m & (w < -.955) & (t > .15)] = self.line
        if hem is not None: f.pal[m & (f.y < yy + .014)] = hem
        W = np.zeros((m.sum(), 16)); wt = .86 * sstep(0, .22, self.sk["pelvis"][0][1] - f.y[m]) * sstep(0, .06, f.ax[m]); L = f.x[m] > 0
        W[:, 0] = 1 - wt; W[L, BI["thigh_l"]] = wt[L]; W[~L, BI["thigh_r"]] = wt[~L]; f.W[m] = W; return m

    def tunic(self, ramp, hem=.10, sleeve=.62, t0=.0, th=.0075, skirt=True):
        pv, ch = self.sk["pelvis"][0][1], self.sk["chest"][0][1]; kn = self.sk["thigh_l"][1][1]; waist = self.sk["abdomen"][0][1]
        for f in self.F:
            tl, _, _ = f.along("uarm_l"); tr, a, r = f.along("uarm_r"); t = np.where(f.x > 0, tl, tr); arm = f.is_b("uarm_l", "uarm_r") & (t < sleeve + .02 * np.sin(a * 5))
            loose = .004 * noise(f.P, .03, 61) + arm * .008 * sstep(.1, sleeve, t)
            m = ((f.T & (f.y > pv)) | arm | (f.is_b("head") & (f.y < self.sk["head"][0][1] - .004))) & (f.d >= t0) & (f.d < t0 + th + loose); f.put(m, ramp, .014, 62)
            fold = np.sin(f.x * 60 + 10 * noise(f.P, .08, 63) + f.y * 24); f.pal[m & (fold < -.88)] = ramp[0]; f.pal[m & arm & (t > sleeve - .035)] = ramp[0]
        if skirt: self.skirt(kn + hem, waist + .02, ramp)

    def trousers(self, ramp, ramp2=None, below=.96, th=.007):
        for f in (self.F[0],):
            t = np.where(f.x > 0, f.along("shin_l")[0], f.along("shin_r")[0]); a = np.where(f.x > 0, f.along("thigh_l")[1], f.along("thigh_r")[1])
            m = (f.is_b("thigh_l", "thigh_r", "pelvis") & (f.y < self.sk["abdomen"][0][1]) | (f.is_b("shin_l", "shin_r") & (t < below))) & (f.d >= 0) & (f.d < th + .007 * noise(f.P * [1, .5, 1], .035, 64)); f.put(m, ramp, .012, 65)
            if ramp2 is not None:
                q = ((f.y / .042) % 1 < .34); q2 = ((a * 2.4) % 1 < .32); f.put(m & (q | q2), ramp2, .012, 66); f.pal[m & q & q2] = ramp2[0]
            f.pal[m & (np.sin(f.y * 80 + 8 * noise(f.P, .06, 67)) < -.93)] = ramp[0]

    def boots(self, ramp, height=.25, straps=True):
        f = self.F[0]; t = np.where(f.x > 0, f.along("shin_l")[0], f.along("shin_r")[0]); foot = f.is_b("foot_l", "foot_r")
        m = (foot | (f.is_b("shin_l", "shin_r") & (t > 1 - height))) & (f.d >= -.001) & (f.d < .0075); f.put(m, ramp, .01, 70); sole = foot & (f.d > -.01) & (f.d < .012) & (f.y < .014); f.pal[sole] = ramp[0]
        if straps: f.pal[m & (np.abs(((f.y + .4 * f.z) / .03) % 1 - .5) < .1)] = self.line

    def belt(self, ramp, metal, y=None, th=.05, apron=False, buckle=True, layer=.02):
        f = self.F[0]; hd, a = self.skirt_field(); y = y or self.sk["abdomen"][0][1] + .0; m = (np.abs(f.y - y) < th / 2) & (hd < layer) & (f.d > .001) & f.T & (f.ax < .3); f.put(m, ramp, .01, 72)
        f.pal[m & (np.abs(np.abs(f.y - y) - th / 2 + .003) < .0032)] = self.line; pl = m & (np.abs(((a * 3.2) % 1) - .5) < .17) & (np.abs(f.y - y) < th * .27) & (hd > layer - .007); f.put(pl, metal, .008, 73)
        if buckle: f.put(m & (f.z > 0) & (f.ax < .028) & (hd > layer - .012), metal, .008, 74)
        f.W[m] = np.eye(16)[0] * .6 + np.eye(16)[1] * .4
        if apron:
            for k in (-1.5, -.5, .5, 1.5):
                q = (np.abs(f.x - k * .021) < .0078) & (f.z > 0) & (f.y < y) & (f.y > y - .2) & (hd > .012 + .11 * (y - f.y)) & (hd < .021 + .11 * (y - f.y)); f.put(q, ramp, .01, 75); f.put(q & ((f.y / .026) % 1 < .45), metal, .008, 76); f.W[q] = np.eye(16)[0]
                f.pal[q & (np.abs(np.abs(f.x - k * .021) - .0065) < .0015)] = self.line

    def mail(self, y0=None, sleeve=.55, t0=.009, th=.0068, dag=False):
        R = self.pal.ramp("mail", [124, 128, 134], "mail", .55, .34); kn = self.sk["thigh_l"][1][1]; y0 = y0 or kn + .2; w = self.sk["abdomen"][0][1]
        def ring(f, m):
            a = np.floor(f.y / f.v).astype(int); b = np.floor((f.x + f.z * .7) / f.v + .5 * (a % 2)).astype(int); q = (a + b) % 2
            f.pal[m] = R[np.clip(1 + q + (patch(f.P, .03, 80) > .72) * 1 - (noise(f.P, .05, 81) > .66), 0, 3)][m]; f.pal[m & (a % 6 == 0) & (q == 0)] = R[0]
        for f in self.F:
            t = np.where(f.x > 0, f.along("uarm_l")[0], f.along("uarm_r")[0]); arm = f.is_b("uarm_l", "uarm_r") & (t < sleeve)
            m = ((f.T & (f.y > w - .02)) | arm) & (f.d >= t0) & (f.d < t0 + th + .003 * noise(f.P, .05, 82)) & (f.y < self.sk["head"][0][1] - .03); ring(f, m); f.pal[m & arm & (t > sleeve - .03)] = R[0]
            # shoulder doubling with a leather edge
            sh = f.T & (f.y > self.sk["chest"][1][1] - .16) & (f.ax > .055) & (f.ax < .15) & (f.d >= t0 + th) & (f.d < t0 + th * 2) & (f.y < self.sk["head"][0][1] - .03); ring(f, sh); f.pal[sh & ((f.ax < .066) | (f.ax > .139) | (f.y < self.sk["chest"][1][1] - .148))] = self.pal.ramp("leather", [92, 58, 34], "leather")[1]
        m = self.skirt(y0, w, R, .0068, .012, .006, 9, .012, 83, solid=True); ring(self.F[0], m); self.F[0].pal[m & (self.F[0].y < y0 + .012)] = R[0]

    def segmentata(self, t0=.009):
        S = self.pal.ramp("plate", [150, 158, 170], "plate", .7, .2); Br = self.pal.ramp("brass", [186, 146, 66], "bronze", .7, .22); w = self.sk["abdomen"][0][1] + .01; top = self.sk["chest"][1][1] - .165
        for f in self.F:
            fr = ((f.y - w) / .0305) % 1; th = .0062 + .0062 * (fr < .55); g = f.T & (f.y > w) & (f.y < top) & (f.d >= t0) & (f.d < t0 + th); f.put(g, S, .02, 90, .12 * (fr < .6)); f.pal[g & (fr > .8)] = self.line
            f.put(g & (f.ax < .016) & (fr < .75) & (fr > .2) & (np.abs(f.z) > .03), Br, .006, 91); f.pal[g & (f.ax < .003)] = self.line
            up = f.T & (f.y >= top) & (f.y < self.sk["head"][0][1] - .03) & (f.d >= t0) & (f.d < t0 + .0065); f.put(up, S, .026, 92, .1); f.pal[up & ((f.ax < .003) | (np.abs(f.y - top - .052) < .0035) | (np.abs(f.ax - .085) < .003))] = self.line
            f.put(up & (np.abs(f.ax - .055) < .011) & (np.abs(f.y - top - .026) < .008), Br, .006, 93); f.put(up & (np.abs(f.ax - .055) < .008) & (np.abs(f.y - top - .085) < .008), Br, .006, 93)
            t, a, r = (np.where(f.x > 0, p, q) for p, q in zip(f.along("uarm_l"), f.along("uarm_r"))); arm = f.is_b("uarm_l", "uarm_r")
            s = np.where(arm, .135 + t * .27, f.ax - .062); out = (f.N @ np.array([0, 1, 0.])) + .75 * np.sign(f.x) * f.N[:, 0]; fr = (s / .038) % 1
            m = (arm | (f.T & (f.y > top + .06) & (f.ax > .062))) & (s < .285) & (out > .05) & (f.d >= t0 + .003) & (f.d < t0 + .012 + .0065 * (fr > .4)) & (f.y < self.sk["head"][0][1] - .012)
            f.put(m, S, .02, 94, .16 * (fr > .45)); f.pal[m & (fr > .4) & (fr < .53)] = self.line; f.put(m & (np.abs(f.z - self.sk["uarm_l"][0][2]) < .007) & (fr > .55) & (fr < .85), Br, .006, 95)

    def scarf(self, ramp):
        for f in self.F[:2]:
            y = self.sk["head"][0][1]; m = (f.is_b("head", "chest")) & (f.y > y - .03 - .35 * np.clip(f.z, 0, .06)) & (f.y < y + .022) & (f.ax < .1) & (f.d >= 0) & (f.d < .015 + .005 * np.sin(f.y * 420)); f.put(m, ramp, .01, 100); f.pal[m & (np.sin(f.y * 420 + 5 * f.x) < -.8)] = ramp[0]
        f = self.F[0]; c = self.sk["head"][0]; q = capsule(f.P, c + [0, -.03, .075], c + [.012, -.13, .125], .017, .024)[0]; m = (q < 0) & (f.d > .012); f.put(m, ramp, .01, 101); f.W[m] = np.eye(16)[2]

    def bracers(self, ramp, a0=.55, a1=.98):
        for f in self.F:
            t = np.where(f.x > 0, f.along("farm_l")[0], f.along("farm_r")[0]); m = f.is_b("farm_l", "farm_r", "hand_l", "hand_r") & (t > a0) & (t < a1) & (f.d >= 0) & (f.d < .0068); f.put(m, ramp, .01, 105); f.pal[m & ((np.abs(t - a0 - .03) < .012) | (np.abs(t - a1 + .03) < .012))] = self.line

    def helmet(self, style="gallic", crest=None):
        f = self.F[1]; ey, c = self.ey, self.hc; ds = f.ds; M = self.pal.ramp("helm", [158, 162, 168] if style != "bronze" else [180, 138, 62], "plate", .75, .22); Br = self.pal.ramp("brass", [186, 146, 66], "bronze", .7, .22); lea = self.pal.ramp("leather", [92, 58, 34], "leather"); zz = f.z - c[2]
        a = np.arctan2(f.x, zz); back = sstep(.02, -.06, zz); rim = ey + .031 - .052 * back; f.pal[(f.y > rim - .006) & (f.d > 0) & (ds < .03)] = 0
        bowl = (f.y > rim) & (ds >= .004) & (ds < .013) & (f.y > ey - .06); f.put(bowl, M, .016, 110, .08); f.put((f.y > rim) & (f.d > -.001) & (ds < .004), lea, .01, 111)
        rib = bowl | ((f.y > rim) & (ds >= .013) & (ds < .0165)); hy = f.y - rim
        for lo, hi in ((.0, .011), (.05, .056)): q = rib & (hy > lo) & (hy < hi); f.put(q, Br if lo == 0 else M, .01, 112); f.pal[(ds >= .0125) & (ds < .0165) & (np.abs(hy - hi - .0015) < .0017) & (f.y > rim)] = self.line
        for k in range(3): q = rib & (zz < -.02) & (np.abs(hy - .02 - k * .0085) < .0021); f.pal[q] = self.line
        pk = (np.abs(a) < 1.15) & (np.abs(f.y - rim - .012 - .25 * np.clip(ds, 0, .03)) < .0045) & (ds > .008) & (ds < .034 * np.cos(a * .9)); f.put(pk, Br, .01, 113)
        ng = (zz < .012) & (ds > .003) & (ds < .056 * sstep(.02, -.055, zz) + .01); slope = rim - .012 - .42 * np.clip(ds, 0, .1); q = ng & (np.abs(f.y - slope) < .0062); f.put(q, M, .014, 114); f.pal[q & (np.abs((ds / .017) % 1 - .5) < .1) & (f.y > slope)] = self.line
        col = (zz < 0) & (ds > .003) & (ds < .0115) & (f.y > slope) & (f.y <= rim); f.put(col, M, .014, 115)
        my = self.mouth[1]; edge = c[2] + .062 - .03 * np.exp(-((f.y - my) / .014) ** 2) - .034 * np.exp(-((f.y - ey) / .017) ** 2) - .3 * np.clip(my - .02 - f.y, 0, .05)
        ck = (f.ax > .02) & (f.z > c[2] - .012) & (f.z < edge) & (f.y <= rim + .004) & (f.y > my - .052) & (f.d > .0005) & (ds < .013) & (ds > -.012); f.put(ck, M, .014, 116, .05); f.pal[ck & ((np.abs(f.z - edge) < .0032) | (f.z < c[2] - .0085))] = self.line; f.put(ck & (np.hypot(f.z - c[2] - .022, f.y - my - .012) < .0075), Br, .005, 117)
        if crest:
            R = self.pal.ramp("crest", crest, "hair", .05, .34); r = np.hypot(zz + .008, f.y - ey - .012); an = np.arctan2(f.y - ey - .012, zz + .008); m = (f.ax < .017) & (ds > .028) & (r < .183 - .012 * np.abs(np.sin(an * 14))) & (an > .62) & ((an < np.pi + .1)); m |= (f.ax < .017) & (ds > .028) & (r < .183) & (an < -2.75)
            f.put(m, R, .012, 118); f.pal[m & (np.abs(((an * 9.5) % 1) - .5) < .1)] = self.line; h = (f.ax < .009) & (ds > .011) & (ds <= .028) & (an > .7); f.put(h, Br, .01, 119)
        g = (f.y > ey - .1) & (ds > .003) & (f.pal > 0) & (f.d > .001); f.W[g] = np.eye(16)[3]

    def torc(self):
        G = self.pal.ramp("gold", [206, 160, 62], "bronze", .8, .24); y = self.sk["head"][0][1] - .012
        for f in self.F[:2]:
            c = np.array([0, y, .012]); tilt = .25 * (f.z - c[2]); r = np.hypot((f.x) / 1.0, (f.z - c[2]) / 1.05); m = (f.y > y - .05) & (np.hypot(r - .084, f.y - y + tilt) < .0098) & ~((f.ax < .02) & (f.z > 0)); f.put(m, G, .008, 120); f.pal[m & (np.sin(np.arctan2(f.x, f.z) * 44 + f.y * 500) > .72)] = G[0]
            for sg in (-1, 1): q = np.linalg.norm(f.P - [sg * .024, y - .022, .1], axis=1) < .0135; f.put(q, G, .008, 121); f.W[q] = np.eye(16)[2]
            f.W[m] = np.eye(16)[2]

    def rings(self, bone, ts, w=.022):
        G = self.pal.ramp("bronze", [168, 116, 52], "bronze", .75, .26)
        for f in self.F:
            t = f.along(bone)[0]; m = np.zeros(len(t), bool)
            for q in ts: m |= np.abs(t - q) < w
            m &= f.is_b(bone) & (f.d >= 0) & (f.d < .0072); f.put(m, G, .008, 122); f.pal[m & (np.sin(t * 260) > .7)] = G[0]

    def woad(self, seed=0, face=True):
        B = self.pal.ramp("woad", [44, 78, 128], "skin", .05, .2); ch = self.sk["chest"][0][1]; N = self.sk["chest"][1][1]
        def spiral(u, v, r, arms, tw): q = np.hypot(u, v); return (q < r) & (np.sin(np.arctan2(v, u) * arms + tw * q / r) > .25) & (q > r * .1)
        for f in self.F:
            s = (f.d < 0) & (f.d > -max(f.v * 1.05, .0032)); fr = f.z > .0; m = f.T & fr & (spiral(f.ax - .085, f.y - N + .17, .062, 1, 15) | spiral(f.x, f.y - ch + .02, .05, 3, 6)); m |= f.T & ~fr & (spiral(f.x, f.y - N + .16, .085, 3, 7) | (f.ax < .012) & (f.y < N - .25) | (np.abs((np.abs(f.x) * 1.2 + f.y - ch) % .05 - .025) < .006) & (f.ax < .1) & (f.y < N - .25))
            for n in ("uarm_l", "uarm_r", "farm_l", "farm_r"):
                t, a, r = f.along(n); arm = f.is_b(n); m |= arm & ((np.abs(np.sin(t * 9 + 1.1 * np.sin(a * 2 + seed))) < .2) if "uarm" in n else (np.abs((t * 5) % 1 - .5) < .14) | (np.abs(np.sin(a * 2.5 + t * 8)) < .16))
            if face and f.fine == "head":
                e = self.ey; m |= f.is_b("head") & (f.z > self.hc[2]) & ((np.abs(f.ax - self.ex - .002) < .0065) & (f.y < e - .008) & (f.y > self.mouth[1] - .03) | (np.abs(f.y - e - .001 + .2 * f.ax) < .0085) & (f.ax > .012) & ~f.eye | (np.abs(f.ax - .008) < .0035) & (f.y > e + .012))
            f.put(m & s & ~np.isin(f.pal, self.hair), B, .008, 130)

    def fur(self, ramp):
        for f in self.F[:2]:
            y = self.sk["chest"][1][1]; m = (f.T | f.is_b("uarm_l", "uarm_r")) & (f.y > y - .11 - .06 * (f.z < 0) + .03 * np.sin(f.x * 50)) & (f.y < y - .012) & (f.d > .004) & (f.d < .024 + .016 * patch(f.P * [1, .4, 1], .01, 140)) & ~((f.ax < .05) & (f.z > 0)); f.put(m, ramp, .007, 141); f.pal[m & (patch(f.P * [1, .35, 1], .007, 142) > .86)] = ramp[0]

    # ------------------------------------------------------------------ out
    def build(self, out):
        self.flesh(); L = lambda n, c, m="cloth", g=0.: self.pal.ramp(n, c, m, g)
        for g in self.spec["gear"]:
            a = dict(g); k = a.pop("k")
            for q in ("ramp", "metal", "ramp2"):
                if q in a: a[q] = L(*a[q])
            getattr(self, k)(**a)
        parts = []
        for n, f in zip(("body", "head", "hand_l", "hand_r"), self.F):
            m = f.pal > 0; W = f.W[m]; o = np.argsort(-W, 1)[:, :2]; w = np.take_along_axis(W, o, 1); w1 = np.round(127 * w[:, 1] / (w.sum(1) + 1e-9)).astype(np.uint8)
            A = [np.zeros(f.g.n, np.uint8) for _ in range(3)]; i = f.i[m]; b1 = np.where(w1 > 2, o[:, 1], o[:, 0]); w1 = np.where(w1 > 2, w1, 0)
            for arr, val in zip(A, (f.pal[m], o[:, 0] | (b1 << 4), w1)): arr[i[:, 0], i[:, 1], i[:, 2]] = val
            parts.append(dict(grid=f.g, pal=A[0], bones=A[1], w=A[2], name=n))
        bones = []
        for b in BONES:
            a, c = (np.array(q) for q in self.sk[b]); q = self.sp[self.sw[:, BI[b]] > .6]; u = (c - a) / np.linalg.norm(c - a); r = q - a; r = r - (r @ u)[:, None] * u
            bones.append(dict(name=b, parent=BI[PARENT[b]] if PARENT[b] else -1, head=a.round(4).tolist(), tail=c.round(4).tolist(), radius=round(float(np.percentile(np.linalg.norm(r, axis=1), 60)), 4), lo=np.percentile(q, 2, 0).round(4).tolist(), hi=np.percentile(q, 98, 0).round(4).tolist()))
        meta = dict(kind="person", grips={}, eye=[0, float(self.ey), float(self.ez)])
        for S, s in (("L", "l"), ("R", "r")):
            fw, ac, pm = self.h.palm[S]; k = (self.h.head(f"finger2-1.{S}") + self.h.head(f"finger5-1.{S}")) / 2; meta["grips"][s] = dict(pos=(k + pm * .026 - fw * .002).round(4).tolist(), axis=ac.round(4).tolist(), fwd=fw.round(4).tolist(), palm=pm.round(4).tolist())
        self.parts = parts; n = save_lvx(out, self.pal, parts, bones, meta); return n


if __name__ == "__main__":
    out = sys.argv[1]; defs = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "people.json"))); os.makedirs(out, exist_ok=True)
    for name in sys.argv[2:] or defs:
        t = time.time(); b = Body(defs[name]); n = b.build(f"{out}/{name}.lvx"); print(name, f"{n/1e6:.2f} MB", f"{sum(int((p['pal']>0).sum()) for p in b.parts)} voxels", f"{time.time()-t:.1f}s", len(b.pal.e), "colours", flush=True)
        if os.environ.get("PREVIEW"):
            from PIL import Image
            q = os.environ["PREVIEW"]; ims = []
            for v in ("front", "back", "left"): preview(f"{q}/_{name}{v}.png", b.pal, b.parts, v); ims.append(Image.open(f"{q}/_{name}{v}.png"))
            c = b.hc; preview(f"{q}/_{name}f.png", b.pal, b.parts[1:2], "front", 4, (c - [.16, .2, .3], c + [.16, .22, .3])); ims.append(Image.open(f"{q}/_{name}f.png"))
            H = max(i.height for i in ims); I = Image.new("RGB", (sum(i.width for i in ims), H), (120, 132, 140)); x = 0
            for i in ims: I.paste(i, (x, H - i.height)); x += i.width
            I.save(f"{q}/{name}.png")
