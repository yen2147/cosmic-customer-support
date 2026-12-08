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
const City = preload("res://src/data/city_layout.gd")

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
const SEA_Z := -420.0           # the cloud sea below the floating island
const GROUND_PATH := "res://assets/art/somnia_ground.png"
const WALLS := [Color("7a6fb0"), Color("6a8ac0"), Color("9a7ab0"), Color("5f9a9a"), Color("b08a9e"), Color("8a8ab8")]
const ROOFS := [Color("d0607a"), Color("4f6fbf"), Color("e09a5a"), Color("5aa88a"), Color("8a5ab8")]
const TREE_COLS := [[Color("1f4a52"), Color("2f7a6a"), Color("6fd0a0")], [Color("5a2f5a"), Color("b0609a"), Color("ffb3d0")], [Color("2a3a6a"), Color("4a6ab0"), Color("9ec8ff")]]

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
var _scenery: Array = []        # depth-sorted city: buildings, trees, lamps, the Lighthouse
var _clouds: Array = []         # {pos, r}
var _sea: Array = []            # cloud-sea puffs far below the island
var _stars: Array = []
var _outline: Array = []        # island edge (for the cliffs)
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
	_scenery.clear()
	for b in City.BUILDINGS:
		var rect := Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
		_scenery.append({"t": "b", "r": rect, "h": float(b[4]), "kind": String(b[5]), "wall": WALLS[int(b[6]) % WALLS.size()], "roof": ROOFS[int(b[7]) % ROOFS.size()], "seed": int(b[8]), "y": rect.end.y})
	for t in City.TREES:
		_scenery.append({"t": "tree", "p": Vector2(float(t[0]), float(t[1])), "s": float(t[2]), "v": int(t[3]), "y": float(t[1]) + 6.0})
	for l in City.LAMPS:
		_scenery.append({"t": "lamp", "p": Vector2(float(l[0]), float(l[1])), "y": float(l[1]), "ph": r.randf() * TAU})
	_scenery.append({"t": "lighthouse", "y": 1200.0 + 125.0})
	_scenery.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	for i in 34:
		_clouds.append({"pos": Vector2(r.randf_range(-200, 2600), r.randf_range(-200, 2600)), "r": r.randf_range(70, 150)})
	for i in 70:
		_sea.append({"pos": Vector2(r.randf_range(-1400, 3800), r.randf_range(-1400, 3800)), "r": r.randf_range(160, 380)})
	for i in 60:
		_stars.append(Vector2(r.randf(), r.randf()))
	# Island outline (rounded square), clockwise, for the cliff walls.
	var cr: float = City.ISLAND_CORNER
	var W := 2400.0
	var corners := [[Vector2(W - cr, cr), -PI * 0.5], [Vector2(W - cr, W - cr), 0.0], [Vector2(cr, W - cr), PI * 0.5], [Vector2(cr, cr), PI]]
	for c in corners:
		for i in 9:
			var a: float = float(c[1]) + PI * 0.5 * i / 8.0
			_outline.append(Vector2(c[0]) + Vector2(cos(a), sin(a)) * cr)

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

