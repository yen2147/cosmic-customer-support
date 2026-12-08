extends Control
## The flight arena (v0.8): a top-down, tilted "2.5D" view of the city from high above.
##
## Projection: every map point (x, y) at height z is drawn with a tilt (y squashed) and a real
## perspective scale s(z) = (CAM_H - FZ) / (CAM_H - z). The player flies at z = FZ (scale 1), so
## the ground (z = 0) is drawn smaller and scrolls slower, clouds (z ≈ 125) in between: true
## parallax that sells the height. Buildings are extruded boxes; giants are tall textured quads
## standing from the ground up past flight level (their tops lean outward, like real perspective).
##
## Controls (multi-touch): a floating joystick anywhere on the left/middle, a big DASH button and a
## hold-to-GRAPPLE button bottom-right. Desktop: the same with the mouse; keyboard is handled by
## the screen. Emits move_changed / dash_pressed / grapple_down / grapple_up.

const UI = preload("res://src/ui/ui.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Loc = preload("res://src/data/loc.gd")
const Desk = preload("res://src/data/desk.gd")

signal move_changed(dir: Vector2)
signal dash_pressed
signal grapple_down
signal grapple_up

const TILT := 0.62
const FZ := 200.0              # flight altitude (map units)
const CAM_H := 720.0           # camera height: drives the perspective
const UPK := 0.8               # screen lift per unit of height
const VIEW_W := 900.0          # map units across the arena (portrait)
const STICK_R := 70.0
const CLOUD_Z := 125.0

var sh = null
var input_enabled := true
var zoom := 1.0
var cam := Vector2.ZERO
var highlight_world := Vector2(-1, -1)   # tutorial: pulse a ring here (map coords, flight level)
var _t := 0.0
var _cam_ready := false
var _c := Vector2.ZERO          # screen point of the camera focus (incl. shake)
var _dz := 1.0                  # zoom incl. punch
var _trail: Array = []          # [pos, fast]
var _misses: Array = []         # [pos, t]
var _ghosts: Array = []         # {tex, pos, h, t, good, dir}
var _sparks: Array = []         # {pos, z, vel, vz, t, col, sz, rot}
var _slashes: Array = []        # {a, b, t, max, w, col}
var _rings: Array = []          # {pos, z, t, max, r, col}
var _flash := {}                # giant uid -> t
var _hook_flash := 0.0
var _hurt_flash := 0.0
var _shake := 0.0
var _shake_dir := Vector2.ZERO
var _shake_off := Vector2.ZERO
var _kick := 0.0
var _buildings: Array = []      # {r: Rect2, h, col, seed, center?}
var _clouds: Array = []         # {pos, r}
# Input.
var _touch_mode := false
var _stick_id := -99
var _stick_base := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _btn_ptr := {}              # pointer index -> "dash" | "grapple"
var _dash_flash := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_gen_city()

func _gen_city() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 2024
	var cell := 300.0
	var pal := [Color("4a4170"), Color("3d5a7a"), Color("5a4a6e"), Color("3f4f66"), Color("57476a")]
	var n := int(2400.0 / cell)
	for by in n:
		for bx in n:
			var c0 := Vector2(bx * cell, by * cell)
			var cc := c0 + Vector2(cell, cell) * 0.5
			if cc.distance_to(Vector2(1200, 1200)) < 330.0:
				continue
			var k := r.randi_range(1, 3)
			var x := c0.x + 40.0
			for i in k:
				var w := r.randf_range(60, 120)
				if x + w > c0.x + cell - 40.0:
					break
				var d := r.randf_range(70, cell - 90.0)
				var y := c0.y + 40.0 + r.randf_range(0, cell - 80.0 - d)
				_buildings.append({"r": Rect2(x, y, w, d), "h": r.randf_range(30, 115), "col": pal[r.randi_range(0, pal.size() - 1)], "seed": r.randi()})
				x += w + r.randf_range(14, 40)
	# The Customer Center tower sits in the middle.
	_buildings.append({"r": Rect2(1200 - 105, 1200 - 105, 210, 210), "h": 150.0, "col": Color("3a6f9a"), "seed": 1, "center": true})
	_buildings.sort_custom(func(a, b): return Rect2(a["r"]).end.y < Rect2(b["r"]).end.y)
	for i in 34:
		_clouds.append({"pos": Vector2(r.randf_range(-200, 2600), r.randf_range(-200, 2600)), "r": r.randf_range(70, 150)})

# ---------------------------------------------------------------- projection

func _s(z: float) -> float:
	return (CAM_H - FZ) / maxf(80.0, CAM_H - z)

## Map point at height z → local screen point.
func proj(p: Vector2, z: float = FZ) -> Vector2:
	var rel := Vector2(p.x - cam.x, (p.y - cam.y) * TILT - (z - FZ) * UPK)
	return _c + rel * _dz * _s(z)

func world_to_global(w: Vector2) -> Vector2:
	return global_position + proj(w, FZ)

func view_size() -> Vector2:
	return size / maxf(0.01, zoom)

func _update_camera(delta: float, snap: bool) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	zoom = minf(size.x / VIEW_W, size.y / (VIEW_W * 0.95 * TILT))
	var target: Vector2 = sh.pos + sh.vel * 0.18
	if snap or not _cam_ready:
		cam = target
		_cam_ready = true
	else:
		cam = cam.lerp(target, 1.0 - exp(-5.0 * delta))

# ---------------------------------------------------------------- feedback hooks

func punch(amount: float, dir: Vector2 = Vector2.ZERO, kick: float = 0.0) -> void:
	_shake = maxf(_shake, amount)
	_shake_dir = dir.normalized() if dir != Vector2.ZERO else Vector2.ZERO
	_kick = maxf(_kick, kick)

func on_cut(at: Vector2, crit: bool, killed: bool) -> void:
	var v: Vector2 = sh.vel if sh != null and sh.vel.length() > 10.0 else Vector2(1, 0)
	var d := v.normalized()
	var ln := 300.0 if crit else 220.0
	var col := UI.C_GLITCH if crit else Color("fff6d0")
	_slashes.append({"a": at - d * ln * 0.5, "b": at + d * ln * 0.5, "t": 0.22, "max": 0.22, "w": 22.0 if crit else 15.0, "col": col})
	_rings.append({"pos": at, "z": FZ, "t": 0.35, "max": 0.35, "r": 120.0 if killed else 80.0, "col": col})
	var n := 18 if killed else 10
	for i in n:
		var a := d.angle() + randf_range(-1.1, 1.1) if i % 2 == 0 else randf() * TAU
		_sparks.append({"pos": at, "z": FZ, "vel": Vector2(cos(a), sin(a)) * randf_range(200, 620), "vz": randf_range(-80, 220), "t": 0.7, "col": UI.C_GOLD if not crit else UI.C_GLITCH, "sz": randf_range(5, 11), "rot": randf() * TAU})
	if killed:
		for i in 6:
			var a2 := randf() * TAU
			_sparks.append({"pos": at, "z": FZ, "vel": Vector2(cos(a2), sin(a2)) * randf_range(100, 260), "vz": randf_range(100, 300), "t": 1.2, "col": Color("fdf8ea"), "sz": randf_range(10, 16), "rot": randf() * TAU})
	punch(12.0 if crit else 7.0, Vector2(d.x, d.y * TILT), 0.08 if crit else 0.045)

func on_miss(at: Vector2) -> void:
	_misses.append([at, 0.6])

func on_hook() -> void:
	_hook_flash = 0.25

func on_dash() -> void:
	_dash_flash = 0.2
	if sh != null:
		_rings.append({"pos": sh.pos, "z": FZ, "t": 0.25, "max": 0.25, "r": 70.0, "col": Color(1, 1, 1, 0.8)})

func on_hurt() -> void:
	_hurt_flash = 0.45
	punch(16.0)

func on_resolve(id: String, at: Vector2, h: float, good: bool) -> void:
	var info: Dictionary = Desk.CUSTOMERS.get(id, Desk.CUSTOMERS["monday_clone"])
	var dir := 1.0 if sh == null or proj(at).x >= size.x * 0.5 else -1.0
	_ghosts.append({"tex": PixelArt.tex(String(info["sprite"])), "pos": at, "h": h, "t": 1.0, "good": good, "dir": dir})
	for i in 24:
		var a := randf() * TAU
		_sparks.append({"pos": at + Vector2(cos(a), sin(a)) * randf_range(10, h * 0.25), "z": 4.0, "vel": Vector2(cos(a), sin(a)) * randf_range(80, 300), "vz": randf_range(60, 200), "t": 1.0, "col": Color("8a7fb0"), "sz": randf_range(9, 18), "rot": 0.0})
	_rings.append({"pos": at, "z": 0.0, "t": 0.6, "max": 0.6, "r": h * 0.8, "col": UI.C_GOLD if good else UI.C_HP})
	punch(18.0 if good else 22.0, Vector2.ZERO, 0.1 if good else 0.0)

func flash_giant(uid: int) -> void:
	_flash[uid] = 0.3

# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if sh == null:
		return
	_t += delta
	_update_camera(delta, false)
	_trail.append([sh.pos, sh.speed() >= sh.slash_speed()])
	if _trail.size() > 18:
		_trail.pop_front()
	for m in _misses.duplicate():
		m[1] -= delta
		if m[1] <= 0.0:
			_misses.erase(m)
	for gh in _ghosts.duplicate():
		gh["t"] = float(gh["t"]) - delta * 1.1
		if float(gh["t"]) <= 0.0:
			_ghosts.erase(gh)
	for s in _sparks.duplicate():
		s["t"] = float(s["t"]) - delta
		s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
		s["vel"] = Vector2(s["vel"]) * (1.0 - 2.5 * delta)
		s["vz"] = float(s["vz"]) - 900.0 * delta
		s["z"] = maxf(0.0, float(s["z"]) + float(s["vz"]) * delta)
		s["rot"] = float(s["rot"]) + delta * 9.0
		if float(s["t"]) <= 0.0:
			_sparks.erase(s)
	for arr in [_slashes, _rings]:
		for it in arr.duplicate():
			it["t"] = float(it["t"]) - delta
			if float(it["t"]) <= 0.0:
				arr.erase(it)
	for k in _flash.keys():
		_flash[k] = float(_flash[k]) - delta
		if float(_flash[k]) <= 0.0:
			_flash.erase(k)
	_hook_flash = maxf(0.0, _hook_flash - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	_dash_flash = maxf(0.0, _dash_flash - delta)
	_shake = maxf(0.0, _shake - delta * 60.0)
	_shake_off = (_shake_dir * 0.7 + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 0.6) * _shake if _shake > 0.0 else Vector2.ZERO
	_kick = maxf(0.0, _kick - delta * 0.6)
	for c in _clouds:
		var cp: Vector2 = c["pos"]
		cp.x += 14.0 * delta
		if cp.x > 2700.0:
			cp.x = -300.0
		c["pos"] = cp
	if not input_enabled and (_stick_id != -99 or not _btn_ptr.is_empty()):
		release_all()
	queue_redraw()

# ---------------------------------------------------------------- input

func dash_center() -> Vector2:
	return Vector2(size.x - 78.0, size.y - 86.0)

func grapple_center() -> Vector2:
	return Vector2(size.x - 190.0, size.y - 56.0)

func dash_radius() -> float:
	return 58.0

func grapple_radius() -> float:
	return 46.0

func release_all() -> void:
	if _stick_id != -99:
		_stick_id = -99
		move_changed.emit(Vector2.ZERO)
	for k in _btn_ptr.keys():
		if _btn_ptr[k] == "grapple":
			grapple_up.emit()
	_btn_ptr.clear()

func _input(ev: InputEvent) -> void:
	if sh == null or not is_visible_in_tree():
		return
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		_touch_mode = true
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
		if ev is InputEventScreenTouch:
			if ev.pressed:
				_ptr_down(ev.index, local)
			else:
				_ptr_up(ev.index)
		else:
			_ptr_move(ev.index, local)

func _gui_input(ev: InputEvent) -> void:
	if _touch_mode:
		return   # touch already handled in _input (these are emulated mouse events)
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_ptr_down(-1, ev.position)
		else:
			_ptr_up(-1)
		accept_event()
	elif ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_ptr_move(-1, ev.position)
		accept_event()

func _ptr_down(i: int, local: Vector2) -> void:
	if not input_enabled or not Rect2(Vector2.ZERO, size).has_point(local):
		return
	if local.distance_to(dash_center()) <= dash_radius() + 14.0:
		_btn_ptr[i] = "dash"
		dash_pressed.emit()
		return
	if local.distance_to(grapple_center()) <= grapple_radius() + 14.0:
		_btn_ptr[i] = "grapple"
		grapple_down.emit()
		return
	# A new finger outside the buttons always takes the stick, even if an older stick finger's
	# release got lost (slid off the screen, system gesture, popup): the stick can never get stuck.
	_stick_id = i
	_stick_base = local
	_stick_pos = local
	move_changed.emit(Vector2.ZERO)

func _ptr_move(i: int, local: Vector2) -> void:
	if i != _stick_id:
		return
	_stick_pos = local
	var off := _stick_pos - _stick_base
	if off.length() > STICK_R:
		# Drag the base along so the stick never "runs out".
		_stick_base = _stick_pos - off.normalized() * STICK_R
		off = _stick_pos - _stick_base
	var dir := off / STICK_R
	move_changed.emit(dir if dir.length() > 0.15 else Vector2.ZERO)

func _ptr_up(i: int) -> void:
	if i == _stick_id:
		_stick_id = -99
		move_changed.emit(Vector2.ZERO)
	if _btn_ptr.has(i):
		if _btn_ptr[i] == "grapple":
			grapple_up.emit()
		_btn_ptr.erase(i)
	elif _btn_ptr.is_empty() and _stick_id != -99 and i != _stick_id and not _touch_mode:
		_stick_id = -99
		move_changed.emit(Vector2.ZERO)

# ---------------------------------------------------------------- drawing helpers

func _ellipse_pts(c: Vector2, r: float, z: float, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(proj(c + Vector2(cos(a), sin(a)) * r, z))
	return pts

func _ground_ellipse(c: Vector2, r: float, z: float, col: Color) -> void:
	_poly(_ellipse_pts(c, r, z), col)

func _ring(c: Vector2, r: float, z: float, col: Color, w: float) -> void:
	var pts := _ellipse_pts(c, r, z, 40)
	pts.append(pts[0])
	draw_polyline(pts, col, w)

func _quad_lerp(a: Vector2, b: Vector2, c: Vector2, d: Vector2, u: float, v: float) -> Vector2:
	return a.lerp(b, u).lerp(d.lerp(c, u), v)

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if sh == null:
		return
	_update_camera(0.0, not _cam_ready)
	_dz = zoom * (1.0 + _kick)
	_c = size * Vector2(0.5, 0.56) + _shake_off
	var f: Font = UI.font()
	_draw_backdrop()
	_draw_ground()
	_draw_buildings(f)
	_draw_clouds()
	_draw_flight_marks()
	var order: Array = sh.giants.duplicate()
	order.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	for gh in _ghosts:
		_draw_ghost(gh)
	for g in order:
		_draw_giant(f, g)
	for g in order:
		_draw_points(f, g)
	for s in sh.shots:
		var sp: Vector2 = s["pos"]
		_ground_ellipse(sp, 12.0, 0.0, Color(0, 0, 0, 0.3))
		var q := proj(sp)
		draw_circle(q, 15.0 * _dz, Color("f4f1e8"))
		draw_circle(q + Vector2(-4, -4) * _dz, 5.0 * _dz, Color.WHITE)
		draw_arc(q, 15.0 * _dz, 0, TAU, 16, UI.C_EDGE, 3.0)
	_draw_player()
	_draw_fx()
	if highlight_world.x >= 0.0:
		var hp := proj(highlight_world)
		draw_arc(hp, (34.0 + 8.0 * sin(_t * 6.0)) * _dz, 0, TAU, 32, UI.C_GOLD, 5.0)
	_draw_offscreen(f)
	_draw_speed_lines()
	_draw_vignette()
	_draw_minimap()
	_draw_controls(f)

func _draw_backdrop() -> void:
	var top_c := Color("120d26")
	var bot_c := Color("1d1538")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([top_c, top_c, bot_c, bot_c]))

func _draw_ground() -> void:
	var W: float = sh.W
	_poly(PackedVector2Array([proj(Vector2(0, 0), 0), proj(Vector2(W, 0), 0), proj(Vector2(W, W), 0), proj(Vector2(0, W), 0)]), Color("2a2445"))
	# Roads every 300.
	var rw := 34.0 * _dz * _s(0.0)
	var x := 0.0
	while x <= W:
		draw_line(proj(Vector2(x, 0), 0), proj(Vector2(x, W), 0), Color("3a3358"), rw)
		draw_line(proj(Vector2(0, x), 0), proj(Vector2(W, x), 0), Color("3a3358"), rw)
		x += 300.0
	# Plaza and the Center's danger ring.
	_ground_ellipse(sh.CENTER, 300.0, 0.0, Color("332b55"))
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	_ring(sh.CENTER, sh.BASE_R + 40.0, 0.0, Color(UI.C_ACCENT, 0.35 + 0.25 * pulse), 3.0)
	var e := PackedVector2Array([proj(Vector2(0, 0), 0), proj(Vector2(W, 0), 0), proj(Vector2(W, W), 0), proj(Vector2(0, W), 0), proj(Vector2(0, 0), 0)])
	draw_polyline(e, Color("6a5a9a"), 4.0)

func _visible_world(r: Rect2, z: float) -> bool:
	var a := proj(r.position, z)
	var b := proj(r.end, 0.0)
	var m := 80.0
	return not (maxf(a.x, b.x) < -m or minf(a.x, b.x) > size.x + m or maxf(a.y, b.y) < -m - 200.0 or minf(a.y, b.y) > size.y + m)

func _draw_buildings(f: Font) -> void:
	for b in _buildings:
		var r: Rect2 = b["r"]
		var h: float = b["h"]
		if not _visible_world(r, h):
			continue
		var col: Color = b["col"]
		var a0 := proj(r.position, 0)
		var b0 := proj(Vector2(r.end.x, r.position.y), 0)
		var c0 := proj(r.end, 0)
		var d0 := proj(Vector2(r.position.x, r.end.y), 0)
		var ah := proj(r.position, h)
		var bh := proj(Vector2(r.end.x, r.position.y), h)
		var ch := proj(r.end, h)
		var dh := proj(Vector2(r.position.x, r.end.y), h)
		var so := Vector2(14, 8) * _dz
		_poly(PackedVector2Array([d0, c0, c0 + so, d0 + so]), Color(0, 0, 0, 0.25))
		if (ah.x + ch.x) * 0.5 < _c.x:
			_poly(PackedVector2Array([b0, c0, ch, bh]), col.darkened(0.45))
		else:
			_poly(PackedVector2Array([a0, d0, dh, ah]), col.darkened(0.45))
		_poly(PackedVector2Array([d0, c0, ch, dh]), col.darkened(0.2))
		var sd: int = b["seed"]
		for j in 3:
			for i in 4:
				if ((sd >> (i + j * 4)) & 3) == 0:
					continue
				var p0 := _quad_lerp(dh, ch, c0, d0, 0.12 + i * 0.22, 0.18 + j * 0.27)
				var p1 := _quad_lerp(dh, ch, c0, d0, 0.24 + i * 0.22, 0.32 + j * 0.27)
				draw_rect(Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), (p1 - p0).abs()), Color(1.0, 0.82, 0.45, 0.55))
		_poly(PackedVector2Array([ah, bh, ch, dh]), col.lightened(0.18))
		if b.has("center"):
			_poly(PackedVector2Array([ah, bh, ch, dh]), Color("5ea8d8"))
			var mid := (ah + ch) * 0.5
			draw_circle(mid, 34.0 * _dz * _s(h), Color("ffd166", 0.25 + 0.15 * sin(_t * 4.0)))
			var label := "SUPPORT" if Loc.lang == "en" else "客服中心"
			draw_string(f, mid + Vector2(-80, 8), label, HORIZONTAL_ALIGNMENT_CENTER, 160, int(22 * clampf(_dz, 0.6, 1.2)), Color("1a1424"))
		draw_polyline(PackedVector2Array([ah, bh, ch, dh, ah]), col.lightened(0.35), 1.5)

