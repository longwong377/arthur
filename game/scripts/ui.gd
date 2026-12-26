class_name Ui
extends CanvasLayer
## Everything drawn on the glass. Quiet by default: one flame, a few words, no frames or bars.

signal picked(what: String)
const INK := Color(0.055, 0.045, 0.05)
const BONE := Color(0.96, 0.91, 0.80)
const DIM := Color(0.96, 0.91, 0.80, 0.62)
const FLAME := Color(1.0, 0.66, 0.24)

var title_font: Font = load("res://ui/fonts/Marcellus-Regular.ttf")
var body_font: Font = load("res://ui/fonts/AlegreyaSans-Medium.ttf")
var root := Control.new()
var shade := ColorRect.new()
var hurt := ColorRect.new()
var hurt_mat := ShaderMaterial.new()
var page := VBoxContainer.new()
var hint := Label.new()
var hint_t := 0.0
var prompt := Label.new() # what the hands could do here
var voice := Label.new()  # what somebody near you is shouting
var voice_t := 0.0
var dark := ColorRect.new()
var far := Label.new() ## where you are, while the road is dark and the hours go by
var lids := ColorRect.new() ## your own eyelids, on watch
var flame := Flame.new()
var focus_to: Control
var here := ""

class Flame extends Control: ## the lamp: small stacked cubes of light, never the same twice
	var level := 1.0
	func _process(_d: float) -> void: queue_redraw()
	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.001; var u := floorf(size.x / 9.0); var w := [1, 3, 5, 5, 5, 3, 3, 1, 1]
		for y in 9:
			var sway := sin(t * 5.0 + y * 0.7) * 0.10 * y + sin(t * 11.3 + y) * 0.05 * y; var n: float = w[y] * (0.75 + 0.25 * level) + sin(t * 9.0 + y * 1.9) * 0.5
			var i := int(maxf(1, roundf(n))); if y > 8 * level: continue
			for x in i:
				var k := absf(x - (i - 1) * 0.5) / 2.5; var c := Color(1.0, 0.93, 0.62).lerp(Color(1.0, 0.60, 0.16), clampf(k * 1.2 + y * 0.07, 0, 1)).lerp(Color(0.82, 0.20, 0.06), clampf(y * 0.13 + k * 0.4 - 0.45, 0, 1))
				draw_rect(Rect2(roundf(size.x * 0.5 + (x - i * 0.5 + sway) * u), size.y - (y + 1) * u, u, u), c)

func _ready() -> void:
	layer = 5; root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root)
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT); hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE; hurt_mat.shader = load("res://shaders/hurt.gdshader"); hurt.material = hurt_mat; root.add_child(hurt)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT); shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/shade.gdshader"); shade.material = sm; root.add_child(shade)
	page.set_anchors_preset(Control.PRESET_LEFT_WIDE); page.offset_left = 96; page.offset_right = 860; page.offset_top = 40; page.offset_bottom = -40; page.alignment = BoxContainer.ALIGNMENT_CENTER; page.add_theme_constant_override("separation", 2); root.add_child(page)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); hint.offset_top = -92; hint.offset_bottom = -34; hint.offset_left = 80; hint.offset_right = -80; hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _type(hint, body_font, 25, BONE); hint.grow_vertical = Control.GROW_DIRECTION_BEGIN; hint.modulate.a = 0; root.add_child(hint)
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); prompt.offset_left = -400; prompt.offset_right = 400; prompt.offset_top = -168; prompt.offset_bottom = -124; prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _type(prompt, body_font, 24, BONE); for l: Label in [prompt, voice]: l.add_theme_constant_override("outline_size", 9); l.add_theme_color_override("font_outline_color", Color(.03, .03, .04, .92))
	prompt.modulate.a = 0; root.add_child(prompt)
	voice.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); voice.offset_left = -500; voice.offset_right = 500; voice.offset_top = -124; voice.offset_bottom = -88; voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _type(voice, body_font, 25, Color(1.0, 0.86, 0.62)); voice.modulate.a = 0; root.add_child(voice)
	dark.color = Color(0.02, 0.018, 0.025); dark.set_anchors_preset(Control.PRESET_FULL_RECT); dark.mouse_filter = Control.MOUSE_FILTER_IGNORE; dark.modulate.a = 0; root.add_child(dark)
	far.set_anchors_preset(Control.PRESET_HCENTER_WIDE); far.offset_left = 160; far.offset_right = -160; far.offset_top = -150; far.offset_bottom = 150; far.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; far.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; far.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _type(far, body_font, 30, BONE); far.modulate.a = 0; root.add_child(far)
	lids.set_anchors_preset(Control.PRESET_FULL_RECT); lids.mouse_filter = Control.MOUSE_FILTER_IGNORE; lids.visible = false; var lm := ShaderMaterial.new(); lm.shader = load("res://shaders/lids.gdshader"); lids.material = lm; root.add_child(lids)
	flame.size = Vector2(27, 30); flame.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(flame)

