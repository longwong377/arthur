class_name Hero
extends Node3D
## The player's hands and eyes. Turns input into the same intent a bot gives; never touches the outcome.

signal asked(what: String) ## use, or an order: things only the night can answer

var sim: LampWorld
var id := -1
var foe := -1
var cam := Camera3D.new()
var ink := ShaderMaterial.new()
var yaw := 0.0
var pitch := -0.10
var wild := 0
var deaf := 0 # mouse movement before this moment is ignored: browsers send one wild jump when they capture the mouse
var active := false
var keys := {}
var conf := {}
var flick := Vector2.ZERO      # recent mouse travel, the direction of a cut
var held := 0.0
var holding := false
var steer := Vector2.ZERO
var stroke := Vector2.ZERO
var guard_at := Vector2(-0.35, 0.0)
var queue := {}
var side := 1.0
var look := Vector3.ZERO
var shake := 0.0
var orbit := 0.0
var info := {}
var pad_blade := false
var touch_move := Vector2.ZERO
var last := {}
var climbing := false
var aiming := false ## the arm is back and the point follows your eyes (8.1): let go and it drives
var aim_t := 0.0
var cast_t := -1.0
var drawing := false ## a bow, a sling or a throwing arm: held, and let go to send it (8.1)
var by_key := false ## the throwing key holds it, not the button of the blade
var eye := 0.0 ## how far the camera has come up behind the drawing hand
var tug := Vector2.ZERO ## the mouse while your hand has hold of somebody
var climb_t := 0.0
var calm := false ## by day: nobody is an enemy, the arms hang, and nothing cuts
var building := false ## chalk in hand: no blows, no guard

func _init(w: LampWorld) -> void:
	sim = w; conf = Assets.json("data/controls.json")
	for k: String in conf.keys:
		keys[k] = []
		for n: String in conf.keys[k]: keys[k].append(OS.find_keycode_from_string(n))
	cam.near = 0.05; cam.far = 3600; cam.fov = 62; add_child(cam)
	var q := MeshInstance3D.new(); q.layers = 2; q.mesh = QuadMesh.new(); q.extra_cull_margin = 16384; ink.shader = load("res://shaders/ink.gdshader"); ink.render_priority = -100; q.material_override = ink; q.position.z = -1; cam.add_child(q)

func down(k: String) -> bool:
	for c: int in keys[k]:
		if Input.is_physical_key_pressed(c): return true
	return false

func hush() -> void: deaf = Time.get_ticks_msec() + 250; wild = 2

func take(man: int, against: int) -> void:
	hush(); id = man; sim.watch(man); foe = against; info = sim.man(id); yaw = info.yaw; pitch = -0.10; queue = {}; holding = false; climbing = false; aiming = false; drawing = false; eye = 0.0; cast_t = -1.0; look = info.chest; orbit = 0; guard_at = Vector2(-0.35, 0)