func _draw_clouds() -> void:
	for c in _clouds:
		var cp: Vector2 = c["pos"]
		var r: float = c["r"]
		var q := proj(cp, CLOUD_Z)
		if q.x < -300 or q.x > size.x + 300 or q.y < -300 or q.y > size.y + 300:
			continue
		_ground_ellipse(cp + Vector2(40, 30), r * 0.9, 0.0, Color(0, 0, 0, 0.12))
		for k in 3:
			var off := Vector2(cos(k * 2.1 + r), sin(k * 2.1 + r)) * r * 0.45
			_ground_ellipse(cp + off, r * (0.7 - k * 0.1), CLOUD_Z, Color(0.85, 0.82, 1.0, 0.16))

func _draw_flight_marks() -> void:
	if sh.hook < 0:
		_ring(sh.pos, sh.rope_range(), FZ, Color(UI.C_ACCENT, 0.12), 2.0)
		for g in sh.grapple_targets():
			_ring(sh.giant_pos(g), sh.body_r(g) * 1.3, FZ, Color(UI.C_ACCENT, 0.3 + 0.15 * sin(_t * 5.0)), 2.5)

func _draw_ghost(gh: Dictionary) -> void:
	var tex: Texture2D = gh["tex"]
	var k := float(gh["t"])
	var h := float(gh["h"])
	var at: Vector2 = gh["pos"]
	var ts := tex.get_size()
	var w := ts.x * h / ts.y
	var feet := proj(at, 0.0)
	var head := proj(at, h * (0.3 + 0.7 * k))
	if gh["good"]:
		var lean := (1.0 - k) * (1.0 - k) * 260.0 * float(gh["dir"]) * _dz
		head += Vector2(lean, (1.0 - k) * 80.0 * _dz)
	var wb := w * _dz * _s(0.0)
	var wt := w * _dz * _s(h)
	var col := Color(1, 1, 1, clampf(k * 1.4, 0.0, 1.0)) if gh["good"] else Color(1, 0.4, 0.4, k)
	_tex_quad(tex, head, feet, wt, wb, col)

