class_name DayWalk
extends Node
## The fort between fights (sections 4.1, 4.3, 7.2, 13.1). The week decides who is where and what they are doing; here they
## walk there and do it. You are one of them. Nothing on this page invents anything: every word and place comes from the week.

signal fight(f: Dictionary)
signal slate
signal ended

enum { NONE, EASE, HAMMER, STIR, CARRY, DIG, MEND, TEND, WARM, TALK, WATCH, FOLD } ## the same numbers as enum Busy in world.h
const HOUR := 105.0 ## real seconds in an hour of the week: a day is about 45 minutes (4.1)
const ARMED := ["guard", "drill", "jail"]
const DO := { ## job -> what the hands do, how low, the tool, whether they face what they work at
	"guard": [WATCH, 0.0, "", false], "jail": [WATCH, 0.0, "", true], "drill": [NONE, 0.0, "", true], "cook": [STIR, 0.35, "", true], "brew": [STIR, 0.35, "", true],
	"build": [HAMMER, 0.15, "hammer", true], "forge": [HAMMER, 0.25, "hammer", true], "salvage": [DIG, 0.2, "", false], "bury": [DIG, 0.1, "", true], "clean": [DIG, 0.1, "", false],
	"fletch": [MEND, 0.9, "knife", true], "craft": [MEND, 0.9, "", true], "heal": [TEND, 0.9, "", true], "tend": [TEND, 0.2, "", true], "carry": [CARRY, 0.0, "", false],
	"rest": [WARM, 0.0, "", true], "idle": [FOLD, 0.0, "", false], "captive": [FOLD, 1.0, "", false]}

var main: Node
var sim: LampWorld
var week: WeekRun
var on := false
var seen := -1 ## the hour this yard shows
var man := {} ## person -> body
var who := {} ## body -> person
var roll := {} ## person -> place in the roll
var known := {} ## person -> what the week last said about them
var was := {} ## person -> the last errand they were sent on
var left := HOUR
var told := 0
var said := {} ## person -> what they have already told you today
var lately: Array = [] ## what anyone has said to you in the last while
var talk := {}
var spots := {}
var quick := 0.0 ## settled in: the hours go faster until something happens
var asleep := false
var lids := 0.0 ## on watch and worn out: how far your eyes have closed (4.3)
var nodding := 0.0 ## how long you have been asleep on your feet
var caught := false ## you have slept long enough for somebody to have seen it
var facing := 0.0
var away := false ## you are beyond the walls: the road is dark and the hours go by until you are back, or something happens on it (14.2)
var tale := "" ## the last thing that happened out there
var rng := RandomNumberGenerator.new()
var home := false ## the Britons' own ground
var bank: Array = [] ## where they look out from
var held := false ## you are their prisoner, and this is their ground (13.8)
var their := {} ## person -> which side of the roll they stand on, when both are here
var eyes := 0.0 ## how sure somebody is of what he is looking at: 1 and he shouts
var hue := 0.0 ## they are after you, and for how long yet
var set_ := false ## they have put you to work: by day nobody wonders at you walking about
var grip := 0.0
var blade := false
var slain := {}
var heard: Array = [] ## what you have overheard: worth something if you get home with it
var heard_at := -1
var carry := {} ## body -> person: they cannot walk, and somebody fetches them when you have gone on
var after_t := 0.0
var folk := {} ## the villagers: person -> what the week says of them (13.10)
var foot := "" ## the place in the country you are standing at, by the week's own name
var out_t := 0.0
var seen_at := Vector3(1e9, 0, 0)
var bell := {} ## a fight at the fort, and you are not in it (6.9)
var bell_t := 0.0
var wary := 0 ## how near their camp you have been
const WILDS := ["wood", "moor", "bog", "river", "old_fort", "road"]
const NEAR := 130.0 ## people further off than this are not walking about for nobody to see (21.1)
const HANDS := {"wood": ["wood", "timber", "forage"], "moor": ["hunt", "scout"], "river": ["fish"], "bog": ["forage"], "houses": ["talk", "trade"], "brewhouse": ["talk", "trade"]} ## what there is to do out there (14.5)
const MANY := 27 ## how many stand in the flesh at once in a camp of a hundred and sixty (21.1)

func _init(m: Node, w: WeekRun) -> void:
	main = m; sim = m.sim; week = w; talk = Assets.json("data/talk.json")
	if w.side == 1: # the other side has its own voice, where it says something else
		var b: Dictionary = talk.britons; var j: Dictionary = talk.jobs; j.merge(b.jobs, true); talk.merge(b, true); talk.jobs = j

# ---------------------------------------------------------------- where things are in this fort
func _v(n: String) -> Variant: var q: Variant = main.place.plan.meta.nav.nodes.get(n); return Vector3(q[0], q[1], q[2]) if q else null

func _camp() -> void: ## the same for the Britons, whose plan already says where each kind of work is done
	var M: Dictionary = main.place.plan.meta; spots.clear()
	for k: String in M.spots: var s: Array = M.spots[k]; spots[k] = [Vector3(s[0][0], s[0][1], s[0][2]), float(s[1]), Vector3(s[2][0], s[2][1], s[2][2]) if s[2] != null else null]
	spots.yard = [_v("y0"), 3.0, null]; bank = M.romans.posts.map(_v)

func _ground() -> void: ## every place the week knows, on this ground. What this small fort has no house for shares one
	var M: Dictionary = main.place.plan.meta; var fires: Array = M.fires; var f := func(i: int) -> Vector3: return Vector3(fires[i][1], 0, fires[i][2])
	var yard: Vector3 = _v("y0"); var hq: Vector3 = _v("hq_c"); var front: Vector3 = _v("c1"); var beds: Vector3 = _v("barrack_c"); var second: Variant = _v("empty_c") if _v("empty_c") else _v("store_c"); var other: Vector3 = second if second else beds; var g := func(n: String) -> Vector3: return _v(n)
	spots = {"yard": [yard, 3.2, yard], "gate_n": [g.call("gate_in"), 2.6, _v("gate_out")], "gate_s": [g.call("south_in"), 1.8, _v("south_out")], "hq": [_v("hq_i0"), 1.6, hq], "barrack_a": [beds, 2.6, null], "barrack_b": [other, 2.6, null],
		"cookhouse": [f.call(2), 1.7, f.call(2)], "workshop": [f.call(0), 1.9, f.call(0)], "well": [f.call(1), 1.9, null], "bath": [f.call(1), 1.8, f.call(1)], "granary": [_near(yard, front), 2.4, other], "stable": [_v("south_in"), 2.4, null], "hospital": [other, 2.4, null], "latrine": [_v("sr0"), 2.0, null], "shrine": [front, 1.8, hq], "lockup": [_v("sl0"), 1.8, _v("sl0")]}
	_country(true)
	for w: Array in [["wall_n", ["w3", "w1", "w5", "w2", "w4", "bw", "be"]], ["wall_e", ["er", "er0", "er1"]], ["wall_w", ["wr", "wr0", "wr1"]], ["wall_s", ["s1", "s2"]]]: spots[w[0]] = w[1].map(_v).filter(func(x: Variant) -> bool: return x != null)

func _country(inside_ := false) -> void: ## the places outside, on the same ground (14.2)
	if inside_ and not main.place.hamlet.is_empty():
		var h: Dictionary = main.place.hamlet; for k: String in h.plan.meta.spots: var s: Array = h.plan.meta.spots[k]; if k != "well": spots[k] = [h.at + Vector3(s[0][0], 0, s[0][2]), float(s[1]), h.at + Vector3(s[2][0], 0, s[2][2]) if s[2] != null else null]
		spots.houses = [h.at + Vector3(2.4, 0, 0), 2.6, null]
	var S: Dictionary = main.place.country.info.sites
	for k: String in ["wood", "moor", "bog", "river", "old_fort"]:
		if not S.has(k): continue
		var p := Vector3(S[k].x, 0, S[k].z); if k == "river": p.z -= main.sim.region_river(p.x, p.z).y + 3.0
		p.y = main.place.hill(p.x, p.z); spots[k] = [p, 5.0, null]

