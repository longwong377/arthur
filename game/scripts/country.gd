class_name Country
extends Node3D
## The land between the places (14.2), drawn from the one sum in native/sim/region.cpp. Squares of ground split as you come near;
## trees come in four finenesses that hand over to each other; grass grows round your feet and nowhere else.

const LEAF := 28.0 ## the smallest square
const SPLIT := 1.7 ## a square splits when you are nearer than this many of its own widths
const FAR := 3000.0
const WOODS := [[56.0, 80, 0.11, 0.0, 50.0], [56.0, 80, 0.2, 50.0, 125.0], [224.0, 1280, 0.4, 125.0, 430.0], [448.0, 1600, 0.8, 430.0, 1400.0]] ## cell, how many are tried in it, size of a voxel, from, to
const TUFT := 14.0
const TUFTS := 1500

var place: Place; var sim: LampWorld
var info := {}
var squares := {} ## [x, z, size] -> the ground there
var woods: Array[Dictionary] = [{}, {}, {}, {}]
var wood_mats: Array[ShaderMaterial] = []
var tufts := {}
var blade: ArrayMesh
var much := 1.0; var trees_ := 1.0
var eye := Vector3(1e9, 0, 0)
var bare_ := false
var corner := Vector2.ZERO
var todo: Array = []
var wait: Array = []

func start(p: Place, land_mat: ShaderMaterial, blade_: ArrayMesh) -> void:
	var t0 := Time.get_ticks_msec(); place = p; sim = p.sim; blade = blade_; info = JSON.parse_string(sim.region_info()); corner = Vector2(info.mid[0], info.mid[1]) - Vector2.ONE * float(info.span) * 0.5
	var n := 1792; var im := Image.create_from_data(n, n, false, Image.FORMAT_RGBF, sim.region_paint(n)); im.convert(Image.FORMAT_RGBH); land_mat.set_shader_parameter("ways", ImageTexture.create_from_image(im)); land_mat.set_shader_parameter("whole", Vector4(corner.x, corner.y, info.span, 0))
	for w: Array in WOODS: var m := place._mat("tree"); m.set_shader_parameter("from_", w[3]); m.set_shader_parameter("to_", w[4]); wood_mats.append(m)
	look_from(Vector3(0, 2, 0), true)
	if OS.get_environment("DEV") != "": print("   -- ms country drawn in %d ms: %d squares, %d tufts" % [Time.get_ticks_msec() - t0, squares.size(), tufts.size()])

func look_from(at: Vector3, all := false) -> void: ## called every frame. all: everything now, behind a dark screen
	for m in wood_mats: m.set_shader_parameter("eye", at)
	if at.distance_to(eye) > 5.0 or all: eye = at; _plan()
	var t := Time.get_ticks_usec(); while not todo.is_empty() and (all or Time.get_ticks_usec() - t < 2500): var j: Array = todo.pop_front(); callv(j[0], j[1])

func _plan() -> void: ## what ought to be here, from here
	todo.clear(); var want := {}; _split(corner.x, corner.y, float(info.span), want); var fresh := []
	for k: Vector3 in want: if not squares.has(k): fresh.append(k)
	fresh.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	for k: Vector3 in fresh: todo.append(["_square", [k]])
	var old := []; for k: Vector3 in squares: if not want.has(k): old.append(k)
	if not old.is_empty(): todo.append(["_drop", [old]])
	var o := Vector2(info.at[0], info.at[2]); var here := Vector2(eye.x, eye.z) + o
	for l in WOODS.size():
		var w: Array = WOODS[l]; var c: float = w[0]; var r := float(w[4]) + 8.0; var keep := {}
		for j in range(floori((here.y - r) / c), floori((here.y + r) / c) + 1): for i in range(floori((here.x - r) / c), floori((here.x + r) / c) + 1):
			var q := Vector2i(i, j); var near := Vector2(clampf(here.x, i * c, i * c + c), clampf(here.y, j * c, j * c + c)).distance_to(here); if near > r or Vector2(maxf(absf(i * c - here.x), absf(i * c + c - here.x)), maxf(absf(j * c - here.y), absf(j * c + c - here.y))).length() < float(w[3]): continue
			keep[q] = 1; if not woods[l].has(q): todo.append(["_wood", [l, q]])
		for q: Vector2i in woods[l].keys(): if not keep.has(q): for x: Array in woods[l][q]: x[0].queue_free()
		for q: Vector2i in woods[l].keys(): if not keep.has(q): woods[l].erase(q)
	var reach := 42.0; var kept := {}
	for j in range(floori((here.y - reach) / TUFT), floori((here.y + reach) / TUFT) + 1): for i in range(floori((here.x - reach) / TUFT), floori((here.x + reach) / TUFT) + 1):
		var q := Vector2i(i, j); var d := (Vector2(i + 0.5, j + 0.5) * TUFT).distance_to(here); if d > reach + 6: continue
		kept[q] = 1; if tufts.has(q): _thin(tufts[q], d)
		elif d < 12.0: todo.push_front(["_tuft", [q, d]])
		else: todo.append(["_tuft", [q, d]])
	for q: Vector2i in tufts.keys(): if not kept.has(q): tufts[q].queue_free(); tufts.erase(q)

