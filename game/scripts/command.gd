class_name CommandView
extends CanvasLayer
## The command view (7.2, 19): the slate that hangs in the headquarters, or by the war leader's fire. It runs the eight days one hour at a time and shows only what your side knows.
## Open it:  var c := CommandView.new(); add_child(c); c.night_asked.connect(...); c.closed.connect(...); c.open(week, side)      week is a LampWeek that has begun. side: 0 Romans, 1 Britons.
## When a fight is due and you are in it, the week waits and night_asked goes out with whatever week.info() says about it. Settle it, then call c.back("what to say").

signal closed
signal horns ## the ninth morning, and the road is not empty (3.3)
signal old_fort(n: int) ## out to the fort that burned (3.5)
signal lapse ## show me the place, morning by morning (7.6)
signal onward ## it is over, and you want to know what comes next (3.5)
signal night_asked(fray: Dictionary)

const SOOT := Color(0.05, 0.043, 0.047)
const BONE := Color(0.96, 0.91, 0.80)
const DIM := Color(0.80, 0.765, 0.69)
const FAINT := Color(0.96, 0.91, 0.80, 0.16)
const OCHRE := Color(0.96, 0.69, 0.30)
const WOAD := Color(0.50, 0.70, 0.93)
const RED := Color(0.97, 0.50, 0.38)
const LEAVES: Array[Array] = [["people", "People"], ["work", "Work"], ["stores", "Stores"], ["build", "Building"], ["enemy", "The enemy"], ["plan", "Tonight"]]
const WATCHES: Array[String] = ["morning", "afternoon", "early night", "late night"]
const SMALL := 18 ## at 1600 wide. 21.6 px on a 1920 screen

var mornings := false ## the sunrises of this week were kept, so they can be shown
var week: Object                ## LampWeek, or anything with the same methods
var side := 0
var me := -1
var leaf := "people"
var chosen := -1                ## the person whose card is open
var building := ""              ## the building that is being given a place
var op_id := ""                 ## the plan that is being given an hour
var op_at := ""                 ## and what it is aimed at: a place or a person. "" leaves that to whoever leads it
var bell := 0                   ## the standing order being made: when
var bell_who := 101             ## and who
var running := ""               ## "", "need" or "dusk"
var pace := 0.14                ## seconds between two hours while time runs
var status := {}
var names := {}                 ## place id -> what people call it
var tags := {}                  ## place id -> what kind of place it is
var folk := {}                  ## person id -> what people(side) says of them
var title_font: Font = load("res://ui/fonts/Marcellus-Regular.ttf")
var body_font: Font = load("res://ui/fonts/AlegreyaSans-Medium.ttf")
var root := Control.new()
var head := HBoxContainer.new()
var tabs := VBoxContainer.new()
var sheet := VBoxContainer.new()
var scroll := ScrollContainer.new()
var asks := VBoxContainer.new()
var news := VBoxContainer.new()
var foot := HBoxContainer.new()
var said := Label.new()
var said_c := BONE
var why := VBoxContainer.new()
var why_box := CenterContainer.new()
var why_dim := ColorRect.new()
var flame := Ui.Flame.new()
var wait_t := 0.0
var asked_n := 0
var told_from := 0              ## the first line of the log that has not been seen yet
var beat := 0
var opened_by: Control
var board: Array[Control] = [] ## the slate itself and all that is written on it
var ruins: Array = [] ## what the burned forts were called
var put_by := false              ## held aside, to look at the place itself

class Hours extends Control: ## the eight days as scratches on the wall, and the hours of this one: lamplit when it is light, woad when it is dark
	var day := 1; var hour := 0; var rise := 7; var length := 11
	func _draw() -> void:
		var y := size.y * 0.5
		for i in 8:
			var x := 8.0 + i * 17.0 + (4.0 if i > 3 else 0.0); var c := CommandView.OCHRE if i == day - 1 else Color(CommandView.BONE, 0.80 if i < day - 1 else 0.24); var t := 3.0 if i < day else 2.0
			draw_line(Vector2(x + 2, y - 14 + i % 3), Vector2(x - 2 + i % 2, y + 13 - i % 2), c, t)
			if i < day - 1: draw_line(Vector2(x - 7, y + 5), Vector2(x + 8, y - 5), Color(c, 0.65), 2.0)
		var from := 168.0; var w := (size.x - from) / 24.0
		for k in 24:
			var h := (rise + k) % 24; var lit := k < length; var gone := k < (hour - rise + 24) % 24; var now := h == hour; var c := CommandView.OCHRE if lit else CommandView.WOAD
			draw_rect(Rect2(from + k * w, y - (12 if now else 5), w - 3, 24 if now else 10), Color(c, 1.0 if now else 0.22 if gone else 0.62))

class Notches extends Control: ## how much of something there is, counted in small cut squares
	var of := 5; var n := 0.0; var tint := CommandView.BONE
	func _init(n_: float, of_: int, tint_: Color, w := 11.0) -> void: n = n_; of = of_; tint = tint_; custom_minimum_size = Vector2(of * w, 16); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x / of
		for i in of: draw_rect(Rect2(i * w, size.y * 0.5 - 6, w - 3, 12), Color(tint, lerpf(0.17, 1.0, clampf(n - i, 0, 1))))

func _ready() -> void:
	var even := FontVariation.new(); even.base_font = body_font; var ts := TextServerManager.get_primary_interface(); even.opentype_features = {ts.name_to_tag("lnum"): 1, ts.name_to_tag("tnum"): 1}; body_font = even # figures of one height and one width, so that columns can be read down
	for q: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]: var e := InputEventJoypadButton.new(); e.device = -1; e.button_index = q[1]; if not InputMap.action_has_event(q[0], e): InputMap.action_add_event(q[0], e)
	layer = 8; root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	var slate := ColorRect.new(); slate.set_anchors_preset(Control.PRESET_FULL_RECT); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/slate.gdshader"); slate.material = sm; root.add_child(slate); slate.resized.connect(func() -> void: sm.set_shader_parameter("size", slate.size))
	var edge := MarginContainer.new(); edge.set_anchors_preset(Control.PRESET_FULL_RECT); for m: Array in [["left", 40], ["right", 40], ["top", 22], ["bottom", 20]]: edge.add_theme_constant_override("margin_" + m[0], m[1])
	root.add_child(edge); board = [slate, edge]; var all := VBoxContainer.new(); all.add_theme_constant_override("separation", 12); edge.add_child(all)
	head.add_theme_constant_override("separation", 30); all.add_child(head); all.add_child(_rule())
	var body := HBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 26); all.add_child(body)
	tabs.custom_minimum_size.x = 172; tabs.add_theme_constant_override("separation", 4); body.add_child(tabs)
	_scroller(scroll, sheet, body, 1.9); var right := VBoxContainer.new(); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; right.size_flags_stretch_ratio = 1.0; right.add_theme_constant_override("separation", 10); body.add_child(right)
	right.add_child(asks); asks.add_theme_constant_override("separation", 4); _scroller(ScrollContainer.new(), news, right, 1.0); news.add_theme_constant_override("separation", 7)
	all.add_child(_rule()); foot.add_theme_constant_override("separation", 8); all.add_child(foot)
	why_box.set_anchors_preset(Control.PRESET_FULL_RECT); why_box.mouse_filter = Control.MOUSE_FILTER_STOP; why_box.visible = false; var card := PanelContainer.new(); why_box.add_child(card); why.custom_minimum_size.x = 900
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(SOOT, 0.985); sb.border_width_left = 5; sb.border_color = OCHRE; sb.set_content_margin_all(30); sb.shadow_color = Color(0, 0, 0, 0.6); sb.shadow_size = 40; card.add_theme_stylebox_override("panel", sb); why_dim.color = Color(SOOT, 0.72); why_dim.set_anchors_preset(Control.PRESET_FULL_RECT); why_dim.visible = false; root.add_child(why_dim); root.add_child(why_box); card.add_child(why); why.add_theme_constant_override("separation", 6)
	flame.size = Vector2(18, 20); flame.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(flame); visible = false

