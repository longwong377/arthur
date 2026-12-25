"""A quick look at .lvx files without the game: seconds, not minutes. For shaping; judge the look with sheet.py.

usage: quick.py out.png [--view 0,90,180] [--face] [--scale 3] [--black] [--box x,y,z,half] file.lvx ...
"""
import json, os, struct, sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi


def unrle(b, n):
    d = np.frombuffer(b, np.uint8); out = np.empty(n, np.uint8); ends = []; vals = []; i = 0; pos = 0
    hi = d >= 128
    if not len(d): return out
    # varint length then value; walk in python only where needed
    L = d.tolist(); N = len(L)
    while i < N:
        l = s = 0
        while L[i] & 128: l |= (L[i] & 127) << s; s += 7; i += 1
        l |= L[i] << s; ends.append(l); vals.append(L[i + 1]); i += 2
    return np.repeat(np.array(vals, np.uint8), ends)


def load(path):
    d = open(path, "rb").read(); n = struct.unpack("<I", d[4:8])[0]; h = json.loads(d[8:8 + n]); q = 8 + n; P = []
    for p in h["parts"]:
        N = int(np.prod(p["dims"])); A = []
        for k in range(3): A.append(unrle(d[q:q + p["sizes"][k]], N).reshape(p["dims"], order="F") if k == 0 else None); q += p["sizes"][k]
        P.append((A[0], np.array(p["origin"]), p["voxel"]))
    return h, P


def shell(P, pal):
    """exposed voxels of every part: position, normal, colour, size, shade; and how many faces the game will draw"""
    out = []; faces = 0; C = np.array([e["c"] for e in pal], float) / 255; M = [e["m"] for e in pal]; metal = np.array([m in ("mail", "plate", "bronze", "steel", "iron") for m in M])
    for A, o, v in P:
        s = np.pad(A > 0, 3); e = np.zeros_like(s)
        for a in range(3):
            for d in (1, -1): q = s & ~np.roll(s, d, a); e |= q; faces += int(q.sum())
        f = s.astype(np.float32)
        for a in range(3): f = ndi.correlate1d(f, [.12, .23, .30, .23, .12], a)
        i = np.argwhere(e); g = np.stack([f[i[:, 0] - 1 + 0, i[:, 1], i[:, 2]] - f[np.minimum(i[:, 0] + 1, f.shape[0] - 1), i[:, 1], i[:, 2]], f[i[:, 0], i[:, 1] - 1, i[:, 2]] - f[i[:, 0], np.minimum(i[:, 1] + 1, f.shape[1] - 1), i[:, 2]], f[i[:, 0], i[:, 1], i[:, 2] - 1] - f[i[:, 0], i[:, 1], np.minimum(i[:, 2] + 1, f.shape[2] - 1)]], 1)
        g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-6; k = A[tuple((i - 3).T)]; occ = f[tuple(i.T)]
        out.append(((i - 3 + o + .5) * v, g, C[k], np.full(len(i), v), np.clip(1.75 - occ * 1.35, .35, 1), metal[k]))
    return [np.concatenate(x) for x in zip(*out)], faces


