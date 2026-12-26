class_name Place
extends Node3D
## Raises a place from its plan: voxel buildings, loose things, fires, the land beyond. Plans come from a seed (native/sim/site.cpp).

var sim: LampWorld
var models := {}
var plan := {}
var ground := -1
var fires: Array[Dictionary] = []
var mats := {}
var low := false
var jump_t := 0.0
var text := "" # the plan, word for word as the simulation reads it
var land := {} # where the made ground ends and the hills begin, and what country this is
var spare: Array[Dictionary] = [] # flames waiting for a roof to burn
var lamp := {}
var probe := ReflectionProbe.new()
var noise := FastNoiseLite.new()
var grass_mm: Array[MultiMesh] = []
var tree_mm: Array[MultiMesh] = []

var hamlet := {} ## the village down the south road, raised when somebody goes near enough to see it: its plan, and where it stands
var country: Country ## everything between here and the next place
func build(w: LampWorld, seed_: int, kind: String, low_: bool, round_ := {}) -> void: ## round_: whose country this is, when it is not simply its own
	sim = w; low = low_; text = sim.make_site(seed_, kind); var home := kind.begins_with("home"); var fs: int = round_.get("seed", seed_); var fk: String = round_.get("kind", kind.trim_prefix("home").trim_prefix(":")); var hs: int = round_.get("home_seed", seed_); var hk: String = "home:" + str(round_.get("home_kind", fk))
	noise.seed = seed_; noise.frequency = 0.03; sim.region_make(fs, text if not home else sim.make_site(fs, fk), text if home else sim.make_site(hs, hk), "home" if home else "fort")
	plan = JSON.parse_string(text); land = plan.meta.land
	ground = sim.build_place(text, Vector3.ZERO)
	sim.ground(60)
	for p: Array in plan.meta.fires: _fire(Vector3(p[1], p[3] if p.size() > 3 else 0.2, p[2]), 0.8)
	for p: Array in plan.meta.get("torches", []): _fire(Vector3(p[0], p[1], p[2]), 0.8)
	if plan.meta.has("lamp"):
		var l: Array = plan.meta.lamp; lamp = _fire(Vector3(l[0], l[1] + 0.86, l[2]), 0.34); lamp.light.omni_range = 18.0
		for i in 26: var f := _fire(Vector3(0, -50, 0), 1.9, i < 5); _show(f, false); spare.append(f)
	mats.grass = _mat("grass"); mats.tree = _mat("tree"); _land(); country = Country.new(); add_child(country); country.start(self, mats.land, _blade()); if not home: _village(fs, fk)
	_scrub(); _grass()
	if land.has("curtain"): _curtain()
	_river()
	probe.position = Vector3(0, 2.4, -0.5); probe.size = Vector3(25.0, 11.0, 24.0); probe.origin_offset = Vector3(0, -0.4, 0); probe.box_projection = true; probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT; probe.max_distance = 220.0; probe.blend_distance = 1.5; probe.update_mode = ReflectionProbe.UPDATE_ONCE; probe.cull_mask = 1; add_child(probe)

func _village(fs: int, fk: String) -> void: ## 13.10, 14.2: the houses at the end of the south road, from the same seed as the fort. They are put together beside everything else, so nobody waits for them
	if not country.info.sites.has("village"): return
	var s: Dictionary = country.info.sites.village; var words := sim.make_site(fs, "village:" + fk); var at := Vector3(s.x, 0, s.z); at.y = hill(at.x + 9.0, at.z + 1.0) - 0.02
	hamlet = {"plan": JSON.parse_string(words), "text": words, "at": at, "id": -1}; sim.place_start(words)
	for p: Array in hamlet.plan.meta.fires: _fire(at + Vector3(p[1], p[3], p[2]), 0.6)
func village_up(wait := false) -> bool: ## is it standing? wait: it has to be, now
	if hamlet.is_empty(): return false
	if hamlet.id < 0 and (wait or sim.place_ready()): hamlet.id = sim.place_put(hamlet.at); _goods()
	return hamlet.id >= 0
func _goods() -> void: for p: Array in hamlet.plan.meta.props: sim.spawn_prop(Assets.model(sim, models, p[0]), hamlet.at + Vector3(p[1], 0.05, p[2]), p[3], false)

