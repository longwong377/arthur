class_name WeekRun
extends RefCounted
## Eight days being lived (sections 3 and 4). The week decides who is where and what they want; when a fight comes to
## the fort and you are in it, the same people meet in the real yard, and what happens to their bodies there is what happened.

const FILES := ["names", "traits", "places", "goods", "clans", "jobs", "builds", "plans", "week", "events"]
const PATH := "user://eight_days.json"
const ROOMS := [22, 30, 40, 60, 90] ## how many can stand in the yard at once. Everyone else comes as others fall (6.10, 21.1)
static func room() -> int: ## as many as this machine has the hands for, unless the player says otherwise
	var n := int(Settings.data.field); if n > 0: return n
	var c := OS.get_processor_count(); return 22 if c < 4 else 30 if c < 6 else 40 if c < 8 else 60
static func field(romans: int, britons: int) -> Array: ## shared out as the numbers are: three times as many must count for something (the same sum as native/tests/match.inl)
	var n := room(); var b := clampi(roundi(n * britons / maxf(1.0, britons + romans)), n / 2, int(n * 0.7)); return [n - b, b]

var w := LampWeek.new()
var side := 0
var rank := 2
var fight := {}
var here := {} ## name in the yard -> person in the week
var ways := {} ## person -> how you fought while they were you (11.1). Whoever takes them over, you or the game, has it from here
var looks := {} ## person -> which of the cast they are, so that nobody changes face overnight
var scars := PackedByteArray() ## what the ground has been through (7.6), as the simulation wrote it down
var graves: Array = [] ## whose graves have been dug, in the order they were
var site := {} ## the seed and the kind of place that was asked for: the ground is made again from these
var other := {} ## the same for the ground you are not on: the fort, or the home across the valley
var on_home := false ## which of the two scars and graves belong to now
var laid := false ## the ground now standing is this week's, with everything on it that should be
var path := PATH ## where this game is written down
var sealed := false ## it is over, and written down as it ended. Nothing changes it any more: whoever goes on from here goes on in a book of their own (3.5, 21.2)
var mend := 0.0 ## months have gone by since anybody stood here: how much of what was broken is built up again when the ground is laid
var before: Array = [] ## the ground of forts that burned down before this one was built, with everything on them
var plots: Array = [] ## where each of them lies: two numbers a grave. Nobody is dug up to make room
var dug: Array = [] ## those dug on the ground as it stands now
var lapse: Array = [] ## how the place stood at every sunrise, and at the end: what the time-lapse is made of (7.6, 21.2)
var who_now := {} ## body -> person on the ground as it is now, while somebody walks it
var _ground: Place
var _sim: LampWorld

func open() -> String:
	var texts := {}; for f: String in FILES: texts[f] = Assets.text("data/%s.json" % f)
	var more: Variant = JSON.parse_string(texts.events); if more is Dictionary: for f: String in more.get("more", []): texts[f] = Assets.text("data/%s.json" % f)
	return "" if w.load(texts) else "The week's data could not be read."

func begin(seed_: int, s: int, r: int, extra := {}) -> void:
	side = s; rank = r; var d := {"seed": str(seed_), "side": s, "rank": r}; d.merge(extra, true); w.begin(JSON.stringify(d)); w.by_hand(1)

func when() -> int: var i: Dictionary = w.info(); return int(i.ago) + int(i.hour) ## hours since the first morning this place ever had. Things that lie about know their age by it
func save() -> bool:
	if sealed: return true
	mark(); var was := on_home; turn_to(false); var o := _written(); var h := other.duplicate(); turn_to(was)
	o.merge({"side": side, "rank": rank, "week": w.save(), "looks": looks, "ways": ways, "site": site, "stood": stood, "home": _pack(h), "mend": mend, "before": before, "lapse": lapse}); if not _put(path, o): return false
	_note(path, w.over()); return true
static func _put(at: String, d: Dictionary) -> bool: ## written beside the old one first, so that a crash or a power cut halfway never costs anybody their week
	var f := FileAccess.open(at + ".new", FileAccess.WRITE); if not f: return false
	f.store_string(JSON.stringify(d)); var ok := f.get_error() == OK; f.close(); return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(at + ".new"), ProjectSettings.globalize_path(at)) == OK
func _written() -> Dictionary: return _pack({"scars": scars, "graves": graves, "plots": plots})
static func _pack(d: Dictionary) -> Dictionary: var b: PackedByteArray = d.get("scars", PackedByteArray()); return {"graves": d.get("graves", []), "plots": d.get("plots", []), "scars": Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_ZSTD)) if b.size() else "", "scars_size": b.size()}
static func _unpack(d: Dictionary) -> Dictionary: return {"plots": d.get("plots", []), "graves": d.get("graves", []).map(func(x: Variant) -> int: return int(x)), "scars": Marshalls.base64_to_raw(d.scars).decompress(int(d.scars_size), FileAccess.COMPRESSION_ZSTD) if String(d.get("scars", "")) != "" else PackedByteArray()}
func turn_to(home: bool) -> void: ## the other ground's scars and graves come to hand
	if home == on_home: return
	on_home = home; var o := {"scars": scars, "graves": graves, "plots": plots}; scars = other.get("scars", PackedByteArray()); graves = other.get("graves", []); plots = other.get("plots", []); other = o