func _type(l: Control, f: Font, s: int, c: Color) -> void:
	l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", int(s * Settings.data.text)); l.add_theme_color_override("font_color", c); l.add_theme_color_override("font_outline_color", Color(INK, 0.85)); l.add_theme_constant_override("outline_size", 7)

func words(t: String, s := 23, c := DIM, f: Font = null) -> Label:
	var l := Label.new(); l.text = t; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _type(l, f if f else body_font, s, c); page.add_child(l); return l

func gap(h: int) -> void: var c := Control.new(); c.custom_minimum_size.y = h; page.add_child(c)

func choice(t: String, act: String, s := 30) -> Button:
	var b := Button.new(); b.text = t; b.flat = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.focus_mode = Control.FOCUS_ALL; b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for n: String in ["normal", "hover", "pressed", "focus", "disabled"]: var e := StyleBoxEmpty.new(); e.content_margin_left = 44; e.content_margin_top = 3; e.content_margin_bottom = 3; b.add_theme_stylebox_override(n, e)
	_type(b, title_font, s, BONE); for n: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(n, FLAME)
	b.pressed.connect(func() -> void: picked.emit(act)); b.mouse_entered.connect(func() -> void: b.grab_focus()); b.focus_entered.connect(func() -> void: if visible: picked.emit("_tick"))
	page.add_child(b); if not focus_to: focus_to = b
	return b

func clear(name_: String) -> void:
	here = name_; focus_to = null; hint.modulate.a = 0; hint_t = 0
	for c in page.get_children(): page.remove_child(c); c.queue_free()
	page.visible = name_ != ""; shade.visible = name_ != ""

func done(keep := "") -> void: ## give the lamp to the first choice, or keep it where it was
	for c in page.get_children():
		if c is Button and keep != "" and c.text.begins_with(keep): focus_to = c
	if focus_to: (func(f: Control) -> void: if is_instance_valid(f) and f.is_inside_tree(): f.grab_focus()).call_deferred(focus_to)

func hear(who: String, words_: String) -> void: voice.text = "%s:  %s" % [who, words_]; voice_t = 2.4 + words_.length() * 0.05

func gone(t: String) -> void: ## "" lets the words fade
	if t != "": far.text = t
	far.set_meta("on", t != "")

func eyes(shut: float) -> void: lids.visible = shut > 0.01; (lids.material as ShaderMaterial).set_shader_parameter("shut", shut)

func say(t: String, secs := 5.0) -> void: hint.text = t; hint_t = secs

func title_page(o: Dictionary, keep := "") -> void:
	clear("title")
	var l := words("LAST LAMP\nNORTH", 92, BONE, title_font); l.add_theme_constant_override("line_spacing", -18); l.add_theme_constant_override("outline_size", 12)
	words("North of the Wall, AD 180. Eight days.", 25, DIM); gap(18)
	words(o.place, 23, BONE); gap(12)
	choice("Eight days: hold it", "week_roman", 33); choice("Eight days: take it", "week_briton", 33)
	if o.get("open", 0) > 0: choice("Go on with your eight days" if o.open == 1 else "Go on with eight days you have begun", "week_on", 33)
	gap(8); choice("One night, one fight", "ways", 27); choice("What your hands can do", "moves", 27); choice("Settings", "settings", 27); choice("Another place", "site", 27); if o.get("closed", 0) > 0: choice("The Chronicle", "chronicle", 27)
	if not OS.has_feature("web"): choice("Leave", "quit", 27)
	done(keep)

