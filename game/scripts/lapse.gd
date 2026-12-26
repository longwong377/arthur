extends CanvasLayer
## The time-lapse (3.4, 7.6): every sunrise of the eight days and the last of it, from a few places that never move. Each
## picture is taken from what was written down that morning (WeekRun.lapse), never worked out again. Stop on a change to see what caused it.

signal closed
const HOLD := 5.2 ## how long a morning stays
const BRIEF := 1.7 ## and how long the one before it, when you have moved to another spot to see what changed there
const FADE := 1.1
const BONE := Ui.BONE
const DIM := Color(0.96, 0.91, 0.80, 0.8)
const FLAME := Ui.FLAME

var main: Node
var week: WeekRun ## the finished one. It is only read
var then := WeekRun.new() ## the same people and the same ground, on whichever morning is being looked at
var walk: DayWalk
var facts: Array = [] ## what each morning looked like in numbers: place -> how it stood, and who was where
var changes: Array = [] ## per morning: [{place, line, why, entry, weight, seen}]
var parts: Array = [] ## one for the ground you lived on, and for a Briton another: the fort, as far as his side saw it
var steps: Array = [] ## [part, morning, view, seconds, words]
var at := -1
var left := 0.0
var held := false
var pics := {} ## "part morning view" -> picture
var picked := 0 ## which change the lamp is on
var gone := false
var shooting := false
var booth := SubViewport.new()
var eye: Camera3D
var root := Control.new()
var old := TextureRect.new()
var now := TextureRect.new()
var mark := Mark.new()
var marks := Tally.new()
var day_l := Label.new()
var where_l := Label.new()
var lines := VBoxContainer.new()
var bar := HBoxContainer.new()
var mix := 1.0
var only: Array = [] ## for tests: just these mornings
var spots: Array = [] ## and just these spots

class Mark extends Control: ## a ring of chalk round the thing that changed
	var to := Vector2(-1, -1)
	func _draw() -> void:
		if to.x < 0: return
		var c := to * size; for k: Array in [[Color(Ui.INK, 0.8), 7.0], [Ui.FLAME, 3.0]]: draw_arc(c, 46.0, 0.3, TAU + 0.1, 48, k[0], k[1], true)

class Tally extends Control: ## the days, scratched as the men scratch them: one stroke each, and the one you are looking at is lit
	var n := 9
	var lit := 0
	signal chosen(i: int)
	func _draw() -> void:
		for i in n: var x := 8.0 + i * 24.0; var c := Ui.FLAME if i == lit else Color(Ui.BONE, 0.85 if i < lit else 0.35); for k: Array in [[Color(Ui.INK, 0.8), 8.0], [c, 4.0 if i == lit else 3.0]]: draw_line(Vector2(x + sin(i * 2.3) * 2.0, 4), Vector2(x + sin(i * 4.1) * 2.5, 30), k[0], k[1], true)
	func _gui_input(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: chosen.emit(clampi(int(e.position.x / 24.0), 0, n - 1))

func _init(m: Node, w: WeekRun) -> void: main = m; week = w; walk = DayWalk.new(m, then)

static func any(w: WeekRun) -> bool: return w != null and w.lapse.size() > 1 ## one morning alone shows no change

func _ready() -> void:
	layer = 0; root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root); var black := ColorRect.new(); black.color = Color(0.02, 0.018, 0.025); black.set_anchors_preset(Control.PRESET_FULL_RECT); root.add_child(black)
	for r: TextureRect in [old, now]: r.set_anchors_preset(Control.PRESET_FULL_RECT); r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(r)
	mark.set_anchors_preset(Control.PRESET_FULL_RECT); mark.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(mark)
	var g := Gradient.new(); g.colors = PackedColorArray([Color(Ui.INK, 0.0), Color(Ui.INK, 0.82)]); var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = Vector2(0.6, 0.25); gt.fill_to = Vector2(0.25, 1.0); low.texture = gt; low.set_anchors_preset(Control.PRESET_FULL_RECT); low.anchor_top = 0.45; low.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; low.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(low)
	var col := VBoxContainer.new(); col.set_anchors_preset(Control.PRESET_FULL_RECT); col.offset_left = 64; col.offset_right = -64; col.offset_top = 40; col.offset_bottom = -26; col.alignment = BoxContainer.ALIGNMENT_END; col.add_theme_constant_override("separation", 2); col.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(col)
	main.ui._type(day_l, main.ui.title_font, 58, BONE); main.ui._type(where_l, main.ui.body_font, 23, Color(BONE, 0.8)); lines.add_theme_constant_override("separation", 0); lines.custom_minimum_size.y = 74; lines.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar.add_theme_constant_override("separation", 8)
	marks.custom_minimum_size = Vector2(240, 36); marks.chosen.connect(func(i: int) -> void: if at >= 0: go_to(steps[at][0], i, steps[at][2]))
	for c: Control in [day_l, where_l, lines, bar]: col.add_child(c)
	booth.size = Vector2i(get_viewport().get_visible_rect().size); if booth.size.x > 1600: booth.size = Vector2i(1600, 1600 * booth.size.y / booth.size.x)
	booth.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(booth); eye = main.tcam.duplicate(); eye.compositor = null; booth.add_child(eye); eye.make_current(); main.look.wear(eye); main.look.apply(main.look.pick(), main.moods, booth)
	get_viewport().disable_3d = true; _say("The first morning", "", []); _begin()

