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

func build(w: LampWorld, seed_: int, kind: String, low_: bool) -> void:
	sim = w; low = low_; text = sim.make_site(seed_, kind); plan = JSON.parse_string(text); land = plan.meta.land
	ground = sim.build_place(text, Vector3.ZERO)
	sim.ground(60)
	for p: Array in plan.meta.fires: _fire(Vector3(p[1], p[3] if p.size() > 3 else 0.2, p[2]), 0.8)
	for p: Array in plan.meta.get("torches", []): _fire(Vector3(p[0], p[1], p[2]), 0.8)
	if plan.meta.has("lamp"):
		var l: Array = plan.meta.lamp; lamp = _fire(Vector3(l[0], l[1] + 0.86, l[2]), 0.34); lamp.light.omni_range = 18.0
		for i in 26: var f := _fire(Vector3(0, -50, 0), 1.9, i < 5); _show(f, false); spare.append(f)
	_land(); _trees(); _grass()
	if land.has("curtain"): _curtain()
	if plan.meta.has("river"): _river()
	probe.position = Vector3(0, 2.4, -0.5); probe.size = Vector3(25.0, 11.0, 24.0); probe.origin_offset = Vector3(0, -0.4, 0); probe.box_projection = true; probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT; probe.max_distance = 220.0; probe.blend_distance = 1.5; probe.update_mode = ReflectionProbe.UPDATE_ONCE; probe.cull_mask = 1; add_child(probe)

func anew() -> void: ## the made ground once more, as it came from the seed. The country round it stays where it is
	sim.reset(); models.clear(); potted([]); ground = sim.build_place(text, Vector3.ZERO); sim.ground(60)

func dress(bare := false) -> void: ## clear the yard and set everything loose back in its place. bare: what is loose here is somewhere else by now
	sim.clear_all()
	if bare: return
	for p: Array in plan.meta.props: sim.spawn_prop(Assets.model(sim, models, p[0]), Vector3(p[1], 0.05, p[2]), p[3] if p.size() > 3 else 0.0, false)
	for p: Array in plan.meta.rooted: sim.spawn_prop(Assets.model(sim, models, p[0]), Vector3(p[1], 0, p[2]), p[3], true)

func quality(q: Dictionary) -> void:
	for i in fires.size(): fires[i].light.shadow_enabled = i < int(q.fire_shadows) or fires[i] == lamp and int(q.fire_shadows) > 0
	for g in grass_mm: g.visible_instance_count = int(g.instance_count * minf(1.0, q.grass / 1.4))
	for t in tree_mm: t.visible_instance_count = int(t.instance_count * q.trees)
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

func line(x: float) -> float: ## how far north the great Wall stands at x: straight past the fort, then finding its own way along the high ground
	var e := absf(x) - float(land.curtain[0]); return float(land.curtain[1]) - 0.95 + (noise.get_noise_2d(x * 0.22, 700.0) * 26.0 * smoothstep(0.0, 70.0, e) if e > 0.0 else 0.0)

func ridge(x: float, z: float) -> float: ## the ground the Wall chose: on some seeds a crag that falls away to the north, on others open hill with a ditch dug along it
	var e := absf(x) - float(land.curtain[0]); if e <= 0.0: return 0.0
	var q := z - line(x); var up := (5.0 + 5.0 * noise.get_noise_2d(x * 0.5, 900.0)) * smoothstep(4.0, 60.0, e)
	if int(plan.meta.seed) % 2: return up * 1.35 * (exp(-pow(q / 42.0, 2.0)) if q < 2.0 else 1.0 - 1.25 * smoothstep(2.0, 12.0, q) * (1.0 - smoothstep(30.0, 110.0, q) * 0.8))
	return up * exp(-pow(q / 55.0, 2.0)) - 2.5 * maxf(0.0, 1.0 - absf(q - 11.0) / 4.1) * smoothstep(3.0, 9.0, e) + 0.7 * maxf(0.0, 1.0 - absf(q - 18.5) / 3.5) * smoothstep(3.0, 9.0, e) # what came out of it lies along the far lip

