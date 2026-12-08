extends Control
## The swing arena: camera, world drawing and touch input for one shift (pure _draw).
## Touch/click DOWN = fire rope at that point (and hold to reel), UP = let go.

const UI = preload("res://src/ui/ui.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Loc = preload("res://src/data/loc.gd")
const Desk = preload("res://src/data/desk.gd")

signal pressed_at(world: Vector2)
signal released

const VIEW_H := 830.0
const MINIMAP_H := 26.0

var sh = null
var zoom := 1.0
var cam := Vector2.ZERO
var _t := 0.0
var _trail: Array = []          # [pos, fast(bool)]
var _misses: Array = []         # [pos, t]
var _ghosts: Array = []         # {tex, x, h, t, good}
var _sparks: Array = []         # {pos, vel, t, col}
var _flash := {}                # giant uid -> t
var _hook_flash := 0.0
var _city: Array = []
var _cam_ready := false
var highlight_world := Vector2(-1, -1)   # tutorial: pulse a ring here

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var x := -200.0
	while x < 2400.0:
		var w := r.randf_range(60, 140)
		_city.append(Rect2(x, 0, w, r.randf_range(120, 360)))
		x += w + r.randf_range(4, 30)

# ---------------------------------------------------------------- coordinates

func view_size() -> Vector2:
	return size / zoom

func to_world(local: Vector2) -> Vector2:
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

func on_cut(at: Vector2, crit: bool, killed: bool) -> void:
	var n := 14 if killed else 8
	for i in n:
		var a := randf() * TAU
		_sparks.append({"pos": at, "vel": Vector2(cos(a), sin(a)) * randf_range(120, 420), "t": 0.5, "col": UI.C_GOLD if not crit else UI.C_GLITCH})

func on_miss(at: Vector2) -> void:
	_misses.append([at, 0.6])

func on_hook() -> void:
	_hook_flash = 0.25

func on_resolve(id: String, x: float, h: float, good: bool) -> void:
	var info: Dictionary = Desk.CUSTOMERS.get(id, Desk.CUSTOMERS["monday_clone"])
	_ghosts.append({"tex": PixelArt.tex(String(info["sprite"])), "x": x, "h": h, "t": 1.0, "good": good})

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
	if _trail.size() > 16:
		_trail.pop_front()
	for m in _misses.duplicate():
		m[1] -= delta
		if m[1] <= 0.0:
			_misses.erase(m)
	for gh in _ghosts.duplicate():
		gh["t"] = float(gh["t"]) - delta * 1.3
		if float(gh["t"]) <= 0.0:
			_ghosts.erase(gh)
	for s in _sparks.duplicate():
		s["t"] = float(s["t"]) - delta
		s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
		s["vel"] = Vector2(s["vel"]) * (1.0 - 3.0 * delta) + Vector2(0, 600) * delta
		if float(s["t"]) <= 0.0:
			_sparks.erase(s)
	for k in _flash.keys():
		_flash[k] = float(_flash[k]) - delta
		if float(_flash[k]) <= 0.0:
			_flash.erase(k)
	_hook_flash = maxf(0.0, _hook_flash - delta)
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			pressed_at.emit(to_world(ev.position))
		else:
			released.emit()
		accept_event()

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if sh == null:
		return
	_update_camera(0.0, not _cam_ready)
	var f: Font = UI.font()
	# Sky (screen space).
	var top_c := Color("0c0a1c")
	var bot_c := Color("2e1d58")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([top_c, top_c, bot_c, bot_c]))
	for i in 40:
		var sx := fposmod(i * 137.0 - cam.x * zoom * 0.1, size.x)
		var sy := fposmod(i * 71.0, size.y * 0.6)
		draw_rect(Rect2(sx, sy, 2, 2), Color(1, 1, 1, 0.25 + 0.2 * sin(_t * 2.0 + i)))
	# Parallax city.
	for r in _city:
		var rx: float = (r.position.x - cam.x * 0.5) * zoom
		var rh: float = r.size.y * zoom
		var gy: float = (sh.GROUND - cam.y) * zoom
		draw_rect(Rect2(rx, gy - rh, r.size.x * zoom, rh), Color("231a44"))
	# World space from here.
	draw_set_transform(-cam * zoom, 0.0, Vector2(zoom, zoom))
	_draw_ground(f)
	_draw_base(f)
	_draw_anchor_cables()
	for gh in _ghosts:
		_draw_ghost(gh)
	for g in sh.giants:
		_draw_giant(f, g)
	_draw_anchors()
	for s in sh.shots:
		draw_circle(Vector2(s["pos"]), 15.0, Color("f4f1e8"))
		draw_arc(Vector2(s["pos"]), 15.0, 0, TAU, 16, UI.C_EDGE, 3.0)
	_draw_player(f)
	for s in _sparks:
		draw_rect(Rect2(Vector2(s["pos"]) - Vector2(3, 3), Vector2(6, 6)), Color(s["col"], clampf(float(s["t"]) * 2.0, 0.0, 1.0)))
	for m in _misses:
		var a := clampf(float(m[1]) / 0.6, 0.0, 1.0)
		var p: Vector2 = m[0]
		draw_line(p - Vector2(14, 14), p + Vector2(14, 14), Color(UI.C_HP, a), 4.0)
		draw_line(p - Vector2(14, -14), p + Vector2(14, -14), Color(UI.C_HP, a), 4.0)
	if highlight_world.x >= 0.0:
		var rr := 34.0 + 8.0 * sin(_t * 6.0)
		draw_arc(highlight_world, rr, 0, TAU, 32, UI.C_GOLD, 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_minimap(f)

func _draw_ground(f: Font) -> void:
	draw_rect(Rect2(-50, sh.GROUND, sh.W + 100, 200), Color("2b2440"))
	draw_rect(Rect2(-50, sh.GROUND, sh.W + 100, 6), Color("5a4b8a"))
	var x := 0.0
	while x < sh.W:
		draw_rect(Rect2(x, sh.GROUND + 30, 40, 5), Color("4a3f6a"))
		x += 90.0

func _draw_base(f: Font) -> void:
	var top := 360.0
	var r := Rect2(0, top, sh.BASE_X, sh.GROUND - top)
	draw_rect(r, Color("3a5f8a"))
	draw_rect(Rect2(0, top, sh.BASE_X, 16), Color("5ee3ff").darkened(0.3))
	for yy in range(int(top) + 40, int(sh.GROUND) - 40, 56):
		for xx in [16, 64, 108]:
			draw_rect(Rect2(xx, yy, 26, 30), Color("ffd166", 0.55 if (int(_t * 0.7) + xx + yy) % 5 != 0 else 0.25))
	draw_rect(r, UI.C_EDGE, false, 4.0)
	var en := Loc.lang == "en"
	var label := "SUPPORT" if en else "客服中心"
	draw_rect(Rect2(6, top - 40, sh.BASE_X - 12, 32), Color("1a1424"))
	draw_string(f, Vector2(6, top - 16), label, HORIZONTAL_ALIGNMENT_CENTER, sh.BASE_X - 12, 20, UI.C_ACCENT)

func _draw_anchor_cables() -> void:
	for p in sh.anchors_static:
		draw_line(Vector2(p.x, -40), p - Vector2(0, 12), Color("4a3f6a"), 2.0)

func _draw_anchors() -> void:
	var rr: float = sh.rope_range()
	for a in sh.anchor_list():
		var p: Vector2 = a["pos"]
		var near: bool = p.distance_to(sh.pos) <= rr
		var giant := int(a["giant"]) >= 0
		var hooked := int(a["id"]) == int(sh.hook)
		var col := UI.C_ACCENT if near else Color("6a6290")
		var rad := 9.0 if giant else 13.0
		if hooked:
			col = UI.C_GOLD
			rad += 6.0 * _hook_flash / 0.25
		if not giant:
			draw_rect(Rect2(p - Vector2(10, 16), Vector2(20, 8)), Color("6a6290"))
		if near and not hooked:
			draw_circle(p, rad + 5.0, Color(UI.C_ACCENT, 0.18 + 0.1 * sin(_t * 5.0)))
		draw_arc(p, rad, 0, TAU, 20, col, 4.0 if near else 2.5)
		draw_circle(p, 4.0, col)

func _draw_ghost(gh: Dictionary) -> void:
	var tex: Texture2D = gh["tex"]
	var k := float(gh["t"])
	var h := float(gh["h"]) * (0.4 + 0.6 * k)
	var ts := tex.get_size()
	var w := ts.x * h / ts.y
	var y: float = sh.GROUND - h - (1.0 - k) * (60.0 if gh["good"] else -10.0)
	var col := Color(1, 1, 1, k) if gh["good"] else Color(1, 0.4, 0.4, k)
	draw_texture_rect(tex, Rect2(float(gh["x"]) - w * 0.5, y, w, h), false, col)

func _draw_giant(f: Font, g: Dictionary) -> void:
	var info: Dictionary = Desk.CUSTOMERS[g["id"]]
	var tex := PixelArt.tex(String(info["sprite"]), "ghost" if g["id"] == "yesterday" else ("flash" if _flash.has(int(g["uid"])) else ""))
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
	draw_texture_rect(tex, Rect2(x - w * 0.5, sh.GROUND - h - bob, w, h), false, col)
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
	# Weak points.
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
			draw_circle(wp, sh.WR + 8.0 + 4.0 * pulse, Color(ring, 0.25))
		draw_circle(wp, sh.WR, Color("fdf8ea") if active else Color("7a7468"))
		var it := PixelArt.tex(String(p["icon"]))
		var isz := it.get_size()
		var s: float = (sh.WR * 1.3) / maxf(isz.x, isz.y)
		draw_texture_rect(it, Rect2(wp - isz * s * 0.5, isz * s), false, Color(1, 1, 1, 1.0 if active else 0.45))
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
	# Speed trail: gold = fast enough to cut.
	for i in range(1, _trail.size()):
		var a: Vector2 = _trail[i - 1][0]
		var b: Vector2 = _trail[i][0]
		var k := float(i) / _trail.size()
		var col := Color(UI.C_GOLD, 0.8 * k) if _trail[i][1] else Color(1, 1, 1, 0.25 * k)
		draw_line(a, b, col, 3.0 + 9.0 * k if _trail[i][1] else 2.0 + 4.0 * k)
	# Rope.
	if sh.hook >= 0:
		draw_line(sh.pos, sh.hook_pos, Color("1f4f8a"), 6.0)
		draw_line(sh.pos, sh.hook_pos, Color("5ea8ff") if sh.pulling() else Color("8fb8e8"), 3.0)
	elif not sh.on_ground or true:
		# Faint rope-range circle so players learn what is reachable.
		draw_arc(sh.pos, sh.rope_range(), 0, TAU, 64, Color(UI.C_ACCENT, 0.08), 2.0)
	var fast: bool = sh.speed() >= need
	if fast:
		draw_circle(sh.pos, sh.PR + 10.0 + 3.0 * sin(_t * 20.0), Color(UI.C_GOLD, 0.35))
	var tex := PixelArt.tex("player", "flash" if sh.invuln > 0.0 and fmod(_t, 0.2) < 0.1 else "")
	var ts := tex.get_size()
	var ph := 54.0
	var pw := ts.x * ph / ts.y
	var ang := clampf(sh.vel.x / 1400.0, -0.6, 0.6) if not sh.on_ground else 0.0
	draw_set_transform((sh.pos - cam) * zoom, ang, Vector2(zoom, zoom))
	draw_texture_rect(tex, Rect2(-pw * 0.5, -ph * 0.62, pw, ph), false)
	draw_set_transform(-cam * zoom, 0.0, Vector2(zoom, zoom))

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
