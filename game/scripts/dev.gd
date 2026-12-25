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
				if main.night: main._watch(0.0)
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
			"bare": main.ui.visible = false # pictures without words
			"ink": main.hero.cam.get_child(0).visible = v == "1"; main.tcam.get_child(0).visible = v == "1"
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
			"unprobe": main.place.probe.queue_free()
			"probe": main.place.reflect()
			"pick": main._picked(v)
			"mood": main.set_mood(v)
			"foes": main.foes = int(v)
			"auto" when main.night: main.hero.active = false; main.sim.night_auto()
			"auto": main.hero.active = false; main.sim.bot(main.men[0], float(v) if v else 0.9, 0.9, -1)
			"face": var m: Dictionary = main.sim.man(0); var t: Vector3 = main.sim.man(1).pos - m.pos; main.hero.yaw = atan2(t.x, t.z); main.hero.look = m.pos + Vector3(0, .6, 0)
			"cam": var f := v.split_floats(","); main.tcam.make_current(); main.set_process(false); main.tcam.position = Vector3(f[0], f[1], f[2]); main.tcam.look_at(Vector3(f[3], f[4], f[5])); main.tcam.fov = f[6] if f.size() > 6 else 50.0; main.view.sync(0); main.view.settle(); main.moods.follow(main.tcam.position)
			"live": main.set_process(true); main.hero.cam.make_current()
			"note": print(main.keep_note(v, get_viewport().get_texture().get_image()))
			"log": print("\n".join(main.log_.slice(-25)))
			"shot":
				for i in 3: await get_tree().process_frame
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_environment("DIR") + "/" + v + ".png")
			"quit": get_tree().quit()