func home_kind() -> String: return "home:" + str(site.get("home_kind", w.info().kind))
func home_seed() -> int: return int(site.get("home_seed", site.seed)) ## their home stays where it is when Rome builds another fort

# ---------------------------------------------------------------- the Chronicle: every eight days ever lived, each as it ended (3.5, 14.6)
const INDEX := "user://chronicle.json"
const ENDED := "user://ended"
static func chronicle() -> Dictionary: ## file -> what there is to say about it, without opening it
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX)) if FileAccess.file_exists(INDEX) else {}; var r: Dictionary = d if d is Dictionary else {}
	for k: String in r.keys(): if not FileAccess.file_exists(k): r.erase(k)
	if FileAccess.file_exists(PATH) and not r.has(PATH): r[PATH] = {"title": "Your eight days", "over": false, "at": FileAccess.get_modified_time(PATH)}
	return r
static func open_books() -> Array: var c := chronicle(); var l: Array = c.keys().filter(func(k: String) -> bool: return not c[k].over); l.sort_custom(func(a: String, b: String) -> bool: return c[a].at > c[b].at); return l ## weeks still being lived, the latest first
static func closed_books() -> Array: var c := chronicle(); var l: Array = c.keys().filter(func(k: String) -> bool: return c[k].over); l.sort_custom(func(a: String, b: String) -> bool: return c[a].at > c[b].at); return l
static func new_book() -> String: ## a week that is not finished is never written over
	if not FileAccess.file_exists(PATH): return PATH
	var n := 2; while FileAccess.file_exists("user://eight_days_%d.json" % n): n += 1
	return "user://eight_days_%d.json" % n
func _note(p: String, over: bool) -> void:
	var i: Dictionary = w.info(); var me: Variant = w.read("person", side, int(i.player)); var c := chronicle(); var had: Dictionary = c.get(p, {})
	c[p] = {"title": i.title, "over": over, "at": maxf(Time.get_unix_time_from_system(), float(had.get("at", 0))), "side": side, "day": i.day, "you": me.get("name", "") if me is Dictionary else "", "roman": i.roman, "briton": i.briton, "end": i.end, "season": i.seasonId, "year": i.year, "runs": i.runs, "left": had.get("left", false)}
	_put(INDEX, c)
func seal() -> void: ## it is over. It goes into the Chronicle, and the page it was written on is free again
	if sealed or not w.over(): return
	save(); DirAccess.make_dir_recursive_absolute(ENDED); var n := 1; while FileAccess.file_exists("%s/%d.json" % [ENDED, n]): n += 1
	var to := "%s/%d.json" % [ENDED, n]; if DirAccess.rename_absolute(path, to) != OK: push_error("the week could not be put away"); return
	_note(to, true); path = to; sealed = true
func has_left() -> bool: return chronicle().get(path, {}).get("left", false)
func leave_for_good() -> void: ## you walk out with the wounded, and the fort remembers you
	var c := chronicle(); if c.has(path): c[path].left = true; _put(INDEX, c)
func onward(setup: Dictionary, how: Dictionary) -> String: ## eight more days in the same place, in a book of their own (3.5)
	var burned: bool = int(w.info().briton) > 0; var fell := _fell(); how.gone = has_left(); var was := side; var hk := home_kind().trim_prefix("home:"); var bad := w.onward(JSON.stringify(setup), how); if bad != "": return bad
	turn_to(false); side = int(setup.get("side", was)); rank = int(setup.get("rank", rank)); var i: Dictionary = w.info(); path = new_book(); sealed = false; fight = {}; here = {}; laid = false; mend = {"weeks": 0.55, "season": 0.85}.get(how.get("wait", "season"), 1.0)
	if burned: # another fort. The burned one stays a ruin, with everything that is on it
		before.append(_written().merged({"site": site.duplicate(), "stood": stood}).merged(fell)); scars = PackedByteArray(); graves = []; plots = []; stood = {}; mend = 0.0
		site = {"seed": int(i.ground), "kind": str(i.kind), "home_seed": home_seed(), "home_kind": hk}
	lapse = []; w.by_hand(1); return "" # the days before this are kept in the book they belong to