func _house(id: int) -> String:
	var n: Dictionary = main.place.hamlet.plan.meta.nav.nodes; var c := 0
	while n.has("v%d_f" % c): c += 1
	return "v%d_" % (id % maxi(1, c))
func _in_village(n: String) -> Vector3: var q: Array = main.place.hamlet.plan.meta.nav.nodes[n]; return main.place.hamlet.at + Vector3(q[0], q[1], q[2])
func _villager(p: Dictionary) -> Dictionary: ## where somebody of the village is, this hour
	var id := int(p.id); var h := _house(int(p.band) if int(p.get("band", -1)) >= 0 else id); var job: String = p.job
	if p.state == "asleep" or job in ["sleep", "sick"]:
		var b: Array = main.place.hamlet.plan.meta.beds; var c := _in_village(h + "b"); var n := 0; for o: int in was: if o != id and was[o].get("cot", -1) >= 0: n |= 1 << int(was[o].cot)
		var best := -1; for i in b.size(): if not n & (1 << i) and (best < 0 or Vector2(b[i][0], b[i][1]).distance_to(Vector2(c.x - main.place.hamlet.at.x, c.z - main.place.hamlet.at.z)) < Vector2(b[best][0], b[best][1]).distance_to(Vector2(c.x - main.place.hamlet.at.x, c.z - main.place.hamlet.at.z))): best = i
		if best >= 0: return {"at": main.place.hamlet.at + Vector3(b[best][0], b[best][2] + 0.05, b[best][1]), "lie": 1, "task": EASE, "cot": best}
		return {"at": c, "room": 0.8, "lie": 1, "task": EASE}
	var d: Array = DO.get(job, [TALK, 0.0, "", false]); var e := {"at": _in_village(h + "f"), "room": 1.0, "task": d[0], "low": d[1], "tool": d[2]}
	if p.placeId == "brewhouse" and spots.has("brewhouse"): e.at = spots.brewhouse[0]; e.room = 1.6
	elif job == "craft": e.at = _in_village(h + ("o0" if id % 3 else "o1")); e.room = 1.6; e.task = [MEND, HAMMER, DIG, MEND, CARRY][id % 5]; e.tool = ["", "hammer", "", "knife", ""][id % 5]; e.low = [0.9, 0.2, 0.2, 0.9, 0.0][id % 5]
	elif job in ["rest", "idle"]: e.at = [spots.houses[0], _in_village(h + "o0"), spots.get("street", spots.houses)[0]][id % 3]; e.room = 2.4; e.task = [TALK, FOLD, WARM][id % 3]
	elif job == "guard": e.at = spots.get("road_in", spots.houses)[0]; e.room = 2.0
	return e

func _near(a: Vector3, b: Vector3) -> Vector3: return a.lerp(b, 0.5)

func _errand(p: Dictionary) -> Dictionary: ## what the week says this person is doing, as something a body can go and do
	var st: String = p.state; var job: String = p.job; var pl: String = p.placeId
	if folk.has(int(p.id)): return {"out": 1} if st in ["dead", "gone", "out", "hiding"] else _villager(p)
	if st in ["dead", "gone", "out", "hiding"] or (st == "held" and not (held and spots.has(pl))) or not spots.has(pl): return {"out": 1}
	if st == "held": var s_: Array = spots[pl]; return {"at": s_[0], "room": s_[1] + 0.6, "task": FOLD, "low": 0.0 if int(p.id) % 2 else 0.9}
	var lie := st == "asleep" or job == "sleep" or job == "sick"
	if home and st == "asleep": lie = true
	if lie and (home or pl.begins_with("barrack") or pl == "hq"): # a bed if there is one, then the floor
		var beds: Array = main.place.plan.meta.romans.beds; var n := 0
		for o: int in was: if o != int(p.id) and was[o].get("bed", -1) >= 0: n |= 1 << int(was[o].bed)
		if home: # the nearest free one to where they lie down, in the same house or not at all
			var b := -1; var bd := 5.0; var c: Vector3 = spots[pl][0]; for i in beds.size(): var d2 := Vector2(beds[i][0] - c.x, beds[i][1] - c.z).length(); if not n & (1 << i) and d2 < (99.0 if pl == "camp_huts" and beds[i][2] < 0.2 else bd) and (b < 0 or d2 < Vector2(beds[b][0] - c.x, beds[b][1] - c.z).length()): b = i
			if b >= 0: return {"at": Vector3(beds[b][0], beds[b][2] + 0.05, beds[b][1]), "lie": 1, "task": EASE, "bed": b}
		else: for i in beds.size(): if not n & (1 << i): return {"at": Vector3(beds[i][0], beds[i][2] + 0.05, beds[i][1]), "lie": 1, "task": EASE, "bed": i}
	var s: Array = spots[pl]; var d: Array = DO.get(job, [TALK, 0.0, "", false]); var e := {"task": d[0], "low": d[1], "tool": d[2]}
	if home and job == "guard" and not bank.is_empty() and (pl == "huts" or int(p.id) % 5 < 3): # up on the bank, looking over the logs
		var a: Vector3 = bank[int(p.id) % bank.size()]; e.at = a; e.room = 0.4; e.face = a * Vector3(3, 0, 3)
	elif pl.begins_with("wall"): # along the wall, looking out
		var a: Vector3 = s[int(p.id) % s.size()]; e.at = a; e.room = 1.6 if job == "guard" else 3.0; e.face = a + (Vector3(0, 0, 9) if pl == "wall_n" else Vector3(0, 0, -9) if pl == "wall_s" else Vector3(9, 0, 0) if pl == "wall_e" else Vector3(-9, 0, 0))
	else:
		e.at = s[0]; e.room = s[1]; if d[3] and s[2] != null: e.face = s[2]
		if job == "guard" and pl.begins_with("gate") and s[2] != null: e.face = s[2]
	if lie: e.lie = 1
	if job == "build" and not lie: # some carry, some kneel to the low work, most hammer
		var k := int(p.id) % 5; if k == 0: e.task = CARRY; e.tool = ""
		elif k == 1: e.low = 0.8
		elif k == 2: e.task = DIG; e.tool = ""
	if job == "rest" and int(p.id) % 3: e.task = [TALK, MEND][int(p.id) % 3 - 1]; e.low = [0.0, 0.9][int(p.id) % 3 - 1]
	return e

