class_name Ruin
extends Node
## Back to the fort that burned (3.5, 7.6, 14.5). "Battlefields from earlier fights, including your own, with the bones and gear still there."
## You walk out with one of your own, look, and walk back. Nothing here fights you: what is here is what you left.
var main: Node; var sim: LampWorld; var book: Dictionary; var laid := {}
var me := -1; var mate := -1; var mate_id := -1; var t := 0.0; var follow := 0.0; var over := false; var read_ := {}; var quiet := 9.0; var lines: Array = []

func _init(m: Node, b: Dictionary) -> void: main = m; sim = m.sim; book = b

func start() -> bool:
	var w: WeekRun = main.week; var id: int = w.w.info().player; var b: Variant = w.w.read("bodies", w.side); if not b is Dictionary: return false
	var mine: Array = b.men.filter(func(x: Dictionary) -> bool: return int(x.id) == id); if mine.is_empty(): return false
	var p: Dictionary = w.w.read("person", w.side, id); var pe: Variant = w.w.read("people", w.side); var near: Array = pe.ours.filter(func(q: Dictionary) -> bool: return int(q.id) != id and q.state == "awake" and q.fighter and int(q.band) == int(p.band) and q.clan == p.clan) if pe is Dictionary else []
	if not near.is_empty(): mate_id = int(near[0].id); mine += b.men.filter(func(x: Dictionary) -> bool: return int(x.id) == mate_id)
	var gl := []; for m: Dictionary in mine:
		m = m.duplicate(); gl.append(m); if w.looks.has(str(int(m.id))): m.who = w.looks[str(int(m.id))]
	var people := {"roster": Assets.text("data/fighters.json"), "names": Assets.text("data/names.json"), "styles": Assets.text("data/styles.json"), "model": func(n: String) -> int: return Assets.model(sim, main.place.models, n), "guests": JSON.stringify({"roman": gl if w.side == 0 else [], "briton": gl if w.side == 1 else []})}
	sim.night_start(main.place.text, Assets.text("data/siege.json"), main.place.ground, 1, {"side": w.side, "day": 1, "romans": gl.size() if w.side == 0 else 0, "britons": gl.size() if w.side == 1 else 0, "moon": 0.9, "wet": main.moods.now.wet}, people, {"lantern": Assets.model(sim, main.place.models, "lantern"), "wall_stone": Assets.model(sim, main.place.models, "wall_stone")})
	sim.works_start(Assets.text("data/works.json"), false); laid = w.lay_ruin(sim, main.place, book)
	var g: Vector3 = _out(0); me = sim.day_fetch(w.side, 0, {"at": g, "task": 1}, true); if me < 0: return false
	if gl.size() > 1: mate = sim.day_fetch(w.side, 1, {"at": g + Vector3(1.3, 0, -0.8), "task": 1}, true)
	for m: int in [me, mate]: if m >= 0: sim.put_man(m, sim.man(m).pos * Vector3(1, 0, 1) + Vector3(0, sim.floor_at(sim.man(m).pos + Vector3.UP) + 0.02, 0))
	_words(p); return true

func _out(i: int) -> Vector3: var M: Dictionary = main.place.plan.meta; var g: Dictionary = M.gates[1]; return Vector3(g.x, 0.02, float(g.z) - 6.5 - i) # by the south road, where the graves are

func _words(p: Dictionary) -> void: ## what whoever came with you says: only what is so
	var n := 0; var them := 0; for k: String in laid.fell: n += int(int(laid.fell[k].side) == main.week.side); them += int(int(laid.fell[k].side) != main.week.side)
	lines = ["This is as close as anybody has come since." if int(laid.under) == 0 else "Somebody has put them all under one mound. I do not know who."]
	if n > 0: lines.append("%d of ours never came out of here." % n if n > 1 else "One of ours never came out of here.")
	if them > 0: lines.append("And %d of theirs." % them)
	lines.append("We should not be here when it gets dark.")

func near_grave() -> Dictionary: ## the marker you stand at, if it is somebody's
	var p: Vector3 = sim.man(me).pos; var q: Array = laid.plots; var ids: Array = laid.graves
	if q.size() != ids.size(): return {}
	for i in q.size(): if Vector2(p.x - float(q[i][0]), p.z - float(q[i][1])).length() < 1.4: return {"name": "Theirs", "end": "They lie together, and nobody wrote down who."} if int(ids[i]) < 0 else laid.fell.get(str(int(ids[i])), {})
	return {}

func words() -> String:
	if not near_grave().is_empty(): return "F   read the marker"
	return "F   turn back" if sim.man(me).pos.distance_to(_out(0)) < 3.0 and t > 8.0 else ""

func use() -> void:
	var g := near_grave()
	if not g.is_empty(): main.ui.say("%s. %s" % [g.name, str(g.end).left(1).to_upper() + str(g.end).substr(1)], 6.0); read_[g.name] = 1; return
	if words() != "": over = true

func _process(d: float) -> void:
	if over or main.paused: return
	t += d; quiet -= d; follow -= d; main.ui.prompt.text = words()
	if mate >= 0 and follow <= 0.0: # a few steps behind, never on your heels
		follow = 0.8; var a: Vector3 = sim.man(me).pos; var b: Vector3 = sim.man(mate).pos
		if a.distance_to(b) > 3.2: var to := a + (b - a).normalized() * 1.9; sim.day_send(mate, {"at": Vector3(to.x, sim.floor_at(to), to.z), "room": 0.8, "task": 1, "face": a})
	if mate >= 0 and quiet <= 0.0 and not lines.is_empty() and main.ui.voice_t <= 0: quiet = 16.0; main.ui.hear(sim.man(mate).name, lines.pop_front())

func _unhandled_input(e: InputEvent) -> void:
	if t < 1.0 or main.paused or not e.is_pressed() or e.is_echo(): return
	if e is InputEventKey and e.physical_keycode in main.hero.keys.use or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_X: use(); get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.physical_keycode in main.hero.keys.slate: over = true; get_viewport().set_input_as_handled()