func _fell() -> Dictionary: ## how it was left on the last day: who lies there, what was still standing, and when that was
	var at := _spots(); var whole := {}; for k: String in at: whole[k] = snappedf(float(at[k].whole), 0.01)
	var names := {}; for p: Dictionary in w.read("fallen", 0): names[str(int(p.id))] = {"name": p.name, "end": p.end, "side": int(p.side), "buried": int(p.buried)}
	return {"whole": whole, "fell": names, "when": when(), "said": str(w.info().title)}

func lay_ruin(sim: LampWorld, place: Place, b: Dictionary) -> Dictionary: ## the fort that burned, as it was left (3.5: "A burned fort stays a ruin until someone rebuilds it"). It is not this week's ground, so nothing of this week is on it
	var u := _unpack(b); var whole: Dictionary = b.get("whole", {}); var fell: Dictionary = b.get("fell", {}); var late: bool = when() - int(b.get("when", -99999)) > 24 * 60; var lying := PackedInt32Array(); var under := 0; var old := 0
	for id: String in fell:
		if int(fell[id].buried) == 0: under += 1; if not late: lying.append(int(id))
	for i in 2: if float(whole.get(["gate_n", "gate_s"][i], 0.0)) < 0.5: old |= 1 << i
	var r := {"ok": true, "things": 0, "dead": 0}
	if u.scars.size(): r = sim.scars_lay(place.ground, u.scars, when(), lying, old, func(n: String) -> int: return Assets.model(sim, place.models, n)); if not r.ok: push_error("the scars of the old fort could not be read back")
	for i in 2: if old >> i & 1: sim.gate_fit(i, 0.0)
	var k := 0
	for q: Array in place.plan.meta.get("roofs", []): k += 1; sim.roof(place.ground, q, straw(float(whole.get(q[0], 0.2))), int(place.plan.meta.seed) * 31 + k)
	var mine := [graves, plots, dug]; graves = u.graves; plots = u.plots.duplicate(); var dead: Array = [] # mounds for those who were buried and never had one dug, because nobody stood there
	for id: String in fell: dead.append({"id": int(id), "side": fell[id].side, "buried": fell[id].buried})
	_bury(sim, place, dead); r.under = under if late else 0; r.plots = plots; r.graves = dug; r.fell = fell; graves = mine[0]; plots = mine[1]; dug = mine[2]; return r

func saved() -> bool: return FileAccess.file_exists(PATH)
func restore() -> bool:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)); if not d is Dictionary or not w.restore(d.get("week", "")): return false
	side = int(d.side); rank = int(d.rank); looks = d.get("looks", {}); ways = d.get("ways", {}); site = d.get("site", {}); if site.is_empty(): site = {"seed": w.info().seed, "kind": w.info().kind}
	site.seed = int(site.seed); var u := _unpack(d); scars = u.scars; graves = u.graves; plots = u.plots; other = _unpack(d.get("home", {})); on_home = false; stood = d.get("stood", {}); mend = float(d.get("mend", 0.0)); before = d.get("before", []); lapse = d.get("lapse", []); sealed = path.begins_with(ENDED); w.by_hand(1); return true

func remember(sim: LampWorld) -> void: ## a person looks the same tomorrow
	for i: int in sim.men(): var q := sim.night_who(i); if q.has("who") and here.has(q.name): looks[str(here[q.name])] = q.who; sim.way_in(i, str(ways.get(str(here[q.name]), "")))
func noted(sim: LampWorld) -> void: ## and what was seen of you is kept
	for i: int in sim.men(): var t: String = sim.way_out(i); var n: String = sim.man(i).name; if t != "" and here.has(n): ways[str(here[n])] = t

func at_home(f: Dictionary) -> bool: ## Rome in the Britons' own camp (4.1)
	return int(f.attacker) == 0 and not f.get("met", false) and f.zones.any(func(z: Dictionary) -> bool: return String(place_id(int(z.place))).begins_with("camp_"))
func in_flesh(f: Dictionary) -> bool: return at_fort(f) or at_home(f)
var _ids: Array = []
func place_id(i: int) -> String:
	if _ids.is_empty(): _ids = Assets.json("data/places.json").places.map(func(p: Dictionary) -> String: return p.id)
	return _ids[i] if i >= 0 and i < _ids.size() else ""
func errand(f: Dictionary) -> Dictionary: ## what they came for, in words the night understands. The numbers are those of the quick reckoning
	var p: Dictionary = f.parties[0]; var aims := {1: "open", 2: "burn", 3: "steal", 6: "kill", 8: "free"}; var r := {"aim": aims.get(int(p.aim), "burn"), "target": "", "places": [], "say": String(f.what), "rush": not f.get("raid", false)}
	if r.rush: r.aim = "burn"; r.places = ["camp_yard", "camp_huts", "camp_store"]
	else: r.places = [place_id(int(f.zones[int(p.goal)].place)) if int(p.goal) >= 0 else "camp_yard"]
	for m: Dictionary in f.men: if int(m.id) == int(p.target): r.target = m.name
	return r