# ---------------------------------------------------------------- the hours
func start() -> bool: ## the place as it is this hour, with everyone at their work
	var me: int = week.w.info().player; held = str(week.w.read("person", week.side, me).get("state", "")) == "held"; var g := (1 - week.side) if held else week.side # whose ground this is
	var b: Variant = week.w.read("bodies", g); if not b is Dictionary: return false
	var l: Array = b.men; if held: var c: Variant = week.w.read("captives", g); l = (c.men if c is Dictionary else []) + l
	l = l.filter(func(x: Dictionary) -> bool: return int(x.id) == me) + l.filter(func(x: Dictionary) -> bool: return int(x.id) != me)
	home = main.place.plan.meta.has("home"); if home: _camp()
	else: _ground()
	man.clear(); who.clear(); roll.clear(); was.clear(); their.clear(); carry.clear(); week.here = {}; var gl: Array = [[], []]; eyes = 0.0; hue = 0.0; set_ = false; blade = false; grip = 0.0; slain.clear()
	for m: Dictionary in l:
		m = m.duplicate(); var n: String = m.name; while week.here.has(n): n += " the younger"
		m.name = n; week.here[n] = int(m.id); if week.looks.has(str(int(m.id))): m.who = week.looks[str(int(m.id))]
		var k := int(m.side); if not held: k = week.side
		if held and k == week.side: m.bare = 1 # they have been through your clothes
		their[int(m.id)] = k; roll[int(m.id)] = gl[k].size(); gl[k].append(m)
	if gl[week.side].is_empty() or int(gl[week.side][0].id) != me: return false
	if not held and not home and not main.place.hamlet.is_empty(): # and the people at the end of the road
		var vb: Variant = week.w.read("village_bodies", 0); var vl: Array = vb.men if vb is Dictionary else []
		for m: Dictionary in vl:
			m = m.duplicate(); var n: String = m.name; while week.here.has(n): n += " the younger"
			m.name = n; week.here[n] = int(m.id); if week.looks.has(str(int(m.id))): m.who = week.looks[str(int(m.id))]
			their[int(m.id)] = week.side; roll[int(m.id)] = gl[0].size(); gl[0].append(m)
	var people := {"roster": Assets.text("data/fighters.json"), "names": Assets.text("data/names.json"), "styles": Assets.text("data/styles.json"), "model": func(n: String) -> int: return Assets.model(sim, main.place.models, n), "guests": JSON.stringify({"roman": gl[0], "briton": gl[1]})}
	var mood: Dictionary = main.moods.now
	sim.night_start(main.place.text, Assets.text("data/siege.json"), main.place.ground, main.rng.randi() & 0x7fffffff, {"side": week.side, "day": 1, "exit": 1 if not home and main.place.plan.meta.get("gates", []).size() > 1 else 0, "romans": gl[0].size(), "britons": gl[1].size(), "moon": 0.9, "wet": mood.wet}, people, {"lantern": Assets.model(sim, main.place.models, "lantern"), "wall_stone": Assets.model(sim, main.place.models, "wall_stone")})
	sim.works_start(Assets.text("data/works.json"), week.scars.is_empty()); week.lay(sim, main.place); week.who_now = who; main.place.potted(sim.night_state().pots)
	if not home and not main.place.hamlet.is_empty(): sim.night_wider(main.place.hamlet.text, main.place.hamlet.at)
	foot = ""; seen_at = Vector3(1e9, 0, 0); wary = 0; on = true; lids = 0; nodding = 0; week.w.order("onFoot", [1]); left = HOUR; told = -1; quick = 0; asleep = false; _look_round(true); week.remember(sim); _news()
	return man.has(me)

func me() -> int: return int(week.w.info().player)

func _read() -> bool:
	var pe: Variant = week.w.read("people", week.side, 1); if not pe is Dictionary: return false
	known.clear(); folk.clear(); for p: Dictionary in pe.ours: known[int(p.id)] = p
	if not held and not home: var vi: Variant = week.w.read("villagers", 0); if vi is Array: for p: Dictionary in vi: folk[int(p.id)] = 1; known[int(p.id)] = p
	if held: # this is their ground. You are on it, and so are the others they have taken
		var th: Variant = week.w.read("people", 1 - week.side, 1); if not th is Dictionary: return false
		var mine: Dictionary = known.get(me(), {}); known.clear(); for p: Dictionary in th.ours + th.held: known[int(p.id)] = p
		if not known.has(me()): known[me()] = mine
	return true

func _look_round(first := false) -> void: ## everyone goes where the week has them
	if _read(): _placing(first)
func _far(q: Vector3, r: float) -> bool: return Vector2(q.x - seen_at.x, q.z - seen_at.z).length() > r
func _placing(first := false) -> void:
	var mine := me(); var order_ := known.keys(); order_.sort_custom(func(a: int, b: int) -> bool: return a == mine or (b != mine and a < b))
	if home: order_ = _present(order_)
	for id: int in order_:
		if not roll.has(id) or man.has(id) and carry.has(man[id]): continue
		var p: Dictionary = known[id]; var e := _errand(p); var key := "%s %s %s" % [p.placeId, p.job, e.has("out")]
		if man.has(id) and id != mine and not home and not held and seen_at.x < 1e8 and _far(sim.man(man[id]).pos, NEAR + 40.0): sim.day_drop(man[id]); who.erase(man[id]); man.erase(id); was.erase(id)
		if man.has(id) and was.has(id) and was[id].key == key: continue
		if not man.has(id) and id != mine and not home and not held and not e.has("out") and (_far(e.at, NEAR) if seen_at.x < 1e8 else e.at.length() > NEAR): was[id] = {"key": "far"}; continue # there, but nobody is near enough to see
		var there_: bool = first or folk.has(id) and was.get(id, {}).get("key", "") == "far"
		if e.has("out") and not man.has(id) and id != mine: was[id] = {"key": key}; continue
		if id == mine:
			_abroad(p.state in ["out", "hiding"], p)
			if man.has(id): was[id] = {"key": key}; continue
			if e.has("out") or not foot in ["", "yard"]: e = {"at": spots.yard[0], "room": 2.0, "task": EASE}
			if e.erase("lie"): e.at = _beside(e.at); e.erase("bed") # you are up: on the floor beside it, not standing on the blankets
		var out_here := id != mine and man.has(id) and foot not in ["", "yard"] and not folk.has(id) and _far(Vector3.ZERO, 60.0) and Vector2(sim.man(man[id]).pos.x, sim.man(man[id]).pos.z).length() > 60.0
		if out_here and not e.has("out") and _far(e.at, NEAR) or out_here and e.has("out"): var g_: Vector3 = sim.man(man[id]).pos; var to_: Vector3 = Vector3.ZERO if e.has("out") else e.at; e = {"at": g_ + (to_ - g_).slide(Vector3.UP).normalized() * 60.0, "wild": 1, "task": EASE, "leave": 1}; e.at.y = main.place.hill(e.at.x, e.at.z) # off over the hill
		elif p.placeId in WILDS and not e.has("out"):
			if man.has(id) and not out_here and id != mine: e = {"out": 1}
			else: e.wild = 1
		was[id] = {"key": key, "leave": e.get("leave", 0), "bed": e.get("bed", -1), "cot": e.get("cot", -1)}
		if man.has(id): sim.day_send(man[id], e)
		else:
			var b := sim.day_fetch(their.get(id, week.side), roll[id], e, there_); if b < 0: continue
			man[id] = b; who[b] = id
			if not there_ and id != mine and e.get("lie", 0) == 0 and e.at.z < float(main.place.land.z0) - 20.0 or p.placeId in WILDS and not there_ and id != mine: # somebody coming out to join you comes from somewhere
				var from: Vector3 = spots.road_in[0] if p.placeId in ["houses", "brewhouse"] and spots.has("road_in") else e.at + (-e.at).normalized() * 38.0; from.y = maxf(main.place.hill(from.x, from.z), sim.floor_at(Vector3(from.x, main.place.hill(from.x, from.z) + 1.5, from.z))) + 0.05; sim.put_man(b, from)
		_hold(id, p, e)

