extends Node3D
## The gate of the game: title, fight, end, again.

enum { TITLE, FIGHT, OVER }
var sim := LampWorld.new()
var place := Place.new()
var moods: Moods
var view: WorldView
var hero: Hero
var ui := Ui.new()
var sfx := Sfx.new()
var look: Look
var cast := {}
var state := TITLE
var paused := false
var mood := "storm_night"
var foes := 1
var side := "roman"
var men: Array[int] = []
var clock := 0.0
var sky_t := 0.0
var over_t := -1.0
var speed := 1.0
var log_: Array[String] = []
var trail: Array[Dictionary] = []
var trail_t := 0.0
var tcam := Camera3D.new()
var low := false
var rng := RandomNumberGenerator.new()
var dev: Node
const SKILL := [["new to it", 0.12], ["steady", 0.5], ["hardened", 0.92]]

func _ready() -> void:
	low = RenderingServer.get_current_rendering_method() == "gl_compatibility" or OS.get_environment("LOW") != ""
	Settings.load_all(); rng.randomize()
	if OS.get_environment("SEED") != "": rng.seed = int(OS.get_environment("SEED"))
	if OS.get_environment("MOOD") != "": mood = OS.get_environment("MOOD")
	look = Look.new(); add_child(look); cast = Assets.json("data/fighters.json"); sim.load_materials(Assets.text("data/materials.json"))
	add_child(place); place.build(sim, "yard", low)
	moods = Moods.new(low); add_child(moods); view = WorldView.new(sim); add_child(view)
	hero = Hero.new(sim); add_child(hero); add_child(sfx); add_child(ui); ui.picked.connect(_picked)
	tcam.fov = 46; tcam.near = 0.06; tcam.far = 700; add_child(tcam); var q: MeshInstance3D = hero.cam.get_child(0).duplicate(); tcam.add_child(q)
	look.changed.connect(func() -> void: place.quality(look.q))
	look.wear(hero.cam); look.wear(tcam); tcam.make_current(); set_mood(mood); picture(); view.settle(); go_title()
	if OS.get_environment("DEV") != "": dev = load("res://scripts/dev.gd").new(); dev.main = self; add_child(dev)

func picture() -> void: ## quality and film settings reach everything from here
	look.apply(look.pick(), moods, get_viewport()); place.quality(look.q); view.detail(look.q.get("near", 1.0)); moods.apply(mood, place); RenderingServer.global_shader_parameter_set("bands", Settings.data.bands); place.reflect()

func set_mood(m: String) -> void:
	mood = m; moods.apply(m, place); if is_node_ready(): place.reflect()
	var s: Dictionary = moods.now.sound
	sfx.mood_mix = {"rain": s.rain, "wind": s.wind, "birds": s.birds, "fire": 0.35}

func name_for(who: String, i: int) -> String:
	var l: Array = cast.names["roman" if who in ["roman", "auxiliary"] else "briton"]; return l[i % l.size()]

func spawn(who: String, s: int, at: Vector3, yaw: float, i: int) -> int:
	var c: Dictionary = cast[who]; var id := sim.spawn_man(Assets.model(sim, place.models, c.model), s, at, yaw, Assets.model(sim, place.models, c.weapon), Assets.model(sim, place.models, c.shield), name_for(who, i)); men.append(id); return id

func go_title(keep := "") -> void:
	state = TITLE; paused = false; hero.active = false; hero.id = -1; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; tcam.make_current(); _spar()
	_title(keep)

func _title(keep := "") -> void:
	ui.title_page({"mood": moods.now.title, "foes": ["one of them", "two of them", "three of them"][foes - 1], "skill": SKILL[Settings.data.skill][0], "scheme": hero.conf.schemes[Settings.data.scheme].title, "how": hero.conf.schemes[Settings.data.scheme].how + "\nWASD walk, Shift run, Ctrl low, E thrust, Q kick, R shield, V view, Esc pause."}, keep)