func anew() -> void: ## the made ground once more, as it came from the seed. The country round it stays where it is
	sim.reset(); models.clear(); potted([]); ground = sim.build_place(text, Vector3.ZERO); sim.ground(60); if not hamlet.is_empty(): hamlet.id = -1; sim.place_start(hamlet.text)

func dress(bare := false) -> void: ## clear the yard and set everything loose back in its place. bare: what is loose here is somewhere else by now
	sim.clear_all(); if not hamlet.is_empty() and hamlet.id >= 0: _goods()
	if bare: return
	for p: Array in plan.meta.props: sim.spawn_prop(Assets.model(sim, models, p[0]), Vector3(p[1], 0.05, p[2]), p[3] if p.size() > 3 else 0.0, false)
	for p: Array in plan.meta.rooted: sim.spawn_prop(Assets.model(sim, models, p[0]), Vector3(p[1], 0, p[2]), p[3], true)

func quality(q: Dictionary) -> void:
	for i in fires.size(): fires[i].light.shadow_enabled = i < int(q.fire_shadows) or fires[i] == lamp and int(q.fire_shadows) > 0
	for g in grass_mm: g.visible_instance_count = int(g.instance_count * minf(1.0, q.grass / 1.4))
	for t in tree_mm: t.visible_instance_count = int(t.instance_count * q.trees)
	country.quality(q)
	probe.visible = q.probe # OFF everywhere for now: its captured image runs away to infinity in summer_noon and frost_dawn. Open bug, see Docs/PROGRESS.md

func reflect() -> void: ## walls, fires and sky seen from the middle of the yard, for wet stone and steel
	if not probe.visible: return
	probe.update_mode = ReflectionProbe.UPDATE_ALWAYS; await get_tree().process_frame; await get_tree().process_frame; probe.update_mode = ReflectionProbe.UPDATE_ONCE

func _mat(shader: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % shader)
	for k: String in params: m.set_shader_parameter(k, params[k])
	return m

func _show(f: Dictionary, on: bool) -> void:
	f.on = on; f.flame.visible = on; f.smoke.visible = on; if f.light: f.light.visible = on

func burning(at: PackedVector3Array, lamp_lit: bool) -> void: ## the simulation says what burns; this only draws it
	if not lamp.is_empty() and lamp.on != lamp_lit: _show(lamp, lamp_lit)
	for i in spare.size():
		var f := spare[i]; var on := i < at.size()
		if on:
			var p := at[i * at.size() / mini(spare.size(), at.size()) if at.size() > spare.size() else i]
			if f.at.distance_squared_to(p) > 0.01: f.at = p; f.flame.position = p; f.smoke.position = p; if f.light: f.light.position = p + Vector3(0, 0.9, 0)
		if f.on != on: _show(f, on)

var pots: Array[Dictionary] = []
func potted(l: Array) -> void: ## pots over the wall: a small fire under each, steam above while there is hot water in it
	while pots.size() > l.size(): var d: Dictionary = pots.pop_back(); d.flame.queue_free(); d.smoke.queue_free()
	for i in l.size():
		var at: Vector3 = l[i][0]
		if i >= pots.size(): pots.append(_fire(at + Vector3(0, -0.42, 0), 0.32, false)); pots[i].smoke.material_override = _mat("smoke", {"height": 1.1, "width": 0.22, "steam": 1.0})
		pots[i].flame.position = at + Vector3(0, -0.42, 0); pots[i].smoke.position = at + Vector3(0, -0.2, 0); pots[i].flame.visible = l[i][3]; pots[i].smoke.visible = l[i][1] > 0.5 and l[i][2] > 55.0

var puffs: Array[Dictionary] = []
func steam(at: Vector3, much: float) -> void: ## a cloud where hot water lands: soft, and gone in two seconds
	var f: Dictionary = {}; for q in puffs: if q.t <= 0.0 or q.at.distance_squared_to(at) < 0.12: f = q; break
	if f.is_empty():
		if puffs.size() >= 10: return
		f = _fire(at, 0.4, false); f.flame.queue_free(); f.erase("flame"); f.smoke.material_override = _mat("smoke", {"height": 0.9, "width": 0.45, "steam": 1.0}); f.t = 0.0; puffs.append(f)
	if f.t <= 0.0: f.at = at; f.smoke.position = at + Vector3(0, -0.35, 0); f.much = 0.0
	f.t = 2.0; f.much = minf(1.0, f.much + much); f.smoke.visible = true
