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
BRASS = ("brass", [160, 132, 84], "bronze", .7, .26); BONEG = ("horn", [206, 190, 152], "horn", .2, .16); IRON = ("iron", [104, 106, 112], "iron", .5, .24)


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


# name: shape, field colour, device colour, second colour, pattern, how worn (0..1)
SHIELDS = dict(shield_oval=("oval", [62, 82, 86], [190, 172, 122], None, "rays", .45), shield_oval_wheel=("oval", [150, 138, 108], [104, 52, 40], [60, 70, 82], "wheel", .55), shield_oval_plain=("oval", [96, 88, 62], [70, 60, 46], [146, 134, 104], "plain", .85), shield_oval_moon=("oval", [84, 46, 38], [186, 174, 140], [120, 98, 58], "moon", .5),
               shield_scutum=("scutum", [146, 112, 60], [62, 52, 46], [188, 176, 146], "wings", .55),
               shield_north=("north", [150, 112, 74], [42, 66, 100], None, "whirls", .4), shield_north_beast=("north", [186, 172, 138], [120, 50, 38], [44, 52, 66], "beast", .5), shield_north_checks=("north", [58, 72, 56], [168, 136, 72], [46, 44, 48], "checks", .45), shield_round=("round", [116, 82, 54], [184, 170, 134], [52, 74, 104], "eye", .5))


