class_name Builder
extends Node3D
## Building by hand (sections 7.1 and 19): draw it in chalk where it should stand, and real timber,
## real joints and real people follow. Nothing here decides whether it holds; the loads do.

const BONE := Color(.93, .90, .80); const OCHRE := Color(.95, .62, .22); const RED := Color(.92, .22, .14); const WOAD := Color(.45, .66, .88)
const FIRST := {"post": "earth", "stake": "earth", "beam": "peg", "plank": "nails", "pole": "rope"}
const HOLDS := {"earth": "dug in", "peg": "pegged", "nails": "nailed", "rope": "lashed", "notch": "notched", "rest": "laid"}
const BURY := {"post": .5, "stake": .45}
var sim: LampWorld
var hero: Hero
var on := false
var parts: Array = []
var joints: Array = []
var kind := 0
var joint := "" ## empty: the usual one for this part
var roll := 0.0
var turned := false ## the player has turned it; otherwise it lies the way it is usually laid
var snap := true
var first := {}
var ghost := {} ## a, b, roll, joints, hands, have
var aimed := {}
var pain := 0.0
var side := 0
var mesh := MultiMeshInstance3D.new()
var strokes: Array = []

func _init(w: LampWorld, h: Hero) -> void:
	sim = w; hero = h; var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.mesh = BoxMesh.new(); mesh.multimesh = m
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/chalk.gdshader"); mesh.material_override = s; mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mesh.extra_cull_margin = 500; mesh.layers = 2; add_child(mesh)

func ready_for(s: int) -> void: ## a night begins
	var d := sim.works_parts(); side = s; parts = d.get("parts", []); joints = d.get("joints", []); kind = 0; first = {}; ghost = {}; on = false; hero.building = false

func toggle() -> void:
	if parts.is_empty(): return
	on = not on; hero.building = on; hero.holding = false; first = {}; pain = hero.info.get("pain", 0.0)

func off() -> void:
	if on: toggle()

func _input(e: InputEvent) -> void:
	if not hero.active or hero.id < 0 or get_tree().paused: return
	var c := ""
	if e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k in hero.keys.build: c = "build"
		elif on: for w: String in ["build_turn", "build_joint", "build_snap", "build_down", "use"]: if k in hero.keys[w]: c = w
	elif e is InputEventMouseButton and on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		c = {MOUSE_BUTTON_LEFT: "place", MOUSE_BUTTON_RIGHT: "back", MOUSE_BUTTON_WHEEL_UP: "prev", MOUSE_BUTTON_WHEEL_DOWN: "next", MOUSE_BUTTON_MIDDLE: "build_snap"}.get(e.button_index, "")
		if not e.pressed and c != "": get_viewport().set_input_as_handled(); return
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_BACK: c = "build"
		elif on: c = {JOY_BUTTON_A: "place", JOY_BUTTON_B: "back", JOY_BUTTON_X: "build_turn", JOY_BUTTON_Y: "use", JOY_BUTTON_LEFT_SHOULDER: "build_joint", JOY_BUTTON_RIGHT_SHOULDER: "build_down", JOY_BUTTON_DPAD_LEFT: "prev", JOY_BUTTON_DPAD_RIGHT: "next", JOY_BUTTON_DPAD_DOWN: "build_snap"}.get(e.button_index, "")
	if c != "": get_viewport().set_input_as_handled(); act(c)

func act(c: String) -> void:
	match c:
		"build": toggle()
		"next", "prev": kind = posmod(kind + (1 if c == "next" else -1), parts.size()); turned = false; roll = 0.0; joint = ""
		"build_turn": turned = true; roll = wrapf((ghost.get("roll", roll) as float) + deg_to_rad(90.0 if snap else 15.0), 0, TAU)
		"build_joint": var l := ["", "peg", "nails", "rope", "notch"]; joint = l[(l.find(joint) + 1) % l.size()]
		"build_snap": snap = not snap
		"build_down": if aimed.get("obj", -1) >= 0: sim.works_unpick(aimed.obj, side)
		"use":
			if sim.works_task_of(hero.id) >= 0: sim.works_leave(hero.id)
			else: var t := near_plan(6.0); if not t.is_empty(): sim.works_join(t.id, hero.id)
		"back":
			if not first.is_empty(): first = {}
			else: var t := near_plan(9.0); if not t.is_empty(): sim.works_drop(t.id)
		"place":
			if first.is_empty() and not aimed.is_empty(): first = aimed.duplicate(); first.at = seat(first, {})
			elif not ghost.is_empty(): sim.works_plan(kind, ghost.a, ghost.b, ghost.roll, joints.find(tie()), side); first = {}

