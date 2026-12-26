extends Node3D
## The gate of the game: title, fight, end, again.

enum { TITLE, FIGHT, OVER }
var sim := LampWorld.new()
var place := Place.new()
var moods: Moods
var view: WorldView
var hero: Hero
var build: Builder
var lessons: Lessons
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
var night := false ## a whole night at the fort, not a fight on the road
var site := {}
var aloft := 0.0 # how long the camera has been up over the fort
var worn := false # a night leaves holes: the next fight starts from the fort as it was built
var ns := {}
var week: WeekRun ## the eight days being lived, or null
var slate: CanvasLayer ## the command view over them
var lapse: CanvasLayer ## the mornings of a finished week, one after the other (7.6)
var day: DayWalk ## the fort between fights, when you are down in it
var guests := {} ## the people the week sends into tonight
var heir := -1
var gone_t := 0.0
var told := {}
var wait_t := -1.0
var busy := false
const SKILL := [["new to it", 0.12], ["steady", 0.5], ["hardened", 0.92]]

func _ready() -> void:
	low = RenderingServer.get_current_rendering_method() == "gl_compatibility" or OS.get_environment("LOW") != ""
	Settings.load_all(); rng.randomize(); sim.helpers(clampi(OS.get_processor_count() - 2, 0, 4)) # the physics may use more than one core; the outcome is the same with any number
	if OS.get_environment("SEED") != "": rng.seed = int(OS.get_environment("SEED"))
	if OS.get_environment("MOOD") != "": mood = OS.get_environment("MOOD")
	look = Look.new(); add_child(look); cast = Assets.json("data/fighters.json"); sim.load_materials(Assets.text("data/materials.json"))
	_new_site()
	moods = Moods.new(low); add_child(moods); view = WorldView.new(sim); add_child(view); if place: view.on_ground(place.cover)
	hero = Hero.new(sim); add_child(hero); hero.asked.connect(_asked); build = Builder.new(sim, hero); lessons = Lessons.new(hero, sim); add_child(build); add_child(sfx); add_child(ui); ui.picked.connect(_picked)
	tcam.fov = 46; tcam.near = 0.08; tcam.far = 3600; add_child(tcam); var q: MeshInstance3D = hero.cam.get_child(0).duplicate(); tcam.add_child(q)
	look.changed.connect(func() -> void: place.quality(look.q))
	look.wear(hero.cam); look.wear(tcam); tcam.make_current(); set_mood(mood); picture(); view.settle(); go_title()
	if OS.get_environment("DEV") != "": dev = load("res://scripts/dev.gd").new(); dev.main = self; add_child(dev)

func _new_site(kind := "") -> void: ## a seed is a whole place: the ground, the fort and why it is weak
	site = {"seed": int(OS.get_environment("SITE")) if OS.get_environment("SITE") != "" else rng.randi_range(1, 99999), "kind": kind if kind != "" else OS.get_environment("KIND")}; _raise()

func _raise(home := false) -> void: ## a fresh place in a fresh world. home: the ground the Britons live on, from the same seed
	if week: week.turn_to(home)
	if place.text != "": sim.reset(); view.wipe(); remove_child(place); place.queue_free(); place = Place.new(); sim.load_materials(Assets.text("data/materials.json"))
	add_child(place); place.build(sim, week.home_seed() if home else site.seed, week.home_kind() if home else site.kind, low, {"seed": site.seed, "kind": site.kind, "home_seed": week.home_seed(), "home_kind": week.home_kind().trim_prefix("home:")} if week else {}); if view: view.on_ground(place.cover)
	worn = false; men.clear(); if hero: hero.id = -1 # nobody from the old world is in this one

func picture() -> void: ## quality and film settings reach everything from here
	look.apply(look.pick(), moods, get_viewport()); place.quality(look.q); view.detail(look.q.get("near", 1.0)); moods.apply(mood, place); RenderingServer.global_shader_parameter_set("bands", Settings.data.bands); place.reflect()

func set_mood(m: String) -> void:
	mood = m; moods.apply(m, place); if is_node_ready(): place.reflect()
	var s: Dictionary = moods.now.sound
	sfx.mood_mix = {"rain": s.rain, "wind": s.wind, "birds": s.birds, "fire": 0.35, "river": sfx.mood_mix.get("river", 0.0)}

func name_for(who: String, i: int) -> String:
	var l: Array = cast.names[cast[who].side]; return l[i % l.size()]

func spawn(who: String, s: int, at: Vector3, yaw: float, i: int) -> int:
	var c: Dictionary = cast[who]; var id := sim.spawn_man(Assets.model(sim, place.models, c.model), s, at, yaw, Assets.model(sim, place.models, c.get("sidearm", c.weapon)), Assets.model(sim, place.models, c.shield) if c.shield != "" else -1, name_for(who, i))
	if c.has("wears"):
		var k := PackedInt32Array(); for n: String in c.wears: k.append(Assets.model(sim, place.models, n))
		sim.equip(id, k, Assets.model(sim, place.models, c.shot) if c.has("shot") else -1, int(c.get("shots", 0)))
	men.append(id); return id

func go_title(keep := "") -> void:
	night = false; ns = {}; ui.prompt.text = ""
	if worn: _raise(); picture()
	state = TITLE; paused = false; hero.active = false; hero.id = -1; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; tcam.make_current(); _spar()
	_title(keep)

func _title(keep := "") -> void: ui.title_page(_words(), keep)
func _ways(keep := "") -> void: ui.ways_page(_words(), keep)
func _words() -> Dictionary:
	return ({"open": WeekRun.open_books().size(), "closed": WeekRun.closed_books().size(), "place": "%s.\n%s   Seed %d" % [place.plan.meta.title, place.plan.meta.story, site.seed], "mood": moods.now.title, "foes": ["one of them", "two of them", "three of them"][foes - 1], "skill": SKILL[Settings.data.skill][0], "scheme": hero.conf.schemes[Settings.data.scheme].title, "how": hero.conf.schemes[Settings.data.scheme].how + "\nWASD walk, Shift run, Ctrl low, E thrust, Q kick, R shield, V view, Esc pause."})

