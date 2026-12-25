class_name WorldView
extends Node3D
## Draws whatever the simulation holds. It never decides anything.

class View:
	var id: int
	var kind: int
	var root: Node3D
	var mat: ShaderMaterial
	var base: MeshInstance3D
	var blocks := {}
	var mask := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var fighter := -1

var sim: LampWorld
var views := {}
var thing_mats := {}
var hide_man := -1
var bits_mesh := MultiMesh.new()
const BITS := 1600
var budget := 5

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
	var mi := MultiMeshInstance3D.new(); mi.multimesh = bits_mesh
	mi.custom_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 30, 80)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func thing_mat(cell: float) -> ShaderMaterial:
	if not thing_mats.has(cell):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/thing.gdshader"); m.set_shader_parameter("cell", cell); thing_mats[cell] = m
	return thing_mats[cell]

func _add(id: int) -> void:
	var o := sim.object(id)
	if not o.alive: return
	var v := View.new(); v.id = id; v.kind = o.kind; v.fighter = o.fighter; v.root = Node3D.new(); add_child(v.root); views[id] = v
	if v.kind == 1:
		v.mat = ShaderMaterial.new(); v.mat.shader = load("res://shaders/person.gdshader"); v.mat.set_shader_parameter("mask", v.mask); v.mat.set_shader_parameter("take_frost", 0.25)
		if o.parent < 0:
			v.base = MeshInstance3D.new(); v.base.mesh = sim.base_mesh(id); v.base.material_override = v.mat; v.base.custom_aabb = AABB(Vector3(-1.4, -1.4, -1.4), Vector3(2.8, 2.8, 2.8)); v.root.add_child(v.base)
	else:
		v.mat = thing_mat(0.04 if v.kind == 4 else 0.01)
		if v.kind != 4 and o.parent < 0: sim.touch_all(id)

func sync(delta: float) -> void:
	for id: int in sim.new_objects(): _add(id)
	var left := budget
	for id: int in views.keys():
		var v: View = views[id]
		if not sim.alive(id): v.root.queue_free(); views.erase(id); continue
		if sim.dirty_count(id) > 0 and left > 0: left -= _blocks(v, left)
		if v.kind == 1:
			var c: Vector3 = sim.object(id).centre
			v.root.position = c
			v.mat.set_shader_parameter("bones", sim.bones(id, c))
		elif v.kind != 4: v.root.transform = sim.xform(id)
	var d := sim.bits_draw(BITS)
	bits_mesh.visible_instance_count = d.n
	if d.n > 0: bits_mesh.buffer = d.buffer

func _blocks(v: View, n: int) -> int:
	var a := sim.dirty(v.id, n)
	for e: Array in a:
		var key: int = e[0]
		if e[1] >= 0 and v.base: v.mask[e[1] >> 5] |= 1 << (e[1] & 31); v.mat.set_shader_parameter("mask", v.mask)
		var mi: MeshInstance3D = v.blocks.get(key)
		if e[2] == null:
			if mi: mi.queue_free(); v.blocks.erase(key)
			continue
		if not mi:
			mi = MeshInstance3D.new(); mi.material_override = v.mat; v.root.add_child(mi); v.blocks[key] = mi
			if v.kind == 1: mi.custom_aabb = AABB(Vector3(-1.4, -1.4, -1.4), Vector3(2.8, 2.8, 2.8))
		mi.mesh = e[2]
	return a.size()

func settle() -> void: ## build every waiting mesh now (loading screens only)
	for id: int in sim.new_objects(): _add(id)
	for v: View in views.values(): _blocks(v, 100000)
