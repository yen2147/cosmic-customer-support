extends Control
## The swing arena: camera, world drawing and touch input for one shift (pure _draw).
## Touch/click DOWN = fire rope at that point (and hold to reel), UP = let go.
##
## Look: "2.5D" — the play plane is flat 2D, but the scene is staged with one-point perspective:
## a vanishing point at the screen centre drives extruded building sides, a receding floor grid
## and sprite thickness; three parallax city layers sit in fog; a dark foreground layer slides
## past faster than the world. Hit feel: slash streaks, shockwave rings, shards, directional
## camera shake, zoom punch and speed lines (hit-stop / slow-mo live in the screen).

const UI = preload("res://src/ui/ui.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Loc = preload("res://src/data/loc.gd")
const Desk = preload("res://src/data/desk.gd")

signal pressed_at(world: Vector2)
signal released

const VIEW_H := 830.0
const MINIMAP_H := 26.0
const DEPTH_K := 0.075          # how far "back" faces recede toward the vanishing point

var sh = null
var zoom := 1.0
var cam := Vector2.ZERO
var _t := 0.0
var _trail: Array = []          # [pos, fast(bool)]
var _misses: Array = []         # [pos, t]
var _ghosts: Array = []         # {tex, x, h, t, good, dir}
var _sparks: Array = []         # {pos, vel, t, col, sz, rot}
var _slashes: Array = []        # {a, b, t, max, w, col}
var _rings: Array = []          # {pos, t, max, r, col}
var _flash := {}                # giant uid -> t
var _hook_flash := 0.0
var _hurt_flash := 0.0
var _shake := 0.0
var _shake_dir := Vector2.ZERO
var _shake_off := Vector2.ZERO
var _kick := 0.0
var _layers: Array = []         # [ {k, col, win, rects:[Rect2]} ] far → near
var _fg: Array = []             # foreground pillars x positions
var _cam_ready := false
var highlight_world := Vector2(-1, -1)   # tutorial: pulse a ring here
# Per-draw transform (zoom punch around the screen centre + shake).
var _dz := 1.0
var _do := Vector2.ZERO
var _vp := Vector2.ZERO          # vanishing point, world coords

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for spec in [[0.22, Color("191433"), 0.06, 160.0, 420.0], [0.45, Color("221a43"), 0.12, 120.0, 360.0], [0.7, Color("2c2253"), 0.22, 90.0, 300.0]]:
		var rects := []
		var x := -300.0
		while x < 2600.0:
			var w := r.randf_range(60, 150)
			rects.append(Rect2(x, 0, w, r.randf_range(float(spec[3]), float(spec[4]))))
			x += w + r.randf_range(6, 40)
		_layers.append({"k": spec[0], "col": spec[1], "win": spec[2], "rects": rects})
	var fx := 0.0
	while fx < 3200.0:
		_fg.append(fx)
		fx += r.randf_range(520, 900)

# ---------------------------------------------------------------- coordinates

func view_size() -> Vector2:
	return size / zoom

func to_world(local: Vector2) -> Vector2:
	if _cam_ready and _dz > 0.0:
		return (local - _do) / _dz   # matches what is drawn (zoom punch + shake included)
	return local / zoom + cam

func world_to_global(w: Vector2) -> Vector2:
	return global_position + (w - cam) * zoom

func _update_camera(delta: float, snap: bool) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	zoom = maxf(size.y / VIEW_H, size.x / sh.W)
	var vs := view_size()
	# Look toward the nearest giant so threats are on screen, but keep the player in view.
	var focus: float = sh.pos.x + sh.vel.x * 0.2
	var best := 1e9
	for g in sh.giants:
		var dx: float = float(g["x"]) - sh.pos.x
		if absf(dx) < absf(best) and absf(dx) < 1000.0:
			best = dx
	if best < 1e8:
		focus = sh.pos.x + clampf(best * 0.5, -vs.x * 0.3, vs.x * 0.3)
	var tx: float = focus - vs.x * 0.5
	tx = clampf(tx, sh.pos.x - vs.x * 0.85, sh.pos.x - vs.x * 0.15)
	tx = clampf(tx, 0.0, maxf(0.0, sh.W - vs.x))
	var ty: float = clampf(sh.pos.y - vs.y * 0.5, 0.0, maxf(0.0, VIEW_H - vs.y))
	if snap or not _cam_ready:
		cam = Vector2(tx, ty)
		_cam_ready = true
	else:
		var k := 1.0 - exp(-6.0 * delta)
		cam = cam.lerp(Vector2(tx, ty), k)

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
	_rings.append({"pos": at, "t": 0.35, "max": 0.35, "r": 120.0 if killed else 80.0, "col": col})
	var n := 18 if killed else 10
	for i in n:
		var a := d.angle() + randf_range(-1.1, 1.1) if i % 2 == 0 else randf() * TAU
		_sparks.append({"pos": at, "vel": Vector2(cos(a), sin(a)) * randf_range(200, 620), "t": 0.6, "col": UI.C_GOLD if not crit else UI.C_GLITCH, "sz": randf_range(5, 11), "rot": randf() * TAU})
	if killed:
		for i in 6:
			var a2 := randf() * TAU
			_sparks.append({"pos": at, "vel": Vector2(cos(a2), sin(a2)) * randf_range(120, 300) + Vector2(0, -200), "t": 0.9, "col": Color("fdf8ea"), "sz": randf_range(10, 16), "rot": randf() * TAU})
	punch(12.0 if crit else 7.0, d, 0.08 if crit else 0.045)

func on_miss(at: Vector2) -> void:
	_misses.append([at, 0.6])

func on_hook() -> void:
	_hook_flash = 0.25

func on_hurt() -> void:
	_hurt_flash = 0.45
	punch(16.0)

func on_resolve(id: String, x: float, h: float, good: bool) -> void:
	var info: Dictionary = Desk.CUSTOMERS.get(id, Desk.CUSTOMERS["monday_clone"])
	var dir := 1.0 if sh == null or sh.pos.x < x else -1.0
	_ghosts.append({"tex": PixelArt.tex(String(info["sprite"])), "x": x, "h": h, "t": 1.0, "good": good, "dir": dir})
	if sh != null:
		var g := Vector2(x, sh.GROUND)
		for i in 22:
			var a := PI + randf() * PI
			_sparks.append({"pos": g + Vector2(randf_range(-h * 0.3, h * 0.3), 0), "vel": Vector2(cos(a) * randf_range(80, 340), sin(a) * randf_range(60, 260)), "t": 0.9, "col": Color("8a7fb0"), "sz": randf_range(8, 18), "rot": 0.0})
		_rings.append({"pos": g, "t": 0.5, "max": 0.5, "r": h * 0.7, "col": UI.C_GOLD if good else UI.C_HP})
	punch(18.0 if good else 22.0, Vector2.ZERO, 0.1 if good else 0.0)

func flash_giant(uid: int) -> void:
	_flash[uid] = 0.3

# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if sh == null:
		return
	_t += delta
	_update_camera(delta, false)
	var fast: bool = sh.speed() >= sh.slash_speed()
	_trail.append([sh.pos, fast])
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
		s["vel"] = Vector2(s["vel"]) * (1.0 - 3.0 * delta) + Vector2(0, 900) * delta
		s["rot"] = float(s["rot"]) + delta * 9.0
		if float(s["t"]) <= 0.0:
			_sparks.erase(s)
	for sl in _slashes.duplicate():
		sl["t"] = float(sl["t"]) - delta
		if float(sl["t"]) <= 0.0:
			_slashes.erase(sl)
	for rg in _rings.duplicate():
		rg["t"] = float(rg["t"]) - delta
		if float(rg["t"]) <= 0.0:
			_rings.erase(rg)
	for k in _flash.keys():
		_flash[k] = float(_flash[k]) - delta
		if float(_flash[k]) <= 0.0:
			_flash.erase(k)
	_hook_flash = maxf(0.0, _hook_flash - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	# Shake: directional kick first, then random rattle, decaying fast.
	_shake = maxf(0.0, _shake - delta * 60.0)
	if _shake > 0.0:
		var rnd := Vector2(randf_range(-1, 1), randf_range(-1, 1))
		_shake_off = (_shake_dir * 0.7 + rnd * 0.6) * _shake
	else:
		_shake_off = Vector2.ZERO
	_kick = maxf(0.0, _kick - delta * 0.6)
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			pressed_at.emit(to_world(ev.position))
		else:
			released.emit()
		accept_event()

# ---------------------------------------------------------------- drawing helpers

func _world_xf() -> void:
	draw_set_transform(_do, 0.0, Vector2(_dz, _dz))

## Point pulled toward the vanishing point: where a "back" corner sits.
func _back(p: Vector2, k: float = DEPTH_K) -> Vector2:
	return p + (_vp - p) * k

## Extruded box (world coords): side + top faces toward the vanishing point, then the front.
func _box(r: Rect2, front: Color, side: Color, top: Color, k: float = DEPTH_K) -> void:
	var tl := r.position
	var tr := Vector2(r.end.x, r.position.y)
	var br := r.end
	var bl := Vector2(r.position.x, r.end.y)
	if r.end.x < _vp.x:
		draw_colored_polygon(PackedVector2Array([tr, _back(tr, k), _back(br, k), br]), side)
	elif r.position.x > _vp.x:
		draw_colored_polygon(PackedVector2Array([tl, _back(tl, k), _back(bl, k), bl]), side)
	if r.position.y > _vp.y:
		draw_colored_polygon(PackedVector2Array([tl, tr, _back(tr, k), _back(tl, k)]), top)
	draw_rect(r, front)

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if sh == null:
		return
	_update_camera(0.0, not _cam_ready)
	var f: Font = UI.font()
	_dz = zoom * (1.0 + _kick)
	var cv := cam + _shake_off
	_do = -cv * _dz + size * 0.5 * (1.0 - _dz / zoom)
	_vp = (size * Vector2(0.5, 0.42) - _do) / _dz
	_draw_sky()
	_draw_layers()
	_world_xf()
	_draw_floor()
	_draw_base(f)
	_draw_anchor_cables()
	for gh in _ghosts:
		_draw_ghost(gh)
	for g in sh.giants:
		_draw_shadow(Vector2(float(g["x"]), sh.GROUND), float(g["h"]) * 0.32, 0.45)
	_draw_shadow(Vector2(sh.pos.x, sh.GROUND), 26.0 * clampf(1.0 - (sh.GROUND - sh.pos.y) / 700.0, 0.3, 1.0), 0.5 * clampf(1.0 - (sh.GROUND - sh.pos.y) / 800.0, 0.15, 1.0))
	for g in sh.giants:
		_draw_giant(f, g)
	_draw_anchors()
	for s in sh.shots:
		_draw_shadow(Vector2(Vector2(s["pos"]).x, sh.GROUND), 12.0, 0.3)
		draw_circle(Vector2(s["pos"]), 15.0, Color("f4f1e8"))
		draw_circle(Vector2(s["pos"]) + Vector2(-4, -4), 5.0, Color.WHITE)
		draw_arc(Vector2(s["pos"]), 15.0, 0, TAU, 16, UI.C_EDGE, 3.0)
	_draw_player(f)
	_draw_fx()
	if highlight_world.x >= 0.0:
		var rr := 34.0 + 8.0 * sin(_t * 6.0)
		draw_arc(highlight_world, rr, 0, TAU, 32, UI.C_GOLD, 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_foreground()
	_draw_speed_lines()
	_draw_vignette()
	_draw_minimap(f)

func _draw_sky() -> void:
	var top_c := Color("080716")
	var mid_c := Color("1d1442")
	var bot_c := Color("4a2a6e")
	var hy := size.y * 0.62
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, hy), Vector2(0, hy)]),
		PackedColorArray([top_c, top_c, mid_c, mid_c]))
	draw_polygon(PackedVector2Array([Vector2(0, hy), Vector2(size.x, hy), size, Vector2(0, size.y)]),
		PackedColorArray([mid_c, mid_c, bot_c, bot_c]))
	# Moon with halo (very slow parallax).
	var mc := Vector2(size.x * 0.78 - cam.x * zoom * 0.03, size.y * 0.16)
	for i in 3:
		draw_circle(mc, (44.0 - i * 9.0) * zoom, Color(0.75, 0.7, 1.0, 0.04 + i * 0.025))
	draw_circle(mc, 18.0 * zoom, Color("d8cdf0"))
	draw_circle(mc + Vector2(6, -4) * zoom, 15.0 * zoom, Color("b9abdc"))
	for i in 46:
		var sx := fposmod(i * 137.0 - cam.x * zoom * 0.06, size.x)
		var sy := fposmod(i * 71.0, size.y * 0.5)
		draw_rect(Rect2(sx, sy, 2, 2), Color(1, 1, 1, 0.2 + 0.2 * sin(_t * 2.0 + i)))