func _kinds(who: String) -> Array: ## everybody on that side who fights (11.2)
	return cast.keys().filter(func(k: String) -> bool: return not k.begins_with("_") and k != "names" and cast[k].side == who and cast[k].role != "helper")

func _spar() -> void: ## two strangers fight behind the title
	place.dress(); men.clear(); over_t = -1; var k := rng.randi()
	var st: Array = place.plan.meta.start; var ra := _kinds("roman"); var ba := _kinds("briton"); var a := spawn(ra[k % ra.size()], 0, Vector3(st[1][0], 0, st[1][1]), 0.0, k / 2 % 4); var b := spawn(ba[k / 7 % ba.size()], 1, Vector3(st[0][0], 0, st[1][1] + 2.6), PI, k / 5 % 4)
	sim.bot(a, 0.75, 0.7, b); sim.bot(b, 0.75, 0.7, a); view.settle()

var as_who := "" # somebody else of that side, in place of the first of them
func start(who: String) -> void:
	night = false; ns = {}; side = who; if worn: _raise(); picture()
	place.dress(); men.clear(); log_.clear(); trail.clear(); over_t = -1; clock = 0; speed = 1; paused = false; state = FIGHT
	var st: Array = place.plan.meta.start.duplicate(); if who == "roman": st = [[st[1][0], st[1][1], 0.0], [st[0][0], st[0][1], PI]]
	else: st = [[st[0][0], st[0][1], PI], [st[1][0], st[1][1], 0.0]]
	var me := spawn(as_who if as_who != "" else who, 0 if who == "roman" else 1, Vector3(st[0][0], 0, st[0][1]), st[0][2], 0); var k := rng.randi()
	sim.load_styles(Assets.text("data/styles.json")); var kinds := _kinds("briton" if who == "roman" else "roman")
	for i in foes:
		var kind: String = kinds[(k + i * 3) % kinds.size()]
		var f := spawn(kind, 1 if who == "roman" else 0, Vector3(st[1][0] + (i - (foes - 1) * 0.5) * 1.9, 0, st[1][1] + (i % 2) * 0.7), st[1][2], 1 + i); sim.bot(f, clampf(SKILL[Settings.data.skill][1] + rng.randf_range(-0.08, 0.08), 0, 1), 0.45 + 0.2 * Settings.data.skill, me); sim.manner(f, cast[kind].way)
	view.sync(0); view.settle(); hero.take(me, men[1]); hero.active = true; hero.cam.make_current(); hero.see(1.0); ui.clear(""); if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sim.set_gore([0.0, 0.45, 1.0][Settings.data.gore]); sfx.ui("horn_north" if who == "roman" else "horn_roman", -11); ui.say(hero.conf.schemes[Settings.data.scheme].how, 7.0)

func start_night(who: String) -> void: ## the whole of it: watch, alarm, walls, gate, fear, dawn
	if busy: return
	busy = true; ui.clear(""); ui.dark.modulate.a = 1.0; ui.say(place.plan.meta.story if who == "roman" else "Dark. No talking now.", 6.0); ui.hint.modulate.a = 1.0
	for i in 3: await get_tree().process_frame
	if mood == "summer_noon" or mood == "frost_dawn": mood = "storm_night"
	side = who; night = true; var camp: bool = guests.has("raid"); if worn or place.plan.meta.has("home") != camp: _raise(camp); picture()
	worn = true; men.clear(); place.dress(not guests.is_empty() and week.scars.size() > 0); log_.clear(); trail.clear(); over_t = -1; clock = 0; speed = 1; paused = false; heir = -1; told = {}; gone_t = 0
	var people := {"roster": Assets.text("data/fighters.json"), "names": Assets.text("data/names.json"), "styles": Assets.text("data/styles.json"), "model": func(n: String) -> int: return Assets.model(sim, place.models, n)} # the seed picks who is here
	if not guests.is_empty(): people["guests"] = JSON.stringify({"roman": guests.people[0], "briton": guests.people[1]}) # or the week does: its own people, by name
	var k: float = SKILL[Settings.data.skill][1]; var foe_skill := lerpf(0.3, 0.75, k); var pal := 0.55; var m: Dictionary = moods.now
	var set_ := {"side": 0 if who == "roman" else 1, "roman_skill": pal if who == "roman" else foe_skill, "briton_skill": foe_skill if who == "roman" else pal, "moon": m.get("moon", 0.1 if m.sky.has("moon") or "night" in mood else 0.95), "wet": m.wet}
	if not guests.is_empty(): set_.merge({"romans": guests.names[0].size(), "britons": guests.names[1].size(), "roman_skill": guests.skill[0], "briton_skill": guests.skill[1], "field_romans": WeekRun.field(guests.names[0].size(), guests.names[1].size())[0], "field_britons": WeekRun.field(guests.names[0].size(), guests.names[1].size())[1], "brk": guests.brk, "length": 420.0 + 6.0 * guests.names[1].size()}, true)
	if camp: set_.merge({"raid": guests.raid, "field_romans": 12, "field_britons": 15, "length": 300.0}, true)
	var me := sim.night_start(place.text, Assets.text("data/siege.json"), place.ground, rng.randi() & 0x7fffffff, set_, people, {"lantern": Assets.model(sim, place.models, "lantern"), "wall_stone": Assets.model(sim, place.models, "wall_stone")})
	var lived: bool = not guests.is_empty(); sim.works_start(Assets.text("data/works.json"), not lived or week.scars.is_empty())
	if lived: week.lay(sim, place)
	if not lived and not camp and rng.randf() < 0.45: sim.trap_set("wall_n", Assets.model(sim, place.models, "wall_log"), Assets.model(sim, place.models, "wall_gallows"))
	if not lived and not camp and rng.randf() < 0.45: sim.works_stand(JSON.stringify(Assets.json("data/builds.json").builds.filter(func(b: Dictionary) -> bool: return b.id == "platform")[0].stand), "wall_n", 0, 1, false)
	if not lived and not camp and rng.randf() < 0.6: sim.pots_hang("wall_n", Assets.model(sim, place.models, "wall_pot"), Assets.model(sim, place.models, "wall_fork"), 2) # this garrison had the time for it
	for i in sim.men(): men.append(i)
	view.sync(0); view.settle(); hero.take(me, -1); build.ready_for(0 if who == "roman" else 1); hero.active = true; hero.cam.make_current(); hero.see(1.0); state = FIGHT; ns = sim.night_state()
	sim.set_gore([0.0, 0.45, 1.0][Settings.data.gore]); if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	sfx.ui("horn_roman" if who == "roman" else "horn_north", -16); busy = false
	var with := _company(); log_.append("With you: " + with)
	if camp: ui.say(_errand_words(), 12.0); return
	ui.say("You command six. Two are asleep. Keep the lamp burning until dawn.\n" + with + "\n1 with me   2 at them   3 hold   4 fall back      F use   B build   Space climb" if who == "roman" else "You lead eight. Two ladders, a ram, and the dark. Stay low: the watch has eyes.\n" + with + "\n1 with me   2 attack now   3 wait   4 fall back      F take hold, use   Space climb   Ctrl low", 12.0)