func airing(delta: float) -> void:
	for f in puffs: if f.t > 0.0: f.t -= delta; f.smoke.set_instance_shader_parameter("thin", clampf(f.t, 0.0, 1.0) * f.much * minf(1.0, (2.0 - f.t) * 6.0 + 0.2)); f.smoke.visible = f.t > 0.0

func _fire(at: Vector3, size: float, lit := true) -> Dictionary:
	var f := {"on": true, "light": null}
	var cube := BoxMesh.new(); cube.size = Vector3.ONE; var puff := QuadMesh.new(); puff.size = Vector2.ONE
	for s in 2:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = cube if s == 0 else puff; mm.instance_count = [64, 20][s]
		for i in mm.instance_count: mm.set_instance_transform(i, Transform3D())
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.position = at; n.layers = 1 + s # smoke, grass and people stay out of the still reflection
		n.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 4, 2)); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.material_override = _mat(["fire", "smoke"][s], {"height": [1.15, 2.8][s] * size, "width": [0.27, 0.16][s] * size}); n.set_instance_shader_parameter("seed", at.x * 0.37 + at.z)
		add_child(n); f[["flame", "smoke"][s]] = n
	f.at = at; f.seed = randf() * 10
	if not lit: return f
	var l := OmniLight3D.new(); l.position = at + Vector3(0, 0.55, 0); l.light_color = Color(1.0, 0.56, 0.22); l.omni_range = 14.0; l.omni_attenuation = 1.9; l.light_size = 0.12; l.light_specular = 1.0; l.shadow_bias = 0.04; l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE if not low else OmniLight3D.SHADOW_DUAL_PARABOLOID; l.shadow_enabled = not low; l.light_volumetric_fog_energy = 0.8; l.light_color = Color(1.0, 0.60, 0.28)
	add_child(l); f.light = l; fires.append(f); return f

func pit(x: float, z: float) -> float: ## how deep the ditch is here: the same sum as in build.cpp
	var d: Array = plan.meta.get("ditch", []); if d.is_empty(): return 0.0
	return d[2] * clampf((d[6] if d.size() > 6 else 1.25) * (1.0 - absf(z - d[0]) / d[1]), 0.0, 1.0) * clampf(absf(x - d[3]) - d[4], 0.0, 1.0) * clampf((d[5] - absf(x)) / 1.6, 0.0, 1.0)

func road(z: float) -> float: ## where the road runs beyond the made ground, the same bends as in land.gdshader. Out of the north gate it is only a track
	var north := z > 0.0; var e := maxf(0.0, z - land.z1 if north else land.z0 - z); var g: Array = plan.meta.gates; if g.size() < (1 if north else 2): return 9999.0
	return float(g[0 if north else 1].x) + sin(e * 0.021 + (2.1 if north else 0.0)) * 16.0 * smoothstep(0.0, 60.0, e)

func line(x: float) -> float: return sim.region_wall(x) ## how far north the great Wall stands at x