def shield(name):
    kind, fc, dc, ec, pat, worn = SHIELDS[name]; t = Thing(.006); field, dev, dev2 = ("field", fc, "wood", .05, .2), ("device", dc, "wood", .05, .2), ("device2", ec or dc, "wood", .05, .2); RAW = ("lwood", [146, 112, 74], "wood", 0., .24); rg = np.random.default_rng(sum(map(ord, name)))
    if kind == "oval": W, H, cv = .60, 1.06, .62; keep = lambda u, v: u * u + v * v < 1.0; edge = lambda u, v: 1 - np.hypot(u, v)
    elif kind == "scutum": W, H, cv = .72, 1.02, .42; keep = lambda u, v: True; edge = lambda u, v: np.minimum((1 - np.abs(u)) * .7, 1 - np.abs(v))
    elif kind == "round": W, H, cv = .50, .50, 0; keep = lambda u, v: u * u + v * v < 1; edge = lambda u, v: 1 - np.hypot(u, v)
    else: W, H, cv = .42, .74, 0; keep = lambda u, v: abs(u) ** 5 + abs(v) ** 5 < 1; edge = lambda u, v: 1 - (np.abs(u) ** 5 + np.abs(v) ** 5) ** .2          # small northern board with rounded corners
    metal = kind in ("oval", "scutum"); cuts = [(rg.uniform(-.8, .8) * W / 2, rg.uniform(-.8, .8) * H / 2, rg.uniform(0, 3.1), rg.uniform(.03, .11)) for _ in range(int(5 + 9 * worn))]

    def device(a, y, e):
        """1: device colour, 2: second colour"""
        ang, rr, m = np.arctan2(a, y), np.hypot(a, y), np.zeros(len(a), int); line = lambda k, c=1: m.__setitem__(k, c)
        if pat == "rays": line(np.abs(e - .16) < .025); line((np.abs(np.sin(ang * 2)) < .13 + .1 * (rr / .5)) & (rr > .12) & (e > .2) & (np.abs(((rr * 11) % 1) - .5) < .4)); line(np.abs(rr - .155) < .009)
        elif pat == "wheel": line(np.abs(e - .30) < .035); line((np.abs(np.sin(ang * 4)) < .10 + .02 / (rr + .05)) & (e > .30) & (rr > .11), 1); line(np.abs(rr - .135) < .014, 2); line((e < .17) & (np.abs((ang * 14 / 6.283) % 1 - .5) < .22), 2)
        elif pat == "moon": line((np.hypot(a, y - .30) < .105) & (np.hypot(a, y - .345) > .085)); line((np.hypot(a, y + .30) < .105) & (np.hypot(a, y + .345) > .085)); line((np.abs(np.abs(a) - .20) < .022) & (np.abs(y) < .10) | (np.abs(np.abs(a) - .20) < .06) & (np.abs(y) < .022), 2); line(np.abs(e - .14) < .012, 2)
        elif pat == "plain": line(np.abs(y - .28) + np.abs(a + .06) < .055, 2); line((a > .05) & (a < .17) & (y > -.36) & (y < -.20), 1); line((a > .05) & (a < .17) & (y > -.36) & (y < -.20) & (np.minimum(np.minimum(a - .05, .17 - a), np.minimum(y + .36, -.20 - y)) < .008) & (np.floor((a + y) / .012) % 2 == 0), 2)        # a hide patch, stitched on
        elif pat == "wings": w = np.abs(np.abs(a) - .06 - .9 * np.maximum(0, np.abs(y) - .12) * (1 - .9 * np.abs(y))); line((w < .016 + .012 * np.sin(np.abs(y) * 60)) & (np.abs(y) > .13) & (e > .13)); line(np.abs(e - .095) < .014, 2); line((np.abs(a) < .012) & (np.abs(y) > .14) & (e > .12), 2); line((np.abs(np.abs(a) + .4 * np.abs(y) - .25) < .012) & (np.abs(y) < .3))
        elif pat == "whirls": [line((np.hypot(a, y - q * .2) < .105) & (np.sin(np.arctan2(a, y - q * .2) * 3 + q * 9 * np.hypot(a, y - q * .2) / .1) > .15) & (np.hypot(a, y - q * .2) > .012)) for q in (-1, 1)]; line(np.abs(e - .13) < .02)
        elif pat == "beast":
            L = lambda P, r: np.min([np.hypot(a - x, y - z) for x, z in np.stack([np.interp(np.linspace(0, 1, 60), np.linspace(0, 1, len(P)), [p[k] for p in P]) for k in (0, 1)], 1)], 0) < r
            for q in (1, -1): f = lambda P: [(x * q * .15, z * .13 + q * .21) for x, z in P]; line(L(f([(-.8, .1), (-.2, .35), (.4, .25), (.9, -.15)]), .022) | L(f([(-.6, .1), (-.7, -.7)]), .011) | L(f([(-.3, .1), (-.2, -.7)]), .011) | L(f([(.3, .1), (.5, -.7)]), .011) | L(f([(.55, .0), (.85, -.6)]), .011) | L(f([(-.8, .1), (-1.05, .5), (-.8, .7)]), .008)); line(L(f([(-.6, .55), (.0, .8), (.5, .55)]), .008), 2)          # a boar with its bristles up
            line(np.abs(e - .15) < .022, 2)
        elif pat == "checks": q = (np.floor(a / .07).astype(int) + np.floor(y / .07).astype(int)) % 2 == 0; line(q & (e > .12)); line(np.abs(rr - .115) < .016, 2); line(np.abs(e - .12) < .014, 2)
        elif pat == "eye": line((rr > .125) & (((rr / .030 - ang * 3 / 6.283) % 1) < .42) & (rr < .205), 1); line(np.abs(rr - .118) < .010, 2); line(np.abs(rr - .214) < .008, 2)
        return m

    def paint(Q, c, r, line, t):
        c = c.copy(); D, E, RW, Wd = (t.pal.ramp(*q) for q in (dev, dev2, RAW, WOOD)); Rm = t.pal.ramp(*({"shield_oval": BRZ, "shield_oval_moon": IRON, "shield_scutum": BRZ}.get(name, ("rawhide", [150, 120, 82], "leather", 0., .24) if metal else LEA))); a = np.arcsin(np.clip(Q[:, 0] / cv, -1, 1)) * cv if cv else Q[:, 0]; y = Q[:, 1]; u, v = a / (W / 2), y / (H / 2); e = edge(u, v); z = -(1 - np.cos(a / cv)) * cv if cv else 0 * a; front = Q[:, 2] - .055 > z - .001; k = (patch(Q, .012, 8) * 4).astype(int).clip(0, 3); m = device(a, y, e); c = np.where(front & (m == 1), D[k], np.where(front & (m == 2), E[k], c))
        flat = np.stack([a, y, a * 0 + len(name) * .37 + worn], 1); flake = .55 * noise(flat, .045, 21) + .45 * patch(flat, .010, 22) + .28 * np.clip(.22 - e, 0, .22) / .22; bare = front & (flake > .98 - .32 * worn); c[bare] = RW[k][bare]; dirt = front & ~bare & (noise(flat, .05, 23) + .35 * patch(flat, .014, 24) + .22 * np.clip(-v, 0, 1) > 1.10); c[dirt] = t.pal.ramp("mud", [92, 76, 56], "wood", 0., .2)[k][dirt]
        for x0, y0, an, L in cuts:                                          # where blades have bitten
            du, dv = a - x0, y - y0; p, q = du * np.cos(an) + dv * np.sin(an), dv * np.cos(an) - du * np.sin(an); g = front & (np.abs(p) < L); w = .0045 * (1 - (p / L) ** 2); c[g & (np.abs(q) < w + .004)] = RW[2]; c[g & (np.abs(q) < w * .75)] = line
        rim = e < (.055 if metal else .075 if kind == "north" else .05); c[rim] = Rm[k][rim]; pl = ~front & (np.abs(((Q[:, 0] / .075) % 1) - .5) > .44); c[~front & ~rim] = Wd[k][~front & ~rim]; c[pl & ~rim] = line; c[front & (np.abs(e - (.064 if metal else .085)) < .008)] = line
        if not metal: st = rim & (np.abs((np.arctan2(a, y) * 9) % 1 - .5) < .10); c[st] = line
        c[(np.hypot(Q[:, 0], Q[:, 1]) < .062) & ~front] = 0; return c                 # hand hole behind the boss
    o = t.add(sheet("board", W, H, cv, keep, .0125, 72 if kind != "north" else 60), field, .02, 0, paint, .08); o.location = (0, 0, .055)
    t.add(lathe("boss", [(.098, .058), (.096, .066), (.070, .068), (.064, .085), (.044, .108), (.018, .118), (.002, .12)], axis="z"), BRZ if kind == "scutum" or name in ("shield_round", "shield_north_checks") else IRON, .01, .1, lambda Q, c, r, line, t: np.where((Q[:, 2] < .078) & (np.hypot(Q[:, 0], Q[:, 1]) < .06), 0, np.where((np.abs(np.hypot(Q[:, 0], Q[:, 1]) - .07) < .0035), line, c)))
    sm = kind in ("north", "round"); t.add(box("bar", (.26 if sm else .30, .020, .016), (0, 0, .040 - .006)), WOOD, .01, 0, wrap); t.add(box("bar2", (.02, .02, .018), (.125, 0, .034)), WOOD); t.add(box("bar3", (.02, .02, .018), (-.125, 0, .034)), WOOD)
    return t.build(dict(kind="shield", bone="board", w=W, h=H, mass=dict(oval=5.2, scutum=6.2, north=2.8, round=2.2)[kind]))


# ---------------------------------------------------------------- more to fight with
BRZ = ("bronze", [150, 110, 64], "bronze", .7, .28); DARK = ("dark", [92, 94, 98], "iron", .4, .3); GROUND = ("ground", [142, 148, 156], "steel", .7, .22); ASH = ("ash", [158, 124, 82], "wood", 0., .24)


def slab(name, secs, **tag):
    """sections across Z: (z, low y, high y, half thickness): axe heads, ears, fins"""
    V, F = [], []
    for z, a, b, h in secs: V += [(-h, a, z), (h, a, z), (h, b, z), (-h, b, z)]
    for i in range(len(secs) - 1): F += [(i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k) for k in range(4)]
    n = len(secs) * 4 - 4; return mesh(name, V, F + [(0, 1, 2, 3), (n, n + 1, n + 2, n + 3)], **tag)