func _spar() -> void: ## two strangers fight behind the title
	place.dress(); men.clear(); over_t = -1; var k := rng.randi()
	var a := spawn(["roman", "auxiliary"][k % 2], 0, Vector3(-1.2, 0, 1.6), PI * 0.5, k / 2 % 4); var b := spawn(["briton", "hillwoman"][k / 3 % 2], 1, Vector3(1.8, 0, 2.2), -PI * 0.5, k / 5 % 4)
	sim.bot(a, 0.75, 0.7, b); sim.bot(b, 0.75, 0.7, a); view.settle()

func start(who: String) -> void:
	side = who; place.dress(); men.clear(); log_.clear(); trail.clear(); over_t = -1; clock = 0; speed = 1; paused = false; state = FIGHT
	var st: Array = place.plan.meta.start; var me := spawn(who, 0 if who == "roman" else 1, Vector3(st[0][0], 0, st[0][1]), st[0][2], 0); var k := rng.randi()
	for i in foes:
		var kind: String = (["briton", "hillwoman"] if who == "roman" else ["roman", "auxiliary"])[(k + i) % 2]
		var f := spawn(kind, 1 if who == "roman" else 0, Vector3(st[1][0] + (i - (foes - 1) * 0.5) * 1.9, 0, st[1][1] + (i % 2) * 0.7), st[1][2], 1 + i); sim.bot(f, clampf(SKILL[Settings.data.skill][1] + rng.randf_range(-0.08, 0.08), 0, 1), 0.45 + 0.2 * Settings.data.skill, me)
	view.sync(0); view.settle(); hero.take(me, men[1]); hero.active = true; hero.cam.make_current(); hero.see(1.0); ui.clear(""); if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sim.set_gore([0.0, 0.45, 1.0][Settings.data.gore]); sfx.ui("horn_north" if who == "roman" else "horn_roman", -11); ui.say(hero.conf.schemes[Settings.data.scheme].how, 7.0)

func _picked(w: String) -> void:
	if w == "_tick": sfx.ui("tick", -20); return
	sfx.ui("tick", -10); var d := Settings.data
	match w:
		"roman", "briton": start(w)
		"again": start(side)
		"title": go_title()
		"mood": var k: Array = moods.all.keys(); set_mood(k[(k.find(mood) + 1) % k.size()]); _title("Sky")
		"foes": foes = foes % 3 + 1; _title("Against")
		"skill": d.skill = (d.skill + 1) % 3; _title("They")
		"scheme": var k: Array = hero.conf.schemes.keys(); d.scheme = k[(k.find(d.scheme) + 1) % k.size()]; _title("Controls")
		"settings": ui.settings_page()
		"back":
			Settings.save_all()
			if state == TITLE: _title("Settings")
			else: ui.pause_page()
		"resume": pause(false)
		"quit": Settings.save_all(); get_tree().quit()
		"s_gore": d.gore = (d.gore + 1) % 3; sim.set_gore([0.0, 0.45, 1.0][d.gore]); ui.settings_page("Blood")
		"s_quality": var ks: Array = ["auto", "low", "medium", "high", "ultra"]; d.quality = ks[(ks.find(d.quality) + 1) % 5]; picture(); ui.settings_page("Picture")
		"s_blur": d.motion_blur = 0.0 if d.motion_blur > 0.9 else d.motion_blur + 0.5; picture(); ui.settings_page("Motion")
		"s_film": d.film = 0.0 if d.film > 0.5 else 1.0; picture(); ui.settings_page("Film")
		"s_ink": d.ink = 0.5 if d.ink > 0.7 else 0.0 if d.ink > 0.1 else 1.0; ui.settings_page("Ink")
		"s_view": d.first_person = not d.first_person; ui.settings_page("Camera:")
		"s_fov": d.fov = 50.0 if d.fov >= 80.0 else d.fov + 6.0; ui.settings_page("Field")
		"s_shake": d.shake = 0.0 if d.shake > 0.5 else 1.0; ui.settings_page("Camera shake")
		"s_sens": d.sensitivity = 0.4 if d.sensitivity > 1.9 else d.sensitivity + 0.2; ui.settings_page("Mouse")
		"s_invert": d.invert = not d.invert; ui.settings_page("Look")
		"s_vol": d.volume = 0.0 if d.volume > 0.95 else d.volume + 0.2; ui.settings_page("Sound")
		"s_text": d.text = 0.85 if d.text > 1.35 else d.text + 0.15; ui.settings_page("Text")
		"s_hints": d.hints = not d.hints; ui.settings_page("Hints")
	if w.begins_with("s"): Settings.save_all()