func _present(l: Array) -> Array: ## who is about, when there are more than can stand here in the flesh: you, your own, the leaders, then somebody at every kind of work
	var mine: Dictionary = known.get(me(), {}); var score := {}; var kinds := {}; var here_ := {}
	for id: int in l:
		var p: Dictionary = known[id]; if not roll.has(id) or id != me() and _errand(p).has("out"): continue
		var s := 0.0; if id == me(): s = 1000.0
		if p.clan == mine.get("clan", "") and p.band == mine.get("band", -1) and p.fighter: s += 40.0
		if p.role != "" and p.role != "none": s += 14.0
		if man.has(id): s += 12.0
		here_[id] = s
	for id: int in here_: var k: String = known[id].placeId + known[id].job + ("z" if known[id].state == "asleep" else ""); kinds[k] = kinds.get(k, 0) + 1; score[id] = here_[id] + 26.0 / float(kinds[k]) + float(id * 7 % 5) * 0.3
	var r: Array = here_.keys(); r.sort_custom(func(a: int, b: int) -> bool: return score[a] > score[b]); r = r.slice(0, MANY)
	for id: int in man: if not id in r and known.has(id): r.append(id) # nobody vanishes while you look: those already here finish what they came for
	return r

func _beside(bed: Vector3) -> Vector3: ## the nearest bit of floor on the way to the middle of the room
	if home:
		var N: Dictionary = main.place.plan.meta.nav.nodes; var b := bed; var bd := 1e9; for k: String in N: var q := Vector3(N[k][0], N[k][1], N[k][2]); if q.y < 0.3 and q.distance_to(bed) < bd and not k.begins_with("hut"): bd = q.distance_to(bed); b = q
		return b
	var mid: Vector3 = _v("barrack_c") if _v("barrack_c") else bed; mid = spots.barrack_a[0] if mid.distance_to(bed) > 12 else mid
	for i in range(1, 9): var p := bed.lerp(mid, i / 8.0); p.y = 0.6; if sim.floor_at(p) < 0.3: return Vector3(p.x, sim.floor_at(p), p.z)
	return mid

func _hold(id: int, p: Dictionary, e: Dictionary) -> void: ## swords stay on the wall unless the work needs one
	if id == me(): return
	var q := sim.night_who(man[id]); var tool_: String = e.get("tool", ""); var w := -1; var s := -1
	if String(p.job) in ARMED and not e.has("lie") and not q.is_empty():
		if q.weapon != "": w = Assets.model(sim, main.place.models, q.weapon)
		if q.shield != "": s = Assets.model(sim, main.place.models, q.shield)
	elif tool_ != "": w = Assets.model(sim, main.place.models, tool_)
	sim.arm(man[id], w, s)

func lost() -> bool: _read(); return _done_for() ## there is no longer a body here that is yours
func follow(now := false) -> void: ## seen from above while the slate runs the hours: they go where the week has them
	if not now and int(week.w.info().hour) == seen: return
	seen = int(week.w.info().hour); for id: int in man.keys(): if sim.day_of(man[id]).get("gone", false): who.erase(man[id]); man.erase(id)
	_look_round(); main.set_day()

func _gate() -> Vector3: var g: Variant = _v("gate_in"); return g if g else spots.yard[0]
func _abroad(out: bool, p: Dictionary) -> void:
	if out:
		var with := PackedStringArray(); if int(p.get("party", -1)) >= 0: for id: int in known: if id != int(p.id) and int(known[id].get("party", -1)) == int(p.party) and known[id].state == "out": with.append(known[id].name)
		if not away:
			tale = ""; quick = 0; asleep = false; main.hero.active = false; main.hero.hush(); foot = ""; bell = {}
			if man.has(me()): sim.day_send(man[me()], {"at": _gate(), "room": 0.6, "task": EASE})
		away = true; var many := with.size(); var w := "" if many == 0 else " with " + with[0] if many == 1 else " with " + ", ".join(with.slice(0, mini(many, 5) - 1)) + " and " + (with[many - 1] if many <= 5 else "%d others" % (many - 4))
		main.ui.gone("%s\n\n%s\n%02d:00, day %d" % ["Hiding in the woods, and the fort is theirs" if p.state == "hiding" else "Beyond the walls, " + str(p.jobSay) + w + ". " + str(p.place).left(1).to_upper() + str(p.place).substr(1) + ".", tale, int(week.w.info().clock), int(week.w.info().day)])
	elif away:
		away = false; main.ui.gone(""); if man.has(me()): var g := _gate(); sim.put_man(man[me()], Vector3(g.x, sim.floor_at(g + Vector3.UP * 0.5), g.z)); main.hero.active = on
		main.ui.say("Back through the gate, on your own feet." if p.state in ["awake", "asleep"] else "", 4.0)

func stop() -> void: week.w.order("feet", [me()]); on = false; away = false; main.ui.gone(""); quick = 0; asleep = false; lids = 0; nodding = 0; main.ui.dark.modulate.a = 0.0; main.ui.eyes(0.0); week.w.order("onFoot", [0])

func _heavy(d: float) -> void: ## standing guard in the dark without sleep. Walking, turning and talk hold it off; standing still lets it in
	var p: Dictionary = known.get(me(), {}); var n := clampf((0.45 - float(p.get("rest", 1.0))) / 0.35, 0, 1) if p.get("job", "") == "guard" and week.w.info().dark else 0.0
	if nodding > 0:
		nodding += d; lids = minf(1.0, lids + d); main.ui.eyes(lids)
		if nodding > 5.0 and not caught: caught = true; week.w.order("nod", [me()])
		return
	var h: Node3D = main.hero; var stir := clampf(Vector2(h.last.get("move", Vector2.ZERO)).length(), 0, 1) + clampf(absf(angle_difference(facing, h.yaw)) / maxf(d, 0.001) * 0.4, 0, 0.7); facing = h.yaw
	if n <= 0 or main.ui.voice_t > 0: lids = move_toward(lids, 0.0, d * 0.5)
	else: lids = clampf(lids + d * (n * (0.05 if quick > 0 else 0.028) - stir * (0.34 - 0.2 * n)), 0, 1)
	var shown := lids * (0.72 + 0.28 * sin(main.clock * 0.9) * (1.0 - lids)) if lids > 0.12 else 0.0; main.ui.eyes(shown)
	if lids >= 1.0: nodding = 0.01; caught = false; asleep = true; quick = 0

func _start_up(t: String) -> void: ## awake again, on your feet
	if nodding <= 0: return
	nodding = 0; lids = 0.35; asleep = false; if caught: week.w.order("woke", [me()])
	main.ui.say(t, 3.5); main.hero.shake = 0.3

func tick(d: float) -> void:
	if not on: return
	if away: main.hero.active = false; main.ui.dark.modulate.a = minf(1.0, main.ui.dark.modulate.a + d * 1.4); left -= d * 13.0
	else: _heavy(d)
	if nodding > 0 and Vector2(main.hero.last.get("move", Vector2.ZERO)).length() > 0.2: _start_up("You jerk awake on your feet. How long was that?")
	for id: int in man.keys():
		var o: Dictionary = sim.day_of(man[id]); if o.get("there", false) and was.get(id, {}).get("leave", 0): sim.day_drop(man[id]); o.gone = true
		if o.get("gone", false): who.erase(man[id]); man.erase(id)
	for b: int in carry.keys():
		if not sim.man(b).dead and seen_at.x < 1e8 and _far(sim.man(b).pos, 26.0 if sim.man(b).lame else 90.0): sim.day_drop(b)
		if sim.man(b).dead or sim.day_of(b).get("gone", false): var c: int = carry[b]; carry.erase(b); who.erase(b); if man.get(c, -1) == b: man.erase(c); was.erase(c)
	if held and not away: _watched(d); if not on: return
	if not held and not away and not home: _outside(d); if not on: return
	if not bell.is_empty(): # the week stands still until it is known whether you come
		bell_t -= d; if foot == "yard": _run_back()
		elif bell_t <= 0: _missed()
		return
	left -= d * (18.0 if asleep else 14.0 if quick > 0 else 1.0)
	if quick > 0 and Vector2(main.hero.last.get("move", Vector2.ZERO)).length() > 0.2: quick = 0; main.ui.say("You shake yourself awake.", 2.0)
	if asleep and nodding <= 0: main.ui.dark.modulate.a = minf(1.0, main.ui.dark.modulate.a + d * 1.6)
	if left > 0: return
	left += HOUR; hour()