func _draw_layers() -> void:
	var gy: float = _do.y + sh.GROUND * _dz
	var li := 0
	for L in _layers:
		var k: float = L["k"]
		var col: Color = L["col"]
		var horizon: float = lerpf(size.y * 0.42, gy, 0.35 + 0.45 * k)
		var sc: float = zoom * (0.55 + 0.45 * k)
		for r in L["rects"]:
			var rx: float = (r.position.x - cam.x * k) * sc + size.x * 0.5 * (1.0 - k) * 0.4
			var rw: float = r.size.x * sc
			if rx > size.x or rx + rw < 0.0:
				continue
			var rh: float = r.size.y * sc
			var rr := Rect2(rx, horizon - rh, rw, rh)
			draw_rect(rr, col)
			# A lit edge on the side facing the screen centre sells the volume.
			var side_w := maxf(2.0, rw * 0.12 * k)
			if rx + rw * 0.5 < size.x * 0.5:
				draw_rect(Rect2(rx + rw - side_w, rr.position.y, side_w, rh), col.darkened(0.35))
			else:
				draw_rect(Rect2(rx, rr.position.y, side_w, rh), col.darkened(0.35))
			# Windows.
			var wcount := int(rh / (18.0 * sc / zoom))
			var seed_i := int(r.position.x) * 7 + li
			for wy in mini(wcount, 14):
				for wx in 3:
					if ((seed_i + wy * 13 + wx * 5) % 7) < 2:
						var wr := Rect2(rx + rw * (0.18 + wx * 0.27), rr.position.y + 10.0 * sc / zoom + wy * 18.0 * sc / zoom, maxf(2.0, rw * 0.12), maxf(2.0, 7.0 * sc / zoom))
						draw_rect(wr, Color(1.0, 0.82, 0.45, float(L["win"]) * (0.7 + 0.3 * sin(_t * 0.7 + seed_i + wy))))
		# Fog band in front of each layer: deeper = mistier.
		var fog := Color(0.3, 0.2, 0.5, 0.16 - 0.04 * li)
		draw_polygon(PackedVector2Array([Vector2(0, horizon - 120.0 * zoom), Vector2(size.x, horizon - 120.0 * zoom), Vector2(size.x, horizon), Vector2(0, horizon)]),
			PackedColorArray([Color(fog, 0.0), Color(fog, 0.0), fog, fog]))
		li += 1