func on_starburst(at: Vector2, r: float) -> void:
	_rings.append({"pos": at, "z": FZ, "t": 0.6, "max": 0.6, "r": r * 1.1, "col": UI.C_GOLD})
	_rings.append({"pos": at, "z": FZ, "t": 0.45, "max": 0.45, "r": r * 0.7, "col": Color("fff6d6")})
	for i in 24:
		var a := TAU * i / 24.0
		_sparks.append({"pos": at, "z": FZ, "vel": Vector2(cos(a), sin(a)) * randf_range(500, 900), "vz": randf_range(-40, 160), "t": 0.8, "col": UI.C_GOLD if i % 2 else Color("fff6d6"), "sz": randf_range(8, 14), "rot": randf() * TAU})
	punch(14.0, Vector2.ZERO, 0.1)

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
	_draw_scenery(f)
	_draw_beam()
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
	_draw_shards()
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
	# The sea of clouds far below the floating city.
	var top_c := Color("0f0b24")
	var bot_c := Color("241a4a")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([top_c, top_c, bot_c, bot_c]))
	for i in _stars.size():
		var sp: Vector2 = _stars[i]
		var q := Vector2(fposmod(sp.x * 1400.0 - cam.x * 0.08, 1400.0) - 100.0, fposmod(sp.y * 1500.0 - cam.y * 0.05, 1500.0) - 100.0)
		var tw := 0.35 + 0.35 * sin(_t * 2.0 + i)
		draw_circle(q, 1.6 if i % 4 else 2.4, Color(0.85, 0.85, 1.0, tw))
	for c in _sea:
		var cp: Vector2 = c["pos"]
		var q := proj(cp, SEA_Z)
		var rr: float = float(c["r"]) * _dz * _s(SEA_Z)
		if q.x < -rr * 2.0 or q.x > size.x + rr * 2.0 or q.y < -rr or q.y > size.y + rr:
			continue
		_ground_ellipse(cp, float(c["r"]), SEA_Z, Color(0.46, 0.4, 0.78, 0.3))
		_ground_ellipse(cp + Vector2(-0.18, -0.2) * float(c["r"]), float(c["r"]) * 0.7, SEA_Z, Color(0.7, 0.64, 0.96, 0.22))

func _draw_ground() -> void:
	var W: float = sh.W
	# Cliff walls under the island edge (the ground quad covers the far ones).
	var n := _outline.size()
	for i in n:
		var a: Vector2 = _outline[i]
		var b: Vector2 = _outline[(i + 1) % n]
		var nrm := (b - a).orthogonal().normalized()   # outward for a clockwise outline
		var lit := clampf(0.55 + 0.45 * nrm.dot(Vector2(-0.7, -0.7)), 0.25, 1.0)
		var top := Color("6a5a86") * lit
		top.a = 1.0
		var bot := Color(0.2, 0.16, 0.36, 0.0)
		var mid := Color("4a3c66") * lit
		mid.a = 1.0
		draw_polygon(PackedVector2Array([proj(a, 0.0), proj(b, 0.0), proj(b, -70.0), proj(a, -70.0)]), PackedColorArray([top, top, mid, mid]))
		draw_polygon(PackedVector2Array([proj(a, -70.0), proj(b, -70.0), proj(b * 0.98 + Vector2(24, 24), -190.0), proj(a * 0.98 + Vector2(24, 24), -190.0)]), PackedColorArray([mid, mid, bot, bot]))
	var gt := _ground_tex()
	if gt != null:
		draw_polygon(PackedVector2Array([proj(Vector2(0, 0), 0), proj(Vector2(W, 0), 0), proj(Vector2(W, W), 0), proj(Vector2(0, W), 0)]),
			PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), gt)
	else:
		_poly(PackedVector2Array([proj(Vector2(0, 0), 0), proj(Vector2(W, 0), 0), proj(Vector2(W, W), 0), proj(Vector2(0, W), 0)]), Color("2a2445"))
	# The Lighthouse's ward ring: giants that cross it hit the Lighthouse.
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	_ring(sh.CENTER, sh.BASE_R + 40.0, 0.0, Color(UI.C_ACCENT, 0.35 + 0.25 * pulse), 3.0)

static var _gtex: Texture2D = null
static func _ground_tex() -> Texture2D:
	if _gtex == null and ResourceLoader.exists(GROUND_PATH):
		_gtex = load(GROUND_PATH)
	return _gtex

func _visible_world(r: Rect2, z: float) -> bool:
	var a := proj(r.position, z)
	var b := proj(r.end, 0.0)
	var m := 80.0
	return not (maxf(a.x, b.x) < -m or minf(a.x, b.x) > size.x + m or maxf(a.y, b.y) < -m - 200.0 or minf(a.y, b.y) > size.y + m)

