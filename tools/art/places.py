#!/usr/bin/env python3
"""Writes game/data/places/fort.json: a milecastle-sized fort on the Wall. North (+z) is where the Britons come from.
Everything here is plain data for the place builder, plus where people can walk."""
import json, os
ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
yard = json.load(open(os.path.join(ROOT, 'game/data/places/yard.json')))
B = []
def op(name, at, size, **k): B.append({'op': name, 'at': at, 'size': size, **k})
def inner(name, at, size, **k): return {'op': name, 'at': at, 'size': size, **k}
def repeat(at, n, step, do): B.append({'op': 'repeat', 'at': at, 'n': n, 'step': step, 'do': do})

IN, OUT, WALK = 8.0, 10.2, 3.6          # inner face, outer face, height of the wall walk
op('ground', [-15, -.1, -16], [30, .2, 43], seed=12, wet=.10,
   paths=[[0, -16, 0, 27, 1.2], [-6.2, 4.6, 6.2, 4.6, .8], [-6.3, 4.6, -6.3, -6.8, .5], [6.3, 4.6, 6.3, -6.8, .5]],
   mud=[[0, 5, 5, 2.6], [0, 13, 4, 3], [-6, 11.8, 3, 1.4], [6, 11.8, 3, 1.4], [0, -6, 2.2, 3]])
# ---- the four walls, solid, with a flagged walk on top
for i, (at, size) in enumerate([([-OUT, 0, IN], [2 * OUT, 3.45, 2.2]), ([-OUT, 0, -OUT], [2 * OUT, 3.45, 2.2]), ([-OUT, 0, -IN], [2.2, 3.45, 2 * IN]), ([IN, 0, -IN], [2.2, 3.45, 2 * IN])]):
    op('stone', at, size, ramp='grey', seed=3 + i, course=.32, stone=.64)
    op('stone', [at[0], 3.45, at[2]], [size[0], .15, size[2]], ramp='cap', seed=13 + i, course=.15, stone=.8, bevel=0)
# ---- parapets: a sill you can get over, and stones to hide behind
def parapet(axis, fixed, lo, n, step, seed):
    x = axis == 'x'; L = step * n
    op('stone', [lo, WALK, fixed] if x else [fixed, WALK, lo], [L, .7, .4] if x else [.4, .7, L], ramp='grey', seed=seed, course=.32, stone=.56)
    repeat([lo, WALK + .7, fixed] if x else [fixed, WALK + .7, lo], n, [step, 0, 0] if x else [0, 0, step], [
        inner('stone', [.1, 0, 0] if x else [0, 0, .1], [1.0, .75, .4] if x else [.4, .75, 1.0], ramp='grey', seed=seed + 1, course=.32, stone=.5),
        inner('stone', [.04, .75, -.05] if x else [-.05, .75, .04], [1.12, .12, .5] if x else [.5, .12, 1.12], ramp='cap', seed=seed + 2, course=.12, stone=.6, bevel=0)])
parapet('x', OUT - .4, -OUT, 11, 1.855, 31); parapet('x', -OUT, -OUT, 11, 1.855, 41)
parapet('z', -OUT, -9.8, 10, 1.96, 51); parapet('z', OUT - .4, -9.8, 10, 1.96, 61)
# ---- a gate each way
for z0, seed in ((IN, 71), (-OUT, 72)):
    deep = z0 - .2 if z0 > 0 else z0 + .6            # square inside so the leaves can swing, arched on the outer face
    op('cut', [-1.62, 0, deep], [3.24, 2.95, 1.8])
    op('arch', [-1.4, 0, z0 - .2], [2.8, 2.95, 2.6], axis='x')
    out = z0 if z0 < 0 else z0 + 2.2
    op('stone', [-2.0, 0, out - (.12 if z0 < 0 else 0)], [.5, 3.3, .12], ramp='cap', seed=seed, course=.33, stone=.5, bevel=0)
    op('stone', [1.5, 0, out - (.12 if z0 < 0 else 0)], [.5, 3.3, .12], ramp='cap', seed=seed + 4, course=.33, stone=.5, bevel=0)
# ---- stairs up the inside of the east and west walls
STEP, RUN, N = .2, .32, 18
for side in (-1, 1):
    x = -8 if side < 0 else 6.9
    z0 = -.5 if side < 0 else .5
    for i in range(N):
        z = z0 + i * RUN if side < 0 else z0 - (i + 1) * RUN
        op('stone', [x, 0, z], [1.1, STEP * (i + 1), RUN + .02], ramp='cap', seed=80 + i % 4, course=.2, stone=.55, bevel=0, wear=.02)
    end = z0 + N * RUN if side < 0 else z0 - N * RUN - 1.2
    op('stone', [x, 0, end], [1.1, WALK, 1.2], ramp='grey', seed=95, course=.32, stone=.5, bevel=0)