func _curtain() -> void: ## drawn only: the playable stretch of it is real and belongs to the fort (14.1)
	var g0: float = land.curtain[0]; var h: float = land.curtain[2]; var meshes := {}; var spots := {}; var rng := RandomNumberGenerator.new(); rng.seed = 41 + int(plan.meta.seed)
	var ramps := {"wall": plan.ramps.wall, "cap": plan.ramps.cap, "slate": plan.ramps.thatch, "mortar": plan.ramps.mortar}
	for e: float in [-1.0, 1.0]:
		var stand := rng.randf_range(95, 150); var whole := e > 0 or rng.randf() < 0.5 # a tower in the line of it. Some were pulled down before now
		for i in 440: # and it runs on to the edge of the country
			var a := (g0 + i * 4.0) * e; var b := (g0 + i * 4.0 + 4.0) * e; var ya := hill(a, line(a)); var yb := hill(b, line(b)); var lv := 0 if i < 9 else 1 if i < 24 else 2 if i < 80 else 3; var id := [lv, rng.randi() % 3, floori(i / 10.0) * e, "wall"]
			if not spots.has(id): spots[id] = []
			var dx := Vector3(b - a, yb - ya, line(b) - line(a)) / (b - a); spots[id].append(Transform3D(Basis(dx, Vector3.UP, Vector3.BACK), Vector3((a + b) / 2, (ya + yb) / 2 + h + 0.06, (line(a) + line(b)) / 2)))
			if absf(i * 4.0 - stand) < 2.0: spots[[1 if lv < 2 else 2, 0, e, "tower" if whole else "stub"]] = [Transform3D(Basis(), Vector3((a + b) / 2, (ya + yb) / 2 + h, (line(a) + line(b)) / 2 - 2.1))]
	for id: Array in spots:
		var key := [id[0], id[1], id[3]]
		if not meshes.has(key):
			var vx: float = [0.05, 0.1, 0.2, 0.4][id[0]]; var sd: int = 60 + id[1] * 13; var bd := []; var box := [[-2.0, -7.6, -1.0], [2.0, 0.9, 1.0]]
			if id[3] == "wall": bd = [{"op": "stone", "at": [-3.0, -7.5, -0.95], "size": [6.0, 7.5, 1.9], "ramp": "wall", "course": 0.26, "stone": 0.46, "wear": 0.25, "seed": sd}, {"op": "stone", "at": [-3.0, 0.0, 0.53], "size": [6.0, 0.7, 0.42], "ramp": "wall", "course": 0.26, "stone": 0.5, "wear": 0.3, "seed": sd + 1}]
			else:
				var top := 3.6 if id[3] == "tower" else -2.4; box = [[-3.4, -7.6, -3.4], [3.4, 6.8, 3.4]]
				bd = [{"op": "stone", "at": [-2.8, -7.5, -2.8], "size": [5.6, 7.5 + top, 5.6], "ramp": "wall", "course": 0.26, "stone": 0.48, "wear": 0.2, "seed": sd}, {"op": "cut", "at": [-1.9, -3.9, -1.9], "size": [3.8, 3.9 + top + 0.1, 3.8]}, {"op": "cut", "at": [0.6, -3.9, -3.0], "size": [1.1, 1.9, 1.4]}]
				if id[3] == "tower": for w: float in [-1.2, 0.8]: bd.append({"op": "cut", "at": [w, 1.7, -3.0], "size": [0.5, 0.9, 6.0]})
				if id[3] == "tower": bd.append({"op": "roof", "at": [-3.2, top - 0.05, -3.2], "size": [6.4, 2.4, 6.4], "ramp": "slate", "kind": "gable_x", "thick": 0.2, "row": 0.32, "tile": 0.3, "seed": sd})
			meshes[key] = sim.make_mesh(JSON.stringify({"name": "curtain", "voxel": vx, "bounds": box, "ramps": ramps, "build": bd}))
		_many(meshes[key], spots[id], mats.tree, not low and id[0] == 0)

func hill(x: float, z: float) -> float: return sim.region_height(x, z) ## how high the country is here, for what is drawn and for what is stood on alike

func near_water(p: Vector3) -> float: ## how loud the river is from here: it fills the bank, and carries a long way at night
	var r := sim.region_river(p.x, p.z); return absf(float(country.info.river.run)) * 0.75 / (1.0 + pow(maxf(0.0, r.x - r.y) / 7.0, 1.4))

func _river() -> void:
	var mi := country.river(); var r: Dictionary = country.info.river; var own: bool = plan.meta.has("river"); mats.river = _mat("river", {"run": r.run, "half_": r.half, "bridge": Vector4(plan.meta.ditch[3], plan.meta.river[0], plan.meta.river[1] * 0.36, 0) if own else Vector4(9999, 9999, 1, 0)}); mi.material_override = mats.river; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _land() -> void: ## what covers the country: the same grass, moss and mud as underfoot, and the fields (land.gdshader)
	var u := {"wetness": land.get("wet", 0.3), "fields": float(land.fields), "seed": float(int(plan.meta.seed) % 97), "inner": Vector4(land.x, land.z0, land.z1, 0)}
	for r: String in ["grass", "moss", "mud"]:
		var cs := PackedVector3Array(); for q: Array in plan.ramps[r].shades: cs.append(Vector3(q[0], q[1], q[2]) / 255.0)
		var five := PackedVector3Array(); for i in 5: five.append(cs[int((i + 0.5) / 5.0 * cs.size())])
		u["c_" + r] = five
	var st: Array = plan.ramps.cobble.shades[1]; u["stones"] = Vector3(st[0], st[1], st[2]) / 255.0; 	mats.land = _mat("land", u)

