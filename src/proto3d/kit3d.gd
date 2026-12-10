extends RefCounted
## Shared look for the 3D prototype: shaders, materials and tiny procedural mesh builders.
## Everything is generated in code — no external art.

const WALL_SHADER := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 wpos;
varying vec3 wnrm;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 c = COLOR.rgb;
	bool xface = abs(wnrm.x) > abs(wnrm.z);
	float u = xface ? wpos.z : wpos.x;
	float side = floor(xface ? wpos.x : wpos.z);
	float v = wpos.y;
	vec2 cell = vec2(floor(u / 2.6), floor(v / 3.1));
	vec2 f = vec2(fract(u / 2.6), fract(v / 3.1));
	float wall = 1.0 - step(0.6, abs(wnrm.y));
	float win = step(0.28, f.x) * step(f.x, 0.72) * step(0.3, f.y) * step(f.y, 0.78) * wall * step(2.5, v) * COLOR.a;
	float lit = step(0.58, h21(cell + vec2(side * 0.37, side * 1.7)));
	float stone = 0.88 + 0.12 * h21(floor(vec2(u * 2.0, v * 4.0)));
	c *= stone * (0.55 + 0.45 * smoothstep(0.0, 7.0, v));
	vec3 glass = vec3(0.06, 0.07, 0.14);
	ALBEDO = mix(c, glass, win);
	EMISSION = win * lit * vec3(1.0, 0.72, 0.38) * 1.6;
	ROUGHNESS = mix(0.9, 0.2, win);
}
"""

const GROUND_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform float island_r = 200.0;
varying vec3 wpos;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float r = length(p);
	vec2 cb = p * 1.1;
	vec2 ci = floor(vec2(cb.x, cb.y + mod(floor(cb.x), 2.0) * 0.5));
	float n = h21(ci);
	vec2 cf = fract(vec2(cb.x, cb.y + mod(floor(cb.x), 2.0) * 0.5));
	float grout = smoothstep(0.0, 0.08, min(min(cf.x, 1.0 - cf.x), min(cf.y, 1.0 - cf.y)));
	vec3 street = vec3(0.21, 0.20, 0.29) * (0.75 + 0.35 * n) * (0.7 + 0.3 * grout);
	vec3 lot = vec3(0.27, 0.24, 0.27) * (0.85 + 0.15 * h21(floor(p * 0.5)));
	vec2 g = mod(p + 4.0, 30.0);
	float is_street = max(step(g.x, 8.0), step(g.y, 8.0));
	vec3 col = mix(lot, street, is_street);
	// plaza mosaic
	float plaza = 1.0 - smoothstep(38.0, 39.0, r);
	float ring = step(0.5, fract(r / 4.0));
	float ang = atan(p.y, p.x);
	float star = step(0.5, fract(ang * 8.0 / 6.2831 + r * 0.02));
	vec3 mosaic = mix(vec3(0.30, 0.26, 0.40), vec3(0.42, 0.36, 0.30), ring * 0.6 + star * 0.4) * (0.8 + 0.2 * grout);
	col = mix(col, mosaic, plaza);
	// lamp pools at intersections
	vec2 loc = mod(p + 15.0, 30.0) - 15.0;
	float pool = exp(-dot(loc, loc) / 40.0) * (1.0 - plaza);
	// ward circle
	float ward = exp(-pow(r - 40.0, 2.0) * 2.0);
	// rim darkening
	col *= 0.6 + 0.4 * (1.0 - smoothstep(island_r - 30.0, island_r, r));
	ALBEDO = col;
	EMISSION = vec3(1.0, 0.7, 0.35) * pool * 0.55 + vec3(0.35, 0.85, 1.0) * ward * 1.2;
	ROUGHNESS = 0.6 + 0.3 * n;
	SPECULAR = 0.6;
}
"""

const SKY_SHADER := """
shader_type sky;
uniform vec3 moon_dir = vec3(-0.45, 0.42, -0.78);
void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 top = vec3(0.015, 0.015, 0.06);
	vec3 hor = vec3(0.20, 0.13, 0.33);
	vec3 col = mix(hor, top, smoothstep(-0.02, 0.55, h));
	vec3 p = floor(d * 220.0);
	float s = fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	col += step(0.9965, s) * smoothstep(0.02, 0.25, h) * vec3(0.9, 0.9, 1.0) * (0.6 + 0.4 * fract(s * 91.0));
	vec3 md = normalize(moon_dir);
	float m = dot(d, md);
	col += smoothstep(0.9990, 0.9994, m) * vec3(1.0, 0.95, 0.82) * 2.0;
	col += pow(max(m, 0.0), 60.0) * vec3(0.35, 0.30, 0.50) * 0.8;
	if (h < 0.0) { col = mix(hor, vec3(0.10, 0.07, 0.18), smoothstep(0.0, -0.25, h)); }
	COLOR = col;
}
"""