func _curtain() -> void: ## drawn only: the playable stretch of it is real and belongs to the fort (14.1)
	var g0: float = land.curtain[0]; var h: float = land.curtain[2]; var meshes := {}; var spots := {}; var rng := RandomNumberGenerator.new(); rng.seed = 41 + int(plan.meta.seed)
	var ramps := {"wall": plan.ramps.wall, "cap": plan.ramps.cap, "slate": plan.ramps.thatch, "mortar": plan.ramps.mortar}
	for e: float in [-1.0, 1.0]:
		var stand := rng.randf_range(95, 150); var whole := e > 0 or rng.randf() < 0.5 # a tower in the line of it. Some were pulled down before now
		for i in 60:
			var a := (g0 + i * 4.0) * e; var b := (g0 + i * 4.0 + 4.0) * e; var ya := hill(a, line(a)); var yb := hill(b, line(b)); var lv := 0 if i < 9 else 1 if i < 24 else 2; var id := [lv, rng.randi() % 3, floori(i / 10.0) * e, "wall"]
			if not spots.has(id): spots[id] = []
			var dx := Vector3(b - a, yb - ya, line(b) - line(a)) / (b - a); spots[id].append(Transform3D(Basis(dx, Vector3.UP, Vector3.BACK), Vector3((a + b) / 2, (ya + yb) / 2 + h + 0.06, (line(a) + line(b)) / 2)))
			if absf(i * 4.0 - stand) < 2.0: spots[[1 if lv < 2 else 2, 0, e, "tower" if whole else "stub"]] = [Transform3D(Basis(), Vector3((a + b) / 2, (ya + yb) / 2 + h, (line(a) + line(b)) / 2 - 2.1))]
	for id: Array in spots:
		var key := [id[0], id[1], id[3]]
		if not meshes.has(key):
			var vx: float = [0.05, 0.1, 0.2][id[0]]; var sd: int = 60 + id[1] * 13; var bd := []; var box := [[-2.0, -7.6, -1.0], [2.0, 0.9, 1.0]]
			if id[3] == "wall": bd = [{"op": "stone", "at": [-3.0, -7.5, -0.95], "size": [6.0, 7.5, 1.9], "ramp": "wall", "course": 0.26, "stone": 0.46, "wear": 0.25, "seed": sd}, {"op": "stone", "at": [-3.0, 0.0, 0.53], "size": [6.0, 0.7, 0.42], "ramp": "wall", "course": 0.26, "stone": 0.5, "wear": 0.3, "seed": sd + 1}]
			else:
				var top := 3.6 if id[3] == "tower" else -2.4; box = [[-3.4, -7.6, -3.4], [3.4, 6.8, 3.4]]
				bd = [{"op": "stone", "at": [-2.8, -7.5, -2.8], "size": [5.6, 7.5 + top, 5.6], "ramp": "wall", "course": 0.26, "stone": 0.48, "wear": 0.2, "seed": sd}, {"op": "cut", "at": [-1.9, -3.9, -1.9], "size": [3.8, 3.9 + top + 0.1, 3.8]}, {"op": "cut", "at": [0.6, -3.9, -3.0], "size": [1.1, 1.9, 1.4]}]
				if id[3] == "tower": for w: float in [-1.2, 0.8]: bd.append({"op": "cut", "at": [w, 1.7, -3.0], "size": [0.5, 0.9, 6.0]})
				if id[3] == "tower": bd.append({"op": "roof", "at": [-3.2, top - 0.05, -3.2], "size": [6.4, 2.4, 6.4], "ramp": "slate", "kind": "gable_x", "thick": 0.2, "row": 0.32, "tile": 0.3, "seed": sd})
			meshes[key] = sim.make_mesh(JSON.stringify({"name": "curtain", "voxel": vx, "bounds": box, "ramps": ramps, "build": bd}))
		_many(meshes[key], spots[id], mats.tree, not low and id[0] == 0)

func hill(x: float, z: float) -> float:
	var n := noise; var d := maxf(absf(x) - land.x, maxf(z - land.z1, land.z0 - z)); if d <= 0.0: return -0.06 if not plan.meta.has("river") or absf(z - plan.meta.river[0]) > plan.meta.river[1] else -0.3 - plan.meta.river[2]
	var k := smoothstep(0.0, 26.0, d); var far := smoothstep(30.0, 190.0, d)
	var h := lie(x, z, n, k, far, d); if not plan.meta.has("river"): return h
	var r: Array = plan.meta.river; var e := maxf(0.0, absf(x) - land.x); var off := absf(z - course(x)); var wide: float = r[1] + e * 0.012; if off < wide: return -0.10 - (r[2] + e * 0.03) * clampf(3.0 * (1.0 - off / wide), 0.0, 1.0)
	return lerpf(-0.06, h, smoothstep(0.0, 30.0 + e * 0.15, off - wide)) # the river lies in a valley of its own making

