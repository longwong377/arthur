class_name Place
extends Node3D
## Raises a place from its data file: voxel buildings, loose things, fires, the land beyond.

var sim: LampWorld
var models := {}
var plan := {}
var ground := -1
var fires: Array[Dictionary] = []
var mats := {}
var low := false
var jump_t := 0.0
var name_id := ""
var land := {"x": 14.0, "z0": -14.0, "z1": 15.0, "wall_x": 12.0, "wall_z": 10.0, "hole": [-11.8, 11.0, -11.0, 11.0], "grass": [-11.8, 11.8, -11.0, 9.0]} # where the made ground ends and the hills begin
var spare: Array[Dictionary] = [] # flames waiting for a roof to burn
var lamp := {}
var probe := ReflectionProbe.new()
var grass_mm: Array[MultiMesh] = []
var tree_mm: Array[MultiMesh] = []

func build(w: LampWorld, name_: String, low_: bool) -> void:
	sim = w; low = low_; name_id = name_
	var txt := Assets.text("data/places/%s.json" % name_)
	plan = JSON.parse_string(txt); land.merge(plan.meta.get("land", {}), true)
	ground = sim.build_place(txt, Vector3.ZERO)
	sim.ground(60)
	for p: Array in plan.meta.fires: _fire(Vector3(p[1], 0.86, p[2]), 1.0)
	for p: Array in plan.meta.get("torches", []): _fire(Vector3(p[0], p[1], p[2]), 0.8)
	if plan.meta.has("lamp"):
		var l: Array = plan.meta.lamp; lamp = _fire(Vector3(l[0], l[1] + 0.86, l[2]), 1.25)
		for i in 26: var f := _fire(Vector3(0, -50, 0), 1.9, i < 5); _show(f, false); spare.append(f)
	_land(); _trees(); _grass(); _banners()
	probe.position = Vector3(0, 2.4, -0.5); probe.size = Vector3(25.0, 11.0, 24.0); probe.origin_offset = Vector3(0, -0.4, 0); probe.box_projection = true; probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT; probe.max_distance = 220.0; probe.blend_distance = 1.5; probe.update_mode = ReflectionProbe.UPDATE_ONCE; probe.cull_mask = 1; add_child(probe)

func dress() -> void: ## clear the yard and set everything loose back in its place
	sim.clear_all()
	for p: Array in plan.meta.props: sim.spawn_prop(Assets.model(sim, models, p[0]), Vector3(p[1], 0.05, p[2]), p[3] if p.size() > 3 else 0.0, false)
	for p: Array in plan.meta.rooted: sim.spawn_prop(Assets.model(sim, models, p[0]), Vector3(p[1], 0, p[2]), p[3], true)
	for p: Array in plan.meta.fires: sim.spawn_prop(Assets.model(sim, models, p[0]), Vector3(p[1], 0, p[2]), 0.0, true)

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

func hill(x: float, z: float, n: FastNoiseLite) -> float:
	var d := maxf(absf(x) - land.x, maxf(z - land.z1, land.z0 - z))
	var k := smoothstep(0.0, 26.0, d)
	var far := smoothstep(30.0, 190.0, d)
	var h := -2.2 * k + n.get_noise_2d(x * 0.6, z * 0.6) * 5.0 * k + (n.get_noise_2d(x * 0.18 + 90, z * 0.18) * 0.5 + 0.42) * 44.0 * far
	return -0.12 + floorf(h / 0.22) * 0.22 if d > 0 else -0.12