def rod(name, P, R, seg=12, **tag):
    """a round bar through points, radius along it"""
    P = np.array(P, float); R = np.broadcast_to(np.array(R, float), len(P)); D = np.gradient(P, axis=0); D /= np.linalg.norm(D, axis=1, keepdims=True); V, F = [], []; u = np.cross(D[0], [.3, .2, 1]); u /= np.linalg.norm(u)
    for p, d, r in zip(P, D, R):
        u = u - d * (u @ d); u /= np.linalg.norm(u); w = np.cross(d, u); V += [p + r * (math.cos(q) * u + math.sin(q) * w) for q in np.linspace(0, 2 * math.pi, seg, endpoint=False)]
    n = len(P); F = [(i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k) for i in range(n - 1) for k in range(seg)]; return mesh(name, V, F + [tuple(range(seg)), tuple(range((n - 1) * seg, n * seg))], **tag)


def bound(y0, y1, ramp=LEA, f=460): return lambda Q, c, r, line, t: np.where((Q[:, 1] > y0) & (Q[:, 1] < y1), np.where(np.sin(Q[:, 1] * f + 90 * Q[:, 0]) > .55, line, t.pal.ramp(*ramp)[1]), c)


def worn_edge(z0, z1):
    """bright where it has been ground, nicked at the lip"""
    def f(Q, c, r, line, t): c = c.copy(); k = (Q[:, 2] - z0) / (z1 - z0); g = k > .84; c[g] = t.pal.ramp(*GROUND)[(patch(Q[g], .008, 2) * 4).astype(int).clip(0, 3)]; c[np.abs(k - .82) < .025] = r[0]; c[(k > .95) & (patch(Q, .010, 14) > .88)] = 0; return c
    return f


def axe(long):
    t = Thing(.004 if long else .003); a, b, y, z1, up, dn = (-.52, .66, .585, .150, .062, .105) if long else (-.17, .47, .415, .112, .040, .066); bend = lambda q: .010 * math.sin(q * 5)
    S = np.linspace(0, 1, 20); t.add(rod("haft", [(0, a + (b - a) * k, bend(k)) for k in S], [.0155 - .003 * k + (.005 if k < .04 else 0) for k in S]), ASH, .03, -.05, bound(-.10, .10) if not long else bound(-.48, .06, LEA, 300))
    e = [(-.034, y - .020, y + .018, .013), (.012, y - .022, y + .020, .0165), (.034, y - .024, y + .022, .0085), (.034 + (z1 - .034) * .45, y - .036, y + .027, .0062), (.034 + (z1 - .034) * .8, y - dn * .82, y + up * .84, .0040), (z1, y - dn, y + up, .0016)]; t.add(slab("head", e), DARK, .014, .02, worn_edge(.02, z1)); t.add(box("wedge", (.010, .014, .030), (0, b + .004, bend(1))), IRON, .01)
    return t.build(dict(kind="axe", bone="blade", base=y - dn, tip=y + up, width=z1 * 2, thick=.010, edges=1, point=.35, reach=z1, hands=2 if long else 1, mass=2.4 if long else 1.25))


def knife():
    t = Thing(.002); S = []
    for k in range(18): q = k / 17; y = .052 + q * .185; w = .0155 * (1 - max(0, (q - .55) / .45) ** 1.6); S.append(((0, y, .004 * math.sin(q * 3)), [(.0032, -.011), (.0026, w * .4), (.0004, w), (-.0004, w), (-.0026, w * .4), (-.0032, -.011)]))
    t.add(loft("blade", S), DARK, .012, .1, worn_edge(-.03, .016)); t.add(lathe("grip", [(.012, -.055), (.0115, -.02), (.0105, .02), (.012, .052)]), ("antler", [176, 152, 116], "horn", .1, .3), .008, 0, lambda Q, c, r, l, t: np.where(np.abs(np.abs(Q[:, 1]) - .030) < .003, l, c)); t.add(lathe("ring", [(.0145, .046), (.0145, .056)]), BRZ, .006)
    return t.build(dict(kind="knife", bone="blade", base=.056, tip=.236, width=.030, thick=.006, edges=1, point=1.3, mass=.32))


def javelin():
    t = Thing(.004); g, L = -.62, 1.32; S = np.linspace(0, 1, 16); t.add(rod("shaft", [(0, g + (L - .02) * k, .003 * math.sin(k * 9)) for k in S], [.0080 + .0018 * math.sin(k * 3.1) for k in S]), ASH, .03, 0, bound(-.05, .06)); blade(t, .13, .0145, .011, .10, .0045, g + L - .02, False, DARK); t.add(lathe("socket", [(.0110, g + L - .10), (.0095, g + L - .04), (.0075, g + L + .01)]), IRON, .01)
    return t.build(dict(kind="spear", bone="blade", base=g + L - .02, tip=g + L + .11, width=.028, thick=.008, edges=2, point=1.5, mass=.75))


def club():
    """a root-ended blackthorn cudgel, hooped with iron"""
    t = Thing(.004); S = np.linspace(0, 1, 26); R = lambda k: (.0165 + .030 * k ** 3 + .004 * math.sin(k * 17)) * (1 if k < .93 else max(.25, 1 - ((k - .93) / .07) ** 2 * .7)); P = [(0, -.16 + .86 * k, .014 * math.sin(k * 4.2)) for k in S]; t.add(rod("club", P, [R(k) for k in S]), ("thorn", [92, 66, 44], "wood", 0., .34), .018, 0, lambda Q, c, r, l, t: np.where((np.abs(Q[:, 1]) < .09) & (np.sin(Q[:, 1] * 300) > .2), t.pal.ramp(*LEA)[1], np.where(patch(Q * [1, .35, 1], .012, 6) > .90, r[0], c)))
    for k in range(9): a, y = k * 2.4, .42 + .030 * k; r = R((y + .16) / .86); o = t.add(lathe("knot", [(.002, 0), (.012, .004), (.009, .018), (.002, .024)], 10), ("thorn", [92, 66, 44], "wood", 0., .34), .01, .12); o.location = (math.cos(a) * r * .9, y, math.sin(a) * r * .9 + .014 * math.sin((y + .16) / .86 * 4.2)); o.rotation_euler = (math.pi / 2 * math.sin(a), 0, -math.pi / 2 * math.cos(a))
    t.add(lathe("hoop", [(.0375, .575), (.0400, .600)]), IRON, .01); return t.build(dict(kind="club", bone="blade", base=.40, tip=.70, width=.092, thick=.030, edges=0, point=.1, mass=1.9))