func _exit_tree() -> void: gone = true; get_viewport().disable_3d = false; walk.free()

# ---------------------------------------------------------------- what changed, and why
func _begin() -> void:
	await get_tree().process_frame
	if then.open() != "": closed.emit(); return
	then.w.by_hand(0); var home := week.side == 1
	for i in week.lapse.size(): facts.append(_fact(i))
	parts.append({"home": home, "days": range(facts.size()).filter(func(i: int) -> bool: return only.is_empty() or i in only), "views": [], "on": []})
	if home: # of the fort, only the mornings somebody of theirs had been to look, and the end
		var d: Array = range(facts.size()).filter(func(i: int) -> bool: return (i == 0 or facts[i].looked) and (only.is_empty() or i in only)); if d.size() > 1: parts.append({"home": false, "days": d, "views": [], "on": []})
	for p in parts.size(): await _shoot(p); if gone: return

func _fact(i: int) -> Dictionary: ## one morning, read once
	then.back_to(i, week, false); var f := {"t": int(week.lapse[i].t), "end": bool(week.lapse[i].end), "mood": str(week.lapse[i].mood), "at": {}, "own": {}, "folk": {}, "looked": false, "graves": 0, "pit": 0}
	for p: Dictionary in then.w.read("places", 0): f.at[p.id] = p
	if week.side == 1: for p: Dictionary in then.w.read("places", 1): f.own[p.id] = p
	for p: Dictionary in then.w.read("people", week.side, 1).ours: f.folk[int(p.id)] = {"name": p.name, "state": p.state, "at": p.placeId, "end": p.get("end", ""), "entry": int(p.get("endEntry", -1)), "band": int(p.band), "fighter": int(p.fighter)}
	for p: Dictionary in then.w.read("fallen", 0): if p.buried: f["graves" if int(p.side) != 1 else "pit"] += 1
	if week.side == 1: for k: Dictionary in then.w.read("known", 1): if k.id in ["wall", "side", "gate", "sentries", "count"] and int(k.hoursOld) >= 0 and int(k.hoursOld) < 24 and int(k.from) >= 0: f.looked = true
	if f.end and f.mood in ["storm_night", "moon_night"]: f.mood = "rain_day" if f.mood == "storm_night" else "mist_morning"; f.dark = true # it ended in the night: show it in the first light after it, or there is little to see
	if f.end and week.side == 1 and int(week.w.info().briton) > 0: f.looked = true # they are standing in it
	return f

