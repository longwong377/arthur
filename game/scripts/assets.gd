class_name Assets
## Reads the game's data files and voxel models.

static func json(path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://" + path))
	assert(d is Dictionary, "bad data file " + path)
	return d

static func text(path: String) -> String:
	return FileAccess.get_file_as_string("res://" + path)

static func model(w: LampWorld, cache: Dictionary, n: String) -> int:
	if n == "": return -1
	if cache.has(n): return cache[n]
	for dir: String in ["people", "things"]:
		var p := "res://assets/%s/%s.lvx" % [dir, n]
		if FileAccess.file_exists(p):
			cache[n] = w.add_model(n, FileAccess.get_file_as_bytes(p))
			return cache[n]
	if n.ends_with("_taken"): cache[n] = model(w, cache, n.trim_suffix("_taken")); return cache[n] # nothing on them worth taking
	push_error("no model called " + n)
	return -1