func part() -> Dictionary: return parts[kind]
func tie() -> String:
	if joint != "": return joint
	var t: String = FIRST.get(part().name, "peg"); return "peg" if t == "earth" and first.get("wood", false) else t

func near_plan(reach: float) -> Dictionary: ## the plan you are looking at
	var best := {}; var bd := .5; var o := hero.cam.global_position; var f := -hero.cam.global_basis.z
	for t: Dictionary in sim.works_tasks():
		var m: Vector3 = (t.a + t.b) * .5; if m.distance_to(hero.info.pos) > reach: continue
		var q := Geometry3D.get_closest_points_between_segments(o, o + f * 14.0, t.a, t.b); var d := q[0].distance_to(q[1]); if d < bd: bd = d; best = t
	return best

func look_() -> Dictionary: ## what the eyes rest on, and where a timber would meet it
	var o := hero.cam.global_position; var f := -hero.cam.global_basis.z; var r: Dictionary = sim.works_aim(o + f * .7, o + f * 12.0)
	var far := o.distance_to(r.at) if r.hit else 12.0; r.wood = r.hit and r.obj >= 0
	for t: Dictionary in sim.works_tasks(): # chalk can be built on too: a beam may be drawn across posts nobody has raised yet
		if t.undo or t.phase > 2 or t.side != side: continue
		var q: Dictionary = parts[t.kind]; var c := Geometry3D.get_closest_points_between_segments(o + f * .7, o + f * 12.0, t.a, t.b); var d := o.distance_to(c[0]); if c[0].distance_to(c[1]) > maxf(q.w, q.h) * .5 + (.12 if snap else .02) or d > far - .02: continue
		far = d; r = {"hit": true, "wood": true, "obj": -1, "plan": t.id, "at": c[0], "n": ((c[0] - c[1]) / maxf(q.w, .06) - f).normalized(), "a": t.a, "b": t.b, "w": q.w, "h": q.h, "s": Vector3(t.a).distance_to(c[1]), "use": 0.0}
	if not r.hit or Vector3(r.at).distance_to(hero.info.pos) > 6.5: return {}
	if r.wood:
		var l: float = r.a.distance_to(r.b); var s: float = r.s
		if snap: for c: float in [0.0, l / 3, l / 2, l * 2 / 3, l]: if absf(s - c) < .15: s = c; break
		r.axis = (r.b - r.a) / l; r.on = r.a + r.axis * s; r.len = l; r.s = s; r.upright = absf(r.axis.y) > .75
		var n: Vector3 = r.n; n -= r.axis * n.dot(r.axis); if n.length() < .2: n = Vector3.UP if not r.upright else -Vector3(f.x, 0, f.z)
		if snap: n = Vector3(0, signf(n.y), 0) if absf(n.y) > .7 else Vector3(signf(n.x), 0, 0) if absf(n.x) > absf(n.z) else Vector3(0, 0, signf(n.z))
		r.out = n.normalized()
	return r

func half(up: bool) -> float: ## half the thickness towards what it lies on
	var q := part(); var e := absf(sin(lie(up))) > .7; return (q.w if (up == e) else q.h) * .5
func lie(up: bool) -> float: return roll if turned else (PI / 2 if part().name == "plank" and not up else 0.0)