const DOWN := {"inner": "The second wall behind %s is down.", "stakes": "Stakes are missing below %s.", "block": "The carts and beams in %s are thrown aside.", "braces": "The brace behind %s is gone.", "platform": "The platform on %s is down.", "pots": "The pots on %s are gone.", "trap": "The log on %s has fallen."}
const UP := {"inner": "A second wall stands behind %s.", "stakes": "Sharp stakes stand below %s.", "block": "Carts and beams close off %s.", "braces": "A new brace stands behind %s.", "platform": "A platform for archers stands on %s.", "pots": "Pots hang over fires on %s.", "trap": "A log hangs ready over %s."}
var log_: Array = []
var low := TextureRect.new() ## the dark the words stand on. It reaches higher when you stop, for there is more to read
func _differ(part: Dictionary, a: int, b: int) -> Array: ## what is different at that sunrise from the last one seen here
	var F: Dictionary = facts[a]; var N: Dictionary = facts[b]; var r: Array = []; if log_.is_empty(): log_ = week.w.read("log", week.side, 0)
	var own: bool = not part.home and week.side == 0; var A: Dictionary = F.own if part.home else F.at; var B: Dictionary = N.own if part.home else N.at
	for id: String in B:
		if not A.has(id) or not own and not part.home and not part.on.any(func(o: Dictionary) -> bool: return o.has(id)): continue
		var p: Dictionary = B[id]; var q: Dictionary = A[id]; var n: String = p.say; var d := float(p.whole) - float(q.whole); var roof: bool = part.roofs.has(id); var w := float(p.whole)
		if roof and d < -0.04: r.append({"place": id, "weight": 3.0 - d * 6.0, "line": "%s has lost its roof." % n if w < 0.25 else "Half the roof of %s is gone." % n if w < 0.6 else "There is a hole in the roof of %s." % n, "entry": int(p.entry)})
		elif roof and d > 0.04: r.append({"place": id, "weight": 2.5 + d * 4.0, "line": "There is new straw on the roof of %s." % n, "entry": -1, "made": "mend_roof", "name": n})
		elif not roof and p.tag in ["wall", "gate"] and d < -0.04: r.append({"place": id, "weight": 2.5 - d * 5.0, "line": "%s is broken open." % n if p.tag == "gate" and w < 0.2 else "%s is damaged." % n, "entry": int(p.entry)})
		elif not roof and p.tag in ["wall", "gate"] and d > 0.04: r.append({"place": id, "weight": 2.0 + d * 3.0, "line": "%s has been mended." % n, "entry": -1, "made": "mend_" + p.tag, "name": n})
		elif own and p.tag != "wall" and p.tag != "gate" and d < -0.25: r.append({"place": id, "weight": 1.8 - d, "line": "Not much is left of %s." % n, "entry": -1, "made": "strip", "name": n}) # it has no house of its own on this ground
		if own or p.tag == "wall" and not part.home: for k: String in UP:
			if not own and not k in ["stakes", "platform"]: continue # the rest cannot be seen from outside
			var e := float(p.get(k, 0.0)) - float(q.get(k, 0.0)); if absf(e) > 0.12: r.append({"place": id, "weight": 3.4, "line": (UP if e > 0 else DOWN)[k] % n, "entry": -1 if e > 0 else int(p.entry)}.merged({"made": k, "name": n} if e > 0 else {}))
	if own or part.home:
		var lost := []; var entry := -1; var last_ := ""; for id: int in N.folk: if N.folk[id].state == "dead" and F.folk.get(id, {}).get("state", "") != "dead": lost.append(N.folk[id].name); entry = maxi(entry, N.folk[id].entry); last_ = N.folk[id].end
		if not lost.is_empty(): r.append({"place": "", "weight": 2.2, "line": "%s %s dead." % [_names(lost), "is" if lost.size() == 1 else "are"], "entry": entry, "how": last_})
		if own and N.graves > F.graves: r.append({"place": "graves", "weight": 3.0, "line": "There %s by the south road." % ("is a new grave" if N.graves - F.graves == 1 else "are %d new graves" % (N.graves - F.graves)), "entry": entry})
		if own and N.pit > F.pit: r.append({"place": "graves", "weight": 1.5, "line": "Their dead lie together in one long mound by the south road.", "entry": -1})
		for id: String in B: # where people lived
			var was := _in(F, id); var is_ := _in(N, id); if B[id].tag in ["beds", "sick", "keep"] and (absi(is_ - was) >= 6 or was == 0 and is_ >= 3 or is_ == 0 and was >= 3): r.append({"place": id, "weight": 1.2 + absi(is_ - was) * 0.08, "line": "%s in %s now. Before, it was %s." % ["Nobody is" if is_ == 0 else "One is" if is_ == 1 else "%d are" % is_, B[id].say, str(was) if was else "nobody"], "entry": -1, "tell": _away(N, B) if is_ < was else ""})
	for c: Dictionary in r: c.of = c.place; if not part.spots.has(c.place): c.place = ""
	for c: Dictionary in r: c.line = c.line.left(1).to_upper() + c.line.substr(1); _cause(c, F.t, N.t)
	if N.end: # and how it ended comes before everything else
		var e := {}; for q: Dictionary in log_: if int(q.weight) >= 5 and int(q.t) <= N.t: e = q
		r.append({"place": "", "of": "", "head": true, "weight": 99.0, "line": str(week.w.info().end), "entry": int(e.get("n", -1)), "why": ""})
	r.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.weight > y.weight); return r

func _away(f: Dictionary, B: Dictionary) -> String: var n: int = f.folk.values().filter(func(q: Dictionary) -> bool: return q.state in ["awake", "asleep"] and not B.has(q.at)).size(); return "" if n == 0 else "One of your people is away from here." if n == 1 else "%d of your people are away from here." % n
func _in(f: Dictionary, id: String) -> int: return f.folk.values().filter(func(q: Dictionary) -> bool: return q.at == id and q.state in ["awake", "asleep"]).size()
func _names(l: Array) -> String: return l[0] if l.size() == 1 else ", ".join(l.slice(0, -1)) + " and " + str(l[-1]) if l.size() < 5 else "%s, %s and %d others" % [l[0], l[1], l.size() - 2]