const WOOD_RAMPS := {"bark": {"mat": "wood", "gloss": 0.02, "shades": [[44, 36, 30], [60, 50, 41], [77, 66, 54], [95, 83, 68], [106, 108, 80]]}, "birch": {"mat": "wood", "gloss": 0.04, "shades": [[120, 114, 106], [158, 152, 142], [188, 182, 172], [206, 201, 190]]}, "pinebark": {"mat": "wood", "gloss": 0.02, "shades": [[70, 46, 34], [100, 64, 44], [132, 82, 54], [150, 98, 66]]}, "leaf": {"mat": "grass", "gloss": 0.02, "shades": [[34, 54, 16], [52, 80, 22], [74, 108, 28], [100, 134, 36], [130, 158, 48], [158, 178, 66]]}, "light": {"mat": "grass", "gloss": 0.03, "shades": [[54, 82, 26], [82, 114, 34], [114, 144, 46], [146, 170, 62], [176, 188, 84]]}, "needle": {"mat": "grass", "gloss": 0.02, "shades": [[24, 48, 30], [36, 66, 38], [52, 86, 48], [72, 108, 58], [96, 128, 74]]},
	"heath": {"mat": "grass", "gloss": 0.02, "shades": [[42, 34, 26], [62, 50, 34], [78, 66, 40], [96, 62, 74], [128, 82, 104]]}, "rock": {"mat": "stone", "gloss": 0.08, "shades": [[74, 74, 74], [94, 94, 92], [114, 112, 108], [130, 134, 112], [146, 142, 134]]}}
const TALL := {"oak": 8.5, "birch": 8.0, "pine": 11.0, "alder": 5.0, "thorn": 3.6}
var wood_mesh := {} # kind, seed, size of voxel, bare or not
func _wood(kind: String, k: int, vx: float, bare: bool) -> ArrayMesh:
	var id := [kind, k, vx, bare]; if wood_mesh.has(id): return wood_mesh[id]
	var h: float = TALL[kind]; var w: float = h * (0.62 if kind in ["oak", "thorn"] else 0.42) + 0.6
	wood_mesh[id] = sim.make_mesh(JSON.stringify({"name": kind, "voxel": vx, "bounds": [[-w, -0.6, -w], [w, h + 1.2, w]], "ramps": WOOD_RAMPS, "build": [{"op": "tree", "at": [0, 0, 0], "size": [0, 0, 0], "kind": kind, "h": h, "seed": 11 + k * 31, "bare": 1 if bare else 0}]})); return wood_mesh[id]
func leaves(bare: bool) -> void: country.leaves(bare) ## in the cold months only the pines are green

func _pick(a: Array, r: float) -> String:
	var t := 0.0; for q: Array in a: t += q[1]
	r *= t; for q: Array in a: r -= q[1]; if r <= 0.0: return q[0]
	return a[-1][0]

func _many(mesh: ArrayMesh, at: Array, mat: Material, shadow := false) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = at.size(); for i in at.size(): mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); return mm

func out(p: Vector3) -> float: return maxf(absf(p.x) - land.x, maxf(p.z - land.z1, land.z0 - p.z))
func _scrub() -> void:
	var n := noise; var rng := RandomNumberGenerator.new(); rng.seed = 7 + int(plan.meta.seed)
	# low growth and stones, thickest near by, where you can see them
	var low_ := {}; var made := {}
	for i in 700:
		var a := rng.randf() * TAU; var r := 18.0 + pow(rng.randf(), 1.7) * 110.0; var p := Vector3(cos(a) * r, 0, sin(a) * r); var kind := _pick(land.scrub, rng.randf())
		if out(p) < 1.0 or absf(p.x - road(p.z)) < 2.2 or kind == "reed" or land.has("curtain") and absf(p.z - line(p.x)) < 3.0: continue
		if kind != "rock" and n.get_noise_2d(p.x * 1.6 + 70, p.z * 1.6) < -0.02: continue
		p.y = hill(p.x, p.z) - 0.05; var id := [kind, rng.randi() % 3, int(a / TAU * 6.0)]
		if not low_.has(id): low_[id] = []
		low_[id].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.7)), p))
	for id: Array in low_:
		var key := [id[0], id[1]]
		if not made.has(key):
			var s: int = id[1] * 17 + 5; var b := []; var rk: bool = id[0] == "rock"; var bu: bool = id[0] == "bush"
			for j in (3 if rk else 5 if bu else 9): var w := (0.34 if rk else 0.5 if bu else 0.2) + 0.32 * fmod(s * 0.37 + j * 0.61, 1.0); var ox := fmod(s * 0.71 + j * 0.43, 1.0) * 0.9 - 0.45; var oz := fmod(s * 0.29 + j * 0.77, 1.0) * 0.9 - 0.45; var hh := (1.0 if rk else 1.7 if bu else 0.75) * (0.45 + w); b.append({"op": "blob", "at": [ox - w, -0.3 * hh, oz - w], "size": [2 * w, 1.3 * hh, 2 * w], "ramp": "rock" if rk else "leaf" if bu else "heath", "seed": s + j, "rough": 0.55 if rk else 0.95, "freq": 1.9 if rk else 4.6, "holes": 0.0 if rk else 0.4})
			made[key] = sim.make_mesh(JSON.stringify({"name": "scrub", "voxel": 0.04 if rk else 0.06, "bounds": [[-1.6, -0.4, -1.6], [1.6, 2.0, 1.6]], "ramps": WOOD_RAMPS, "build": b}))
		tree_mm.append(_many(made[key], low_[id], mats.tree, not low))

