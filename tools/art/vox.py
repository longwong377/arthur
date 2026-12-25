"""Voxel volumes: rasterise meshes, measure distance, preview, save as .lvx."""
import json, struct
import numpy as np
from scipy import ndimage as ndi


def hash3(i, j, k, s=0):
    n = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + k.astype(np.int64) * 2147483647 + s * 1274126177) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return ((n ^ (n >> 16)) & 0xffff) / 65536.0          # always below 1, so it can pick from a list


def patch(P, size, s=0):
    """Rectangular blotches, the grain of the whole game: 0..1 per patch."""
    a = np.floor(P / size).astype(np.int64)
    j = hash3(a[:, 0] // 2, a[:, 1], a[:, 2] // 2, s + 7)
    return hash3(np.where(j > .5, a[:, 0] // 2, a[:, 0]), np.where(j > .75, a[:, 1] // 2, a[:, 1]), np.where(j < .3, a[:, 2] // 3, a[:, 2]), s)


_lat = np.random.default_rng(180).random((48, 48, 48), dtype=np.float32)


def noise(P, size, s=0):
    """Smooth value noise 0..1."""
    return ndi.map_coordinates(_lat, ((P / size + s * 7.13) % 48).T.astype(np.float32), order=1, mode="grid-wrap", prefilter=False)


def sample_tris(V, T, step):
    """Points covering every triangle closer than `step`. Returns points, tri index, barycentrics."""
    A, B, C = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]
    L = np.maximum(np.linalg.norm(B - A, axis=1), np.maximum(np.linalg.norm(C - A, axis=1), np.linalg.norm(C - B, axis=1)))
    n = np.maximum(1, np.ceil(L / step)).astype(int); P, I, U = [], [], []
    for k in np.unique(n):
        idx = np.nonzero(n == k)[0]
        g = np.array([(i, j) for i in range(k + 1) for j in range(k + 1 - i)], float) / k
        u, v = g[:, 0], g[:, 1]; w = 1 - u - v
        p = A[idx, None] * w[None, :, None] + B[idx, None] * u[None, :, None] + C[idx, None] * v[None, :, None]
        P.append(p.reshape(-1, 3)); I.append(np.repeat(idx, len(g))); U.append(np.tile(np.stack([w, u, v], 1), (len(idx), 1)))
    return np.concatenate(P), np.concatenate(I), np.concatenate(U)


class Grid:
    def __init__(self, lo, hi, v):
        self.v = v; self.o = np.floor(np.array(lo) / v).astype(int); self.n = np.ceil(np.array(hi) / v).astype(int) - self.o + 1

    def idx(self, P): return np.floor(P / self.v).astype(int) - self.o

    def solid(self, P):
        """Fill the closed surface described by points P."""
        g = np.zeros(self.n, bool); i = self.idx(P); ok = ((i >= 0) & (i < self.n)).all(1); i = i[ok]
        g[i[:, 0], i[:, 1], i[:, 2]] = True
        g = ndi.binary_closing(np.pad(g, 2), iterations=1)[2:-2, 2:-2, 2:-2] | g
        for ax in range(3):                                          # cap limbs that leave the box, or they never fill
            for e in (0, 1, -2, -1):
                q = np.moveaxis(g, ax, 0); q[e] = ndi.binary_fill_holes(q[e])
        s = np.zeros(self.n, bool); s[[0, -1]] = s[:, [0, -1]] = s[:, :, [0, -1]] = True; lab, k = ndi.label(s & ~g)     # a limb that leaves through an edge or corner: only the largest open piece of the box's skin is outside
        if k > 1: c = np.bincount(lab.ravel()); c[0] = 0; g |= (lab > 0) & (lab != c.argmax())
        return ndi.binary_fill_holes(g)

    def centers(self, mask=None):
        i = np.argwhere(mask) if mask is not None else np.indices(self.n).reshape(3, -1).T
        return i, (i + self.o + .5) * self.v


class Palette:
    def __init__(self): self.e = [dict(n="air", c=[0, 0, 0], m="air", g=0)]; self.i = {"air": 0}

    def __call__(self, name, rgb=None, mat=None, gloss=0.0):
        if name not in self.i:
            assert rgb is not None, name
            assert len(self.e) < 256
            if mat == "bronze":                                       # the game draws bare metal at one brightness, which makes its colour stronger than it was mixed: so it goes in paler
                q = [(x / 255) ** 2.2 for x in rgb]; l = .2126 * q[0] + .7152 * q[1] + .0722 * q[2]; rgb = [255 * (x + (l - x) * .18) ** (1 / 2.2) for x in q]
            self.i[name] = len(self.e); self.e.append(dict(n=name, c=[int(x) for x in rgb], m=mat, g=gloss))
        return self.i[name]

    def ramp(self, name, rgb, mat, gloss=0.0, spread=.18, n=4):
        """n shades from dark to light, slightly cooler in the dark."""
        out = []
        for k in range(n):
            f = 1 + spread * (2 * k / (n - 1) - 1)
            c = [min(255, max(0, x * f * (1.0 if ch != 2 else 1 + .1 * (1 - f)))) for ch, x in enumerate(rgb)]
            out.append(self(f"{name}{k}", c, mat, gloss))
        return np.array(out)


def rle(a):
    a = a.ravel(order="F").astype(np.uint8)        # x fastest
    ch = np.nonzero(np.diff(a))[0] + 1; st = np.concatenate([[0], ch]); ln = np.diff(np.concatenate([st, [len(a)]])); va = a[st]
    out = bytearray()
    for l, v in zip(ln, va):
        # run length as varint
        while l >= 128: out.append((l & 127) | 128); l >>= 7
        out.append(l); out.append(v)
    return bytes(out)


def save_lvx(path, pal, parts, bones, meta):
    """parts: list of dict(grid, pal[u8 3d], bones[u8 3d]=b0|b1<<4, w[u8 3d]=weight of b1 0..127)."""
    blobs, info = [], []
    for p in parts:
        m = p["pal"] > 0; ii = np.argwhere(m); lo, hi = ii.min(0), ii.max(0) + 1
        sl = tuple(slice(a, b) for a, b in zip(lo, hi)); g = p["grid"]
        planes = [rle(p["pal"][sl]), rle(p["bones"][sl]), rle(p["w"][sl])]
        info.append(dict(voxel=g.v, origin=[int(x) for x in (g.o + lo)], dims=[int(x) for x in (hi - lo)], sizes=[len(b) for b in planes], name=p.get("name", "")))
        blobs += planes
    h = json.dumps(dict(palette=pal.e, parts=info, bones=bones, meta=meta), separators=(",", ":")).encode()
    with open(path, "wb") as f:
        f.write(b"LVX1" + struct.pack("<I", len(h)) + h)
        for b in blobs: f.write(b)
    return 8 + len(h) + sum(map(len, blobs))


def preview(path, pal, parts, view="front", scale=None, crop=None):
    """Quick orthographic look with toon bands and outlines. For checking shapes, not for judging the game's look."""
    from PIL import Image
    v = min(p["grid"].v for p in parts); C = np.array([e["c"] for e in pal.e], float)
    lo = np.min([p["grid"].o * p["grid"].v for p in parts], 0); hi = np.max([(p["grid"].o + p["grid"].n) * p["grid"].v for p in parts], 0)
    if crop: lo = np.maximum(lo, crop[0]); hi = np.minimum(hi, crop[1])
    ax = {"front": (0, 1, 2, 1), "back": (0, 1, 2, -1), "left": (2, 1, 0, 1), "right": (2, 1, 0, -1)}[view]
    a, b, d, s = ax; W, H = int((hi[a] - lo[a]) / v), int((hi[b] - lo[b]) / v)
    Z = np.full((H, W), -1e9); K = np.zeros((H, W), int)
    for p in parts:
        ii = np.argwhere(p["pal"] > 0); g = p["grid"]; val = p["pal"][ii[:, 0], ii[:, 1], ii[:, 2]]
        pos = (ii + g.o) * g.v; r = int(round(g.v / v))
        o = np.argsort(pos[:, d] * s, kind="stable"); pos, val = pos[o], val[o]
        x0 = np.round((pos[:, a] - lo[a]) / v).astype(int); y0 = np.round((pos[:, b] - lo[b]) / v).astype(int)
        for dx in range(r):
            for dy in range(r):
                x, y = x0 + dx, y0 + dy; ok = (x >= 0) & (x < W) & (y >= 0) & (y < H); z = pos[:, d] * s
                zz = np.full((H, W), -1e9); kk = np.zeros((H, W), int); zz[y[ok], x[ok]] = z[ok]; kk[y[ok], x[ok]] = val[ok]
                m = zz > Z; Z[m] = zz[m]; K[m] = kk[m]
    bg = Z < -1e8; Zs = np.where(bg, Z[~bg].min() - .1, Z); G = ndi.gaussian_filter(Zs, 2.0)
    gy, gx = np.gradient(G, v); nz = 1 / np.sqrt(1 + gx**2 + gy**2); L = (-gx * -.55 + -gy * .6 + .6) * nz
    band = np.where(L > .75, 1.08, np.where(L > .42, .86, np.where(L > .1, .62, .42))); im = C[K] * band[..., None]
    e = (ndi.maximum_filter(Zs, 3) - Zs) > .022; e2 = (ndi.maximum_filter(Zs, 5) - Zs) > .06; im[e | e2] *= .12; im[bg & ~e2] = (120, 132, 140)
    im = im[::-1]
    if view in ("back", "left"): im = im[:, ::-1]
    I = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8))
    if scale: I = I.resize((int(I.width * scale), int(I.height * scale)), Image.NEAREST)
    I.save(path)
