"""Weapons, shields and props. Modelled in Blender, then turned into voxels.

usage: things.py out_dir [name ...]
Weapon space: grip at the origin, blade along +Y, true edge towards +Z.
Shield space: grip at the origin, face towards +Z, up is +Y.
"""
import math, os, sys
import numpy as np
import bpy
from vox import Grid, Palette, sample_tris, patch, noise, save_lvx, preview


# ---------------------------------------------------------------- Blender side
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)


def mesh(name, V, F, **tag):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(map(int, f)) for f in F]); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for k, v in tag.items(): o[k] = v
    return o


def lathe(name, prof, seg=28, axis="y", **tag):
    """prof: [(radius, height)] revolved round an axis."""
    V, F = [], []
    for r, h in prof:
        for k in range(seg):
            a = 2 * math.pi * k / seg; p = (r * math.cos(a), h, r * math.sin(a)); V.append(p if axis == "y" else (p[0], p[2], p[1]) if axis == "z" else (p[1], p[0], p[2]))
    for i in range(len(prof) - 1):
        for k in range(seg): F.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    F += [tuple(range(seg)), tuple(range((len(prof) - 1) * seg, len(prof) * seg))]; return mesh(name, V, F, **tag)


def loft(name, secs, **tag):
    """secs: list of (centre, [(x, z) ...]) stacked along Y."""
    V, F = [], []; n = len(secs[0][1])
    for c, pts in secs: V += [(c[0] + x, c[1], c[2] + z) for x, z in pts]
    for i in range(len(secs) - 1): F += [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for k in range(n)]
    F += [tuple(range(n)), tuple(range((len(secs) - 1) * n, len(secs) * n))]; return mesh(name, V, F, **tag)