func _blade() -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 3; var lo := Color(land.blade[0][0], land.blade[0][1], land.blade[0][2]); var hi := Color(land.blade[1][0], land.blade[1][1], land.blade[1][2]); var tip := Color(land.blade[2][0], land.blade[2][1], land.blade[2][2])
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := 0.022; var tall: float = land.blade_h
	for b in 9:
		var o := Vector3(rng.randf_range(-0.11, 0.11), 0, rng.randf_range(-0.11, 0.11)); var h := rng.randi_range(3, 5); var ln := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 0.4; var turn := rng.randf() * PI
		for s in h:
			var c := (tip if s == h - 1 and b % 3 == 0 else lo.lerp(hi, float(s) / h)) * rng.randf_range(0.9, 1.08); c.a = 1.0
			var k := floorf(pow(float(s) / h, 2.0) * h * 0.5); var p := o + Vector3(ln.x * k * u, s * u * tall, ln.y * k * u); var ax := Vector3(cos(turn), 0, sin(turn)) * u * (0.55 if s < h - 1 else 0.35)
			var up := Vector3(0, u * tall, 0); var q := [p - ax, p + ax, p + ax + up, p - ax + up]
			for i: int in [0, 1, 2, 0, 2, 3]: st.set_color(c); st.set_normal(Vector3.UP); st.add_vertex(q[i])
	return st.commit()

func _grass() -> void: ## on the made ground. Beyond it the country grows its own
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var mesh := country.blade; var cells := {}
	for i in int((4200 if low else 15000) * (land.grass[1] - land.grass[0]) * (land.grass[3] - land.grass[2]) / 472.0):
		var p := Vector3(rng.randf_range(land.grass[0], land.grass[1]), 0.4, rng.randf_range(land.grass[2], land.grass[3])); p.y -= pit(p.x, p.z); var g := sim.probe(ground, p)
		if not g.begins_with("grass"): continue
		var c := Vector2i(floori(p.x / 6.0), floori(p.z / 6.0))
		if not cells.has(c): cells[c] = []
		cells[c].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.6, 1.5), 1)), Vector3(p.x, 0.02 - pit(p.x, p.z), p.z)))
	for c: Vector2i in cells:
		var ts: Array = cells[c]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = ts.size()
		for i in ts.size(): mm.set_instance_transform(i, ts[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.layers = 2; mi.material_override = mats.grass; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi); grass_mm.append(mm)

func tick(delta: float, bright: float) -> void:
	village_up()
	var cam := get_viewport().get_camera_3d(); if cam: country.look_from(cam.global_position)
	var t := Time.get_ticks_msec() * 0.001
	jump_t -= delta; var jump := jump_t < 0; if jump: jump_t = 0.083
	var nearest := {}; var bd := 1e9; var eye := get_viewport().get_camera_3d()
	if eye:
		for f in fires:
			if f.at.distance_to(eye.global_position) < bd: bd = f.at.distance_to(eye.global_position); nearest = f
	for f in fires:
		if not f.on: continue
		var k: float = 0.86 + 0.10 * sin(t * 9.0 + f.seed) + 0.07 * sin(t * 23.0 + f.seed * 3.0)
		f.light.light_energy = bright * k
		if f == nearest and jump: f.light.position = f.at + Vector3(sin(t * 7 + f.seed) * 0.03, 0.55 + sin(t * 11 + f.seed) * 0.03, 0)
		if randf() < delta * 9.0: sim.ember(f.at + Vector3(0, 0.25, 0), 1)