func _draw_floor() -> void:
	var G: float = sh.GROUND
	var bottom := G + 260.0
	draw_polygon(PackedVector2Array([Vector2(-200, G), Vector2(sh.W + 200, G), Vector2(sh.W + 200, bottom), Vector2(-200, bottom)]),
		PackedColorArray([Color("3a3058"), Color("3a3058"), Color("17122a"), Color("17122a")]))
	# Receding grid: lines from the near edge toward the vanishing point, cut at the ground line.
	var near_y := bottom
	var x0 := floorf((cam.x - 600.0) / 110.0) * 110.0
	var x := x0
	while x < cam.x + view_size().x + 600.0:
		var pnear := Vector2(x, near_y)
		var t := (G - near_y) / minf(-1.0, (_vp.y - near_y))
		var pfar := pnear + (_vp - pnear) * clampf(t, 0.0, 1.0)
		draw_line(pfar, pnear, Color("5a4b8a", 0.35), 2.0)
		x += 110.0
	# Horizontal stripes, spaced wider toward the viewer.
	var yy := G + 8.0
	var gap := 10.0
	while yy < bottom:
		draw_line(Vector2(-200, yy), Vector2(sh.W + 200, yy), Color("5a4b8a", 0.25), 2.0)
		yy += gap
		gap *= 1.55
	draw_rect(Rect2(-200, G - 2, sh.W + 400, 6), Color("8a7bd0"))