func at_fort(f: Dictionary) -> bool: ## the only ground built so far that can be fought over in the flesh
	return int(f.attacker) == 1 and not f.get("met", false) and f.zones.any(func(z: Dictionary) -> bool: return int(z.place) == 7)

func to_night(f: Dictionary) -> Dictionary: ## who stands in the yard: you, then whoever leads, then those beside you, then the best
	fight = f; here = {}; var me: int = w.info().player; var mine := -1
	for m: Dictionary in f.men: if int(m.id) == me: mine = int(m.band)
	var storm := {}; for p: Dictionary in f.parties: for i: Variant in p.who: storm[int(i)] = true
	var r := {"names": [[], []], "skill": [0.0, 0.0], "people": [[], []], "brk": f.get("brk", 0.45)}
	if at_home(f): r.raid = errand(f)
	for s in 2:
		var l: Array = f.men.filter(func(m: Dictionary) -> bool: return int(m.side) == s and not m.get("civil", false) and (s != int(f.attacker) or storm.has(int(m.id))))
		var worth := func(m: Dictionary) -> float: return (100.0 if int(m.id) == me else 0.0) + (50.0 if String(m.name) == String(r.get("raid", {}).get("target", "")) else 0.0) + (8.0 if m.get("officer", false) else 0.0) + (4.0 if int(m.band) == mine and s == side else 0.0) + float(m.skill)
		l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return worth.call(a) > worth.call(b))
		for m: Dictionary in l:
			m = m.duplicate(); var n: String = m.name
			while here.has(n): n += " the younger"
			m.name = n; if looks.has(str(int(m.id))): m.who = looks[str(int(m.id))]
			if ways.has(str(int(m.id))): m.ways = ways[str(int(m.id))]
			here[n] = int(m.id); r.names[s].append(n); r.people[s].append(m); r.skill[s] += float(m.skill)
		r.skill[s] = r.skill[s] / maxf(1.0, r.names[s].size())
	return r

func from_night(sim: LampWorld, ns: Dictionary, ground: Place = null) -> Dictionary: ## the fates of the people you saw come from their bodies; those farther off, from the quick reckoning
	var o: Dictionary = JSON.parse_string(w.quick()); var by := {}; for x: Dictionary in o.fates: by[int(x.id)] = x
	var name_id := {}; var bodies := {}
	for i: int in sim.men(): var m := sim.man(i); bodies[i] = m; name_id[i] = here.get(m.name, -1)
	for i: int in bodies:
		var m: Dictionary = bodies[i]; var id: int = name_id[i]; if id < 0: continue
		var x: Dictionary = {"id": id, "what": 0, "by": name_id.get(int(m.killer), -1), "zone": by[id].zone if by.has(id) else 0, "minute": int(float(ns.t) / 4.0), "how": "", "hurts": [], "killed": [], "spent": 0.6}
		if String(m.cause) == "ran": x.what = (0 if ns.raid.done else 4) if ns.has("raid") else 5 if int(m.side) == 0 else 4 # ours hide till morning, theirs go home
		elif m.dead: x.what = 2; x.how = String(m.cause)
		else:
			_hurts(m, x)
		by[id] = x
	var seen := {}; for i: int in name_id: seen[int(name_id[i])] = true
	var called := {}; for n: String in here: called[here[n]] = true
	for x: Dictionary in o.fates: # those who never had to come are well, and nobody else was hurt by someone you were looking at
		if not seen.has(int(x.id)) and (seen.has(int(x.by)) or called.has(int(x.by)) or called.has(int(x.id)) or (fight.get("raid", false) if ns.has("raid") else int(ns.result) == 1)): by[int(x.id)] = {"id": x.id, "what": 0, "by": -1, "zone": x.zone, "minute": x.minute, "how": "", "hurts": [], "killed": [], "spent": x.spent}
	for i: int in bodies: if bodies[i].dead and String(bodies[i].cause) != "ran" and name_id.get(int(bodies[i].killer), -1) >= 0 and by.has(name_id[int(bodies[i].killer)]): by[name_id[int(bodies[i].killer)]].killed.append(name_id[i])
	o.fates = by.values(); o.alarm = ns.alarm; o.took = int(ns.result) == 2 and not fight.get("raid", false); o.done = int(ns.result) == 2; o.end = "taken" if o.took else "it was done" if o.done else "beaten off"; var held := []
	for z: Dictionary in fight.zones: held.append(1 if o.took and int(z.kind) != 0 else z.held)
	if ns.has("raid"): _came_for(o, ns.raid); return o
	var ids: Array = Assets.json("data/places.json").places.map(func(p: Dictionary) -> String: return p.id); var at := _spots()
	o.broke = o.broke.filter(func(b: Dictionary) -> bool: return o.done and not b.what in ["gate", "wall", "fire"]) # the doors, the walls and the roofs are what you saw happen to them
	for i in 2: var g := sim.gate(i); if not g.is_empty() and (int(g.hung) < 2 or (not g.barred and g.bar <= 0.0)): o.broke.append({"place": ids.find(["gate_n", "gate_s"][i]), "by": -1, "minute": 0, "what": "gate", "much": 1.0})
	if ground:
		for b: Array in ground.plan.meta.get("roofs", []):
			var now := sim.roof(ground.ground, b, -1.0, 0); if at.has(b[0]) and now < straw(float(at[b[0]].whole)) - 0.04: o.broke.append({"place": ids.find(b[0]), "by": -1, "minute": 0, "what": "roof", "much": now * 0.85})
	_stood(sim, o, ids)
	o.held = held; o.beats = [{"m": int(float(ns.t) / 4.0), "w": 4, "who": -1, "say": String(ns.why)}]
	return o

