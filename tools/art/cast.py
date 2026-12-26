"""More people from the same descriptions: a name and a seed give another person of that kind, with a face, build, age, hair and
clothes of their own. The same name and seed always give the same person. The choices are data: "_vary" in people.json.

usage: people.py out_dir roman_auxiliary:7 briton_spearman:12      writes roman_auxiliary_7.lvx, briton_spearman_12.lvx
"""
import copy
import numpy as np


STRIPPED = {"mail", "scale", "segmentata", "helmet", "face_iron", "greaves", "phalerae", "sheath", "quiver", "cloak", "pouch", "satchel", "horn", "torc", "armlet", "bracer", "mask", "antlers", "belt", "rolls", "bones", "sash"}


def taken(d):  # the same person after somebody has been through their clothes (13.8): no iron, nothing worth having, and mud
    s = copy.deepcopy(d); s["gear"] = [g for g in s["gear"] if g["k"] not in STRIPPED]; s["dirt"] = max(.42, s.get("dirt", 0)); s["mud"] = max(.5, s.get("mud", 0))
    s["gear"].append({"k": "smear", "c": [78, 66, 50], "amt": .34, "top": 1.35, "bottom": .1, "scale": .05}); return s


def vary(defs, name, seed):
    side = name.split("_")[0]; V = defs["_vary"]; A = V[side]; s = copy.deepcopy(defs[name]); rg = np.random.default_rng([seed, sum(map(ord, name))]); pick = lambda L: copy.deepcopy(L[rg.integers(len(L))]); b = s["body"]; woman = b.get("gender", 1) < .5
    s["seed"] = int(rg.integers(1000, 99999)); old = b["age"]; b["age"] = float(np.clip(old + rg.normal() * V["age"], *V["ages"])); b["vary"] = float(rg.uniform(.45, .65)); b.pop("detail", None)
    for k in ("muscle", "weight", "height"): b[k] = float(np.clip(b[k] + rg.normal() * V[k], .15, .95 if k != "height" else max(.66, b[k])))
    look = pick(A["looks"]); s["skin"], s["eyes"] = look["skin"], pick(look["eyes"]); s["hair"] = pick(V["grey"]) if rg.random() < (b["age"] - 38) / 25 else pick(look["hair"])
    if "limed" not in s.get("hairstyle", ""): s["hairstyle"] = pick(A["women" if woman else "men"])
    if not woman:
        s.pop("beard", None); s.pop("stubble", None); q = pick(A["beards"]); s.update({"stubble": .7} if q == "stubble" else {} if q == "none" else {"beard": q}); s["receding" if rg.random() < (b["age"] - 28) / 40 else "smile"] = .4 * rg.random()
    for k in ("frown", "gaunt", "flush"): s[k] = float(rg.uniform(0, .5))
    G = []
    for g in s["gear"]:
        if g["k"] in ("scar",) or g["k"] in V["loose"] and rg.random() < .35: continue
        if g["k"] in ("tunic", "trousers", "cloak", "hood", "sash", "scarf") and g.get("mat") is None and not g.get("fur"):
            c = pick(A["checks"]) if side == "briton" and rg.random() < .6 and g["k"] != "scarf" else pick(A["wool"]); c = c if isinstance(c, dict) else [int(np.clip(v * rg.uniform(.9, 1.1), 20, 230)) for v in c]; g["c"] = c
        if g["k"] == "tunic": g["patches"] = int(rg.integers(0, 4)); g["seed"] = int(rg.integers(99))
        if g["k"] == "mail": g["rust"] = float(rg.uniform(.2, 1)); g["patches"] = int(rg.integers(0, 5))
        if g["k"] == "paint" and "kind" in g: g["kind"] = pick(V["paint"][g.get("on", "face")]) if g.get("on", "face") in V["paint"] else g["kind"]
        G.append(g)
    if rg.random() < .35: x = rg.choice([-1, 1]); a, c = rg.uniform(.02, .055), rg.uniform(.66, .73); G.insert(0, dict(k="scar", pts=[[float(x * a), float(c)], [float(x * (a - .006)), float(c - .02)], [float(x * (a - .010)), float(c - .034)]]))
    s["gear"] = G; return s
