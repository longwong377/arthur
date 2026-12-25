"""Contact sheets: every person and thing side by side, drawn by the game's own renderer (studio.gd).

usage: sheet.py out_dir turn|faces|line|gear name ...
  turn   each person bare-handed, front, side and back
  faces  each face close up
  line   people side by side with what fighters.json puts in their hands
  gear   things side by side
"""
import json, math, os, subprocess, sys
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))


def shoot(out, plan, tag, keep=False):
    os.makedirs(out, exist_ok=True); p = f"{out}/{tag}.json"; json.dump(plan, open(p, "w"))
    w, h = plan["size"]; e = dict(os.environ, PLAN=os.path.abspath(p), OUT=os.path.abspath(out), LP_NUM_THREADS=os.environ.get("LP_NUM_THREADS", "3"))
    r = subprocess.run(["xvfb-run", "-a", "-s", f"-screen 0 {w}x{h}x24", "godot", "--audio-driver", "Dummy", "--path", f"{ROOT}/game", "--script", f"{HERE}/studio.gd"], env=e, capture_output=True, text=True)
    for l in (r.stdout + r.stderr).splitlines():
        if l.startswith(("triangles", "SCRIPT ERROR", "ERROR", "man")): print(l)
    return {s["name"]: Image.open(f"{out}/{s['name']}.png").convert("RGB") for s in plan["shots"]}


def head(name):
    """eye height and top of a model, from its own file"""
    import struct
    d = open(f"{ROOT}/game/assets/people/{name}.lvx", "rb").read(); n = struct.unpack("<I", d[4:8])[0]; h = json.loads(d[8:8 + n]); return h["meta"]["eye"], max((p["origin"][1] + p["dims"][1]) * p["voxel"] for p in h["parts"])


def turn(out, names, size=(420, 900), views=(0, 90, 180), **kw):
    """All people in one scene, far apart, each photographed alone."""
    men = [dict(model=n, pos=[(i - (len(names) - 1) / 2) * 5.0, 0], yaw=0) for i, n in enumerate(names)]; shots = []
    for i, n in enumerate(names):
        for a in views: r = math.radians(a); shots.append(dict(name=f"{n}_{a}", cam=[(i - (len(names) - 1) / 2) * 5.0 + 5.2 * math.sin(r), 1.25, 5.2 * math.cos(r)], at=[(i - (len(names) - 1) / 2) * 5.0, .96, 0], fov=23.5))
    P = shoot(out, dict(size=list(size), men=men, shots=shots, **kw), "turn_" + names[0]); W, H = size; k = len(views); I = Image.new("RGB", (W * k * len(names), H))
    for i, n in enumerate(names):
        for j, a in enumerate(views): I.paste(P[f"{n}_{a}"], ((i * k + j) * W, 0))
    return I


def faces(out, names, size=(480, 560), views=(25,), dist=1.15, cols=6, **kw):
    men = [dict(model=n, pos=[(i - (len(names) - 1) / 2) * 5.0, 0], yaw=0) for i, n in enumerate(names)]; shots = []
    for i, n in enumerate(names):
        (_, y, _), top = head(n); up = min(max(0, top - y - .20), .14); y += up * .55; dist_ = dist + up * 2.4          # step back for a tall hat
        for a in views: r = math.radians(a); shots.append(dict(name=f"f_{n}_{a}", cam=[(i - (len(names) - 1) / 2) * 5.0 - .04 + dist_ * math.sin(r), y - .02, .08 + dist_ * math.cos(r)], at=[(i - (len(names) - 1) / 2) * 5.0 - .04, y - .05, .07], fov=24))
    P = shoot(out, dict(size=list(size), men=men, shots=shots, **kw), "faces_" + names[0]); W, H = size; L = list(P.values()); c = min(cols, len(L)); I = Image.new("RGB", (W * c, H * math.ceil(len(L) / c)))
    for i, im in enumerate(L): I.paste(im, (i % c * W, i // c * H))
    return I


def line(out, names, size=(400, 760), views=(-38,), cols=11, tag="line", **kw):
    """each person with what fighters.json gives them, front and a little to the side"""
    C = {v["model"]: v for v in json.load(open(f"{ROOT}/game/data/fighters.json")).values() if "model" in v}
    men = [dict(model=n, pos=[(i - (len(names) - 1) / 2) * 5.0, 0], yaw=0, weapon=C.get(n, {}).get("weapon", ""), shield=C.get(n, {}).get("shield", "")) for i, n in enumerate(names)]; shots = []
    for i, n in enumerate(names):
        for a in views: r = math.radians(a); shots.append(dict(name=f"{tag}_{n}_{a}", cam=[(i - (len(names) - 1) / 2) * 5.0 + 6.2 * math.sin(r), 1.35, 6.2 * math.cos(r)], at=[(i - (len(names) - 1) / 2) * 5.0, 1.12, 0], fov=23.5))
    P = list(shoot(out, dict(size=list(size), men=men, shots=shots, **kw), f"{tag}_{names[0]}").values()); W, H = size; c = min(cols, len(P)); I = Image.new("RGB", (W * c, H * math.ceil(len(P) / c)))
    for i, im in enumerate(P): I.paste(im, (i % c * W, i // c * H))
    return I


def meta(name):
    import struct
    d = open(f"{ROOT}/game/assets/things/{name}.lvx", "rb").read(); n = struct.unpack("<I", d[4:8])[0]; h = json.loads(d[8:8 + n]); p = h["parts"][0]; return h["meta"], [(p["origin"][k] + p["dims"][k] / 2) * p["voxel"] for k in range(3)], [p["dims"][k] * p["voxel"] for k in range(3)]


def gear(out, names, size=(300, 560), cols=10, **kw):
    """things floating one by one, each filling its own picture"""
    things, shots = [], []; W, H = size
    for i, n in enumerate(names):
        m, c, d = meta(n); flat = m["kind"] in ("shield", "mask"); yaw = 18 if flat else 65; x = i * 6.0; half = max(d[1] / 2, (max(d[0], .45 * d[2]) if flat else max(d[0], d[2])) / 2 * H / W) * 1.12 + .02; r = math.radians(yaw)
        things.append(dict(model=n, pos=[x - c[0], 3 - c[1], -c[2]], rot=[0, 0, 0])); shots.append(dict(name="g_" + n, cam=[x + 7 * math.sin(r), 3.0 + .5, 7 * math.cos(r)], at=[x, 3, 0], fov=math.degrees(2 * math.atan(half / 7.02))))
    P = list(shoot(out, dict(size=list(size), things=things, shots=shots, floor=False, **kw), "gear").values()); c = min(cols, len(P)); I = Image.new("RGB", (W * c, H * math.ceil(len(P) / c)))
    for i, im in enumerate(P): I.paste(im, (i % c * W, i // c * H))
    return I


if __name__ == "__main__":
    out, what, names = sys.argv[1], sys.argv[2], sys.argv[3:]; {"turn": turn, "faces": faces, "line": line, "gear": gear}[what](out, names).save(f"{out}/{what}.png")