func _tex_quad(tex: Texture2D, head: Vector2, feet: Vector2, wt: float, wb: float, col: Color) -> void:
	var pts := PackedVector2Array([head - Vector2(wt * 0.5, 0), head + Vector2(wt * 0.5, 0), feet + Vector2(wb * 0.5, 0), feet - Vector2(wb * 0.5, 0)])
	draw_polygon(pts, PackedColorArray([col, col, col, col]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), tex)

func _draw_giant(f: Font, g: Dictionary) -> void:
	var info: Dictionary = Desk.CUSTOMERS[g["id"]]
	var hit := _flash.has(int(g["uid"]))
	var tex := PixelArt.tex(String(info["sprite"]), "ghost" if g["id"] == "yesterday" else ("flash" if hit else ""))
	var ts := tex.get_size()
	var h := float(g["h"])
	var w := ts.x * h / ts.y
	var gp: Vector2 = sh.giant_pos(g)
	var bob := absf(sin(float(g["age"]) * 3.2)) * 8.0 if not sh.rules.has("freeze") else 0.0
	var col := Color.WHITE
	var tele := float(g["tele"])
	if tele > 0.0:
		col = Color(1, 0.55 + 0.45 * absf(sin(_t * 14.0)), 0.55 + 0.45 * absf(sin(_t * 14.0)))
	if sh.rules.has("freeze"):
		col = Color(0.6, 0.85, 1.0)
	var sq := float(_flash[int(g["uid"])]) / 0.3 if hit else 0.0
	_ground_ellipse(gp, sh.body_r(g) * 1.25, 0.0, Color(0, 0, 0, 0.4))
	if tele > 0.0:
		_ground_ellipse(gp + Vector2(g["zone"]), float(g["zone_r"]), 0.0, Color(UI.C_HP, 0.12))
	var feet := proj(gp, 0.0)
	var head := proj(gp, h * (1.0 - 0.06 * sq) + bob)
	var wb := w * _dz * _s(0.0) * (1.0 + 0.08 * sq)
	var wt := w * _dz * _s(h) * (1.0 + 0.08 * sq)
	_tex_quad(tex, head, feet, wt, wb, col)
	if tele > 0.0:
		var zc: Vector2 = gp + Vector2(g["zone"])
		var zr := float(g["zone_r"])
		var k := 1.0 - tele / maxf(0.01, float(g["tele_max"]))
		_ground_ellipse(zc, zr, FZ, Color(UI.C_HP, 0.14 + 0.22 * k))
		_ground_ellipse(zc, zr * k, FZ, Color(UI.C_HP, 0.25))
		_ring(zc, zr, FZ, UI.C_HP, 5.0)
		draw_string(f, proj(zc) + Vector2(-30, 18), "!", HORIZONTAL_ALIGNMENT_CENTER, 60, int(52 * clampf(_dz, 0.6, 1.3)), Color(1, 1, 1, 0.9))
	if float(g.get("aim", 0.0)) > 0.0:
		draw_dashed_line(proj(gp), proj(sh.pos), Color(UI.C_HP, 0.7), 3.0, 14.0)
	var tag := ""
	if g["boss"]:
		tag = ("Stage %d/%d" if Loc.lang == "en" else "階段 %d/%d") % [int(g["stage"]), int(g["stages"])]
	elif g["vip"]:
		tag = "VIP ×3"
	elif float(g["score"]) >= 2.0:
		tag = "×%d" % int(g["score"])
	if tag != "":
		draw_string(f, head + Vector2(-80, -12), tag, HORIZONTAL_ALIGNMENT_CENTER, 160, 22, UI.C_GOLD if not g["boss"] else UI.C_GLITCH)

