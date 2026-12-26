class_name Moods
extends Node3D
## Time of day and weather, all from data/moods.json.

var all := {}
var now := {}
var key := ""
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var rain := MultiMeshInstance3D.new()
var snow := MultiMeshInstance3D.new()
var mist: Array[MeshInstance3D] = []
var low := false
var skies := {}
var face := MeshInstance3D.new()
var face_mat := ShaderMaterial.new()
var fog3d := false
var rain_k := 1.0

static func c3(a: Array) -> Color: return Color(a[0], a[1], a[2])

func _init(low_: bool) -> void:
	low = low_
	all = Assets.json("data/moods.json")
	sky_mat.shader = load("res://shaders/sky.gdshader"); skies = Assets.json("assets/sky/skies.json")
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY; env.sky = sky # the HDRI is the ambient light, the reflections and the backdrop
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0 # deep shade, full colour in the light
	env.fog_enabled = true; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.55
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_strength = 1.0; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.6; env.glow_hdr_scale = 1.4; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE; env.glow_normalized = true
	for i in 7: env.set_glow_level(i, [0.0, 1.0, 0.9, 0.6, 0.35, 0.15, 0.0][i])
	env.adjustment_enabled = true
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60.0; sun.directional_shadow_split_1 = 0.07; sun.directional_shadow_split_2 = 0.18; sun.directional_shadow_split_3 = 0.45; sun.directional_shadow_blend_splits = true; sun.shadow_bias = 0.02; sun.shadow_normal_bias = 0.8
	face_mat.shader = load("res://shaders/sun.gdshader"); var fq := QuadMesh.new(); face.mesh = fq; face.material_override = face_mat; face.layers = 2; face.extra_cull_margin = 80.0; face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(face)
	rain.layers = 2; snow.layers = 2 # layer 2 is everything a reflection must not see: air, screen effects, people
	add_child(sun)
	for m: MultiMeshInstance3D in [rain, snow]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var q := QuadMesh.new(); q.size = Vector2.ONE; mm.mesh = q; m.multimesh = mm
		m.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/fall.gdshader"); sm.render_priority = 20; m.material_override = sm; add_child(m)
	for i in 4:
		var p := PlaneMesh.new(); p.size = Vector2(320, 320); var mi := MeshInstance3D.new(); mi.layers = 2; mi.mesh = p; mi.position = Vector3(0, [-1.2, 0.5, 2.6, 5.0][i], [40, 0, 60, 90][i]); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/mist.gdshader"); sm.render_priority = 5; mi.material_override = sm; add_child(mi); mist.append(mi)