func _land() -> void:
	var n := FastNoiseLite.new(); n.seed = 180; n.frequency = 0.03
	var xs := PackedFloat32Array(); var x := -260.0
	while x <= 260.0: xs.append(x); x += lerpf(1.6, 11.0, smoothstep(18.0, 160.0, absf(x)))
	var c := xs.size(); var v := PackedVector3Array(); var col := PackedColorArray(); var idx := PackedInt32Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array()
	for j in c:
		for i in c:
			var p := Vector3(xs[i], hill(xs[i], xs[j], n), xs[j]); v.append(p)
			var e := 1.5; nn.append(Vector3(hill(p.x - e, p.z, n) - hill(p.x + e, p.z, n), 2 * e, hill(p.x, p.z - e, n) - hill(p.x, p.z + e, n)).normalized())
			var t := n.get_noise_2d(p.x * 1.7, p.z * 1.7) * 0.5 + 0.5; var g := Color(0.27, 0.38, 0.16).lerp(Color(0.42, 0.52, 0.22), t).lerp(Color(0.40, 0.33, 0.26), smoothstep(8.0, 30.0, p.y) * 0.8); g.a = 1.0
			col.append(g); uv.append(Vector2(26.03, 0))
			if i < c - 1 and j < c - 1 and not (xs[i] > land.hole[0] and xs[i + 1] < land.hole[1] and xs[j] > land.hole[2] and xs[j + 1] < land.hole[3]):
				var a := j * c + i; idx.append_array([a, a + 1, a + c + 1, a, a + c + 1, a + c])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new(); mi.mesh = m; mats.land = _mat("land"); mi.material_override = mats.land; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	# the Wall itself, walking away over the hills on both sides
	var ramps := {}; for k: String in ["mortar", "grey", "cap"]: ramps[k] = plan.ramps[k]
	var seg := sim.make_mesh(JSON.stringify({"name": "seg", "voxel": 0.12, "bounds": [[-6.2, -6, -1.2], [6.2, 6.2, 1.2]], "ramps": ramps, "build": [{"op": "stone", "at": [-6.2, -6, -0.8], "size": [12.4, 10.0, 1.6], "ramp": "grey", "course": 0.36, "stone": 0.84, "wear": 0.05}, {"op": "repeat", "at": [-6.0, 4.0, 0.3], "n": 6, "step": [2.0, 0, 0], "do": [{"op": "stone", "at": [0, 0, 0], "size": [2.0, 0.6, 0.5], "ramp": "grey", "course": 0.36, "stone": 0.84}, {"op": "stone", "at": [0.2, 0.6, 0], "size": [1.2, 0.72, 0.5], "ramp": "cap", "course": 0.36, "stone": 0.84}]}]}))
	var tower := sim.make_mesh(JSON.stringify({"name": "tw", "voxel": 0.12, "bounds": [[-3, -6, -3], [3, 11, 3]], "ramps": {"mortar": ramps.mortar, "grey": ramps.grey, "cap": ramps.cap, "wood_dark": plan.ramps.wood_dark, "tile": plan.ramps.tile}, "build": [{"op": "stone", "at": [-2.2, -6, -2.2], "size": [4.4, 12.4, 4.4], "ramp": "grey", "course": 0.36, "stone": 0.84}, {"op": "stone", "at": [-2.4, 5.6, -2.4], "size": [4.8, 0.36, 4.8], "ramp": "cap", "course": 0.36, "stone": 0.84}, {"op": "cut", "at": [-0.4, 3.4, -2.6], "size": [0.6, 1.2, 0.9]}, {"op": "wood", "at": [-2.0, 6.4, -2.0], "size": [0.24, 1.8, 0.24], "ramp": "wood_dark", "axis": "y"}, {"op": "wood", "at": [1.76, 6.4, -2.0], "size": [0.24, 1.8, 0.24], "ramp": "wood_dark", "axis": "y"}, {"op": "wood", "at": [-2.0, 6.4, 1.76], "size": [0.24, 1.8, 0.24], "ramp": "wood_dark", "axis": "y"}, {"op": "wood", "at": [1.76, 6.4, 1.76], "size": [0.24, 1.8, 0.24], "ramp": "wood_dark", "axis": "y"}, {"op": "roof", "at": [-2.9, 7.9, -2.9], "size": [5.8, 2.0, 5.8], "kind": "hip", "ramp": "tile", "thick": 0.24, "row": 0.42, "tile": 0.48}]}))
	mats.far = _mat("thing", {"cell": 0.12, "fleck": 1.0})
	for side: float in [-1.0, 1.0]:
		var p := Vector2(land.wall_x * side, land.wall_z); var ang := 0.0
		for i in 17:
			ang = lerpf(ang, 0.32 + sin(i * 0.7 + side) * 0.35, 0.3)
			var q := p + Vector2(cos(ang) * side, sin(ang)) * 11.6
			var a := hill(p.x, p.y, n); var b := hill(q.x, q.y, n); var mid := (p + q) * 0.5
			var s := MeshInstance3D.new(); s.mesh = seg; s.material_override = mats.far; s.position = Vector3(mid.x, (a + b) * 0.5, mid.y); s.rotation = Vector3(0, -ang * side, atan2(b - a, 11.6) * side); add_child(s)
			if i % 5 == 4: var t := MeshInstance3D.new(); t.mesh = tower; t.material_override = mats.far; t.position = Vector3(q.x, b + 0.4, q.y); t.rotation.y = -ang * side; add_child(t)
			p = q