def hammer():
    t = Thing(.003); t.add(lathe("haft", [(.013, -.14), (.011, -.02), (.012, .30)]), ASH, .02, 0, bound(-.09, .05)); t.add(box("head", (.042, .044, .120), (0, .285, .008), bevel=.006), DARK, .012, .05, lambda Q, c, r, l, t: np.where(Q[:, 2] > .058, r[3], c)); return t.build(dict(kind="club", bone="blade", base=.263, tip=.307, width=.136, thick=.036, edges=0, point=.1, mass=1.6))


def falx():
    """the forward-curving blade of the Dacians: the edge is on the inside of the curve"""
    t = Thing(.003); t.add(lathe("grip", [(.0165, -.30), (.0145, -.27), (.013, -.10), (.0135, .05), (.0150, .11)]), ASH, .03, -.05, bound(-.26, .07, LEA, 330)); S = []; bend = lambda q: .175 * q ** 2.3
    for k in range(34): q = k / 33; y = .09 + .52 * q - .03 * q ** 3; w = (.021 + .010 * math.sin(q * 2.6)) * (1 - max(0, (q - .80) / .20) ** 1.5) + .001; S.append(((0, y, bend(q)), [(.0050, -w * .9), (.0042, 0), (.0005, w), (-.0005, w), (-.0042, 0), (-.0050, -w * .9)]))
    t.add(loft("blade", S), DARK, .02, .08, lambda Q, c, r, l, t: (lambda z: np.where(z > .006, t.pal.ramp(*GROUND)[(patch(Q, .01, 3) * 4).astype(int).clip(0, 3)], np.where(np.abs(z + .010) < .002, r[0], c)))(Q[:, 2] - .175 * np.clip((Q[:, 1] - .09) / .50, 0, 1) ** 2.3)); t.add(lathe("collar", [(.0175, .078), (.0175, .100)]), IRON, .01)
    return t.build(dict(kind="sword", bone="blade", base=.12, tip=.58, width=.09, thick=.010, edges=1, point=.7, hands=2, curve=.175, mass=1.8))


def bow():
    """composite: horn on the belly, sinew on the back, stiff bone-tipped ears. Strung. The arrow leaves towards +Z."""
    t = Thing(.004); Y = np.linspace(-1, 1, 61); H = .575; prof = lambda k: np.interp(abs(k), [0, .10, .30, .55, .75, .88, 1], [0, .000, -.022, -.078, -.112, -.110, -.072]); P = [(0, H * k, prof(k)) for k in Y]; W = [float(np.interp(abs(k), [0, .09, .16, .5, .75, .85, 1], [.0135, .0140, .0185, .0170, .0125, .0085, .0060])) for k in Y]; V, F = [], []
    for (x, y, z), w in zip(P, W): V += [(-w, y, z - .0075), (w, y, z - .0075), (w, y, z + .0075), (-w, y, z + .0075)]
    F = [(i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k) for i in range(60) for k in range(4)] + [(0, 1, 2, 3), (240, 241, 242, 243)]

    def pt(Q, c, r, l, t):
        k = np.abs(Q[:, 1]) / H; z = Q[:, 2] - np.interp(k, [0, .10, .30, .55, .75, .88, 1], [0, .000, -.022, -.078, -.112, -.110, -.072]); c = np.where(z < 0, t.pal.ramp("hornb", [58, 46, 38], "horn", .35, .3)[1 + (patch(Q, .03, 4) * 3).astype(int).clip(0, 2)], c); c = np.where(k > .80, t.pal.ramp(*BONEG)[(patch(Q, .02, 5) * 4).astype(int).clip(0, 3)], c); c = np.where(np.abs(Q[:, 1]) < .055, np.where(np.sin(Q[:, 1] * 480) > .4, l, t.pal.ramp(*LEA)[2]), c); return np.where(np.abs(k[:, None] - np.array([.13, .30, .52, .78])).min(1) < .010, t.pal.ramp("bind", [124, 60, 44], "cloth", 0., .2)[1], c)
    t.add(mesh("stave", V, F), ("sinew", [156, 128, 90], "leather", .1, .26), .02, 0, pt);  # no string here: it moves with the hand that draws it, so the game draws it
    return t.build(dict(kind="bow", bone="bow", base=.06, tip=.56, width=.035, thick=.015, edges=0, point=.1, string=-.124, draw=.62, nockY=.566, nockZ=-.082, mass=.75))


def arrow():
    t = Thing(.003); t.add(lathe("shaft", [(.0038, 0), (.0042, .30), (.0040, .72)], 8), ASH, .03, .05, lambda Q, c, r, l, t: np.where((Q[:, 1] > .16) & (Q[:, 1] < .19), t.pal.ramp("band", [124, 48, 40], "wood", 0., .2)[1], np.where((Q[:, 1] > .69) | (Q[:, 1] < .012), t.pal.ramp(*LEA)[2], c)))
    for k in range(3): a = k * 2.094; o = t.add(mesh("lobe", [(-.0012, .69, .002), (.0012, .69, .002), (.0012, .715, .0125), (-.0012, .715, .0125), (-.0012, .78, .0005), (.0012, .78, .0005)], [(0, 1, 2, 3), (3, 2, 5, 4), (0, 3, 4), (1, 5, 2), (0, 4, 5, 1)]), DARK, .008, .1); o.rotation_euler = (0, a, 0); q = t.add(mesh("vane", [(-.0014, .018, .003), (.0014, .018, .003), (.0014, .034, .0150), (-.0014, .034, .0150), (-.0014, .125, .004), (.0014, .125, .004)], [(0, 1, 2, 3), (3, 2, 5, 4), (0, 3, 4), (1, 5, 2), (0, 4, 5, 1)]), ("fletch", [196, 184, 160] if k else [92, 70, 52], "cloth", 0., .3), .006); q.rotation_euler = (0, a, 0)
    return t.build(dict(kind="arrow", bone="blade", base=.70, tip=.78, width=.022, thick=.004, edges=3, point=1.8, mass=.05))


