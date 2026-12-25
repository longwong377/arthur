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

static func c3(a: Array) -> Color: return Color(a[0], a[1], a[2])

func _init(low_: bool) -> void:
	low = low_
	all = Assets.json("data/moods.json")
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_64; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if false else Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 3.0
	env.fog_enabled = true; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.25
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.15; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	if not low:
		env.ssao_enabled = true; env.ssao_radius = 0.55; env.ssao_intensity = 2.0; env.ssao_power = 1.5; env.ssao_light_affect = 0.15
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 46.0; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.shadow_bias = 0.03; sun.shadow_normal_bias = 1.0; sun.shadow_blur = 0.6; sun.light_angular_distance = 0.0
	add_child(sun)
	for m: MultiMeshInstance3D in [rain, snow]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var q := QuadMesh.new(); q.size = Vector2.ONE; mm.mesh = q; m.multimesh = mm
		m.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000)); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/fall.gdshader"); sm.render_priority = 20; m.material_override = sm; add_child(m)
	for i in 4:
		var p := PlaneMesh.new(); p.size = Vector2(320, 320); var mi := MeshInstance3D.new(); mi.mesh = p; mi.position = Vector3(0, [-1.2, 0.5, 2.6, 5.0][i], [40, 0, 60, 90][i]); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/mist.gdshader"); sm.render_priority = 5; mi.material_override = sm; add_child(mi); mist.append(mi)

func apply(k: String, place: Place) -> void:
	key = k; now = all[k]; var m := now
	sun.rotation_degrees = Vector3(m.sun[0], m.sun[1], 0); sun.light_color = c3(m.sun_color); sun.light_energy = m.sun_energy
	env.ambient_light_color = c3(m.ambient); env.ambient_light_energy = m.ambient_energy
	env.fog_light_color = c3(m.fog); env.fog_density = m.fog_density; env.tonemap_exposure = m.exposure; env.adjustment_saturation = m.sat; env.adjustment_contrast = m.contrast
	for p: String in ["top", "horizon", "below", "cloud_lit", "cloud_dark", "glow"]: sky_mat.set_shader_parameter(p, c3(m[p]))
	for p: String in ["cover", "soft", "stars"]: sky_mat.set_shader_parameter(p, m[p])
	RenderingServer.global_shader_parameter_set("wet", m.wet); RenderingServer.global_shader_parameter_set("frost", m.frost); RenderingServer.global_shader_parameter_set("gust", Vector2(m.gust[0], m.gust[1]))
	_fall(rain, int(m.rain), {"speed": 13.0, "size": Vector2(0.007, 0.42), "tint": Color(0.72, 0.80, 0.94, 0.34), "blow": Vector3(m.gust[0], 0, m.gust[1]) * 2.2, "flutter": 0.0})
	_fall(snow, int(m.snow), {"speed": 0.7, "size": Vector2(0.022, 0.022), "tint": Color(1, 1, 1, 0.85), "blow": Vector3(m.gust[0], 0, m.gust[1]) * 1.2, "flutter": 0.35})
	for i in mist.size():
		mist[i].visible = m.mist > 0.01; var sm: ShaderMaterial = mist[i].material_override
		sm.set_shader_parameter("tint", c3(m.fog).lightened(0.12)); sm.set_shader_parameter("amount", m.mist * [0.8, 0.30, 0.42, 0.36][i]); sm.set_shader_parameter("slide", Vector2(m.gust[0], m.gust[1]) * [0.05, 0.08, 0.06, 0.04][i] + Vector2(0.012, 0.004)); sm.set_shader_parameter("scale", [0.07, 0.11, 0.05, 0.04][i])
	if place:
		place.mats.tree.set_shader_parameter("tint", Vector3(m.tree[0], m.tree[1], m.tree[2])); place.mats.land.set_shader_parameter("tint", Vector3(m.land[0], m.land[1], m.land[2])); place.sim.set_wind(Vector3(m.gust[0], 0, m.gust[1]) * 1.5)

func _fall(n: MultiMeshInstance3D, count: int, params: Dictionary) -> void:
	if low: count = count / 3
	n.visible = count > 0
	n.multimesh.instance_count = count
	for i in count: n.multimesh.set_instance_transform(i, Transform3D())
	for k: String in params: (n.material_override as ShaderMaterial).set_shader_parameter(k, params[k])

func follow(cam: Vector3) -> void:
	for n: MultiMeshInstance3D in [rain, snow]: (n.material_override as ShaderMaterial).set_shader_parameter("centre", cam)