# ---------------------------------------------------------------- small pieces
func _scroller(s: ScrollContainer, inside: VBoxContainer, into: Control, share: float) -> void:
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.size_flags_vertical = Control.SIZE_EXPAND_FILL; s.size_flags_stretch_ratio = share; s.follow_focus = true; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; into.add_child(s)
	var pad := MarginContainer.new(); pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pad.add_theme_constant_override("margin_right", 16); s.add_child(pad); inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pad.add_child(inside)
	var bar := s.get_v_scroll_bar(); bar.custom_minimum_size.x = 5; for n: String in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]: var b := StyleBoxFlat.new(); b.bg_color = Color(BONE, 0.07 if n == "scroll" else 0.38); b.content_margin_left = 5; bar.add_theme_stylebox_override(n, b)

func _rule() -> Control: var c := ColorRect.new(); c.color = FAINT; c.custom_minimum_size.y = 2; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c

func _type(l: Control, size_: int, c: Color, f: Font = null) -> void:
	l.add_theme_font_override("font", f if f else body_font); l.add_theme_font_size_override("font_size", int(maxi(size_, SMALL) * Settings.data.text)); l.add_theme_color_override("font_color", c)

func say(into: Control, text: String, size_ := 20, c := BONE, f: Font = null, wrap := true) -> Label: ## one line of chalk
	var l := Label.new(); l.text = text; _type(l, size_, c, f); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	into.add_child(l); return l

func title(into: Control, text: String, note := "") -> void: ## a heading, with a quiet note after it
	var r := row(into); var l := say(r, text, 27, BONE, title_font, false); l.size_flags_vertical = Control.SIZE_SHRINK_END
	if note != "": var n := say(r, note, SMALL, DIM); n.size_flags_vertical = Control.SIZE_SHRINK_END

func row(into: Control, gap := 12) -> HBoxContainer: var r := HBoxContainer.new(); r.add_theme_constant_override("separation", gap); r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; into.add_child(r); return r
func flow(into: Control, gap := 6) -> HFlowContainer: var r := HFlowContainer.new(); r.add_theme_constant_override("h_separation", gap); r.add_theme_constant_override("v_separation", 2); r.size_flags_horizontal = Control.SIZE_EXPAND_FILL; into.add_child(r); return r
func space(into: Control, h := 8) -> void: var c := Control.new(); c.custom_minimum_size.y = h; into.add_child(c)
func wide(c: Control, w: float) -> Control: c.custom_minimum_size.x = w; c.size_flags_horizontal = Control.SIZE_FILL; return c

func press(into: Control, text: String, key: String, act: Callable, size_ := 20, c := BONE, on := false) -> Button: ## something you can choose: chalk underneath when the lamp is on it, a full stroke when it is what stands now
	var b := Button.new(); b.text = text; b.focus_mode = Control.FOCUS_ALL; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.set_meta("key", key); _type(b, size_, OCHRE if on else c); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for n: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		var s := StyleBoxFlat.new(); s.bg_color = Color(OCHRE, 0.12 if n == "hover" or n == "pressed" else 0.0); s.content_margin_left = 24; s.content_margin_right = 9; s.content_margin_top = 3; s.content_margin_bottom = 4; s.border_width_bottom = 2; s.border_color = OCHRE if n == "focus" else Color(OCHRE, 0.55) if on else Color(BONE, 0.0); s.draw_center = n != "focus"; b.add_theme_stylebox_override(n, s)
	for n: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(n, OCHRE)
	b.add_theme_color_override("font_disabled_color", Color(BONE, 0.42)); b.pressed.connect(act); b.mouse_entered.connect(func() -> void: if not b.disabled: b.grab_focus()); into.add_child(b); return b

func why_mark(into: Control, entry: int, key: String) -> void: ## "why" beside a line that has a cause
	if entry >= 0: var b := press(into, "why", key, explain.bind(entry), SMALL, WOAD); b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

func _wipe(c: Node) -> void: for k in c.get_children(): c.remove_child(k); k.queue_free()
func num(v: float) -> String: return str(int(roundf(v))) if absf(v) >= 10 or absf(v - roundf(v)) < 0.05 else "%.1f" % v
func big(t: String) -> String: return t.left(1).to_upper() + t.substr(1)
func ago(h: int) -> String: return "just now" if h <= 0 else "an hour ago" if h == 1 else "%d hours ago" % h if h < 24 else "a day ago" if h < 48 else "%d days ago" % int(h / 24.0)
func hour_say(h: int) -> String: return "%02d:00" % posmod(h, 24)
func ask(what: String, n := 0) -> Variant: return week.read(what, side, n)
func list(v: Variant) -> Array: return v if v is Array else []
func dict(v: Variant) -> Dictionary: return v if v is Dictionary else {}
func mood_say(v: float) -> String: return "ready to break" if v < 0.22 else "low" if v < 0.38 else "uneasy" if v < 0.5 else "steady" if v < 0.66 else "in good heart"
func fear_say(v: float) -> String: return "" if v < 0.25 else "nervous" if v < 0.45 else "frightened" if v < 0.7 else "terrified"
func tint(v: float) -> Color: return RED if v < 0.3 else OCHRE if v < 0.5 else BONE

# ---------------------------------------------------------------- open, close, time
func open(week_: Object, side_ := 0) -> void:
	week = week_; side = side_; visible = true; asked_n = 0; running = ""; told_from = 0; refresh(); _light("tab_" + leaf)

func back(words := "") -> void: ## after a night has been played by hand and settled
	visible = true; refresh(); tell(words if words != "" else "The night is over. This is what is left."); _light("one")

func thin(k: float) -> void: (board[0].material as ShaderMaterial).set_shader_parameter("deep", k) ## how much of what is behind it shows through
func aside(on: bool) -> void: ## hold the slate out of the way and look at your fort
	put_by = on; flame.visible = not on; for c in board: create_tween().tween_property(c, "modulate:a", 0.0 if on else 1.0, 0.18)
	board[1].process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT

func close() -> void: running = ""; visible = false; closed.emit()
func tell(t: String, bad := false) -> void: said.text = t; said_c = RED if bad else BONE; said.add_theme_color_override("font_color", said_c)

func order(what: String, args: Array, done := "") -> bool: ## gives an order. A refusal is shown in the words it came in
	var r: String = week.order(what, args); tell(r if r != "" else done if done != "" else "It is done.", r != ""); refresh(); return r == ""

func one_hour() -> void: running = ""; _hour(); refresh()

func run(until: String) -> void:
	if running != "": running = ""; tell("Time holds."); refresh(); return
	var stop := _halt(false); if stop != "": tell(stop); refresh(); return
	if until == "dusk" and int(status.get("dark", 0)) == 1: tell("It is already dark."); return
	running = until; wait_t = 0; tell("The hours go by. Press again to hold them."); _foot(); _light("run_" + until)

func _hour() -> void:
	if week.over(): tell(str(status.get("say", "It is over."))); return
	if week.waiting(): _fight(); return
	week.step(); if week.over() and int(week.info().left) <= 0: horns.emit(); return
	if week.waiting(): _fight()

