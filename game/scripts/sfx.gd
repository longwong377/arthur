class_name Sfx
extends Node3D
## Turns what happened into what you hear. One event list drives sound, sparks and the fight log alike.

var pool: Array[AudioStreamPlayer3D] = []
var next := 0
var bank := {}
var loops := {}
var hush := 0.0 # 0 to 1: how far the world has gone quiet around whoever is fighting well (8.5)
var here := Vector3.ZERO ## where the ears are
var heart := AudioStreamPlayer.new()
var breath := AudioStreamPlayer.new()
var flat := AudioStreamPlayer.new()
var music := AudioStreamPlayer.new()
var mood_mix := {"rain": 0.0, "wind": 0.0, "birds": 0.0, "fire": 0.5}
const E := {SWING = 0, CLASH = 1, CUT = 2, SLAP = 3, ARMOR = 4, SHIELD = 5, STEP = 6, FALL = 7, DEATH = 8, SEVER = 9, BREAK = 10, THUMP = 11, KICK = 12, GETUP = 15, DROP = 16, GATE = 17, FIRE = 18, SHOUT = 19, BELL = 20, LOOSE = 30, HURL = 31, STICK = 32, POUR = 33, SCALD = 34, HILT = 35, BUTT = 36, BITE = 37, GOUGE = 38, CHOKE = 39, SNAP = 40, TACKLE = 41, LEAP = 42, SPLASH = 43}

func _ready() -> void:
	for n: String in ["swing0", "swing1", "swing2", "clash0", "clash1", "clash2", "clash3", "shield0", "shield1", "shield2", "armor0", "armor1", "armor2", "flesh0", "flesh1", "flesh2", "slap0", "slap1", "knock", "snap", "gasp", "step_stone0", "step_stone1", "step_stone2", "step_stone3", "step_mud0", "step_mud1", "step_mud2", "fall", "break0", "break1", "sever", "heart", "breath", "tick", "rain", "wind", "fire", "birds", "horn_roman", "horn_north", "title", "bell", "string0", "string1", "string2", "whirr", "whistle", "pour", "hiss", "stick0", "stick1", "stick2", "splash0", "splash1", "splash2", "wade0", "wade1", "wade2", "river"]:
		bank[n] = load("res://assets/sound/%s.wav" % n)
	for i in 22:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 5.0; p.max_distance = 60; p.attenuation_filter_cutoff_hz = 9000; add_child(p); pool.append(p)
	for n: String in ["rain", "wind", "birds", "fire", "river"]:
		var s: AudioStreamWAV = bank[n].duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = int(s.get_length() * s.mix_rate); var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = -80; add_child(p); loops[n] = p; p.play(randf() * 3.0)
	var ts: AudioStreamWAV = bank.title.duplicate(); ts.loop_mode = AudioStreamWAV.LOOP_FORWARD; ts.loop_end = int(ts.get_length() * ts.mix_rate); music.stream = ts; music.volume_db = -80; add_child(music); music.play()
	for p: AudioStreamPlayer in [heart, breath, flat]: add_child(p)
	heart.stream = bank.heart; breath.stream = bank.breath

func at(n: String, p: Vector3, db := 0.0, pitch := 1.0) -> void:
	var a := pool[next]; next = (next + 1) % pool.size(); a.stream = bank[n]; a.position = p; a.volume_db = db + (lerpf(0.0, 4.0, hush) if p.distance_to(here) < 4.5 else lerpf(0.0, -20.0, hush)); a.pitch_scale = pitch * randf_range(0.94, 1.06); a.play()

func ui(n: String, db := -6.0) -> void: flat.stream = bank[n]; flat.volume_db = db; flat.play()
func any(n: String, k: int) -> String: return n + str(randi() % k)