const ERRANDS := {"burn": "burn what they are building", "steal": "take what you can carry from their stores", "free": "bring out the ones they took", "kill": "find %s, who holds the clans together, and kill them"}
func _errand_words() -> String: ## the only orders you get, in the voice of whoever is beside you
	if side == "briton": return "Something woke you. Lie still and listen.\nThey are your own people asleep all round you.\n1 to me   2 get them   3 stay put   4 to the fire      F wake them all"
	var r: Dictionary = guests.raid; var w: String = ERRANDS[r.aim]; if "%s" in w: w = w % r.target
	if r.rush: w = "burn the war camp, all of it"
	return "Their camp, and everybody in it asleep, or nearly. You are here to %s, and be gone.\n%s\n1 with me   2 now   3 down, wait   4 leave it, away      F do it, slip away   Space climb   Ctrl low" % [w, "There is nobody posted on this side. Over the bank, and back the same way." if ns.get("raid", {}).get("back", false) else "Along the edge of the trees, and back the same way."]

func _company() -> String: ## the people beside you tonight, by name and by trade
	var l := PackedStringArray()
	for i: int in men:
		var q := sim.night_who(i)
		if i != hero.id and not q.is_empty() and sim.man(i).side == (0 if side == "roman" else 1): l.append("%s, %s" % [q.name, q.title])
	return "; ".join(l) + "."

func _asked(what: String) -> void:
	if day and day.on and not paused: day.asked(what); return
	if not night or paused or state != FIGHT: return
	if what == "use":
		if heir >= 0: _carry_on(); return
		var did := sim.night_use(hero.id); if did != "": log_.append("%6.2f  you: %s" % [clock, did])
	elif not sim.man(hero.id).dead: sim.night_order(hero.id, int(what))

func _carry_on() -> void: ## you died; the night did not. Someone else has your place now
	if heir < 0 or not sim.night_take(heir): return
	hero.take(heir, -1); hero.active = true; ui.say("You are %s now." % sim.man(heir).name, 4.0); heir = -1; gone_t = 0; ui.prompt.text = ""

func _watch(delta: float) -> void: ## everything the night tells us, once a frame
	ns = sim.night_state(); if ns.is_empty(): return
	for i in sim.men(): if i >= men.size(): men.append(i) # somebody new has come running
	place.burning(ns.flames, ns.lamp); place.potted(ns.pots); place.airing(delta); var me := sim.man(hero.id); var here: Vector3 = hero.cam.global_position
	for s: Array in ns.said:
		var m := sim.man(s[0]); log_.append("%6.2f  %s: %s" % [clock, m.name, s[1]])
		if s[0] != hero.id and Vector3(m.pos).distance_to(here) < 26.0: ui.hear(m.name if m.side == (0 if side == "roman" else 1) else ("a Briton" if side == "roman" else "a Roman"), s[1])
	if ns.has("raid"): _watch_raid(ns.raid)
	elif not told.has("lamp") and not ns.lamp: told.lamp = 1; ui.say("The lamp is out." if side == "roman" else "Their lamp is out!", 4.0)
	if ns.lamp and told.has("lamp"): told.erase("lamp")
	if not told.has("alarm") and ns.alarm: told.alarm = 1; if side != ("roman" if not ns.has("raid") else "briton"): ui.say("They have seen us.", 3.0)
	var out_: bool = me.dead or me.lame; ui.prompt.text = ""
	if over_t >= 0: return
	if out_:
		gone_t += delta; hero.active = false if me.dead else hero.active; heir = sim.night_next(hero.id) if gone_t > 1.6 else -1
		if heir >= 0: ui.prompt.text = "F   carry on as %s" % sim.man(heir).name
	elif String(ns.get("use", "")) != "": ui.prompt.text = "F   " + ns.use
	if ns.result != 0: over_t = 0.0

func _watch_raid(r: Dictionary) -> void:
	if r.done and not told.has("done"): told.done = 1; if side == "roman": ui.say("It is done. Get back %s." % ("over the bank" if r.back else "to the trees"), 4.0)

func brawl(how: Dictionary, foes: Array, say: String) -> void: ## it has broken out round you, by day or by night, on the ground you stand on (6.9, 14.5)
	night = true; side = "roman"; told = {"lamp": 1}; over_t = -1; heir = -1; gone_t = 0; guests = {}; hero.calm = false; hero.hush()
	sim.night_break(how, {"roster": Assets.text("data/fighters.json"), "guests": JSON.stringify(foes)}); ns = sim.night_state(); view.sync(0); week.remember(sim); sfx.ui("horn_north", -18); ui.say(say + "\n1 with me   2 at them   3 hold   4 fall back      F use", 7.0)
func _end_brawl() -> void: ## and the day goes on, for whoever is left in it
	var me: int = week.w.info().player; var mine: bool = hero.id >= 0 and day.man.get(me, -1) == hero.id and not sim.man(hero.id).dead and not sim.man(hero.id).lame; var why: String = ns.why; night = false; over_t = -1; ui.prompt.text = ""
	var bad := week.finish_open(sim, ns); if bad != "": ui.say(bad, 5.0); week.w.settle_fast()
	sim.night_settle(); ns = {}; heir = -1
	if mine and not day.lost(): sim.night_take(hero.id); hero.calm = true; hero.active = true; day.after(why); return
	tell = why; await command_view()