func _fight() -> void: running = ""; var i: Dictionary = week.info(); var f: Variant = i.get("fray", i.get("due", i)); tell("They are here. This one is yours to fight."); refresh(); night_asked.emit(dict(f))

func _halt(moving := true) -> String: ## why time should stop here, or ""
	if week.over(): return "It is over. " + str(status.get("say", ""))
	if int(status.get("playerDead", 0)) == 1: return "You are dead. Choose whom to carry on as."
	var mine := 0; for a: Dictionary in list(ask("asks")): mine += int(int(a.get("asks", -1)) == me)
	if mine > 0 and (not moving or mine > asked_n): asked_n = mine; return "Somebody is waiting for your answer."
	asked_n = mine; return ""

func _process(d: float) -> void:
	if not visible: return
	var f := get_viewport().gui_get_focus_owner(); flame.visible = f is Button and f.is_visible_in_tree() and root.is_ancestor_of(f)
	if flame.visible: flame.position = flame.position.lerp(f.global_position + Vector2(2, f.size.y * 0.5 - 13), 1.0 - pow(0.000001, d))
	if running == "" or why_box.visible: return
	wait_t -= d; if wait_t > 0: return
	wait_t = pace; var was := int(status.get("dark", 0)); var last := told_from; _hour(); if not visible or running == "": return
	status = dict(ask("status")); var stop := _halt(); var worst := ""
	for e: Dictionary in list(ask("log", last)): told_from = maxi(told_from, int(e.n) + 1); if int(e.get("weight", 1)) >= 4 and running == "need": worst = str(e.say)
	if stop == "" and worst != "": stop = worst
	if stop == "" and running == "dusk" and was == 0 and int(status.get("dark", 0)) == 1: stop = "The light is going. Settle tonight's plan."; leaf = "plan"
	beat += 1
	if stop != "": running = ""; tell(stop); refresh(); _light("one")
	elif beat % 3 == 0: refresh()
	else: _head(); _news(); _paths()

func _unhandled_input(e: InputEvent) -> void:
	if visible and not e.is_echo() and (e is InputEventKey and e.keycode == KEY_L or e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_LEFT_STICK): aside(e.is_pressed()); get_viewport().set_input_as_handled(); return
	if not visible or not e.is_pressed() or e.is_echo() or put_by: return
	var used := true; var i := 0; for k in LEAVES.size(): if LEAVES[k][0] == leaf: i = k
	if e.is_action("ui_cancel"):
		if why_box.visible: hush()
		elif running != "": run(running)
		else: close()
	elif e is InputEventKey and e.keycode >= KEY_1 and e.keycode <= KEY_6: turn(LEAVES[e.keycode - KEY_1][0])
	elif e is InputEventKey and e.keycode == KEY_H: one_hour()
	elif e is InputEventKey and e.keycode == KEY_N or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_Y: run(running if running != "" else "need")
	elif e is InputEventKey and e.keycode == KEY_J or e is InputEventJoypadButton and e.button_index == JOY_BUTTON_X: run(running if running != "" else "dusk")
	elif e is InputEventJoypadButton and e.button_index == JOY_BUTTON_LEFT_SHOULDER: turn(LEAVES[posmod(i - 1, 6)][0])
	elif e is InputEventJoypadButton and e.button_index == JOY_BUTTON_RIGHT_SHOULDER: turn(LEAVES[posmod(i + 1, 6)][0])
	else: used = false
	if used: get_viewport().set_input_as_handled()

func turn(to: String) -> void: leaf = to; building = ""; op_id = ""; scroll.scroll_vertical = 0; refresh(); _light("tab_" + to)

func _light(key: String) -> void: ## put the lamp on the thing with this name
	for b in root.find_children("*", "Button", true, false): if not b.is_queued_for_deletion() and b.get_meta("key", "") == key and b.is_visible_in_tree(): b.grab_focus(); return

func refresh() -> void: ## read everything again and keep the lamp where it was
	var f := get_viewport().gui_get_focus_owner(); var key := str(f.get_meta("key", "")) if f and root.is_ancestor_of(f) else ""; var at := scroll.scroll_vertical
	status = dict(ask("status")); me = int(status.get("player", -1)); names.clear(); for p: Dictionary in list(ask("places")): names[p.id] = p.say; tags[p.id] = p.get("tag", "")
	folk.clear(); for p: Dictionary in list(dict(ask("people")).get("ours", [])): folk[int(p.id)] = p
	_head(); _tabs(); _wipe(sheet); sheet.add_theme_constant_override("separation", 5); _ending(); call("_leaf_" + leaf); _asks(); _news(); _foot(); _paths(); scroll.set_deferred("scroll_vertical", at)
	if key != "" and not why_box.visible: _light(key)

func _paths() -> void: ## left and right always lead somewhere sensible, for keys and controllers: leaves, leaf, what is waiting, and back
	var mid := sheet.find_children("*", "Button", true, false); var far := asks.find_children("*", "Button", true, false) + news.find_children("*", "Button", true, false); var tab: Control = null
	for b in tabs.get_children(): if b is Button and b.get_meta("key") == "tab_" + leaf: tab = b
	for b in tabs.get_children(): if b is Button and not (mid.is_empty() and far.is_empty()): b.focus_neighbor_right = b.get_path_to(far[0] if mid.is_empty() else mid[0])
	for g: Array in [mid, far]:
		for i in g.size():
			var b: Control = g[i]; var alone := b.get_parent() is VBoxContainer
			if alone or i == 0 or g[i - 1].get_parent() != b.get_parent(): var to: Control = tab if g == mid else mid[0] if not mid.is_empty() else tab; if to: b.focus_neighbor_left = b.get_path_to(to)
			if (alone or i == g.size() - 1 or g[i + 1].get_parent() != b.get_parent()) and not far.is_empty(): b.focus_neighbor_right = b.get_path_to(far[0]) if g == mid else b.get_path_to(b)

func _ending() -> void: ## when it is over, that comes first on every leaf
	if int(status.get("over", 0)) == 0: return
	var won := int(status.get("roman" if side == 0 else "briton", 0)); say(sheet, "You held." if won > 0 and side == 0 else "The fort is gone." if won > 0 else "It is lost." if won < 0 else "It is over.", 46, OCHRE if won > 0 else RED if won < 0 else BONE, title_font); say(sheet, str(status.get("say", "")), 22); var f := flow(sheet, 22); press(f, "What now?", "onward", func() -> void: onward.emit(), 25, OCHRE); if mornings: press(f, "See how the place changed", "lapse", func() -> void: lapse.emit(), 21, OCHRE)
	press(f, "Read the week from the first morning", "tale", tale, 21, OCHRE); space(sheet, 10)

func _fates() -> void: ## what became of everyone (3.4)
	var l := list(ask("fates")); var heads := {0: "You", 1: "Those who stood beside you", 2: "The others", 4: "The others", 3: "The ones across the wall" if side == 0 else "The ones inside the wall"}; var under := ""
	var n := [0, 0]; for q: Dictionary in l: if int(q.near) != 3: n[0 if int(q.what) < 2 else 1] += 1
	say(sheet, "%d of your own people are alive and free. %d are not." % [n[0], n[1]] if side == 0 else "", 20, DIM)
	for q: Dictionary in l:
		var h: String = heads[int(q.near)]; if h != under: under = h; space(sheet, 6); title(sheet, h)
		var r := row(sheet, 12); var c: Color = [BONE, OCHRE, WOAD, RED][int(q.what)]; wide(say(r, str(q.name), 21 if int(q.near) < 2 else 19, BONE if int(q.what) < 2 else DIM, null, false), 190).clip_contents = true
		var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", -2); r.add_child(v); say(v, big((str(q.role) + ". " if str(q.role) != "" else "") + big(str(q.how)) + "."), 19, c); if str(q.deed) != "": say(v, str(q.deed), SMALL, DIM)