def sling():
    t = Thing(.003); C = ("cord", [168, 146, 104], "straw", 0., .3); S = np.linspace(0, 1, 40)
    for q in (-1, 1): t.add(rod("cord", [(q * .012 * math.sin(k * 3.1), .02 - .56 * k, .010 * math.sin(k * 7 + q)) for k in S], .0034, 7), C, .006, 0, lambda Q, c, r, l, t: np.where(np.sin(Q[:, 1] * 420 + Q[:, 0] * 500) > .5, r[0], c))
    t.add(lathe("pouch", [(.004, -.60), (.018, -.590), (.0235, -.570), (.020, -.548), (.008, -.530)], 16), LEA, .010, .1); t.add(lathe("knot", [(.004, .005), (.011, .015), (.009, .030), (.003, .036)], 12), C, .006, -.2)
    return t.build(dict(kind="sling", bone="sling", base=.01, tip=.04, width=.02, thick=.01, edges=0, point=0, pouch=-.57, mass=.12))


def bullet():
    """a lead sling shot, bored so that it whistles"""
    t = Thing(.002); t.add(lathe("b", [(.001, -.021), (.0075, -.014), (.0115, 0), (.0075, .014), (.001, .021)], 16), ("lead", [104, 106, 112], "iron", .3, .24), .006, 0, lambda Q, c, r, l, t: np.where((np.hypot(Q[:, 1] - .003, Q[:, 0]) < .0026) & (Q[:, 2] > .003), 0, c)); return t.build(dict(kind="prop", mass=.05, point=.45, width=.021, thick=.020, tip=.021, base=-.021))


def stone():
    """a river pebble picked for the sling: what the Britons had (Docs/HISTORY.md)"""
    t = Thing(.002); t.add(lathe("b", [(.001, -.020), (.011, -.016), (.0155, -.004), (.0150, .006), (.010, .016), (.001, .019)], 16), ("pebble", [118, 116, 110], "stone", .05, .3), .012, 0, lambda Q, c, r, l, t: np.where(patch(Q, .008, 3) > .66, l, c)); return t.build(dict(kind="prop", mass=.05, point=.45, width=.028, thick=.024, tip=.018, base=-.018))


def wall_stone():
    """a river boulder of nine kilograms, as much as a man can hold out over a wall (Docs/HISTORY.md: Vegetius 4.8)"""
    t = Thing(.008); P = [(.012, -.088), (.055, -.078), (.088, -.045), (.106, -.004), (.100, .034), (.074, .066), (.040, .080), (.010, .084)]; t.add(lathe("b", P, 24), ("boulder", [122, 118, 108], "stone", .05, .3), .022, 0, lambda Q, c, r, l, t: np.where(patch(Q, .045, 3) > .70, t.pal.ramp("vein", [150, 146, 134], "stone", .05, .3)[2], np.where(patch(Q, .02, 7) > .72, l, c))); return t.build(dict(kind="prop", mass=9.2))


def wall_pot():
    """a bronze pot that turns on two lugs, for boiling water on a wall. The turning pot is Invented (Docs/HISTORY.md); the patched sheet-bronze shape is that of the cooking pots"""
    t = Thing(.009); B = ("bronze", [132, 98, 52], "bronze", .5, .4); SOOT = ("soot", [44, 38, 36], "iron", .1, .5); Y = [-.27, -.25, -.19, -.08, 0, .05, .07]; r = lambda y: float(np.interp(y, Y, [.05, .12, .185, .215, .205, .20, .215]))
    t.add(lathe("p", [(r(y), y) for y in np.linspace(-.27, .07, 20)], 32), B, .02, 0, lambda Q, c, rr, l, tt: np.where((np.hypot(Q[:, 0], Q[:, 2]) < np.array([r(y) for y in Q[:, 1]]) - .022) & (Q[:, 1] > -.245), 0, np.where((Q[:, 1] < -.10 + .05 * noise(Q, .06, 4)) & (rr[0] > 0), tt.pal.ramp(*SOOT)[1], np.where(patch(Q, .05, 6) > .74, l, c))))
    for s_ in (-1, 1): t.add(rod("lug", [(s_ * .19, 0, 0), (s_ * .30, 0, 0)], .016, 8), IRON, .02); t.add(box("pl", (.02, .10, .07), (s_ * .208, -.02, 0)), IRON, .02)
    t.add(rod("lip", [(.215 * math.cos(a), .068, .215 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 26)], .012, 7), B, .02)
    return t.build(dict(kind="prop", mass=13))


def wall_fork():
    """the iron fork the pot turns in: two posts on the breastwork, arms that carry the pot out past the face of the wall, and a basket of coals hung under it"""
    t = Thing(.010); C = ("coal", [52, 38, 34], "coal", 0., .4); D = -.36
    for s_ in (-1, 1):
        x = s_ * .265; t.add(box("post", (.040, .55, .040), (x, -.275, D)), IRON, .02); t.add(box("arm", (.036, .036, .40), (x, -.045, D / 2 + .01)), IRON, .02); t.add(rod("st", [(x, -.36, D), (x, -.06, -.03)], .015, 6), IRON, .02)
        t.add(box("a", (.032, .09, .022), (x, .015, .034)), IRON, .02); t.add(box("b", (.032, .09, .022), (x, .015, -.034)), IRON, .02); t.add(box("foot", (.10, .03, .30), (x, -.535, D + .02)), IRON, .02)
        t.add(rod("hang", [(s_ * .26, -.06, .02), (s_ * .16, -.40, 0)], .009, 6), IRON, .02)
    t.add(box("bar", (.56, .026, .026), (0, -.50, D)), IRON, .02); t.add(box("bar2", (.56, .026, .026), (0, -.34, D)), IRON, .02)
    t.add(lathe("k", [(.09, -.49), (.15, -.47), (.17, -.40)], 22), IRON, .02, 0, lambda Q, c, r, l, t: np.where((np.hypot(Q[:, 0], Q[:, 2]) < np.interp(Q[:, 1], [-.49, -.47, -.40], [.09, .15, .17]) - .018) & (Q[:, 1] > -.475), 0, c))
    t.add(lathe("c", [(.10, -.47), (.145, -.43), (.12, -.385), (.03, -.365)], 20), C, .035, 0, lambda Q, c, r, l, t: np.where(patch(Q, .045, 9) > .55, t.pal.ramp("ember", [255, 112, 26], "ember", 1., .3)[1], c))
    return t.build(dict(kind="prop", mass=22))