const BEGIN := { ## what can be chosen before eight days begin (3.2, 3.3, 3.6, 13.7, 15, 16.1): setting -> [what it is called, [value, how it reads, what it means] ...]
	"survivor": ["You are", [[false, "a new arrival", "You came in with the last few before the road closed. Whole, well equipped, and nobody knows you yet. A friend will show you where to sleep."], [true, "a survivor", "You have been here through the worst of it. They know you and look to you. Your gear is worn out and your leg has not healed."]]],
	"rank": ["Your place", [[2, "leader of eight", "Eight people do what you say. The rest is somebody else's worry."], [1, "one of the fighters", "Your own post, your own hands, and a say if anyone listens."], [4, "in command", "All of it is yours: the walls, the food, the nights, and who dies. Most of it can be handed to others."]]],
	"trade": ["You know how to", [["", "fight", "Nothing but fighting, and enough of everything else to get by."], ["heal", "heal", "Your hands are steady over an open wound."], ["scout", "scout", "You see in the dark, and are not seen."], ["smith", "work iron", "Nails, blades, and mail that somebody else has cut through."], ["build", "build", "You know what holds, and what only looks as if it does."], ["craft", "carve and sew", "Shafts, straps, shields and masks."], ["hunt", "hunt", "You come home with meat."], ["shoot", "shoot", "One shot at a time."], ["cook", "cook", "Thirty people will love you."], ["speak", "talk", "To their people, and to yours."]]],
	"difficulty": ["How bad it is", [["soldier", "the way it is meant to feel", "Outnumbered, short of everything, and it can be won."], ["recruit", "gentler", "More of your own, more to eat, and an enemy who makes mistakes."], ["veteran", "worse", "Fewer people, worse walls, and somebody clever on the other side."], ["last_man", "almost hopeless", "Almost nobody, almost nothing, and they know it."]]],
	"size": ["How many", [["standard", "about thirty in the fort", "Few enough to know every name, and enough for a proper siege."], ["handful", "a handful", "Eight in the fort. Every death is a disaster."], ["full", "a full garrison", "Eighty and more in the fort, hundreds outside it."]]],
	"temper": ["Luck is", [["rising", "slow to build", "Trouble gathers, breaks, and gathers again."], ["wild", "wild", "Anything, at any time."], ["cruel", "cruel", "It comes when you are weakest."], ["gentle", "gentle", "More room to live."]]],
	"death": ["If you die", [["carry_on", "you go on as one of your own", "Somebody picks up what you put down."], ["protected", "you do not", "You are hurt, and taken, and left for dead, but you live."], ["one_life", "that is the end", "One life."]]],
	"season": ["The season", [["", "whatever it is", "The seed decides."], ["autumn", "autumn", "Fog, and full stores."], ["winter", "winter", "Frozen bogs, and long nights."], ["spring", "spring", "Mud, and high water."], ["summer", "summer", "Short nights, and fast fires."]]],
	"why": ["Why the fort is weak", [["", "whatever it is", "The seed decides."], ["attack", "the last attack", "It killed half of them."], ["fever", "fever", "It went through the barracks."], ["marched", "the men were marched south", "Their beds are still made."], ["fire", "fire", "It took the stores a week ago."]]]}
const KINDS := [["", "any kind"], ["stone", "a stone fort"], ["turf", "turf and timber"], ["ruin", "half a ruin"], ["wall", "on the great Wall"], ["river", "at a river crossing"]]
const AFTER := { ## what comes after the eighth day (3.5)
	"who": ["You", [["stay", "stay", "You are the veteran now. The new people have heard about you, and they do not know anything yet."], ["new", "come back as a new arrival", "The same place, among the people who lived through it. The one you were may be one of them."], ["other_new", "come to the other side, new", "You built what they have to break, or broke what they have to hold. You remember. Your new people have to find out."], ["other_one", "were on the other side all along", "One of those who stood across the wall from you that last night, and lived."]]],
	"wait": ["Until it is weak again", [["season", "a season goes by", "Time to bury the dead, mend the walls, and get used to the new faces."], ["weeks", "a few weeks go by", "The wounds are hardly closed, and half of what was broken is still broken."], ["years", "years go by", "People go home, people come. The ones who are left tell it differently every winter."]]],
	"care1": ["First of all they see to", [["walls", "the walls and the gates", "What came down goes up again, thicker."], ["roofs", "the roofs and the beds", "Dry people sleep, and people who sleep can fight."], ["drill", "drill", "Every morning in the yard, until nobody has to think."], ["stores", "the stores", "Every sack that comes up the road, and two for the bad days."]]],
	"care2": ["And after that", [["drill", "drill", "Every morning in the yard, until nobody has to think."], ["stores", "the stores", "Every sack that comes up the road, and two for the bad days."], ["walls", "the walls and the gates", "What came down goes up again, thicker."], ["roofs", "the roofs and the beds", "Dry people sleep, and people who sleep can fight."]]]}
