extends Node
## Developer hands: takes pictures and plays by itself. Runs only when DEV is set.
## DEV="wait:2;shot:title;pick:roman;auto;wait:3;shot:fight;key:escape;shot:pause;quit"
var main: Node
func _ready() -> void: run()
func run() -> void:
	print("renderer ", RenderingServer.get_current_rendering_method(), " ", RenderingServer.get_video_adapter_name())
	for step in OS.get_environment("DEV").split(";"):
		var a := step.split(":"); var v := a[1] if a.size() > 1 else ""
		match a[0]:
			"wait":
				for i in int(float(v) * 24): main.sim.advance(0.0417, main.speed); main.hear(main.sim.events()); main._referee(0.0417)
				if main.night: main._watch(0.0); main.build.tick()
				for i in 6: main.view.sync(0.0)
				main.place.tick(0.05, main.moods.now.fire)
			"watch": var m: Dictionary = main.sim.man(int(v)); main.hero.id = int(v); main.hero.yaw = m.yaw; main.hero.info = m; main.hero.look = m.pos; print("   -- ms ", v, " ", m.name, " at ", m.pos, " climb ", m.climb, " t ", main.ns.get("t", 0))
			"status": print("   -- ms ", main.ns)
			"frames":
				var t0 := Time.get_ticks_msec()
				for i in int(v): await get_tree().process_frame
				print("   ms per frame %s " % str(randi() % 1000), (Time.get_ticks_msec() - t0) / float(v))
			"set": # set:ssr=0  one feature of the current quality level
				var kv := v.split("="); main.look.levels[main.look.key][kv[0]] = str_to_var(kv[1]); main.look.apply(main.look.key, main.moods, get_viewport()); main.place.quality(main.look.q); print("   -- ms: ", v)
			"info": print("   -- ms info: objects %d, triangles %d, draws %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			"tris":
				for n in main.place.get_children() + main.view.get_children():
					var m: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh if n is MultiMeshInstance3D else null; var k := 0; var c: int = 1 if n is MeshInstance3D else n.multimesh.instance_count if n is MultiMeshInstance3D else 0
					if m:
						for i in m.get_surface_count():
							var ar := m.surface_get_arrays(i); k += (ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX] else ar[Mesh.ARRAY_VERTEX].size()) / 3
					for b in n.get_children():
						if b is MeshInstance3D and b.mesh:
							for i in b.mesh.get_surface_count(): k += b.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
					c = maxi(c, 1)
					if k * c > 20000: print("   -- ms tris ", k, " x ", c, " = ", k * c)
			"quality": Settings.data.quality = v; main.picture()
			"skip": # skip:s  that many seconds go by with nothing drawn: a night is slow to draw here
				for i in int(float(v) * 30.0): main.clock += 1.0 / 30.0; main.sim.advance(1.0 / 30.0, 1.0); main.hear(main.sim.events()); main._watch(1.0 / 30.0) if main.night else null; if main.state != main.FIGHT: break
				main.view.sync(0)
			"bare": main.ui.visible = false # pictures without words
			"ink": main.hero.cam.get_child(0).visible = v == "1"; main.tcam.get_child(0).visible = v == "1"
			"env": var kv := v.split(","); main.moods.env.set(kv[0], str_to_var(kv[1])) # env:tonemap_exposure,1.4
			"sun": main.moods.sun.light_energy *= float(v)
			"fires":
				for f in main.place.fires: f.light.visible = v == "1"
			"blame": # which node paints this point? v = x,y on the screen, 0 to 1
				var at := v.split_floats(","); var all: Array[Node] = []
				for q: Node in main.place.get_children() + main.moods.get_children() + main.view.get_children() + main.get_children(): if q is VisualInstance3D and q.visible: all.append(q)
				for q in [null] + all:
					if q: q.visible = false
					for i in 2: await get_tree().process_frame
					await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); var c := im.get_pixel(int(at[0] * im.get_width()), int(at[1] * im.get_height()))
					if q: q.visible = true
					if not q or c.v < 0.8: print("   -- ms ", q, " ", q.get_parent() if q else "", " ", c)
			"sun": main.moods.sun.visible = v == "1"
			"sky": main.moods.sky_mat.set_shader_parameter(v.split("=")[0], str_to_var(v.split("=")[1]))
			"look": # look:x,y,z,tx,ty,tz  a free camera
				var f := v.split_floats(","); main.tcam.global_position = Vector3(f[0], f[1], f[2]); main.tcam.look_at(Vector3(f[3], f[4], f[5])); main.tcam.make_current(); main.set_process(false); main.moods.follow(main.tcam.global_position)
			"yard": # yard:dx,h,dz  a free camera in the yard, looking at what is being built behind the north gate
				var f := v.split_floats(","); var g: Dictionary = main.place.plan.meta.gates[0]; main.tcam.global_position = Vector3(g.x + f[0], f[1], g.z - 3.2 + f[2]); main.tcam.look_at(Vector3(g.x, .9, g.z - 3.2)); main.tcam.make_current(); main.set_process(false); main.moods.follow(main.tcam.global_position); main.view.sync(0); main.view.settle(); print("   -- ms gate ", g.x, " ", g.z)
			"as": main.as_who = v # as:archer;pick:roman
			"stand": # stand:dx,dz  put the player in the yard, that far from where the barricade goes, facing it
				var f := v.split_floats(","); var g: Dictionary = main.place.plan.meta.gates[0]; main.sim.put_man(main.hero.id, Vector3(g.x + f[0], 0, g.z - 3.2 + f[1])); main.hero.yaw = atan2(-f[0], -f[1]); main.sim.advance(0.04, 1.0); main.hero.info = main.sim.man(main.hero.id); main.hero.look = main.hero.info.chest; main.hero.see(1.0)
			"foe": # foe:1.1,kind  the other one stands that far in front of you and does nothing
				var me: Dictionary = main.sim.man(main.hero.id); var o: int = main.men[1]; main.hero.foe = o; var f := Vector3(sin(main.hero.yaw), 0, cos(main.hero.yaw)); main.sim.bot_passive(o, a.size() < 3 or a[2] != "live"); main.sim.put_man(o, Vector3(me.pos) * Vector3(1, 0, 1) + f * float(v))
			"turned": # the other one shows you his back
				var o: int = main.hero.foe; main.sim.intent(o, {"yaw": main.hero.yaw}); main.sim.advance(1.0, 1.0)
			"roll": main.set_process(true); main.hero.cam.make_current() # and on it goes, seen by the player
			"beside": # beside:90,1.9,0.3  the camera, so many degrees round you, that far off and that much above your chest
				var f := v.split_floats(","); var me: Dictionary = main.sim.man(main.hero.id); var g: float = deg_to_rad(f[0]) + float(main.hero.yaw); var at: Vector3 = Vector3(me.chest) + Vector3(sin(main.hero.yaw), 0, cos(main.hero.yaw)) * 0.3; main.tcam.make_current(); main.set_process(false); main.tcam.position = at + Vector3(sin(g) * f[1], f[2], cos(g) * f[1]); main.tcam.look_at(at + Vector3(0, 0.12, 0)); main.tcam.fov = 46; main.view.sync(0); main.view.settle(); main.moods.follow(main.tcam.position)
			"key", "hold", "lift": # key:E  a tap; hold:E and lift:E  the real keyboard path, as if a finger did it
				for on in ([true, false] if a[0] == "key" else [a[0] == "hold"]):
					var e := InputEventKey.new(); e.physical_keycode = OS.find_keycode_from_string(v); e.keycode = e.physical_keycode; e.pressed = on; Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
			"button": # button:1,1  mouse button, down or up
				var f := v.split(","); var e := InputEventMouseButton.new(); e.button_index = int(f[0]) as MouseButton; e.pressed = f[1] == "1"; Input.parse_input_event(e); await get_tree().process_frame
			"until_t": var end: float = main.clock + float(v); while main.clock < end: await get_tree().process_frame
			"both":
				for i: int in [main.hero.id, main.men[1]]: var m: Dictionary = main.sim.man(i); print("   -- ms %s: phase %d type %d holding %d shield %s weapon %s down %s dead %s pain %.2f bal %.2f breath %.2f wounds %d dist %.2f" % [m.name, m.phase, m.type, m.holding, m.get("shielded"), m.get("armed"), m.down, m.dead, m.pain, m.balance, m.breath, m.bleeding, (Vector3(m.pos) - Vector3(main.sim.man(main.hero.id).pos)).length()])
			"ghost":
				for i in 2: main.hero.see(1.0)
				main.build.tick(); var q: Dictionary = main.build.ghost; print("   -- ms ", main.build.words()); print("   -- ms   from ", q.get("a"), " to ", q.get("b"), " joints ", q.get("joints", []).size(), " have ", q.get("have"), " | aimed ", main.build.aimed.get("obj"), " at ", main.build.aimed.get("at"))
			"aim": # aim:dx,y,dz  look exactly at a point, measured from where the barricade goes
				var f := v.split_floats(","); var g: Dictionary = main.place.plan.meta.gates[0]; var to := Vector3(g.x + f[0], f[1], g.z - 3.2 + f[2])
				for i in 24:
					main.hero.see(1.0); var h: Vector3 = main.hero.cam.global_transform.affine_inverse() * to; main.hero.yaw -= atan2(h.x, -h.z) * .7; main.hero.pitch = clampf(main.hero.pitch + atan2(h.y, -h.z) * .7, -1.2, 1.2)
				main.hero.see(1.0); main.build.tick(); print("   -- ms aims ", (main.hero.cam.global_transform.affine_inverse() * to).normalized(), " ", main.build.words())
			"gaze": var f := v.split_floats(","); main.hero.yaw += deg_to_rad(f[0]); main.hero.pitch = deg_to_rad(f[1])
			"week": # week:0  live eight days as that side; week:on opens the saved ones
				var how: Variant = JSON.parse_string(OS.get_environment("WEEK")) if OS.has_environment("WEEK") else null; await main.live_week(int(v), how if how is Dictionary else {}, v == "on"); print("   -- ms week ", main.week.w.info() if main.week else "none")
			"hurry": # hurry:30  that many hours go by with every fight reckoned; hurry: to the very end
				var hr: WeekRun = main.week; var hw: LampWeek = hr.w; var stop := int(hw.info().hour) + (int(v) if v != "" else 999)
				while not hw.over() and int(hw.info().hour) < stop:
					if hw.waiting(): hw.settle_fast()
					elif int(hw.read("status", main.week.side).get("playerDead", 0)) != 0 and not hw.heirs().is_empty(): hw.order("carryOn", [hw.heirs()[0]])
					else: hw.step()
					hr.mark()
				await main.command_view(); print("   -- ms hurried to ", hw.info().hour, " over ", hw.over(), " ", hw.info().end, " sealed ", main.week.sealed, " ", main.week.path)
			"mornings": # what has been kept for the time-lapse, and what it weighs
				for r: Dictionary in main.week.lapse: print("   -- ms morning t %d end %s mood %s week %d fort %s home %s graves %d" % [r.t, r.end, r.mood, r.week.length(), r.fort.get("as", str(r.fort.get("scars", "").length())), r.home.get("as", str(r.home.get("scars", "").length())), r.fort.graves.size()])
				var fp: String = main.week.path; print("   -- ms saved in ", fp, " ", FileAccess.get_file_as_bytes(fp).size(), " bytes, of which mornings ", JSON.stringify(main.week.lapse).length())
			"lapse": # lapse:n  the time-lapse, as far as the step n and held there; lapse: runs it all, printing every step
				if not main.lapse: main.show_lapse(); if OS.has_environment("ONLY"): main.lapse.only = Array(OS.get_environment("ONLY").split_floats(",")).map(func(x: float) -> int: return int(x))
				var lp: CanvasLayer = main.lapse; if not lp: print("   -- ms no mornings kept"); continue
				if OS.has_environment("ONLY"): lp.only = Array(OS.get_environment("ONLY").split_floats(",")).map(func(x: float) -> int: return int(x))
				var stop2 := int(v) if v != "" else 9999; var said2 := -1; var t3 := Time.get_ticks_msec()
				while main.lapse and Time.get_ticks_msec() - t3 < 560000:
					await get_tree().process_frame; if lp.at < 0: continue
					if v != "": if stop2 < lp.steps.size() and lp.pics.has(lp._key(lp.steps[stop2][0], lp.steps[stop2][1], lp.steps[stop2][2])): lp.held = true; lp.step(stop2); lp.mix = 1.0; break
					if v != "": lp.left = 9.0; continue
					if lp.at != said2: said2 = lp.at; var q3: Array = lp.steps[lp.at]; print("   -- ms %5.1f s  step %d of %d  %s | %s | %s" % [(Time.get_ticks_msec() - t3) / 1000.0, lp.at, lp.steps.size(), lp.day_l.text, lp.where_l.text, " / ".join(lp.lines.get_children().map(func(c: Node) -> String: return c.text))])
					lp.left = minf(lp.left, 0.05); if lp.at == lp.steps.size() - 1 and not lp.parts.any(func(p9: Dictionary) -> bool: return p9.views.is_empty()): break
			"lapse_at": # lapse_at:part,morning,view,held  one picture; waits until it has been taken
				if not main.lapse: main.show_lapse(); if OS.has_environment("ONLY"): main.lapse.only = Array(OS.get_environment("ONLY").split_floats(",")).map(func(x: float) -> int: return int(x))
				if OS.has_environment("SPOTS"): main.lapse.spots = Array(OS.get_environment("SPOTS").split_floats(",")).map(func(x: float) -> int: return int(x))
				var f4 := v.split(","); var lq: CanvasLayer = main.lapse; while lq.at < 0 or not lq.pics.has(lq._key(int(f4[0]), int(f4[1]), int(f4[2]))): lq.left = 9.0; await get_tree().process_frame
				lq.go_to(int(f4[0]), int(f4[1]), int(f4[2])); lq.held = f4[3] == "1"; if f4.size() > 4: lq.picked = int(f4[4])
				lq._show(); lq.mix = 1.0; lq.left = 99.0
			"lying": # after lapse_at: the bodies on the ground as it is laid now
				for m9: int in main.sim.men(): var n9: Dictionary = main.sim.man(m9); if n9.get("dead", false): print("   -- ms lying ", n9.get("name", ""), " ", n9.get("pos", n9.get("centre", "")))
				print("   -- ms bodies ", main.view.views.keys().filter(func(o9: int) -> bool: return main.sim.alive(o9) and main.sim.object(o9).fighter >= 0 or main.sim.alive(o9) and main.sim.object(o9).kind in [1, 4]).map(func(o9: int) -> String: return "%s %d %.0v" % [main.sim.object(o9).name, main.sim.object(o9).kind, main.sim.object(o9).centre]))
			"enough": # out of the time-lapse and back to the slate
				main.lapse.closed.emit(); while main.lapse or not main.slate: await get_tree().process_frame
				print("   -- ms closed: slate ", main.slate != null, " mornings ", main.slate.mornings, " 3d ", not get_viewport().disable_3d, " sealed ", main.week.sealed, " paused ", main.paused)
			"facts": # after lapse: what is known about every morning, and what is seen from every spot
				for fa: Dictionary in main.lapse.facts: print("   -- ms t %d looked %s graves %d pit %d " % [fa.t, fa.looked, fa.graves, fa.pit], " ".join(fa.at.values().filter(func(q4: Dictionary) -> bool: return q4.tag != "beds" or q4.whole < 0.99).map(func(q4: Dictionary) -> String: return "%s %.2f%s" % [q4.id, q4.whole, "".join(["braces", "inner", "stakes", "block", "platform", "pots", "trap"].map(func(k4: String) -> String: return " %s=%.1f" % [k4, q4[k4]] if q4[k4] > 0.0 else ""))])))
				for pa: Dictionary in main.lapse.parts: for x4: int in pa.on.size(): print("   -- ms seen from ", pa.views[x4][0], " ", pa.views[x4][1], ": ", pa.on[x4].keys())
			"now": main._after(v)
			"book": # book:0  opens that one of the finished weeks
				await main.live_week(0, {}, true, WeekRun.closed_books()[int(v)])
			"ways": print("   -- ms ways ", main.week.ways)
			"relief": # relief:n  the ninth morning, n seconds into it
				if not main.horns_: main.relief()
				while not main.horns_: await main.get_tree().process_frame
				var tr := 0.0; while tr < float(v) and main.horns_ and not main.horns_.over: await main.get_tree().process_frame; tr = main.horns_.t if main.horns_ else 999.0
				print("   -- ms relief ", tr, " ", main.ui.hint.text, " | ", main.ui.voice.text, " | officer ", main.sim.man(main.horns_.file[0]).pos if main.horns_ else "gone", " down ", main.horns_.file.filter(func(i: int) -> bool: return main.sim.man(i).down).size() if main.horns_ else -1)
			"spots": var pm: Dictionary = main.place.plan.meta; print("   -- ms spots ", pm.get("spots"), "\n   -- ms nodes ", pm.nav.nodes, "\n   -- ms land ", main.place.land, " gates ", pm.gates, " exits ", pm.get("exits"), " beds ", pm.romans.beds.size(), " posts ", pm.romans.posts)
			"bury": # bury:n  n more graves, twice, to see that none is dug where one is
				for t2 in 2:
					var l2: Array = []; for i in int(v): l2.append({"id": 9000 + t2 * 100 + i, "side": 0, "buried": true})
					main.week.graves = main.week.dug.duplicate(); main.week._bury(main.sim, main.place, l2)
			"gone_on": print("   -- ms ground: ", main.sim.scars_keep(main.place.ground, 0, {}).size(), " bytes of scars, graves ", main.week.graves.size(), " mend ", main.week.mend)
			"after": # after:new,years,roofs  goes on in the same place (3.5)
				var c2 := v.split(","); Settings.data.after = {"who": c2[0] if c2[0] != "" else "stay", "wait": c2[1] if c2.size() > 1 else "season", "care1": c2[2] if c2.size() > 2 else "walls"}; await main._onward(); var hi: Dictionary = main.week.w.info(); print("   -- ms after: run ", hi.runs, " year ", hi.year, " ", hi.seasonId, " side ", main.week.side, " you ", main.week.w.read("person", main.week.side, int(hi.player)).get("name"), " alive ", hi.alive, " site ", main.week.site, " graves ", main.week.graves.size(), " ", main.week.path, " | ", hi.story)
			"ruin": # ruin:n  walk out to the n-th burned fort and stand there
				main.old_fort(int(v)); while main.busy: await get_tree().process_frame
				if main.ruin: var ru: Ruin = main.ruin; print("   -- ms ruin laid ", ru.laid.get("things"), " things ", ru.laid.get("dead"), " dead ", ru.laid.get("timbers"), " timbers, under ", ru.laid.get("under"), " graves ", ru.laid.graves.size(), " plots ", ru.laid.plots.size(), " fell ", ru.laid.fell.size(), " you at ", main.sim.man(ru.me).pos, " with ", main.sim.man(ru.mate).name if ru.mate >= 0 else "nobody", " lines ", ru.lines)
				else: print("   -- ms no ruin")
			"marker": var rv: Ruin = main.ruin; var gq: Array = rv.laid.plots[int(v)]; main.sim.put_man(rv.me, Vector3(gq[0], main.sim.floor_at(Vector3(gq[0], 1.0, gq[1] - 0.8)) + 0.02, gq[1] - 0.8)); await get_tree().process_frame; rv.use(); print("   -- ms marker: ", main.ui.hint.text)
			"ruin_home": main.ruin.over = true; while main.ruin or main.busy or not main.slate: await get_tree().process_frame
			"until": # until:fort  hours pass until a fight comes to you at the fort (or it is over)
				var ww: LampWeek = main.week.w; var n := 0
				while not ww.over() and n < 400:
					if ww.waiting(): if main.week.at_fort(ww.due()) if v != "home" else main.week.at_home(ww.due()): break
					if ww.waiting(): ww.settle_fast()
					else: ww.step()
					n += 1
				print("   -- ms hour ", ww.info().hour, " waiting ", ww.waiting(), " over ", ww.over()); if ww.waiting(): var due: Dictionary = ww.due(); print("   -- ms fight: ", due.what, " men ", due.men.size()); await main._week_night(due)
			"live": # live:n  a whole week lived through, or n hours of it, by somebody with no hands on the controls: work by day, every fight in the flesh, somebody else if you die
				var lim := int(v) if v != "" else 999; var h0: int = main.week.w.info().hour; var t0 := Time.get_ticks_msec(); var stuck := 0; var last := -1
				while main.week and not main.week.w.over() and int(main.week.w.info().hour) - h0 < lim and stuck < 60:
					var lw: LampWeek = main.week.w; stuck = stuck + 1 if int(lw.info().hour) == last else 0; last = lw.info().hour
					if OS.has_environment("RELOAD") and stuck == 0 and last > 0 and last % 24 == 9 and not main.night and not lw.waiting(): # leave the game in the middle of the week, and come back to it
						main.quit_week(); var file := FileAccess.get_file_as_string(WeekRun.PATH); for k in 3: await main.get_tree().process_frame
						await main.live_week(0, {}, true); if not main.week: print("   -- ms COULD NOT COME BACK"); break
						main.week.save(); var again: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WeekRun.PATH)); var before: Dictionary = JSON.parse_string(file); var odd := []; for k2: String in before: if before[k2] != again.get(k2) and not (k2 == "looks" and before.looks.keys().all(func(x: String) -> bool: return before.looks[x] == again.looks.get(x))): odd.append(k2)
						print("   -- ms %3d left and came back; different: %s  built %s  day %s slate %s busy %s you %s" % [last, odd, before.get("stood", {}) == again.get("stood", {}), main.day != null, main.slate != null, main.busy, lw.read("person", main.week.side, int(main.week.w.info().player)) if main.week else ""]); continue
					if main.night:
						var g: Array = main.guests.get("names", [[], []]); print("   -- ms %3d fight  %s  Romans %d Britons %d  you %s  objects %d" % [last, main.ns.get("raid", {}).get("aim", "at the fort"), g[0].size(), g[1].size(), main.sim.man(main.hero.id).name, main.sim.objects().size() if main.sim.has_method("objects") else 0])
						main.hero.active = false; main.sim.night_auto(); var t1 := Time.get_ticks_msec(); var clock0: float = main.clock
						while main.state == main.FIGHT and main.clock - clock0 < 900.0: main.clock += 1.0 / 30.0; main.sim.advance(1.0 / 30.0, 1.0); main.hear(main.sim.events()); main._watch(1.0 / 30.0); main._referee(1.0 / 30.0)
						print("   -- ms     %.0f s in %d ms: result %s  %s  dead %s fled %s lame %s  you %s" % [main.clock - clock0, Time.get_ticks_msec() - t1, main.ns.get("result"), main.ns.get("why"), main.ns.get("dead"), main.ns.get("fled"), main.ns.get("lame"), "dead" if main.sim.man(main.hero.id).dead else "alive"])
						await main._on_with_week(); if main.week: print("   -- ms     after: hour ", main.week.w.info().hour, " alive ", main.week.w.info().alive, " day ", main.day != null, " slate ", main.slate != null)
					elif int(lw.read("status", main.week.side).get("playerDead", 0)) != 0:
						var hs2: Variant = lw.read("heirs", main.week.side); if not hs2 is Array or hs2.is_empty(): print("   -- ms nobody left to be"); lw.settle_fast() if lw.waiting() else lw.step(); continue
						lw.order("carryOn", [int(hs2[0].id if hs2[0] is Dictionary else hs2[0])]); print("   -- ms     you are now ", lw.read("person", main.week.side, int(lw.info().player)).get("name")); await main._leave_week()
					elif main.day and main.day.on:
						main.day.hour(); for k in int(OS.get_environment("STEPS")) if OS.has_environment("STEPS") else 30: await main.get_tree().physics_frame
						if main.day and main.day.away: print("   -- ms %3d away: %s" % [last, main.ui.far.text.replace("\n", " ")])
						if main.week and last % 24 == 6: print("   -- ms %3d morning  alive %s  %s  people here %d  %d s" % [last, lw.info().alive, main.mood, main.day.man.size() if main.day else -1, (Time.get_ticks_msec() - t0) / 1000])
					elif main.slate and main._alive_in_week(): await main._leave_week()
					elif lw.waiting() and not main.guests.is_empty(): stuck = 0 # the yard is being made ready for it: never settle a fight somebody is about to stand in
					elif lw.waiting(): lw.settle_fast()
					else: lw.step()
					await main.get_tree().process_frame
				if main.week: var st2: Dictionary = main.week.w.read("status", main.week.side); print("   -- ms lived to hour ", main.week.w.info().hour, " over ", main.week.w.over(), " stuck ", stuck, " alive ", main.week.w.info().alive, " | ", st2.get("say"), " | roman ", st2.get("roman"), " briton ", st2.get("briton"), " in ", (Time.get_ticks_msec() - t0) / 1000, " s; night ", main.night, " day ", main.day != null, " slate ", main.slate != null)
			"story": # story:n  what the week wrote down on your side, weight n and up
				for e: Dictionary in main.week.w.read("log", main.week.side, 0): if e.weight >= float(v if v != "" else "3"): print("   -- ms %3d %s %s" % [e.t, e.clock, e.say])
			"ledger": # what the week says stands on the walls, and what the yard was given of it
				var pl: Variant = main.week.w.read("places", main.week.side); var sp: Array = pl if pl is Array else pl.values(); print("   -- ms ledger: pots ", main.week.pots, " logs ", main.week.traps, " built ", main.week.built)
				for q: Variant in sp: if q is Dictionary and q.has("pots"): print("   -- ms    %s pots %.2f log %.2f platform %.2f" % [q.get("id", q.get("name", "?")), q.pots, q.get("trap", 0), q.get("platform", 0)])
			"works_up": # works_up:1  everything the slate can order for the yard, finished and standing; 1: and closed for the night
				var pn := 0; var wr: WeekRun = main.week if main.week else WeekRun.new()
				for b: Dictionary in wr._shapes(): for id: String in ({"gate": ["gate_n", "gate_s"], "wall": ["wall_n", "wall_e", "wall_s", "wall_w"], "yard": ["yard"], "keep": ["hq"]} as Dictionary)[b.tag]:
					pn += main.sim.works_stand(JSON.stringify(b.stand), id, 0, b.stand.day.size(), false)
					if v == "1" and b.stand.has("night"): pn += main.sim.works_stand(JSON.stringify(b.stand), id, 0, 1, true)
				print("   -- ms timbers put up ", pn)
			"fates":
				var o: Dictionary = main.week.from_night(main.sim, main.ns, main.place); var c := [0, 0, 0, 0, 0, 0]; for x: Dictionary in o.fates: c[int(x.what)] += 1
				print("   -- ms fates well/hurt/dead/taken/fled/hid ", c, " took ", o.took, " names ", main.guests.names)
			"morning": var before: Array = main.week.w.info().alive; await main._on_with_week(); print("   -- ms alive before ", before, " after ", main.week.w.info().alive, " hour ", main.week.w.info().hour); print("   -- ms log ", str(main.week.w.read("log", main.week.side, 0)).right(700))
			"hours": # hours:n  n hours go by; fights are reckoned
				var wh: LampWeek = main.week.w; for i in int(v):
					if wh.waiting(): wh.settle_fast()
					else: wh.step()
				if main.slate: main.slate.refresh()
			"drowsy": # on watch with no sleep behind you, for this many seconds of standing still
				var dw: DayWalk = main.day; print("   -- ms guard: ", main.week.w.order("chooseJob", [dw.me(), "guard"]))
				for i in int(float(v if v != "" else "60") * 10):
					dw.known[dw.me()].job = "guard"; dw.known[dw.me()].rest = 0.08; dw.tick(0.1); main.clock += 0.1
					if i % 50 == 49: print("   -- ms %4d s  lids %.2f  nodding %.1f  caught %s  dark %s" % [i / 10 + 1, dw.lids, dw.nodding, dw.caught, main.week.w.info().dark])
			"rouse": main.day.asked("use"); print("   -- ms lids %.2f asleep %s  the week says %s; %s" % [main.day.lids, main.day.asleep, main.week.w.read("person", 0, main.day.me()).state, main.ui.hint.text])
			"me" when main.hero.id < 0: print("   -- ms me: nobody")
			"me": var mm: Dictionary = main.sim.man(main.hero.id); print("   -- ms me ", mm.name, " at ", mm.pos, " head ", mm.head, " down ", mm.down, " camera ", main.hero.cam.global_position, " look ", main.hero.look)
			"dead": for id: int in main.view.views: var od: Dictionary = main.sim.object(id); if od.alive and od.kind == 1 and od.fighter < 0: print("   -- ms lies ", od.name, " at ", Vector3(od.centre).snapped(Vector3.ONE * 0.1), " part of ", od.parent)
			"heir": # carry on as the first of your own who can
				var hs: Variant = main.week.w.read("heirs", main.week.side); print("   -- ms heirs ", hs); if hs is Array and hs.size(): print("   -- ms ", main.week.w.order("carryOn", [int(hs[0].id if hs[0] is Dictionary else hs[0])]), " now ", main.week.w.info().player)
			"slate": # slate  open it; slate:0  put it aside and look at what is behind it
				if v == "0": main.slate.aside(true)
				else: await main.command_view()
			"up": main.to_slate()
			"down": main._leave_week()
			"walk": await main.walk_day() # down into the yard with the week's people
			"taken": main.week.w.order("taken", [main.week.w.info().player, int(v)]) # taken:1  you are their prisoner, and speak their tongue
			"held": var dy: DayWalk = main.day; print("   -- ms held ", dy.held, " eyes %.2f after %.1f grip %.2f set %s blade %s heard %s " % [dy.eyes, dy.hue, dy.grip, dy.set_, dy.blade, dy.heard], dy.words(), " at ", main.sim.man(main.hero.id).pos if main.hero.id >= 0 else null, " edge ", main.day._edge(main.sim.man(main.hero.id).pos) if main.hero.id >= 0 else 0.0, "; ", main.ui.hint.text)
			"bell": # hours go by out here until the fort is attacked
				var bs: Dictionary = main.week.w.read("status", 1); var bp: Variant = main.week.w.read("people", 1, 1); var go_: Array = []; if bp is Dictionary: go_ = bp.ours.filter(func(q: Dictionary) -> bool: return int(q.get("fit", 0)) == 1 and q.fighter and q.state == "awake").map(func(q: Dictionary) -> int: return int(q.id))
				for op: String in ["burn_store", "climb", "knife", "steal_armour"]: if main.day: print("   -- ms they plan ", op, ": '", main.week.w.order("raid", [int(bs.leader), op, "", go_.slice(0, 4)]), "'")
				for k in 100:
					if not main.day or not main.day.bell.is_empty(): break
					main.day.hour(); await main.get_tree().process_frame
				print("   -- ms bell: day ", main.day != null, " ", main.day.bell.get("what", "") if main.day else "", " words '", main.day.words() if main.day else "", "' foot ", main.day.foot if main.day else "", " at ", main.week.w.info().day, " ", main.week.w.info().clock)
			"brawl": # brawl:raid or brawl:meet  the village is raided, or you run into them, where you stand. Then somebody plays it out in your body, and the day goes on
				if v == "raid":
					main.week.w.order("planNow", ["village"])
				for k in 60:
					if not main.day or main.night: break
					if not main.day.bell.is_empty(): main.day._missed()
					main.day.hour(); await main.get_tree().process_frame
				print("   -- ms brawl: ", main.night, " day ", main.day != null, " foot ", main.day.foot if main.day else "", " men ", main.sim.men(), " ", main.week.w.info().day, " ", main.week.w.info().clock)
			"fought": # fought:n  play it out, for n seconds at most
				if main.night and main.day:
					main.hero.active = false; main.sim.night_auto(); var end_ := float(v) if v != "" else 330.0; var tl := 0.0
					if v.ends_with("away"): var o_: Dictionary = main.ns.open; var a_: Vector3 = main.day._v("south_out") - Vector3(o_.at); var p_: Vector3 = o_.at + (a_ * Vector3(1, 0, 1)).normalized() * 92.0; p_.y = main.place.hill(p_.x, p_.z) + 0.1; main.sim.night_take(main.hero.id); main.sim.put_man(main.hero.id, p_)
					while main.night and main.day and float(main.ns.get("t", 0)) < end_:
						await main.get_tree().process_frame
						if main.ns.get("open", {}) != {} and float(main.ns.t) > tl:
							tl += 15.0; var c_ := [0, 0]; var up_: Array = []
							for i_: int in main.sim.men():
								var m_: Dictionary = main.sim.man(i_); if m_.dead or m_.lame or main.sim.day_of(i_).get("gone", false): continue
								c_[int(m_.side)] += 1
								if int(m_.side) == 1 and tl > 90.0: up_.append([m_.name, Vector3(m_.pos - main.ns.open.at).snapped(Vector3.ONE), m_.down])
							print("   -- ms t %.0f alarm %s up %s dead %s fled %s lame %s laden %d led %s %s" % [main.ns.t, main.ns.alarm, c_, main.ns.dead, main.ns.fled, main.ns.lame, main.ns.open.laden, main.ns.open.led, up_])
					print("   -- ms over: night ", main.night, " day ", main.day != null and main.day.on, " why ", main.tell, " ", main.ui.hint.text, " you ", main.week.w.read("person", 0, int(main.week.w.info().player)).get("state")); for l_: String in main.log_.slice(-int(60)): print("      ", l_)
			"mine": var l_: Variant = main.week.w.read("log", main.week.side, 0); if l_ is Array: for e_: Dictionary in l_: if str(main.week.w.read("person", main.week.side, int(main.week.w.info().player)).name) in str(e_.get("say", "")): print("   -- ms log ", e_)
			"how": var h_: Variant = main.week.w.read("person", main.week.side, int(main.week.w.info().player)); print("   -- ms you: ", h_.name, " ", h_.state, " ", h_.place, " | night ", main.night, " day ", main.day != null, " slate ", main.slate != null, " hero ", main.sim.man(main.hero.id).get("name") if main.hero.id >= 0 else "-", " at ", main.sim.man(main.hero.id).get("pos") if main.hero.id >= 0 else "", " tell ", main.tell)
			"go": # go:houses  walk there the short way, as the F key does
				main.day._outside(1.0); main.day._travel(v); for k in 20: await main.get_tree().physics_frame
				print("   -- ms gone to ", v, ": foot ", main.day.foot, " at ", Vector3(main.sim.man(main.hero.id).pos).snapped(Vector3.ONE * 0.1), " words '", main.day.words(), "' bodies ", main.day.man.size(), " of them villagers ", main.day.man.keys().filter(func(q: int) -> bool: return main.day.folk.has(q)).size())
			"spy": # spy:village,x,y,z,tx,ty,tz  a free camera at a place in the country, measured from its middle
				var sv := v.split(","); var sg: Dictionary = main.place.country.info.sites[sv[0]]; var so := Vector3(sg.x, main.place.hill(float(sg.x) + 9.0, float(sg.z) + 1.0), sg.z); main.tcam.global_position = so + Vector3(float(sv[1]), float(sv[2]), float(sv[3])); main.tcam.look_at(so + Vector3(float(sv[4]), float(sv[5]), float(sv[6]))); main.tcam.make_current(); main.set_process(false); main.moods.follow(main.tcam.global_position); main.place.country.look_from(main.tcam.global_position, true); main.view.sync(0); main.view.settle()
			"hamlet": print("   -- ms village up: ", main.place.village_up(true)); await get_tree().process_frame
			"site": # site:village  stand at a place in the country, or site:village,20,-5 beside it
				var sa := v.split(","); var si: Dictionary = main.place.country.info.sites[sa[0]]; var sp := Vector3(float(si.x) + (float(sa[1]) if sa.size() > 1 else 0.0), 0, float(si.z) + (float(sa[2]) if sa.size() > 2 else 0.0)); sp.y = main.place.hill(sp.x, sp.z) + 0.1; main.sim.put_man(main.hero.id, sp); await get_tree().process_frame; print("   -- ms at ", v, " ", sp)
			"near": # near:x,z,r  everything that stands or lies there
				var nf := v.split_floats(","); for o_ in 900:
					if not main.sim.alive(o_): continue
					var x_: Vector3 = main.sim.object(o_).centre; if Vector2(x_.x - nf[0], x_.z - nf[1]).length() < nf[2]: print("   -- ms obj ", o_, " ", main.sim.object(o_).name, " ", x_.snapped(Vector3.ONE * 0.01))
				for z_ in range(-4, 12):
					var h_z: float = nf[1] + z_ * 0.5; print("   -- ms floor z %.1f: %.2f %.2f %.2f hill %.2f" % [h_z, main.sim.floor_at(Vector3(nf[0] - 0.4, 1.4, h_z)), main.sim.floor_at(Vector3(nf[0], 1.4, h_z)), main.sim.floor_at(Vector3(nf[0] + 0.4, 1.4, h_z)), main.place.hill(nf[0], h_z)])
			"gates": for k_ in 3: var gg: Dictionary = main.sim.gate(k_); if not gg.is_empty(): print("   -- ms gate ", k_, " ", gg, " plan ", main.place.plan.meta.gates[k_] if k_ < main.place.plan.meta.gates.size() else "")
			"march": # march or march:sprint  out of the south gate and down the road to the village, on your own feet, by the road's own points
				var pts: Array = main.place.country.info.roads.south
				var i_ := 0; var g0: Vector3 = main.day._v("south_out"); var at0 := g0; var in_: Vector3 = main.day._v("south_in"); main.sim.put_man(main.hero.id, in_ + Vector3(0, 0.05, 0)); main.sim.step(360); var goal: Vector3 = main.day.spots.road_in[0]; var way_: Array = [g0]; for q_: Array in pts: var w_ := Vector3(q_[0], 0, q_[-1]); if w_.z < g0.z - 4.0 and w_.z > goal.z + 6.0: way_.append(w_)
				way_.append(goal); var steps := 0; var stuck := 0.0
				while i_ < way_.size() and steps < 120 * 140 and main.day and main.day.on:
					var p_: Vector3 = main.sim.man(main.hero.id).pos; var d_: Vector3 = (way_[i_] - p_) * Vector3(1, 0, 1)
					if d_.length() < 1.2: i_ += 1; continue
					var y_ := atan2(d_.x, d_.z); main.sim.intent(main.hero.id, {"move": Vector2(sin(y_), cos(y_)), "yaw": y_, "sprint": v == "sprint", "task": 1}); main.sim.step(1); steps += 1
					if steps % 120 == 0: await main.get_tree().process_frame
					if not main.day: break
					if steps % 600 == 0: print("   -- ms march ", p_.snapped(Vector3.ONE * 0.1), " foot ", main.day.foot, " bodies ", main.day.man.size(), " ground %.2f" % main.place.hill(p_.x, p_.z), " to ", way_[i_], " floor ahead %.2f" % main.sim.floor_at(p_ + d_.normalized() * 0.6 + Vector3.UP), " down ", main.sim.man(main.hero.id).down, " breath %.2f bal %.2f pain %.2f" % [main.sim.man(main.hero.id).breath, main.sim.man(main.hero.id).balance, main.sim.man(main.hero.id).pain])
				main.sim.intent(main.hero.id, {"move": Vector2.ZERO}); print("   -- ms marched to point ", i_, " of ", way_.size(), " in ", steps / 120.0, " s, foot ", main.day.foot if main.day else "-", " villagers ", main.day.man.keys().filter(func(q: int) -> bool: return main.day.folk.has(q)).size() if main.day else 0)
			"stride": # stride:yaw,seconds  walk that way
				var st_ := v.split_floats(","); var a0: Vector3 = main.sim.man(main.hero.id).pos; for q_ in int(st_[1] * 120.0): main.sim.intent(main.hero.id, {"move": Vector2(sin(deg_to_rad(st_[0])), cos(deg_to_rad(st_[0]))), "yaw": deg_to_rad(st_[0]), "sprint": true, "task": 1}); main.sim.step(1)
				var a1: Vector3 = main.sim.man(main.hero.id).pos; print("   -- ms strode ", a0, " -> ", a1, " ground %.2f, down %s" % [main.place.hill(a1.x, a1.z), main.sim.man(main.hero.id).down])
			"put": var pf := v.split_floats(","); main.sim.put_man(main.hero.id, Vector3(pf[0], main.sim.floor_at(Vector3(pf[0], 0.8, pf[1])) + 0.02, pf[1])) # put:x,z
			"use": main.day.asked("use")
			"spot": var sp: Vector3 = main.day.spots[v][0]; main.sim.put_man(main.hero.id, Vector3(sp.x, main.sim.floor_at(sp + Vector3.UP * 0.6) + 0.02, sp.z)) # spot:forge
			"pots": # pots:n,dx,up,dz  hang pots on the north wall if there are none; somebody of the garrison tips the first; n seconds later the camera looks
				if main.ns.get("pots", []).is_empty(): print("   -- ms hung ", main.sim.pots_hang("wall_n", Assets.model(main.sim, main.place.models, "wall_pot"), Assets.model(main.sim, main.place.models, "wall_fork"), 2)); main._watch(0.0)
				var o := v.split_floats(","); var c: Vector3 = main.ns.pots[0][0]
				if o[0] > 0.0:
					var r: Array = main.men.filter(func(i: int) -> bool: return main.sim.man(i).side == 0 and not main.sim.man(i).dead); var b: Array = main.men.filter(func(i: int) -> bool: return main.sim.man(i).side == 1 and not main.sim.man(i).dead)
					main.sim.put_man(r[0], c + Vector3(0, -1.03, -0.92)); main.sim.put_man(b[0], Vector3(c.x, 0.05, c.z + 0.5)); main.sim.put_man(b[1], Vector3(c.x + 0.5, 0.05, c.z + 0.9)); main.sim.bot_passive(b[0], true)
					for i in 12: main.sim.advance(1.0 / 60.0, 1.0)
					print("   -- ms tips ", main.sim.night_use(r[0]))
					for i in int(o[0] * 60.0): main.sim.advance(1.0 / 60.0, 1.0); main.hear(main.sim.events()); main._watch(0.0)
				main.tcam.make_current(); main.set_process(false); main.tcam.look_at_from_position(c + Vector3(o[1], o[2], o[3]), c + Vector3(0, -0.3 if o[0] <= 0.0 else -1.2, 0)); main.tcam.fov = 50.0; main.view.sync(0); main.view.settle(); main.moods.follow(main.tcam.position)
			"trap": # trap:n,dx,up,dz  a log on a trip line; somebody is put on the sill; n seconds later the camera looks
				main.sim.trap_set("wall_n", Assets.model(main.sim, main.place.models, "wall_log"), Assets.model(main.sim, main.place.models, "wall_gallows")); var o := v.split_floats(","); var t: Array = main.place.plan.meta.traps.wall_n; var c := Vector3(t[0], t[1], t[2])
				if o[0] > 0.0:
					var b: Array = main.men.filter(func(i: int) -> bool: return main.sim.man(i).side == 1 and not main.sim.man(i).dead); main.sim.put_man(b[0], c + Vector3(0, -1.82, 0.36)); main.sim.bot_passive(b[0], true)
					for i in int(o[0] * 60.0): main.sim.advance(1.0 / 60.0, 1.0); main.hear(main.sim.events()); main._watch(0.0)
				main.tcam.make_current(); main.set_process(false); main.tcam.look_at_from_position(c + Vector3(o[1], o[2], o[3]), c + Vector3(0, -1.0, 0)); main.tcam.fov = 55.0; main.view.sync(0); main.view.settle(); main.moods.follow(main.tcam.position)
			"stage": # stage:dx,up,dz  the archers' platform on the north wall, with an archer on it if there is one, and a look at it
				main.sim.works_stand(JSON.stringify(Assets.json("data/builds.json").builds.filter(func(b: Dictionary) -> bool: return b.id == "platform")[0].stand), "wall_n", 0, 1, false); var o := v.split_floats(","); var t: Array = main.place.plan.meta.platforms.wall_n; var c := Vector3(t[0], t[1], t[2])
				var r: Array = main.men.filter(func(i: int) -> bool: return main.sim.man(i).side == 0 and not main.sim.man(i).dead); main.sim.put_man(r[0], c + Vector3(0, 0.5, -0.95))
				for i in 30: main.sim.advance(1.0 / 60.0, 1.0)
				main.tcam.make_current(); main.set_process(false); main.tcam.look_at_from_position(c + Vector3(o[0], o[1], o[2]), c + Vector3(0, 0.6, -0.7)); main.tcam.fov = 55.0; main.view.sync(0); main.view.settle(); main.moods.follow(main.tcam.position)
			"until_stone": # on, unseen, until somebody has a stone out over the wall; then the camera looks at them. until_stone:dx,up,dz
				var o := v.split_floats(","); var at := Vector3(o[0], o[1], o[2]) if o.size() == 3 else Vector3(2.2, 1.0, 2.6); var who := -1
				for i in 27000:
					main.clock += 1.0 / 60.0; main.sim.advance(1.0 / 60.0, 1.0); main.hear(main.sim.events()); if main.night: main._watch(1.0 / 60.0)
					for k: int in main.sim.men(): if main.sim.man(k).get("over", false): who = k
					if who >= 0 or main.state != main.FIGHT: break
				if who >= 0: var c: Vector3 = main.sim.man(who).chest; main.tcam.make_current(); main.set_process(false); main.tcam.look_at_from_position(c + at, c + Vector3(0, -.2, .3)); main.tcam.fov = 50.0; main.view.sync(0); main.view.settle(); main.moods.follow(main.tcam.position)
				print("   -- ms a stone over the wall: ", main.sim.man(who).name if who >= 0 else "nobody", " at ", main.clock)
			"where": print("   -- ms night ", main.night, " day ", main.day != null, " slate ", main.slate != null, " state ", main.state, " people ", main.men.size(), " mood ", main.mood)
			"meet": # meet:job  you walk up to somebody doing that, and speak
				for id: int in main.day.man:
					if main.day.known.get(id, {}).get("job", "") == v and id != main.day.me():
						var pm: Vector3 = main.sim.man(main.day.man[id]).pos; var ym: float = main.sim.man(main.day.man[id]).yaw; main.sim.put_man(main.hero.id, pm + Vector3(sin(ym + 0.5), -0.85, cos(ym + 0.5)) * Vector3(1.5, 1, 1.5)); main.hero.yaw = ym + 0.5 + PI; main.hero.pitch = -0.12
						for k in 90: await main.get_tree().physics_frame
						main.day.asked("use"); break
			"hour": if main.day: main.day.hour()
			"day": # day:n  live n hours on your feet, a few seconds each, and say what became of it
				for i in int(v):
					if not main.day: print("   -- ms out of the day after ", i, " hours; night ", main.night, " slate ", main.slate != null); break
					main.day.hour(); if not main.day: continue
					for k in int(OS.get_environment("STEPS")) if OS.has_environment("STEPS") else 240: await main.get_tree().physics_frame
					if not main.day: continue
					var c3 := [0, 0, 0]; for id: int in main.day.man: var o3: Dictionary = main.sim.day_of(main.day.man[id]); c3[0 if o3.get("there") else 1] += 1; if main.sim.man(main.day.man[id]).down and str(main.day.known.get(id, {}).get("state")) == "awake": c3[2] += 1
					print("   -- ms ", main.week.w.info().clock, ":00 ", main.mood, " at work ", c3[0], " walking ", c3[1], " fallen ", c3[2])
			"crowd": # who is where, and whether they got there
				var c2 := {}; for id: int in main.day.man: var b: int = main.day.man[id]; var q: Dictionary = main.sim.man(b); var o2: Dictionary = main.sim.day_of(b); var k2: Dictionary = main.day.known.get(id, {}); print("   -- ms ", q.name, " ", k2.get("job", ""), " at ", k2.get("placeId", ""), " ", Vector3(q.pos).snapped(Vector3.ONE * 0.1), " there ", o2.get("there"), " down ", q.down, " cause ", q.cause); c2[o2.get("there")] = c2.get(o2.get("there"), 0) + 1
				print("   -- ms there ", c2, " of the fort ", main.day.known.size())
			"talk": for id: int in main.day.man: if id != main.day.me(): print("   -- ms ", main.day.known[id].name, " (", main.day.known[id].jobSay, "): ", main.day.say_for(id))
			"by": # by:job  stand looking at somebody who is doing that
				for id: int in main.day.man: if main.day.known.get(id, {}).get("job", "") == v and id != main.day.me(): var p2: Vector3 = main.sim.man(main.day.man[id]).pos; main.hero.active = false; var y2: float = main.sim.man(main.day.man[id]).yaw; get_viewport().get_camera_3d(); main.tcam.make_current(); main.tcam.look_at_from_position(p2 + Vector3(sin(y2 + 0.7), 0.35, cos(y2 + 0.7)) * 3.1, p2 + Vector3(0, 0.1, 0)); break
			"unprobe": main.place.probe.queue_free()
			"probe": main.place.reflect()
			"pick": main._picked(v)
			"build": main.build.act(v if v else "build"); main.build.tick(); print("   -- ms build ", main.build.words())
			"barricade": # two posts, a beam and planks behind the north gate, drawn in chalk; "with me" makes the crew raise them
				var g: Dictionary = main.place.plan.meta.gates[0]; var c := Vector3(g.x, 0, g.z - 3.2); var js: Array = main.build.joints; var at := func(x: float, y: float, z: float) -> Vector3: return c + Vector3(x, y, z)
				var add := func(n: String, a2: Vector3, b2: Vector3, j: String, r2: float) -> void: for i in main.build.parts.size(): if main.build.parts[i].name == n: main.sim.works_plan(i, a2, b2, r2, js.find(j), main.build.side)
				add.call("post", at.call(-1.2, -.45, 0), at.call(-1.2, 1.5, 0), "earth", 0.0); add.call("post", at.call(1.2, -.45, 0), at.call(1.2, 1.5, 0), "earth", 0.0); add.call("beam", at.call(-1.4, 1.61, 0), at.call(1.4, 1.61, 0), "peg", 0.0)
				for h: float in [.45, 1.0]: add.call("plank", at.call(-1.35, h, .11), at.call(1.35, h, .11), "nails", PI / 2)
				main.sim.night_order(main.hero.id, 1)
			"order": main.sim.night_order(main.hero.id, int(v))
			"tasks": for t: Dictionary in main.sim.works_tasks(): print("   -- ms task ", t.id, " phase ", t.phase, " men ", t.men, " ", t.why)
			"eyes": # eyes:x,y,z,tx,ty,tz  stand the player there and look at that
				var f := v.split_floats(","); var d := Vector3(f[3], f[4], f[5]) - Vector3(f[0], f[1], f[2]); main.hero.yaw = atan2(d.x, d.z); main.hero.pitch = atan2(d.y, Vector2(d.x, d.z).length())
			"mood": main.set_mood(v)
			"foes": main.foes = int(v)
			"auto" when main.night: main.hero.active = false; main.sim.night_auto()
			"auto": main.hero.active = false; main.sim.bot(main.men[0], float(v) if v else 0.9, 0.9, -1)
			"face": var m: Dictionary = main.sim.man(0); var t: Vector3 = main.sim.man(1).pos - m.pos; main.hero.yaw = atan2(t.x, t.z); main.hero.look = m.pos + Vector3(0, .6, 0)
			"round": # round:r,up,ahead[,man]  a free camera that far to somebody's right, above their hips and in front of them, looking at their chest
				var f := v.split_floats(","); var m: Dictionary = main.sim.man(int(f[3]) if f.size() > 3 else main.hero.id); var y: float = m.yaw; var p: Vector3 = m.chest
				main.tcam.make_current(); main.set_process(false); main.tcam.position = Vector3(m.pos) + Vector3(-cos(y), 0, sin(y)) * f[0] + Vector3(0, f[1], 0) + Vector3(sin(y), 0, cos(y)) * f[2]; main.tcam.look_at(p + Vector3(0, -0.12, 0)); main.tcam.fov = 50.0; main.view.sync(0); main.view.settle(); main.moods.follow(main.tcam.position)
			"cam": var f := v.split_floats(","); main.tcam.make_current(); main.set_process(false); main.tcam.position = Vector3(f[0], f[1], f[2]); main.tcam.look_at(Vector3(f[3], f[4], f[5])); main.tcam.fov = f[6] if f.size() > 6 else 50.0; main.view.sync(0); main.view.settle(); main.moods.follow(main.tcam.position)
			"company": # company:1  tonight's people of one side in a row before the camera (0 the garrison, 1 the war band)
				var side_ := int(v); var l: Array = main.men.filter(func(i: int) -> bool: return main.sim.man(i).side == side_); var f: Dictionary = main.place.plan.meta.fort; var c := Vector3(main.place.plan.meta.gates[0].x, 0, float(f.n) + 13.5); var d := 1.0 if side_ == 0 else -1.0; main.sim.night_stop()
				for k in l.size(): main.sim.put_man(l[k], c + Vector3((k - (l.size() - 1) * .5) * .95, .02, 0)); var q: Dictionary = main.sim.man(l[k]); print("   -- ms ", q.name, " down ", q.down)
				main.tcam.global_position = c + Vector3(0, 1.5, 6.2 * d); main.tcam.look_at(c + Vector3(0, 1.0, 0)); main.tcam.fov = 40; main.tcam.make_current(); main.set_process(false); main.moods.follow(main.tcam.global_position); main.sim.advance(0.04, 1.0); main.view.sync(0); main.view.settle()
			"live": main.set_process(true); main.hero.cam.make_current()
			"note": print(main.keep_note(v, get_viewport().get_texture().get_image()))
			"log": print("\n".join(main.log_.slice(-25)))
			"dark": RenderingServer.render_loop_enabled = v != "1" # dark:1  draw nothing until the next picture: a frame takes seconds here
			"fill": main.place.country.look_from(main.get_viewport().get_camera_3d().global_position, true) # the country as it is from the camera, all at once
			"shot":
				RenderingServer.render_loop_enabled = true; for i in 6: await get_tree().process_frame
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_environment("DIR") + "/" + v + ".png")
			"quit": get_tree().quit()