func _hurts(m: Dictionary, x: Dictionary) -> void: ## what a body has been through, in the week's words
	var parts := [[3, 0], [4, 4], [7, 5], [6, 6], [9, 7], [10, 8], [13, 9]]; var fn: PackedFloat32Array = m.func
	for p: Array in parts: if p[0] < fn.size() and fn[p[0]] < 0.75: x.hurts.append({"part": p[1], "kind": 0, "deep": clampf(1.0 - fn[p[0]], 0.1, 0.8)})
	if m.blood < 0.8 and x.hurts.is_empty(): x.hurts.append({"part": 2, "kind": 0, "deep": clampf(1.0 - m.blood, 0.1, 0.7)})
	if m.lame or not x.hurts.is_empty(): x.what = 1

func from_open(sim: LampWorld, ns: Dictionary) -> Dictionary: ## a fight in the open, among people who were there already: everybody's fate is what became of the body you saw
	var o: Dictionary = JSON.parse_string(w.quick()); var q := {}; for x: Dictionary in o.fates: q[int(x.id)] = x
	var body := {}; var id_of := {}; var there := 0; for i: int in sim.men(): var m := sim.man(i); if here.has(m.name): body[int(here[m.name])] = m; id_of[i] = int(here[m.name])
	var op: Dictionary = ns.open; var led := {}; for l: Array in op.led: led[id_of.get(int(l[0]), -1)] = id_of.get(int(l[1]), -1)
	var att := int(fight.attacker); var held_ := int(ns.result) == 1; var by := {}; var minute := int(float(ns.t) / 4.0)
	for m: Dictionary in fight.men: if int(m.side) == 1 and body.has(int(m.id)): var b: Dictionary = body[int(m.id)]; if not b.dead and not b.lame and b.cause != "ran": there += 1
	for m: Dictionary in fight.men:
		var id := int(m.id); var x: Dictionary = {"id": id, "what": 0, "by": -1, "zone": 1, "minute": minute, "how": "", "hurts": [], "killed": [], "spent": 0.5}; by[id] = x
		if not body.has(id): if op.left and q.has(id): by[id] = q[id]
		if not body.has(id): continue
		var b: Dictionary = body[id]; x.by = id_of.get(int(b.killer), -1); var ran := String(b.cause) == "ran"
		if led.has(id) and not b.dead or led.has(id) and ran: x.what = 3; x.by = led[id]; x.how = "led away with a rope on"; continue
		if b.dead and not ran: x.what = 2; x.how = String(b.cause); continue
		_hurts(b, x)
		if ran: x.what = 5 if m.get("civil", false) and int(m.side) == 0 else 4 if (int(m.side) == 0 or held_) else x.what
		elif b.lame and (held_ and int(m.side) == 1 or not held_ and there > 0 and int(m.side) == 0 and not m.get("civil", false)): x.what = 3 # left lying, among the others
	for i: int in id_of: var k: int = id_of.get(int(sim.man(i).killer), -1); if sim.man(i).dead and String(sim.man(i).cause) != "ran" and by.has(k): by[k].killed.append(id_of[i])
	o.fates = by.values(); o.alarm = true; o.took = held_ == (att == 0); o.done = o.took; o.end = "taken" if o.took else "beaten off"; o.held = [att, att if o.took else 1 - att]; o.beats = [{"m": minute, "w": 3, "who": -1, "say": String(ns.why)}]; o.broke = []
	if String(fight.get("trick", "")) == "sack": var n: int = fight.men.filter(func(m: Dictionary) -> bool: return int(m.side) == 1).size(); o.broke.append({"place": -1, "by": -1, "minute": minute, "what": "sack", "much": 0.6 if op.left and not held_ else clampf(0.9 * float(op.laden) / maxf(1.0, n * 0.6), 0.0, 0.9)})
	return o
