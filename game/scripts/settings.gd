class_name Settings
## The player's choices, kept between visits.

const PATH := "user://settings.cfg"
static var data := {"field": 0, "scheme": "steered", "gore": 2, "ink": 1.0, "shake": 1.0, "volume": 0.8, "sensitivity": 1.0, "invert": false, "aim_help": true, "aim_mark": false, "skill": 1, "first_person": false, "text": 1.0, "hints": true, "quality": "auto", "motion_blur": 1.0, "film": 1.0, "bands": 0.35, "fov": 62.0, "learned": {}, "week": {}, "after": {}} ## week: how you last chose to begin your eight days

static func load_all() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in data:
			var v: Variant = c.get_value("s", k, data[k]); if typeof(v) == typeof(data[k]): data[k] = v

static func save_all() -> void:
	var c := ConfigFile.new()
	for k: String in data: c.set_value("s", k, data[k])
	c.save(PATH)