def box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, **tag):
    x, y, z = (s / 2 for s in size); V = [(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    o = mesh(name, V, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], **tag); o.location = loc; o.rotation_euler = rot
    if bevel: m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = 2
    return o


def sheet(name, w, h, curve, outline, thick, n=40, dish=0.0, **tag):
    """A curved board: shields. outline(u, v) -> keep; u, v in -1..1"""
    V, F, ix = [], [], {}
    for j in range(n + 1):
        for i in range(n + 1):
            u, v = 2 * i / n - 1, 2 * j / n - 1; a = u * w / 2
            z = -(1 - math.cos(a / curve)) * curve if curve else 0; x = math.sin(a / curve) * curve if curve else a
            V.append((x, v * h / 2, z - dish * (u * u + v * v)))
    for j in range(n):
        for i in range(n):
            if outline((2 * i + 1) / n - 1, (2 * j + 1) / n - 1): k = j * (n + 1) + i; F.append((k, k + 1, k + n + 2, k + n + 1))
    o = mesh(name, V, F, **tag); m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = thick; m.offset = 0; return o


def tris(o):
    d = bpy.context.evaluated_depsgraph_get(); e = o.evaluated_get(d); me = e.to_mesh(); me.calc_loop_triangles(); M = np.array(e.matrix_world)
    V = np.array([v.co[:] for v in me.vertices]) @ M[:3, :3].T + M[:3, 3]; T = np.array([t.vertices[:] for t in me.loop_triangles]); e.to_mesh_clear(); return V, T


# ---------------------------------------------------------------- voxel side
class Thing:
    def __init__(self, v): self.v = v; self.pal = Palette(); self.o = []; reset()

    def add(self, o, ramp, size=.012, bias=0.0, paint=None, big=.05): self.o.append((o, self.pal.ramp(*ramp), size, bias, paint, big)); return o

    def build(self, meta):
        bpy.context.view_layer.update(); G = [(tris(o), r, s, b, p, g) for o, r, s, b, p, g in self.o]
        lo = np.min([t[0][0].min(0) for t in G], 0) - self.v * 2; hi = np.max([t[0][0].max(0) for t in G], 0) + self.v * 2; g = Grid(lo, hi, self.v); A = np.zeros(g.n, np.uint8); line = self.pal("line", [26, 20, 20], "leather")
        for (V, T), ramp, size, bias, paint, big in G:
            P, _, _ = sample_tris(V, T, self.v * .45); m = g.solid(P); i, Q = g.centers(m); n = len(ramp); q = .55 * patch(Q, size, 3) + .45 * noise(Q, big, 5) + bias
            c = ramp[np.clip((q * n).astype(int), 0, n - 1)]
            if paint is not None: c = paint(Q, c, ramp, line, self)
            k = c > 0; A[i[k, 0], i[k, 1], i[k, 2]] = c[k]
        ii = np.argwhere(A > 0); P = (ii + g.o + .5) * g.v; a, b = P.min(0), P.max(0); bone = dict(name=meta.get("bone", "body"), parent=-1, head=a.round(4).tolist(), tail=b.round(4).tolist(), radius=.02, lo=a.round(4).tolist(), hi=b.round(4).tolist())
        self.A, self.g = A, g; return [dict(grid=g, pal=A, bones=np.zeros_like(A), w=np.zeros_like(A))], [bone], meta


STEEL = ("steel", [168, 176, 188], "steel", .9, .2); WOOD = ("wood", [128, 88, 52], "wood", 0., .24); LEA = ("leather", [84, 52, 32], "leather", .1, .22)
BRASS = ("brass", [190, 150, 68], "bronze", .8, .24); BONEG = ("horn", [206, 190, 152], "horn", .2, .16); IRON = ("iron", [104, 106, 112], "iron", .5, .24)


def wrap(Q, c, r, line, t): c = c.copy(); c[(np.sin(Q[:, 1] * 520 + Q[:, 0] * 120) > .72)] = line; return c


def blade_paint(w, L, fuller):
    def f(Q, c, r, line, t):
        c = c.copy(); u = np.abs(Q[:, 2]) / w; c[u > .78] = r[3]; c[(u < .24) & (Q[:, 1] < L * .84)] = r[0] if fuller else r[1]; return c
    return f


def blade(t, L, w0, w1, tip, th, y0, fuller=True, mat=STEEL):
    S = []
    for k in range(26):
        s = k / 25; y = y0 + s * L; w = w0 + (w1 - w0) * s; tl = tip / L
        if s > 1 - tl: w *= max(.04, 1 - ((s - 1 + tl) / tl) ** 1.35)
        d = th * (1 - .45 * s); S.append(((0, y, 0), [(d, 0), (d * .55, w * .55), (0, w), (-d * .55, w * .55), (-d, 0), (-d * .55, -w * .55), (0, -w), (d * .55, -w * .55)]))
    t.add(loft("blade", S), mat, .02, .05, blade_paint(w0, L, fuller))


def sword(kind):
    t = Thing(.003); L, w0, w1, tip, th = dict(gladius=(.52, .027, .024, .11, .0045), spatha=(.70, .023, .019, .07, .0042), longsword=(.76, .025, .022, .045, .0042))[kind]
    blade(t, L, w0, w1, tip, th, .068)
    if kind == "longsword":                       # northern La Tene tradition: bronze campanulate guard, horn grip
        t.add(lathe("grip", [(.010, -.05), (.0135, -.02), (.0115, 0), (.0135, .025), (.011, .05)]), BONEG, .01, 0, wrap)
        t.add(loft("guard", [((0, y, 0), [(a * .010, b * w) for a, b in ((1, .6), (1, -.6), (0, -1), (-1, -.6), (-1, .6), (0, 1))]) for y, w in ((.05, .020), (.060, .034), (.071, .030))]), BRASS, .008)
        t.add(lathe("pommel", [(.004, -.092), (.017, -.084), (.020, -.070), (.013, -.056), (.009, -.05)]), BRASS, .008)
    else:
        t.add(lathe("grip", [(.0105, -.05), (.014, -.03), (.0115, -.012), (.014, .008), (.0115, .026), (.0125, .046)]), BONEG, .01, 0, wrap)
        t.add(box("guard", (.026, .021, .062), (0, .058, 0), bevel=.006), WOOD, .008); t.add(box("plate", (.022, .005, .054), (0, .069, 0)), BRASS, .008)
        t.add(lathe("pommel", [(.004, -.096), (.019, -.088), (.024, -.074), (.019, -.059), (.009, -.052)]), WOOD, .008)
    return t.build(dict(kind="sword", bone="blade", base=.07, tip=.068 + L, width=w0 * 2, thick=th * 2, edges=2, point=1.0, mass=dict(gladius=.95, spatha=1.05, longsword=1.15)[kind]))


def spear(butt):
    t = Thing(.004); L = 1.55 if butt else 2.0; g = -.62 if butt else -.85
    t.add(lathe("shaft", [(.010, g), (.0125, g + .2), (.013, 0), (.0115, g + L - .16)]), WOOD, .03, 0, lambda Q, c, r, line, t: np.where((np.abs(Q[:, 1]) < .09) & (np.sin(Q[:, 1] * 460) > .3), t.pal.ramp(*LEA)[1], c))
    blade(t, .24, .021, .013, .16, .0055, g + L - .02, False); t.add(lathe("socket", [(.0145, g + L - .18), (.0125, g + L - .06), (.009, g + L + .02)]), IRON, .01)
    if butt: t.add(lathe("ball", [(.006, g - .05), (.022, g - .036), (.026, g - .018), (.021, g + .002), (.012, g + .02)]), BRASS, .007)
    else: t.add(lathe("butt", [(.002, g - .12), (.012, g + .02), (.013, g + .06)]), IRON, .01)
    return t.build(dict(kind="spear", bone="blade", base=g + L - .02, tip=g + L + .22, width=.042, thick=.011, edges=2, point=1.4, mass=1.25 if butt else 1.6))


def shield(kind):
    t = Thing(.006)
    if kind == "oval":
        W, H, cv = .60, 1.06, .62; keep = lambda u, v: u * u + v * v < 1.0; field, dev = ("field", [54, 84, 92], "wood", .1, .18), ("device", [214, 184, 96], "wood", .1, .14); edge = lambda u, v: 1 - np.hypot(u, v)
    elif kind == "scutum":
        W, H, cv = .72, 1.02, .42; keep = lambda u, v: True; field, dev = ("field", [156, 34, 30], "wood", .1, .2), ("device", [222, 178, 70], "wood", .1, .14); edge = lambda u, v: np.minimum((1 - np.abs(u)) * .7, 1 - np.abs(v))
    else:                                         # small northern board with rounded corners
        W, H, cv = .42, .74, 0; keep = lambda u, v: abs(u) ** 5 + abs(v) ** 5 < 1; field, dev = ("hide", [150, 112, 74], "wood", 0., .24), ("device", [36, 66, 112], "wood", 0., .2); edge = lambda u, v: 1 - (np.abs(u) ** 5 + np.abs(v) ** 5) ** .2

    def paint(Q, c, r, line, t):
        c = c.copy(); D = t.pal.ramp(*dev); R = t.pal.ramp(*(BRASS if kind != "north" else LEA)); a = np.arcsin(np.clip(Q[:, 0] / cv, -1, 1)) * cv if cv else Q[:, 0]; u, v = a / (W / 2), Q[:, 1] / (H / 2); e = edge(u, v); z = -(1 - np.cos(a / cv)) * cv if cv else 0 * a; front = Q[:, 2] - .055 > z - .001
        k = (patch(Q, .012, 8) * 4).astype(int).clip(0, 3); ang = np.arctan2(a, Q[:, 1]); rr = np.hypot(a, Q[:, 1])
        if kind == "oval": m = (np.abs(e - .16) < .025) | ((np.abs(np.sin(ang * 2)) < .13 + .1 * (rr / .5)) & (rr > .12) & (e > .2) & (np.abs(((rr * 11) % 1) - .5) < .4)) | (np.abs(rr - .155) < .009)
        elif kind == "scutum":
            w = np.abs(np.abs(a) - .06 - .9 * np.maximum(0, np.abs(Q[:, 1]) - .12) * (1 - .9 * np.abs(Q[:, 1]))); m = ((w < .016 + .012 * np.sin(np.abs(Q[:, 1]) * 60)) & (np.abs(Q[:, 1]) > .13) & (e > .13)) | (np.abs(e - .095) < .014) | ((np.abs(a) < .012) & (np.abs(Q[:, 1]) > .14) & (e > .12)) | ((np.abs(np.abs(a) + .4 * np.abs(Q[:, 1]) - .25) < .012) & (np.abs(Q[:, 1]) < .3))
        else: m = np.zeros(len(a), bool); [m.__ior__((np.hypot(a, Q[:, 1] - s * .2) < .105) & (np.sin(np.arctan2(a, Q[:, 1] - s * .2) * 3 + s * 9 * np.hypot(a, Q[:, 1] - s * .2) / .1) > .15) & (np.hypot(a, Q[:, 1] - s * .2) > .012)) for s in (-1, 1)]; m |= (np.abs(e - .13) < .02)
        c[m & front] = D[k][m & front]; rim = e < (.055 if kind != "north" else .075); c[rim] = R[k][rim]; pl = ~front & (np.abs(((Q[:, 0] / .075) % 1) - .5) > .44); c[~front & ~rim] = t.pal.ramp(*WOOD)[k][~front & ~rim]; c[pl & ~rim] = line; c[front & (np.abs(e - .064) < .008)] = line
        c[(np.hypot(Q[:, 0], Q[:, 1]) < .062) & ~front] = 0; return c                 # hand hole behind the boss
    o = t.add(sheet("board", W, H, cv, keep, .0125, 72 if kind != "north" else 60), field, .02, 0, paint, .08); o.location = (0, 0, .055)
    t.add(lathe("boss", [(.098, .058), (.096, .066), (.070, .068), (.064, .085), (.044, .108), (.018, .118), (.002, .12)], axis="z"), IRON if kind == "north" else BRASS if kind == "scutum" else IRON, .01, .1, lambda Q, c, r, line, t: np.where((Q[:, 2] < .078) & (np.hypot(Q[:, 0], Q[:, 1]) < .06), 0, np.where((np.abs(np.hypot(Q[:, 0], Q[:, 1]) - .07) < .0035), line, c)))
    t.add(box("bar", (.30 if kind != "north" else .26, .020, .016), (0, 0, .040 - .006)), WOOD, .01, 0, wrap); t.add(box("bar2", (.02, .02, .018), (.125, 0, .034)), WOOD); t.add(box("bar3", (.02, .02, .018), (-.125, 0, .034)), WOOD)
    return t.build(dict(kind="shield", bone="board", w=W, h=H, mass=dict(oval=5.2, scutum=6.2, north=2.8)[kind]))


# ---------------------------------------------------------------- props
def staves(n, r):
    def f(Q, c, ramp, line, t): a = np.arctan2(Q[:, 0], Q[:, 2]) / (2 * np.pi) * n; c = c.copy(); k = np.floor(a).astype(int); c = ramp[(np.abs(k * 7 + (patch(Q, .03, 4) * 3).astype(int)) % len(ramp))]; c[(np.abs(a % 1 - .5) > .46) & (np.hypot(Q[:, 0], Q[:, 2]) > r * .8)] = line; return c
    return f


def barrel():
    t = Thing(.012); H = .86; p = [(.26, 0), (.31, .16), (.335, .43), (.31, .70), (.26, H)]; t.add(lathe("b", p, 32), WOOD, .03, 0, lambda Q, c, r, l, t: np.where((np.hypot(Q[:, 0], Q[:, 2]) < .235) & (Q[:, 1] > .05) & (Q[:, 1] < H - .06) | (np.hypot(Q[:, 0], Q[:, 2]) < .235) & (Q[:, 1] > H - .03), 0, staves(18, .27)(Q, c, r, l, t)))
    for y, r in ((.09, .294), (.27, .335), (.59, .335), (.77, .294)): t.add(lathe("hoop", [(r, y - .022), (r + .004, y + .022)], 32), IRON, .02, 0, lambda Q, c, rr, l, t, r=r: np.where(np.hypot(Q[:, 0], Q[:, 2]) < r - .02, 0, c))
    return t.build(dict(kind="prop", hollow=1, mass=28))


def crate():
    t = Thing(.012); a, h = .62, .5
    def pl(Q, c, r, l, t): k = np.floor(Q[:, 1] / .125).astype(int); c = r[(np.abs(k * 5 + (patch(Q * [.3, 1, .3], .03, 4) * 3).astype(int)) % 4)]; c = np.where(np.abs((Q[:, 1] / .125) % 1 - .5) > .45, l, c); return np.where((np.abs(Q[:, 0]) < a / 2 - .03) & (np.abs(Q[:, 2]) < a / 2 - .03) & (Q[:, 1] > .03) & (Q[:, 1] < h - .035), 0, c)
    t.add(box("c", (a, h, a), (0, h / 2, 0)), WOOD, .03, 0, pl)
    for sx in (-1, 1):
        for sz in (-1, 1): t.add(box("p", (.06, h + .03, .06), (sx * a / 2 * .96, h / 2, sz * a / 2 * .96)), WOOD, .02, -.18)
    for sz in (-1, 1): t.add(box("d", (a * 1.2, .055, .022), (0, h / 2, sz * (a / 2 + .012)), (0, 0, .67)), WOOD, .02, .12); t.add(box("d", (.022, .055, a * 1.2), (sz * (a / 2 + .012), h / 2, 0), (.67, 0, 0)), WOOD, .02, .12)
    return t.build(dict(kind="prop", hollow=1, mass=20))


def pot():
    C = ("clay", [176, 104, 66], "clay", .15, .2); t = Thing(.009); r = lambda y: np.interp(y, [0, .06, .2, .34, .42, .46, .5], [.07, .12, .175, .13, .075, .08, .10])
    t.add(lathe("p", [(float(r(y)), y) for y in np.linspace(0, .5, 18)], 30), C, .02, 0, lambda Q, c, rr, l, t: np.where((np.hypot(Q[:, 0], Q[:, 2]) < r(Q[:, 1]) - .02) & (Q[:, 1] > .02), 0, np.where(np.abs(Q[:, 1] - .3) < .006, l, c))); return t.build(dict(kind="prop", hollow=1, mass=5))


def stool():
    t = Thing(.009); t.add(lathe("s", [(.17, .40), (.18, .42), (.175, .45)], 26), WOOD, .03, 0, lambda Q, c, r, l, t: np.where(np.abs(np.sin(np.hypot(Q[:, 0], Q[:, 2]) * 180)) < .16, r[0], c))
    for k in range(3): a = k * 2.094; t.add(box("l", (.036, .43, .036), (.115 * math.cos(a), .205, .115 * math.sin(a)), (.16 * math.sin(a), 0, -.16 * math.cos(a) * -1)), WOOD, .02, -.1)
    return t.build(dict(kind="prop", mass=4))


def brazier():
    t = Thing(.012); C = ("coal", [52, 38, 34], "coal", 0., .4); t.add(lathe("b", [(.13, .55), (.26, .62), (.31, .80), (.33, .86)], 26), IRON, .02, 0, lambda Q, c, r, l, t: np.where((np.hypot(Q[:, 0], Q[:, 2]) < np.interp(Q[:, 1], [.55, .62, .8, .86], [.10, .235, .28, .30])) & (Q[:, 1] > .58) | ((np.sin(np.arctan2(Q[:, 0], Q[:, 2]) * 12) > .35) & (Q[:, 1] > .67) & (Q[:, 1] < .82)), 0, c))
    t.add(lathe("c", [(.20, .62), (.265, .72), (.2, .80), (.05, .84)], 20), C, .035, 0, lambda Q, c, r, l, t: np.where(patch(Q, .045, 9) > .55, t.pal.ramp("ember", [255, 112, 26], "ember", 1., .3)[np.clip((patch(Q, .024, 2) * 4).astype(int), 0, 3)], c))
    for k in range(3): a = k * 2.094 + .5; t.add(box("l", (.032, .66, .032), (.22 * math.cos(a), .31, .22 * math.sin(a)), (.2 * math.sin(a), 0, .2 * math.cos(a))), IRON, .02)
    t.add(lathe("r", [(.235, .2), (.25, .225)], 26), IRON, .02, 0, lambda Q, c, r, l, t: np.where(np.hypot(Q[:, 0], Q[:, 2]) < .215, 0, c)); return t.build(dict(kind="prop", mass=24))


def lantern():
    # Bronze frame, panes of scraped horn, a timber stand. Small Roman ones are known (Suffolk, Caerleon). One this size is invented.
    t = Thing(.012); BR = ("bronze", [158, 112, 58], "bronze", .6, .35); HORN = ("horn", [232, 176, 92], "horn", .3, .3); W_ = ("lwood", [96, 70, 46], "wood", 0., .3)
    for k in range(3): a = k * 2.094 + .5; t.add(box("l", (.05, .84, .05), (.21 * math.cos(a), .40, .21 * math.sin(a)), (.22 * math.sin(a), 0, .22 * math.cos(a))), W_, .03)
    t.add(lathe("shelf", [(.17, .76), (.20, .765), (.20, .80), (.17, .805)], 24), W_, .03); t.add(lathe("base", [(.15, .805), (.165, .81), (.165, .85), (.14, .855)], 24), BR, .02)
    hollow = lambda Q, c, r, l, t: np.where(np.hypot(Q[:, 0], Q[:, 2]) < .118, 0, np.where(np.abs(np.sin(np.arctan2(Q[:, 0], Q[:, 2]) * 3)) > .985, t.pal.ramp(*BR)[1], c)); t.add(lathe("panes", [(.138, .85), (.142, 1.0), (.138, 1.15)], 28), HORN, .02, 0, hollow)
    t.add(lathe("lid", [(.165, 1.15), (.168, 1.175), (.12, 1.225), (.05, 1.255), (.045, 1.29), (.02, 1.30)], 24), BR, .02); return t.build(dict(kind="prop", mass=26))


def dummy():
    t = Thing(.012); S = ("straw", [204, 168, 92], "straw", 0., .26); ROPE = ("rope", [112, 78, 42], "straw", 0., .2); t.add(box("post", (.09, 1.75, .09), (0, .85, 0)), WOOD, .03); t.add(box("arm", (1.15, .06, .06), (0, 1.36, 0)), WOOD, .03)
    st = lambda Q, c, r, l, t: np.where(np.abs(np.sin(Q[:, 1] * 24)) < .13, t.pal.ramp(*ROPE)[1], np.where(patch(Q * [1, .22, 1], .012, 4) > .86, r[0], c)); t.add(lathe("torso", [(.13, .82), (.19, .9), (.21, 1.2), (.23, 1.42), (.12, 1.5)], 22), S, .012, 0, st); t.add(lathe("head", [(.05, 1.49), (.115, 1.56), (.13, 1.68), (.10, 1.79), (.03, 1.83)], 20), S, .012, .08, st); return t.build(dict(kind="prop", rooted=1, mass=40))


ALL = dict(gladius=lambda: sword("gladius"), spatha=lambda: sword("spatha"), longsword=lambda: sword("longsword"), spear=lambda: spear(False), rattle_spear=lambda: spear(True), shield_oval=lambda: shield("oval"), shield_scutum=lambda: shield("scutum"), shield_north=lambda: shield("north"), barrel=barrel, crate=crate, pot=pot, stool=stool, brazier=brazier, lantern=lantern, dummy=dummy)
if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); pv = os.environ.get("PREVIEW"); ims = []
    for n in sys.argv[2:] or ALL:
        t = [None]; orig = Thing.build
        def b(self, meta, t=t): t[0] = self; return orig(self, meta)
        Thing.build = b; parts, bones, meta = ALL[n](); Thing.build = orig; sz = save_lvx(f"{out}/{n}.lvx", t[0].pal, parts, bones, meta); print(n, sz // 1024, "KB", int((parts[0]["pal"] > 0).sum()), "voxels", flush=True)
        if pv:
            from PIL import Image
            for v in ("front", "back") if "shield" in n else ("left",) if meta["kind"] in ("sword", "spear") else ("front",): preview(f"{pv}/_t.png", t[0].pal, parts, v, parts[0]["grid"].v / .004); ims.append(Image.open(f"{pv}/_t.png").copy())
    if pv:
        H = max(i.height for i in ims); I = Image.new("RGB", (sum(i.width + 6 for i in ims), H), (120, 132, 140)); x = 0
        for i in ims: I.paste(i, (x, H - i.height)); x += i.width + 6
        I.save(f"{pv}/things.png")