func _draw_base(f: Font) -> void:
	var top := 360.0
	var r := Rect2(0, top, sh.BASE_X, sh.GROUND - top)
	_box(r, Color("3a5f8a"), Color("223a5a"), Color("4f7aa8"), 0.12)
	draw_rect(Rect2(0, top, sh.BASE_X, 16), Color("5ee3ff").darkened(0.3))
	for yy in range(int(top) + 40, int(sh.GROUND) - 40, 56):
		for xx in [16, 64, 108]:
			var lit: bool = (int(_t * 0.7) + int(xx) + yy) % 5 != 0
			draw_rect(Rect2(xx, yy, 26, 30), Color("ffd166", 0.75 if lit else 0.25))
			if lit:
				draw_rect(Rect2(xx - 4, yy - 4, 34, 38), Color("ffd166", 0.08))
	draw_rect(r, UI.C_EDGE, false, 4.0)
	var en := Loc.lang == "en"
	var label := "SUPPORT" if en else "客服中心"
	draw_rect(Rect2(6, top - 40, sh.BASE_X - 12, 32), Color("1a1424"))
	draw_rect(Rect2(6, top - 40, sh.BASE_X - 12, 32), Color(UI.C_ACCENT, 0.6 + 0.3 * sin(_t * 3.0)), false, 2.0)
	draw_string(f, Vector2(6, top - 16), label, HORIZONTAL_ALIGNMENT_CENTER, sh.BASE_X - 12, 20, UI.C_ACCENT)