func tale() -> void: ## the week as a story, in place of the leaf
	_wipe(sheet); title(sheet, "The eight days"); var v: Variant = ask("chronicle"); var lines: PackedStringArray = v.split("\n") if v is String else PackedStringArray(list(v).map(func(x: Variant) -> String: return str(dict(x).get("say", x))))
	for l: String in lines:
		if l.begins_with("Day") or l.begins_with("The morning after"): space(sheet, 6); say(sheet, l, 26, OCHRE, title_font)
		elif l.strip_edges() != "": say(sheet, l.strip_edges(), 20)
	scroll.scroll_vertical = 0

# ---------------------------------------------------------------- what is always there
func _head() -> void:
	_wipe(head); var s := status; var dark := int(s.get("dark", 0)) == 1
	var a := VBoxContainer.new(); a.custom_minimum_size.x = 560; a.add_theme_constant_override("separation", 0); head.add_child(a)
	var r := row(a, 16); say(r, "Day %d" % int(s.get("day", 1)), 46, BONE, title_font, false); var c := VBoxContainer.new(); c.alignment = BoxContainer.ALIGNMENT_CENTER; c.add_theme_constant_override("separation", 0); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(c)
	say(c, "%s,  %s" % [hour_say(int(s.get("hour", 0))), _sky()], 21, WOAD if dark else OCHRE); var left := int(s.get("left", 0)); say(c, "The horns are on the road" if left <= 0 else "It ended with %d hours to go" % left if int(s.get("over", 0)) == 1 else "%d hours until the soldiers come up the road" % left if side == 0 else "%d hours before their soldiers come" % left, SMALL, DIM)
	var h := Hours.new(); h.custom_minimum_size = Vector2(540, 32); h.day = int(s.get("day", 1)); h.hour = int(s.get("hour", 0)); h.rise = posmod(h.hour - int(s.get("t", 0)), 24); h.length = {"winter": 8, "spring": 13, "summer": 17, "autumn": 11}.get(str(s.get("season", "")), 11); a.add_child(h)
	var food := float(s.get("foodDays", 0)); var m := float(s.get("mood", 0.5)); var goods := {}; for g: Dictionary in list(dict(ask("stores")).get("goods", [])): goods[g.id] = float(g.have)
	var hurt := PackedStringArray(); for q: Array in [["hurt", "hurt"], ["sick", "sick"], ["unburied", "unburied"]]: if int(s.get(q[0], 0)) > 0: hurt.append("%d %s" % [int(s[q[0]]), q[1]])
	_four("People", "%d fit to fight" % int(s.get("fit", 0)), "of %d alive" % int(s.get("alive", 0)) + ("" if hurt.is_empty() else ".  " + ", ".join(hurt)), tint(float(s.get("fit", 0)) / maxf(1, float(s.get("alive", 1))) - 0.25))
	_four("Food", "none" if food < 0.05 else "%s days" % num(food), "eaten at %s rations" % ["hard", "fair", "generous"][clampi(int(dict(ask("stores")).get("rations", 1)), 0, 2)], tint(food / 6.0))
	_four("Materials", "%s beams" % num(goods.get("timber", 0.0)), "%s blocks of stone,  %s kg of iron" % [num(goods.get("stone", 0.0)), num(goods.get("iron", 0.0))], tint(goods.get("timber", 0.0) / 14.0))
	_four("Morale", big(mood_say(m)), ("Will they hold?" if side == 0 else "Will they come again?") if fear_say(float(s.get("fear", 0))) == "" else big(fear_say(float(s.get("fear", 0)))), tint(m))

func _four(what: String, much: String, note: String, c: Color) -> void:
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", -2); head.add_child(v); say(v, what, SMALL, DIM); say(v, much, 28, c, title_font); say(v, note, SMALL, DIM)

func _sky() -> String:
	var s := status; var w := "dark" if int(s.get("dark", 0)) == 1 else "daylight"
	for q: Array in [["snow", "snow"], ["rain", "rain"], ["fog", "fog"]]: if float(s.get(q[0], 0)) > 0.15: w += ", " + ("heavy " if float(s[q[0]]) > 0.6 else "") + q[1]
	if float(s.get("wind", 0)) > 0.6: w += ", hard wind"
	var t := float(s.get("temperature", 8)); return w + (", bitter cold" if t < -4 else ", freezing" if t <= 0 else ", cold" if t < 7 else ", mild" if t < 16 else ", warm")

func _tabs() -> void:
	_wipe(tabs); var n := 1; for l: Array in LEAVES: press(tabs, l[1], "tab_" + l[0], turn.bind(l[0]), 25, DIM, leaf == l[0]).add_theme_font_override("font", title_font); n += 1
	space(tabs, 14); say(tabs, str(status.get("title", "")), SMALL, DIM); say(tabs, "You are %s." % ("the " + str(status.get("rank", "")) if str(status.get("rank", "")) in ["commander", "second in command", "war leader"] else "a " + str(status.get("rank", ""))) if status.has("rank") else "%s commands." % status.get("leaderName", "Nobody"), SMALL, DIM)
	if int(status.get("placesLost", 0)) > 0: say(tabs, "%d places are in %s hands." % [int(status.placesLost), "their" if side == 0 else "your"], SMALL, RED if side == 0 else OCHRE)
	var air := Control.new(); air.size_flags_vertical = Control.SIZE_EXPAND_FILL; tabs.add_child(air); say(tabs, "1 to 6: the leaves\nH: one hour\nN: until needed\nJ: until dusk\nHold L: look down\nEsc: back" if Input.get_connected_joypads().is_empty() else "LB, RB: the leaves\nY: until needed\nX: until dusk\nB: back", SMALL, Color(DIM, 0.62))

func _asks() -> void:
	_wipe(asks); var all := list(ask("asks")); title(asks, "Waiting for an answer", "nobody, for now" if all.is_empty() else ""); var shown := 0
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(int(a.asks) == me) * 100000 - int(a.until) > int(int(b.asks) == me) * 100000 - int(b.until))
	for a: Dictionary in all:
		if shown == 2: say(asks, "and %d more after that" % (all.size() - 2), SMALL, DIM); break
		shown += 1; var mine := int(a.asks) == me; var r := row(asks, 4); say(r, str(a.say), 20, BONE if mine else DIM); why_mark(r, int(a.get("entry", -1)), "askwhy_%d" % int(a.id))
		if not mine: say(asks, "%s will decide." % folk.get(int(a.asks), {}).get("name", "Somebody else"), SMALL, DIM); continue
		var f := flow(asks, 2); var opts := list(a.choices); for i in opts.size(): press(f, str(opts[i]), "ask_%d_%d" % [int(a.id), i], func() -> void: order("answer", [me, int(a.id), i], "You have answered.")  , 19, OCHRE)
		var left := int(a.until) - int(status.get("t", 0)); if left < 24: say(asks, "They will not wait longer than %s." % ("an hour" if left <= 1 else "%d hours" % left), SMALL, DIM)
	asks.add_child(_rule())

