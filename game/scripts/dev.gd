extends Node
## Developer hands: takes pictures and plays by itself. Runs only when DEV is set.
## DEV="wait:2;shot:title;pick:roman;auto;wait:3;shot:fight;key:escape;shot:pause;quit"
var main: Node
func _ready() -> void: run()
func run() -> void:
	print("renderer ", RenderingServer.get_current_rendering_method(), " ", RenderingServer.get_video_adapter_name())
	for c in OS.get_environment("DEV").split(";"):
		var a := c.split(":"); var v := a[1] if a.size() > 1 else ""
		match a[0]:
			"wait": for i in int(float(v) * 10): main.sim.advance(0.1, main.speed); main.hear(main.sim.events()); main._referee(0.1)
			"frames": for i in int(v): await get_tree().process_frame
			"pick": main._picked(v)
			"mood": main.set_mood(v)
			"foes": main.foes = int(v)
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