func _draw_anchor_cables() -> void:
	for p in sh.anchors_static:
		draw_line(Vector2(p.x, -40), p - Vector2(0, 12), Color("4a3f6a"), 2.0)
		# Soft lamp light cone toward the ground.
		var c := Color(1.0, 0.9, 0.6, 0.05)
		draw_polygon(PackedVector2Array([p, p + Vector2(-90, 260), p + Vector2(90, 260)]),
			PackedColorArray([Color(c, 0.12), Color(c, 0.0), Color(c, 0.0)]))

func _draw_shadow(at: Vector2, rx: float, a: float) -> void:
	_ellipse(at + Vector2(0, 4), rx, rx * 0.22, Color(0, 0, 0, a))

func _draw_anchors() -> void:
	var rr: float = sh.rope_range()
	for a in sh.anchor_list():
		var p: Vector2 = a["pos"]
		var near: bool = p.distance_to(sh.pos) <= rr
		var giant := int(a["giant"]) >= 0
		var hooked := int(a["id"]) == int(sh.hook)
		var col := UI.C_ACCENT if near else Color("6a6290")
		var rad := 12.0 if giant else 17.0
		if hooked:
			col = UI.C_GOLD
			rad += 8.0 * _hook_flash / 0.25
		if not giant:
			# Lamp housing with depth.
			_box(Rect2(p - Vector2(12, 20), Vector2(24, 10)), Color("6a6290"), Color("443d66"), Color("8a82b8"), 0.05)
		if near and not hooked:
			# Big soft touch halo: shows the lamp is grabbable from far around it.
			draw_circle(p, rad + 14.0 + 3.0 * sin(_t * 5.0), Color(UI.C_ACCENT, 0.12))
			draw_circle(p, rad + 6.0, Color(UI.C_ACCENT, 0.18))
		draw_circle(p, rad, Color("1a1430", 0.7))
		draw_arc(p, rad, 0, TAU, 24, col, 5.0 if near else 3.0)
		draw_circle(p, 5.0, col)

func _draw_ghost(gh: Dictionary) -> void:
	var tex: Texture2D = gh["tex"]
	var k := float(gh["t"])
	var h := float(gh["h"])
	var ts := tex.get_size()
	var w := ts.x * h / ts.y
	var gx := float(gh["x"])
	if gh["good"]:
		# Topple over away from the player, sinking and fading.
		var ang := (1.0 - k) * (1.0 - k) * 1.5 * float(gh["dir"])
		var base := Vector2(gx, sh.GROUND + (1.0 - k) * 60.0)
		draw_set_transform(_do + base * _dz, ang, Vector2(_dz, _dz))
		draw_texture_rect(tex, Rect2(-w * 0.5, -h, w, h), false, Color(1, 1, 1, clampf(k * 1.4, 0.0, 1.0)))
		_world_xf()
	else:
		var y: float = sh.GROUND - h * (0.4 + 0.6 * k)
		draw_texture_rect(tex, Rect2(gx - w * 0.5 * (0.4 + 0.6 * k), y, w * (0.4 + 0.6 * k), h * (0.4 + 0.6 * k)), false, Color(1, 0.4, 0.4, k))