func _unhandled_input(e: InputEvent) -> void:
	if not active or id < 0: return
	var s: String = Settings.data.scheme
	if e is InputEventMouseMotion:
		if Time.get_ticks_msec() < deaf or wild > 0: wild -= 1; return
		var m: Vector2 = e.relative.limit_length(200) * conf.mouse * Settings.data.sensitivity
		var d := Vector2(m.x, -m.y)
		flick = flick * 0.7 + d
		var guarding := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		var free := 1.0
		if holding and s != "simple": free = 0.22 if s == "steered" else 0.0; steer += d * 5.2; steer = steer.limit_length(1.9); stroke += d
		elif down("grab") and int(info.get("holding", 0)) > 0: tug = (tug + Vector2(d.x, d.y) * 9.0).limit_length(1.0); free = 0.35
		elif guarding: guard_at = (guard_at + d * 3.2).clamp(Vector2(-1.1, -1.0), Vector2(1.0, 0.95)); free = 0.35
		yaw -= m.x * free; pitch = clampf(pitch - m.y * free * (-1.0 if Settings.data.invert else 1.0), -1.0, 0.6)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if shoots(): _draw(e.pressed, false)
			elif e.pressed: holding = true; held = 0.0; stroke = Vector2.ZERO; steer = Vector2(info.p) if info.has("p") else Vector2.ZERO
			else: _release(s)
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			if shoots(): _draw(e.pressed, false)
			else: _point(e.pressed)
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			guard_at = Vector2(-0.30, 0.05); if int(info.get("phase", 0)) == 1: queue = {"pull": true}; aiming = false; holding = false; if drawing: drawing = false; queue = {"pull": true} ## a blow taken back before it leaves: a feint
	elif e is InputEventJoypadButton and not e.pressed and e.button_index == JOY_BUTTON_RIGHT_SHOULDER: _point(false)
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A: if Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER): _regrip()
			else: _up()
			JOY_BUTTON_Y: asked.emit("use")
			JOY_BUTTON_RIGHT_SHOULDER: _point(true)
			JOY_BUTTON_BACK: queue = {"cast": 1} if info.get("shielded", false) else {"howl": true, "rattle": true}
			JOY_BUTTON_MISC1: queue = {"change": 1}
			JOY_BUTTON_DPAD_UP: asked.emit("2")
			JOY_BUTTON_DPAD_DOWN: asked.emit("3")
			JOY_BUTTON_DPAD_LEFT: asked.emit("0")
			JOY_BUTTON_DPAD_RIGHT: asked.emit("1")
	elif e is InputEventKey and not e.pressed and e.physical_keycode in keys.throw and by_key: _draw(false, true)
	elif e is InputEventKey and not e.pressed and e.physical_keycode in keys.thrust: _point(false)
	elif e is InputEventKey and not e.pressed and e.physical_keycode in keys.cast:
		if cast_t >= 0: queue = {"cast": 1}
		cast_t = -1.0
	elif e is InputEventKey and e.pressed and not e.echo:
		var c: int = e.physical_keycode
		if building: pass
		elif c in keys.throw: _draw(true, true)
		elif c in keys.change: queue = {"change": 1}
		if c in keys.thrust: _point(true)
		elif c in keys.kick: queue = foot()
		elif c in keys.cast: cast_t = 0.0
		elif c in keys.howl: queue = {"howl": true, "rattle": true}
		elif c in keys.bash: queue = {"bash": true}
		elif c in keys.climb: _up()
		elif c in keys.grip: _regrip()
		elif c in keys.use: asked.emit("use")
		elif c in keys.order_follow: asked.emit("1")
		elif c in keys.order_attack: asked.emit("2")
		elif c in keys.order_hold: asked.emit("0")
		elif c in keys.order_back: asked.emit("3")
		elif c in keys.view: Settings.data.first_person = not Settings.data.first_person

func _point(on: bool) -> void: ## thrust: a tap is quick; held, you aim the point and let go to drive it in
	if on: aiming = true; aim_t = 0.0
	elif aiming: aiming = false; if aim_t < 0.14: thrust()

func _up() -> void: ## one key for leaving the ground: at a run it is the leap (8.2), otherwise it is a climb
	if not climbing and last.get("sprint", false) and Vector3(info.get("vel", Vector3.ZERO)).length() > 2.6: queue = {"leap": true}; return
	climbing = not climbing; climb_t = 0.0

var manner := 0 ## 0 as it is meant to be held, 1 both hands on it, 2 a sword turned round
func _regrip() -> void:
	if info.get("shielded", false): manner = 0; return # the other hand is busy
	manner = (manner + 1) % 3

func shoots() -> bool: return bool(info.get("bow", false)) or bool(info.get("sling", false)) ## what is in the hands is for sending, not for striking

func _draw(on: bool, key: bool) -> void:
	if on: drawing = true; by_key = key; holding = false; aiming = false
	else: drawing = false; by_key = false

func mark() -> Vector3: ## the very place you are looking at: a wall, somebody, or far off into the dark
	var a := cam.global_position; var d := -cam.global_basis.z; var b := a + d * 70.0; var k := minf(sim.ray(a + d * 0.5, b), sim.body_ray(a, b, id)); return a.lerp(b, clampf(k, 0.03, 1.0))

func foot() -> Dictionary: ## one key for the right foot. What it does follows from where they are, and what you hold
	if down("crouch") or int(info.get("holding", 0)) > 0: return {"trip": true}
	var f := Vector3(sin(yaw), 0, cos(yaw))
	for m in sim.men():
		if m == id: continue
		var q := sim.man(m); if not q.down or q.gone or q.side == info.side: continue
		var v: Vector3 = Vector3(q.pos) - Vector3(info.pos); v.y = 0; if v.length() < 1.15 and v.normalized().dot(f) > 0.2: return {"stomp": true}
	return {"kick": true}

func _release(s: String) -> void:
	if not holding: return
	holding = false
	if s == "drawn":
		if stroke.length() < 0.012: cut(Vector2(-side, -0.5)); side = -side
		elif absf(stroke.x) < stroke.y * 0.35 and stroke.y > 0.05 and held < 0.16: thrust()
		else: cut(stroke)
	elif held < 0.17: cut(flick if flick.length() > 0.006 else Vector2(-side, -0.55))
	if s != "drawn": side = -side

func height() -> float: ## where on the other body you are looking: high, middle or low
	return clampf(pitch + 0.10, -0.75, 0.5) * 0.9