func _end_night() -> void:
	if day: _end_brawl(); return
	if ns.has("raid"): _end_raid(); return
	state = OVER; hero.active = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; var won: bool = (ns.result == 1) == (side == "roman"); var r: int = 0 if side == "roman" else 1; ui.prompt.text = ""
	if ns.result == 1 and ns.t > ns.length: ui.dark.modulate.a = 1.0; set_mood("frost_dawn")
	var head := ("The lamp still burns" if ns.lamp else "You held, in the dark") if won and r == 0 else "The fort is yours" if won else "The lamp is out" if r == 0 else "They held"
	ui.end_night(won, head, ns.why, "Romans: %d dead, %d fled, %d cannot stand.  Britons: %d dead, %d fled, %d cannot stand.\nTheir plan was: %s.  %d minutes %d seconds." % [ns.dead[0], ns.fled[0], ns.lame[0], ns.dead[1], ns.fled[1], ns.lame[1], ns.plan, int(ns.t) / 60, int(ns.t) % 60], not guests.is_empty())

func _end_raid() -> void:
	state = OVER; hero.active = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; ui.prompt.text = ""; var done: bool = ns.raid.done; var won: bool = done == (side == "roman")
	var head: String = ("Done, and away" if won else "Not this time") if side == "roman" else ("They got nothing" if won else "They came into your own camp")
	ui.end_night(won, head, ns.why, "Romans: %d dead, %d fled, %d cannot stand.  Britons: %d dead, %d fled, %d cannot stand.  %d minutes %d seconds." % [ns.dead[0], ns.fled[0], ns.lame[0], ns.dead[1], ns.fled[1], ns.lame[1], int(ns.t) / 60, int(ns.t) % 60], not guests.is_empty())

func live_week(s: int, how := {}, again := false, book := "") -> void: ## eight days from this seed, or the ones you left. book: which of them
	week = WeekRun.new(); if book != "": week.path = book
	elif again and not WeekRun.open_books().is_empty(): week.path = WeekRun.open_books()[0]
	elif not again: week.path = WeekRun.new_book()
	var bad := week.open(); if bad != "": ui.say(bad, 6.0); week = null; return
	if again and not week.restore(): ui.say("Those eight days could not be opened.", 5.0); week = null; return
	if not again: 
		var c := Ui.choices(how); var r := int(c.rank); c.erase("rank"); if c.why == "": c.why = place.plan.meta.why
		c.kind = place.plan.meta.kind; week.begin(site.seed, s, r, c)
	if not again: week.site = site.duplicate()
	elif int(week.site.seed) != int(site.seed) or week.site.kind != site.kind: site = week.site.duplicate(); _raise(); picture()
	await command_view()

func relief() -> void: ## eight days are over, and they come (3.3, 3.4)
	if busy: return
	busy = true; var foot: bool = day != null and week.side == 0 and not day.lost() and hero.id >= 0 and not sim.man(hero.id).down; if slate: slate.queue_free(); slate = null
	if foot: _down_here()
	else:
		_day_over(); ui.clear(""); ui.dark.modulate.a = 1.0; for i in 3: await get_tree().process_frame
		if worn or place.plan.meta.has("home"): _raise()
		worn = true; men.clear(); night = false; ns = {}; hero.active = false; hero.id = -1; state = TITLE; week.turn_to(false)
		var nobody := {"roster": Assets.text("data/fighters.json"), "names": Assets.text("data/names.json"), "styles": Assets.text("data/styles.json"), "model": func(n: String) -> int: return Assets.model(sim, place.models, n), "guests": JSON.stringify({"roman": [], "briton": []})}
		sim.night_start(place.text, Assets.text("data/siege.json"), place.ground, 1, {"side": 0, "day": 1, "romans": 0, "britons": 0, "moon": 0.9, "wet": 0.2}, nobody, {"lantern": Assets.model(sim, place.models, "lantern"), "wall_stone": Assets.model(sim, place.models, "wall_stone")}) # the timber and the gates have to be there before what was done to them can be
		sim.works_start(Assets.text("data/works.json"), week.scars.is_empty()); week.lay(sim, place); picture(); place.dress(week.scars.size() > 0); view.sync(0); view.settle()
	set_mood("frost_dawn"); var r := Relief.new(self); add_child(r); r.start(foot); horns_ = r; busy = false
	while not r.over: await get_tree().process_frame
	busy = true; for i in 60: ui.dark.modulate.a = i / 60.0; await get_tree().process_frame
	horns_ = null; view.rise = Callable(); r.queue_free(); busy = false; worn = true; await command_view(true)
const WALK := 2 ## hours there, and as many back: "Everything can be reached and returned from within a day" (14.2)
var ruin: Ruin = null
func old_fort(n: int) -> void: ## out to the fort that burned, and home again (3.5, 14.5)
	if busy or not week or n < 0 or n >= week.before.size(): return
	busy = true; if slate: slate.queue_free(); slate = null
	_day_over(); ui.clear(""); ui.dark.modulate.a = 1.0; var turned := ""
	for i in WALK: if turned == "": week.w.step(); turned = "Word reaches you on the road, and you turn back." if week.w.waiting() or week.w.over() else ""
	if turned != "": busy = false; worn = true; await command_view(true); if slate: slate.tell(turned); return
	for i in 3: await get_tree().process_frame
	var b: Dictionary = week.before[n]; var here_ := site; site = {"seed": int(b.site.seed), "kind": str(b.site.kind)}; week.turn_to(false); _raise(); site = here_
	worn = true; men.clear(); night = false; ns = {}; guests = {}; log_.clear(); trail.clear(); over_t = -1; clock = 0; speed = 1; paused = false; heir = -1; gone_t = 0; set_mood(week.mood()); picture(); place.dress(true)
	ruin = Ruin.new(self, b); add_child(ruin); var up := ruin.start(); busy = false
	if up:
		for i in sim.men(): men.append(i)
		view.sync(0); view.settle(); hero.calm = true; hero.take(ruin.me, -1); _down_here(); hero.see(1.0); ui.say("%s. What is left of it.\nF read a marker, turn back   Tab go home" % str(b.get("said", "The old fort")), 8.0)
		while is_instance_valid(ruin) and not ruin.over: await get_tree().process_frame
		b.merge(WeekRun._pack({"scars": sim.scars_keep(place.ground, week.when(), {}), "graves": ruin.laid.graves, "plots": ruin.laid.plots}), true) # what you moved stays moved
	busy = true; for i in 40: ui.dark.modulate.a = i / 40.0; await get_tree().process_frame
	ruin.queue_free(); ruin = null; hero.active = false; hero.calm = false; hero.id = -1; state = TITLE; ui.prompt.text = ""
	for i in WALK: if not week.w.waiting() and not week.w.over(): week.w.step()
	busy = false; worn = true; await command_view(true)