func _draw_giant(f: Font, g: Dictionary) -> void:
	var info: Dictionary = Desk.CUSTOMERS[g["id"]]
	var hit := _flash.has(int(g["uid"]))
	var tex := PixelArt.tex(String(info["sprite"]), "ghost" if g["id"] == "yesterday" else ("flash" if hit else ""))
	var ts := tex.get_size()
	var h := float(g["h"])
	var w := ts.x * h / ts.y
	var bob := absf(sin(float(g["age"]) * 3.2)) * 6.0 if not sh.rules.has("freeze") else 0.0
	var x := float(g["x"])
	var col := Color.WHITE
	var tele := float(g["tele"])
	if tele > 0.0:
		col = Color(1, 0.55 + 0.45 * absf(sin(_t * 14.0)), 0.55 + 0.45 * absf(sin(_t * 14.0)))
	if sh.rules.has("freeze"):
		col = Color(0.6, 0.85, 1.0)
	# Hit reaction: squash + recoil away from the player.
	var sq := 0.0
	if hit:
		sq = float(_flash[int(g["uid"])]) / 0.3
	var rw := w * (1.0 + 0.08 * sq)
	var rh := h * (1.0 - 0.06 * sq)
	var recoil := (1.0 if sh.pos.x < x else -1.0) * 14.0 * sq
	var rect := Rect2(x - rw * 0.5 + recoil, sh.GROUND - rh - bob, rw, rh)
	# Thickness: a dark copy pushed toward the vanishing point.
	var back := _back(rect.get_center(), 0.035) - rect.get_center()
	draw_texture_rect(tex, Rect2(rect.position + back, rect.size), false, Color(0.12, 0.08, 0.22, 0.85))
	draw_texture_rect(tex, rect, false, col)
	# Swat warning zone.
	if tele > 0.0:
		var zc := Vector2(x, sh.GROUND) + Vector2(g["zone"])
		var zr := float(g["zone_r"])
		var k := 1.0 - tele / maxf(0.01, float(g["tele_max"]))
		draw_circle(zc, zr, Color(UI.C_HP, 0.12 + 0.25 * k))
		draw_circle(zc, zr * k, Color(UI.C_HP, 0.25))
		draw_arc(zc, zr, 0, TAU, 40, UI.C_HP, 5.0)
		draw_string(f, zc + Vector2(-zr, 16), "!", HORIZONTAL_ALIGNMENT_CENTER, zr * 2.0, 52, Color(1, 1, 1, 0.9))
	# Printer aim line.
	if float(g.get("aim", 0.0)) > 0.0:
		var from := Vector2(x, sh.GROUND - h * 0.75)
		draw_dashed_line(from, sh.pos, Color(UI.C_HP, 0.7), 3.0, 14.0)
	# Weak points (shaded like little 3D buttons; glow shows the generous cut reach).
	var nxt = sh.next_ordered(g) if g["ordered"] else null
	for p in g["points"]:
		if not p["alive"]:
			continue
		var wp: Vector2 = sh.point_pos(g, p)
		var vis: bool = sh.point_visible(g, p)
		if not vis:
			draw_arc(wp, sh.WR, 0, TAU, 16, Color(1, 1, 1, 0.18), 2.0)
			continue
		var active: bool = sh.point_active(g, p)
		var pulse := 0.5 + 0.5 * sin(_t * 8.0 + float(p["ox"]))
		var ring := UI.C_GOLD if active else Color("8a8070")
		if p["armored"]:
			ring = Color("9ec8ff") if active else Color("5a6a80")
		if active:
			draw_circle(wp, sh.WR + sh.HIT_PAD + 4.0 * pulse, Color(ring, 0.16))
			draw_arc(wp, sh.WR + sh.HIT_PAD, 0, TAU, 32, Color(ring, 0.35 + 0.25 * pulse), 2.0)
		draw_circle(wp + Vector2(3, 4), sh.WR, Color(0, 0, 0, 0.35))
		draw_circle(wp, sh.WR, Color("fdf8ea") if active else Color("7a7468"))
		draw_circle(wp + Vector2(2, 3), sh.WR * 0.8, Color("e8dcc0") if active else Color("6a6458"))
		var it := PixelArt.tex(String(p["icon"]))
		var isz := it.get_size()
		var s: float = (sh.WR * 1.3) / maxf(isz.x, isz.y)
		draw_texture_rect(it, Rect2(wp - isz * s * 0.5, isz * s), false, Color(1, 1, 1, 1.0 if active else 0.45))
		draw_circle(wp + Vector2(-sh.WR * 0.4, -sh.WR * 0.45), sh.WR * 0.18, Color(1, 1, 1, 0.7))
		draw_arc(wp, sh.WR, 0, TAU, 24, ring, 5.0 if active else 3.0)
		if p["armored"]:
			for i in int(p["hp"]):
				draw_rect(Rect2(wp + Vector2(-12 + i * 14, sh.WR + 4), Vector2(10, 6)), Color("9ec8ff"))
		if g["ordered"]:
			var nc := UI.C_EDGE if nxt == p else Color(1, 1, 1, 0.7)
			draw_circle(wp + Vector2(sh.WR * 0.8, -sh.WR * 0.8), 13.0, UI.C_GOLD if nxt == p else Color("4a4060"))
			draw_string(f, wp + Vector2(sh.WR * 0.8 - 13, -sh.WR * 0.8 + 7), str(int(p["order"])), HORIZONTAL_ALIGNMENT_CENTER, 26, 18, nc)
	# Tag.
	var tag := ""
	if g["boss"]:
		tag = ("Stage %d/%d" if Loc.lang == "en" else "階段 %d/%d") % [int(g["stage"]), int(g["stages"])]
	elif g["vip"]:
		tag = "VIP ×3"
	elif float(g["score"]) >= 2.0:
		tag = "×%d" % int(g["score"])
	if tag != "":
		draw_string(f, Vector2(x - 80, sh.GROUND - h - 18), tag, HORIZONTAL_ALIGNMENT_CENTER, 160, 22, UI.C_GOLD if not g["boss"] else UI.C_GLITCH)

