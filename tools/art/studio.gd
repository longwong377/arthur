extends SceneTree
## A photographer's studio: people and things from assets/, on plain ground, drawn by the game's own renderer.
## PLAN=plan.json OUT=dir xvfb-run -a godot --path game --script ../tools/art/studio.gd     (see tools/art/sheet.py, which writes the plans)
## plan: {"size":[w,h], "mood":"summer_noon", "men":[{"model","weapon","shield","pos":[x,z],"yaw"}], "things":[{"model","pos":[x,y,z],"rot":[x,y,z]}], "shots":[{"name","cam":[x,y,z],"at":[x,y,z],"fov"}]}
var sim := LampWorld.new()

func _initialize() -> void: _go.call_deferred()

func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

func _go() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("PLAN"))); var out := OS.get_environment("OUT")
	var vp := root; vp.size = Vector2i(plan.size[0], plan.size[1]); vp.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var world := Node3D.new(); root.add_child(world)
	var look := Look.new(); world.add_child(look); sim.load_materials(Assets.text("data/materials.json")); sim.ground(60)
	var moods := Moods.new(false); world.add_child(moods); var view := WorldView.new(sim); world.add_child(view); var cam := Camera3D.new(); cam.near = 0.03; cam.far = 200; world.add_child(cam); cam.make_current()
	view.thing_mat(0.0).set_shader_parameter("cell", 0.003)     # world_view.gd rounds 3 and 4 mm voxels to a cell of nought, and those things then draw grey in the game
	var q := MeshInstance3D.new(); q.layers = 2; q.mesh = QuadMesh.new(); q.extra_cull_margin = 16384; var ink := ShaderMaterial.new(); ink.shader = load("res://shaders/ink.gdshader"); ink.render_priority = -100; ink.set_shader_parameter("cells", plan.get("cells", 300.0)); q.material_override = ink; q.position.z = -1; cam.add_child(q)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); fl.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.36, 0.37, 0.38); fm.roughness = 0.95; fl.material_override = fm; fl.visible = plan.get("floor", true); world.add_child(fl)
	moods.apply(plan.get("mood", "summer_noon"), null); look.apply("high", moods, vp); view.near = 100.0
	moods.env.background_mode = Environment.BG_COLOR; moods.env.background_color = Color(0.40, 0.44, 0.48); moods.env.background_energy_multiplier = 1.0; moods.env.volumetric_fog_enabled = false; moods.env.fog_enabled = false; moods.face.visible = false; moods.rain.visible = false; moods.snow.visible = false; look.lens.visible = false
	for m in moods.mist: m.visible = false
	if plan.has("sun"): moods.sun.rotation_degrees = Vector3(plan.sun[0], plan.sun[1], 0)
	if plan.has("wet"): RenderingServer.global_shader_parameter_set("wet", plan.wet)
	var cache := {}; var ids: Array[int] = []
	for m: Dictionary in plan.get("men", []):
		var id := sim.spawn_man(Assets.model(sim, cache, m.model), 0, Vector3(m.pos[0], 0, m.pos[1]), deg_to_rad(m.get("yaw", 0.0)), Assets.model(sim, cache, m.get("weapon", "")), Assets.model(sim, cache, m.get("shield", "")), "x"); ids.append(id)
	sim.step(int(plan.get("steps", 60)))
	for i in ids.size(): var s := sim.man(ids[i]); print("man ", plan.men[i].model, " chest ", s.chest, " head ", s.head, " down ", s.down)
	var tm := {}
	for t: Dictionary in plan.get("things", []):
		var n := sim.spawn_prop(Assets.model(sim, cache, t.model), Vector3(0, 50 + 5 * tm.size(), 0), 0, true); tm[n] = t
	view.sync(0.0); view.settle()
	for n: int in tm: view.views[n].root.transform = Transform3D(Basis.from_euler(_v(tm[n].get("rot", [0, 0, 0])) * PI / 180.0), _v(tm[n].pos))
	var tri := 0
	for v: WorldView.View in view.views.values():
		if v.base: var k := 0; for i in v.base.mesh.get_surface_count(): k += v.base.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
		if v.base: tri = 0; for i in v.base.mesh.get_surface_count(): tri += v.base.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
		if v.base: print("triangles ", plan.men[v.fighter].model if v.fighter >= 0 else v.id, " ", tri, " blocks ", v.base.mesh.get_surface_count())
	for v: WorldView.View in view.views.values(): for l in v.lods: l.visibility_range_end = 0.0; l.visible = l == v.base or l == v.lods[3]
	for s: Dictionary in plan.shots:
		cam.fov = s.get("fov", 30.0); cam.global_position = _v(s.cam); cam.look_at(_v(s.at)); moods.follow(cam.global_position)
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw; vp.get_texture().get_image().save_png(out + "/" + s.name + ".png"); print("shot ", s.name)
	quit()