static func choices(d: Dictionary, table := BEGIN) -> Dictionary: ## everything that was not chosen is the first of its kind
	var r := {}; for k: String in table: var l: Array = table[k][1]; r[k] = l[0][0]; for q: Array in l: if typeof(q[0]) == typeof(d.get(k)) and q[0] == d[k] or q[0] is int and d.get(k) is float and int(d[k]) == q[0]: r[k] = q[0]
	return r

func begin_page(briton: bool, o: Dictionary, d: Dictionary, keep := "") -> void: ## the way in to eight days
	clear("begin"); words("Eight days: " + ("take it" if briton else "hold it"), 54, BONE, title_font); words(o.place, 22, BONE); gap(4)
	choice("Begin", "week_go_in", 36); var c := choices(d); var note := Label.new()
	for k: String in BEGIN:
		var l: Array = BEGIN[k][1]; var q: Array = l[0]; for x: Array in l: if x[0] == c[k]: q = x
		var say_: String = q[1]; if k == "rank" and briton: say_ = {1: "one of the warriors", 2: "leader of a band", 4: "the war leader"}[q[0]]
		if k == "size" and briton: say_ = {"standard": "about a hundred of you", "handful": "a handful", "full": "several hundred"}[q[0]]
		var b := choice(BEGIN[k][0] + ":  " + say_, "w_" + k, 24); var t: String = q[2]; if k == "size" and briton: t = {"standard": "Against thirty or so behind a wall.", "handful": "Two dozen of you, and eight of them.", "full": "Seven clans, against eighty and more."}[q[0]]
		if k == "survivor" and briton: t = "You came with a clan that has just joined. Fresh, whole, and with everything still to prove." if not q[0] else "You have fought this fort for years. You know every stone of it, and its stones know you."
		b.focus_entered.connect(func() -> void: note.text = t)
	var line := HBoxContainer.new(); page.add_child(line); line.add_theme_constant_override("separation", 16); var kb := choice("The fort:  " + o.kind, "w_kind", 24); page.remove_child(kb); line.add_child(kb)
	var seed_ := LineEdit.new(); seed_.text = str(o.seed); seed_.max_length = 24; seed_.custom_minimum_size = Vector2(220, 40); _type(seed_, body_font, 22, BONE); var sb := StyleBoxFlat.new(); sb.bg_color = Color(INK, 0.7); sb.border_width_bottom = 2; sb.border_color = FLAME; sb.content_margin_left = 10; seed_.add_theme_stylebox_override("normal", sb); seed_.add_theme_stylebox_override("focus", sb); var sl := words("Seed, a word or a number", 21); sl.autowrap_mode = TextServer.AUTOWRAP_OFF; sl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; seed_.size_flags_vertical = Control.SIZE_SHRINK_CENTER; page.remove_child(sl); line.add_child(sl); line.add_child(seed_)
	seed_.text_submitted.connect(func(t: String) -> void: picked.emit("w_seed:" + t))
	note.custom_minimum_size.y = 62; note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _type(note, body_font, 21, DIM); page.add_child(note); choice("Back", "back", 27); done(keep)