func seat(r: Dictionary, from: Dictionary) -> Vector3: ## where the middle line of the new timber goes
	var q := part(); var post: bool = BURY.has(q.name)
	if not r.get("wood", false):
		if post and r.n.y > .6: return r.at - Vector3(0, BURY[q.name], 0)
		r.top = r.n.y > .6; return r.at + r.n * half(r.top)
	if post: r.top = true; return r.on + r.out * ((r.h if r.out.y > .5 else r.w) * .5 if not r.upright else 0.0)
	var head: bool = r.upright and r.s > r.len - .2 and r.axis.y > 0 or r.upright and r.s < .2 and r.axis.y < 0
	if head and q.name == "beam": r.top = true; return (r.b if r.axis.y > 0 else r.a) + Vector3(0, half(true), 0)
	var out: Vector3 = from.out if from.has("out") and from.get("top", false) == false and r.upright and absf(from.out.y) < .5 else r.out
	r.out = out; r.top = out.y > .5; return r.on + out * ((r.h if absf(out.y) > .5 else r.w) * .5 + half(r.top))

func shape() -> void: ## the timber that would stand if you clicked now
	ghost = {}; aimed = look_(); var q := part()
	if first.is_empty(): return
	var a: Vector3 = first.at; var o := hero.cam.global_position; var f := -hero.cam.global_basis.z; var post: bool = BURY.has(q.name); var b := Vector3.INF; var hard := false
	if not post and not aimed.is_empty() and Vector3(aimed.at).distance_to(first.at) > q.min * .6 and (aimed.wood or (not first.wood and aimed.n.y > .6)): b = seat(aimed, first); hard = aimed.wood
	if b == Vector3.INF:
		var n := Vector3(f.x, 0, f.z).normalized(); var k := f.dot(n); if k > .05: b = o + f * ((a - o).dot(n) / k)
		else: b = a + Vector3.UP
	var d := b - a; var l := d.length()
	if post and (l < q.min or d.y < q.min * .7): d = Vector3(0, 1, 0); l = 2.0 + BURY[q.name] * (0.0 if first.wood else 1.0) if q.name == "post" else 1.4
	elif l < .05: d = Vector3.RIGHT; l = q.min
	d = d.normalized()
	if snap and not hard:
		if d.y > cos(deg_to_rad(14)): d = Vector3.UP
		elif absf(d.y) < sin(deg_to_rad(9)):
			var h := snappedf(atan2(d.x, d.z), PI / 12); d = Vector3(sin(h), 0, cos(h))
		l = snappedf(l, .05)
	if hard: # reach past the middle of what carries it, so both ends sit
		l += aimed.w * .5
	if first.wood and not post: a -= d * (first.w * .5); l += first.w * .5
	l = clampf(l, q.min, q.max); b = a + d * l
	var r := lie(first.get("top", true)); var t := sim.works_try(kind, a, b, r, joints.find(tie()))
	for p: Dictionary in sim.works_tasks(): # and what will meet it once the chalk is wood
		if p.undo or p.phase > 2 or p.side != side: continue
		var g: Dictionary = parts[p.kind]; var c := Geometry3D.get_closest_points_between_segments(a, b, p.a, p.b); if c[0].distance_to(c[1]) < (maxf(g.w, g.h) + maxf(q.w, q.h)) * .5 + .04: t.joints.push_back((c[0] + c[1]) * .5)
	ghost = {"a": a, "b": b, "roll": r, "joints": t.joints, "hands": t.hands, "have": t.have, "rot": t.rot, "len": l}

func words() -> String:
	if not on: return ""
	var q := part(); var nm := String(q.name).capitalize()
	if sim.works_task_of(hero.id) >= 0:
		for t: Dictionary in sim.works_tasks(): if t.id == sim.works_task_of(hero.id): return ("Carry it to the chalk." if t.phase < 3 else "Work.  %d%%" % int(t.done * 100)) + ("  " + String(t.why).capitalize() if t.why != "" else "") + "     F  let go"
	if ghost.is_empty():
		var p := near_plan(6.0)
		if not p.is_empty(): return "%s, %.2f m, %d of %d hands%s     left  build on it     F  lend a hand     right  strike it out" % [String(parts[p.kind].name).capitalize(), p.a.distance_to(p.b), p.men, p.hands, ". " + String(p.why).capitalize() if p.why != "" else ""]
		if aimed.get("obj", -1) >= 0: return "%s, working at %d%%     Q  take it down     left  start from here" % ["Timber", int(aimed.use * 100)]
		return "%s, %s     left  first end     wheel  another part" % [nm, HOLDS.get(tie(), tie())]
	var s := "%s, %.2f m, %s" % [nm, ghost.len, HOLDS.get(tie(), tie())]
	s += ", %s" % (["no joint: nothing would hold it", "one joint", "two joints"][mini(ghost.joints.size(), 2)] if ghost.joints.size() < 3 else "%d joints" % ghost.joints.size())
	s += ", %s" % ["one pair of hands", "one pair of hands", "two people", "three people", "four people"][clampi(ghost.hands, 0, 4)]
	return s + (", none long enough lying about" if ghost.have == 0 else "")

