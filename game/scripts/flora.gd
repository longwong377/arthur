class_name Flora
## The small plants of the country, each a handful of stepped blades and leaves. Which of them grow where is in the seed's own country (site.cpp, "flora");
## this is only how each one looks. Heights are in metres. See shaders/grass.gdshader for what the colours and the UV mean.

const KINDS := ["sward", "bent", "heather", "bracken", "rush", "daisy", "harebell", "dock", "gorse", "dead"]
var st: SurfaceTool
var rng := RandomNumberGenerator.new()

var few := 1.0 ## 1: every blade. Less: fewer and broader ones, for further off
func _n(n: int) -> int: return maxi(2, roundi(n * few))
func make(kind: String, k: int, few_ := 1.0) -> ArrayMesh:
	few = few_
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); rng.seed = 100 + KINDS.find(kind) * 17 + k * 7
	match kind:
		"sward": _blades(26, 0.17, 0.05, 0.16, 0.0050, 0.55, Color(0.40, 0.40, 0.36), Color(0.62, 0.62, 0.52), 1.0)
		"bent":
			_blades(12, 0.12, 0.14, 0.30, 0.0050, 0.5, Color(0.40, 0.40, 0.34), Color(0.64, 0.62, 0.48), 1.0)
			for i in _n(5): _stalk(_spot(0.10), rng.randf_range(0.34, 0.56), 0.0028, Color(0.62, 0.56, 0.34), func(p: Vector3, d: Vector3) -> void:
				for j in _n(7): _leaf(p - d * 0.018 / few * j + _flat(0.007), 0.012 / few, 0.0045 / sqrt(few), Color(0.60, 0.48, 0.32) * rng.randf_range(0.8, 1.25)))
		"heather":
			for i in _n(26):
				var o := _spot(0.17); var tip := o * 0.75 + Vector3(0, rng.randf_range(0.13, 0.30), 0) * (1.0 - o.length() * 1.6); var c := Color(0.17, 0.15, 0.09) * rng.randf_range(0.8, 1.3); _strip([o, o.lerp(o + tip, 0.6), o + tip], 0.006, c, c * 1.5)
				var pink: Color = [Color(0.50, 0.26, 0.42), Color(0.60, 0.35, 0.50), Color(0.42, 0.23, 0.40), Color(0.30, 0.32, 0.15), Color(0.40, 0.28, 0.24), Color(0.36, 0.34, 0.17)][rng.randi() % 6]
				for j in _n(5): _leaf(o + tip - Vector3(0, 0.017 / few * j, 0) + _flat(0.008), 0.017 / few, 0.0085 / sqrt(few), pink * rng.randf_range(0.72, 1.25) * (1.0 if few > 0.9 else 0.74))
		"bracken":
			for i in 6:
				var a := i * 1.05 + rng.randf() * 0.5; var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-out.z, 0, out.x); var tall := rng.randf_range(0.42, 0.75); var c: Color = [Color(0.27, 0.36, 0.11), Color(0.34, 0.42, 0.13), Color(0.42, 0.42, 0.14), Color(0.50, 0.34, 0.14)][rng.randi() % (4 if k == 1 else 3)]
				var pts := []; for j in 9: var f := j / 8.0; pts.append(out * (0.05 + 0.62 * f * f) + Vector3(0, tall * sin(f * 2.1) * 1.0, 0))
				_strip(pts, 0.006, Color(0.30, 0.24, 0.12), c)
				for j in range(2, 9):
					var f := j / 8.0; var l := 0.20 * (1.0 - f * 0.78) * (0.55 + minf(1.0, (f - 0.15) * 3.0) * 0.45)
					for s: float in [-1.0, 1.0]: _pinna(pts[j], (side * s + out * 0.35 - Vector3(0, 0.22, 0)).normalized(), out, l, 0.045 * (1.1 - f * 0.6), c * rng.randf_range(0.82, 1.18))
		"rush":
			for i in _n(22): var o := _spot(0.09); var l := o * rng.randf_range(0.6, 2.4); var h := rng.randf_range(0.35, 0.80); var c := Color(0.21, 0.29, 0.12) * rng.randf_range(0.8, 1.35); _strip([o, o + l * 0.35 + Vector3(0, h * 0.55, 0), o + l + Vector3(0, h, 0)], 0.0042, c, Color(0.48, 0.44, 0.20) if i % 3 == 0 else c * 1.4); if i % 4 == 0: _leaf(o + l * 0.7 + Vector3(0, h * 0.8, 0), 0.026, 0.010, Color(0.30, 0.18, 0.09))
		"daisy", "harebell":
			var day := kind == "daisy"; _blades(9, 0.10, 0.04, 0.12, 0.005, 0.5, Color(0.42, 0.42, 0.36), Color(0.62, 0.62, 0.50), 1.0)
			for i in _n(7 if day else 5): _stalk(_spot(0.13), rng.randf_range(0.10, 0.24 if day else 0.34), 0.0022, Color(0.30, 0.36, 0.14), func(p: Vector3, _d: Vector3) -> void: _flower(p, 0.013 if day else 0.011, ([Color(0.92, 0.90, 0.82), Color(0.93, 0.76, 0.22)][k % 2] if day else [Color(0.42, 0.44, 0.78), Color(0.66, 0.34, 0.56)][k % 2]) * rng.randf_range(0.88, 1.06), Color(0.86, 0.62, 0.14)))
		"dock":
			for i in 9: var a := i * 0.74 + rng.randf() * 0.4; var out := Vector3(cos(a), 0, sin(a)); var l := rng.randf_range(0.10, 0.20); var c := Color(0.25, 0.36, 0.12).lerp(Color(0.46, 0.30, 0.13), rng.randf() * 0.5); _pinna(Vector3(0, 0.01, 0), (out + Vector3(0, 0.55, 0)).normalized(), Vector3(-out.z, 0, out.x), l, 0.055, c)
		"gorse":
			for i in 90:
				var a := rng.randf() * TAU; var u := rng.randf(); var r := 0.42 * sqrt(rng.randf()); var top := 0.75 * sqrt(maxf(0.05, 1.0 - r * r * 4.2)); var p := Vector3(cos(a) * r, top * (0.25 + 0.75 * u), sin(a) * r); var up := (Vector3(p.x, 0.35, p.z) + _flat(0.3)).normalized(); var c := Color(0.19, 0.27, 0.10) * rng.randf_range(0.7, 1.4) * (0.6 + 0.6 * u); _strip([p - up * 0.12, p + up * 0.07], 0.014, c * 0.7, c * 1.25)
				if u > 0.45 and k == 0 or u > 0.8: for j in 3: _leaf(p + up * (0.02 + 0.022 * j) + _flat(0.02), 0.018, 0.012, Color(0.90, 0.68, 0.10) * rng.randf_range(0.8, 1.1))
		"dead": _blades(14, 0.16, 0.05, 0.20, 0.005, 1.3, Color(0.30, 0.23, 0.12), Color(0.62, 0.50, 0.28), 0.0)
	return st.commit()