const CLOUD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 wpos;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz * 0.006 + vec2(TIME * 0.004, TIME * 0.002);
	float n = vnoise(p) * 0.55 + vnoise(p * 2.3 + 7.0) * 0.3 + vnoise(p * 5.1 + 3.0) * 0.15;
	vec3 deep = vec3(0.10, 0.07, 0.20);
	vec3 lite = vec3(0.55, 0.45, 0.72);
	ALBEDO = mix(deep, lite, smoothstep(0.35, 0.85, n));
}
"""

const GIANT_SHADER := """
shader_type spatial;
uniform vec3 body : source_color = vec3(0.6, 0.48, 0.52);
uniform vec3 rim : source_color = vec3(0.7, 0.35, 1.0);
uniform float flash = 0.0;
uniform float dissolve = 0.0;
varying vec3 wpos;
varying vec3 lpos;
float h31(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(h31(i), h31(i + vec3(1,0,0)), f.x), mix(h31(i + vec3(0,1,0)), h31(i + vec3(1,1,0)), f.x), f.y);
	float b = mix(mix(h31(i + vec3(0,0,1)), h31(i + vec3(1,0,1)), f.x), mix(h31(i + vec3(0,1,1)), h31(i + vec3(1,1,1)), f.x), f.y);
	return mix(a, b, f.z);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lpos = VERTEX; }
void fragment() {
	if (h31(floor(wpos * 1.5)) < dissolve) { discard; }
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float f = pow(1.0 - ndv, 3.0);
	// mottled skin with veins and darker, dirtier lower body
	float mott = vnoise(wpos * 0.6) * 0.7 + vnoise(wpos * 2.3) * 0.3;
	float vein = smoothstep(0.47, 0.5, vnoise(wpos * 1.7 + vec3(0.0, wpos.y * 0.3, 0.0))) * (1.0 - smoothstep(0.5, 0.53, vnoise(wpos * 1.7 + vec3(0.0, wpos.y * 0.3, 0.0))));
	float low = smoothstep(0.0, 8.0, wpos.y);
	vec3 skin = body * (0.78 + 0.32 * mott);
	skin = mix(skin * vec3(0.55, 0.5, 0.55), skin, low);
	skin = mix(skin, skin * vec3(0.75, 0.55, 0.6), vein * 0.12);
	ALBEDO = skin;
	// fake subsurface: warm light bleeding through thin edges
	EMISSION = vec3(0.55, 0.12, 0.1) * pow(1.0 - ndv, 1.6) * 0.18 + rim * f * (0.7 + flash * 3.0) + vec3(1.0, 0.9, 0.85) * flash * 0.5;
	ROUGHNESS = 0.55 + 0.25 * mott;
	SPECULAR = 0.35;
}
"""

## Faint outline drawn through buildings so giants are never lost behind the city.
const XRAY_SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, blend_add, cull_back, shadows_disabled;
uniform vec4 col : source_color = vec4(0.6, 0.5, 1.0, 1.0);
void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float far_k = smoothstep(28.0, 70.0, length(VERTEX));
	ALBEDO = col.rgb * (0.06 + rim * rim * 0.5) * far_k;
}
"""

const DANGER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float fill = 0.0;
uniform vec3 col : source_color = vec3(1.0, 0.15, 0.2);
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float pulse = 0.5 + 0.5 * sin(TIME * (8.0 + fill * 18.0));
	ALBEDO = col;
	ALPHA = clamp(0.06 + f * (0.35 + fill * 0.5) + pulse * 0.08 * fill, 0.0, 0.9);
}
"""

const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec3 col : source_color = vec3(1.0, 0.85, 0.5);
uniform float strength = 0.22;
void fragment() {
	float f = abs(dot(NORMAL, VIEW));
	ALBEDO = col;
	ALPHA = strength * pow(1.0 - UV.y, 1.5) * (0.3 + 0.7 * f);
}
"""

static var _cache := {}

static func shader_mat(code: String, key: String) -> ShaderMaterial:
	if not _cache.has(key):
		var sh := Shader.new()
		sh.code = code
		_cache[key] = sh
	var m := ShaderMaterial.new()
	m.shader = _cache[key]
	return m