func hour() -> void: ## one hour of the week
	if week.w.over(): stop(); ended.emit(); return
	if week.w.waiting(): _alarm(); return
	week.w.step(); if week.w.waiting(): _alarm(); return
	week.save(); _look_round(); var heavy := _news()
	if _done_for(): stop(); slate.emit(); return
	if asleep or quick > 0:
		if heavy: quick = 0; wake("Somebody is shaking you.")
		elif asleep and not week.w.info().dark and int(week.w.info().clock) >= 6 and int(week.w.info().clock) < 18: wake("Morning.")
	main.set_day()

func _alarm() -> void: ## a fight. Here, it is yours; far off, you hear how it went
	if OS.has_environment("DBG"): var q: Dictionary = week.w.due(); print("   -- ms ALARM ", q.what, " met ", q.get("met"), " att ", q.attacker, " flesh ", week.in_flesh(q), " me in it ", q.men.filter(func(m: Dictionary) -> bool: return int(m.id) == me()).size(), " foot ", foot, " zones ", q.zones.map(func(z: Dictionary) -> String: return z.say).slice(0, 3), " hour ", week.w.info().hour)
	var f: Dictionary = week.w.due(); if _round_you(f): _break(f); return
	if week.in_flesh(f) and (not held or week.at_home(f) == home): _called(f); return
	week.w.settle_fast(); _look_round(); _news(); main.set_day(); if _done_for(): stop(); slate.emit()

func _round_you(f: Dictionary) -> bool: return bool(f.get("met", false)) and week.side == 0 and not held and not home and not away and not foot in ["", "yard"] and man.has(me()) and f.men.any(func(m: Dictionary) -> bool: return int(m.id) == me())
func _break(f: Dictionary) -> void: ## it comes to you where you stand, among whoever is there (6.9, 13.10, 14.5). No other ground, no dark moment: these people, this street
	quick = 0; if asleep: wake("Somebody is shouting.")
	var vill: bool = foot in ["houses", "brewhouse"]; var mine: Vector3 = sim.man(man[me()]).pos; var at: Vector3 = spots.houses[0] if vill else Vector3(mine.x, main.place.hill(mine.x, mine.z), mine.z); var S: Dictionary = main.place.country.info.sites
	var way := Vector3(S.camp.x - at.x, 0, S.camp.z - at.z).normalized() if S.has("camp") else Vector3.BACK; var from := _open_side(at, way, 64.0 if vill else 46.0); week.fight = f
	var foes: Array = []; var civil := PackedInt32Array(); var plain := {}; for m: Dictionary in f.men: if m.get("civil", false): plain[int(m.id)] = 1
	for m: Dictionary in f.men:
		var id := int(m.id)
		if int(m.side) == 1:
			m = m.duplicate(); var n: String = m.name; while week.here.has(n) and int(week.here[n]) != id: n += " the younger"
			m.name = n; week.here[n] = id; if week.looks.has(str(id)): m.who = week.looks[str(id)]
			if week.ways.has(str(id)): m.ways = week.ways[str(id)]
			foes.append(m)
		elif man.has(id) and id != me() and not plain.has(id): var q := sim.night_who(man[id]); if not q.is_empty(): sim.arm(man[id], Assets.model(sim, main.place.models, q.weapon) if q.weapon != "" else -1, Assets.model(sim, main.place.models, q.shield) if q.shield != "" else -1) # whatever they were at, the sword is on their belt
	foes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.skill) + (8.0 if a.get("officer", false) else 0.0) > float(b.skill) + (8.0 if b.get("officer", false) else 0.0))
	for id: int in man: if id != me() and (plain.has(id) or folk.has(id)): civil.append(man[id])
	var rob := PackedVector3Array(); var hide := PackedVector3Array(); for k: String in main.place.hamlet.plan.meta.nav.nodes if vill else {}: (rob if k.ends_with("f") else hide if k.ends_with("b") else PackedVector3Array()).append(_in_village(k))
	var mood: Dictionary = main.moods.now; on = false; week.w.order("feet", [me(), foot]); main.brawl({"at": at, "from": from, "safe": _v("south_out") if vill else at + (at - from), "far": 78.0 if vill else 60.0, "most": 12, "brk": float(f.get("brk", 0.3)), "length": 260.0, "moon": 0.1 if _dark() else 0.95, "wet": mood.wet, "civil": civil, "rob": rob, "hide": hide}, foes, "Somebody shouts at the far end of the street." if vill else "You are not alone out here.")
func _open_side(at: Vector3, way: Vector3, far: float) -> Vector3: ## where they can come from on their own feet: the side of their camp if it is dry, or the next best
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2, PI]:
		var u := way.rotated(Vector3.UP, a); var ok := true; for i in range(2, 13): var p := at + u * far * i / 12.0; var r: Vector2 = sim.region_river(p.x, p.z); ok = ok and r.x > r.y + 2.0 and absf(main.place.hill(p.x, p.z) - at.y) < 3.0 + 0.3 * far * i / 12.0
		if ok: var q := at + u * far; q.y = main.place.hill(q.x, q.z); return q
	return at + way * far
func after(words_: String) -> void: ## it is over, and you are still standing there (7.6: nothing resets)
	for id: int in man.keys():
		var m := sim.man(man[id]); if m.dead or sim.day_of(man[id]).get("gone", false): who.erase(man[id]); man.erase(id); was.erase(id)
		elif m.lame: carry[man[id]] = id
	for i: int in sim.men():
		var m := sim.man(i); if int(m.side) != 1 or m.dead or sim.day_of(i).get("gone", false): continue
		carry[i] = -1; if not m.lame: var to: Vector3 = m.pos + (Vector3(m.pos) - Vector3(sim.man(man[me()]).pos)).slide(Vector3.UP).normalized() * 90.0; to.y = main.place.hill(to.x, to.z); sim.day_send(i, {"at": to, "wild": 1, "task": EASE}) # those who are left go their own way
	on = true; week.w.order("onFoot", [1]); left = HOUR; for id: int in was.keys(): if man.has(id) and id != me(): was.erase(id)
	_look_round(); week.save(); _news(); main.ui.say(words_, 6.0); main.set_day()

func _called(f: Dictionary) -> void: ## it is at the fort. Are you?
	if home or held or away or foot in ["", "yard"] or f.men.any(func(m: Dictionary) -> bool: return int(m.id) == me()): bell = {}; stop(); fight.emit(f); return
	bell = f; bell_t = 40.0; quick = 0; if asleep: wake("The bell.")
	main.sfx.ui("horn_roman", -20); main.ui.say("The bell. Thin with distance, and not stopping. They are at the walls, and you are out here.", 7.0)
func _run_back() -> void: ## and in at the gate behind the last of them
	bell = {}; week.w.order("join", [me()]); var f: Dictionary = week.w.due(); stop(); fight.emit(f)
func _missed() -> void: ## you stayed where you were. It went as it went
	bell = {}; week.w.settle_fast(); _look_round(); _news(); main.ui.say("The bell has stopped.", 5.0); main.set_day(); if _done_for(): stop(); slate.emit()

func _done_for() -> bool: var p: Dictionary = known.get(me(), {}); return p.is_empty() or p.get("state", "") in ["dead", "gone"] or (p.get("state", "") == "held") != held