func course(x: float) -> float: ## where the river runs: straight past the fort, then winding
	var e := maxf(0.0, absf(x) - land.x); return float(plan.meta.river[0]) + noise.get_noise_2d(x * 0.30, 1300.0) * 60.0 * smoothstep(0.0, 90.0, e)

func near_water(p: Vector3) -> float: ## how loud the river is from here: it fills the bank, and carries a long way at night
	if not plan.meta.has("river"): return 0.0
	var d := maxf(0.0, absf(p.z - course(p.x)) - float(plan.meta.river[1])); return absf(float(plan.meta.river[4])) * 0.75 / (1.0 + pow(d / 7.0, 1.4))

func _river() -> void:
	var r: Array = plan.meta.river; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var x := -260.0; var old := []
	while x <= 260.0:
		var e := maxf(0.0, absf(x) - land.x); var w: float = r[1] + e * 0.012; var c := course(x); var slope := (course(x + 0.5) - course(x - 0.5)); var sl := sqrt(1.0 + slope * slope); var row := [Vector3(x, r[3], c - w * sl), Vector3(x, r[3], c), Vector3(x, r[3], c + w * sl), w]
		if not old.is_empty():
			for i in 2:
				for q: Array in [[old, i], [row, i], [row, i + 1], [old, i], [row, i + 1], [old, i + 1]]: st.set_normal(Vector3.UP); st.set_uv(Vector2(0, (int(q[1]) - 1) * float(r[1]))); st.add_vertex(q[0][q[1]])
		old = row; x += 0.6 if e <= 0.0 else 1.5 + e * 0.02
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mats.river = _mat("river", {"run": r[4], "half_": r[1], "bridge": Vector4(plan.meta.ditch[3], r[0], r[1] * 0.36, 0)}); mi.material_override = mats.river; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func lie(x: float, z: float, n: FastNoiseLite, k: float, far: float, d: float) -> float:
	return -0.06 + (ridge(x, z) if land.has("curtain") else 0.0) + n.get_noise_2d(x * 0.6, z * 0.6) * 5.0 * k * land.amp - land.drop * smoothstep(0.0, 70.0, d) + (n.get_noise_2d(x * 0.18 + 90, z * 0.18) * 0.5 + 0.42) * land.far * far + n.get_noise_2d(x * 3.1, z * 3.1) * 0.12 * k

func _land() -> void: ## the country beyond the made ground. The mesh is only the lie of it; land.gdshader covers it with the same grass, moss and mud, and the fields
	noise.seed = int(plan.meta.seed); noise.frequency = 0.03
	var xs := PackedFloat32Array(); var x := -260.0
	while x <= 260.0: xs.append(x); x += lerpf(1.6, 9.0, smoothstep(24.0, 180.0, absf(x)))
	var c := xs.size(); var v := PackedVector3Array(); var col := PackedColorArray(); var idx := PackedInt32Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array()
	for j in c:
		for i in c:
			var p := Vector3(xs[i], hill(xs[i], xs[j]), xs[j]); v.append(p)
			var e := 0.8; nn.append(Vector3(hill(p.x - e, p.z) - hill(p.x + e, p.z), 2 * e, hill(p.x, p.z - e) - hill(p.x, p.z + e)).normalized())
			col.append(Color(noise.get_noise_2d(p.x * 0.55 + 300, p.z * 0.55) * 0.5 + 0.5, noise.get_noise_2d(p.x * 1.7, p.z * 1.7) * 0.5 + 0.5, smoothstep(8.0, 34.0, p.y), 1.0)); uv.append(Vector2(26.03, 0))
			if i < c - 1 and j < c - 1 and not (xs[i] > land.hole[0] and xs[i + 1] < land.hole[1] and xs[j] > land.hole[2] and xs[j + 1] < land.hole[3]):
				var a := j * c + i; idx.append_array([a, a + 1, a + c + 1, a, a + c + 1, a + c])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var u := {"wetness": land.get("wet", 0.3), "fields": float(land.fields), "seed": float(int(plan.meta.seed) % 97), "inner": Vector4(land.x, land.z0, land.z1, 0)}
	for r: String in ["grass", "moss", "mud"]:
		var cs := PackedVector3Array(); for q: Array in plan.ramps[r].shades: cs.append(Vector3(q[0], q[1], q[2]) / 255.0)
		var five := PackedVector3Array(); for i in 5: five.append(cs[int((i + 0.5) / 5.0 * cs.size())])
		u["c_" + r] = five
	var st: Array = plan.ramps.cobble.shades[1]; var gs: Array = plan.meta.gates; u["stones"] = Vector3(st[0], st[1], st[2]) / 255.0; u["roads"] = Vector4(gs[0].x if gs.size() else 9999.0, gs[1].x if gs.size() > 1 else 9999.0, float(plan.build[0].get("cobbled", 0)), 0.0)
	var mi := MeshInstance3D.new(); mi.mesh = m; mats.land = _mat("land", u); mi.material_override = mats.land; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