def draw(S, yaw, lo, hi, ppm, black=False, sun=(-.5, .62, .62), bg=(112, 122, 130)):
    p, n, c, v, ao, me = S; a = np.radians(yaw); R = np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
    q = p @ R.T; m = n @ R.T; W, H = int((hi[0] - lo[0]) * ppm), int((hi[1] - lo[1]) * ppm); L = np.array(sun) / np.linalg.norm(sun)
    k = np.clip(m @ L, 0, 1); st = np.floor(k * 4) / 4 + .12; k = .55 * k + .45 * st; h = np.clip((m @ ((L + [0, 0, 1]) / np.linalg.norm(L + [0, 0, 1]))), 0, 1) ** 24
    lit = c ** 2.2 * ((k * 1.5)[:, None] * [1.05, 1, .92] + (.32 + .18 * m[:, 1])[:, None] * [.85, .95, 1.1]) * ao[:, None] + (h * np.where(me, .5, .04))[:, None]
    Z = np.full((H, W), -1e9); K = np.zeros((H, W, 3)); o = np.argsort(q[:, 2], kind="stable"); q, lit, v = q[o], lit[o], v[o]
    for vs in np.unique(v):
        t = v == vs; r = max(1, int(np.ceil(vs * ppm * (1.0 if abs(yaw % 90) < 1 else 1.25)))); x0 = np.floor((q[t, 0] - lo[0] - vs / 2) * ppm).astype(int); y0 = np.floor((q[t, 1] - lo[1] - vs / 2) * ppm).astype(int); z = q[t, 2]; l = lit[t]
        for dx in range(r):
            for dy in range(r):
                x, y = x0 + dx, y0 + dy; ok = (x >= 0) & (x < W) & (y >= 0) & (y < H); zz = np.full((H, W), -1e9); idx = np.zeros((H, W), int); zz[y[ok], x[ok]] = z[ok]; idx[y[ok], x[ok]] = np.nonzero(ok)[0]; u = zz > Z; Z[u] = zz[u]; K[u] = l[idx[u]]
    bg_ = Z < -1e8; im = np.where(bg_[..., None], (np.array(bg) / 255.) ** 2.2, K)
    if black: im = np.repeat(np.where(bg_[..., None], .8, .02), 3, 2)
    else:
        w = max(1, int(round(ppm * .0022))); Zs = np.where(bg_, -3, Z); e = (ndi.maximum_filter(Zs, 2 * w + 1) - Zs) > .035; im[e] = .004
    return Image.fromarray((np.clip(im, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)[::-1])


def look(path, views=(0, 90, 180), face=False, scale=None, black=False, box=None):
    h, P = load(path); S, faces = shell(P, h["palette"]); p = S[0]; ims = []
    for y in views:
        if face: e = h["meta"]["eye"]; c = np.array([0, e[1] - .03]); lo, hi = c - [.17, .21], c + [.17, .21]; ppm = scale or 1400
        elif box: a = np.radians(y); c = np.array([box[0] * np.cos(a) - box[2] * np.sin(a), box[1]]); lo, hi = c - box[3], c + box[3]; ppm = scale or 200 / box[3]
        else:
            a = np.radians(y); x = p[:, 0] * np.cos(a) - p[:, 2] * np.sin(a); lo, hi = np.array([x.min() - .03, p[:, 1].min() - .03]), np.array([x.max() + .03, p[:, 1].max() + .03]); ppm = scale or 420
        ims.append(draw(S, y, lo, hi, ppm, black))
    H = max(i.height for i in ims); I = Image.new("RGB", (sum(i.width for i in ims), H), (112, 122, 130) if not black else (231, 231, 231)); x = 0
    for i in ims: I.paste(i, (x, H - i.height)); x += i.width
    return I, faces


if __name__ == "__main__":
    a = sys.argv[1:]; out = a.pop(0); views = (0, 90, 180); face = black = False; scale = box = None; files = []; cols = 0
    while a:
        k = a.pop(0)
        if k == "--view": views = [float(x) for x in a.pop(0).split(",")]
        elif k == "--face": face = True
        elif k == "--black": black = True
        elif k == "--box": box = [float(x) for x in a.pop(0).split(",")]   # x, y, z, half size: a close look at one spot
        elif k == "--scale": scale = float(a.pop(0))
        elif k == "--cols": cols = int(a.pop(0))
        else: files.append(k)
    ims = []
    for f in files: i, n = look(f, views, face, scale, black, box); ims.append(i); print(os.path.basename(f), f"{os.path.getsize(f) // 1024} KB  {n * 2} triangles", flush=True)
    c = cols or len(ims); rows = [ims[i:i + c] for i in range(0, len(ims), c)]; W = max(sum(i.width for i in r) for r in rows); I = Image.new("RGB", (W, sum(max(i.height for i in r) for r in rows)), (112, 122, 130) if not black else (231, 231, 231)); y = 0
    for r in rows:
        h = max(i.height for i in r); x = 0
        for i in r: I.paste(i, (x, y + h - i.height)); x += i.width
        y += h
    I.save(out)