func finish_open(sim: LampWorld, ns: Dictionary) -> String: noted(sim); var r := w.settle(JSON.stringify(from_open(sim, ns))); fight = {}; return r

func _came_for(o: Dictionary, r: Dictionary) -> void: ## what they did to the camp is what you saw them do
	var rush: bool = not fight.get("raid", false); o.done = r.done; o.took = r.done and rush; o.end = "taken" if o.took else "it was done" if r.done else "beaten off"; o.broke = []; o.held = []
	var what := {"burn": "fire", "steal": "store", "free": "free"}.get(errand(fight).aim, "") as String
	for g: Dictionary in r.goals: if g.done and what != "": place_id(0); o.broke.append({"place": _ids.find(g.place), "by": -1, "minute": 0, "what": what, "much": maxf(0.6, float(g.much)) if what != "fire" else 0.6})
	for z: Dictionary in fight.zones: o.held.append(z.held)

func finish(sim: LampWorld, ns: Dictionary, place: Place) -> String:
	var who := {}; for i: int in sim.men(): who[i] = here.get(sim.man(i).name, -1)
	noted(sim); var told := JSON.stringify(from_night(sim, ns, place)); keep(sim, place, who); var r := w.settle(told); fight = {}; return r

func mood() -> String: ## the hour, the season and the weather, as one of the skies we have
	var i: Dictionary = w.info(); var h: int = i.clock; var wet: float = i.rain; var cold: bool = float(i.temp) < 2.0
	if i.dark: return "storm_night" if wet > 0.25 or float(i.fog) > 0.5 else "moon_night"
	if float(i.snow) > 0.25: return "snow_day"
	if wet > 0.25: return "rain_day"
	if h < 9: return "frost_dawn" if cold else "mist_morning"
	if h >= 17 or (int(i.season) == 0 and h >= 15): return "gold_evening" if float(i.wind) < 0.6 else "ember_dusk"
	if float(i.fog) > 0.35: return "mist_morning"
	if cold: return "winter_noon"
	return "summer_noon" if int(i.season) == 2 or (h * 7 + int(i.day) * 3) % 5 < 2 else "grey_day"

# ---------------------------------------------------------------- the place remembers (7.6)
func _spots() -> Dictionary: ## place in the fort -> how it stands
	var r := {}; var l: Variant = w.read("places", 0)
	if l is Array: for p: Dictionary in l: r[p.id] = p
	return r

static func straw(whole: float) -> float: return clampf(whole / 0.85, 0.0, 1.0) ## how much of a roof you can see when the week calls it this whole

func keep(sim: LampWorld, place: Place, who: Dictionary) -> void: ## who: body -> person. Called whenever you leave the ground
	if not laid: return
	laid = false; who_now = {}; sim.works_dusk_off()
	scars = sim.scars_keep(place.ground, when(), who); graves = dug.duplicate(); if not place.plan.meta.has("home"): stood = built.duplicate()

func lay(sim: LampWorld, place: Place) -> Dictionary: ## called when the ground has been raised again from its seed, with the gates hung and the timber shop open
	_sim = sim; _ground = place; if place.plan.meta.has("home"): return _lay_home(sim, place)
	laid = true; var at := _spots(); var fallen: Array = w.read("fallen", 0); var lying := PackedInt32Array(); for p: Dictionary in fallen: if not p.buried: lying.append(int(p.id))
	var old := 0; for i in 2: if float(at[["gate_n", "gate_s"][i]].whole) < 0.5: old |= 1 << i
	var r := {}
	if scars.size(): r = sim.scars_lay(place.ground, scars, when(), lying, old, func(n: String) -> int: return Assets.model(sim, place.models, n)); if not r.ok: push_error("the scars of this place could not be read back")
	if mend > 0.0: sim.place_mend(place.ground, mend, int(w.info().runs)); mend = 0.0
	for i in 2: var g: Dictionary = at[["gate_n", "gate_s"][i]]; sim.gate_fit(i, minf(float(g.whole) * 1.1, 1.0) + float(g.braces) * 0.8) # a second wall is not a stronger bar: it stands behind the gate (_stand)
	var k := 0
	for b: Array in place.plan.meta.get("roofs", []): k += 1; if at.has(b[0]): sim.roof(place.ground, b, straw(float(at[b[0]].whole)), int(place.plan.meta.seed) * 31 + k)
	_models = place.models; _stand(sim, at); _bury(sim, place, fallen); if OS.get_environment("DEV") != "": print("   -- ms laid ", r, " unburied ", lying, " graves ", dug.size())
	return r