func _draw_player(f: Font) -> void:
	var need: float = sh.slash_speed()
	# Speed trail: gold ribbon = fast enough to cut.
	for i in range(1, _trail.size()):
		var a: Vector2 = _trail[i - 1][0]
		var b: Vector2 = _trail[i][0]
		var k := float(i) / _trail.size()
		if _trail[i][1]:
			draw_line(a, b, Color(1.0, 0.95, 0.7, 0.35 * k), 8.0 + 18.0 * k)
			draw_line(a, b, Color(UI.C_GOLD, 0.9 * k), 3.0 + 9.0 * k)
		else:
			draw_line(a, b, Color(1, 1, 1, 0.25 * k), 2.0 + 4.0 * k)
	# Rope.
	if sh.hook >= 0:
		draw_line(sh.pos, sh.hook_pos, Color("1f4f8a"), 7.0)
		draw_line(sh.pos, sh.hook_pos, Color("5ea8ff") if sh.pulling() else Color("8fb8e8"), 3.0)
	else:
		# Faint rope-range circle so players learn what is reachable.
		draw_arc(sh.pos, sh.rope_range(), 0, TAU, 64, Color(UI.C_ACCENT, 0.1), 2.0)
	var fast: bool = sh.speed() >= need
	if fast:
		draw_circle(sh.pos, sh.PR + 14.0 + 3.0 * sin(_t * 20.0), Color(UI.C_GOLD, 0.3))
		draw_circle(sh.pos, sh.PR + 6.0, Color(1, 1, 0.8, 0.35))
	var tex := PixelArt.tex("player", "flash" if sh.invuln > 0.0 and fmod(_t, 0.2) < 0.1 else "")
	var ts := tex.get_size()
	var ph := 58.0
	var pw := ts.x * ph / ts.y
	var ang := clampf(sh.vel.x / 1400.0, -0.6, 0.6) if not sh.on_ground else 0.0
	# Stretch along speed for a punchier sense of motion.
	var st := clampf(sh.speed() / 2400.0, 0.0, 0.25)
	draw_set_transform(_do + sh.pos * _dz, ang, Vector2(_dz * (1.0 - st * 0.5), _dz * (1.0 + st)))
	draw_texture_rect(tex, Rect2(-pw * 0.5, -ph * 0.62, pw, ph), false)
	_world_xf()

func _draw_fx() -> void:
	for rg in _rings:
		var k := 1.0 - float(rg["t"]) / float(rg["max"])
		draw_arc(Vector2(rg["pos"]), float(rg["r"]) * (0.25 + 0.75 * k), 0, TAU, 40, Color(rg["col"], 1.0 - k), 8.0 * (1.0 - k) + 1.0)
	for sl in _slashes:
		var k := float(sl["t"]) / float(sl["max"])
		var a: Vector2 = sl["a"]
		var b: Vector2 = sl["b"]
		var mid := (a + b) * 0.5
		var hw := float(sl["w"]) * k
		var n := (b - a).normalized().orthogonal()
		# A lens-shaped blade swipe: thick in the middle, sharp at both ends.
		draw_colored_polygon(PackedVector2Array([a, mid + n * hw, b, mid - n * hw]), Color(sl["col"], 0.9 * k))
		draw_colored_polygon(PackedVector2Array([a.lerp(mid, 0.3), mid + n * hw * 0.35, b.lerp(mid, 0.3), mid - n * hw * 0.35]), Color(1, 1, 1, k))
	for s in _sparks:
		var a2 := clampf(float(s["t"]) * 2.0, 0.0, 1.0)
		var sz := float(s["sz"])
		var c: Vector2 = s["pos"]
		var r := float(s["rot"])
		var p1 := c + Vector2(cos(r), sin(r)) * sz
		var p2 := c + Vector2(cos(r + 2.3), sin(r + 2.3)) * sz * 0.7
		var p3 := c + Vector2(cos(r + 4.0), sin(r + 4.0)) * sz * 0.6
		draw_colored_polygon(PackedVector2Array([p1, p2, p3]), Color(s["col"], a2))
	for m in _misses:
		var a := clampf(float(m[1]) / 0.6, 0.0, 1.0)
		var p: Vector2 = m[0]
		draw_line(p - Vector2(14, 14), p + Vector2(14, 14), Color(UI.C_HP, a), 4.0)
		draw_line(p - Vector2(14, -14), p + Vector2(14, -14), Color(UI.C_HP, a), 4.0)

