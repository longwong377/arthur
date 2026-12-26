class_name Relief
extends Node
## "The reinforcements arrive at sunrise after the eighth night. Keep that promise" (3.3). The horns on the south road, and then
## the column itself, in the same bodies as everybody. If you are in the fort on your own feet you go and look for yourself;
## if you are not, you see it from beside the road. Any key ends it.
const N := 16 ## as many as come round the bend while you look. The rest are behind them
const PACE := 0.35
var main: Node; var sim: LampWorld
var file: Array[int] = []; var gz := 0.0; var t := 0.0; var halt := false; var said := 0; var on_foot := false; var over := false; var eye := Vector3.ZERO; var opened := 0.0

func _init(m: Node) -> void: main = m; sim = m.sim

func road(z: float) -> Vector3: return Vector3(main.place.road(z), 0, z)

func lift(p: Vector3) -> float: return main.place.hill(p.x, p.z) + 0.06 if main.place.out(p) > 0.0 else 0.0

func start(foot: bool) -> void:
	main.view.rise = lift
	on_foot = foot; var M: Dictionary = main.place.plan.meta; gz = float(M.gates[1].z); var models: Dictionary = main.place.models
	var put := func(model: String, p: Vector3, weapon: String, shield: String, n: String) -> void:
		p.y = sim.floor_at(p + Vector3(0, 3, 0)); var i := sim.spawn_man(Assets.model(sim, models, model), 0, p, 0.0, Assets.model(sim, models, weapon), Assets.model(sim, models, shield) if shield != "" else -1, n); sim.bot_off(i); file.append(i)
	put.call("roman_officer", road(gz - 34.0), "longsword", "", "the officer on the road")
	for i in N: var p := road(gz - 36.2 - 1.75 * (i / 2)); p.x += 0.62 if i % 2 else -0.62; put.call(["roman_legionary", "roman_auxiliary", "roman_legionary", "roman_veteran"][(i * 5 + i / 3) % 4], p, "spear", "shield_oval" if (i * 5 + i / 3) % 4 == 1 else "shield_scutum", "soldier")
	main.sfx.at("horn_roman", road(gz - 34.0) + Vector3(0, 2, 0), 9.0, 0.96)
	if not foot: eye = road(gz - 15.0) + Vector3(5.6, 1.9, 0); eye.y += maxf(lift(eye), lift(eye + Vector3(0, 0, -3))); main.tcam.global_position = eye; main.tcam.look_at(road(gz - 34.0) + Vector3(0, 1.3, 0)); main.tcam.make_current()

func words(living: int) -> String:
	if main.week.side == 1: return "Rome. All of it, by the sound. You were eight days, and they were eight days."
	return "Open up. ... Gods. They told us there was nobody left." if living <= 8 else "%d of you. They told us there was nobody left. Stand down. All of you. Go and sleep." % living

func _process(d: float) -> void:
	if over or main.paused: return
	t += d; d = minf(d, 0.1); var lead := Vector3(sim.man(file[0]).pos); halt = halt or lead.z > gz - 4.2 or t > 240.0
	for k in file.size():
		var m := sim.man(file[k]); if m.dead or m.down: continue
		var p: Vector3 = m.pos; var want := gz - 4.0 if k == 0 else lead.z - 2.2 - 1.75 * ((k - 1) / 2); var to := road(minf(p.z + 2.2, want + 0.6)); if k > 0: to.x += 0.62 if (k - 1) % 2 else -0.62
		var v := to - p; v.y = 0; var gap := want - p.z; var go := 0.0 if halt and gap < 0.25 else clampf(PACE + gap * 0.25, 0.0, 0.75) if k > 0 else 0.0 if halt else PACE
		var dir := v.normalized() if v.length() > 0.1 else Vector3(0, 0, 1); sim.intent(file[k], {"move": Vector2(dir.x, dir.z) * go, "yaw": atan2(dir.x, dir.z) if go > 0.05 else 0.0, "task": 10})
	if on_foot:
		if said == 0 and t > 1.5: said = 1; main.ui.say("A horn, a long way down the south road. It is not one of theirs.", 6.0)
		if said == 1 and lead.z > gz - 20.0: said = 2; main.ui.say("Red shields, in step. They came when they said they would.", 6.0)
	elif said == 0 and t > 1.5: said = 2; main.ui.say("The ninth morning. From the trees you watch the road fill with soldiers." if main.week.side == 1 else "The ninth morning. The column comes up the south road, as it was promised.", 7.0)
	if not on_foot: var c := main.tcam as Camera3D; var at := lead + Vector3(0, lift(lead) + 0.35, 1.0); c.global_transform = c.global_transform.interpolate_with(Transform3D(Basis.IDENTITY, eye + Vector3(0, 0, 0.02 * t)).looking_at(at), 1.0 - exp(-d * 2.0))
	if halt and said < 3: said = 3; opened = t; main.sfx.at("horn_roman", lead + Vector3(0, 1.8, 0), 5.0)
	if said >= 3 and t - opened < 3.0 and main.week.side == 0: sim.gate_swing(1) # somebody inside has hold of the bar already
	if said == 3 and t - opened > 3.2: said = 4; main.ui.hear("The officer" if main.week.side == 0 else "Beside you", words(int(main.week.w.info().alive[0])))
	if said == 4 and t - opened > 11.0: over = true

func _unhandled_input(e: InputEvent) -> void:
	if t < 2.0 or not e.is_pressed() or e.is_echo(): return
	if e is InputEventKey and (not on_foot or e.physical_keycode in main.hero.keys.use or e.physical_keycode in main.hero.keys.slate) or (e is InputEventMouseButton and not on_foot) or (e is InputEventJoypadButton and (not on_foot or e.button_index == JOY_BUTTON_START)): over = true; get_viewport().set_input_as_handled()