func _week_done() -> void:
	if int(week.w.info().left) <= 0: await relief()
	else: await command_view()
func _down_here() -> void: hero.active = true; hero.calm = true; hero.hush(); hero.cam.make_current(); state = FIGHT; ui.clear(""); ui.prompt.text = ""; if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
var horns_: Relief = null
var tell := "" ## what is said first when you next stand somewhere

func command_view(again := false) -> void: ## run the place from above (7.2): your own people at their work below you, and the slate in your hand
	_day_over()
	if _alive_in_week() and not again:
		await walk_day()
		if day: _lift(); return
		if slate: return
	if worn: _raise(); picture()
	night = false; ns = {}; guests = {}; hero.active = false; hero.id = -1; state = TITLE; tcam.make_current(); _spar(); ui.clear(""); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; week.save(); week.seal(); _slate()

func _alive_in_week() -> bool: return week != null and not week.w.over() and int(week.w.read("status", 0).get("playerDead", 0)) == 0

func _lift() -> void: ## the camera leaves your body and goes up over the fort. The hours stop until you let them run
	day.stop(); hero.active = false; hero.hush(); state = TITLE; aloft = 0.0; tcam.global_transform = hero.cam.global_transform; tcam.make_current(); ui.clear(""); ui.prompt.text = ""; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; week.save(); _slate()

func _down() -> void: ## one button puts you back in your own body
	slate.queue_free(); slate = null; day.on = true; week.w.order("onFoot", [1]); day.follow(true); hero.active = true; hero.hush(); hero.cam.make_current(); hero.see(1.0); state = FIGHT; if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _slate() -> void:
	if slate: slate.queue_free()
	slate = CommandView.new(); slate.closed.connect(_leave_week); slate.night_asked.connect(_week_night); slate.onward.connect(_after); slate.horns.connect(relief); slate.lapse.connect(show_lapse); slate.mornings = LAPSE.any(week); slate.old_fort.connect(old_fort); slate.ruins = [] if week.sealed or week.w.over() else week.before.map(func(b: Dictionary) -> String: return str(b.get("said", "The old fort"))); add_child(slate); slate.thin(0.8 if day else 0.94); slate.open(week.w, week.side)

const LAPSE := preload("res://scripts/lapse.gd")
func show_lapse() -> void: ## walk through the eight days from a few spots that never move (3.4, 7.6)
	if lapse or not LAPSE.any(week): return
	if slate: slate.queue_free(); slate = null
	ui.clear(""); ui.visible = false; paused = true; lapse = LAPSE.new(self, week); lapse.closed.connect(_lapse_over, CONNECT_DEFERRED | CONNECT_ONE_SHOT); add_child(lapse)
func _lapse_over() -> void: remove_child(lapse); lapse.queue_free(); lapse = null; paused = false; ui.visible = true; worn = true; week.turn_to(false); await command_view(true)

func walk_day() -> void: ## down off the slate and into the yard, on your own feet (4.1)
	if busy: return
	busy = true; if slate: slate.queue_free(); slate = null
	ui.clear(""); ui.dark.modulate.a = 1.0; for i in 3: await get_tree().process_frame
	var mine_: Variant = week.w.read("person", week.side, int(week.w.info().player)); var held: bool = mine_ is Dictionary and mine_.get("state", "") == "held"; var home: bool = (week.side == 1) != held; side = "briton" if week.side == 1 else "roman"; night = false; ns = {}; guests = {}; if worn or home != place.plan.meta.has("home"): _raise(home)
	worn = true; men.clear(); picture(); day = DayWalk.new(self, week); add_child(day); day.fight.connect(_week_night); day.slate.connect(command_view); day.ended.connect(_week_done); mood = day.mood(); picture(); place.dress(week.scars.size() > 0); log_.clear(); trail.clear(); over_t = -1; clock = 0; speed = 1; paused = false; heir = -1; gone_t = 0
	busy = false; if not day.start(): _day_over(); ui.say("There is nobody for you to be.", 4.0); await command_view(true); return
	for i in sim.men(): men.append(i)
	view.sync(0); view.settle(); hero.calm = true; hero.take(day.man[day.me()], -1); hero.active = true; hero.cam.make_current(); hero.see(1.0); state = FIGHT
	if DisplayServer.get_name() != "headless": Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if day.held: ui.say("Your hands are tied, and then they are not. You are in %s, and somebody is watching.\nF speak, listen, take   Ctrl low   Z let the time go by" % ("the pit at their camp" if home else "the lock-up in their fort"), 8.0); return
	if tell != "": ui.say(tell, 8.0); tell = ""; return
	var i := week.w.info() as Dictionary; ui.say("Day %d, %02d:00. %s\nF speak, lend a hand, sleep   Tab the slate   Z let the time go by" % [int(i.day), int(i.clock), moods.now.get("say", "")], 7.0)

func _day_over() -> void: if day: week.keep(sim, place, day.who); day.stop(); day.queue_free(); day = null; hero.calm = false; ui.prompt.text = ""
func set_day() -> void: if day and day.mood() != mood: set_mood(day.mood())
func to_slate() -> void:
	if day and day.on: _lift()
	else: command_view()

func _leave_week() -> void:
	if _alive_in_week():
		if day and not day.lost(): _down()
		else: _day_over(); walk_day()
		return
	quit_week()

func quit_week() -> void:
	_day_over()
	if week: week.save()
	if slate: slate.queue_free(); slate = null
	go_title()