func clear() -> void: ## no night, no chalk
	on = false; hero.building = false; parts = []; mesh.multimesh.visible_instance_count = 0

func tick() -> void:
	strokes.clear()
	if not parts.is_empty() and hero.id >= 0:
		if on and (not hero.active or hero.info.get("pain", 0.0) > pain + .04 or hero.info.get("down", false)): off() # struck: the chalk drops, the hands come up
		pain = hero.info.get("pain", 0.0)
		if on:
			shape()
			if not ghost.is_empty():
				var c := BONE if ghost.joints.size() > 0 and ghost.have > 0 else OCHRE if ghost.have > 0 else Color(.6, .62, .66)
				box(ghost.a, ghost.b, ghost.rot, part(), c, .95, .014); for j: Vector3 in ghost.joints: cross(j, WOAD, .07)
			elif not aimed.is_empty(): cross(aimed.get("on", aimed.at), BONE, .10 if aimed.wood else .06)
			for t: Dictionary in sim.works_timbers(): if t.use > .4: strain(t)
		for t: Dictionary in sim.works_tasks():
			if t.side == side:
				if t.phase < 3 or t.undo: box(t.a, t.b, t.rot, parts[t.kind], RED if t.undo else BONE, .75 if on else .38, .010)
	var m := mesh.multimesh; if m.instance_count < strokes.size(): m.instance_count = strokes.size() + 96
	m.visible_instance_count = strokes.size()
	for i in strokes.size(): m.set_instance_transform(i, strokes[i][0]); m.set_instance_color(i, strokes[i][1])

func line(a: Vector3, b: Vector3, c: Color, w: float) -> void:
	var d := b - a; var l := d.length(); if l < .001: return
	var y := d / l; var x := y.cross(Vector3.UP if absf(y.y) < .9 else Vector3.RIGHT).normalized(); strokes.append([Transform3D(Basis(x * w, y * (l + w), x.cross(y) * w), (a + b) * .5), c])

func cross(p: Vector3, c: Color, r: float) -> void:
	var x := hero.cam.global_basis.x; var y := hero.cam.global_basis.y; line(p - (x + y) * r, p + (x + y) * r, c, .012); line(p - (x - y) * r, p + (x - y) * r, c, .012)

func box(a: Vector3, b: Vector3, rot: Quaternion, q: Dictionary, col: Color, alpha: float, w: float) -> void:
	var c := Color(col, alpha); var x: Vector3 = rot * Vector3(q.w * .5, 0, 0); var z: Vector3 = rot * Vector3(0, 0, q.h * .5); var k := [x + z, x - z, -x - z, -x + z]
	for i in 4: line(a + k[i], b + k[i], c, w); line(a + k[i], a + k[(i + 1) % 4], c, w); line(b + k[i], b + k[(i + 1) % 4], c, w)

func strain(t: Dictionary) -> void: ## strokes across the grain where it works hard: more of them, and redder, the nearer it is to breaking
	var c := OCHRE.lerp(RED, clampf((t.use - .5) / .4, 0, 1)); var n := clampi(int(t.use * 7), 2, 7); var mid: Vector3 = (t.a + t.b) * .5; var y: Vector3 = (t.b - t.a).normalized(); var to := (hero.cam.global_position - mid).normalized(); var s := y.cross(to).normalized() * .13
	for i in n: var p := mid + y * ((i - (n - 1) * .5) * .11) + to * .16; line(p - s - y * .04, p + s + y * .04, Color(c, .95), .016)