func _news() -> void:
	_wipe(news); title(news, "What just happened"); var all := list(ask("log", 0)); var n := 0
	for i in range(all.size() - 1, -1, -1):
		var e: Dictionary = all[i]; if n >= 14: break
		n += 1; told_from = maxi(told_from, int(e.n) + 1); var w := int(e.get("weight", 1)); var r := row(news, 8); var c := say(r, "%s\nday %d" % [e.clock, int(e.day)] if n == 1 or int(all[mini(i + 1, all.size() - 1)].day) != int(e.day) else str(e.clock), SMALL, DIM, null, false); c.custom_minimum_size.x = 56; c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		say(r, str(e.say), 19, RED if w >= 4 else BONE if w >= 2 else DIM).size_flags_vertical = Control.SIZE_SHRINK_BEGIN; why_mark(r, int(e.n), "why_%d" % int(e.n))
	if n == 0: say(news, "Nothing yet. The first morning is quiet.", 19, DIM)

func _foot() -> void:
	if said.get_parent(): said.get_parent().remove_child(said)
	_wipe(foot)
	var ended := int(status.get("over", 0)) == 1
	if not ended: press(foot, "Hold" if running != "" else "One hour", "one", (func() -> void: run(running)) if running != "" else one_hour, 22); press(foot, "Until something needs you", "run_need", run.bind("need"), 22, BONE, running == "need"); press(foot, "Until dusk", "run_dusk", run.bind("dusk"), 22, BONE, running == "dusk")
	_type(said, 21, said_c); said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; said.size_flags_horizontal = Control.SIZE_EXPAND_FILL; said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; said.custom_minimum_size.y = 52; foot.add_child(said); press(foot, "Back to the gate" if ended else "Back to your own two hands", "close", close, 22)

func explain(entry: int) -> void: ## why it happened, step by step
	opened_by = get_viewport().gui_get_focus_owner(); running = ""; var key := str(opened_by.get_meta("key", "")) if opened_by else ""; why_box.set_meta("key", key); _wipe(why); title(why, "Why it happened"); var v: Variant = ask("explain", entry); var lines: PackedStringArray = v.split("\n", false) if v is String else PackedStringArray(list(v).map(func(x: Variant) -> String: return x if x is String else str(dict(x).get("say", x)))); var n := 0
	for l in lines:
		if n == 11: say(why, "and further back than anyone can say.", SMALL, DIM); break
		var deep := 0; while deep < l.length() and l[deep] == " ": deep += 1
		var r := row(why, 0); wide(Control.new(), 0); var pad := Control.new(); pad.custom_minimum_size.x = mini(deep, 16) * 13; r.add_child(pad); say(r, big(l.strip_edges()), 21 if deep == 0 else 19, BONE if deep == 0 else DIM); n += 1
	space(why, 6); press(why, "I see", "hush", hush, 22, OCHRE).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; why_box.visible = true; why_dim.visible = true; _light("hush")

func hush() -> void: why_box.visible = false; why_dim.visible = false; _light(str(why_box.get_meta("key", "one")))

# ---------------------------------------------------------------- the leaves
func _wounds(p: Dictionary, most := 1) -> String: ## the worst first
	var w := PackedStringArray(); var all := list(p.get("wounds", [])).duplicate(); all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.deep) + int(a.bleeding) + int(a.bad) > float(b.deep) + int(b.bleeding) + int(b.bad))
	for x: Dictionary in all.slice(0, most): w.append("%s, %s%s" % [x.part, x.how, ", bleeding" if int(x.bleeding) else ", gone bad" if int(x.bad) else "" if int(x.dressed) else ", not dressed"])
	if all.size() > most: w[-1] += ", and %d more" % (all.size() - most)
	if str(p.get("ill", "")) != "": w.append(str(p.ill))
	return ".  ".join(w)

func _group(p: Dictionary) -> String: return str(p.get("clan", "")) if side == 1 and str(p.get("clan", "")) != "" else ["The first squad", "The second squad", "The third squad"][int(p.get("band", 0))] if side == 0 and int(p.get("band", -1)) in [0, 1, 2] and int(p.get("fighter", 0)) else "The others"

func _leaf_people() -> void:
	if int(status.get("over", 0)) == 1: _fates(); return
	if int(status.get("playerDead", 0)) == 1: say(sheet, "You are dead. Choose one of your own to carry on as.", 23, RED)
	var here: Array = folk.values().filter(func(p: Dictionary) -> bool: return not str(p.state) in ["dead", "gone"]); var lost: Array = folk.values().filter(func(p: Dictionary) -> bool: return str(p.state) in ["dead", "gone"])
	if chosen >= 0 and folk.has(chosen) and here.has(folk[chosen]): _card(folk[chosen])
	var groups := {}; for p: Dictionary in here: var g := _group(p); if not groups.has(g): groups[g] = []
	for p: Dictionary in here: groups[_group(p)].append(p)
	var order_: Array = groups.keys(); order_.sort_custom(func(a: String, b: String) -> bool: return ["The first squad", "The second squad", "The third squad", "The others"].find(a) < ["The first squad", "The second squad", "The third squad", "The others"].find(b)) 
	for g: String in order_:
		title(sheet, big(g), "%d here" % groups[g].size())
		for p: Dictionary in groups[g]:
			var r := row(sheet, 10); var b: Button = wide(press(r, str(p.name), "who_%d" % int(p.id), pick.bind(int(p.id)), 21, BONE, int(p.id) == chosen), 178); b.clip_text = true
			var doing := str(p.jobSay) if str(p.state) != "held" else "held by the enemy"; var j := say(r, (str(p.role) + ", " if str(p.role) != "" else "") + doing, 19, DIM); j.size_flags_stretch_ratio = 1.15; var w := _wounds(p); var wl := say(r, w if w != "" else "whole", 19, Color(DIM, 0.6) if w == "" else OCHRE if int(p.fit) else RED); wl.size_flags_stretch_ratio = 1.1
			var m := float(p.mood); var fear := fear_say(float(p.get("fear", 0))); wide(say(r, fear if fear != "" else mood_say(m), 19, tint(1.0 - float(p.fear)) if fear != "" else tint(m), null, false), 118)
	if not lost.is_empty(): space(sheet); title(sheet, "Not here any more"); for p: Dictionary in lost: var r := row(sheet, 10); wide(say(r, str(p.name), 20, DIM, null, false), 178); say(r, big(str(p.get("end", p.state))), 19, DIM); why_mark(r, int(p.get("endEntry", -1)), "end_%d" % int(p.id))

func pick(id: int) -> void:
	if int(status.get("over", 0)) == 1: tell("It is over. There are no more orders to give."); return
	if int(status.get("playerDead", 0)) == 1: order("carryOn", [id], "You go on as %s." % folk.get(id, {}).get("name", "one of your own")); return
	chosen = -1 if chosen == id else id; scroll.scroll_vertical = 0; refresh(); _light("job_" if chosen >= 0 else "who_%d" % id)