func _week_night(f: Dictionary) -> void: ## a fight has come to you. In the yard if it is at the fort, otherwise reckoned
	var walking := day != null; _day_over()
	if not f.has("zones"): f = week.w.due()
	if week.in_flesh(f): guests = week.to_night(f)
	if guests.is_empty() or guests.names[0].is_empty() or guests.names[1].is_empty(): # ground that is not built yet, or nobody left to meet
		guests = {}; week.w.settle_fast(); if slate: slate.back("It is over. Read what happened.")
		elif walking: await command_view(); slate.back("It is over. Read what happened.")
		return
	if slate: slate.queue_free(); slate = null
	set_mood(week.mood()); await start_night("roman" if week.side == 0 else "briton")
	var me: int = week.w.info().player; if night and hero.id >= 0 and int(week.here.get(sim.man(hero.id).name, me)) != me: ui.say(("You are still their prisoner, and you hear it all from there. It is %s who has to do it." if str(week.w.read("person", week.side, me).get("state", "")) == "held" else "You cannot stand tonight. It is %s who has to do it, and you hear all of it from where you lie.") % sim.man(hero.id).name, 9.0) # not yours to die in (13.7)

func _after(keep := "") -> void: ## it is over. What does your person do now? (3.5)
	if slate: slate.queue_free(); slate = null
	var w := week.w; var i: Dictionary = w.info(); var me: Dictionary = w.read("person", week.side, int(i.player)); var o := {"place": "%s, AD %d.  %s" % [i.title, int(i.year), i.end], "you": me.get("name", "You"), "left": week.has_left(), "briton": week.side == 1, "heir": ""}
	if me.get("state", "") in ["dead", "gone"]: var h := w.heirs(); o.heir = w.read("person", week.side, h[0]).name if not h.is_empty() else ""; o.left = o.left or h.is_empty()
	ui.after_page(o, Settings.data.after, keep)
func _onward() -> void:
	var c := Ui.choices(Settings.data.after, Ui.AFTER).merged(Ui.choices(Settings.data.after)); var other := str(c.who).begins_with("other"); var s := {"side": 1 - week.side if other else week.side, "rank": int(c.rank) if str(c.who) != "stay" else 0, "trade": c.trade if str(c.who).ends_with("new") else ""}
	var how := {"who": {"stay": "stay", "new": "new", "other_new": "new", "other_one": "one"}[c.who], "wait": c.wait, "care": [c.care1, c.care2]}; var i: Dictionary = week.w.info()
	if c.who == "stay" and week.w.read("person", week.side, int(i.player)).get("state", "") in ["dead", "gone"] and not week.w.heirs().is_empty(): how.as = week.w.heirs()[0]
	elif c.who == "stay" and week.has_left(): how.who = "new"; s.rank = int(c.rank)
	if int(s.rank) == 0: s.erase("rank")
	ui.clear(""); ui.dark.modulate.a = 1.0; for k in 2: await get_tree().process_frame
	var bad := week.onward(s, how); if bad != "": ui.say(bad, 6.0); return
	site = week.site.duplicate(); _raise()
	picture(); await command_view(); ui.say(str(week.w.info().story), 9.0)

func _on_with_week() -> void: ## what happened to these bodies happened
	var bad := week.finish(sim, ns, place); if bad != "": ui.say(bad, 5.0); week.w.settle_fast()
	await command_view()

func _begin(briton: bool, keep := "") -> void: ## who you are, and how it is to be, before the first morning (3.2, 16.1)
	side = "briton" if briton else "roman"; var o := _words(); o.seed = site.seed; o.kind = "any kind"
	for k: Array in Ui.KINDS: if k[0] == str(site.kind): o.kind = k[1]
	ui.begin_page(briton, o, Settings.data.week, keep)

func _choose(k: String) -> void:
	if k.begins_with("seed:"): # a word is as good as a number (14.1)
		var t := k.substr(5).strip_edges(); if t == "": return
		site.seed = clampi(int(t), 1, 0x7fffffff) if t.is_valid_int() else absi(hash(t.to_lower())) % 0x7ffffffe + 1; _place_again("The fort"); return
	if k == "kind":
		var n := 0; for i in Ui.KINDS.size(): if Ui.KINDS[i][0] == str(site.kind): n = i
		site.kind = Ui.KINDS[(n + 1) % Ui.KINDS.size()][0]; _place_again("The fort"); return
	var c := Ui.choices(Settings.data.week); var l: Array = Ui.BEGIN[k][1]; for i in l.size(): if l[i][0] == c[k]: c[k] = l[(i + 1) % l.size()][0]; break
	Settings.data.week = c; _begin(side == "briton", Ui.BEGIN[k][0])
func _place_again(keep: String) -> void: var s := side; _raise(); picture(); go_title(); _begin(s == "briton", keep)

