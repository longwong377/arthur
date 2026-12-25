class_name Look
extends Node
## The renderer's settings desk: loads the material system, applies a quality level, and lowers it if a machine struggles.

const ORDER := ["low", "medium", "high", "ultra"]
var levels := {}
var q := {}
var key := ""
var compat := false
var blur: CompositorEffect # scripts/motion_blur.gd; the browser cannot even read that script, so it is loaded by hand
var lens := ColorRect.new()
var slow := 0.0
var watch := 6.0
signal changed

func _init() -> void:
	compat = RenderingServer.get_current_rendering_method() == "gl_compatibility"; levels = Assets.json("data/quality.json"); _materials()
	var c := CanvasLayer.new(); c.layer = 1; lens.set_anchors_preset(Control.PRESET_FULL_RECT); lens.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/lens.gdshader"); lens.material = m; c.add_child(lens); add_child(c)

func _materials() -> void: ## one map array and one small table hold every material in the game
	var names: Array = ["air"] + Assets.json("data/materials.json").keys(); var d := Assets.json("data/surfaces.json"); var t := Image.create(32, 3, false, Image.FORMAT_RGBAF)
	for i in names.size():
		var s: Dictionary = d.get(names[i], d.air); t.set_pixel(i, 0, Color(s.get("scale", 1.0), s.get("bump", 1.0), s.get("metal", 0.0), s.get("f0", 0.5))); t.set_pixel(i, 1, Color(s.get("spec", 0.5), s.get("skin", 0.0), s.get("through", 0.0), s.get("soak", 0.0))); t.set_pixel(i, 2, Color(s.get("stain", 0.0), 0, 0, 0))
	table = ImageTexture.create_from_image(t); RenderingServer.global_shader_parameter_set("surf_table", table.get_rid())
	maps = load("res://assets/surfaces/surfaces%s.png" % ("_low" if compat else "")); RenderingServer.global_shader_parameter_set("surf_map", maps.get_rid())
var table: ImageTexture
var maps: TextureLayered

func pick() -> String:
	if compat: return "browser"
	var w: String = OS.get_environment("QUALITY") if OS.get_environment("QUALITY") != "" else Settings.data.quality
	return key if w == "auto" and key != "" else "high" if w == "auto" else w

func apply(k: String, moods: Moods, vp: Viewport) -> void:
	key = k; q = levels[k]; var e := moods.env; var RS := RenderingServer
	vp.use_taa = q.aa == "taa"; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if q.aa == "smaa" else Viewport.SCREEN_SPACE_AA_DISABLED; vp.msaa_3d = Viewport.MSAA_4X if q.aa == "msaa" else Viewport.MSAA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q.scale < 1.0 and not compat else Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = q.scale; vp.use_debanding = true; vp.anisotropic_filtering_level = Viewport.ANISOTROPY_2X if q.scale < 1.0 or compat else Viewport.ANISOTROPY_8X
	vp.positional_shadow_atlas_size = 4096 if q.shadow > 2048 else 2048; vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4; RS.directional_shadow_atlas_set_size(q.shadow, false)
	RS.directional_soft_shadow_filter_set_quality(q.soft); RS.positional_soft_shadow_filter_set_quality(maxi(q.soft - 1, 1))
	moods.sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][q.splits]
	moods.sun.shadow_contact_shadows_allow = q.contact; moods.sun.light_angular_distance = 0.5 if q.soft > 1 else 0.0; moods.sun.shadow_blur = 0.8
	e.ssao_enabled = q.ssao > 0; e.ssao_radius = 0.7; e.ssao_intensity = 2.2; e.ssao_power = 1.5; e.ssao_detail = 0.7; e.ssao_light_affect = 0.0; e.ssao_ao_channel_affect = 0.0
	e.ssil_enabled = q.ssil; e.ssil_radius = 3.0; e.ssil_intensity = 1.0; e.ssr_enabled = q.ssr > 0; e.ssr_max_steps = maxi(q.ssr, 8); e.ssr_fade_in = 0.1; e.ssr_fade_out = 1.5; e.ssr_depth_tolerance = 0.25
	e.sdfgi_enabled = q.gi; e.sdfgi_use_occlusion = true; e.sdfgi_min_cell_size = 0.12; e.sdfgi_cascades = 5; e.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT; e.sdfgi_energy = 1.0; e.sdfgi_bounce_feedback = 0.4
	if not compat:
		RS.environment_set_ssao_quality([1, 1, 2, 3][q.ssao], q.ssao < 3, 0.5, 2, 45.0, 90.0); RS.environment_set_ssil_quality(1 if q.ssao < 3 else 2, true, 0.5, 4, 40.0, 80.0); RS.environment_set_ssr_half_size(q.ssr < 128); RS.environment_set_volumetric_fog_volume_size(96 if q.ssao > 2 else 72, 64); RS.gi_set_use_half_resolution(true)
	moods.env.sky.radiance_size = Sky.RADIANCE_SIZE_256 if q.radiance > 128 else Sky.RADIANCE_SIZE_128; moods.fog3d = q.fog3d; moods.rain_k = q.rain; moods.refog()
	_blur(vp, q.blur and Settings.data.motion_blur > 0.0); lens_set(); changed.emit()

func _blur(vp: Viewport, on: bool) -> void:
	var w := vp.get_camera_3d(); if compat or not w: return
	if on and not blur: blur = load("res://scripts/motion_blur.gd").new()
	if blur: blur.enabled = on; blur.set("strength", Settings.data.motion_blur)

func wear(cam: Camera3D) -> void: ## give a camera the film effects
	if compat: return
	if not blur: blur = load("res://scripts/motion_blur.gd").new()
	var c := Compositor.new(); var fx: Array[CompositorEffect] = [blur]; c.compositor_effects = fx; cam.compositor = c

func lens_set() -> void: var m: ShaderMaterial = lens.material; m.set_shader_parameter("sharp", 0.5 if q.aa == "taa" else 0.15); m.set_shader_parameter("grain", 0.020 * Settings.data.film); m.set_shader_parameter("dark", 0.30 * Settings.data.film); m.set_shader_parameter("fringe", 0.0)

func tick(delta: float, moods: Moods, vp: Viewport) -> void: ## automatic: three slow seconds in a row, one step down
	if Settings.data.quality != "auto" or compat or OS.get_environment("DEV") != "": return
	watch -= delta; if watch > 0: return
	slow = slow + delta if delta > 1.0 / 50.0 else maxf(0.0, slow - delta * 2.0)
	if slow > 3.0 and ORDER.find(key) > 0: slow = 0.0; watch = 4.0; apply(ORDER[ORDER.find(key) - 1], moods, vp)