func _card(short: Dictionary) -> void: ## one person, and what you can ask of them
	var p := dict(ask("person", int(short.id))); if p.is_empty(): p = short
	title(sheet, str(p.name), "%s, %d, %s.  In %s." % [p.role if str(p.role) != "" else p.rank, int(p.age), p.from if str(p.clan) == "" else p.clan, p.place])
	var w := _wounds(p, 9); if w != "": say(sheet, "Hurt:  " + w, 19, OCHRE)
	var about := PackedStringArray(list(p.get("traits", [])).map(func(t: String) -> String: return big(t))); if not about.is_empty(): say(sheet, ".  ".join(about) + ".", 19, DIM)
	var close_ := PackedStringArray(list(p.get("close", [])).slice(0, 4).map(func(c: Dictionary) -> String: return "%s %s" % [big(str(c.how)), c.name])); if not close_.is_empty(): say(sheet, ".  ".join(close_) + ".", 19, DIM)
	var mem := list(p.get("memories", [])); if not mem.is_empty(): say(sheet, "Remembers: " + str(mem[-1].say), 19, DIM)
	var good := PackedStringArray(); for k: String in dict(p.get("skills", {})): if p.skills[k] in ["a master", "very good", "good"]: good.append("%s (%s)" % [k, p.skills[k]])
	if not good.is_empty(): say(sheet, "Best at " + ", ".join(good), 19, DIM)
	say(sheet, "Set to work at", SMALL, DIM); var f := flow(sheet, 0); var own := int(p.id) == me; press(f, "whatever is needed", "job_", order.bind("chooseJob" if own else "setJob", [me, ""] if own else [me, int(p.id), ""], "%s goes where the need is." % p.name), 19)
	for j: Dictionary in list(dict(ask("board")).get("jobs", [])): press(f, str(j.say), "job_" + str(j.id), order.bind("chooseJob" if own else "setJob", [me, j.id] if own else [me, int(p.id), j.id], "%s: %s." % [p.name, j.say]), 19, BONE, str(p.job) == str(j.id))
	say(sheet, "Stands watch in the", SMALL, DIM); f = flow(sheet, 0); for i in 4: press(f, WATCHES[i], "shift_%d" % i, order.bind("setShift", [me, int(p.id), i], "%s takes the %s watch." % [p.name, WATCHES[i]]), 19)
	if int(status.get("leader", -1)) == me and not own: # appointing, and being rid of somebody
		say(sheet, "Make them", SMALL, DIM); f = flow(sheet, 0); for q: Array in ([["second", "your second"], ["watch", "watch officer"], ["standard", "standard-bearer"], ["surgeon", "surgeon"], ["smith", "smith"], ["engineer", "engineer"], ["stores", "keeper of the stores"], ["scouts", "head scout"], ["leader", "squad leader"], ["none", "an ordinary fighter"]] if side == 0 else [["second", "your second"], ["watch", "keeper of the fires"], ["surgeon", "healer"], ["smith", "smith"], ["engineer", "engine builder"], ["stores", "keeper of the stores"], ["scouts", "scout leader"], ["horn", "horn-player"], ["leader", "band leader"], ["none", "an ordinary warrior"]]):
			press(f, q[1], "make_" + q[0], order.bind("appoint", [me, int(p.id), q[0]], "%s is %s now." % [p.name, q[1]]), 19)
		press(sheet, "Send them away", "send", order.bind("sendAway", [me, int(p.id)], "%s goes out of the gate." % p.name), 19, RED).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	press(sheet, "Put the slate back", "who_x", pick.bind(int(p.id)), 19, DIM).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; space(sheet)

func _step(into: Control, key: String, less: Callable, more: Callable, n: float, of: int, c: Color) -> void: ## fewer, how many, more
	press(into, "less", key + "_less", less, SMALL, DIM); into.add_child(Notches.new(n, of, c)); press(into, "more", key + "_more", more, SMALL, DIM)

func _leaf_work() -> void:
	var b := dict(ask("board")); var jobs := list(b.get("jobs", [])); title(sheet, "Work", "hands on it, hands wanted, and what comes first")
	jobs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return maxf(x.wanted, x.on) > maxf(y.wanted, y.on))
	for j: Dictionary in jobs:
		var on := int(j.on); var want := int(j.wanted); var r := row(sheet, 8); var short := on < want; say(r, big(str(j.say)), 20, BONE if on + want > 0 else DIM); wide(say(r, "%d of %d" % [on, want] if want > 0 else str(on) if on > 0 else "nobody", 20, OCHRE if short else BONE if on > 0 else DIM, null, false), 78)
		var pr := float(j.priority); _step(r, "prio_" + str(j.id), order.bind("setPriority", [me, j.id, maxf(0, pr - 1)], "%s matters less now." % big(str(j.say))), order.bind("setPriority", [me, j.id, minf(4, pr + 1)], "%s comes first now." % big(str(j.say))), pr, 4, OCHRE)
	var off := int(b.get("handOff", 0)); var chief := int(status.get("leader", -1)) == me
	if chief: # what bores you can be somebody else's (7.2)
		space(sheet); title(sheet, "Who sees to it", "%s does what you hand over" % folk.get(int(status.get("second", -1)), {}).get("name", "whoever is best at it"))
		for q: Array in [[1, "Who does what work"], [2, "What gets built"], [4, "The food and how it is shared"], [8, "The nights"], [16, "Quarrels and punishment"]]:
			var r := row(sheet, 2); say(r, q[1], 20); for i in 2: press(r, ["you", "handed over"][i], "off_%d_%d" % [q[0], i], order.bind("handOff", [me, off | q[0] if i else off & ~int(q[0])], "You will see to it yourself." if i == 0 else "It is in other hands now."), 20, DIM, (off & int(q[0]) != 0) == (i == 1))
	space(sheet); title(sheet, "Sentries"); for q: Array in [["By night", "sentries", 0], ["By day", "dayGuard", 1]]:
		var n := int(b.get(q[1], 0)); var r := row(sheet, 8); say(r, q[0], 20); wide(say(r, str(n), 20, BONE, null, false), 78); var other := [int(b.get("sentries", 0)), int(b.get("dayGuard", 0))]; var lo := other.duplicate(); lo[q[2]] = maxi(0, n - 1); var hi := other.duplicate(); hi[q[2]] = n + 1
		_step(r, q[1], order.bind("sentries", [me] + lo, "%s, %d stand guard." % [q[0], maxi(0, n - 1)]), order.bind("sentries", [me] + hi, "%s, %d stand guard." % [q[0], n + 1]), n / 3.0, 4, WOAD)
	space(sheet); title(sheet, "Rules of the house"); var rules := dict(b.get("rules", {}))
	for k: String in rules: var r := row(sheet, 2); wide(say(r, big(k), 20, BONE, null, false), 170); for i in 3: press(r, ["hard", "fair", "generous"][i], "rule_%s_%d" % [k, i], order.bind("setRule", [me, k, i], "%s: %s from now on." % [big(k), ["hard", "fair", "generous"][i]]), 20, DIM, int(rules[k]) == i)
	_bells(list(b.get("standing", []))); _areas()
	if not ruins.is_empty(): # a place you know the way to (3.5)
		var p := dict(folk.get(me, {})); var why := "It is dark. Go by day." if int(status.get("dark", 0)) == 1 else "" if str(p.get("state", "")) == "awake" else "You are in no state to walk there."
		space(sheet); title(sheet, "Beyond the walls"); for n in ruins.size(): var r := row(sheet, 12); wide(say(r, "%s, burned. Two hours there and two back.%s" % [ruins[n], " " + why if why != "" else ""], 20, DIM if why != "" else BONE), 560); if why == "": press(r, "Walk there", "ruin_%d" % n, func() -> void: old_fort.emit(n), 20, OCHRE)

const WHEN: Array[String] = ["When the alarm is raised", "When a way in is lost", "When the leader falls"]

