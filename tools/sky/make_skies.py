"""Renders one HDRI per mood from data/moods.json ("sun" angles and the "sky" block).
Usage: python make_skies.py [width] [mood ...]   writes game/assets/sky/<mood>.hdr and skies.json"""
import json, subprocess, sys, os, tempfile
R = os.path.dirname(os.path.abspath(__file__)); G = os.path.join(R, "../../game"); OUT = os.path.join(G, "assets/sky")
W = sys.argv[1] if len(sys.argv) > 1 else "2048"; only = sys.argv[2:]
exe = os.path.join(tempfile.gettempdir(), "lamp_hdri"); subprocess.check_call(["g++", "-O3", "-march=native", "-ffast-math", "-std=c++17", R + "/hdri.cpp", "-o", exe, "-lpthread"])
m = json.load(open(G + "/data/moods.json")); p = OUT + "/skies.json"; all_ = json.load(open(p)) if os.path.exists(p) else {}
for k, v in m.items():
    if only and k not in only: continue
    a = {"w": W, "pitch": v["sun"][0], "yaw": v["sun"][1], **v["sky"]}; r = subprocess.check_output([exe, f"{OUT}/{k}"] + [f"{x}={y}" for x, y in a.items()]); all_[k] = json.loads(r); subprocess.check_call([exe, f"{OUT}/{k}_low"] + [f"{x}={y}" for x, y in {**a, "w": 1024}.items()], stdout=subprocess.DEVNULL); print(k, r.decode().strip())
json.dump(all_, open(p, "w"), indent=1)