func wake(t: String) -> void:
	if nodding > 0: _start_up(t)
	if asleep: asleep = false; main.ui.say(t, 3.0)

func _news() -> bool: ## what happened in the last hour reaches you from whoever is nearest. True if it was serious
	if held: return false # nobody tells you anything
	var l: Variant = week.w.read("log", week.side, maxi(told, 0)); if not l is Array: return false
	var best := {}; for e: Dictionary in l:
		if told >= 0 and int(e.n) >= told and int(e.weight) >= 2 and int(e.weight) >= int(best.get("weight", 0)): best = e
	var first := told < 0; for e: Dictionary in l: told = maxi(told, int(e.n) + 1)
	if first or best.is_empty(): return false
	if away: tale = str(best.say); if known.has(me()): _abroad(true, known[me()])
	if away: return int(best.weight) >= 4
	var b := _nearest(9.0); if b >= 0 and not asleep: main.ui.hear(sim.man(b).name, str(best.say))
	elif int(best.weight) >= 4: main.ui.say(str(best.say), 5.0)
	return int(best.weight) >= 4

# ---------------------------------------------------------------- speaking to people
func _nearest(r: float, ahead := false) -> int:
	var h: Node3D = main.hero; var m := sim.man(h.id); var p: Vector3 = m.pos; var best := -1; var bd := r; var f := Vector3(sin(h.yaw), 0, cos(h.yaw))
	for b: int in who:
		if b == h.id: continue
		var q: Vector3 = sim.man(b).pos; var v := q - p; if absf(v.y) > 1.6: continue
		var d := v.length(); if ahead and d > 0.7 and v.normalized().dot(f) < 0.45: continue
		if d < bd: bd = d; best = b
	return best

func words() -> String: ## what F would do now
	if not on or asleep or away: return ""
	if held: return _held_words()
	if not bell.is_empty(): return "F   run for the gate"
	var b := _nearest(2.3, true); if b >= 0: return "F   speak to %s, %s" % [sim.man(b).name, _doing(known.get(who[b], {}))]
	var w := _work(); if w != "": return "F   lend a hand: " + w
	var o := _chance(); if o != "": return "F   " + str(CHANCE.get(o, o))
	var j := _journey(); if not j.is_empty(): return "F   " + str(j[1])
	if _by_bed(): return "F   sleep"
	var u: String = sim.night_state().get("use", ""); return "" if u == "" else "F   " + u

func _doing(p: Dictionary) -> String: return str(p.get("jobSay", "")) if p.get("state", "") != "asleep" else "asleep"

func _by_bed() -> bool:
	var p: Vector3 = sim.man(main.hero.id).pos; for b: Array in main.place.plan.meta.romans.beds: if Vector2(p.x - b[0], p.z - b[1]).length() < 1.2 and p.y < 2.2: return true
	return false

func _work() -> String: ## the work going on where you stand
	var p: Vector3 = sim.man(main.hero.id).pos; for id: int in known:
		if not man.has(id) or id == me(): continue
		var k: Dictionary = known[id]; if not DO.has(k.job) or k.job in ["idle", "captive", "rest"] or k.state != "awake": continue
		if Vector3(sim.man(man[id]).pos).distance_to(p) < 3.4 and known.get(me(), {}).get("job", "") != k.job: return k.jobSay
	return ""

func asked(what: String) -> void:
	if not on or away: return
	if asleep: wake("You jerk awake on your feet. How long was that?" if nodding > 0 else "You lie there a moment, listening."); return
	if held:
		if what == "use": _held_use()
		return
	if what != "use": sim.night_order(main.hero.id, int(what)); return
	if not bell.is_empty(): main.ui.dark.modulate.a = 1.0; _run_back(); return
	var b := _nearest(2.3, true); if b >= 0: speak(b); return
	var w := _work()
	if w != "":
		for id: int in known: if known[id].jobSay == w: var bad: String = week.w.order("chooseJob", [me(), known[id].job]); main.ui.say(bad if bad != "" else "You will be %s." % w, 3.5); known[me()].job = known[id].job; return
	var o := _chance(); if o != "": var no: String = week.w.order("chooseJob", [me(), o]); main.ui.say(no if no != "" else "You set to work.", 3.5); known[me()].job = o if no == "" else known[me()].job; return
	var j := _journey(); if not j.is_empty(): _travel(j[0]); return
	if _by_bed(): asleep = true; main.ui.say("You sleep.", 2.0); return
	sim.night_use(main.hero.id)

# ---------------------------------------------------------------- outside (14.2, 14.5)
const CHANCE := {"wood": "cut firewood here", "timber": "fell timber here", "forage": "look for roots and herbs", "hunt": "hunt here", "scout": "lie up here and watch their side", "fish": "fish here", "talk": "talk to the village for the fort", "trade": "trade for the fort"}
const WHERE := {"wood": "the woods", "moor": "the open ground", "bog": "the bog", "river": "the river", "houses": "the village", "old_fort": "the dead fort"}
func _where() -> String: ## what the week calls the ground under your feet
	var p: Vector3 = sim.man(main.hero.id).pos; var L: Dictionary = main.place.land; if maxf(absf(p.x) - L.x, maxf(p.z - L.z1, L.z0 - p.z)) < 6.0: return "yard"
	var S: Dictionary = main.place.country.info.sites; if S.has("village") and maxf(absf(p.x - S.village.x) - S.village.rx, absf(p.z - S.village.z) - S.village.rz) < 4.0: return "brewhouse" if spots.has("brewhouse") and p.distance_to(spots.brewhouse[0]) < 5.0 else "houses"
	if S.has("old_fort") and Vector2(p.x - S.old_fort.x, p.z - S.old_fort.z).length() < 34.0: return "old_fort"
	var r: Vector2 = sim.region_river(p.x, p.z); if r.x < r.y + 9.0: return "river"
	for k: String in ["wood", "bog", "moor"]: if S.has(k) and Vector2(p.x - S[k].x, p.z - S[k].z).length() < float(S[k].rx): return k
	return "road"
func _chance() -> String: ## work there is out here that you are not doing already. What you have been told to do comes first
	var l: Array = HANDS.get(foot, []); if l.is_empty() or known.get(me(), {}).get("job", "") in l: return ""
	return l[int(week.w.info().day) % l.size()]
func _journey() -> Array: ## the long empty road, walked in a moment (14.2): out to the work you have been given, or home again
	if held or home: return []
	var p: Vector3 = sim.man(main.hero.id).pos; if foot == "yard":
		var g: Variant = _v("south_out"); if g == null or p.distance_to(g) > 5.0: return []
		var job: String = known.get(me(), {}).get("job", ""); for k: String in HANDS: if job in HANDS[k] and spots.has(k): return [k, "walk out to " + str(WHERE.get(k, k))]
		return ["houses", "walk down to the village"] if spots.has("houses") else []
	if foot in ["houses", "brewhouse"] and spots.has("road_in") and p.distance_to(spots.road_in[0]) < 5.0 or foot in ["wood", "moor", "bog", "river", "old_fort"] and known.get(me(), {}).get("job", "") in HANDS.get(foot, []): return ["yard", "walk back to the fort"]
	return []