func _picked(w: String) -> void:
	if w == "_tick": sfx.ui("tick", -20); return
	sfx.ui("tick", -10); var d := Settings.data
	match w:
		"roman", "briton": start(w)
		"night_roman", "night_briton": start_night(w.trim_prefix("night_"))
		"again" when day: pause(false)
		"again":
			if ns.is_empty(): start(side)
			else: start_night(side)
		"title":
			if day: _day_over(); quit_week()
			else: week = null; guests = {}; go_title()
		"week_roman", "week_briton": _begin(w == "week_briton")
		"week_go_in": Settings.save_all(); live_week(1 if side == "briton" else 0, d.week)
		"week_on":
			if WeekRun.open_books().size() > 1: _books(WeekRun.open_books())
			else: live_week(0, {}, true)
		"chronicle": _books(WeekRun.closed_books())
		"after_go": Settings.save_all(); _onward()
		"after_leave": week.leave_for_good(); quit_week()
		"week_go": _on_with_week()
		"site": _new_site(); picture(); go_title("Another")
		"mood": var k: Array = moods.all.keys(); set_mood(k[(k.find(mood) + 1) % k.size()]); _ways("Sky")
		"foes": foes = foes % 3 + 1; _ways("One fight, against")
		"skill": d.skill = (d.skill + 1) % 3; _ways("They")
		"scheme": var k: Array = hero.conf.schemes.keys(); d.scheme = k[(k.find(d.scheme) + 1) % k.size()]; _ways("Controls")
		"settings": ui.settings_page()
		"ways": _ways()
		"moves": ui.moves_page(lessons)
		"back":
			Settings.save_all()
			if ui.here == "begin": go_title("Eight days")
			elif ui.here == "after": ui.clear(""); _slate()
			elif state == TITLE: _title("Settings")
			else: ui.pause_page()
		"resume": pause(false)
		"quit": Settings.save_all(); get_tree().quit()
		"s_gore": d.gore = (d.gore + 1) % 3; sim.set_gore([0.0, 0.45, 1.0][d.gore]); ui.settings_page("Blood")
		"s_field": var rs: Array = [0] + WeekRun.ROOMS; d.field = rs[(rs.find(int(d.field)) + 1) % rs.size()]; ui.settings_page("On their feet")
		"s_quality": var ks: Array = ["auto", "low", "medium", "high", "ultra"]; d.quality = ks[(ks.find(d.quality) + 1) % 5]; picture(); ui.settings_page("Picture")
		"s_blur": d.motion_blur = 0.0 if d.motion_blur > 0.9 else d.motion_blur + 0.5; picture(); ui.settings_page("Motion")
		"s_film": d.film = 0.0 if d.film > 0.5 else 1.0; picture(); ui.settings_page("Film")
		"s_ink": d.ink = 0.5 if d.ink > 0.7 else 0.0 if d.ink > 0.1 else 1.0; ui.settings_page("Ink")
		"s_view": d.first_person = not d.first_person; ui.settings_page("Camera:")
		"s_fov": d.fov = 50.0 if d.fov >= 80.0 else d.fov + 6.0; ui.settings_page("Field")
		"s_shake": d.shake = 0.0 if d.shake > 0.5 else 1.0; ui.settings_page("Camera shake")
		"s_sens": d.sensitivity = 0.4 if d.sensitivity > 1.9 else d.sensitivity + 0.2; ui.settings_page("Mouse")
		"s_aim": d.aim_help = not d.aim_help; ui.settings_page("Allow")
		"s_mark": d.aim_mark = not d.aim_mark; ui.settings_page("Mark")
		"s_invert": d.invert = not d.invert; ui.settings_page("Look")
		"s_vol": d.volume = 0.0 if d.volume > 0.95 else d.volume + 0.2; ui.settings_page("Sound")
		"s_text": d.text = 0.85 if d.text > 1.35 else d.text + 0.15; ui.settings_page("Text")
		"s_hints": d.hints = not d.hints; ui.settings_page("Hints")
	if w.begins_with("s"): Settings.save_all()
	if w.begins_with("w_"): _choose(w.substr(2))
	if w.begins_with("book:"): live_week(0, {}, true, w.substr(5))
	if w.begins_with("a_"):
		var k := w.substr(2); var T: Dictionary = Ui.AFTER if Ui.AFTER.has(k) else Ui.BEGIN; var c := Ui.choices(d.after).merged(Ui.choices(d.after, Ui.AFTER)); var l: Array = T[k][1]
		l = l.filter(func(q: Array) -> bool: return not (k == "care2" and q[0] == c.care1) and not (k == "who" and q[0] == "stay" and week.has_left()))
		var at := 0; for n in l.size(): if l[n][0] == c[k]: at = n + 1
		c[k] = l[at % l.size()][0]
		if c.care1 == c.care2: for q: Array in Ui.AFTER.care2[1]: if q[0] != c.care1: c.care2 = q[0]; break
		d.after = c; _after(T[k][0])

func _books(l: Array) -> void: ## eight days that were begun, or that are over
	var c := WeekRun.chronicle(); var out := []
	for p: String in l:
		var q: Dictionary = c[p]; var mine := int(q.get("side", 0)); var won := int(q.get("briton" if mine else "roman", 0)) > 0
		var how: String = "Day %d" % int(q.get("day", 1)) if not q.over else ("held" if won else "lost") if mine == 0 else ("burned" if won else "still standing"); out.append({"path": p, "head": "%s:  %s" % [q.title, how], "line": "%s AD %d, as %s, %s.%s" % [str(q.get("season", "")).capitalize(), int(q.get("year", 180)), q.get("you", "somebody"), "a Briton" if mine else "for Rome", "  Went home afterwards." if q.get("left", false) else ""]})
	ui.chronicle_page(out)