func _draw_points(f: Font, g: Dictionary) -> void:
	var nxt = sh.next_ordered(g) if g["ordered"] else null
	var gc := proj(sh.giant_pos(g))
	var wr: float = sh.WR * _dz
	var aim := _dash_target()
	for p in g["points"]:
		if not p["alive"]:
			continue
		var wpw: Vector2 = sh.point_pos(g, p)
		var wp := proj(wpw)
		if not sh.point_visible(g, p):
			draw_arc(wp, wr, 0, TAU, 16, Color(1, 1, 1, 0.18), 2.0)
			continue
		var active: bool = sh.point_active(g, p)
		var pulse := 0.5 + 0.5 * sin(_t * 8.0 + float(p["ox"]))
		var ring := UI.C_GOLD if active else Color("8a8070")
		if p["armored"]:
			ring = Color("9ec8ff") if active else Color("5a6a80")
		draw_line(gc, wp, Color(ring, 0.25), 2.0)
		if active:
			draw_circle(wp, wr + (sh.HIT_PAD + 4.0 * pulse) * _dz, Color(ring, 0.16))
			draw_arc(wp, wr + sh.HIT_PAD * _dz, 0, TAU, 32, Color(ring, 0.35 + 0.25 * pulse), 2.0)
		draw_circle(wp + Vector2(3, 4) * _dz, wr, Color(0, 0, 0, 0.35))
		draw_circle(wp, wr, Color("fdf8ea") if active else Color("7a7468"))
		draw_circle(wp + Vector2(2, 3) * _dz, wr * 0.8, Color("e8dcc0") if active else Color("6a6458"))
		var it := PixelArt.tex(String(p["icon"]))
		var isz := it.get_size()
		var s: float = (wr * 1.3) / maxf(isz.x, isz.y)
		draw_texture_rect(it, Rect2(wp - isz * s * 0.5, isz * s), false, Color(1, 1, 1, 1.0 if active else 0.45))
		draw_circle(wp + Vector2(-wr * 0.4, -wr * 0.45), wr * 0.18, Color(1, 1, 1, 0.7))
		draw_arc(wp, wr, 0, TAU, 24, ring, 5.0 if active else 3.0)
		if p["armored"]:
			for i in int(p["hp"]):
				draw_rect(Rect2(wp + Vector2(-12 + i * 14, wr + 4), Vector2(10, 6)), Color("9ec8ff"))
		if g["ordered"]:
			var nc := UI.C_EDGE if nxt == p else Color(1, 1, 1, 0.7)
			draw_circle(wp + Vector2(wr * 0.8, -wr * 0.8), 13.0, UI.C_GOLD if nxt == p else Color("4a4060"))
			draw_string(f, wp + Vector2(wr * 0.8 - 13, -wr * 0.8 + 7), str(int(p["order"])), HORIZONTAL_ALIGNMENT_CENTER, 26, 18, nc)
		if not aim.is_empty() and Vector2(aim["pos"]) == wpw:
			# Lock-on: what DASH will fly through.
			var rr := wr + 14.0 + 3.0 * sin(_t * 10.0)
			for q in 4:
				var a := q * PI * 0.5 + _t * 2.0
				draw_arc(wp, rr, a, a + 0.9, 8, Color(1, 1, 1, 0.9), 3.0)

