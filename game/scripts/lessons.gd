class_name Lessons
extends RefCounted
## Shows one thing at a time, when it would help, until you have done it often enough (sections 8.1 and 19).

const SHIELD := 5
const DID := {35: "hilt", 36: "butt", 37: "butt", 38: "butt", 39: "choke", 42: "leap"} ## what is counted when it lands, not when the key goes down
var hero: Hero
var sim: LampWorld
var conf: Dictionary
var now := {}          ## the lesson on the screen
var shown := 0.0
var rest := 5.0        ## seconds of peace before the next one
var blocks := {}       ## how often each lately stopped a blow of mine
var was := {}          ## what I was doing a moment ago: a thing is counted when it starts

func _init(h: Hero, w: LampWorld) -> void: hero = h; sim = w; conf = Assets.json("data/lessons.json")

func words(t: String) -> String: ## {kick} -> Q
	for k: String in hero.conf.keys: if t.contains("{" + k + "}"): t = t.replace("{" + k + "}", hero.conf.keys[k][0])
	return t

func known(id: String) -> int: return int(Settings.data.learned.get(id, 0))

func hear(ev: Array) -> void: ## shields stopping things, both ways
	for e: Array in ev:
		if e[4] == hero.id and DID.has(int(e[0])): _did(DID[int(e[0])])
		if int(e[0]) != SHIELD: continue
		if e[4] == hero.id: blocks[e[5]] = int(blocks.get(e[5], 0)) + 1
		elif e[5] == hero.id: _did("block")

func _did(what: String) -> void:
	for l: Dictionary in conf.lessons:
		if l.did != what: continue
		var n := known(l.id)
		if n >= int(l.times): continue
		Settings.data.learned[l.id] = n + 1
		if n + 1 >= int(l.times):
			Settings.save_all()
			if now == l: now = {}; rest = 6.0

func _start(what: String, on: bool) -> void:
	if on and not was.get(what, false): _did(what)
	was[what] = on

func _facts() -> Dictionary: ## what is true around me
	var me := hero.info; var f := {}; var p: Vector3 = me.pos; var best := 1e9; var who := {}; var id := -1
	for m in sim.men():
		if m == hero.id: continue
		var q := sim.man(m); if q.side == me.side or q.dead or q.gone: continue
		var d := p.distance_to(q.pos)
		if q.down: if d < 1.3: f.fallen = true
		elif d < best: best = d; who = q; id = m
	f.near = best < 2.4; f.touching = best < 1.35; f.nose = best < 0.7 and bool(me.armed); f.held = int(me.get("held_by", -1)) >= 0; f.running = bool(hero.last.get("sprint", false)) and best > 3.0 and best < 8.0; f.mail = best < 5.0 and not f.nose; f.far = best > 5.0 and best < 12.0
	f.swinging = best < 2.6 and int(who.get("phase", 0)) == 1
	f.blocked = int(blocks.get(id, 0)) >= 2
	f.shoots = hero.shoots(); f.away = best > 5.0 and best < 45.0; f.throws = f.away and int(me.get("far", 0)) in [3, 4]; f.pouch = f.away and not f.shoots and bool(me.get("could", false)); f.crowded = f.shoots and best < 4.0; f.armed = me.armed and not f.shoots; f.shielded = me.shielded; f.unshielded = not me.shielded; f.emptyhand = not me.armed or not me.shielded
	f.holding = int(me.holding) > 0; f.winded = me.breath < 0.3
	return f

func tick(delta: float, loose: bool) -> String: ## the words to show, or nothing
	if hero.id < 0 or hero.info.is_empty() or hero.info.dead or not hero.active: now = {}; return ""
	var me := hero.info; var d := hero.last; var a := int(d.get("attack", 0))
	_start("cut", a == 1); _start("thrust", a == 2); _start("steer", a == 3); _start("aim", bool(me.held)); _start("pull", d.get("pull", false))
	_start("kick", d.get("kick", false) or d.get("bash", false)); _start("regrip", int(me.get("manner", 0)) > 0); _start("trip", d.get("trip", false)); _start("stomp", d.get("stomp", false)); _start("grab", int(me.holding) > 0); _start("cast", int(d.get("cast", 0)) == 1); _start("howl", d.get("howl", false)); _start("shoot", hero.drawing and hero.shoots()); _start("hurl", d.get("hurl", false)); _start("change", int(d.get("change", 0)) != 0); _start("rested", me.breath > 0.6 and was.get("low", false))
	was.low = me.breath < 0.3 or (was.get("low", false) and me.breath <= 0.6)
	if not Settings.data.hints: return ""
	if not now.is_empty():
		shown += delta
		if shown > 7.0: now = {}; rest = 5.0
	rest -= delta
	if now.is_empty() and rest <= 0:
		var f := _facts(); f.loose = loose; rest = 0.25
		for l: Dictionary in conf.lessons:
			if known(l.id) >= int(l.times): continue
			var all := true
			for w: String in l.when: all = all and f.get(w, false)
			if all: now = l; shown = 0; break
	return "" if now.is_empty() else words(now.say)