# ---- two long buildings with a street between
def barrack(x, roof, seed):
    op('stone', [x, 0, -6.5], [3.3, .6, 8.0], ramp='warm', seed=seed, course=.28, stone=.5)
    op('plain', [x + .06, .6, -6.44], [3.18, 1.5, 7.88], ramp='plaster', patch=5, seed=seed)
    for z in (-6.5, -4.6, -2.6, -.6, 1.34):
        op('wood', [x, .6, z], [3.3, 1.5, .16], ramp='wood_dark', axis='y', seed=seed + 1)
    for z in (-6.5,): op('wood', [x - .02, 2.0, z], [3.34, .16, 8.0], ramp='wood_dark', axis='z', seed=seed + 2)
    op('cut', [x + .22, .06, -6.28], [2.86, 2.1, 7.56])
    door = x + (3.0 if x < 0 else -.1)
    for z in (-5.2, -1.1): op('cut', [door, .06, z], [.45, 1.95, 1.05])
    op('roof', [x - .5, 2.06, -7.0], [4.3, 1.75, 9.0], kind='gable_z', ramp=roof, thick=.18, row=.32, tile=.27, seed=seed + 3, **({'thatch': 1} if roof == 'thatch' else {}))
barrack(-5.5, 'thatch', 101); barrack(2.2, 'thatch', 111)
# ---- two iron baskets of fire hang over the road: whoever comes to this gate is seen
for x in (-2.35, 2.35):
    op('wood', [x - .06, 3.05, OUT], [.12, .12, .75], ramp='wood_dark', axis='z', seed=61)
    op('wood', [x - .05, 2.62, OUT], [.10, .48, .10], ramp='wood_dark', axis='y', seed=62)
    op('plain', [x - .2, 3.16, OUT + .4], [.4, .06, .4], ramp='iron')
    for dx, dz in ((-.2, 0), (.15, 0), (-.2, .35), (.15, .35)): op('plain', [x + dx, 3.2, OUT + .4 + dz], [.05, .28, .05], ramp='iron')
    op('plain', [x - .2, 3.4, OUT + .4], [.4, .05, .05], ramp='iron'); op('plain', [x - .2, 3.4, OUT + .75], [.4, .05, .05], ramp='iron')
# ---- outside: things to creep behind
for x, z, w, h, seed in ((-13.6, 17.5, 5.6, .95, 121), (8.2, 19.2, 5.4, .85, 122), (-4.3, 16.6, 1.9, .9, 123), (2.5, 17.9, 2.1, .9, 124)):
    op('stone', [x, 0, z], [w, h, .6], ramp='warm', seed=seed, course=.26, stone=.46, wear=.4)
for x, z, s, seed in ((-3.2, 13.6, 1.3, 5), (3.6, 13.9, 1.2, 6), (-11.4, 13.2, 1.8, 7), (11.6, 21.5, 2.0, 8), (-12, 22.5, 2.2, 9), (1.9, 22.8, 1.2, 10)):
    op('blob', [x - s / 2, -.3, z - s / 2], [s * 1.2, s * .8, s], ramp='grey' if seed % 2 else 'bush', rough=.45, freq=2.4, seed=seed)

ramps = dict(yard['ramps']); ramps['bush'] = {'mat': 'grass', 'gloss': .02, 'shades': [[24, 40, 20], [34, 54, 25], [46, 70, 31], [60, 88, 38]]}

# ---- where feet can go. y is the floor. The night's minds walk these; duels steer themselves.
W = WALK
nodes = {
    'n0': [0, 0, 24], 'nl': [-7, 0, 23.5], 'nr': [7, 0, 23.5], 'fl': [-6, 0, 14.4], 'fr': [6, 0, 14.4], 'gate_out': [0, 0, 12.6],
    'gate_in': [0, 0, 6.6], 'y0': [0, 0, 4.6], 'yl': [-6.1, 0, 4.6], 'yr': [6.1, 0, 4.6], 'll': [-6.2, 0, -1.4], 'lr': [6.2, 0, 1.6], 'll2': [-6.3, 0, -7.2], 'lr2': [6.3, 0, -7.2],
    'sl0': [-7.4, 0, -1.3], 'sl1': [-7.4, W, 5.8], 'sr0': [7.4, 0, 1.3], 'sr1': [7.4, W, -5.8],
    'wl': [-8.9, W, 5.8], 'nw': [-8.9, W, 8.9], 'w1': [-6, W, 8.9], 'w2': [-3, W, 8.9], 'w3': [0, W, 9.3], 'w4': [3, W, 8.9], 'w5': [6, W, 8.9], 'ne': [8.9, W, 8.9],
    'er': [8.9, W, 0], 'el': [8.9, W, -5.8], 'se': [8.9, W, -8.9], 's1': [4, W, -8.9], 's2': [-4, W, -8.9], 'sw': [-8.9, W, -8.9], 'wr': [-8.9, W, -2],
    'c0': [0, 0, 1], 'c1': [0, 0, -3.5], 'south_in': [0, 0, -7.2], 'south_out': [0, 0, -12.5], 'away_s': [0, 0, -15.4],
    'dl': [-1.5, 0, -.6], 'dr': [1.5, 0, -.6], 'dl2': [-1.5, 0, -4.7], 'dr2': [1.5, 0, -4.7], 'bl': [-3.8, .06, -.7], 'br': [3.8, .06, -.7], 'bl2': [-3.8, .06, -4.8], 'br2': [3.8, .06, -4.8]}