func _dash_target() -> Dictionary:
	if not sh.can_dash() or sh.speed() > sh.fly_speed() * 1.05:
		return {}
	var dir: Vector2 = sh.move_dir.normalized() if sh.move_dir.length() > 0.2 else sh.facing
	var tgt: Dictionary = sh.nearest_point(sh.DASH_AIM_R, dir, sh.DASH_AIM_DEG)
	if tgt.is_empty() and sh.move_dir.length() <= 0.2:
		tgt = sh.nearest_point(sh.DASH_AIM_R)
	return tgt

func _draw_player() -> void:
	var need: float = sh.slash_speed()
	# Ground shadow far below: the gap between you and it IS the height.
	_ground_ellipse(sh.pos, 20.0, 0.0, Color(0, 0, 0, 0.35))
	for i in range(1, _trail.size()):
		var a := proj(_trail[i - 1][0])
		var b := proj(_trail[i][0])
		var k := float(i) / _trail.size()
		if _trail[i][1]:
			draw_line(a, b, Color(1.0, 0.95, 0.7, 0.35 * k), (8.0 + 18.0 * k) * _dz)
			draw_line(a, b, Color(UI.C_GOLD, 0.9 * k), (3.0 + 9.0 * k) * _dz)
		else:
			draw_line(a, b, Color(1, 1, 1, 0.22 * k), (2.0 + 4.0 * k) * _dz)
	var pp := proj(sh.pos)
	if sh.hook >= 0:
		var hp := proj(sh.hook_pos)
		draw_line(pp, hp, Color("1f4f8a"), 7.0)
		draw_line(pp, hp, Color("5ea8ff") if sh.pulling() else Color("8fb8e8"), 3.0)
		draw_circle(hp, (8.0 + 8.0 * _hook_flash / 0.25) * _dz, UI.C_GOLD)
	if sh.speed() >= need:
		draw_circle(pp, (sh.PR + 14.0 + 3.0 * sin(_t * 20.0)) * _dz, Color(UI.C_GOLD, 0.3))
		draw_circle(pp, (sh.PR + 6.0) * _dz, Color(1, 1, 0.8, 0.35))
	var tex := PixelArt.tex("player", "flash" if sh.invuln > 0.0 and fmod(_t, 0.2) < 0.1 else "")
	var ts := tex.get_size()
	var ph := 62.0 * _dz
	var pw := ts.x * ph / ts.y
	var lean := clampf(sh.vel.x / 900.0, -0.5, 0.5)
	var bob := sin(_t * 4.0) * 3.0 * _dz
	var st := clampf(sh.speed() / 2600.0, 0.0, 0.25)
	draw_set_transform(pp + Vector2(0, bob), lean, Vector2(1.0 - st * 0.4, 1.0 + st))
	var back: Vector2 = -sh.vel.normalized() if sh.speed() > 30.0 else Vector2(0, 1)
	draw_line(Vector2(0, -ph * 0.25), Vector2(0, -ph * 0.25) + Vector2(back.x, back.y * TILT) * 26.0 * _dz, Color("5ee3ff"), 5.0 * _dz)
	draw_texture_rect(tex, Rect2(-pw * 0.5, -ph * 0.62, pw, ph), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_fx() -> void:
	for rg in _rings:
		var k := 1.0 - float(rg["t"]) / float(rg["max"])
		_ring(Vector2(rg["pos"]), float(rg["r"]) * (0.25 + 0.75 * k), float(rg["z"]), Color(rg["col"], 1.0 - k), 8.0 * (1.0 - k) + 1.0)
	for sl in _slashes:
		var k := float(sl["t"]) / float(sl["max"])
		var a := proj(Vector2(sl["a"]))
		var b := proj(Vector2(sl["b"]))
		var mid := (a + b) * 0.5
		var hw := float(sl["w"]) * k * _dz
		var n := (b - a).normalized().orthogonal()
		_poly(PackedVector2Array([a, mid + n * hw, b, mid - n * hw]), Color(sl["col"], 0.9 * k))
		_poly(PackedVector2Array([a.lerp(mid, 0.3), mid + n * hw * 0.35, b.lerp(mid, 0.3), mid - n * hw * 0.35]), Color(1, 1, 1, k))
	for s in _sparks:
		var a2 := clampf(float(s["t"]) * 2.0, 0.0, 1.0)
		var c := proj(Vector2(s["pos"]), float(s["z"]))
		var sz := float(s["sz"]) * _dz * _s(float(s["z"]))
		var r := float(s["rot"])
		_poly(PackedVector2Array([c + Vector2(cos(r), sin(r)) * sz, c + Vector2(cos(r + 2.3), sin(r + 2.3)) * sz * 0.7, c + Vector2(cos(r + 4.0), sin(r + 4.0)) * sz * 0.6]), Color(s["col"], a2))
	for m in _misses:
		var a := clampf(float(m[1]) / 0.6, 0.0, 1.0)
		var p := proj(Vector2(m[0]))
		draw_line(p - Vector2(14, 14), p + Vector2(14, 14), Color(UI.C_HP, a), 4.0)
		draw_line(p - Vector2(14, -14), p + Vector2(14, -14), Color(UI.C_HP, a), 4.0)

## Arrows on the screen edge pointing at giants (and the Center) that are off-screen.
func _draw_offscreen(f: Font) -> void:
	var rect := Rect2(Vector2(26, 26), size - Vector2(52, 52))
	var c := size * 0.5
	for g in sh.giants:
		var q := proj(sh.giant_pos(g), FZ * 0.6)
		if rect.has_point(q):
			continue
		var d: float = sh.giant_pos(g).distance_to(sh.CENTER)
		var danger := clampf(1.0 - (d - sh.BASE_R) / 700.0, 0.0, 1.0)
		var col := Color("ffd166").lerp(UI.C_HP, danger)
		if g["boss"]:
			col = UI.C_GLITCH
		_edge_arrow(c, q, rect, col, 1.0 + danger * 0.5 * (0.5 + 0.5 * sin(_t * 10.0)))
	var cq := proj(sh.CENTER, 150.0)
	if not rect.has_point(cq):
		_edge_arrow(c, cq, rect, UI.C_ACCENT, 0.8)

func _edge_arrow(c: Vector2, q: Vector2, rect: Rect2, col: Color, scale_k: float) -> void:
	var d := q - c
	if d.length() < 1.0:
		return
	var dir := d.normalized()
	var tx := INF
	var ty := INF
	if absf(dir.x) > 0.001:
		tx = ((rect.end.x if dir.x > 0 else rect.position.x) - c.x) / dir.x
	if absf(dir.y) > 0.001:
		ty = ((rect.end.y if dir.y > 0 else rect.position.y) - c.y) / dir.y
	var p := c + dir * minf(tx, ty)
	var s := 16.0 * scale_k
	var n := dir.orthogonal()
	var tri := PackedVector2Array([p + dir * s, p - dir * s * 0.6 + n * s * 0.8, p - dir * s * 0.6 - n * s * 0.8])
	_poly(tri, col)
	tri.append(tri[0])
	draw_polyline(tri, UI.C_EDGE, 2.0)

func _draw_speed_lines() -> void:
	var s: float = sh.speed()
	var need: float = sh.slash_speed()
	if s < need * 0.8:
		return
	var k := clampf((s - need * 0.8) / (need * 0.9), 0.0, 1.0)
	var d: Vector2 = Vector2(sh.vel.x, sh.vel.y * TILT).normalized()
	var c := size * 0.5
	for i in 14:
		var a := i * 2.399 + floorf(_t * 20.0) * 0.7
		var off := Vector2(cos(a), sin(a))
		if absf(off.dot(d)) < 0.3:
			continue
		var r0 := maxf(size.x, size.y) * (0.42 + 0.08 * fposmod(i * 0.37 + _t * 3.0, 1.0))
		var p0 := c + off * r0
		draw_line(p0, p0 - d * (60.0 + 140.0 * k), Color(1, 1, 1, 0.18 * k), 2.0 + 2.0 * k)

func _draw_vignette() -> void:
	var e := Color(0, 0, 0, 0.0)
	var v := Color(0.02, 0.0, 0.06, 0.5)
	if _hurt_flash > 0.0:
		v = v.lerp(Color(0.8, 0.05, 0.1, 0.75), _hurt_flash / 0.45)
	var b := minf(size.x, size.y) * 0.14
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, b), Vector2(0, b)]), PackedColorArray([v, v, e, e]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y - b), Vector2(size.x, size.y - b), size, Vector2(0, size.y)]), PackedColorArray([e, e, v, v]))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(b, 0), Vector2(b, size.y), Vector2(0, size.y)]), PackedColorArray([v, e, e, v]))
	draw_polygon(PackedVector2Array([Vector2(size.x - b, 0), Vector2(size.x, 0), size, Vector2(size.x - b, size.y)]), PackedColorArray([e, v, v, e]))