func _draw_scenery(f: Font) -> void:
	for s in _scenery:
		match String(s["t"]):
			"b": _draw_building(s)
			"tree": _draw_tree(s)
			"lamp": _draw_lamp(s)
			"lighthouse": _draw_lighthouse(f)

func _shade(col: Color, k: float) -> Color:
	return Color(col.r * k, col.g * k, col.b * k, col.a)

func _windows(d0: Vector2, c0: Vector2, ch: Vector2, dh: Vector2, cols: int, rows: int, sd: int) -> void:
	if (c0 - d0).length() < 10.0:
		return
	for j in rows:
		for i in cols:
			var lit := ((sd >> ((i + j * cols) % 16)) & 3) != 0
			var u0 := (i + 0.28) / cols
			var u1 := (i + 0.72) / cols
			var v0 := (j + 0.25) / rows
			var v1 := (j + 0.65) / rows
			var pts := PackedVector2Array([_quad_lerp(dh, ch, c0, d0, u0, v0), _quad_lerp(dh, ch, c0, d0, u1, v0), _quad_lerp(dh, ch, c0, d0, u1, v1), _quad_lerp(dh, ch, c0, d0, u0, v1)])
			_poly(pts, Color(1.0, 0.84, 0.5, 0.9) if lit else Color(0.12, 0.1, 0.22, 0.75))