func _draw_foreground() -> void:
	# Dark pillars and a hanging cable that slide past faster than the world (depth cue).
	var k := 1.35
	var gy: float = _do.y + sh.GROUND * _dz
	for fx in _fg:
		var sx: float = (float(fx) - cam.x * k) * zoom
		var pw := 34.0 * zoom
		if sx < -pw * 3.0 or sx > size.x + pw * 3.0:
			continue
		var col := Color(0.03, 0.02, 0.07, 0.8)
		draw_rect(Rect2(sx, gy + 30.0 * zoom, pw, size.y), col)
		draw_rect(Rect2(sx - pw * 0.6, gy + 30.0 * zoom, pw * 2.2, 10.0 * zoom), col)
		# Street lamp head glow.
		draw_circle(Vector2(sx + pw * 0.5, gy + 26.0 * zoom), 18.0 * zoom, Color(1.0, 0.85, 0.5, 0.08))
	var cy := 18.0 * zoom + 8.0 * sin(_t * 0.6)
	var x0 := -fposmod(cam.x * k * zoom, 400.0 * zoom)
	var pts := PackedVector2Array()
	var xx := x0 - 400.0 * zoom
	while xx < size.x + 400.0 * zoom:
		for i in 9:
			var u := i / 8.0
			pts.append(Vector2(xx + u * 400.0 * zoom, cy + sin(u * PI) * 26.0 * zoom))
		xx += 400.0 * zoom
	if pts.size() > 1:
		draw_polyline(pts, Color(0.03, 0.02, 0.07, 0.75), 4.0 * zoom)

func _draw_speed_lines() -> void:
	var s: float = sh.speed()
	var need: float = sh.slash_speed()
	if s < need * 0.8:
		return
	var k := clampf((s - need * 0.8) / (need * 0.9), 0.0, 1.0)
	var d: Vector2 = sh.vel.normalized()
	var c := size * 0.5
	for i in 14:
		var a := i * 2.399 + floorf(_t * 20.0) * 0.7
		var off := Vector2(cos(a), sin(a))
		if absf(off.dot(d)) < 0.3:
			continue
		var r0 := maxf(size.x, size.y) * (0.42 + 0.08 * fposmod(i * 0.37 + _t * 3.0, 1.0))
		var p0 := c + off * r0
		var p1 := p0 - d * (60.0 + 140.0 * k)
		draw_line(p0, p1, Color(1, 1, 1, 0.18 * k), 2.0 + 2.0 * k)

func _draw_vignette() -> void:
	var e := Color(0, 0, 0, 0.0)
	var v := Color(0.02, 0.0, 0.06, 0.55)
	if _hurt_flash > 0.0:
		v = v.lerp(Color(0.8, 0.05, 0.1, 0.75), _hurt_flash / 0.45)
	var b := minf(size.x, size.y) * 0.16
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, b), Vector2(0, b)]), PackedColorArray([v, v, e, e]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y - b), Vector2(size.x, size.y - b), size, Vector2(0, size.y)]), PackedColorArray([e, e, v, v]))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(b, 0), Vector2(b, size.y), Vector2(0, size.y)]), PackedColorArray([v, e, e, v]))
	draw_polygon(PackedVector2Array([Vector2(size.x - b, 0), Vector2(size.x, 0), size, Vector2(size.x - b, size.y)]), PackedColorArray([e, v, v, e]))

func _draw_minimap(f: Font) -> void:
	var r := Rect2(6, 6, size.x - 12, MINIMAP_H)
	draw_rect(r, Color(0.04, 0.03, 0.1, 0.75))
	var k: float = r.size.x / sh.W
	draw_rect(Rect2(r.position, Vector2(sh.BASE_X * k, r.size.y)), Color("3a5f8a"))
	var vs := view_size()
	draw_rect(Rect2(r.position.x + cam.x * k, r.position.y, vs.x * k, r.size.y), Color(1, 1, 1, 0.5), false, 2.0)
	for g in sh.giants:
		var gx: float = r.position.x + float(g["x"]) * k
		var danger: float = clampf(1.0 - (float(g["x"]) - sh.BASE_X) / 500.0, 0.0, 1.0)
		var col := Color("ffd166").lerp(UI.C_HP, danger)
		if g["boss"]:
			col = UI.C_GLITCH
		var hh := r.size.y - 6.0
		draw_rect(Rect2(gx - 4, r.position.y + 3, 8 if not g["boss"] else 12, hh), col)
	draw_circle(Vector2(r.position.x + sh.pos.x * k, r.position.y + r.size.y * 0.5), 5.0, UI.C_ACCENT)
	draw_rect(r, UI.C_EDGE, false, 2.0)
