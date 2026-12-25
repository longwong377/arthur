class_name WeekRun
extends RefCounted
## Eight days being lived (sections 3 and 4). The week decides who is where and what they want; when a fight comes to
## the fort and you are in it, the same people meet in the real yard, and what happens to their bodies there is what happened.

const FILES := ["names", "traits", "places", "goods", "clans", "jobs", "builds", "plans", "week", "events"]
const PATH := "user://eight_days.json"
const FIELD := [10, 12] ## how many of each side stand in the yard at once. Everyone else comes as others fall (21.1)
var w := LampWeek.new()
var side := 0
var rank := 2
var fight := {}
var here := {} ## name in the yard -> person in the week
var looks := {} ## person -> which of the cast they are, so that nobody changes face overnight

func open() -> String:
	var texts := {}; for f: String in FILES: texts[f] = Assets.text("data/%s.json" % f)
	var more: Variant = JSON.parse_string(texts.events); if more is Dictionary: for f: String in more.get("more", []): texts[f] = Assets.text("data/%s.json" % f)
	return "" if w.load(texts) else "The week's data could not be read."

func begin(seed_: int, s: int, r: int, extra := {}) -> void:
	side = s; rank = r; var d := {"seed": str(seed_), "side": s, "rank": r}; d.merge(extra, true); w.begin(JSON.stringify(d)); w.by_hand(1)

func save() -> bool:
	var f := FileAccess.open(PATH, FileAccess.WRITE); if not f: return false
	f.store_string(JSON.stringify({"side": side, "rank": rank, "week": w.save(), "looks": looks})); return true
func saved() -> bool: return FileAccess.file_exists(PATH)
func restore() -> bool:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)); if not d is Dictionary or not w.restore(d.get("week", "")): return false
	side = int(d.side); rank = int(d.rank); looks = d.get("looks", {}); w.by_hand(1); return true

func remember(sim: LampWorld) -> void: ## a person looks the same tomorrow
	for i: int in sim.men(): var q := sim.night_who(i); if q.has("who") and here.has(q.name): looks[str(here[q.name])] = q.who

func at_fort(f: Dictionary) -> bool: ## the only ground built so far that can be fought over in the flesh
	return int(f.attacker) == 1 and not f.get("met", false) and f.zones.any(func(z: Dictionary) -> bool: return int(z.place) == 7)

func to_night(f: Dictionary) -> Dictionary: ## who stands in the yard: you, then whoever leads, then those beside you, then the best
	fight = f; here = {}; var me: int = w.info().player; var mine := -1
	for m: Dictionary in f.men: if int(m.id) == me: mine = int(m.band)
	var storm := {}; for p: Dictionary in f.parties: for i: Variant in p.who: storm[int(i)] = true
	var r := {"names": [[], []], "skill": [0.0, 0.0], "people": [[], []], "brk": f.get("brk", 0.45)}
	for s in 2:
		var l: Array = f.men.filter(func(m: Dictionary) -> bool: return int(m.side) == s and not m.get("civil", false) and (s == 0 or storm.has(int(m.id))))
		var worth := func(m: Dictionary) -> float: return (100.0 if int(m.id) == me else 0.0) + (8.0 if m.get("officer", false) else 0.0) + (4.0 if int(m.band) == mine and s == side else 0.0) + float(m.skill)
		l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return worth.call(a) > worth.call(b))
		for m: Dictionary in l:
			m = m.duplicate(); var n: String = m.name
			while here.has(n): n += " the younger"
			m.name = n; if looks.has(str(int(m.id))): m.who = looks[str(int(m.id))]
			here[n] = int(m.id); r.names[s].append(n); r.people[s].append(m); r.skill[s] += float(m.skill)
		r.skill[s] = r.skill[s] / maxf(1.0, r.names[s].size())
	return r

func from_night(sim: LampWorld, ns: Dictionary) -> Dictionary: ## the fates of the people you saw come from their bodies; those farther off, from the quick reckoning
	var o: Dictionary = JSON.parse_string(w.quick()); var by := {}; for x: Dictionary in o.fates: by[int(x.id)] = x
	var name_id := {}; var bodies := {}
	for i: int in sim.men(): var m := sim.man(i); bodies[i] = m; name_id[i] = here.get(m.name, -1)
	for i: int in bodies:
		var m: Dictionary = bodies[i]; var id: int = name_id[i]; if id < 0: continue
		var x: Dictionary = {"id": id, "what": 0, "by": name_id.get(int(m.killer), -1), "zone": by[id].zone if by.has(id) else 0, "minute": int(float(ns.t) / 4.0), "how": "", "hurts": [], "killed": [], "spent": 0.6}
		if String(m.cause) == "ran": x.what = 5 if int(m.side) == 0 else 4 # ours hide till morning, theirs go home
		elif m.dead: x.what = 2; x.how = String(m.cause)
		else:
			var parts := [[3, 0], [4, 4], [7, 5], [6, 6], [9, 7], [10, 8], [13, 9]]; var fn: PackedFloat32Array = m.func
			for p: Array in parts: if p[0] < fn.size() and fn[p[0]] < 0.75: x.hurts.append({"part": p[1], "kind": 0, "deep": clampf(1.0 - fn[p[0]], 0.1, 0.8)})
			if m.blood < 0.8 and x.hurts.is_empty(): x.hurts.append({"part": 2, "kind": 0, "deep": clampf(1.0 - m.blood, 0.1, 0.7)})
			if m.lame or not x.hurts.is_empty(): x.what = 1
		by[id] = x
	var seen := {}; for i: int in name_id: seen[int(name_id[i])] = true
	var called := {}; for n: String in here: called[here[n]] = true
	for x: Dictionary in o.fates: # those who never had to come are well, and nobody else was hurt by someone you were looking at
		if not seen.has(int(x.id)) and (seen.has(int(x.by)) or called.has(int(x.by)) or called.has(int(x.id)) or int(ns.result) == 1): by[int(x.id)] = {"id": x.id, "what": 0, "by": -1, "zone": x.zone, "minute": x.minute, "how": "", "hurts": [], "killed": [], "spent": x.spent}
	for i: int in bodies: if bodies[i].dead and String(bodies[i].cause) != "ran" and name_id.get(int(bodies[i].killer), -1) >= 0 and by.has(name_id[int(bodies[i].killer)]): by[name_id[int(bodies[i].killer)]].killed.append(name_id[i])
	o.fates = by.values(); o.alarm = ns.alarm; o.took = int(ns.result) == 2 and not fight.get("raid", false); o.done = int(ns.result) == 2; o.end = "taken" if o.took else "it was done" if o.done else "beaten off"; var held := []
	for z: Dictionary in fight.zones: held.append(1 if o.took and int(z.kind) != 0 else z.held)
	if not o.done: o.broke = [] # they never got to it
	o.held = held; o.beats = [{"m": int(float(ns.t) / 4.0), "w": 4, "who": -1, "say": String(ns.why)}]
	return o

func finish(sim: LampWorld, ns: Dictionary) -> String:
	var r := w.settle(JSON.stringify(from_night(sim, ns))); fight = {}; return r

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