func _draw_building(b: Dictionary) -> void:
	var r: Rect2 = b["r"]
	var h: float = b["h"]
	if not _visible_world(r, h + 60.0):
		return
	var wall: Color = b["wall"]
	var roof: Color = b["roof"]
	var kind: String = b["kind"]
	var sd: int = b["seed"]
	if kind == "tower":
		var c := r.get_center()
		var rad := r.size.x * 0.5
		_cyl(c, rad, 0.0, rad * 0.92, h, wall)
		for j in 3:
			for i in 4:
				if ((sd >> (i + j * 4)) & 3) == 0:
					continue
				var a := 0.45 + i * 0.75
				var z := h * (0.25 + 0.25 * j)
				var wp := proj(c + Vector2(cos(a), sin(a)) * rad * 0.97, z)
				draw_rect(Rect2(wp - Vector2(3, 4) * _dz, Vector2(6, 8) * _dz), Color(1.0, 0.84, 0.5, 0.9))
		_cone(c, rad * 1.12, h, h + rad * 1.5, roof)
		return
	var a0 := proj(r.position, 0)
	var b0 := proj(Vector2(r.end.x, r.position.y), 0)
	var c0 := proj(r.end, 0)
	var d0 := proj(Vector2(r.position.x, r.end.y), 0)
	var ah := proj(r.position, h)
	var bh := proj(Vector2(r.end.x, r.position.y), h)
	var ch := proj(r.end, h)
	var dh := proj(Vector2(r.position.x, r.end.y), h)
	var right_side := (ah.x + ch.x) * 0.5 < _c.x
	if right_side:
		_poly(PackedVector2Array([b0, c0, ch, bh]), _shade(wall, 0.55))
		_windows(c0, b0, bh, ch, 2, 2, sd >> 3)
	else:
		_poly(PackedVector2Array([a0, d0, dh, ah]), _shade(wall, 0.92))
		_windows(a0, d0, dh, ah, 2, 2, sd >> 5)
	_poly(PackedVector2Array([d0, c0, ch, dh]), _shade(wall, 0.75))
	_windows(d0, c0, ch, dh, maxi(2, int(r.size.x / 34.0)), 2 if kind == "house" else 3, sd)
	# door
	var dm := _quad_lerp(dh, ch, c0, d0, 0.5, 1.0)
	var dw := 7.0 * _dz * _s(0.0)
	draw_rect(Rect2(dm + Vector2(-dw, -dw * 2.4), Vector2(dw * 2.0, dw * 2.4)), Color("2a1f3a"))
	if kind == "house":
		var rh := minf(r.size.x, r.size.y) * 0.55
		if r.size.x >= r.size.y:
			var my := r.get_center().y
			var ra := proj(Vector2(r.position.x - 4, my), h + rh)
			var rb := proj(Vector2(r.end.x + 4, my), h + rh)
			var ea := proj(Vector2(r.position.x - 4, r.position.y - 4), h)
			var eb := proj(Vector2(r.end.x + 4, r.position.y - 4), h)
			var ec := proj(Vector2(r.end.x + 4, r.end.y + 4), h)
			var ed := proj(Vector2(r.position.x - 4, r.end.y + 4), h)
			_poly(PackedVector2Array([ea, eb, rb, ra]), _shade(roof, 0.7))
			if right_side:
				_poly(PackedVector2Array([bh, ch, proj(Vector2(r.end.x, my), h + rh)]), _shade(wall, 0.5))
			else:
				_poly(PackedVector2Array([ah, dh, proj(Vector2(r.position.x, my), h + rh)]), _shade(wall, 0.85))
			_poly(PackedVector2Array([ra, rb, ec, ed]), _shade(roof, 1.0))
			draw_line(ra, rb, roof.lightened(0.35), 2.0)
			for k in 3:
				var t := (k + 1) / 4.0
				draw_line(ra.lerp(ed, t), rb.lerp(ec, t), _shade(roof, 0.8), 1.0)
		else:
			var mx := r.get_center().x
			var ra := proj(Vector2(mx, r.position.y - 4), h + rh)
			var rb := proj(Vector2(mx, r.end.y + 4), h + rh)
			var ea := proj(Vector2(r.position.x - 4, r.position.y - 4), h)
			var eb := proj(Vector2(r.end.x + 4, r.position.y - 4), h)
			var ec := proj(Vector2(r.end.x + 4, r.end.y + 4), h)
			var ed := proj(Vector2(r.position.x - 4, r.end.y + 4), h)
			_poly(PackedVector2Array([ea, ra, rb, ed]), _shade(roof, 1.0))
			_poly(PackedVector2Array([ra, eb, ec, rb]), _shade(roof, 0.65))
			_poly(PackedVector2Array([dh, ch, proj(Vector2(mx, r.end.y), h + rh)]), _shade(wall, 0.7))
			draw_line(ra, rb, roof.lightened(0.35), 2.0)
		# chimney
		if sd & 1:
			var cp := Vector2(r.position.x + r.size.x * 0.75, r.position.y + r.size.y * 0.3)
			_box(Rect2(cp, Vector2(10, 10)), h + rh * 0.4, h + rh * 0.95, Color("5a4a5a"))
	else:
		# hall: flat roof with a parapet and a little dome / garden
		var top := PackedVector2Array([ah, bh, ch, dh])
		_poly(top, _shade(roof, 0.85))
		var inset := PackedVector2Array([proj(r.position + Vector2(6, 6), h), proj(Vector2(r.end.x - 6, r.position.y + 6), h), proj(r.end - Vector2(6, 6), h), proj(Vector2(r.position.x + 6, r.end.y - 6), h)])
		_poly(inset, _shade(roof, 0.65))
		draw_polyline(PackedVector2Array([ah, bh, ch, dh, ah]), roof.lightened(0.3), 1.5)
		var cc := r.get_center()
		if sd & 2:
			_cyl(cc, minf(r.size.x, r.size.y) * 0.22, h, minf(r.size.x, r.size.y) * 0.22, h + 10.0, Color("d8d0e8"))
			_dome(cc, minf(r.size.x, r.size.y) * 0.22, h + 10.0, roof.lightened(0.25))
		else:
			for k in 4:
				var tp := cc + Vector2(cos(k * 1.7 + sd), sin(k * 1.7 + sd)) * minf(r.size.x, r.size.y) * 0.25
				var q := proj(tp, h + 8.0)
				var rr := 7.0 * _dz * _s(h)
				draw_circle(q, rr, Color("2f7a5a"))
				draw_circle(q - Vector2(rr, rr) * 0.3, rr * 0.55, Color("5bd16b"))