def wall_log():
    """a short oak log bound with iron on two arms, to swing under a crossbeam. Origin: the middle of the crossbeam. Invented (Docs/HISTORY.md)"""
    t = Thing(.012); L = 1.2
    t.add(rod("log", [(-.33, -L, 0), (.33, -L, 0)], .13, 22), WOOD, .03)
    for x in (-.24, .24): t.add(rod("hoop", [(x - .022, -L, 0), (x + .022, -L, 0)], .139, 22), IRON, .02); t.add(box("arm", (.05, L - .05, .06), (x, -L / 2 + .01, 0)), WOOD, .03); t.add(box("eye", (.066, .13, .15), (x, 0, 0)), IRON, .02)
    for x in (-.12, .02, .15): t.add(rod("stud", [(x, -L, .10), (x, -L, .165)], .018, 6), IRON, .02); t.add(rod("stud", [(x, -L, -.10), (x, -L, -.165)], .018, 6), IRON, .02)
    return t.build(dict(kind="prop", mass=32))


def wall_gallows():
    """two posts and a crossbeam on the wall walk, with the cord that holds the log led down to the sill"""
    t = Thing(.014); ROPE = ("rope", [150, 122, 82], "straw", 0., .2); H = 2.35
    for s_ in (-1, 1):
        x = s_ * .68; t.add(box("post", (.11, H + .10, .11), (x, -H / 2 + .05, 0)), WOOD, .03); t.add(box("foot", (.13, .08, .80), (x, -H + .04, -.16)), WOOD, .03); t.add(rod("prop", [(x, -H + .06, -.50), (x, -H + .95, -.03)], .036, 8), WOOD, .03)
        t.add(rod("lash", [(x, -.10, 0), (x, .02, 0)], .072, 12), ROPE, .02)
    t.add(rod("beam", [(-.84, 0, 0), (.84, 0, 0)], .046, 14), WOOD, .03)
    t.add(rod("cord", [(-.62, -.02, .05), (-.60, -1.40, .16), (-.46, -1.80, .33), (.46, -1.80, .33), (.60, -1.86, .20)], .010, 6), ROPE, .02)
    return t.build(dict(kind="prop", mass=60))


def torch():
    t = Thing(.004); S = np.linspace(0, 1, 14); t.add(rod("stick", [(0, -.20 + .52 * k, .005 * math.sin(k * 6)) for k in S], .0145), ASH, .03, -.2, lambda Q, c, r, l, t: np.where((Q[:, 1] > .20) & (patch(Q, .02, 5) > .4), l, c)); C = ("charred", [74, 56, 42], "coal", 0., .4)
    t.add(lathe("head", [(.018, .285), (.030, .315), (.036, .36), (.033, .41), (.018, .445), (.004, .46)], 18), C, .012, 0, lambda Q, c, r, l, t: np.where((patch(Q * [1, 1.4, 1], .016, 9) + 1.6 * (Q[:, 1] - .37) > .66), t.pal.ramp("ember", [255, 112, 26], "ember", 1., .3)[(patch(Q, .010, 2) * 4).astype(int).clip(0, 3)], np.where(np.sin(Q[:, 1] * 330 + 60 * Q[:, 0]) > .7, l, c)))
    for y in (.300, .345): t.add(lathe("wire", [(.034 if y > .32 else .026, y), (.035 if y > .32 else .028, y + .006)], 16), IRON, .01)
    return t.build(dict(kind="torch", bone="blade", base=.28, tip=.46, width=.07, thick=.030, edges=0, point=.1, flame=[0, .44, 0], mass=.8))