func pause(on: bool) -> void:
	if state != FIGHT: return
	paused = on; hero.active = not on and not (night and sim.man(hero.id).dead); hero.holding = false
	if on: ui.pause_page(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else: ui.clear(""); hero.hush(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			if state == FIGHT: pause(not paused)
			elif ui.here == "settings": _picked("back")
		elif e.physical_keycode in hero.keys.use and night and heir >= 0 and not hero.active and state == FIGHT and not paused: _carry_on()
		elif day and day.on and e.physical_keycode in hero.keys.slate and not paused: to_slate()
		elif day and day.on and e.physical_keycode in hero.keys.settle and not paused: day.settle()
		elif e.physical_keycode in hero.keys.feedback and state == FIGHT and not paused: feedback()
		elif e.physical_keycode in hero.keys.slow and state == FIGHT and not paused and over_t < 0: speed = 1.0 if speed < 1.0 else 0.35; ui.say("Slow practice. T again for full speed." if speed < 1.0 else "Full speed.", 2.5)
		elif e.physical_keycode in hero.keys.mood and state == FIGHT and not paused: var all := moods.all.keys(); set_mood(all[(all.find(mood) + 1) % all.size()]); ui.say(moods.now.title, 2.5)
		elif e.physical_keycode == KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif e is InputEventMouseButton and e.pressed and state == FIGHT and not paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: hero.hush(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START and state == FIGHT: pause(not paused)

func _process(delta: float) -> void:
	delta = minf(delta, 0.1); clock += delta; sky_t += delta; RenderingServer.global_shader_parameter_set("clock", sky_t)
	if week and not week.sealed and not busy: week.mark()
	if not paused:
		if state == FIGHT and hero.active and hero.id >= 0: sim.intent(hero.id, hero.intent(delta))
		sim.advance(delta, speed); hear(sim.events())
	if night and state != TITLE and not paused: _watch(delta); build.tick(); if build.on: ui.prompt.text = build.words()
	elif not night and not build.parts.is_empty(): build.clear()
	if day and day.on and not paused:
		for i in sim.men(): if i >= men.size(): men.append(i)
		day.tick(delta); if day and day.on: ui.prompt.text = day.words(); for q: Array in sim.night_state().get("said", []): ui.hear(sim.man(q[0]).name, q[1])
	if day and slate and not paused: day.follow()
	if not busy and not (day and (day.asleep or day.away)): ui.dark.modulate.a = move_toward(ui.dark.modulate.a, 0.0, delta * 0.8)
	view.sync(delta); place.tick(delta, moods.now.fire)
	var me := {}
	if state != TITLE: hero.see(delta); me = hero.info; moods.follow(hero.cam.global_position)
	else:
		if not horns_: _drift(delta)
		moods.follow(tcam.global_position)
	moods.env.adjustment_saturation = moods.now.sat * (1.0 if me.is_empty() else clampf(0.35 + me.blood * 0.9, 0.35, 1.0))
	look.tick(delta, moods, get_viewport()); hero.ink.set_shader_parameter("strength", Settings.data.ink)
	var teach := lessons.tick(delta, ui.prompt.text.contains("take up")) if state == FIGHT and not paused and not (day and day.on) else ""
	if ui.hint_t <= 0.0 and teach != "": ui.say(teach, 0.5)
	elif teach != "" and ui.hint.text == teach: ui.hint_t = 0.5
	ui.tick(delta, me if state == FIGHT else {}); sfx.camp = ns.has("raid"); sfx.mood_mix.river = place.near_water(sfx.here); sfx.tick(delta, me, 1.0 if state == TITLE else 0.0)
	if not paused: _referee(delta); _remember(delta)

func _drift(delta: float) -> void:
	if lapse: return
	if day: # over the whole fort, from beyond the south wall, going slowly round
		aloft += delta; var M: Dictionary = place.plan.meta; var h: float = 6.0 if M.has("home") else M.lamp[1]; var mid := Vector3(0, 0.6, 3.0 if M.has("home") else (float(M.gates[0].z) + float(M.gates[1].z)) * 0.5); var w := -0.35 + sin(aloft * 0.035) * 0.5; var r := 21.0 if M.has("home") else absf(float(M.gates[0].z) - mid.z) + 7.0
		var to := Transform3D(Basis.IDENTITY, mid + Vector3(sin(w) * r, h + 10.5, -cos(w) * r)).looking_at(mid); tcam.global_transform = tcam.global_transform.interpolate_with(to, 1.0 - exp(-delta * 2.2)); return
	var t := clock * 0.05; var st: Array = place.plan.meta.start; var c := Vector3((st[0][0] + st[1][0]) * 0.5, 1.0, st[1][1] + 1.4); var a := 0.55 + sin(t) * 0.45; tcam.position = c + Vector3(sin(a) * 6.2, 0.95 + sin(t * 1.7) * 0.25, cos(a) * 6.2); tcam.look_at(c + Vector3(-cos(a) * 1.7, 0.75, sin(a) * 1.7))

func hear(ev: Array) -> void:
	sfx.hear(ev, moods.now.wet); if state == FIGHT and not day: lessons.hear(ev)
	for e: Array in ev:
		if state == TITLE: continue
		if (e[4] == hero.id or e[5] == hero.id) and e[0] in [1, 2, 4, 5, 9, 12, 32]: hero.shake = minf(1.0, hero.shake + clampf(float(e[3]) * 0.004, 0.10, 0.45))
		if e[0] == 34: place.steam(e[1], 0.25 + float(e[3])) # hot water comes down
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
		16: return who(a) + " bends down" if e[3] < 0.5 else who(a) + " lets go of something"
		22: return "%s seizes %s" % [who(a), who(b)]
		23: return who(a) + " loses hold"
		24: return "%s takes the leg from under %s" % [who(a), who(b)]
		25: return "%s stamps on %s" % [who(a), who(b)]
		27: return who(a) + "'s weapon is stuck fast"
		33: return who(a) + " tips the pot"
		34: return "" if b < 0 else who(b) + " is scalded"
		15: return who(a) + " gets up"
		17: return "the gate " + ("is unbarred" if e[3] > 0.7 else "is barred")
		20: return who(a) + " rings the bell"
		21: return who(a) + " has fled"
		30: return who(a) + (" looses an arrow" if b == 1 else " lets a sling shot go")
		31: return who(a) + " throws"
		32: return ("it sticks in %s: %s" % [who(b), part]) if b >= 0 else "it sticks fast"
	return ""

func _referee(delta: float) -> void:
	if day and not night or ruin: return
	if night:
		if over_t >= 0 and state == FIGHT:
			over_t += delta; if over_t > 3.0: _end_night()
		return
	if men.is_empty(): return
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
	trail.append(r); if trail.size() > (40 if night else 100): trail.pop_front()

func feedback() -> void:
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image(); pause(true); ui.note_page(func(note: String) -> void: keep_note(note, shot); pause(false); ui.say("Kept, and copied. You can paste it straight into your message.", 5.0))

func keep_note(note: String, shot: Image) -> String:
	var dir := "user://notes/" + Time.get_datetime_string_from_system().replace(":", "-"); DirAccess.make_dir_recursive_absolute(dir)
	var txt := "Last Lamp North %s\n%s, %s, controls %s\n\nNOTE\n%s\n\nWHAT HAPPENED\n%s\n\nLAST TEN SECONDS\n%s\n" % [ProjectSettings.get_setting("application/config/version"), side, mood, Settings.data.scheme, note, "\n".join(log_.slice(-60)), JSON.stringify(trail)]
	shot.save_png(dir + "/picture.png"); var f := FileAccess.open(dir + "/note.txt", FileAccess.WRITE); f.store_string(txt); f.close(); DisplayServer.clipboard_set(txt)
	if OS.has_feature("web"): JavaScriptBridge.download_buffer(txt.to_utf8_buffer(), "last-lamp-note.txt", "text/plain"); JavaScriptBridge.download_buffer(shot.save_png_to_buffer(), "last-lamp-picture.png", "image/png")
	return dir