func _box(r: Rect2, z0: float, z1: float, col: Color) -> void:
	var d0 := proj(Vector2(r.position.x, r.end.y), z0)
	var c0 := proj(r.end, z0)
	var dh := proj(Vector2(r.position.x, r.end.y), z1)
	var ch := proj(r.end, z1)
	_poly(PackedVector2Array([d0, c0, ch, dh]), _shade(col, 0.75))
	_poly(PackedVector2Array([proj(r.position, z1), proj(Vector2(r.end.x, r.position.y), z1), ch, dh]), col)

## A (tapered) cylinder from z0 to z1, lit from the top-left; draws only the front half.
func _cyl(c: Vector2, r0: float, z0: float, r1: float, z1: float, col: Color) -> void:
	var seg := 12
	for i in seg:
		var a0 := -0.15 + (PI + 0.3) * i / seg
		var a1 := -0.15 + (PI + 0.3) * (i + 1) / seg
		var n0 := Vector2(cos(a0), sin(a0))
		var n1 := Vector2(cos(a1), sin(a1))
		var lit := 0.5 + 0.5 * maxf(0.0, ((n0 + n1) * 0.5).normalized().dot(Vector2(-0.8, 0.6)))
		_poly(PackedVector2Array([proj(c + n0 * r0, z0), proj(c + n1 * r0, z0), proj(c + n1 * r1, z1), proj(c + n0 * r1, z1)]), _shade(col, lit))
	_ground_ellipse(c, r1, z1, col.lightened(0.12))

func _cone(c: Vector2, r: float, z0: float, z1: float, col: Color) -> void:
	var tip := proj(c, z1)
	var seg := 12
	_ground_ellipse(c, r, z0, _shade(col, 0.5))
	for i in seg:
		var a0 := -0.15 + (PI + 0.3) * i / seg
		var a1 := -0.15 + (PI + 0.3) * (i + 1) / seg
		var n := Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5))
		var lit := 0.55 + 0.45 * maxf(0.0, n.dot(Vector2(-0.8, 0.6)))
		_poly(PackedVector2Array([proj(c + Vector2(cos(a0), sin(a0)) * r, z0), proj(c + Vector2(cos(a1), sin(a1)) * r, z0), tip]), _shade(col, lit))

func _dome(c: Vector2, r: float, z0: float, col: Color) -> void:
	for k in 4:
		var t0 := k / 4.0
		var t1 := (k + 1) / 4.0
		_cyl(c, r * cos(t0 * PI * 0.5), z0 + r * sin(t0 * PI * 0.5), r * cos(t1 * PI * 0.5), z0 + r * sin(t1 * PI * 0.5), col)

func _draw_tree(t: Dictionary) -> void:
	var p: Vector2 = t["p"]
	var s: float = t["s"]
	var q := proj(p, 0.0)
	if q.x < -60 or q.x > size.x + 60 or q.y < -120 or q.y > size.y + 60:
		return
	var sway := sin(_t * 1.3 + p.x * 0.01) * 2.0
	draw_line(q, proj(p, 26.0 * s), Color("5a3f3a"), 5.0 * _dz * _s(0.0))
	var cols: Array = TREE_COLS[int(t["v"]) % TREE_COLS.size()]
	for k in 3:
		var z := (26.0 + 14.0 * k) * s
		var rr := (24.0 - 6.0 * k) * s * _dz * _s(z)
		var c := proj(p + Vector2(sway * k, 0), z)
		draw_circle(c + Vector2(rr * 0.15, rr * 0.2), rr, cols[0])
		draw_circle(c - Vector2(rr * 0.12, rr * 0.12), rr * 0.82, cols[1])
		draw_circle(c - Vector2(rr * 0.35, rr * 0.4), rr * 0.36, cols[2])