const MADE := {"inner": "second_wall", "braces": "brace_gate", "block": "block_streets"} ## the rest are called on the slate what they are called in the week
var done := {} ## what is built -> how the book says that it is finished
func _cause(c: Dictionary, t0: int, t1: int) -> void: ## the line in the week's own book that says why. Only what your side heard of
	if done.is_empty(): for b: Dictionary in Assets.json("data/builds.json").builds: done[b.id] = b.done
	var best := {}
	if c.entry >= 0: best = _wrote(c.entry)
	elif c.has("made"): # the hands that made it, and they are named
		var t: String = done.get(MADE.get(c.made, c.made), "").replace("{place}", c.name); t = t.left(1).to_upper() + t.substr(1); for e: Dictionary in log_: if int(e.t) >= t0 and int(e.t) <= t1 and t != "" and str(e.say).begins_with(t): best = e
	if not c.has("how") and " is dead" in str(best.get("say", "")): # somebody died of the same thing. What brought it about is one step further back
		var v: Variant = week.w.read("explain", week.side, int(best.n)); best = {}; if v is String: for l: String in v.split("\n", false).slice(1): var q := l.substr(l.find(". ") + 2); if best.is_empty(): for e: Dictionary in log_: if e.say == q and int(e.weight) >= 4: best = e; break
	c.entry = int(best.get("n", -1)); c.why = str(best.get("say", ""))
	if c.has("made") and c.why != "" or c.line.ends_with(" is dead.") and c.why != "": c.line = c.why; c.why = ""
	elif c.line.ends_with(" is dead.") and c.get("how", "") != "": c.line = "%s: %s." % [c.line.trim_suffix("."), c.how]
func _wrote(n: int) -> Dictionary:
	for e: Dictionary in log_: if int(e.n) == n: return e
	return {}

# ---------------------------------------------------------------- where the camera stands. The same spot every morning
func _spots(part: Dictionary) -> void:
	var M: Dictionary = main.place.plan.meta; walk.week = then; var S := {}; part.roofs = {}; if part.home: walk._camp()
	else: walk._ground()
	if part.home: for k: String in walk.spots: var s: Array = walk.spots[k]; if not s.is_empty(): S[k] = (s[0] as Vector3) + Vector3(0, 1.1, 0)
	if not part.home:
		for b: Array in M.get("roofs", []): part.roofs[b[0]] = 1; S[b[0]] = Vector3((b[1] + b[3]) * 0.5, 3.1, (b[2] + b[4]) * 0.5)
		for i in 2: S[["gate_n", "gate_s"][i]] = Vector3(M.gates[i].x, 1.5, M.gates[i].z)
		for k: String in M.get("platforms", {}): var q: Array = M.platforms[k]; S[k] = Vector3(q[0], q[1] + 0.5, q[2])
		S.yard = walk.spots.yard[0] + Vector3(0, 0.6, 0); S.graves = Vector3(M.gates[1].x + 2.9, 0.4, M.gates[1].z - 3.6)
	part.spots = S; var v: Array = part.views
	if part.home:
		var mid := Vector3(0, 0.6, 3.0); var fire: Vector3 = S.camp_fire; var yard: Vector3 = S.camp_yard; var huts: Vector3 = S.camp_huts
		v.append(["The whole of your home", mid + Vector3(sin(-0.35) * 21.0, 16.5, -cos(-0.35) * 21.0), mid + Vector3(0, 0, -2.2), 48.0]); v.append(_clear("The fire everybody comes to", fire, 6.4, 1.9, [2.4, 1.2, 3.4, 0.2, 4.6, 5.6])); v.append(_clear("The shelters of the war camp", huts.lerp(yard, 0.4), 8.5, 2.2, [0.0, 0.8, -0.8, 3.1, 2.2, -2.2]))
	elif week.side == 0:
		var n: Dictionary = M.gates[0]; var s: Dictionary = M.gates[1]; var mid := Vector3(0, 0.6, (float(n.z) + float(s.z)) * 0.5); var r := absf(float(n.z) - mid.z) + 7.0; var w := -0.35; var N: Dictionary = M.nav.nodes; var c: Array = N.er0
		v.append(["The whole fort, from above the south wall", mid + Vector3(sin(w) * r, float(M.lamp[1]) + 10.5, -cos(w) * r), mid + Vector3(0, 0, -2.2), 48.0])
		v.append(_clear("Inside the north gate", Vector3(n.x, 1.3, n.z), 8.0, 1.9, [PI, PI - 0.16, PI + 0.16, PI - 0.4, PI + 0.4]))
		v.append(["On the north wall", Vector3(c[0], c[1] + 1.75, c[2] + 0.5), Vector3(n.x, c[1] - 0.6, n.z - 1.6), 56.0])
		for b: Array in M.roofs: if b[0] == "barrack_a": var x: float = (b[1] + b[3]) * 0.5; v.append(["Where your eight sleep", Vector3(x, 1.95, b[4] - 0.55), Vector3(x, 0.55, b[2] + 1.2), 68.0, "barrack_a"])
		v.append(_clear("The south gate, from the road", Vector3(s.x + 0.6, 1.4, s.z), 11.0, 0.7, [PI + 0.25, PI - 0.25, PI, PI + 0.5]))
	else:
		var n: Dictionary = M.gates[0]; var s: Dictionary = M.gates[1]
		v.append(_clear("The fort from the north, as your people saw it", Vector3(n.x, 2.6, n.z), 21.0, 0.2, [0.3, -0.3, 0.1, 0.5, -0.5])); v.append(_clear("The south road, as your people saw it", Vector3(s.x, 2.4, s.z), 19.0, 0.2, [PI - 0.35, PI + 0.35, PI, PI + 0.6]))
	for q: Array in v: # what can be seen from there
		_stand_at(q); var on := {}
		for id: String in S:
			if eye.is_position_behind(S[id]) or part.roofs.has(id) and q[1].y < 2.5: continue # no roof is seen from under the wall
			var u := eye.unproject_position(S[id]) / Vector2(booth.size); var l: float = q[1].distance_to(S[id]); if u.x < 0.05 or u.x > 0.95 or u.y < 0.06 or u.y > 0.80 or l > 45.0: continue
			if main.sim.ray(q[1], S[id]) * l < l - (3.2 if part.roofs.has(id) else 1.6): continue # something stands in the way
			on[id] = u
		if q.size() > 4: on[q[4]] = Vector2(0.5, 0.16) # you are standing in it, under its roof
		part.on.append(on)