func after_page(o: Dictionary, d: Dictionary, keep := "") -> void: ## eight days are over. What does your person do now? (3.5)
	clear("after"); words("After the eighth day", 54, BONE, title_font); words(o.place, 22, BONE); gap(4); var c := choices(d, AFTER); var note := Label.new()
	if o.left: words("%s went home when the road opened, and is remembered here." % o.you, 21, DIM)
	choice("Eight more days", "after_go", 36)
	for k: String in ["who", "rank", "trade", "wait", "care1", "care2"]:
		var mine: Dictionary = AFTER if AFTER.has(k) else BEGIN; if not AFTER.has(k): c.merge(choices(d, BEGIN)); if not str(c.who).ends_with("new") and (k == "trade" or str(c.who) == "stay"): continue
		var l: Array = mine[k][1].filter(func(q: Array) -> bool: return not (k == "who" and q[0] == "stay" and o.left) and not (k == "care2" and q[0] == c.care1)); var q: Array = l[0]; for x: Array in l: if x[0] == c[k]: q = x
		var briton: bool = o.briton != str(c.who).begins_with("other"); var say_: String = q[1]; if k == "rank" and briton: say_ = {1: "one of the warriors", 2: "leader of a band", 4: "the war leader"}[q[0]]
		if k == "who" and q[0] == "stay" and o.heir != "": say_ = "go on as %s" % o.heir
		var b := choice(mine[k][0] + ":  " + say_, "a_" + k, 25); var t: String = q[2]; b.focus_entered.connect(func() -> void: note.text = t)
	note.custom_minimum_size.y = 62; note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _type(note, body_font, 21, DIM); page.add_child(note); gap(4)
	if not o.left: choice("Leave. %s has done enough" % o.you, "after_leave", 27)
	choice("Back", "back", 27); done(keep)

func chronicle_page(l: Array) -> void: ## every eight days ever lived (14.6)
	clear("chronicle"); words("The Chronicle", 58, BONE, title_font); gap(4); if l.is_empty(): words("Nothing yet. The first eight days are still to come.", 23, DIM)
	for q: Dictionary in l.slice(0, 9): choice(q.head, "book:" + q.path, 27); var s := words(q.line, 20, DIM); var e := StyleBoxEmpty.new(); e.content_margin_left = 44; s.add_theme_stylebox_override("normal", e); gap(2)
	gap(8); choice("Back", "back", 27); done()

func ways_page(o: Dictionary, keep := "") -> void: ## shorter ways in, on the same ground
	clear("ways"); words("One night, one fight", 58, BONE, title_font); words(o.place, 21, DIM); gap(10)
	choice("The night: hold the fort", "night_roman", 29); choice("The night: take the fort", "night_briton", 29); gap(6)
	choice("One fight at the gate, as a Roman", "roman", 29); choice("One fight at the gate, as a Briton", "briton", 29); gap(12)
	choice("One fight, against:  " + o.foes, "foes", 25); choice("They are:  " + o.skill, "skill", 25); choice("Sky:  " + o.mood, "mood", 25); choice("Controls:  " + o.scheme, "scheme", 25)
	words(o.how, 20, DIM); gap(10); choice("Back", "back", 27); done(keep)

func end_night(won: bool, head: String, why: String, tally: String, in_week := false) -> void:
	clear("end"); words(head, 74, BONE if won else Color(0.93, 0.62, 0.50), title_font); words(why, 27, BONE); gap(4); words(tally, 21, DIM); gap(20)
	if in_week: choice("Morning", "week_go", 33)
	else: choice("Another night", "again", 33); choice("Back to the gate", "title", 27)
	done()

func pause_page() -> void:
	clear("pause"); words("Held breath", 58, BONE, title_font); gap(12); choice("Go on", "resume"); choice("Start again", "again"); choice("What your hands can do", "moves"); choice("Settings", "settings"); choice("Back to the gate", "title"); done()

func moves_page(l: Lessons) -> void: ## everything your hands can do, on one page
	clear("settings"); words("What your hands can do", 50, BONE, title_font); gap(4)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 34); g.add_theme_constant_override("v_separation", 3); page.add_child(g)
	for part: Array in l.conf.page:
		var h := Label.new(); h.text = part[0]; _type(h, title_font, 27, FLAME); g.add_child(h); g.add_child(Control.new())
		for r: Array in part[1]:
			for i in 2: var t := Label.new(); t.text = l.words(r[i]); _type(t, body_font, 21, BONE if i == 0 else DIM); g.add_child(t)
	gap(10); choice("Done", "back", 28); done()