func _draw_lamp(l: Dictionary) -> void:
	var p: Vector2 = l["p"]
	var q := proj(p, 0.0)
	if q.x < -40 or q.x > size.x + 40 or q.y < -100 or q.y > size.y + 40:
		return
	var top := proj(p, 44.0)
	draw_line(q, top, Color("3a3150"), 3.0 * _dz)
	var gl := 0.7 + 0.3 * sin(_t * 2.0 + float(l["ph"]))
	draw_circle(top, 14.0 * _dz * _s(44.0), Color(1.0, 0.85, 0.5, 0.18 * gl))
	draw_circle(top, 5.0 * _dz * _s(44.0), Color(1.0, 0.9, 0.6, 0.95))

func _draw_lighthouse(f: Font) -> void:
	var c: Vector2 = sh.CENTER
	if not _visible_world(Rect2(c - Vector2(140, 140), Vector2(280, 280)), 200.0):
		return
	_cyl(c, 128.0, 0.0, 122.0, 22.0, Color("8a82b0"))                        # stone platform
	_ground_ellipse(c, 122.0, 22.0, Color("6e6698"))
	_ring(c, 100.0, 22.0, Color("c4a05c"), 2.0)
	var bands := 5
	for i in bands:
		var z0 := 22.0 + 128.0 * i / bands
		var z1 := 22.0 + 128.0 * (i + 1) / bands
		var r0 := lerpf(70.0, 48.0, float(i) / bands)
		var r1 := lerpf(70.0, 48.0, float(i + 1) / bands)
		_cyl(c, r0, z0, r1, z1, Color("f1ecf8") if i % 2 == 0 else Color("6a7fd0"))
	_cyl(c, 62.0, 150.0, 62.0, 156.0, Color("3a3260"))                       # gallery
	_ring(c, 62.0, 162.0, Color("c4a05c"), 2.0)
	var glow := 0.75 + 0.25 * sin(_t * 3.0)
	_cyl(c, 40.0, 156.0, 40.0, 182.0, Color(1.0, 0.86 * glow + 0.1, 0.45, 1.0))  # lantern room
	draw_circle(proj(c, 170.0), 70.0 * _dz * _s(170.0), Color(1.0, 0.85, 0.45, 0.16 * glow))
	_cone(c, 46.0, 182.0, 206.0, Color("2a3f8a"))
	var tip := proj(c, 206.0)
	draw_circle(tip, 5.0 * _dz, Color("ffd166"))

## Two sweeping beams from the Lighthouse lantern (drawn above the city, below the flier).
func _draw_beam() -> void:
	var c: Vector2 = sh.CENTER
	var a := _t * 0.55
	for k in 2:
		var d := Vector2(cos(a + PI * k), sin(a + PI * k))
		var n := d.orthogonal()
		var o := proj(c, 170.0)
		var far := c + d * 1100.0
		var p1 := proj(far + n * 170.0, 170.0)
		var p2 := proj(far - n * 170.0, 170.0)
		draw_polygon(PackedVector2Array([o, p1, p2]), PackedColorArray([Color(1.0, 0.9, 0.6, 0.22), Color(1.0, 0.9, 0.6, 0.0), Color(1.0, 0.9, 0.6, 0.0)]))