func pause(on: bool) -> void:
	if state != FIGHT: return
	paused = on; hero.active = not on; hero.holding = false
	if on: ui.pause_page(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else: ui.clear(""); hero.hush(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			if state == FIGHT: pause(not paused)
			elif ui.here == "settings": _picked("back")
		elif e.physical_keycode in hero.keys.feedback and state == FIGHT and not paused: feedback()
		elif e.physical_keycode in hero.keys.slow and state == FIGHT and not paused and over_t < 0: speed = 1.0 if speed < 1.0 else 0.35; ui.say("Slow practice. T again for full speed." if speed < 1.0 else "Full speed.", 2.5)
		elif e.physical_keycode in hero.keys.mood and state == FIGHT and not paused: var all := moods.all.keys(); set_mood(all[(all.find(mood) + 1) % all.size()]); ui.say(moods.now.title, 2.5)
		elif e.physical_keycode == KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif e is InputEventMouseButton and e.pressed and state == FIGHT and not paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: hero.hush(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START and state == FIGHT: pause(not paused)

func _process(delta: float) -> void:
	delta = minf(delta, 0.1); clock += delta; sky_t += delta; RenderingServer.global_shader_parameter_set("clock", sky_t)
	if not paused:
		if state == FIGHT and hero.active: sim.intent(hero.id, hero.intent(delta))
		sim.advance(delta, speed); hear(sim.events())
	view.sync(delta); place.tick(delta, moods.now.fire)
	var me := {}
	if state != TITLE: hero.see(delta); me = hero.info; moods.follow(hero.cam.global_position)
	else: _drift(delta); moods.follow(tcam.global_position)
	moods.env.adjustment_saturation = moods.now.sat * (1.0 if me.is_empty() else clampf(0.35 + me.blood * 0.9, 0.35, 1.0))
	look.tick(delta, moods, get_viewport()); hero.ink.set_shader_parameter("strength", Settings.data.ink)
	ui.tick(delta, me if state == FIGHT else {}); sfx.tick(delta, me, 1.0 if state == TITLE else 0.0)
	if not paused: _referee(delta); _remember(delta)

func _drift(_delta: float) -> void:
	var t := clock * 0.05; var c := Vector3(0.2, 1.0, 2.0); var a := PI + 0.25 + sin(t) * 0.5; tcam.position = c + Vector3(sin(a) * 5.4, 0.75 + sin(t * 1.7) * 0.25, cos(a) * 5.4); tcam.look_at(c - Vector3(cos(a) * 1.55, -0.25, -sin(a) * 1.55))

func hear(ev: Array) -> void:
	sfx.hear(ev, moods.now.wet)
	for e: Array in ev:
		if state == TITLE: continue
		if (e[4] == hero.id or e[5] == hero.id) and e[0] in [1, 2, 4, 5, 9, 12]: hero.shake = minf(1.0, hero.shake + clampf(float(e[3]) * 0.004, 0.10, 0.45))
		var l := describe(e); if l != "": log_.append("%6.2f  %s" % [e[8], l])

func who(i: int) -> String: return "someone" if i < 0 or i >= men.size() else String(sim.man(i).name)
const PARTS := ["hips", "belly", "chest", "head", "left upper arm", "left forearm", "left hand", "right upper arm", "right forearm", "right hand", "left thigh", "left shin", "left foot", "right thigh", "right shin", "right foot"]
func describe(e: Array) -> String:
	var a: int = e[4]; var b: int = e[5]; var part: String = PARTS[e[7]] if e[7] >= 0 and e[7] < 16 else ""
	match int(e[0]):
		0: return who(a) + " swings"
		1: return who(a) + " and " + who(b) + ": blades meet"
		2: return "%s cuts %s in the %s (%.0f)" % [who(a), who(b), part, e[3]]
		3: return "%s hits %s flat on the %s" % [who(a), who(b), part]
		4: return "%s strikes %s's armour at the %s" % [who(a), who(b), part]
		5: return "%s's shield takes %s's blow" % [who(b), who(a)]
		7: return who(a) + " falls"
		8: return who(a) + " dies: " + String(sim.man(a).cause)
		9: return "%s's %s is cut off" % [who(b), part]
		10: return "something breaks"
		12: return who(a) + " kicks"
		15: return who(a) + " gets up"
	return ""

func _referee(delta: float) -> void:
	if over_t < 0:
		var mine := 0; var theirs := 0; var s0: int = sim.man(men[0]).side
		for i in men:
			if sim.man(i).dead: continue
			if sim.man(i).side == s0: mine += 1
			else: theirs += 1
		if mine == 0 or theirs == 0:
			over_t = 0
			if state == FIGHT: speed = 0.3
		return
	over_t += delta
	if over_t > 0.9: speed = 1.0
	if state == TITLE and over_t > 7.0: _spar(); return
	if state == FIGHT and over_t > 2.6: _finish()

func _finish() -> void:
	state = OVER; var me := sim.man(men[0]); var won: bool = not me.dead; hero.active = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var why := ""; var last_ := {}
	for i in men:
		if sim.man(i).dead: last_ = sim.man(i)
	if won: why = "%s: %s." % [last_.name, last_.cause]
	else: why = "%s ended it: %s." % [who(me.killer), me.cause]
	var st := sim.stats(); ui.end_page(won, "Still standing" if won else "Your lamp is out", why, "%d seconds. Cuts landed %d, shields struck %d, armour struck %d, blades met %d." % [int(clock), st.cuts, st.shield, st.armor, st.clash]); if won: hero.orbit = 0

func _remember(delta: float) -> void:
	trail_t -= delta; if trail_t > 0 or state != FIGHT: return
	trail_t = 0.1; var r := {"t": snappedf(clock, 0.01), "intent": var_to_str(hero.last)}
	for i in men: var m := sim.man(i); r[str(i)] = {"pos": var_to_str(m.pos), "yaw": m.yaw, "phase": m.phase, "p": var_to_str(m.p), "blood": m.blood, "breath": m.breath, "balance": m.balance, "down": m.down, "dead": m.dead}
	trail.append(r); if trail.size() > 100: trail.pop_front()

func feedback() -> void:
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image(); pause(true); ui.note_page(func(note: String) -> void: keep_note(note, shot); pause(false); ui.say("Kept, and copied. You can paste it straight into your message.", 5.0))

func keep_note(note: String, shot: Image) -> String:
	var dir := "user://notes/" + Time.get_datetime_string_from_system().replace(":", "-"); DirAccess.make_dir_recursive_absolute(dir)
	var txt := "Last Lamp North %s\n%s, %s, controls %s\n\nNOTE\n%s\n\nWHAT HAPPENED\n%s\n\nLAST TEN SECONDS\n%s\n" % [ProjectSettings.get_setting("application/config/version"), side, mood, Settings.data.scheme, note, "\n".join(log_.slice(-60)), JSON.stringify(trail)]
	shot.save_png(dir + "/picture.png"); var f := FileAccess.open(dir + "/note.txt", FileAccess.WRITE); f.store_string(txt); f.close(); DisplayServer.clipboard_set(txt)
	if OS.has_feature("web"): JavaScriptBridge.download_buffer(txt.to_utf8_buffer(), "last-lamp-note.txt", "text/plain"); JavaScriptBridge.download_buffer(shot.save_png_to_buffer(), "last-lamp-picture.png", "image/png")
	return dir
