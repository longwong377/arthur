class_name WorldView
extends Node3D
## Draws whatever the simulation holds. It never decides anything.

class View:
	var id: int
	var kind: int
	var root: Node3D
	var mat: ShaderMaterial
	var base: MeshInstance3D
	var lods: Array[MeshInstance3D] = []
	var shades := {}
	var blocks := {}
	var mask := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var fighter := -1
	var bones: PackedVector4Array
	var tick := 0

var sim: LampWorld
var views := {}
var thing_mats := {}
var ground_ := {} ## the ground of the country, for the ground of a place (cover.gdshaderinc)
func on_ground(u: Dictionary) -> void:
	ground_ = u.merged({"made": 1.0}); for c: float in thing_mats: if c > 0.03: for k: String in ground_: thing_mats[c].set_shader_parameter(k, ground_[k])
var shade_mat := StandardMaterial3D.new()
var hide_man := -1
var bits_mesh := MultiMesh.new()
const BITS := 1600
var budget := 5
var near := 1.0
var rise := Callable() ## how high the country stands where people walk beyond the made ground, for when they do

func _init(w: LampWorld) -> void:
	sim = w
	bits_mesh.transform_format = MultiMesh.TRANSFORM_3D
	bits_mesh.use_colors = true
	bits_mesh.mesh = BoxMesh.new()
	(bits_mesh.mesh as BoxMesh).size = Vector3.ONE
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/bits.gdshader")
	bits_mesh.mesh.surface_set_material(0, m)
	bits_mesh.instance_count = BITS
	bits_mesh.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = bits_mesh; mi.layers = 2
	mi.custom_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 30, 80)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func wipe() -> void: ## a new world is coming: forget the old one
	for v: View in views.values(): v.root.queue_free()
	views.clear()

func thing_mat(cell: float) -> ShaderMaterial:
	if not thing_mats.has(cell):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/thing.gdshader"); m.set_shader_parameter("cell", cell); m.set_shader_parameter("fleck", 1.0 if cell > 0.03 else 0.0); thing_mats[cell] = m; if cell > 0.03: for k: String in ground_: m.set_shader_parameter(k, ground_[k])
	return thing_mats[cell]

