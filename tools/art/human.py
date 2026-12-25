"""Adult human base bodies for Last Lamp North.

Source mesh: MakeHuman base mesh, targets and weights (CC0 1.0). Only the
"young adult" (25) and "old" (90) age shapes are ever loaded: every body in the
game is an adult (master prompt 23.5).

Bind space: metres, Y up, facing +Z, the character's left is +X.
"""
import json, os
import numpy as np
from scipy.optimize import minimize

MH = os.environ.get("MAKEHUMAN_DIR", "/opt/mh/makehuman") + "/data/"

BONES = ["pelvis", "abdomen", "chest", "head",
         "uarm_l", "farm_l", "hand_l", "uarm_r", "farm_r", "hand_r",
         "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]
PARENT = {"pelvis": None, "abdomen": "pelvis", "chest": "abdomen", "head": "chest",
          "uarm_l": "chest", "farm_l": "uarm_l", "hand_l": "farm_l",
          "uarm_r": "chest", "farm_r": "uarm_r", "hand_r": "farm_r",
          "thigh_l": "pelvis", "shin_l": "thigh_l", "foot_l": "shin_l",
          "thigh_r": "pelvis", "shin_r": "thigh_r", "foot_r": "shin_r"}
BI = {b: i for i, b in enumerate(BONES)}


def _map_bone(n):
    side = "_l" if n.endswith(".L") else "_r" if n.endswith(".R") else ""
    s = n[:-2] if side else n
    if s in ("root", "pelvis", "spine05"): return "pelvis"
    if s in ("spine04", "spine03"): return "abdomen"
    if s in ("spine02", "spine01", "breast", "clavicle", "shoulder01"): return "chest"
    if s.startswith("upperarm"): return "uarm" + side
    if s.startswith("lowerarm"): return "farm" + side
    if s.startswith(("wrist", "finger", "metacarpal")): return "hand" + side
    if s.startswith("upperleg"): return "thigh" + side
    if s.startswith("lowerleg"): return "shin" + side
    if s.startswith(("foot", "toe")): return "foot" + side
    return "head"


_base = None


def _load_base():
    global _base
    if _base: return _base
    V, groups, cur = [], {}, None
    for l in open(MH + "3dobjs/base.obj"):
        if l.startswith("v "): V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith("g "): cur = groups.setdefault(l[2:].strip(), [])
        elif l.startswith("f "): cur.append([int(t.split("/")[0]) - 1 for t in l.split()[1:]])
    rig = json.load(open(MH + "rigs/default.mhskel"))
    wts = json.load(open(MH + "rigs/default_weights.mhw"))["weights"]
    _base = np.array(V), groups, rig, wts
    return _base


_tcache = {}


def _target(path):
    if path not in _tcache:
        I, D = [], []
        for l in open(MH + "targets/" + path + ".target"):
            if l[0] in "#\n": continue
            p = l.split(); I.append(int(p[0])); D.append([float(x) for x in p[1:4]])
        _tcache[path] = np.array(I, int), np.array(D).reshape(-1, 3)
    return _tcache[path]


class Human:
    """p: gender(0 f..1 m) age(25..70) muscle(0..1) weight(0..1) height(0..1)
    proportions(0..1) ethnic{african,asian,caucasian} detail{target: amount}"""

    def __init__(self, p):
        base, self.groups, self.rig, wts = _load_base()
        V = base.copy(); self.R = base * .1         # rest: every face and body mapped back to one, so paint lands on the same feature

        def add(path, w):
            if abs(w) < 1e-4: return
            i, d = _target(path); V[i] += d * w

        g = p.get("gender", 1.0); gend = {"male": g, "female": 1 - g}
        old = np.clip((p.get("age", 28) - 25) / 65.0, 0, 1); ages = {"young": 1 - old, "old": old}
        tri = lambda x: {"min": max(0, 1 - 2 * x), "average": 1 - abs(2 * x - 1), "max": max(0, 2 * x - 1)}
        mus, wei = tri(p.get("muscle", .7)), tri(p.get("weight", .5))
        h = p.get("height", .5) * 2 - 1; pr = p.get("proportions", .7) * 2 - 1
        for gn, gw in gend.items():
            for an, aw in ages.items():
                if gw * aw < 1e-4: continue
                for en, ew in p.get("ethnic", {"caucasian": 1.0}).items():
                    add(f"macrodetails/{en}-{gn}-{an}", gw * aw * ew)
                for mn, mw in mus.items():
                    for wn, ww in wei.items():
                        w = gw * aw * mw * ww
                        if w < 1e-4: continue
                        k = f"{gn}-{an}-{mn}muscle-{wn}weight"
                        add(f"macrodetails/universal-{k}", w)
                        add(f"macrodetails/height/{k}-{'max' if h > 0 else 'min'}height", w * abs(h))
                        add(f"macrodetails/proportions/{k}-{'ideal' if pr > 0 else 'uncommon'}proportions", w * abs(pr))
        for t, w in p.get("detail", {}).items(): add(t, w)
        for t, w in p.get("both", {}).items(): add(t.format("l"), w); add(t.format("r"), w * p.get("skew", 1.0))
        for e in ("left", "right"): add(f"expression/units/caucasian/eye-{e}-opened-up", p.get("eye_open", .7))
        V *= 0.1
        body = np.unique(np.concatenate([np.array(f) for f in self.groups["body"]]))
        V[:, 1] -= V[body, 1].min()
        self.V = V
        self.J = {k: V[idx].mean(0) for k, idx in self.rig["joints"].items()}
        # weights merged to the game skeleton
        W = np.zeros((len(V), 16))
        self.wfine = {}
        for bn, lst in wts.items():
            a = np.array(lst)
            ii = a[:, 0].astype(int); W[ii, BI[_map_bone(bn)]] += a[:, 1]
            self.wfine[bn] = (ii, a[:, 1])
        s = W.sum(1, keepdims=True); W[s[:, 0] < 1e-6, 0] = 1; s = W.sum(1, keepdims=True)
        self.W = W / s
        self._fists()

    def head(self, b): return self.J[self.rig["bones"][b]["head"]]
    def tail(self, b): return self.J[self.rig["bones"][b]["tail"]]

    def _fists(self):
        """Close both hands round a handle, thumb across the fingers. The game's hands always hold or brace."""
        self.palm = {}; self.finger = np.zeros(len(self.V), int)
        for S in "LR":
            for f in range(1, 6):
                for seg in (1, 2, 3): ii, w = self.wfine[f"finger{f}-{seg}.{S}"]; self.finger[ii[w > .5]] = f
            wrist = self.head("wrist." + S)
            k = {f: self.head(f"finger{f}-1.{S}") for f in range(1, 6)}
            fwd = _norm((k[2] + k[5]) / 2 - wrist)
            across = k[2] - k[5]; across = _norm(across - fwd * across.dot(fwd))
            palm = np.cross(across, fwd) * (1 if S == "L" else -1)          # points out of the palm
            tip = self.tail(f"finger3-3.{S}") - k[3]
            if palm.dot(tip - fwd * tip.dot(fwd)) < 0 and abs(palm.dot(tip)) > .004: palm = -palm
            self.palm[S] = (fwd, across, palm)
            axis = _norm(np.cross(fwd, palm)); mid = {}
            for f in range(2, 6):
                M = np.eye(4)
                for seg, ang in ((1, 74 + 3 * (f - 2)), (2, 92), (3, 62)):
                    b = f"finger{f}-{seg}.{S}"
                    M = M @ _rot_about(self.head(b), axis, np.radians(ang)); self._xf(b, M)
                    if seg == 2: q = (self.head(b) + self.tail(b)) / 2; mid[f] = M[:3, :3] @ q + M[:3, 3]
            # the thumb: turn its three joints until the pad rests on the index and middle fingers
            want = mid[2] * .45 + mid[3] * .55 + palm * .017; knee = mid[2] + palm * .012 + across * .019
            bs = [f"finger1-{q}.{S}" for q in (1, 2, 3)]; end = self.tail(bs[2]); ax = _norm(np.cross(end - k[1], want - k[1])); ay = _norm(np.cross(ax, end - k[1]))

            def chain(a):
                M = _rot_about(k[1], ax, a[0]) @ _rot_about(k[1], ay, a[1]); out = [M]
                for q, g in ((1, a[2]), (2, a[3])): M = M @ _rot_about(self.head(bs[q]), ax, g); out.append(M)
                return out

            def miss(a):
                M = chain(a); t = M[2][:3, :3] @ end + M[2][:3, 3]; j = M[2][:3, :3] @ self.head(bs[2]) + M[2][:3, 3]
                return np.sum((t - want) ** 2) + .6 * np.sum((j - knee) ** 2) + 1e-5 * (a[1] ** 2 + a[2] ** 2 + a[3] ** 2) + 1e-3 * (min(0, a[2]) ** 2 + min(0, a[3]) ** 2)
            best = minimize(miss, [.4, 0, .4, .4], method="Nelder-Mead", options=dict(maxiter=600)).x
            for b, M in zip(bs, chain(best)): self._xf(b, M)

    def _xf(self, b, M):
        ii, w = self.wfine[b]
        if not hasattr(self, "V0"): self.V0 = self.V.copy()
        p = self.V0[ii]; q = p @ M[:3, :3].T + M[:3, 3]
        self.V[ii] += (q - p) * w[:, None]

    def tris(self, *names):
        out = []
        for n in names:
            for f in self.groups[n]:
                out.append(f[:3])
                if len(f) == 4: out.append([f[0], f[2], f[3]])
        return np.array(out)

    def skeleton(self):
        J = {}
        J["pelvis"] = (self.head("spine05"), self.head("spine04"))
        J["abdomen"] = (self.head("spine04"), self.head("spine02"))
        J["chest"] = (self.head("spine02"), self.head("neck01"))
        J["head"] = (self.head("neck01"), self.tail("head"))
        for S, s in (("L", "_l"), ("R", "_r")):
            J["uarm" + s] = (self.head("upperarm01." + S), self.head("lowerarm01." + S))
            J["farm" + s] = (self.head("lowerarm01." + S), self.head("wrist." + S))
            J["hand" + s] = (self.head("wrist." + S), self.head("finger3-1." + S))
            J["thigh" + s] = (self.head("upperleg01." + S), self.head("lowerleg01." + S))
            J["shin" + s] = (self.head("lowerleg01." + S), self.head("foot." + S))
            J["foot" + s] = (self.head("foot." + S), self.head("toe2-1." + S))
        return J


def _norm(v): return v / (np.linalg.norm(v) + 1e-9)


def _rot_about(p, axis, a):
    x, y, z = axis; c, s = np.cos(a), np.sin(a); C = 1 - c
    R = np.array([[c + x*x*C, x*y*C - z*s, x*z*C + y*s], [y*x*C + z*s, c + y*y*C, y*z*C - x*s], [z*x*C - y*s, z*y*C + x*s, c + z*z*C]])
    M = np.eye(4); M[:3, :3] = R; M[:3, 3] = p - R @ p
    return M