static func flat(col: Color, emit: float = 0.0, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	return m

static func vcol_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static var _glow_cache := {}

static func flat_shared(col: Color, emit: float = 0.0, rough: float = 0.8) -> StandardMaterial3D:
	var key := "f%s|%s|%s" % [col.to_html(), emit, rough]
	if not _glow_cache.has(key):
		_glow_cache[key] = flat(col, emit, rough)
	return _glow_cache[key]

## Shared unshaded glow material (never modify the result: it is reused).
static func glow_shared(col: Color, energy: float = 3.0) -> StandardMaterial3D:
	var key := "%s|%s" % [col.to_html(), energy]
	if not _glow_cache.has(key):
		_glow_cache[key] = glow(col, energy)
	return _glow_cache[key]

static func glow(col: Color, energy: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col * energy
	return m

# --- SurfaceTool builders (vertex colours; alpha = "has windows" for the wall shader) ---

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

static func box(st: SurfaceTool, mn: Vector3, mx: Vector3, col: Color, top: bool = true) -> void:
	var x0 := mn.x; var y0 := mn.y; var z0 := mn.z
	var x1 := mx.x; var y1 := mx.y; var z1 := mx.z
	quad(st, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(0, 0, 1), col)
	quad(st, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(0, 0, -1), col)
	quad(st, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(1, 0, 0), col)
	quad(st, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(-1, 0, 0), col)
	if top:
		quad(st, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 1, 0), col)

## Gable roof over the box top (y = mn.y), ridge along the longer side.
static func gable(st: SurfaceTool, mn: Vector3, mx: Vector3, rise: float, col: Color, gable_col: Color) -> void:
	var y0 := mn.y
	var y1 := y0 + rise
	var o := 0.6
	var x0 := mn.x - o; var x1 := mx.x + o; var z0 := mn.z - o; var z1 := mx.z + o
	if (mx.x - mn.x) >= (mx.z - mn.z):
		var zm := (mn.z + mx.z) * 0.5
		var nz := Vector3(0, (z1 - z0) * 0.5, rise).normalized()
		quad(st, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, zm), Vector3(x0, y1, zm), nz, col)
		quad(st, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, zm), Vector3(x1, y1, zm), Vector3(0, nz.y, -nz.z), col)
		tri(st, Vector3(mn.x, y0, mn.z), Vector3(mn.x, y0, mx.z), Vector3(mn.x, y1, zm), Vector3(-1, 0, 0), gable_col)
		tri(st, Vector3(mx.x, y0, mx.z), Vector3(mx.x, y0, mn.z), Vector3(mx.x, y1, zm), Vector3(1, 0, 0), gable_col)
	else:
		var xm := (mn.x + mx.x) * 0.5
		var nx := Vector3(rise, (x1 - x0) * 0.5, 0).normalized()
		quad(st, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(xm, y1, z0), Vector3(xm, y1, z1), nx, col)
		quad(st, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(xm, y1, z1), Vector3(xm, y1, z0), Vector3(-nx.x, nx.y, 0), col)
		tri(st, Vector3(mn.x, y0, mx.z), Vector3(mx.x, y0, mx.z), Vector3(xm, y1, mx.z), Vector3(0, 0, 1), gable_col)
		tri(st, Vector3(mx.x, y0, mn.z), Vector3(mn.x, y0, mn.z), Vector3(xm, y1, mn.z), Vector3(0, 0, -1), gable_col)

static func cone(st: SurfaceTool, base: Vector3, r: float, h: float, segs: int, col: Color) -> void:
	var tip := base + Vector3(0, h, 0)
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var p0 := base + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := base + Vector3(cos(a1) * r, 0, sin(a1) * r)
		var am := (a0 + a1) * 0.5
		var n := Vector3(cos(am) * h, r, sin(am) * h).normalized()
		tri(st, p0, p1, tip, n, col)

static func prism(st: SurfaceTool, c: Vector3, r: float, y0: float, y1: float, segs: int, col: Color, top: bool = false) -> void:
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var p0 := Vector3(c.x + cos(a0) * r, y0, c.z + sin(a0) * r)
		var p1 := Vector3(c.x + cos(a1) * r, y0, c.z + sin(a1) * r)
		var am := (a0 + a1) * 0.5
		quad(st, p0, p1, Vector3(p1.x, y1, p1.z), Vector3(p0.x, y1, p0.z), Vector3(cos(am), 0, sin(am)), col)
		if top:
			tri(st, Vector3(p0.x, y1, p0.z), Vector3(p1.x, y1, p1.z), Vector3(c.x, y1, c.z), Vector3.UP, col)

## Lumpy low-poly blob (tree crowns, clouds).
static func blob(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.7
	sm.radial_segments = 7
	sm.rings = 4
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx.size():
		st.set_normal(nn[idx[i]])
		st.set_color(col)
		st.add_vertex(c + v[idx[i]])

## Flat 5-point star (weak points), double sided, in the XY plane.
static func star_mesh(r: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for i in 10:
		var a := -PI / 2.0 + TAU * i / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(Vector3(cos(a) * rr, -sin(a) * rr, 0))
	var f := Vector3(0, 0, depth)
	for i in 10:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % 10]
		tri(st, a, b, f, Vector3(0, 0, 1), Color.WHITE)
		tri(st, b, a, -f, Vector3(0, 0, -1), Color.WHITE)
	return st.commit()