func _add(id: int) -> void:
	var o := sim.object(id)
	if not o.alive: return
	var v := View.new(); v.id = id; v.kind = o.kind; v.fighter = o.fighter; v.root = Node3D.new(); add_child(v.root); views[id] = v; if v.kind == 4: v.root.transform = sim.xform(id)
	if v.kind == 1:
		v.mat = ShaderMaterial.new(); v.mat.shader = load("res://shaders/person.gdshader"); v.mat.set_shader_parameter("mask", v.mask); v.mat.set_shader_parameter("take_frost", 0.25)
		if o.parent < 0:
			for l in 4: # full, half and quarter detail by distance, and a light one that only casts the shadow
				var mi := MeshInstance3D.new(); mi.mesh = sim.base_mesh(id, [0, 1, 2, 1][l]); mi.material_override = v.mat; mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC; mi.layers = 2; mi.custom_aabb = AABB(Vector3(-1.4, -1.4, -1.4), Vector3(2.8, 2.8, 2.8)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if l == 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				v.root.add_child(mi); v.lods.append(mi)
			v.base = v.lods[0]; _range(v)
	else:
		v.mat = thing_mat(maxf(snappedf(o.voxel, 0.001), 0.001))
		if v.kind != 4 and o.parent < 0: sim.touch_all(id)

func _range(v: View) -> void:
	for l in 3: v.lods[l].visibility_range_begin = [0.0, 2.0, 8.0][l] * near; v.lods[l].visibility_range_end = [2.0, 8.0, 0.0][l] * near

func detail(k: float) -> void: ## how far away full detail lasts
	near = k * maxf(0.7, get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale / 1080.0)
	for v: View in views.values():
		if v.base: _range(v)

func _up(p: Vector3) -> Vector3: return Vector3(0, rise.call(p), 0) if rise.is_valid() else Vector3.ZERO
func sync(delta: float) -> void:
	for id: int in sim.new_objects(): _add(id)
	var left := budget
	for id: int in views.keys():
		var v: View = views[id]
		if not sim.alive(id): v.root.queue_free(); views.erase(id); continue
		if sim.dirty_count(id) > 0 and left > 0: left -= _blocks(v, left)
		if v.kind == 1:
			var c: Vector3 = sim.object(id).centre
			# the hair's breadth each frame lets the shader tell this frame from the last, for true velocity
			v.tick = 1 - v.tick; c.y += 0.0006 * v.tick; v.root.position = c + _up(c); var now := sim.bones(id, c); c = v.root.position; v.mat.set_shader_parameter("here", c)
			v.mat.set_shader_parameter("was", v.bones if v.bones.size() == 48 else now); v.mat.set_shader_parameter("bones", now); v.bones = now
		elif v.kind != 4:
			v.root.transform = sim.xform(id); if rise.is_valid() and v.kind in [2, 3]: v.root.position += _up(v.root.position)
	_strings()
	var d := sim.bits_draw(BITS)
	bits_mesh.visible_instance_count = d.n
	if d.n > 0: bits_mesh.buffer = d.buffer

var cords: MultiMeshInstance3D
func _strings() -> void: ## the string of every bow, on the ears or in the fingers. Too fine for voxels, and it moves
	var p := sim.strings(); var n := p.size() / 5 * 4
	if not cords:
		if n == 0: return
		cords = MultiMeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 0.0021; c.bottom_radius = 0.0021; c.height = 1.0; c.radial_segments = 5; c.rings = 0; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.62, 0.56, 0.44); m.roughness = 0.9; c.material = m
		cords.multimesh = MultiMesh.new(); cords.multimesh.transform_format = MultiMesh.TRANSFORM_3D; cords.multimesh.mesh = c; cords.layers = 2; cords.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 60, 400)); add_child(cords)
	var q := cords.multimesh; if q.instance_count < n: q.instance_count = n + 16
	q.visible_instance_count = n; var k := 0
	for i in p.size() / 5:
		for j in 4:
			var a := p[i * 5 + j]; var b := p[i * 5 + j + 1]; var y := b - a; var x := y.cross(Vector3(0.31, 0.2, 0.93)).normalized(); q.set_instance_transform(k, Transform3D(x, y, x.cross(y).normalized(), (a + b) * 0.5)); k += 1

func _blocks(v: View, n: int) -> int:
	var a := sim.dirty(v.id, n)
	for e: Array in a:
		var key: int = e[0]
		if e[1] >= 0 and v.base: v.mask[e[1] >> 5] |= 1 << (e[1] & 31); v.mat.set_shader_parameter("mask", v.mask)
		var mi: MeshInstance3D = v.blocks.get(key)
		if e[2] == null:
			if mi: mi.queue_free(); v.blocks.erase(key)
			if v.shades.has(key): v.shades[key].queue_free(); v.shades.erase(key)
			continue
		if not mi:
			mi = MeshInstance3D.new(); mi.material_override = v.mat; mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC if v.kind == 4 else GeometryInstance3D.GI_MODE_DYNAMIC; mi.layers = 1 if v.kind == 4 else 2; v.root.add_child(mi); v.blocks[key] = mi
			if v.kind != 1: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var sh := MeshInstance3D.new(); sh.material_override = shade_mat; sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; sh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; v.root.add_child(sh); v.shades[key] = sh
			if v.kind == 1: mi.layers = 2; mi.custom_aabb = AABB(Vector3(-1.4, -1.4, -1.4), Vector3(2.8, 2.8, 2.8))
		mi.mesh = e[2]
		if v.shades.has(key): v.shades[key].mesh = e[3]
	return a.size()

func settle() -> void: ## build every waiting mesh now (loading screens only)
	for id: int in sim.new_objects(): _add(id)
	for v: View in views.values(): _blocks(v, 100000)
