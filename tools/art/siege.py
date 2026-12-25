#!/usr/bin/env python3
"""Writes game/data/siege.json: the gate, the ladder and the ram. Forts themselves are made from a seed in native/sim/site.cpp (master prompt 14.1)."""
import json, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')
def inner(name, at, size, **k): return {'op': name, 'at': at, 'size': size, **k}
ramps = {"mortar": {"mat": "stone", "gloss": 0.02, "shades": [[30, 28, 28], [37, 34, 33]]}, "wood": {"mat": "wood", "gloss": 0.06, "shades": [[78, 54, 35], [94, 66, 43], [110, 78, 51], [126, 91, 60], [142, 104, 70]]}, "wood_dark": {"mat": "wood", "gloss": 0.05, "shades": [[46, 32, 23], [58, 41, 29], [70, 50, 35], [82, 59, 41], [95, 69, 48]]}, "iron": {"mat": "iron", "gloss": 0.35, "shades": [[44, 44, 48], [58, 58, 62], [72, 72, 77]]}}
# ---- things of the siege, built the same way. Long things run along y: base to tip.
def th(voxel, bounds, build, **m): return {'name': 'thing', 'voxel': voxel, 'bounds': bounds, 'ramps': {k: ramps[k] for k in ('mortar', 'wood', 'wood_dark', 'iron')}, 'build': build, 'meta': m}
rungs = {'op': 'repeat', 'at': [0, .25, 0], 'n': 17, 'step': [0, .3, 0], 'do': [inner('wood', [-.24, 0, -.02], [.48, .05, .05], ramp='wood_dark', axis='x', seed=5)]}
things = {
    'gate': th(.04, [[-.1, 0, -.2], [1.5, 3.0, .2]], [
        inner('wood', [.03, .05, -.08], [1.34, 2.82, .12], ramp='wood', axis='y', board=.26, seed=4),
        *[inner('wood', [.03, y, -.16], [1.34, .16, .08], ramp='wood_dark', axis='x', seed=8) for y in (.35, 1.3, 2.4)],
        *[inner('plain', [.03, y, .04], [1.1, .1, .04], ramp='iron') for y in (.6, 2.1)]], mass=95),
    'ladder': th(.04, [[-.4, -.1, -.2], [.4, 5.4, .2]], [inner('wood', [x, 0, -.04], [.08, 5.2, .08], ramp='wood_dark', axis='y', seed=3) for x in (-.28, .20)] + [rungs], mass=26, base=0, tip=5.2, grips=[[0, 1.0, 0], [0, 4.2, 0], [0, 2.6, 0]]),
    'ram': th(.04, [[-.4, -.1, -.4], [.4, 4.6, .4]], [inner('blob', [-.2, 0, -.2], [.4, 4.2, .4], ramp='wood_dark', rough=.1, freq=2, seed=3), inner('wood', [-.14, .1, -.14], [.28, 3.9, .28], ramp='wood', axis='y', seed=4), inner('plain', [-.18, 3.9, -.18], [.36, .36, .36], ramp='iron')], mass=130, base=0, tip=4.26, grips=[[.42, .6, 0], [-.42, .9, 0], [.42, 2.3, 0], [-.42, 2.6, 0]])}
json.dump(things, open(os.path.join(ROOT, 'game/data/siege.json'), 'w'), separators=(',', ':'))
