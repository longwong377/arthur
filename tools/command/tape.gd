extends RefCounted
## Five recorded hours of one real week, played back through the same methods as LampWeek (7.2). Only for looking at the command view where the native class is not built.
## It is a recording: orders are refused, because nobody is there to hear them.
var tape := {}
var at := 0

func open(path: String) -> bool:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)); tape = v if v is Dictionary else {}
	return not tape.is_empty()
func begin(_setup_json: String) -> String: at = 0; return ""
func step() -> void: at = mini(at + 1, tape.hours.size() - 1)
func over() -> bool: return false
func waiting() -> bool: return false
func read(what: String, _side: int, n: int = 0) -> Variant:
	if what == "chronicle": return tape.chronicle
	if what == "explain": return tape.explain.get(str(n), "Nobody knows.")
	if what == "person": return tape.person.get(str(n), {})
	return tape.hours[at].log.filter(func(e: Dictionary) -> bool: return int(e.n) >= n) if what == "log" else tape.hours[at].get(what)
func order(_what: String, _args: Array) -> String: return "This is only a recording. Nobody hears the order."
func info() -> Dictionary: return {"recording": true, "hour": at}