func _travel(to: String) -> void: ## the way is as long as it is, and the clock knows it
	var p: Vector3 = sim.man(main.hero.id).pos; var g: Vector3 = _v("south_out"); var q: Vector3 = g if to == "yard" else spots.get("road_in" if to == "houses" else to, spots[to])[0]; if to in WILDS: q += (-q * Vector3(1, 0, 1)).normalized() * 6.5
	q.y = maxf(main.place.hill(q.x, q.z), sim.floor_at(Vector3(q.x, main.place.hill(q.x, q.z) + 1.5, q.z)))
	main.ui.dark.modulate.a = 1.0; week.w.order("feet", [me(), "road"]); left -= Vector2(p.x - q.x, p.z - q.z).length() / 3.0 # at the pace of somebody with a reason to hurry
	while left <= 0: # and the hours go by on the road, with all that happens in them
		left += HOUR; hour(); if not on or away: return
		if not bell.is_empty(): break
	if not bell.is_empty() and to == "yard": _run_back(); return
	if to == "houses": main.place.village_up(true)
	main.place.country.look_from(q, true); sim.put_man(main.hero.id, q + Vector3(0, 0.05, 0)); seen_at = q; foot = ""; out_t = 0; _outside(1.0); _placing(true); main.view.sync(0); main.view.settle()
	if main.log_: main.log_.append("%6.2f  you walk to %s" % [main.clock, to])
func _outside(d: float) -> void: ## several times a second: where are you, who is near, and who has seen you
	out_t -= d; if out_t > 0: return
	out_t = 0.4; var p: Vector3 = sim.man(main.hero.id).pos; if p.distance_to(seen_at) > 12.0: var was_far := seen_at.x < 1e8; seen_at = p; if was_far: _placing(true)
	var f := _where(); if f != foot:
		if foot == "yard": main.ui.say("Outside the walls." if not _dark() else "Outside the walls, in the dark.", 3.0)
		elif foot != "" and f == "yard": main.ui.say("Under the walls again.", 3.0)
		foot = f; week.w.order("feet", [me(), f])
	var S: Dictionary = main.place.country.info.sites; if not S.has("camp") or week.side == 1: return
	var c := Vector2(p.x - S.camp.x, p.z - S.camp.z).length(); if S.has("home"): c = minf(c, Vector2(p.x - S.home.x, p.z - S.home.z).length() - 10.0)
	if c > 190.0: wary = 0; return
	if wary == 0: wary = 1; main.ui.say("Smoke ahead, and a great deal of it. Theirs.", 4.5)
	if c < 120.0 and wary == 1: wary = 2; main.ui.say("Somebody whistles, off to your left. It is answered from your right.", 4.5)
	if c < 70.0: main.ui.dark.modulate.a = 1.0; week.w.order("taken", [me()]); main.tell = "They were lying in the heather, and you had walked past the first of them."; _leave_pit()

func settle() -> void: quick = 0.0 if quick > 0 else 1.0; main.ui.say("You settle in and let the time go by." if quick > 0 else "You look up.", 3.0)

func speak(b: int) -> void:
	var id: int = who[b]; var line := say_for(id); var p: Dictionary = known.get(id, {}); main.ui.hear(str(p.get("name", sim.man(b).name)), line)
	if main.log_: main.log_.append("%6.2f  %s: %s" % [main.clock, p.get("name", ""), line])

func say_for(id: int) -> String: ## something true, not said already today, the pressing things first
	var p: Variant = week.w.read("person", 0, id); if not p is Dictionary: return "..."
	if p.state == "asleep": return _one(talk.asleep, id)
	var l: Array = []; var add := func(k: String, weight: float, fill := {}) -> void: for t: String in talk.get(k, []): l.append([weight, t, fill])
	var worst := 0.0; for w: Dictionary in p.wounds: worst = maxf(worst, float(w.deep))
	if worst > 0.45: add.call("badly_hurt", 9.0)
	elif worst > 0.1: add.call("hurt", 5.0)
	if str(p.ill) != "": add.call("ill", 7.0)
	if p.grief > 0.35: add.call("grief", 8.0)
	if p.fear > 0.45: add.call("fear", 6.0)
	if p.drunk > 0.4: add.call("drunk", 7.0)
	if p.rest < 0.3: add.call("tired", 5.0)
	if p.food < 0.45: add.call("hungry", 5.0)
	if p.warm < 0.4 or p.wet > 0.6: add.call("cold", 5.0)
	add.call("low" if p.mood < 0.38 else "good" if p.mood > 0.62 else "steady", 2.5)
	for t: String in talk.jobs.get(p.job, []): l.append([3.3, t, {}])
	if str(p.loves) == str(p.jobSay): add.call("loves_job", 4.0)
	if str(p.hates) == str(p.jobSay): add.call("hates_job", 4.5)
	for c: Dictionary in p.close:
		if int(c.who) == me(): continue
		var h: String = c.how; add.call("love" if "loves" in h or "married" in h else "rival" if "cannot stand" in h else "drilled" if "beside" in h else "friend" if "friend" in h else "", 3.0, {"name": c.name})
		if float(c.get("owes", 0)) > 0.3: add.call("owes", 3.0, {"name": c.name})
	for h: String in p.heard: if not h.contains(p.name): add.call("heard", 3.6, {"say": h}); break
	for m: Dictionary in p.memories: if not str(m.say).contains(p.name) and float(m.weight) > 0.3: add.call("memory", 3.2, {"say": m.say}); break
	add.call("thing_feared", 2.0, {"thing": p.afraidOf}); for t: String in talk.days.get(str(int(week.w.info().day)), []): l.append([2.8, t, {}])
	var had: Array = said.get(id, []); var best: Array = []; var bs := -1.0
	for x: Array in l:
		var s: float = x[0] * rng.randf_range(0.6, 1.4) * (0.03 if x[1] in had else 0.45 if x[1] in lately else 1.0); if s > bs: bs = s; best = x
	had.append(best[1]); if had.size() > 14: had.pop_front()
	lately.append(best[1]); if lately.size() > 16: lately.pop_front()
	said[id] = had; var t: String = best[1]; var fill: Dictionary = best[2].duplicate(); fill.me = str(known.get(me(), {}).get("name", "friend")); if fill.has("thing"): fill.Thing = str(fill.thing).left(1).to_upper() + str(fill.thing).substr(1)
	return t.format(fill)

func _one(l: Array, id: int) -> String: return l[id % l.size()]

func mood() -> String: return week.mood()

# ---------------------------------------------------------------- in their hands (13.8)
func _pit() -> Array: return spots["camp_pit" if home else "lockup"]
func _in_pit(p: Vector3) -> bool: var c: Array = _pit(); return Vector2(p.x - c[0].x, p.z - c[0].z).length() < float(c[1]) + 1.9
func _dark() -> bool: return bool(week.w.info().dark)
func _enemy(b: int) -> bool: return their.get(who.get(b, -1), week.side) != week.side
func _knows() -> bool: return str(week.w.order("tongues", [me()])) != ""
func _edge(p: Vector3) -> float: var h: Array = main.place.land.hole; return maxf(maxf(h[0] - p.x, p.x - h[1]), maxf(h[2] - p.z, p.z - h[3])) ## how far past the last of their ground: below nothing, still on it
func _tools(p: Vector3) -> bool: ## somewhere things with an edge are left lying
	for k: String in ["forge", "camp_store", "pens"] if home else ["workshop", "cookhouse", "stable"]: if spots.has(k) and Vector2(p.x - spots[k][0].x, p.z - spots[k][0].z).length() < 3.2: return true
	return false

func _held_words() -> String:
	var p: Vector3 = sim.man(main.hero.id).pos; if hue > 0: return "Run"
	var b := _nearest(2.3, true); if b >= 0 and not _enemy(b): return "F   speak to %s, a prisoner too" % sim.man(b).name
	if b < 0 and not blade and _tools(p): return "F   take a knife" if eyes < 0.05 else "Somebody is looking"
	if b >= 0 and not set_ and not _dark() and _in_pit(p): return "F   show them you will work"
	if _nearest(6.0) >= 0 and _enemy(_nearest(6.0)) and heard_at != int(week.w.info().hour): return "F   listen"
	return "F   sleep" if _in_pit(p) and _dark() else ""