func _clear(name_: String, to: Vector3, far: float, up: float, ways: Array) -> Array: ## the first of these directions from which nothing stands in the way
	var best: Array = []; var bl := -1.0
	for g: float in ways:
		var p := to + Vector3(sin(g) * far, up, cos(g) * far); var l: float = main.sim.ray(p, to) * p.distance_to(to); if l > bl + 0.8: bl = l; best = [name_, p, to, 52.0]
	return best
func _stand_at(v: Array) -> void: eye.fov = v[3]; eye.look_at_from_position(v[1], v[2]); main.tcam.global_transform = eye.global_transform; main.moods.follow(v[1])

# ---------------------------------------------------------------- taking the pictures. They are taken behind the one you are looking at
func _shoot(p: int) -> void:
	var part: Dictionary = parts[p]
	for k: int in part.days.size():
		var i: int = part.days[k]; await _lay(part, i, k == 0); if gone: return
		if k == 0: _spots(part); _plan(p)
		for v: int in part.views.size():
			if not spots.is_empty() and not v in spots: continue
			_stand_at(part.views[v]); main.place.quality(main.look.q); _air(part.views[v][1].y > 8.0); booth.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			for n in 9 if booth.use_taa else 3: await get_tree().process_frame; if gone: return
			if DisplayServer.get_name() == "headless": pics[_key(p, i, v)] = PlaceholderTexture2D.new(); continue # a machine with no screen has no pictures to take
			await RenderingServer.frame_post_draw; if gone: return
			pics[_key(p, i, v)] = ImageTexture.create_from_image(booth.get_texture().get_image())
		_air(false); booth.render_target_update_mode = SubViewport.UPDATE_DISABLED; if at < 0: step(0)

func _air(high: bool) -> void: ## from high up you look down through all the mist at once, and would see little else
	for i in main.moods.mist.size(): main.moods.mist[i].visible = main.moods.now.mist > 0.01 and not high
	main.moods.env.fog_density = main.moods.now.fog_density * (0.35 if high else 1.0)