func _trees() -> void:
	var n := FastNoiseLite.new(); n.seed = 180; n.frequency = 0.03
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var ramps := {"mortar": plan.ramps.mortar, "wood_dark": plan.ramps.wood_dark, "leaf": {"mat": "grass", "gloss": 0.02, "shades": [[26, 44, 22], [36, 58, 27], [48, 74, 33], [62, 92, 40], [80, 112, 48]]}, "pine": {"mat": "grass", "gloss": 0.02, "shades": [[18, 34, 24], [25, 45, 30], [34, 57, 36], [45, 71, 42]]}}
	mats.tree = _mat("tree")
	var kinds: Array[ArrayMesh] = []
	for vx: float in [0.18, 0.36, 0.72]:
		kinds.append(sim.make_mesh(JSON.stringify({"name": "oak", "voxel": vx, "bounds": [[-3, -0.6, -3], [3, 7.2, 3]], "ramps": ramps, "build": [{"op": "wood", "at": [-0.27, -0.5, -0.27], "size": [0.54, 3.4, 0.54], "ramp": "wood_dark", "axis": "y"}, {"op": "blob", "at": [-2.7, 1.8, -2.4], "size": [5.0, 3.6, 4.6], "ramp": "leaf", "seed": 3, "rough": 0.75, "freq": 1.1, "holes": 0.16}, {"op": "blob", "at": [-1.6, 3.2, -2.0], "size": [4.2, 3.8, 4.4], "ramp": "leaf", "seed": 8, "rough": 0.7, "freq": 1.2, "holes": 0.16}]})))
		kinds.append(sim.make_mesh(JSON.stringify({"name": "pine", "voxel": vx, "bounds": [[-2.4, -0.6, -2.4], [2.4, 9.4, 2.4]], "ramps": ramps, "build": [{"op": "wood", "at": [-0.18, -0.5, -0.18], "size": [0.36, 8.4, 0.36], "ramp": "wood_dark", "axis": "y"}, {"op": "blob", "at": [-2.3, 1.2, -2.3], "size": [4.6, 2.8, 4.6], "ramp": "pine", "seed": 3, "rough": 0.8, "freq": 1.6, "holes": 0.2}, {"op": "blob", "at": [-1.8, 3.4, -1.8], "size": [3.6, 2.7, 3.6], "ramp": "pine", "seed": 5, "rough": 0.8, "freq": 1.6, "holes": 0.2}, {"op": "blob", "at": [-1.3, 5.4, -1.3], "size": [2.6, 3.8, 2.6], "ramp": "pine", "seed": 6, "rough": 0.7, "freq": 1.6, "holes": 0.2}]})))
	var spots := [[], [], [], [], [], []]
	for i in 2400:
		var a := rng.randf() * TAU; var r := 24.0 + pow(rng.randf(), 1.5) * 200.0; var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.z - 12) < 9 + (land.z1 - 15.0) * 0.8 and absf(p.x) < 60: continue
		if n.get_noise_2d(p.x * 0.9 + 40, p.z * 0.9) < 0.02 + (0.12 if r < 60 else 0.0): continue
		p.y = hill(p.x, p.z, n) - 0.2
		if p.y > 24: continue
		spots[(0 if rng.randf() < 0.6 else 1) + (0 if r < 46.0 else 2 if r < 95.0 else 4)].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), p))
	for k in 6:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = kinds[k]; mm.instance_count = spots[k].size()
		for i in spots[k].size(): mm.set_instance_transform(i, spots[k][i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats.tree; tree_mm.append(mm); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _grass() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := 0.022; var tall := 2.6
	for b in 9:
		var o := Vector3(rng.randf_range(-0.11, 0.11), 0, rng.randf_range(-0.11, 0.11)); var h := rng.randi_range(3, 5); var ln := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * 0.4; var turn := rng.randf() * PI
		for s in h:
			var c := Color(0.27, 0.40, 0.15).lerp(Color(0.55, 0.70, 0.27), float(s) / h) * rng.randf_range(0.9, 1.08); c.a = 1.0
			var k := floorf(pow(float(s) / h, 2.0) * h * 0.5); var p := o + Vector3(ln.x * k * u, s * u * tall, ln.y * k * u); var ax := Vector3(cos(turn), 0, sin(turn)) * u * (0.55 if s < h - 1 else 0.35)
			var up := Vector3(0, u * tall, 0); var q := [p - ax, p + ax, p + ax + up, p - ax + up]
			for i: int in [0, 1, 2, 0, 2, 3]: st.set_color(c); st.set_normal(Vector3.UP); st.add_vertex(q[i])
	var mesh := st.commit(); var cells := {}; mats.grass = _mat("grass")
	for i in int((4200 if low else 15000) * (land.grass[1] - land.grass[0]) * (land.grass[3] - land.grass[2]) / 472.0):
		var p := Vector3(rng.randf_range(land.grass[0], land.grass[1]), 0.4, rng.randf_range(land.grass[2], land.grass[3])); var g := sim.probe(ground, p)
		if not g.begins_with("grass"): continue
		var c := Vector2i(floori(p.x / 6.0), floori(p.z / 6.0))
		if not cells.has(c): cells[c] = []
		cells[c].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, rng.randf_range(0.6, 1.5), 1)), Vector3(p.x, 0.02, p.z)))
	for c: Vector2i in cells:
		var ts: Array = cells[c]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = ts.size()
		for i in ts.size(): mm.set_instance_transform(i, ts[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.layers = 2; mi.material_override = mats.grass; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi); grass_mm.append(mm)

func _banners() -> void:
	mats.banner = _mat("banner")
	for b: Array in plan.meta.get("banners", [[-3.4, 3.7, 9.06], [3.4, 3.7, 9.06], [6.6, 4.9, 8.16]]):
		var q := PlaneMesh.new(); q.size = Vector2(1.0, 2.0); q.subdivide_width = 12; q.subdivide_depth = 24; q.orientation = PlaneMesh.FACE_Z
		var mi := MeshInstance3D.new(); mi.mesh = q; mi.material_override = mats.banner; mi.position = Vector3(b[0], b[1] - 1.0, b[2]); mi.rotation.y = 0.0 if b.size() > 3 else PI; add_child(mi)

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