const WOOD_RAMPS := {"bark": {"mat": "wood", "gloss": 0.02, "shades": [[44, 36, 30], [60, 50, 41], [77, 66, 54], [95, 83, 68], [106, 108, 80]]}, "birch": {"mat": "wood", "gloss": 0.04, "shades": [[120, 114, 106], [158, 152, 142], [188, 182, 172], [206, 201, 190]]}, "pinebark": {"mat": "wood", "gloss": 0.02, "shades": [[70, 46, 34], [100, 64, 44], [132, 82, 54], [150, 98, 66]]}, "leaf": {"mat": "grass", "gloss": 0.02, "shades": [[34, 54, 16], [52, 80, 22], [74, 108, 28], [100, 134, 36], [130, 158, 48], [158, 178, 66]]}, "light": {"mat": "grass", "gloss": 0.03, "shades": [[54, 82, 26], [82, 114, 34], [114, 144, 46], [146, 170, 62], [176, 188, 84]]}, "needle": {"mat": "grass", "gloss": 0.02, "shades": [[24, 48, 30], [36, 66, 38], [52, 86, 48], [72, 108, 58], [96, 128, 74]]},
	"heath": {"mat": "grass", "gloss": 0.02, "shades": [[42, 34, 26], [62, 50, 34], [78, 66, 40], [96, 62, 74], [128, 82, 104]]}, "rock": {"mat": "stone", "gloss": 0.08, "shades": [[74, 74, 74], [94, 94, 92], [114, 112, 108], [130, 134, 112], [146, 142, 134]]}}
const TALL := {"oak": 8.5, "birch": 8.0, "pine": 11.0, "alder": 5.0, "thorn": 3.6}
var wood_mesh := {} # kind, seed, size of voxel, bare or not
func _wood(kind: String, k: int, vx: float, bare: bool) -> ArrayMesh:
	var id := [kind, k, vx, bare]; if wood_mesh.has(id): return wood_mesh[id]
	var h: float = TALL[kind]; var w: float = h * (0.62 if kind in ["oak", "thorn"] else 0.42) + 0.6
	wood_mesh[id] = sim.make_mesh(JSON.stringify({"name": kind, "voxel": vx, "bounds": [[-w, -0.6, -w], [w, h + 1.2, w]], "ramps": WOOD_RAMPS, "build": [{"op": "tree", "at": [0, 0, 0], "size": [0, 0, 0], "kind": kind, "h": h, "seed": 11 + k * 31, "bare": 1 if bare else 0}]})); return wood_mesh[id]
var woods: Array = [] # [multimesh, kind, k, voxel]
func leaves(bare: bool) -> void: ## in the cold months only the pines are green
	for q: Array in woods: if q[1] != "pine": q[0].mesh = _wood(q[1], q[2], q[3], bare)

func _pick(a: Array, r: float) -> String:
	var t := 0.0; for q: Array in a: t += q[1]
	r *= t; for q: Array in a: r -= q[1]; if r <= 0.0: return q[0]
	return a[-1][0]

func _many(mesh: ArrayMesh, at: Array, mat: Material, shadow := false) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = at.size(); for i in at.size(): mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); return mm