func _draw_clouds() -> void:
	for c in _clouds:
		var cp: Vector2 = c["pos"]
		var r: float = c["r"]
		var q := proj(cp, CLOUD_Z)
		if q.x < -300 or q.x > size.x + 300 or q.y < -300 or q.y > size.y + 300:
			continue
		_ground_ellipse(cp + Vector2(40, 30), r * 0.9, 0.0, Color(0, 0, 0, 0.1))
		for k in 4:
			var off := Vector2(cos(k * 1.7 + r), sin(k * 1.7 + r)) * r * 0.42
			_ground_ellipse(cp + off, r * (0.62 - k * 0.07), CLOUD_Z, Color(0.78, 0.74, 0.98, 0.11))
		_ground_ellipse(cp + Vector2(-0.2, -0.25) * r, r * 0.38, CLOUD_Z + 6.0, Color(1, 1, 1, 0.08))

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
	# Depth: a dark silhouette offset behind the sprite reads as body thickness.
	var sil := PixelArt.tex(String(info["sprite"]), "flash")
	var dep := Vector2(7.0, 4.0) * _dz
	var dcol := Color(0.08, 0.05, 0.18, 0.85 if g["id"] != "yesterday" else 0.35)
	_tex_quad(sil, head + dep, feet + dep * 0.4, wt, wb, dcol)
	_tex_quad(sil, head + dep * 0.5, feet + dep * 0.2, wt, wb, Color(0.22, 0.16, 0.4, dcol.a))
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
		# A dream core: a glowing star orb (iron cores are a faceted grey-blue gem).
		draw_circle(wp + Vector2(3, 4) * _dz, wr, Color(0, 0, 0, 0.35))
		var core_a := Color("2a2056") if active else Color("3a3448")
		draw_circle(wp, wr, core_a)
		draw_circle(wp, wr * 0.86, Color(ring, 0.28 + 0.2 * pulse) if active else Color(0.4, 0.38, 0.45, 0.4))
		var spin := _t * 1.6 + float(p["ox"]) * 0.05
		var sr := wr * (0.78 + 0.08 * pulse)
		if p["armored"]:
			_poly(_star_pts(wp, sr, sr * 0.78, 6, spin), Color("c8d8f0") if active else Color("6a7488"))
			_poly(_star_pts(wp - Vector2(2, 2) * _dz, sr * 0.55, sr * 0.42, 6, spin), Color("eef4ff") if active else Color("7a8498"))
		else:
			_poly(_star_pts(wp + Vector2(1.5, 2) * _dz, sr, sr * 0.45, 5, spin), Color("c07a1e") if active else Color("5a5248"))
			_poly(_star_pts(wp, sr, sr * 0.45, 5, spin), Color("ffd166") if active else Color("8a8070"))
			_poly(_star_pts(wp - Vector2(1.5, 2) * _dz, sr * 0.5, sr * 0.24, 5, spin), Color("fff6d6") if active else Color("9a9080"))
		draw_circle(wp + Vector2(-wr * 0.42, -wr * 0.48), wr * 0.16, Color(1, 1, 1, 0.75))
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

func _star_pts(c: Vector2, r1: float, r2: float, n: int, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var r := r1 if i % 2 == 0 else r2
		var a := rot - PI * 0.5 + i * PI / n
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts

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

func _draw_shards() -> void:
	for sd in sh.shards:
		var sp: Vector2 = sd["pos"]
		var life := float(sd["life"])
		if life < 2.0 and fmod(_t, 0.25) < 0.1:
			continue
		var bob := sin(_t * 5.0 + sp.x) * 8.0
		_ground_ellipse(sp, 10.0, 0.0, Color(0, 0, 0, 0.3))
		var q := proj(sp, FZ - 30.0 + bob)
		var light: bool = sd["kind"] == "light"
		var c1 := Color("5bd16b") if light else Color("ffd166")
		var c2 := Color("d8ffe0") if light else Color("fff6d6")
		var r := 13.0 * _dz
		draw_circle(q, r * 1.9, Color(c1, 0.22))
		_poly(_star_pts(q, r, r * 0.45, 4 if light else 5, _t * 3.0), c1)
		_poly(_star_pts(q - Vector2(1, 1) * _dz, r * 0.5, r * 0.22, 4 if light else 5, _t * 3.0), c2)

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
	draw_string(f, gc + Vector2(-60, 8), "THREAD" if en else "月光絲", HORIZONTAL_ALIGNMENT_CENTER, 120, 22, Color(1, 1, 1, 0.95 if reach or sh.hook >= 0 else 0.45))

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