func _lay(part: Dictionary, i: int, fresh: bool) -> void: ## the ground as it was that morning, with whoever was on it
	while mix < 1.0 and at >= 0: await get_tree().process_frame; if gone: return # never in the middle of a fade
	var ms := [Time.get_ticks_msec()]; then.back_to(i, week, part.home); if walk.on: walk.stop()
	if fresh: main._raise(part.home); main.place.quality(main.look.q)
	else: main.view.wipe(); main.place.anew()
	ms.append(Time.get_ticks_msec()); main.worn = true; main.men.clear(); main.place.dress(not then.scars.is_empty()); main.set_mood(facts[i].mood); main.rng.seed = 7; await get_tree().process_frame; if gone: return
	if part.home or week.side == 0:
		var up: Array = facts[i].folk.keys().filter(func(id: int) -> bool: return facts[i].folk[id].state in ["awake", "asleep"] and (facts[i].own if part.home else facts[i].at).has(facts[i].folk[id].at) and not facts[i].folk[id].at in ["houses", "brewhouse"]); var me := int(then.w.info().player)
		if not me in up and not up.is_empty(): then.w.set_player(up[0]) # only those who were really there
		if up.is_empty() or not walk.start(): _bare(part)
		walk.stop()
	else: _bare(part)
	if not part.home: _forced(facts[i])
	ms.append(Time.get_ticks_msec()); for n in 45: main.sim.advance(1.0 / 30.0, 1.0)
	ms.append(Time.get_ticks_msec()); main.sim.events(); var ns: Dictionary = main.sim.night_state(); main.place.burning(ns.get("flames", PackedVector3Array()), facts[i].at.hq.heldBy == "roman"); main.place.potted(ns.get("pots", [])); main.view.budget = 60; while true: # the skin of it, a little in every frame, so that nothing stops
		main.view.sync(0.0); await get_tree().process_frame; if gone: main.view.budget = 5; return
		if not main.view.views.keys().any(func(id: int) -> bool: return main.sim.alive(id) and main.sim.dirty_count(id) > 0): break
	main.view.budget = 5; ms.append(Time.get_ticks_msec()); if main.dev: print("   -- ms morning %d laid in " % i, range(4).map(func(k: int) -> int: return ms[k + 1] - ms[k]))

func _forced(f: Dictionary) -> void: ## a gate that broke in a fight you were not in is only a number in the week. It hangs open here, as it did for those who saw it
	main.view.sync(0.0); for g in 2:
		if f.at[["gate_n", "gate_s"][g]].whole >= 0.2 or main.sim.gate(g).get("hung", 0) < 2: continue
		var m: Dictionary = main.place.plan.meta.gates[g]; var in_ := Vector3(0, 0, -1 if g == 0 else 1)
		for o: int in main.view.views.keys():
			var q: Dictionary = main.sim.object(o); if q.alive and q.name == "gate" and absf(q.centre.x - m.x) < 2.5 and absf(q.centre.z - m.z) < 2.5: for y: float in [0.8, 1.9]: main.sim.smash(o, Vector3(lerpf(m.x, q.centre.x, 0.7), y, q.centre.z), in_, 9000.0)

func _bare(part: Dictionary) -> void: ## the ground with nobody on it: from outside you do not know who is up there
	var people := {"roster": Assets.text("data/fighters.json"), "names": Assets.text("data/names.json"), "styles": Assets.text("data/styles.json"), "model": func(n: String) -> int: return Assets.model(main.sim, main.place.models, n), "guests": JSON.stringify({"roman": [], "briton": []})}
	main.sim.night_start(main.place.text, Assets.text("data/siege.json"), main.place.ground, 7, {"side": 1 if part.home else 0, "day": 1, "romans": 0, "britons": 0, "moon": 0.9, "wet": main.moods.now.wet}, people, {"lantern": Assets.model(main.sim, main.place.models, "lantern"), "wall_stone": Assets.model(main.sim, main.place.models, "wall_stone")})
	main.sim.works_start(Assets.text("data/works.json"), then.scars.is_empty()); then.lay(main.sim, main.place)

func _plan(p: int) -> void: ## which spot for which morning: where most had changed
	var part: Dictionary = parts[p]; part.changes = {}; var sum := []; sum.resize(part.views.size()); sum.fill(0.0); var v := 0; var idle := 0; var d: Array = part.days
	for k: int in d.size():
		var l: Array = _differ(part, d[k - 1], d[k]) if k else []; part.changes[d[k]] = l; var best := -1; var bw := 0.0
		for x: int in part.views.size():
			var w := 0.0; for c: Dictionary in l: if part.on[x].has(c.place): w += c.weight * (0.8 if x == 0 else 1.0)
			sum[x] += w; if w > bw + (0.6 if best == v else 0.0): bw = w; best = x
		if k and best < 0: idle += 1; best = idle % part.views.size() # nothing to see: look somewhere you have not been
		if k and best != v: steps.append([p, d[k - 1], best, BRIEF])
		if k: v = best
		steps.append([p, d[k], v, HOLD])
	var top := 0; for x: int in sum.size(): if sum[x] > sum[top] * (1.5 if top == 0 else 1.0): top = x
	steps.append([p, d[0], top, HOLD, "The first morning"]); steps.append([p, d[-1], top, HOLD * 1.6, "The last"]) # the same spot, once more

static func _key(p: int, i: int, v: int) -> String: return "%d %d %d" % [p, i, v]

# ---------------------------------------------------------------- showing them
func step(n: int) -> void:
	if n >= steps.size(): held = true; _show(); return
	at = n; left = steps[n][3]; picked = _first(); _show()

func go_to(p: int, i: int, v: int) -> void: ## by hand: time holds until you let it go again
	if not pics.has(_key(p, i, v)): return
	held = true; picked = 0; var n := at; for k: int in steps.size(): if steps[k][0] == p and steps[k][1] == i and steps[k][3] == HOLD and steps[k].size() < 5: n = k
	at = n; steps[n] = steps[n].duplicate(); steps[n][2] = v; picked = _first(); _show()

