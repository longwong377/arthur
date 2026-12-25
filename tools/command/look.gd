extends SceneTree
## Looks at the command view and takes pictures of it. Uses LampWeek if the library has it, otherwise the recording beside this file.
##   cd game; DIR=/tmp/shots SEED=7 SIDE=0 HOURS=30 LEAVES=people,work,stores,build,enemy,plan xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method gl_compatibility --resolution 1920x1080 --path . -s $PWD/../tools/command/look.gd
## It also says when a text is outside the screen, smaller than 17 at 1600 wide (20 px at 1920), or on top of another.
func _initialize() -> void: go()

func env(n: String, other: String) -> String: return OS.get_environment(n) if OS.has_environment(n) else other

func go() -> void:
	await process_frame; var side := int(env("SIDE", "0")); var week: Object
	if ClassDB.class_exists("LampWeek") and env("TAPE", "0") == "0":
		week = ClassDB.instantiate("LampWeek"); var read := {}; for f in DirAccess.get_files_at("res://data"): if f.ends_with(".json"): read[f.get_basename()] = FileAccess.get_file_as_string("res://data/" + f)
		print("load ", week.load(read), "  begin '", week.begin(JSON.stringify({"seed": int(env("SEED", "7")), "side": side, "rank": int(env("RANK", "4"))})), "'"); for i in int(env("HOURS", "30")): if not week.over() and not week.waiting(): week.step()
	else: week = load((get_script() as Script).resource_path.get_base_dir() + "/tape.gd").new(); print("recording ", week.open((get_script() as Script).resource_path.get_base_dir() + "/tape.json")); side = 0
	var v := CommandView.new(); root.add_child(v); await process_frame; v.open(week, side)
	for leaf in env("LEAVES", "people,work,stores,build,enemy,plan").split(",", false):
		v.turn(leaf); for i in 8: await process_frame
		root.get_texture().get_image().save_png(env("DIR", "/tmp") + "/command_" + leaf + ".png"); print("picture ", leaf, ", faults ", faults(v))
	quit()

func faults(v: CommandView) -> int:
	var n := 0; var seen: Array[Array] = []; var screen := root.get_visible_rect()
	for c: Control in v.root.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not c.is_visible_in_tree() or c.text == "" or v.why_box.is_ancestor_of(c): continue
		var r := c.get_global_rect(); var p := c.get_parent()
		while p and p != v.root:
			if p is ScrollContainer: r = r.intersection(p.get_global_rect())
			p = p.get_parent()
		if r.size.x < 8 or r.size.y < 8: continue
		if not screen.grow(1).encloses(r): n += 1; print("  outside: ", c.text)
		if c.get_theme_font_size("font_size") < 17: n += 1; print("  small: ", c.text)
		for q in seen: if (q[0] as Rect2).grow(-3).intersects(r.grow(-3)): n += 1; print("  on top of each other: ", c.text, " / ", q[1])
		seen.append([r, c.text])
	return n