# ---------------------------------------------------------------- every sunrise is kept, for the time-lapse (7.6). "Reconstruct the time-lapse from recorded states" (21.2)
func mark() -> void: ## called often. Writes the place down once at every sunrise, and once when it is over
	if sealed or w.waiting(): return
	var i: Dictionary = w.info(); var t := int(i.hour); var last: Dictionary = lapse[-1] if not lapse.is_empty() else {}
	if last.get("end", false) or not last.is_empty() and not i.over and t / 24 <= int(last.t) / 24: return
	if last.is_empty() and not i.over and t % 24 > 3: return # a week from before this was kept: begin with its next sunrise
	if i.over and not last.is_empty() and int(last.t) == t: lapse.pop_back()
	var was := on_home; var live := laid and is_instance_valid(_ground); var now_ := {"scars": scars, "graves": graves, "plots": plots.duplicate()}; var up := stood
	if live: _sim.works_dusk_off(); now_ = {"scars": _sim.scars_keep(_ground.ground, when(), who_now), "graves": dug.duplicate(), "plots": plots.duplicate()}; if not was: up = built
	var far := other.duplicate(); var text := _thin(w.save(), side).to_utf8_buffer()
	var r := {"t": t, "end": i.over, "mood": mood(), "mend": mend, "stood": up.duplicate(), "fort": _pack(far if was else now_), "home": _pack(now_ if was else far), "week": Marshalls.raw_to_base64(text.compress(FileAccess.COMPRESSION_ZSTD)), "size": text.size()}
	for k: String in ["fort", "home"]: for q: Dictionary in lapse: if not r[k].has("as") and q[k].get("scars", "") == r[k].scars and r[k].scars != "": r[k] = {"as": int(q.t), "graves": r[k].graves, "plots": r[k].plots} # nobody touched it since: say so, instead of writing it twice
	lapse.append(r)

const HEAVY := ["bonds", "memories", "secrets"] ## what people carry with them is not needed to show where they stood
const FAINT := ["id", "name", "by", "side", "clan", "band", "fighter", "state", "place", "buried", "end", "endCause", "endT", "captor"] ## and of the other side, only who they were and what became of them
static func _thin(text: String, s: int) -> String: ## the week as it stood that morning, without the part that the finished week still knows by heart
	var d: Dictionary = JSON.parse_string(text); for k: String in ["book", "facts", "past", "asked", "found", "used"]: if d.has(k): d[k] = []
	for m: Dictionary in d.men:
		var mine := int(m.side) == s or s == 0 and int(m.side) == 2
		for k: String in m.keys(): if k in HEAVY or not mine and not k in FAINT: m.erase(k)
	return JSON.stringify(_short(d))
static func _short(v: Variant) -> Variant:
	if v is float: return int(v) if absf(v) < 1e9 and v == floorf(v) else snappedf(v, 0.001) if absf(v) < 1e6 else v
	if v is Array: for i in v.size(): v[i] = _short(v[i])
	elif v is Dictionary: for k: Variant in v: v[k] = _short(v[k])
	return v

func back_to(n: int, from: WeekRun, home: bool) -> bool: ## this one becomes the other as it was at that sunrise. It is only ever looked at, never lived in
	var r: Dictionary = from.lapse[n]; var text := Marshalls.base64_to_raw(r.week).decompress(int(r.size), FileAccess.COMPRESSION_ZSTD).get_string_from_utf8(); if not w.restore(text): return false
	side = from.side; looks = from.looks.duplicate(); site = from.site; stood = r.stood.duplicate(); mend = float(r.mend); sealed = true; laid = false; on_home = false; built = {}; scars = PackedByteArray(); graves = []; var ground := {}
	for k: String in ["fort", "home"]:
		var q: Dictionary = r[k]; if q.has("as"): for o: Dictionary in from.lapse: if int(o.t) == int(q.as): q = o[k].merged({"graves": q.graves, "plots": q.get("plots", [])}, true); break
		ground[k] = _unpack(q)
	scars = ground.fort.scars; graves = ground.fort.graves; plots = ground.fort.plots; other = ground.home; turn_to(home); return true