func cut(d: Vector2) -> void:
	queue = {"attack": 1, "dir": d.normalized(), "centre": Vector2(0, height()), "power": 1.0}

func thrust() -> void:
	queue = {"attack": 2, "centre": Vector2(0.06, height() - 0.08), "power": 1.0}

func intent(delta: float) -> Dictionary:
	var mv := Vector2(float(down("right")) - float(down("left")), float(down("forward")) - float(down("back"))) + touch_move
	mv += Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)) if Input.get_connected_joypads().size() > 0 else Vector2.ZERO
	if mv.length() < 0.18: mv = Vector2.ZERO
	mv = mv.limit_length(1.0)
	var f := Vector2(sin(yaw), cos(yaw)); var r := Vector2(-cos(yaw), sin(yaw))
	var d := {"move": f * mv.y + r * mv.x, "yaw": yaw, "sprint": down("sprint"), "crouch": down("crouch")}
	if info.get("shielded", false) or not info.get("armed", false): manner = 0
	d.manner = manner
	var s: String = Settings.data.scheme
	if building: holding = false; queue = {}
	if holding: held += delta
	flick *= pow(0.02, delta)
	if holding and s == "simple" and held < 0.05: cut(Vector2(-1.0 if mv.x < -0.2 else 1.0 if mv.x > 0.2 else -side, -0.55)); side = -side; holding = false
	if holding and s == "steered" and held >= 0.17: d["attack"] = 3; d["steer"] = steer; d["centre"] = Vector2(0, height())
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not building: d["guard"] = true; d["guard_at"] = guard_at
	_pad(d, delta, r)
	if aiming:
		aim_t += delta; if aim_t >= 0.14 and int(info.get("phase", 0)) != 2: d.aim = true; d.centre = Vector2(0.06, height() - 0.08)
	if drawing: ## the bow comes up, the sling goes round, or the arm goes back
		if shoots(): d.aim = true
		else: d.hurl = true
	if eye > 0.01 or drawing: d.mark = mark(); d.lob = Settings.data.aim_help
	if down("grab"): ## the hand goes where you look, and pulling is stepping: back drags them, sideways turns them
		d.grab = true; d.grab_at = Vector2(0, height()); d.haul = (Vector2(mv.x, mv.y) + tug).limit_length(1.0)
	tug *= pow(0.02, delta)
	if cast_t >= 0: cast_t += delta; if cast_t > 0.45: queue = {"cast": 2}; cast_t = -1.0
	if building: for k: String in ["attack", "guard", "kick", "bash", "leap"]: d.erase(k)
	if climbing: # hold on until the hands are free again, or nothing was there to hold
		climb_t += delta; d["climb"] = true; if climb_t > 0.7 and not info.get("climb", false): climbing = false
	d.merge(queue, true); queue = {}
	if s == "simple" and foe >= 0 and not sim.man(foe).dead:
		var t: Vector3 = sim.man(foe).pos - Vector3(info.pos); if t.length() < 6: yaw = lerp_angle(yaw, atan2(t.x, t.z), 1.0 - pow(0.12, delta)); pitch = lerpf(pitch, -0.10, 1.0 - pow(0.4, delta))
		if d.get("guard", false): d["guard_at"] = _read_foe()
	if calm:
		for k: String in ["attack", "guard", "kick", "bash", "aim", "hurl", "grab", "trip", "stomp", "cast", "leap"]: d.erase(k)
		d.task = 1
	last = d
	return d

func _read_foe() -> Vector2: ## simple controls: the guard goes roughly where the blow is coming from
	var m := sim.man(foe); if m.phase == 1 or m.phase == 2: var w: Vector2 = m.swing_dir; return Vector2(w.x * -0.55, w.y * -0.55).clamp(Vector2(-1, -0.9), Vector2(0.9, 0.9))
	return Vector2(-0.25, 0.05)

func _pad(d: Dictionary, delta: float, _r: Vector2) -> void:
	if Input.get_connected_joypads().is_empty(): return
	var st := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)); if st.length() < 0.15: st = Vector2.ZERO
	var rt := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.4; var lt := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.4
	if rt and shoots(): pad_draw = true; drawing = true; yaw -= st.x * conf.stick * 0.5 * delta; pitch = clampf(pitch + st.y * conf.stick * 0.3 * delta, -1.0, 0.6)
	elif pad_draw: pad_draw = false; drawing = false
	if rt and shoots(): pass
	elif rt: d["attack"] = 3; steer = steer.lerp(st * 1.7, 1.0 - pow(0.0001, delta)); d["steer"] = steer; pad_blade = true
	elif lt: d["guard"] = true; d["guard_at"] = st
	else: yaw -= st.x * conf.stick * delta; pitch = clampf(pitch + st.y * conf.stick * 0.6 * delta, -1.0, 0.6); pad_blade = false
	if lt and int(info.get("phase", 0)) == 1: d["pull"] = true
	if Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER): d["grab"] = true; d["grab_at"] = Vector2(0, height()); d["haul"] = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)).limit_length(1.0)
	if Input.is_joy_button_pressed(0, JOY_BUTTON_B): d.merge(foot())
	if Input.is_joy_button_pressed(0, JOY_BUTTON_X): d["bash"] = true
	if Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK): d["sprint"] = true
	if Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_STICK): d["crouch"] = true

