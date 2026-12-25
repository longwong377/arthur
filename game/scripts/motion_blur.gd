class_name MotionBlur
extends CompositorEffect
## Velocity motion blur in four small compute passes. Runs on the render thread, on every desktop quality but Low.

const TILE := 20
var strength := 1.0      # 1 is a 180 degree shutter at 60 frames a second
var shaders := {}
var pipes := {}
var rd: RenderingDevice
var near_s: RID
var last := Projection()
var frame := 0

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT; needs_motion_vectors = true; access_resolved_color = true; access_resolved_depth = true
	RenderingServer.call_on_render_thread(_make)

func _make() -> void:
	rd = RenderingServer.get_rendering_device(); if not rd: return
	var f: RDShaderFile = load("res://shaders/motion_blur.glsl")
	for v: String in ["tile", "near", "blur", "back"]: shaders[v] = rd.shader_create_from_spirv(f.get_spirv(v)); pipes[v] = rd.compute_pipeline_create(shaders[v])
	var s := RDSamplerState.new(); near_s = rd.sampler_create(s)

func _notification(w: int) -> void:
	if w == NOTIFICATION_PREDELETE and rd:
		for k: String in shaders: rd.free_rid(shaders[k])
		if near_s.is_valid(): rd.free_rid(near_s)

func _u(kind: int, b: int, tex: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = kind; u.binding = b
	if kind == RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE: u.add_id(near_s)
	u.add_id(tex); return u

func _run(l: int, v: String, us: Array[RDUniform], pc: PackedByteArray, w: int, h: int) -> void:
	rd.compute_list_bind_compute_pipeline(l, pipes[v]); rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(shaders[v], 0, us), 0); rd.compute_list_set_push_constant(l, pc, pc.size()); rd.compute_list_dispatch(l, (w + 7) / 8, (h + 7) / 8, 1); rd.compute_list_add_barrier(l)

func _render_callback(_t: int, data: RenderData) -> void:
	if not rd or pipes.is_empty() or strength <= 0.0: return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD; var sd := data.get_render_scene_data() as RenderSceneDataRD; if not b or not sd: return
	var s := b.get_internal_size(); if s.x < 1: return
	var fps := maxf(Engine.get_frames_per_second(), 1.0); frame = (frame + 1) % 64
	var pr := sd.get_cam_projection(); var vp := pr * Projection(sd.get_cam_transform().affine_inverse()); var re := last * vp.inverse(); last = vp
	# the shutter stays open the same time at any frame rate, so 144 Hz and 40 Hz look alike
	var shut := clampf(0.5 * strength * fps / 60.0, 0.0, 1.2); var f := PackedFloat32Array()
	for c in 4: for r in 4: f.append(re[c][r])
	f.append_array([s.x, s.y, shut, s.y * 0.035, pr.get_z_near(), pr.get_z_far(), float(frame), 0.0]); var pc := f.to_byte_array()
	var tw := (s.x + TILE - 1) / TILE; var th := (s.y + TILE - 1) / TILE; var use := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	var one := RenderingDevice.TEXTURE_SAMPLES_1
	if not b.has_texture("lamp", "tile") or b.get_texture_format("lamp", "tile").width != tw or b.get_texture_format("lamp", "tile").height != th:
		b.clear_context("lamp")
		for n: String in ["tile", "near"]: b.create_texture("lamp", n, RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, use, one, Vector2i(tw, th), 1, 1, true, false)
		b.create_texture("lamp", "out", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, use, one, s, 1, 1, true, false)
	var tile := b.get_texture("lamp", "tile"); var near_ := b.get_texture("lamp", "near"); var out := b.get_texture("lamp", "out")
	var S := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; var I := RenderingDevice.UNIFORM_TYPE_IMAGE
	for v in b.get_view_count():
		var col := b.get_color_layer(v); var dep := b.get_depth_layer(v); var vel := b.get_velocity_layer(v); if not vel.is_valid(): return
		var l := rd.compute_list_begin()
		_run(l, "tile", [_u(S, 0, vel), _u(S, 1, dep), _u(I, 2, tile)], pc, tw, th); _run(l, "near", [_u(I, 0, tile), _u(I, 1, near_)], pc, tw, th)
		_run(l, "blur", [_u(S, 0, vel), _u(S, 1, dep), _u(S, 2, col), _u(S, 3, near_), _u(I, 4, out)], pc, s.x, s.y); _run(l, "back", [_u(S, 0, out), _u(I, 1, col)], pc, s.x, s.y); rd.compute_list_end()