func _draw_minimap() -> void:
	var ms := 92.0 if size.x < size.y else 104.0
	var r := Rect2(size.x - ms - 8.0, 8.0, ms, ms)
	draw_rect(r, Color(0.04, 0.03, 0.1, 0.78))
	var k: float = ms / sh.W
	draw_circle(r.position + sh.CENTER * k, sh.BASE_R * k + 3.0, Color("3a6f9a"))
	for g in sh.giants:
		var d: float = sh.giant_pos(g).distance_to(sh.CENTER)
		var col := Color("ffd166").lerp(UI.C_HP, clampf(1.0 - (d - sh.BASE_R) / 700.0, 0.0, 1.0))
		if g["boss"]:
			col = UI.C_GLITCH
		draw_circle(r.position + sh.giant_pos(g) * k, 4.5 if not g["boss"] else 6.5, col)
	var vs := Vector2(size.x / (_dz * _s(0.0)), size.y / (_dz * _s(0.0) * TILT))
	draw_rect(Rect2(r.position + (cam - vs * 0.5) * k, vs * k).intersection(r), Color(1, 1, 1, 0.35), false, 1.5)
	draw_circle(r.position + sh.pos * k, 4.0, UI.C_ACCENT)
	draw_rect(r, UI.C_EDGE, false, 2.0)