func _first() -> int: ## when you stop, begin with a change that can be seen from here
	var s: Array = steps[at]; var l: Array = parts[s[0]].changes[s[1]]; for i in mini(l.size(), 6): if parts[s[0]].on[s[2]].has(l[i].place): return i
	return 0

func _show() -> void:
	var s: Array = steps[at]; var t: Texture2D = pics.get(_key(s[0], s[1], s[2])); if t and now.texture != t: old.texture = now.texture; now.texture = t; mix = 0.0; now.modulate.a = 0.0
	var part: Dictionary = parts[s[0]]; var f: Dictionary = facts[s[1]]; var o := {}; for k: String in ["rain", "wind", "birds"]: o[k] = main.moods.all[f.mood].sound[k]
	main.sfx.mood_mix.merge(o, true); marks.n = facts.size(); marks.lit = s[1]; marks.queue_redraw()
	var l: Array = part.changes[s[1]]; if s.size() < 5 and s[3] == BRIEF and not held: l = []
	if s.size() > 4 and not held: l = l.filter(func(c: Dictionary) -> bool: return c.has("head"))
	_say(("%s.  %s" % [s[4], _day(f)]) if s.size() > 4 else _day(f), part.views[s[2]][0], l)

func _day(f: Dictionary) -> String:
	if f.end: return "Sunrise after the eighth night" if f.t >= 192 else "First light after it ended" if f.has("dark") else "Day %d, when it ended" % (f.t / 24 + 1)
	return "Day %d" % (f.t / 24 + 1) if f.t % 24 < 3 else "Day %d, after the fight" % (f.t / 24 + 1)

func _word(t: String, s: int, c: Color, f: Font = null) -> Label: var l := Label.new(); l.text = t; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; main.ui._type(l, f if f else main.ui.body_font, s, c); lines.add_child(l); return l

func _say(head: String, where: String, l: Array) -> void:
	for c in lines.get_children() + bar.get_children(): c.get_parent().remove_child(c); if c != marks: c.queue_free()
	day_l.text = head; where_l.text = where; mark.to = Vector2(-1, -1); if at < 0: return
	var s: Array = steps[at]; var part: Dictionary = parts[s[0]]; var on: Dictionary = part.on[s[2]]
	low.anchor_top = -0.3 if held else 0.45
	if not held:
		var here := l.filter(func(c: Dictionary) -> bool: return on.has(c.place)); var show_ := (l.filter(func(c: Dictionary) -> bool: return c.has("head")) + here if not here.is_empty() else l).slice(0, 2)
		for c: Dictionary in show_: _word(c.line, 27, BONE); if c == show_[0] and c.why != "" and _new(c): _word(c.why, 22, DIM)
		if l.is_empty() and s[3] != BRIEF and s.size() < 5: _word(("This is how it was when you came." if facts[s[1]].t < 24 else "The mornings before this were not kept.") if s[1] == part.days[0] else "Nothing has changed here." if part.home or week.side == 0 else "It looks the same from here.", 24, DIM)
	else:
		if l.is_empty(): _word("There is nothing before this to compare it with." if s[1] == part.days[0] else "Nothing had changed since the sunrise before.", 24, DIM)
		picked = clampi(picked, 0, maxi(0, l.size() - 1))
		for i in mini(l.size(), 6):
			var c: Dictionary = l[i]; var b := _press(c.line + ("" if on.has(c.place) or c.place == "" else "  (from another spot)"), func() -> void: _pick(i), 25); b.modulate.a = 1.0 if i == picked else 0.66; if i == picked: b.add_theme_color_override("font_color", FLAME)
			lines.add_child(b); if i != picked: continue
			if on.has(c.place): mark.to = _on_glass(on[c.place])
			var chain := _chain(c); for k in chain.size(): var w := _word(chain[k], 21, BONE if k == 0 else DIM); var e := StyleBoxEmpty.new(); e.content_margin_left = 30 + k * 18; w.add_theme_stylebox_override("normal", e)
	mark.queue_redraw(); bar.add_child(marks)
	for q: Array in [["Go on" if held else "Hold it here", toggle], ["Day before", turn.bind(-1)], ["Day after", turn.bind(1)], ["Another spot", move.bind(1)], ["Enough", func() -> void: closed.emit()]]: bar.add_child(_press(q[0], q[1], 24))
	var h := Label.new(); main.ui._type(h, main.ui.body_font, 18, DIM); h.text = "Space   left, right   up, down%s   Esc" % ("   Tab: what else changed" if held and l.size() > 1 else ""); h.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; bar.add_child(h)