func _spot(r: float) -> Vector3: var a := rng.randf() * TAU; var q := sqrt(rng.randf()) * r; return Vector3(cos(a) * q, 0, sin(a) * q)
func _flat(r: float) -> Vector3: return Vector3(rng.randf_range(-r, r), rng.randf_range(-r, r) * 0.4, rng.randf_range(-r, r))
func _quad(a: Vector3, b: Vector3, ax: Vector3, bx: Vector3, c: Color, d: Color) -> void: ## a to b, so wide at each end. The whole step is one shade: stepped, not blended
	var n := (b - a).cross(ax if ax.length() > bx.length() else bx).normalized(); if n.y < 0: n = -n
	for q: Array in [[a - ax, -ax, c], [a + ax, ax, c], [b + bx, bx, d], [a - ax, -ax, c], [b + bx, bx, d], [b - bx, -bx, d]]: st.set_color(q[2]); st.set_normal(n); st.set_uv(Vector2(q[1].x, q[1].z)); st.add_vertex(q[0])
func _strip(p: Array, wide: float, c0: Color, c1: Color) -> void:
	var t := rng.randf() * PI; var ax := Vector3(cos(t), 0, sin(t)) * wide; var n := p.size() - 1; c0.a = c1.a if c1.a == 0.0 else c0.a; for i in n: var c := c0.lerp(c1, float(i + 0.5) / n); c.a = 0.0; _quad(p[i], p[i + 1], ax * (1.0 - 0.55 * i / n), ax * (1.0 - 0.55 * i / n), c, c)