links = '''n0-nl n0-nr nl-fl nr-fr n0-gate_out fl-gate_out fr-gate_out fl-fr gate_in-y0 y0-yl y0-yr yl-ll yr-lr ll-ll2 lr-lr2 ll2-south_in lr2-south_in ll-sl0 lr-sr0
sl0-sl1 sr0-sr1 sl1-wl sr1-el wl-nw nw-w1 w1-w2 w2-w3 w3-w4 w4-w5 w5-ne ne-er er-el el-se se-s1 s1-s2 s2-sw sw-wr wr-wl
y0-c0 c0-c1 c1-south_in c0-dl c0-dr c1-dl c1-dr c1-dl2 c1-dr2 dl-bl dr-br dl2-bl2 dr2-br2 bl-bl2 br-br2 south_out-away_s'''.split()

meta = {
    'land': {'hole': [-13.6, 13.6, -14.6, 25.6], 'x': 16.5, 'z0': -17.5, 'z1': 28.5, 'wall_x': 10.2, 'wall_z': 9.1, 'grass': [-14.8, 14.8, -15.8, 26.8]},
    'banners': [[-3.0, 3.35, 7.94], [3.0, 3.35, 7.94], [-2.75, 3.2, 10.28, 1], [2.75, 3.2, 10.28, 1]],
    'props': [['barrel', 4.2, 7.2], ['barrel', 4.9, 7.4], ['crate', -4.4, 7.2], ['crate', -5.2, 7.1, .3], ['pot', -4.9, 6.4], ['barrel', 6.2, -7.3], ['crate', -1.0, -6.0, .4], ['stool', 1.4, 2.4, .5], ['pot', 1.1, -6.6], ['crate', 7.2, 6.6, .2]],
    'rooted': [], 'torches': [[-2.35, 3.24, 10.8], [2.35, 3.24, 10.8]],
    'fires': [['brazier', -2.6, 7.1], ['brazier', 2.6, 7.1], ['brazier', 0, -1.8]],
    'lamp': [0, W, 8.35],
    'gates': [{'name': 'north', 'z': 9.45, 'w': 2.8, 'h': 2.9, 'in': 'gate_in', 'out': 'gate_out', 'inward': -1}, {'name': 'south', 'z': -9.45, 'w': 2.8, 'h': 2.9, 'in': 'south_in', 'out': 'south_out', 'inward': 1}],
    'nav': {'nodes': nodes, 'links': [l.split('-') for l in links]},
    'romans': {'posts': ['w3', 'w1', 'w5', 'er', 'wr', 's1'], 'beds': [[-4.4, -.4, 0], [-3.2, -2.2, 0], [-4.4, -3.8, 0], [4.4, -.4, 0], [3.2, -2.4, 0], [4.4, -4.2, 0]], 'bell': 'w3', 'away': 'away_s', 'yard': 'y0'},
    'britons': {'start': [[-1.2, 24.5], [1.2, 24.5], [-7.4, 24], [-6.2, 24.8], [6.2, 24.8], [7.4, 24], [-2.6, 25.4], [2.6, 25.4], [0, 25.8], [-8.6, 25.2], [8.6, 25.2], [-4.4, 25.6]], 'ladders': [[-5.0, 10.2], [6.1, 10.2]], 'away': 'n0'},
    'start': [[0, 3.6, 8.9, 0], [0, 0, 22, 3.14159]]}
place = {'name': 'fort', 'voxel': .05, 'bounds': [[-15, -.32, -16], [15, 6.4, 27]], 'ramps': ramps, 'build': B, 'meta': meta}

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
json.dump(place, open(os.path.join(ROOT, 'game/data/places/fort.json'), 'w'), separators=(',', ':'))
print('fort.json', len(B), 'operations,', len(nodes), 'places to stand')