func _troop(g: int) -> String: return "everyone" if g == 101 else "the cooks and helpers" if g == 100 else ["the first squad", "the second squad", "the third squad"][g] if side == 0 and g < 3 else "your own band" if g == int(folk.get(me, {}).get("band", -1)) else "band %d" % (g + 1)
func _bells(have: Array) -> void: ## orders given ahead of time (6.4, 7.2)
	space(sheet); title(sheet, "Standing orders", "none yet" if have.is_empty() else "")
	for q: Dictionary in have: var r := row(sheet, 10); say(r, "%s, %s go to %s." % [WHEN[int(q.when)], _troop(int(q.group)), names.get(q.place, q.place)], 20); press(r, "forget it", "bellx_%d_%d" % [int(q.when), int(q.group)], order.bind("standing", [me, int(q.when), "", int(q.group)], "That order is taken back."), 19, DIM)
	var f := flow(sheet, 0); for i in 3: press(f, WHEN[i], "bell_%d" % i, func() -> void: bell = i; refresh(), 19, DIM, bell == i)
	f = flow(sheet, 0); var groups: Array = [101, 100]; var bands := {}; for p: Dictionary in folk.values(): if int(p.get("fighter", 0)) == 1 and int(p.get("band", -1)) >= 0 and int(p.band) < 100 and (side == 0 or int(p.band) == int(folk.get(me, {}).get("band", -1))): bands[int(p.band)] = 1
	var bk := bands.keys(); bk.sort(); for g: int in groups + bk: press(f, _troop(g), "troop_%d" % g, func() -> void: bell_who = g; refresh(), 19, DIM, bell_who == g)
	f = flow(sheet, 0); say(f, "go to", 19, DIM, null, false); for id: String in _mine_places(): press(f, str(names[id]), "bellgo_" + id, func() -> void: order("standing", [me, bell, id, bell_who], "Everyone is told: %s, %s go to %s." % [WHEN[bell].to_lower(), _troop(bell_who), names[id]]), 19, OCHRE)

func _mine_places() -> Array: return names.keys().filter(func(k: String) -> bool: return (k.begins_with("camp_") if side == 1 else not k.begins_with("camp_") and not k in ["houses", "brewhouse", "hall", "huts", "forge", "home_store", "pens"]))

func _areas() -> void: ## where people may go, and where they run (7.2)
	space(sheet); title(sheet, "Where people may go", "shut a place, or say where to run when the bell rings"); var now := {}; for p: Dictionary in list(ask("places")): now[p.id] = int(p.get("area", 0))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 18); sheet.add_child(g)
	for id: String in _mine_places():
		var r := row(g, 0); say(r, big(str(names[id])), 20); for i in 3: press(r, ["open", "shut", "run here"][i], "area_%s_%d" % [id, i], order.bind("setArea", [me, id, i], "%s: %s." % [big(str(names[id])), ["open to everyone", "nobody goes in", "whoever cannot fight runs here"][i]]), SMALL, DIM, int(now.get(id, 0)) == i)

func _leaf_stores() -> void:
	sheet.add_theme_constant_override("separation", 9)
	var s := dict(ask("stores")); var food := float(s.get("foodDays", 0)); title(sheet, "Stores", "There is food for %s days." % num(food) if food >= 0.05 else "There is nothing left to eat."); sheet.add_child(Notches.new(food, 8, tint(food / 6.0), 40))
	for g: Dictionary in list(s.get("goods", [])):
		var r := row(sheet, 12); var have := float(g.have); wide(say(r, big(str(g.say)), 20, BONE if have > 0.05 else DIM, null, false), 236); wide(say(r, "%s %s" % [num(have), g.unit] if have > 0.05 else "none", 20, OCHRE if have > 0.05 else RED, null, false), 118)
		var at := PackedStringArray(); var wh := dict(g.get("where", {})); for k: String in wh: at.append(str(names.get(k, k)) + (" " + num(wh[k]) if wh.size() > 1 else ""))
		if float(g.get("atHome", 0)) > 0.05: at.append("%s at home" % num(g.atHome))
		say(r, ",  ".join(at), 19, DIM)
	var made := dict(s.get("made", {}))
	if not made.is_empty(): space(sheet); say(sheet, "Made and ready:  " + ",  ".join(PackedStringArray(made.keys().map(func(k: String) -> String: return "%d %s" % [int(made[k]), k.trim_suffix("s") if int(made[k]) == 1 else k]))), 20)

func _here(text: String, place: String) -> String: return big(text.replace("on here", "on " + place).replace("behind here", "behind " + place).replace("below here", "below " + place).replace(" here", " " + place))

func _leaf_build() -> void:
	var w := dict(ask("works")); var open_ := list(w.get("open", [])); var goods := {}; for g: Dictionary in list(dict(ask("stores")).get("goods", [])): goods[g.id] = g
	title(sheet, "Under way", "nothing" if open_.is_empty() else ""); for o: Dictionary in open_:
		var r := row(sheet, 10); say(r, big(str(o.say)), 20); if int(o.waiting): wide(say(r, "waiting for materials", 19, RED, null, false), 170)
		r.add_child(Notches.new(float(o.done) * 10, 10, OCHRE)); press(r, "stop", "stop_%d" % int(o.id), order.bind("stopWork", [me, int(o.id)], "They put their tools down."), 19, DIM)
	var walls := list(ask("places")).filter(func(p: Dictionary) -> bool: return side == 0 and str(p.get("tag", "")) in ["wall", "gate"])
	if not walls.is_empty():
		space(sheet); title(sheet, "How it stands"); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 26); g.add_theme_constant_override("v_separation", 4); sheet.add_child(g)
		for p: Dictionary in walls: var q := row(g, 10); var v := float(p.whole); var lost_ := str(p.heldBy) != "roman"; wide(say(q, big(str(p.say)), 20, BONE, null, false), 142); q.add_child(Notches.new(v * 10, 10, tint(v - 0.15), 9)); wide(say(q, "theirs" if lost_ else "sound" if v > 0.9 else "worn" if v > 0.7 else "patched" if v > 0.5 else "broken" if v > 0.2 else "a gap", 19, RED if lost_ else tint(v - 0.15), null, false), 74)
	space(sheet); title(sheet, "What could be done", "hours of work, hands, and what it takes")
	for b: Dictionary in list(w.get("could", [])):
		var where := list(b.get("where", [])); if where.is_empty(): continue
		var can := int(b.materials) == 1; var r := row(sheet, 10); var text := str(b.say); var tag := str(tags.get(where[0], "place")); var same := where.all(func(x: String) -> bool: return tags.get(x, "") == tag); var one := _here(text, str(names.get(where[0], where[0])) if where.size() == 1 else "a " + tag if same and tag in ["wall", "gate", "tower", "ditch"] else "a building")
		var bt := press(r, one, "build_" + str(b.id), site.bind(str(b.id)), 20, BONE if can else DIM, building == str(b.id)); bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bt.clip_text = true; bt.size_flags_stretch_ratio = 1.5
		var need := PackedStringArray(); var needs := dict(b.needs); for k: String in needs: need.append("%s %s" % [num(needs[k]), goods.get(k, {}).get("say", k)])
		wide(say(r, "%d h, %d" % [int(b.hours), int(b.crew)], 19, DIM, null, false), 72); say(r, ", ".join(need), 19, DIM if can else RED)
		if building == str(b.id): var f := flow(sheet, 0); say(f, "      Where?", 19, DIM, null, false); for p: String in where: press(f, str(names.get(p, p)), "at_" + p, func() -> void: building = "" ; order("startWork", [me, b.id, p], "They start on it: %s." % names.get(p, p)), 20, OCHRE)

func site(id: String) -> void: building = "" if building == id else id; refresh(); if building != "": for p: Dictionary in list(dict(ask("works")).get("could", [])): if p.id == id: _light("at_" + str(p.where[0]))