func hear(ev: Array, wet: float) -> void:
	for e: Array in ev:
		var p: Vector3 = e[1]; var x: float = e[3]
		match e[0]:
			E.SWING: at(any("swing", 3), p, -9.0 + x * 3.0, 0.8 + x * 0.25)
			E.CLASH: at(any("clash", 4), p, clampf(-14.0 + x * 0.5, -16, 1))
			E.CUT: if x > 1.0: at(any("flesh", 3), p, clampf(-10.0 + x * 0.25, -12, 3))
			E.SLAP: if x > 4.0: at(any("slap", 2), p, clampf(-14.0 + x * 0.15, -16, 0))
			E.ARMOR: if x > 3.0: at(any("armor", 3), p, clampf(-12.0 + x * 0.12, -14, 2))
			E.SHIELD: if x > 3.0: at(any("shield", 3), p, clampf(-12.0 + x * 0.13, -14, 3))
			E.STEP: at(any("step_stone", 4) if wet < 0.4 else any("step_mud", 3), p, clampf(-21.0 + x * 6.0, -24, -10))
			E.FALL: at("fall", p, 0.0)
			E.SEVER: at("sever", p, 3.0)
			E.BREAK: at(any("break", 2), p, 1.0)
			E.THUMP: if x > 2.0: at("step_stone1", p, clampf(-20.0 + x, -22, -4), 0.7)
			E.KICK: at("fall", p, -2.0, 1.35)
			E.GATE: at("break1", p, -6.0, 0.55); at("step_stone1", p, 0.0, 0.5)
			E.FIRE: if x > 0.0: at("slap0", p, -4.0, 0.5)
			E.LOOSE:
				if int(e[5]) == 1: at(any("string", 3), p, -5.0 + x * 3.0); at(any("swing", 3), p + Vector3(e[2]) * 3.0, -13.0, 1.5)
				else: at("whirr", p, -7.0); at("whistle" if whistles else "swing2", p + Vector3(e[2]) * 5.0, -3.0 if whistles else -12.0, 1.0)
			E.HURL: at(any("swing", 3), p, -4.0, 0.62)
			E.STICK: at(any("stick", 3), p, clampf(-8.0 + x * 0.10, -8, 2))
			E.POUR: at("pour", p, -4.0)
			E.SCALD: if x > 0.08: at("hiss", p, clampf(-15.0 + x * 9.0, -15, -2))
			E.HILT: at("knock", p, clampf(-9.0 + x * 0.25, -9, 1)); at(any("slap", 2), p, -8.0)
			E.BUTT: at("knock", p, clampf(-6.0 + x * 0.2, -6, 3), 0.72)
			E.BITE: at("slap1", p, -9.0, 0.6); at("gasp", p, -7.0, 1.2)
			E.GOUGE: at("slap1", p, -12.0, 0.5); at("gasp", p, -5.0, 1.1)
			E.CHOKE: at("gasp", p, -7.0 + minf(x, 4.0), maxf(0.72, 1.05 - x * 0.07))
			E.SNAP: at("snap", p, 2.0)
			E.TACKLE: at("fall", p, 1.0, 0.9); at("shield0", p, -9.0, 0.7)
			E.LEAP: at(any("step_stone", 4) if wet < 0.4 else any("step_mud", 3), p, -6.0, 0.8); at("whirr", p, -16.0, 1.4)
			E.SPLASH: at(any("splash", 3) if x > 0.3 else any("wade", 3), p, clampf(-16.0 + x * 17.0, -16, 0), 1.12 - x * 0.24)
			E.BELL: bell_t = 14.0; bell_at = p
			E.DROP: at("clash1", p, -14.0, 0.7)

var whistles := false # lead shot bored to whistle (24)
var bell_t := 0.0
var bell_n := 0.0
var bell_at := Vector3.ZERO
var camp := false # the Britons have a horn where the fort has a bell
func tick(delta: float, who: Dictionary, title: float) -> void:
	bell_t -= delta; bell_n -= delta
	if bell_t > 0 and bell_n < 0: bell_n = 5.5 if camp else 0.62; at("horn_north" if camp else "bell", bell_at, 6.0)
	hush = move_toward(hush, clampf((float(who.get("flow", 0.0)) - 0.42) / 0.3, 0.0, 1.0) if not who.is_empty() and not who.dead else 0.0, delta * (0.55 if hush < 0.99 and float(who.get("flow", 0.0)) > 0.4 else 3.0)); here = who.get("head", here) # it comes on slowly, and goes in an instant
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, Settings.data.volume)))
	for n: String in loops:
		var g: float = mood_mix.get(n, 0.0); loops[n].volume_db = lerpf(loops[n].volume_db, linear_to_db(maxf(0.0001, g * 0.42 * (1.0 - 0.88 * hush))), 1.0 - pow(0.05, delta))
	music.volume_db = lerpf(music.volume_db, linear_to_db(maxf(0.0001, title * 0.55)), 1.0 - pow(0.12, delta))
	if who.is_empty() or who.dead: return
	var hurt: float = clampf((1.0 - who.blood) * 1.8 + who.pain * 0.4, 0.0, 1.0)
	if hurt > 0.18 and not heart.playing: heart.volume_db = lerpf(-22, -2, hurt); heart.pitch_scale = 0.9 + hurt * 0.5; heart.play()
	if hush > 0.3 and who.breath >= 0.45 and not breath.playing: breath.volume_db = lerpf(-26, -13, hush); breath.pitch_scale = 0.82; breath.play() # his own breath, and the step behind his back
	if who.breath < 0.45 and not breath.playing: breath.volume_db = lerpf(-8, -24, who.breath / 0.45); breath.pitch_scale = 1.35 - who.breath * 0.7; breath.play()