func apply(k: String, place: Place) -> void:
	key = k; now = all[k]; var m := now; var d: Dictionary = skies[k]
	# the sun's colour is what is left after the same air the HDRI was made from
	var l := Vector3(d.sun[0], d.sun[1], d.sun[2]); var e := maxf(l.x, maxf(l.y, l.z)); sun.rotation_degrees = Vector3(m.sun[0], m.sun[1], 0); sun.light_color = Color(l.x / e, l.y / e, l.z / e).linear_to_srgb(); sun.light_energy = e * m.sun_gain * (1.55 if m.disc > 0 else 1.0)
	sky_mat.set_shader_parameter("pano", load("res://assets/sky/%s%s.hdr" % [k, "_low" if low else ""])); sky_mat.set_shader_parameter("gain", m.sky_gain); sky_mat.set_shader_parameter("flow", Vector2(m.gust[0], m.gust[1]) + Vector2(0.1, 0.03))
	face.visible = m.disc > 0; face_mat.set_shader_parameter("tint", l / e); face_mat.set_shader_parameter("power", m.disc)
	env.ambient_light_sky_contribution = 1.0; env.ambient_light_energy = m.ambient_gain * (0.80 if m.disc > 0 else 1.0); env.tonemap_exposure = m.exposure * 0.86 * (1.7 if low else 1.0); # the browser renderer has no bounce or screen light, so it is lifted
	env.tonemap_agx_contrast = m.contrast; env.adjustment_saturation = m.sat
	refog()
	for p: String in ["wet", "frost"]: RenderingServer.global_shader_parameter_set(p, m[p])
	RenderingServer.global_shader_parameter_set("rain", 1.0 if m.rain > 0 else 0.0); RenderingServer.global_shader_parameter_set("gust", Vector2(m.gust[0], m.gust[1]))
	_fall(rain, int(m.rain * rain_k), {"speed": 13.0, "size": Vector2(0.0055, 0.42), "tint": Color(0.72, 0.80, 0.94, 0.30), "blow": Vector3(m.gust[0], 0, m.gust[1]) * 2.2, "flutter": 0.0, "gain": d.sky[1] * 3.0 * m.sky_gain})
	_fall(snow, int(m.snow * rain_k), {"speed": 0.7, "size": Vector2(0.022, 0.022), "tint": Color(1, 1, 1, 0.85), "blow": Vector3(m.gust[0], 0, m.gust[1]) * 1.2, "flutter": 0.35, "gain": d.sky[1] * 3.0 * m.sky_gain})
	var air: Vector3 = Vector3(d.sky[0], d.sky[1], d.sky[2]) * m.sky_gain * m.get("haze", 1.0); haze = Color(air.x, air.y, air.z)
	for i in mist.size():
		mist[i].visible = m.mist > 0.01; var sm: ShaderMaterial = mist[i].material_override
		sm.set_shader_parameter("tint", Vector3(haze.r, haze.g, haze.b) * 1.15); sm.set_shader_parameter("amount", m.mist * [0.8, 0.30, 0.42, 0.36][i]); sm.set_shader_parameter("slide", Vector2(m.gust[0], m.gust[1]) * [0.05, 0.08, 0.06, 0.04][i] + Vector2(0.012, 0.004)); sm.set_shader_parameter("scale", [0.07, 0.11, 0.05, 0.04][i])
	if place and place.mats.has("river"): # by day the mirror of the sky does this; at night that is too faint for the eye to find the water
		var dim := clampf(1.0 - float(m.sky_gain) * 2.0, 0.0, 1.0); var rv: ShaderMaterial = place.mats.river; rv.set_shader_parameter("sky_", air * 3.0 * dim); rv.set_shader_parameter("lamp_", (l / e) * sun.light_energy * 0.8 * dim); rv.set_shader_parameter("lamp_dir", sun.basis.z)
	if place:
		place.leaves(m.get("bare", false)); place.mats.tree.set_shader_parameter("tint", Vector3(m.tree[0], m.tree[1], m.tree[2])); place.country.tint(Vector3(m.tree[0], m.tree[1], m.tree[2])); place.sim.set_wind(Vector3(m.gust[0], 0, m.gust[1]) * 1.5)

var haze := Color.WHITE
func refog() -> void: ## near air: real volume where the machine can, layered distance fog everywhere
	if now.is_empty(): return
	var m := now; var d: Dictionary = skies[key]; var g: float = m.sky_gain * m.get("haze", 1.0); var c := Color(d.sky[0] * g, d.sky[1] * g, d.sky[2] * g); var t := maxf(c.r, maxf(c.g, c.b)); env.fog_light_color = Color(c.r / t, c.g / t, c.b / t).linear_to_srgb(); env.fog_light_energy = t; env.fog_density = m.fog_density; env.fog_sun_scatter = 0.12; env.fog_height = 4.0; env.fog_height_density = 0.0
	env.volumetric_fog_enabled = fog3d and m.fog3d > 0.0; env.volumetric_fog_density = m.fog3d; env.volumetric_fog_albedo = Color(0.92, 0.94, 0.97); env.volumetric_fog_anisotropy = 0.45; env.volumetric_fog_length = 48.0; env.volumetric_fog_ambient_inject = 0.55; env.volumetric_fog_sky_affect = 0.0; env.volumetric_fog_detail_spread = 2.0; env.volumetric_fog_gi_inject = 0.6

func _fall(n: MultiMeshInstance3D, count: int, params: Dictionary) -> void:
	if low: count = count / 3
	n.visible = count > 0
	n.multimesh.instance_count = count
	for i in count: n.multimesh.set_instance_transform(i, Transform3D())
	for k: String in params: (n.material_override as ShaderMaterial).set_shader_parameter(k, params[k])

func follow(cam: Vector3) -> void:
	face.global_position = cam + sun.global_basis.z * 420.0
	for n: MultiMeshInstance3D in [rain, snow]: (n.material_override as ShaderMaterial).set_shader_parameter("centre", cam)