func _held_use() -> void:
	var p: Vector3 = sim.man(main.hero.id).pos; if hue > 0: return
	var b := _nearest(2.3, true); if b >= 0 and not _enemy(b): speak(b); return
	if b < 0 and not blade and _tools(p):
		if eyes >= 0.05: main.ui.say("Not while they are looking.", 2.5); return
		blade = true; sim.arm(man[me()], Assets.model(sim, main.place.models, "knife"), -1); main.ui.say("A knife, left lying. If they see it in your hand they will not want you back alive.", 5.0); return
	if b >= 0 and not set_ and not _dark() and _in_pit(p): set_ = true; main.ui.hear("One of them", "He looks at your hands, and jerks his chin at the wood pile. You are to carry."); return
	var n := _nearest(6.0); var h: int = week.w.info().hour
	if n >= 0 and _enemy(n) and heard_at != h:
		heard_at = h; if not _knows(): main.ui.hear("They", ["Low voices. One of them laughs and nobody else does.", "Fast, hard words. You catch the name of your own fort, twice.", "He is asking for something. Whoever it is says no.", "They stop talking when they see you listening."][h % 4]); return
		var r: PackedStringArray = str(week.w.order("listen", [me()])).split("|", true, 1); if r.size() < 2: main.ui.hear("They", "Food, and whose turn it is, and somebody's sister."); return
		if not int(r[0]) in heard: heard.append(int(r[0]))
		main.ui.hear("One of them", r[1]); return
	if _in_pit(p) and _dark(): asleep = true; main.ui.say("You lie down with your back to the others.", 2.5)

func _watched(d: float) -> void: ## whoever is awake and can see you wonders what you are doing there. By day, if they have put you to work, much less
	var hid: int = main.hero.id; var m := sim.man(hid); var p: Vector3 = m.pos; var best := 0.0; var seer := -1; var dark := _dark(); if after_t > 0: after_t -= d
	if m.dead: week.w.order("slew", [_id_of(int(m.killer)), me(), 1]); _leave_pit(); return
	if hue > 0 and (m.lame or m.down): _caught(); return
	for b: int in who:
		if b == hid or not _enemy(b): continue
		var q := sim.man(b)
		if (q.dead or q.blood < 0.93) and not slain.has(b):
			slain[b] = 1; var seen_by := hue > 0; for o: int in who: if o != b and _enemy(o) and known.get(who[o], {}).get("state", "") == "awake" and _sees(sim.man(o), p, 14.0 if not dark else 7.0) > 0: seen_by = true
			if q.dead: slain[b] = 2; week.w.order("slew", [me(), who[b], int(seen_by)])
			if seen_by or not q.dead: _cry(b)
		elif q.dead and slain.get(b, 0) == 1: slain[b] = 2; week.w.order("slew", [me(), who[b], int(hue > 0)])
		if q.dead or known.get(who[b], {}).get("state", "") != "awake": continue
		var k := _sees(q, p, (16.0 if not dark else 7.5) * (0.55 if main.hero.last.get("crouch", false) else 1.0)); if known[who[b]].job in ["jail", "guard"]: k *= 1.7
		if k > best: best = k; seer = b
	if _edge(p) > -1.0 and p.y - sim.floor_at(p) < 1.6 and sim.floor_at(p) < 1.0: _away_home(); return
	if hue > 0: _hunted(d, p, best); return
	if _in_pit(p): eyes = move_toward(eyes, 0.0, d * 0.6); return
	if set_ and not dark and not blade: best *= 0.10 if _edge(p) < -4.0 else 0.8
	elif blade: best *= 1.5
	var was_ := eyes; eyes = clampf(eyes + (best * d * 0.9 if best > 0.0 else -d * 0.12), 0.0, 1.0)
	if was_ < 0.45 and eyes >= 0.45: main.ui.say("Somebody has stopped to look at you.", 2.5)
	if eyes >= 1.0: _cry(seer)

func _sees(q: Dictionary, p: Vector3, far: float) -> float: ## nothing hidden: distance, which way he faces, and what stands between
	var a: Vector3 = q.head; var v := p - a; var l := Vector2(v.x, v.z).length(); if l > far: return 0.0
	if Vector2(sin(q.yaw), cos(q.yaw)).dot(Vector2(v.x, v.z) / maxf(l, 0.01)) < (0.15 if l > 2.0 else -0.6): return 0.0
	return 1.15 - l / far if sim.ray(a, p + Vector3(0, 0.35, 0)) > 0.97 else 0.0

func _id_of(b: int) -> int: return int(who.get(b, -1))
func _cry(b: int) -> void:
	if hue > 0: return
	hue = 30.0; after_t = 0.0; quick = 0; asleep = false; main.sfx.at("horn_north" if home else "bell", sim.man(b).pos if b >= 0 else sim.man(main.hero.id).pos, 0.0); main.ui.hear("One of them", "He shouts, and others shout. You do not need the words." if not _knows() else "\"The prisoner! Stop him!\"")

func _hunted(d: float, p: Vector3, seen_: float) -> void:
	hue -= d * (0.4 if seen_ > 0 else 2.2); if after_t <= 0.0: # those nearest, and awake, come running
		after_t = 0.45; var l: Array = who.keys().filter(func(b: int) -> bool: return _enemy(b) and not sim.man(b).dead and known.get(who[b], {}).get("state", "") == "awake"); l.sort_custom(func(a: int, b: int) -> bool: return p.distance_squared_to(sim.man(a).pos) < p.distance_squared_to(sim.man(b).pos))
		for b: int in l.slice(0, 6): sim.day_send(b, {"at": p, "task": EASE, "run": 2 if blade else 1}); was[who[b]] = {"key": "after you"}
	var near_ := 0; for b: int in who: if _enemy(b) and not sim.man(b).dead and not sim.man(b).down and p.distance_to(sim.man(b).pos) < 1.15: near_ += 1
	grip = grip + d * near_ if near_ and not blade else 0.0; if grip > 0.6: _caught(); return
	if hue <= 0: hue = 0.0; eyes = 0.3; was.clear(); _look_round(); main.ui.say("They have lost you. They know that you are out.", 4.0)

func _caught() -> void:
	week.w.order("dragged", [me()]); hue = 0.0; eyes = 0.0; grip = 0.0; set_ = false; blade = false; heard_at = -1; main.ui.dark.modulate.a = 1.0; var c: Vector3 = _pit()[0]; var b: int = man[me()]
	sim.arm(b, -1, -1); sim.put_man(b, Vector3(c.x, sim.floor_at(c + Vector3.UP * 0.5) + 0.02, c.z)); was.clear(); _look_round(); main.ui.say("They drag you back by the hair, and somebody kicks you until he is tired of it.", 6.0); if _done_for(): stop(); slate.emit()

func _away_home() -> void: ## past the last of their ground, and nobody behind you
	if hue > 0: for b: int in who: if _enemy(b) and not sim.man(b).dead and sim.man(b).pos.distance_to(sim.man(main.hero.id).pos) < 4.0: return
	var l: String = "You run until you cannot, and then you walk. By the next hour you are home." if hue > 0 else "Nobody shouts. You walk until you cannot see their fires. By the next hour you are home."
	week.w.order("slip", [me(), heard]); main.tell = l + (" You have things to tell them." if not heard.is_empty() else ""); heard = []; _leave_pit()
func _leave_pit() -> void: stop(); slate.emit()