func _blades(n: int, r: float, h0: float, h1: float, wide: float, lean: float, c0: Color, c1: Color, tint: float) -> void:
	for i in _n(n):
		var o := _spot(r); var h := rng.randf_range(h0, h1); var a := rng.randf() * TAU; var l := (Vector3(cos(a), 0, sin(a)) + o / r) * h * lean * rng.randf_range(0.3, 1.0); var t := rng.randf() * PI; var ax := Vector3(cos(t), 0, sin(t)) * wide / sqrt(few) * rng.randf_range(0.8, 1.4); var m := rng.randf_range(0.80, 1.22); var s := (4 if h > 0.14 else 3) if few > 0.9 else 2
		for j in s:
			var f := float(j) / s; var g := float(j + 1) / s; var c := c0.lerp(c1, f * f + 0.15) * m; c.a = tint; var w := 1.0 - 0.72 * f * f; _quad(o + l * f * f + Vector3(0, h * (f - 0.16 * f * f * lean), 0), o + l * g * g + Vector3(0, h * (g - 0.16 * g * g * lean), 0), ax * w, ax * w * 0.86, c, c)
func _stalk(o: Vector3, h: float, wide: float, c: Color, head: Callable) -> void: var l := _flat(0.10) * Vector3(1, 0, 1) + o * 0.5; _strip([o, o + l * 0.4 + Vector3(0, h * 0.6, 0), o + l + Vector3(0, h, 0)], wide, c * 0.8, c); head.call(o + l + Vector3(0, h, 0), Vector3(l.x, h, l.z).normalized())
func _leaf(p: Vector3, long: float, wide: float, c: Color) -> void: ## a scrap of something small, seen from anywhere
	c.a = 0.0; var t := rng.randf() * PI; for i in (2 if few > 0.9 else 1): var ax := Vector3(cos(t + i * 1.57), 0, sin(t + i * 1.57)) * wide; _quad(p - Vector3(0, long * 0.5, 0), p + Vector3(0, long * 0.5, 0), ax, ax * 0.7, c * (1.0 - 0.12 * i), c * (1.0 - 0.12 * i))
func _pinna(p: Vector3, d: Vector3, across: Vector3, long: float, wide: float, c: Color) -> void: ## one leaf of three steps, broad and then a point
	c.a = 0.0; var q := p; for j in 3: var w: float = wide * [0.8, 1.0, 0.45][j] * 0.5; var e := q + (d - Vector3(0, 0.16 * j, 0)) * long / 3.0; _quad(q, e, across * w, across * w, c * (0.85 + 0.12 * j), c * (0.85 + 0.12 * j)); q = e
func _flower(p: Vector3, r: float, c: Color, mid: Color) -> void:
	c.a = 0.0; mid.a = 0.0; for i in 3: var a := i * PI / 3.0; var ax := Vector3(cos(a), 0, sin(a)); _quad(p - ax * r, p + ax * r, Vector3(-ax.z, 0.1, ax.x) * r * 0.42, Vector3(-ax.z, 0.1, ax.x) * r * 0.42, c, c * 0.92)
	_leaf(p + Vector3(0, 0.003, 0), 0.007, r * 0.4, mid)