func out(p: Vector3) -> float: return maxf(absf(p.x) - land.x, maxf(p.z - land.z1, land.z0 - p.z))
func _trees() -> void:
	var n := noise; var rng := RandomNumberGenerator.new(); rng.seed = 7 + int(plan.meta.seed); mats.tree = _mat("tree"); woods.clear(); var spots := {}
	for i in int(2400 * land.trees):
		var a := rng.randf() * TAU; var r := 24.0 + pow(rng.randf(), 1.5) * 200.0; var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if out(p) < 5.0: continue # not on the ground people live on
		if p.z > -6 and absf(p.x) < 13 + p.z * 0.25: continue # they cut the view clear
		if land.has("curtain") and absf(p.z - line(p.x) - 4.0) < 16.0: continue # and along the Wall
		if absf(p.x - road(p.z)) < 4.0: continue
		if n.get_noise_2d(p.x * 0.9 + 40, p.z * 0.9) < 0.02 + (0.12 if r < 60 else 0.0): continue
		p.y = hill(p.x, p.z) - 0.1; if p.y > 24: continue
		var lv := 0 if r < 48.0 else 1 if r < 100.0 else 2; var kind := _pick(land.woods, rng.randf()); var id := [kind, rng.randi() % 2, [0.11, 0.2, 0.4][lv], int((a + 0.1) / TAU * 6.0) if lv < 2 else 0]
		if not spots.has(id): spots[id] = []
		spots[id].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU if kind != "thorn" else rng.randf_range(-0.4, 0.4)).scaled(Vector3.ONE * rng.randf_range(0.7, 1.25) * land.tall), p))
	for id: Array in spots: var mm := _many(_wood(id[0], id[1], id[2], false), spots[id], mats.tree, not low and id[2] < 0.15); tree_mm.append(mm); woods.append([mm, id[0], id[1], id[2]])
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

func _grass() -> void:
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
	var mesh := st.commit(); var cells := {}; mats.grass = _mat("grass")
	for i in int((4200 if low else 15000) * (land.grass[1] - land.grass[0]) * (land.grass[3] - land.grass[2]) / 472.0):
		var p := Vector3(rng.randf_range(land.grass[0], land.grass[1]), 0.4, rng.randf_range(land.grass[2], land.grass[3])); p.y -= pit(p.x, p.z); var g := sim.probe(ground, p)
		if not g.begins_with("grass"): continue
		var c := Vector2i(floori(p.x / 6.0), floori(p.z / 6.0))
		if not cells.has(c): cells[c] = []
		cells[c].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.6, 1.5), 1)), Vector3(p.x, 0.02 - pit(p.x, p.z), p.z)))
	for i in int(16000 if low else 52000): # and on out over the country, thinning as it goes
		var d := pow(rng.randf(), 1.8) * 36.0; var hx: float = land.x + d; var hz: float = (land.z1 - land.z0) * 0.5 + d; var mz: float = (land.z1 + land.z0) * 0.5; var al := rng.randf_range(-1, 1); var g_ := 1.0 if rng.randf() < 0.5 else -1.0
		var p := Vector3(hx * g_, 0, mz + hz * al) if rng.randf() < hz / (hx + hz) else Vector3(hx * al, 0, mz + hz * g_); if noise.get_noise_2d(p.x * 2.3 + 11, p.z * 2.3) < -0.12 or absf(p.x - road(p.z)) < 1.2: continue
		var c := Vector2i(1000 + floori(p.x / 14.0), floori(p.z / 14.0)); if not cells.has(c): cells[c] = []
		var reed: bool = land.scrub[0][0] == "reed" and noise.get_noise_2d(p.x * 1.1 + 50, p.z * 1.1) > 0.22
		cells[c].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.5, rng.randf_range(0.7, 1.7) * (2.2 if reed else 1.0), 1.5)), Vector3(p.x, hill(p.x, p.z) - 0.02, p.z)))
	for c: Vector2i in cells:
		var ts: Array = cells[c]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = ts.size()
		for i in ts.size(): mm.set_instance_transform(i, ts[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.layers = 2; mi.material_override = mats.grass; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi); grass_mm.append(mm)

func tick(delta: float, bright: float) -> void:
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