def carnyx():
    """the boar-headed war horn, after the Deskford head: a tall bronze tube, gaping jaws, a tongue that clatters"""
    t = Thing(.005); B1 = ("cbronze", [158, 112, 62], "bronze", .75, .34); gr = lambda Q, c, r, l, t: np.where(noise(Q, .035, 6) + .3 * patch(Q, .012, 7) > .95, t.pal.ramp("green", [92, 112, 88], "bronze", .2, .24)[(patch(Q, .01, 2) * 4).astype(int).clip(0, 3)], c)
    P = [(0, -.34, -.075), (0, -.30, -.022), (0, -.24, 0)] + [(0, y, 0) for y in np.linspace(-.16, 1.02, 12)] + [(0, 1.10, .012), (0, 1.17, .048), (0, 1.215, .105)]; t.add(rod("tube", P, np.interp(np.arange(len(P)), [0, 2, 14, len(P) - 1], [.009, .011, .019, .034]), 16), B1, .02, 0, gr)
    for y in (-.17, .15, .47, .78, 1.0): t.add(lathe("ring", [(.021, y - .010), (.026, y), (.021, y + .010)], 18), BRASS, .008)
    zs = [0, .05, .11, .18, .25, .315]; sk = lambda z, k: np.interp(z, zs, k); V = np.linspace(0, .315, 22); c = np.array([0, 1.225, .095]); up = lambda z: sk(z, [0., .026, .038, .030, .026, .040])      # head: a boar's, deep behind, with a long blunt snout that turns up at the end
    fold = lambda Q: (np.abs(((Q[:, 2] - .10 * np.abs(Q[:, 0])) / .017) % 1 - .5) < .13) & (Q[:, 2] > .262) & (Q[:, 2] < .378) & (Q[:, 1] > 1.262)             # wrinkles over the snout
    t.add(rod("skull", [c + (0, up(z), z) for z in V], [sk(z, [.036, .068, .070, .052, .043, .044]) for z in V], 20), B1, .016, .05, lambda Q, cc, r, l, t: np.where((Q[:, 1] < 1.238 + .10 * (Q[:, 2] - .24)) & (Q[:, 2] > .175), 0, np.where(fold(Q), l, gr(Q, cc, r, l, t))))
    t.add(rod("snout", [c + (0, .038, .300), c + (0, .046, .322), c + (0, .050, .334)], [.044, .050, .047], 22), B1, .01, .14, lambda Q, cc, r, l, t: np.where((np.hypot((np.abs(Q[:, 0]) - .020) / .008, (Q[:, 1] - 1.275) / .012) < 1) & (Q[:, 2] > .415), l, np.where(Q[:, 1] < 1.226, 0, cc)))
    J = np.linspace(.035, .225, 12); jy = lambda z: -.034 - .42 * (z - .04); t.add(rod("jaw", [c + (0, jy(z), z) for z in J], [np.interp(z, [.035, .11, .19, .225], [.042, .040, .030, .022]) for z in J], 16), B1, .016, -.05, lambda Q, cc, r, l, t: np.where((Q[:, 1] > 1.225 + jy(Q[:, 2] - .095) + .014) & (Q[:, 2] > .19) & (np.abs(Q[:, 0]) < .024), 0, gr(Q, cc, r, l, t)))
    t.add(rod("tongue", [c + (0, -.006 - .17 * (z - .08), z) for z in np.linspace(.08, .285, 10)], [.013] * 9 + [.017], 10), ("tongue", [128, 58, 40], "wood", .1, .2), .01)
    for x in (-1, 1):
        t.add(rod("ear", [c + (x * .046, .070, .040), c + (x * .070, .094, .006), c + (x * .080, .104, -.034)], [.014, .020, .004], 10), B1, .012, .1); t.add(rod("tusk", [c + (x * .026, jy(.185) + .014, .185), c + (x * .056, -.050, .212), c + (x * .064, -.008, .220), c + (x * .060, .022, .208), c + (x * .054, .034, .196)], [.013, .012, .009, .006, .003], 10), BONEG, .01, .2)
        for nm, prof, rp, b_ in (("socket", [(.028, 0), (.027, .008), (.020, .010)], BRASS, .1), ("eye", [(.018, .004), (.016, .013), (.005, .018)], ("enamel", [132, 34, 28], "clay", .7, .2), .1)): o = t.add(lathe(nm, prof, 18, "z"), rp, .01, b_); o.rotation_euler = (0, x * math.pi / 2, 0); o.location = tuple(c + (x * .058, .058, .112))
    N = np.array(P[-6:] + [tuple(c + (0, up(z), z)) for z in (.05, .10, .15)]); k = np.linspace(0, len(N) - 1, 44); L = np.stack([np.interp(k, np.arange(len(N)), N[:, j]) for j in range(3)], 1); T = np.gradient(L, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; O = np.cross(T, [1, 0, 0]); rad = np.interp(k, [0, len(N) - 4, len(N) - 2, len(N) - 1], [.024, .034, .064, .066])      # an erect crest is known to be missing from the Deskford head; running it down the neck is our invention
    for j in range(1, 43): h = (.022 + .050 * math.sin(math.pi * j / 43) ** .7) * (1 if j % 2 else .62); t.add(rod("bristle", [L[j] + O[j] * rad[j] * .7, L[j] + O[j] * (rad[j] + h * .6) - T[j] * h * .18, L[j] + O[j] * (rad[j] + h) - T[j] * h * .45], [.0085, .0065, .003], 8), B1 if j % 2 else BRASS, .01, .16 if j % 2 else -.12)
    return t.build(dict(kind="horn", bone="horn", base=1.10, tip=1.40, width=.34, thick=.06, edges=0, point=.1, mouth=[0, -.34, -.075], mass=2.6))


def cowhorn():
    t = Thing(.004); S = np.linspace(0, 1, 30); P = [(0, .02 + .20 * math.sin(k * 1.5) - .05, -.10 + .30 * k - .10 * k * k) for k in S]; t.add(rod("horn", P, [.0085 + .030 * k ** 1.2 for k in S], 16), ("chorn", [170, 144, 104], "horn", .3, .42), .02, 0, lambda Q, c, r, l, t: np.where(Q[:, 2] < -.02, r[0], c)); t.add(rod("rim", P[-2:], .0415, 16), BRZ, .008); t.add(rod("mouth", P[:3], .0115, 10), BRZ, .006)
    return t.build(dict(kind="horn", bone="horn", base=.06, tip=.18, width=.08, thick=.05, edges=0, point=.1, mouth=[0, -.03, -.10], mass=.4))


def mask(kind):
    """the same faces the howlers wear, off the head: to find, hang up, or take"""
    t = Thing(.004); W, H, cv = .186, .272, .105; M = dict(wood=("mask", [126, 92, 60], "wood", .05, .4), bark=("mask", [104, 88, 72], "wood", 0., .44), bone=("mask", [198, 186, 154], "bone", .1, .3))[kind]; keep = dict(wood=lambda u, v: u * u + v * v < 1, bark=lambda u, v: abs(u) < .93 + .06 * math.sin(v * 9) and abs(v) < .90 + .10 * math.sin(u * 13), bone=lambda u, v: abs(u) < np.interp(v, [-1, -.7, -.1, .3, .7, 1], [.36, .44, .62, .95, .92, .45]))[kind]

    def pt(Q, c, r, l, t):
        c = c.copy(); a = np.arcsin(np.clip(Q[:, 0] / cv, -1, 1)) * cv; x, y = np.abs(a), Q[:, 1]; ell = lambda cx, cy, rx, ry: np.hypot((x - cx) / rx, (y - cy) / ry); eye = ell(.034 if kind != "bone" else .050, .030, .0165, .0095 if kind != "bone" else .015); mo = ell(0, -.056, .028, .030) if kind == "wood" else ell(0, -.060, .017, .032) if kind == "bark" else ell(.013, -.122, .007, .018); g = noise(np.stack([a * 1.7, y * .22, a * 0], 1), .012, 3)
        c = r[np.clip(((.44 + .7 * (g - .5) + .2 * (patch(Q, .008, 2) - .5)) * 4).astype(int), 0, 3)]; c[np.abs(eye - 1.15) < .16] = r[0]; c[np.abs(mo - 1.1) < .08] = r[0]
        if kind == "wood": sp = ((np.hypot(x - .058, y + .025) / .011 - np.arctan2(y + .025, x - .058) / 6.283) % 1 < .32) & (np.hypot(x - .058, y + .025) < .024); c[sp | (np.abs((y / .012) % 1 - .5) < .13) & (y > .075)] = r[0]; P = t.pal.ramp("maskpaint", [54, 70, 92], "wood", .05, .24); pm = (np.abs(ell(.034, .034, .030, .024) - 1) < .28) & (noise(Q, .010, 9) > .28); c[pm] = P[(patch(Q, .006, 4) * 4).astype(int).clip(0, 3)][pm]
        if kind == "bone": c[(np.abs(a + .004 * np.sin(y * 260)) < .0018) & (y > -.05)] = r[0]
        c[(eye < 1) | (mo < 1)] = 0; return c
    t.add(sheet("face", W, H, cv, keep, .010, 54, .004), M, .012, 0, pt)
    if kind == "wood": t.add(rod("nose", [(0, .040, -.002), (0, .012, .012), (0, -.018, .018)], [.006, .009, .012], 10), M, .01, .1); [t.add(rod("brow", [(x * .012, .044, .004), (x * .036, .054, .001), (x * .062, .046, -.016)], .0065, 8), M, .01, .15) for x in (-1, 1)]
    return t.build(dict(kind="mask", mass=.45))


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


def cauldron():
    # sheet bronze, patched, on a chain from three iron legs: stands over a cooking fire
    t = Thing(.010); B = ("bronze", [132, 98, 52], "bronze", .5, .4); SOOT = ("soot", [44, 38, 36], "iron", .1, .5); r = lambda y: float(np.interp(y, [.44, .47, .53, .62, .70, .75, .78], [.03, .11, .175, .205, .19, .165, .18]))
    t.add(lathe("p", [(r(y), y) for y in np.linspace(.44, .78, 16)], 30), B, .02, 0, lambda Q, c, rr, l, tt: np.where((np.hypot(Q[:, 0], Q[:, 2]) < np.array([r(y) for y in Q[:, 1]]) - .02) & (Q[:, 1] > .72), 0, np.where((np.hypot(Q[:, 0], Q[:, 2]) < np.array([r(y) for y in Q[:, 1]]) - .02) & (Q[:, 1] > .70), t.pal.ramp("stew", [150, 118, 62], "cloth", 0., .3)[(patch(Q, .02, 3) * 4).astype(int).clip(0, 3)], np.where(Q[:, 1] + .05 * patch(Q, .03, 6) < .60, t.pal.ramp(*SOOT)[(patch(Q, .02, 5) * 4).astype(int).clip(0, 3)], np.where((np.abs(np.arctan2(Q[:, 0], Q[:, 2]) - .6) < .22) & (np.abs(Q[:, 1] - .67) < .035), rr[3], c)))))
    for k in range(3): a = k * 2.094 + .5; t.add(rod("l", [(.47 * math.cos(a), 0, .47 * math.sin(a)), (0.012 * math.cos(a), 1.24, .012 * math.sin(a))], .013, 8), IRON, .02)
    for k in range(6): t.add(rod("ch", [(0, 1.20 - k * .045, 0), (0, 1.168 - k * .045, 0)], .010 if k % 2 else .014, 6), IRON, .02)
    H = [(.18 * math.cos(u), .76 + .19 * math.sin(u), 0) for u in np.linspace(0, math.pi, 14)]; t.add(rod("h", H, .008, 6), IRON, .02); return t.build(dict(kind="prop", mass=16))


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
    t.add(lathe("lid", [(.165, 1.15), (.168, 1.175), (.12, 1.225), (.05, 1.255), (.045, 1.29), (.02, 1.30)], 24), BR, .02); return t.build(dict(kind="prop", mass=12))


def dummy():
    t = Thing(.012); S = ("straw", [204, 168, 92], "straw", 0., .26); ROPE = ("rope", [112, 78, 42], "straw", 0., .2); t.add(box("post", (.09, 1.75, .09), (0, .85, 0)), WOOD, .03); t.add(box("arm", (1.15, .06, .06), (0, 1.36, 0)), WOOD, .03)
    st = lambda Q, c, r, l, t: np.where(np.abs(np.sin(Q[:, 1] * 24)) < .13, t.pal.ramp(*ROPE)[1], np.where(patch(Q * [1, .22, 1], .012, 4) > .86, r[0], c)); t.add(lathe("torso", [(.13, .82), (.19, .9), (.21, 1.2), (.23, 1.42), (.12, 1.5)], 22), S, .012, 0, st); t.add(lathe("head", [(.05, 1.49), (.115, 1.56), (.13, 1.68), (.10, 1.79), (.03, 1.83)], 20), S, .012, .08, st); return t.build(dict(kind="prop", rooted=1, mass=40))


ALL = dict(cauldron=cauldron, wall_log=wall_log, wall_gallows=wall_gallows, gladius=lambda: sword("gladius"), spatha=lambda: sword("spatha"), longsword=lambda: sword("longsword"), spear=lambda: spear(False), rattle_spear=lambda: spear(True), **{k: (lambda k=k: shield(k)) for k in SHIELDS}, axe=lambda: axe(False), axe_long=lambda: axe(True), knife=knife, javelin=javelin, club=club, hammer=hammer, falx=falx, bow=bow, arrow=arrow, sling=sling, sling_bullet=bullet, sling_stone=stone, wall_stone=wall_stone, wall_pot=wall_pot, wall_fork=wall_fork, torch=torch, carnyx=carnyx, horn=cowhorn, mask_wood=lambda: mask("wood"), mask_bark=lambda: mask("bark"), mask_bone=lambda: mask("bone"), barrel=barrel, crate=crate, pot=pot, stool=stool, brazier=brazier, lantern=lantern, dummy=dummy)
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