func _split(x: float, z: float, s: float, out: Dictionary) -> void:
	var d := Vector2(eye.x, eye.z).distance_to(Vector2(clampf(eye.x, x, x + s), clampf(eye.z, z, z + s)))
	if s <= LEAF or d > s * SPLIT * 0.5 and s < 1000.0 or d > s * SPLIT: out[Vector3(x, z, s)] = 1; return
	var h := s * 0.5; for q: Vector2 in [Vector2(0, 0), Vector2(h, 0), Vector2(0, h), Vector2(h, h)]: _split(x + q.x, z + q.y, h, out)

func _square(k: Vector3) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = sim.region_mesh(k.x, k.y, k.z); mi.material_override = place.mats.land; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); squares[k] = mi
func _drop(l: Array) -> void: for k: Vector3 in l: if squares.has(k): squares[k].queue_free(); squares.erase(k)

func _wood(l: int, q: Vector2i) -> void:
	var w: Array = WOODS[l]; var a := PackedFloat32Array(); var n := int(float(w[0]) / 56.0) # the same cells whatever the fineness, or a tree would jump as you come near
	for j in n: for i in n: a.append_array(sim.region_woods(q.x * n + i, q.y * n + j, 56.0, 80 if l < 3 else 25))
	var by := {}; var list: Array = []
	for i in range(0, a.size(), 6):
		var kind := place._pick(place.land.woods, a[i + 5]); var id := [kind, int(a[i + 5] * 977.0) % 2 if l < 2 else 0]; if not by.has(id): by[id] = []
		by[id].append(Transform3D(Basis(Vector3.UP, a[i + 3] if kind != "thorn" else a[i + 3] * 0.12 - 0.4).scaled(Vector3.ONE * a[i + 4] * float(place.land.tall) * (1.0 if l < 3 else 1.25)), Vector3(a[i], a[i + 1], a[i + 2])))
	for id: Array in by:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = place._wood(id[0], id[1], w[2], bare_ and id[0] != "pine"); mm.instance_count = by[id].size(); for i in by[id].size(): mm.set_instance_transform(i, by[id][i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = wood_mats[l]; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l == 0 and not place.low else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mm.visible_instance_count = int(mm.instance_count * trees_); add_child(mi); list.append([mi, id[0], id[1]])
	woods[l][q] = list
func leaves(bare: bool) -> void: ## in the cold months only the pines are green
	if bare == bare_: return
	bare_ = bare; for l in woods.size(): for q: Vector2i in woods[l]: for x: Array in woods[l][q]: if x[1] != "pine": x[0].multimesh.mesh = place._wood(x[1], x[2], WOODS[l][2], bare)
func tint(c: Vector3) -> void: for m in wood_mats: m.set_shader_parameter("tint", c)

func _tuft(q: Vector2i, d: float) -> void:
	var a := sim.region_tufts(q.x, q.y, TUFT, 700 if place.low else TUFTS, 2.2); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = blade; mm.instance_count = a.size() / 12; if a.size(): mm.buffer = a
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.layers = 2; mi.material_override = place.mats.grass; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi); tufts[q] = mi; _thin(mi, d)
func _thin(mi: MultiMeshInstance3D, d: float) -> void: mi.multimesh.visible_instance_count = int(mi.multimesh.instance_count * minf(1.0, much) * clampf(1.15 - d / 46.0, 0.08, 1.0) ** 1.6)

func quality(q: Dictionary) -> void: ## the same words as the made ground uses
	much = float(q.grass) / 1.4; trees_ = q.trees; for l in woods.size(): for k: Vector2i in woods[l]: for x: Array in woods[l][k]: x[0].multimesh.visible_instance_count = int(x[0].multimesh.instance_count * trees_)
	if not info.is_empty(): _plan()

func river() -> MeshInstance3D: ## the water, from one end of the country to the other
	var r: Dictionary = info.river; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var old := []; var x: float = corner.x; var end: float = corner.x + info.span; var y: float = r.level; var zed := func(a: float) -> float: var g := 0.0; var l: Array = r.mid; var i := clampf((a - l[0][0]) / 16.0, 0, l.size() - 1.001); g = lerpf(l[int(i)][1], l[int(i) + 1][1], fmod(i, 1.0)); return g
	while x <= end:
		var c: float = zed.call(x)
		var w: float = sim.region_river(x, c).y; var slope: float = (zed.call(x + 3.0) - zed.call(x - 3.0)) / 6.0; var sl := sqrt(1.0 + slope * slope); var row := [Vector3(x, y, c - w * sl), Vector3(x, y, c), Vector3(x, y, c + w * sl)]
		if not old.is_empty(): for i in 2: for q: Array in [[old, i], [row, i], [row, i + 1], [old, i], [row, i + 1], [old, i + 1]]: st.set_normal(Vector3.UP); st.set_uv(Vector2(0, (int(q[1]) - 1) * float(r.half))); st.add_vertex(q[0][q[1]])
		old = row; x += 1.0 if absf(x) < 60.0 else 4.0
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); return mi