func settings_page(keep := "") -> void:
	clear("settings"); var d := Settings.data
	words("Settings", 58, BONE, title_font); gap(8)
	var rows := [["Picture:  " + (d.quality if not OS.has_feature("web") else "browser"), "s_quality"], ["Motion blur:  " + ("off" if d.motion_blur < 0.1 else "light" if d.motion_blur < 0.9 else "full"), "s_blur"], ["Film grain and corners:  " + ("on" if d.film > 0.5 else "off"), "s_film"], ["On their feet at once in a siege:  " + ("%d" % d.field if d.field else "as many as this computer can carry (%d)" % WeekRun.room()), "s_field"], ["Blood:  " + ["none", "little", "full"][d.gore], "s_gore"], ["Ink lines:  " + ("full" if d.ink > 0.7 else "light" if d.ink > 0.1 else "off"), "s_ink"], ["Camera:  " + ("through their eyes" if d.first_person else "over the shoulder"), "s_view"], ["Field of view:  %d" % int(d.fov), "s_fov"], ["Camera shake:  " + ("on" if d.shake > 0.5 else "off"), "s_shake"], ["Mouse speed:  %d%%" % int(d.sensitivity * 100), "s_sens"], ["Allow for the fall of an arrow:  " + ("for me" if d.aim_help else "I will do it"), "s_aim"], ["Mark where I aim:  " + ("on" if d.aim_mark else "off"), "s_mark"], ["Look up and down:  " + ("inverted" if d.invert else "normal"), "s_invert"], ["Sound:  %d%%" % int(d.volume * 100), "s_vol"], ["Text size:  %d%%" % int(d.text * 100), "s_text"], ["Hints:  " + ("on" if d.hints else "off"), "s_hints"]]
	for r: Array in rows: choice(r[0], r[1], 25)
	gap(12); choice("Done", "back", 28); done(keep)

func end_page(won: bool, head: String, why: String, tally: String) -> void:
	clear("end"); words(head, 74, BONE if won else Color(0.93, 0.62, 0.50), title_font); words(why, 27, BONE); gap(4); words(tally, 21, DIM); gap(20); choice("Again", "again", 33); choice("Back to the gate", "title", 27); done()

func note_page(send: Callable) -> void:
	clear("note"); words("What just happened?", 50, BONE, title_font); words("Your note is kept with a picture and the last ten seconds of the fight.", 22, DIM); gap(10)
	var t := LineEdit.new(); t.placeholder_text = "Type here, then Enter"; t.custom_minimum_size = Vector2(700, 54); _type(t, body_font, 26, BONE); var sb := StyleBoxFlat.new(); sb.bg_color = Color(INK, 0.75); sb.border_width_bottom = 3; sb.border_color = FLAME; sb.content_margin_left = 14; t.add_theme_stylebox_override("normal", sb); t.add_theme_stylebox_override("focus", sb); page.add_child(t)
	t.text_submitted.connect(func(s: String) -> void: send.call(s)); t.grab_focus.call_deferred(); gap(8); choice("Never mind", "resume", 25)

func tick(delta: float, who: Dictionary) -> void:
	var f := get_viewport().gui_get_focus_owner(); flame.visible = page.visible and f is Button
	if flame.visible: flame.position = flame.position.lerp(f.global_position + Vector2(6, f.size.y * 0.5 - 20), 1.0 - pow(0.00001, delta))
	voice_t -= delta; voice.modulate.a = move_toward(voice.modulate.a, 1.0 if voice_t > 0 and not page.visible else 0.0, delta * 5.0); prompt.modulate.a = move_toward(prompt.modulate.a, 1.0 if prompt.text != "" and not page.visible and Settings.data.hints else 0.0, delta * 6.0)
	far.modulate.a = move_toward(far.modulate.a, 1.0 if far.get_meta("on", false) and not page.visible else 0.0, delta * 1.6)
	hint_t -= delta; hint.modulate.a = move_toward(hint.modulate.a, 1.0 if hint_t > 0 and Settings.data.hints else 0.0, delta * 2.5)
	var h := 0.0; var g := 0.0
	if not who.is_empty(): h = clampf((1.0 - who.blood) * 1.5, 0, 1); g = clampf(1.0 - who.breath * 1.8, 0, 1)
	hurt_mat.set_shader_parameter("hurt", lerpf(hurt_mat.get_shader_parameter("hurt") if hurt_mat.get_shader_parameter("hurt") != null else 0.0, h, 0.1)); hurt_mat.set_shader_parameter("winded", g)