func _new(c: Dictionary) -> bool: var w: String = c.why.to_lower().trim_suffix("."); var l: String = c.line.to_lower().trim_suffix("."); return w != l
func _chain(c: Dictionary) -> Array: ## what caused it, and what caused that. In plain words when the book is silent
	if c.has("tell"): return [c.tell] if c.tell != "" else []
	if c.entry < 0: return ["Nobody wrote down why."] if c.of != "" else []
	var v: Variant = week.w.read("explain", week.side, c.entry); var r: Array = []; if not v is String: return [c.why]
	for l: String in v.split("\n", false): r.append(l.strip_edges().trim_prefix("because: ")); if r.size() == 4: break
	for i in r.size(): r[i] = ("Because: " if i else "") + r[i].left(1).to_upper() + r[i].substr(1)
	return r

func _on_glass(u: Vector2) -> Vector2: ## the pictures cover the glass, so a little of them may lie outside it
	var a := Vector2(booth.size); var g := root.size; var k := maxf(g.x / a.x, g.y / a.y); return ((u - Vector2(0.5, 0.5)) * a * k + g * 0.5) / g

func _press(t: String, act: Callable, s: int) -> Button:
	var b := Button.new(); b.text = t; b.flat = true; b.focus_mode = Control.FOCUS_NONE; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; main.ui._type(b, main.ui.body_font, s, BONE); b.add_theme_color_override("font_hover_color", FLAME); b.pressed.connect(act)
	for n: String in ["normal", "hover", "pressed", "focus"]: var e := StyleBoxEmpty.new(); e.content_margin_right = 14; b.add_theme_stylebox_override(n, e)
	return b

func toggle() -> void: ## stop on it, or go on
	if at < 0: return
	held = not held; if not held and at >= steps.size() - 1: step(0); return
	if not held: left = minf(left, 1.0)
	_show()
func turn(d: int) -> void:
	if at < 0: return
	var s: Array = steps[at]; var l: Array = parts[s[0]].days; var k := l.find(s[1]) + d
	if k >= 0 and k < l.size(): go_to(s[0], l[k], s[2])
	elif parts.size() > 1: var o := 1 - int(s[0]); if (d > 0) == (o == 1) and not parts[o].views.is_empty(): go_to(o, parts[o].days[0 if d > 0 else -1], 0)
func move(d: int) -> void: if at >= 0: var s: Array = steps[at]; go_to(s[0], s[1], posmod(s[2] + d, parts[s[0]].views.size()))
func _pick(i: int) -> void: ## the lamp on one of the changes. If it cannot be seen from here, go where it can
	var s: Array = steps[at]; var part: Dictionary = parts[s[0]]; var l: Array = part.changes[s[1]]; if l.is_empty(): return
	picked = posmod(i, mini(l.size(), 6)); var c: Dictionary = l[picked]; if not part.on[s[2]].has(c.place): for v: int in part.views.size(): if part.on[v].has(c.place): var k := picked; go_to(s[0], s[1], v); picked = k; break
	_show()

func _process(d: float) -> void:
	mix = minf(1.0, mix + d / FADE); now.modulate.a = smoothstep(0.0, 1.0, mix); if at < 0 or held: return
	left -= minf(d, 0.1); if left <= 0.0 and (at + 1 >= steps.size() or pics.has(_key(steps[at + 1][0], steps[at + 1][1], steps[at + 1][2]))): 
		if at + 1 >= steps.size() and parts.any(func(p: Dictionary) -> bool: return p.views.is_empty()): return # the next ground is still being laid
		step(at + 1)

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventJoypadButton) or not e.is_pressed() or e.is_echo(): return
	var k: int = (e.physical_keycode if e.physical_keycode else e.keycode) if e is InputEventKey else -1; var j: int = e.button_index if e is InputEventJoypadButton else -1; var used := true
	if k == KEY_ESCAPE or j == JOY_BUTTON_B: closed.emit()
	elif k == KEY_SPACE or k == KEY_ENTER or j == JOY_BUTTON_A: toggle()
	elif k == KEY_LEFT or k == KEY_A or j == JOY_BUTTON_DPAD_LEFT: turn(-1)
	elif k == KEY_RIGHT or k == KEY_D or j == JOY_BUTTON_DPAD_RIGHT: turn(1)
	elif k == KEY_UP or k == KEY_W or j == JOY_BUTTON_DPAD_UP: move(-1)
	elif k == KEY_DOWN or k == KEY_S or j == JOY_BUTTON_DPAD_DOWN: move(1)
	elif (k == KEY_TAB or j == JOY_BUTTON_X) and at >= 0:
		if held: _pick(picked + 1)
		else: toggle()
	else: used = false
	if used: get_viewport().set_input_as_handled()