func _leaf_enemy() -> void:
	title(sheet, "What you believe", "who said so, and how old it is"); var k := list(ask("known")); if k.is_empty(): say(sheet, "Nothing. Nobody has looked.", 20, DIM)
	for q: Dictionary in k:
		var r := row(sheet, 12); var h := int(q.hoursOld); var from := int(q.from); var rumour := from < 0; var text := str(q.say).trim_prefix("Only what people say: "); say(r, text, 21, BONE if not rumour and h < 24 else DIM)
		var src := "only talk" if rumour else str(folk.get(from, {}).get("name", "somebody")) + ", " + ago(h); wide(say(r, src, 19, DIM if rumour else OCHRE if h < 24 else RED, null, false), 206); why_mark(r, int(q.get("entry", -1)), "know_" + str(q.id))
	var seen := list(dict(ask("people")).get("seen", [])).filter(func(p: Dictionary) -> bool: return int(p.get("famous", 0)) == 1); if not seen.is_empty(): space(sheet); title(sheet, "Known by name"); for p: Dictionary in seen.slice(0, 6): say(sheet, "%s%s, last seen %s" % [p.name, ", " + str(p.role) if str(p.role) != "" else "", ago(int(status.get("t", 0)) - int(p.lastSeen))], 20)
	if side == 1: space(sheet); title(sheet, "The clans"); for c: Dictionary in list(ask("clans")): var r := row(sheet, 12); wide(say(r, big(str(c.name)), 21), 200); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", -2); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(v); say(v, "%d warriors, %s. They bring %s." % [int(c.warriors), c.state, c.brings], 19); say(v, "They want %s." % c.wants, 19, DIM); wide(say(r, big(str(c.heart)), 19, tint(float(c.pledge))), 180)
	var held := list(dict(ask("people")).get("held", [])); if not held.is_empty(): space(sheet); title(sheet, "Held by you"); for p: Dictionary in held: say(sheet, "%s, %s" % [p.name, p.rank], 20)

func _leaf_plan() -> void:
	var p := dict(ask("plans")); var coming := list(p.get("coming", [])); title(sheet, "Tonight", "nothing is settled" if coming.is_empty() else ""); for c: Dictionary in coming: var r := row(sheet, 12); say(r, big(str(c.say)) + ".", 22, OCHRE); wide(say(r, "%s, %s" % [c.clock, "in %d hours" % maxi(0, int(c.at) - int(status.get("t", 0)))], 20, WOAD, null, false), 170); wide(say(r, "by " + str(folk.get(int(c.by), {}).get("name", "your leader")), 19, DIM, null, false), 130)
	if side == 1: # each night is yours to choose (4.1)
		var home: bool = week.info().get("stayIn", false); var r := row(sheet, 12); wide(say(r, "You are staying by the fire. Your own people will notice." if home else "When they go to the fort, you go with them.", 20, BONE), 560); press(r, "Go with them" if home else "Stay by the fire", "stay", order.bind("stayIn", [me, 0 if home else 1], "They know."), 20, OCHRE)
	say(sheet, str(p.get("counsel", "")), 21); space(sheet, 4); title(sheet, "What could be done")
	for o: Dictionary in list(p.get("could", [])):
		var can := int(o.can) == 1; var id := str(o.id); var r := row(sheet, 10); var b := press(r, big(str(o.say)), "op_" + id, settle_op.bind(id), 20, BONE if can else Color(BONE, 0.45), op_id == id); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.clip_text = true
		var note := "everyone" if int(o.everyone) else "%d go" % int(o.most) if int(o.least) == int(o.most) else "%d to %d go" % [int(o.least), int(o.most)] if int(o.most) < 900 else "at least %d" % int(o.least) if int(o.least) > 1 else ""; if int(o.get("tried", 0)) > 0: note += ("" if note == "" else ", ") + "tried %s" % ("once" if int(o.tried) == 1 else "%d times" % int(o.tried))
		wide(say(r, note if can else "not possible now", 19, DIM, null, false), 190)
		if op_id == id:
			var f := flow(sheet, 0)
			if int(status.get("leader", -1)) != me: # not yours to settle: speak for it, offer to go, or take your own few (5.4)
				press(f, "Speak up for it", "hr_-1", order.bind("speakUp", [me, id], "You have said what you think."), 20, OCHRE); press(f, "Offer to go", "go", order.bind("volunteer", [me, id], "You will be asked first."), 20, OCHRE)
				if int(o.raid) == 1: press(f, "Take your own eight", "mine", order.bind("raid", [me, id, op_at, _own(int(o.most))], "Your people know. They are getting ready."), 20, OCHRE); _aims(o, id)
				continue
			_aims(o, id); f = flow(sheet, 0)
			say(f, "      When?", 19, DIM, null, false); press(f, "let me judge the hour", "hr_-1", _set_op.bind(id, -1), 20, OCHRE); var rise := posmod(int(status.get("hour", 0)) - int(status.get("t", 0)), 24)
			for h in 24: var c := posmod(rise + h, 24); if (int(o.byDay) == 1) == (h < 9): press(f, hour_say(c), "hr_%d" % c, _set_op.bind(id, c), 20, WOAD)
	space(sheet); title(sheet, "The way you mean to win"); for d: Dictionary in list(p.get("ways", [])): var b := press(sheet, str(d.say), "way_" + str(d.id), order.bind("doctrine", [me, d.id], "That is how it will be done."), 20, DIM, str(p.get("way", "")) == str(d.id)); b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _own(most: int) -> Array: ## the fit people of your own eight, yourself among them
	var band := int(folk.get(me, {}).get("band", -1)); var v: Array = folk.values().filter(func(p: Dictionary) -> bool: return int(p.id) != me and int(p.get("band", -2)) == band and int(p.get("fit", 0)) == 1).map(func(p: Dictionary) -> int: return int(p.id)); return [me] + v.slice(0, maxi(0, mini(most, 8) - 1))

func _aims(o: Dictionary, id: String) -> void: ## where it goes in, or whom it is for (6.2)
	var kind := str(o.get("aim", "")); if kind == "": return
	var l: Array = [["", "wherever looks best" if kind != "who" else "whoever leads them"]]
	if kind == "who": for p: Dictionary in list(dict(ask("people")).get("seen", [])).filter(func(p: Dictionary) -> bool: return int(p.get("famous", 0)) == 1).slice(0, 8): l.append([str(int(p.id)), str(p.name)])
	else: for q: Array in ([["wall_n", "the north wall"], ["wall_e", "the east wall"], ["wall_s", "the south wall"], ["wall_w", "the west wall"]] if kind == "wall" else [["gate_n", "the north gate"], ["gate_s", "the south gate"]] if kind == "gate" else [["granary", "the granary"], ["hq", "the headquarters"], ["barrack_a", "the east barracks"], ["barrack_b", "the west barracks"], ["workshop", "the workshop"], ["hospital", "the hospital"], ["stable", "the stable"], ["cookhouse", "the cookhouse"]] if side == 1 else [["camp_yard", "the engine yard"], ["camp_store", "the camp stores"], ["camp_huts", "the shelters"], ["camp_pit", "the prisoners' pit"]]): l.append(q)
	var f := flow(sheet, 0); say(f, "      At what?", 19, DIM, null, false); for q: Array in l: press(f, q[1], "aim_" + q[0], func() -> void: op_at = q[0]; refresh(), 20, WOAD, op_at == q[0])

func settle_op(id: String) -> void: op_at = ""; op_id = "" if op_id == id else id; refresh(); _light("hr_-1")
func _set_op(id: String, hour: int) -> void: op_id = ""; order("tonight", [me, id, op_at, hour], "It is settled. Everyone will be told.")