const STOOD := ["inner", "stakes", "block", "braces", "", "", "platform"] ## the numbers of the week that are timber in the yard, in the order the week knows them by
var traps := {} ## wall -> 1 where a log hangs on a trip line
var pots := {} ## wall -> how many pots hang there now
var _models: Dictionary
var built := {} ## "build place" -> how many times over it stands on the ground as it is now
var stood := {} ## and as the scars remember it
func _shapes() -> Array: return Assets.json("data/builds.json").builds.filter(func(b: Dictionary) -> bool: return b.has("stand"))
func _stand(sim: LampWorld, at: Dictionary) -> void: ## what was ordered on the slate and finished since you last stood here goes up; what has been taken down is gone (7.1, 7.6)
	built = stood.duplicate()
	for b: Dictionary in _shapes():
		var s := JSON.stringify(b.stand); var f: String = {"brace": "braces"}.get(b.stand.field, b.stand.field)
		for id: String in at:
			if String(at[id].tag) != String(b.tag): continue
			var key: String = b.id + " " + id; var want := clampi(roundi(float(at[id].get(f, 0.0)) / float(b.stand.step)), 0, b.stand.day.size()); var have := int(built.get(key, 0))
			if want > have: sim.works_stand(s, id, have, want, false)
			for l in range(want, have): sim.works_standing(s, id, l, true)
			built[key] = want
			if want > 0 and w.info().dark and not b.stand.get("night", []).is_empty(): sim.works_stand(s, id, 0, 1, true)
	pots = {}; traps = {}
	for id: String in at: # boiling water, on the walls where it was ordered
		if float(at[id].get("pots", 0.0)) >= 0.5: pots[id] = sim.pots_hang(id, Assets.model(sim, _models, "wall_pot"), Assets.model(sim, _models, "wall_fork"), 1 if float(at[id].pots) < 0.9 else 2)
		if float(at[id].get("trap", 0.0)) >= 0.5: traps[id] = sim.trap_set(id, Assets.model(sim, _models, "wall_log"), Assets.model(sim, _models, "wall_gallows"))

func _stood(sim: LampWorld, o: Dictionary, ids: Array) -> void: ## how much of it is left after a night
	for id: String in traps: if int(traps[id]) > 0 and sim.trap_left(id) < 0.98: o.broke.append({"place": ids.find(id), "by": 5, "minute": 0, "what": "stood", "much": 0.0})
	for id: String in pots: if int(pots[id]) > 0 and sim.pots_left(id) < 0.98: o.broke.append({"place": ids.find(id), "by": 4, "minute": 0, "what": "stood", "much": sim.pots_left(id)})
	for b: Dictionary in _shapes():
		var s := JSON.stringify(b.stand); var f: String = {"brace": "braces"}.get(b.stand.field, b.stand.field)
		for key: String in built:
			if not key.begins_with(b.id + " ") or int(built[key]) == 0: continue
			var id := key.get_slice(" ", 1); var left := 0.0
			for l in int(built[key]): left += sim.works_standing(s, id, l, false)
			if left < float(built[key]) - 0.02: o.broke.append({"place": ids.find(id), "by": STOOD.find(f), "minute": 0, "what": "stood", "much": left * float(b.stand.step)})

func _lay_home(sim: LampWorld, place: Place) -> Dictionary: ## their own ground: what has been done to it stays, and their dead are not left about at home
	laid = true; dug = graves.duplicate(); if scars.is_empty(): return {}
	var r := sim.scars_lay(place.ground, scars, when(), PackedInt32Array(), 0, func(n: String) -> int: return Assets.model(sim, place.models, n)); if not r.ok: push_error("the scars of the home could not be read back")
	return r

func _bury(sim: LampWorld, place: Place, fallen: Array) -> void: ## a mound and a marker for each of ours, outside the south gate beside the road; one long mound for all of theirs
	dug = graves.duplicate(); var M: Dictionary = place.plan.meta; var gx: float = M.gates[1].x; var gz: float = M.gates[1].z; var free: Array = []
	for row in 3: for i in 12: var x := gx + (2.9 + 2.4 * (i / 2)) * (1 if i % 2 else -1); free.append(Vector3(x, 0, gz - 2.6 - 1.25 * row))
	free = free.filter(func(p: Vector3) -> bool:
		for q: Array in plots: if Vector2(p.x - float(q[0]), p.z - float(q[1])).length() < 1.2: return false
		for c: Vector2 in [Vector2(-1, -0.4), Vector2(1, -0.4), Vector2(-1, 0.4), Vector2(1, 0.4), Vector2.ZERO]: if absf(sim.floor_at(p + Vector3(c.x, 0.4, c.y))) > 0.12: return false
		return true)
	var n := 0 # the older mounds are standing already, so their places are not among the free ones
	var foes := false
	for p: Dictionary in fallen:
		if not p.buried or dug.has(int(p.id)): continue
		if int(p.side) == 1: foes = true; continue
		if n >= free.size() - 1: break
		sim.spawn_prop(sim.thing("grave"), free[n], (n * 37 % 11 - 5) * 0.012, true); dug.append(int(p.id)); plots.append([free[n].x, free[n].z]); n += 1; if OS.has_environment("DEV"): print("   -- ms grave ", dug.size(), " at ", free[n - 1])
	if foes and not dug.has(-1) and free.size() > 2: sim.spawn_prop(sim.thing("pit"), Vector3(free[-1].x, 0, free[-1].z), 0.0, true); dug.append(-1); plots.append([free[-1].x, free[-1].z])