var pad_draw := false
var room := 1.0 ## how much of the way back the camera has: in at once, out again gently
func see(delta: float) -> void: ## put the camera where it can watch both people
	if id < 0: return
	info = sim.man(id)
	var f := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)); var r := Vector3(-cos(yaw), 0, sin(yaw)); shake = maxf(0.0, shake - delta * 2.6)
	var tgt: Vector3 = info.pos + Vector3(0, 0.62, 0); if info.down: tgt = info.pos + Vector3(0, 0.45, 0)
	eye = move_toward(eye, 1.0 if drawing and not info.dead else 0.0, delta * (4.0 if drawing else 1.6)); var up := smoothstep(0.0, 1.0, eye) # in close behind the hand, so that the point itself is the sight
	_dot(Settings.data.aim_mark and up > 0.4)
	look = look.lerp(tgt, 1.0 - pow(0.00002, delta))
	var jolt: Vector3 = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * shake * shake * 0.05 * Settings.data.shake
	if info.dead:
		orbit += delta * 0.18; var a := yaw + PI + 0.5 + orbit; var e := look + Vector3(sin(a) * 2.9, 1.25, cos(a) * 2.9); _clear(look + Vector3(0, 0.3, 0), e); cam.look_at(look + Vector3(0, -0.1, 0)); cam.fov = 52
	elif Settings.data.first_person:
		cam.position = Vector3(info.head) + f * 0.10; cam.look_at(cam.position + f + jolt); cam.fov = lerpf(78.0, 58.0, up)
	else:
		var from := _reach(look, look + r * lerpf(0.52, 0.40, up) + Vector3(0, lerpf(0.16, 0.24, up), 0)); var low := minf(pitch, 0.10); var back := Vector3(sin(yaw) * cos(low), sin(low), cos(yaw) * cos(low)); _clear(from, from - back * lerpf(2.35, 1.15, up) + Vector3(0, 0.10 * (1.0 - up), 0)); cam.look_at(cam.position + f * 4.0 + Vector3(0, -0.12 * (1.0 - up), 0) + jolt * 4.0); cam.fov = lerpf(Settings.data.fov, Settings.data.fov * 0.72, up)

func _reach(a: Vector3, b: Vector3) -> Vector3: ## as far towards b as there is room for a head
	return a.lerp(b, clampf(sim.ray(a, b + (b - a).normalized() * 0.18) * (1.0 + 0.18 / maxf(a.distance_to(b), 0.01)) - 0.18 / maxf(a.distance_to(b), 0.01), 0.0, 1.0))

func _clear(a: Vector3, b: Vector3) -> void: ## five feelers, because a camera has a width: one ray slips past the edge of a beam and leaves you inside it
	var d := (b - a).normalized(); var s := d.cross(Vector3.UP).normalized() * 0.14; var u := s.cross(d).normalized() * 0.11; var k := sim.ray(a, b + d * 0.2)
	for o: Vector3 in [s + u, s - u, u - s, -s - u]: k = minf(k, sim.ray(a + o * 0.35, b + d * 0.2 + o))
	k = clampf(k - 0.06, 0.12, 1.0); room = k if k < room else lerpf(room, k, 0.10); cam.position = a.lerp(b, room); cam.position.y = maxf(cam.position.y, 0.16)

var dot: CanvasLayer
func _dot(on: bool) -> void: ## a small mark where the eye rests: only for those who asked for it (19)
	if not dot:
		if not on: return
		dot = CanvasLayer.new(); var c := Panel.new(); var b := StyleBoxFlat.new(); b.bg_color = Color(0.93, 0.88, 0.76, 0.85); b.set_corner_radius_all(3); b.border_color = Color(0, 0, 0, 0.7); b.set_border_width_all(1); c.add_theme_stylebox_override("panel", b); c.set_anchors_preset(Control.PRESET_CENTER); c.offset_left = -3; c.offset_right = 3; c.offset_top = -3; c.offset_bottom = 3; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; dot.add_child(c); add_child(dot)
	dot.visible = on
