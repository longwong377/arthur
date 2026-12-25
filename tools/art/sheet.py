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
    """eye height of a model, from its own file"""
    import struct
    d = open(f"{ROOT}/game/assets/people/{name}.lvx", "rb").read(); n = struct.unpack("<I", d[4:8])[0]; return json.loads(d[8:8 + n])["meta"]["eye"]


def turn(out, names, size=(420, 900), views=(0, 90, 180), **kw):
    """All people in one scene, far apart, each photographed alone."""
    men = [dict(model=n, pos=[i * 6.0, 0], yaw=0) for i, n in enumerate(names)]; shots = []
    for i, n in enumerate(names):
        for a in views: r = math.radians(a); shots.append(dict(name=f"{n}_{a}", cam=[i * 6 + 5.2 * math.sin(r), 1.25, 5.2 * math.cos(r)], at=[i * 6, .96, 0], fov=23.5))
    P = shoot(out, dict(size=list(size), men=men, shots=shots, **kw), "turn_" + names[0]); W, H = size; k = len(views); I = Image.new("RGB", (W * k * len(names), H))
    for i, n in enumerate(names):
        for j, a in enumerate(views): I.paste(P[f"{n}_{a}"], ((i * k + j) * W, 0))
    return I


def faces(out, names, size=(480, 560), views=(25,), dist=1.15, cols=6, **kw):
    men = [dict(model=n, pos=[i * 6.0, 0], yaw=0) for i, n in enumerate(names)]; shots = []
    for i, n in enumerate(names):
        y = head(n)[1]
        for a in views: r = math.radians(a); shots.append(dict(name=f"f_{n}_{a}", cam=[i * 6 - .04 + dist * math.sin(r), y - .02, .08 + dist * math.cos(r)], at=[i * 6 - .04, y - .05, .07], fov=24))
    P = shoot(out, dict(size=list(size), men=men, shots=shots, **kw), "faces_" + names[0]); W, H = size; L = list(P.values()); c = min(cols, len(L)); I = Image.new("RGB", (W * c, H * math.ceil(len(L) / c)))
    for i, im in enumerate(L): I.paste(im, (i % c * W, i // c * H))
    return I


if __name__ == "__main__":
    out, what, names = sys.argv[1], sys.argv[2], sys.argv[3:]; {"turn": turn, "faces": faces}[what](out, names).save(f"{out}/{what}.png")