func _draw_controls(f: Font) -> void:
	var en := Loc.lang == "en"
	if _stick_id != -99:
		draw_circle(_stick_base, STICK_R, Color(1, 1, 1, 0.08))
		draw_arc(_stick_base, STICK_R, 0, TAU, 40, Color(1, 1, 1, 0.45), 3.0)
		var kp := _stick_base + (_stick_pos - _stick_base).limit_length(STICK_R)
		draw_circle(kp, 30.0, Color(UI.C_ACCENT, 0.55))
		draw_arc(kp, 30.0, 0, TAU, 24, Color(1, 1, 1, 0.8), 3.0)
	elif input_enabled:
		var hb := Vector2(96.0, size.y - 96.0)
		draw_arc(hb, STICK_R, 0, TAU, 40, Color(1, 1, 1, 0.16), 3.0)
		draw_circle(hb, 26.0, Color(1, 1, 1, 0.1))
		draw_string(f, hb + Vector2(-80, STICK_R + 22.0), "Drag to fly" if en else "拖曳＝飛行", HORIZONTAL_ALIGNMENT_CENTER, 160, 15, Color(1, 1, 1, 0.4))
	var dc := dash_center()
	var ready: bool = sh.can_dash()
	var dr := dash_radius() * (1.0 + 0.12 * _dash_flash / 0.2)
	draw_circle(dc, dr, Color("c8402a", 0.85) if ready else Color("4a3a40", 0.75))
	draw_arc(dc, dr, -PI * 0.5, -PI * 0.5 + TAU * clampf(sh.coffee / maxf(1.0, sh.coffee_max), 0.0, 1.0), 40, Color("e0b48a"), 6.0)
	draw_arc(dc, dr + 3.0, 0, TAU, 40, UI.C_EDGE, 2.0)
	draw_string(f, dc + Vector2(-60, 9), "DASH" if en else "衝刺", HORIZONTAL_ALIGNMENT_CENTER, 120, 26, Color(1, 1, 1, 0.95 if ready else 0.45))
	var gc := grapple_center()
	var reach: bool = not sh.grapple_targets().is_empty()
	var gcol := UI.C_GOLD if sh.hook >= 0 else (Color("2a7aa8", 0.9) if reach else Color("3a3a50", 0.7))
	draw_circle(gc, grapple_radius(), gcol)
	draw_arc(gc, grapple_radius() + 3.0, 0, TAU, 32, UI.C_EDGE, 2.0)
	draw_string(f, gc + Vector2(-60, 8), "GRAB" if en else "鉤索", HORIZONTAL_ALIGNMENT_CENTER, 120, 22, Color(1, 1, 1, 0.95 if reach or sh.hook >= 0 else 0.45))

## draw_colored_polygon that skips degenerate shapes (edge-on faces, zero-length slashes),
## which would otherwise log "triangulation failed".
func _poly(pts: PackedVector2Array, col: Color) -> void:
	var a := 0.0
	for i in pts.size():
		var p: Vector2 = pts[i]
		if not p.is_finite():
			return
		a += p.cross(pts[(i + 1) % pts.size()])
	if absf(a) < 2.0:
		return
	draw_colored_polygon(pts, col)
