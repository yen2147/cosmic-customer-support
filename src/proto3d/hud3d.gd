extends Control
## HUD for the 3D prototype: bars, crosshair, lock-on marker with distance, danger arrows,
## speed lines, banners, help and the touch controls (state owned by the screen).

const UI = preload("res://src/ui/ui.gd")

var world = null
var screen = null
var show_help := true
var _font: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()

func _process(_d: float) -> void:
	queue_redraw()

func _txt(p: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 6) -> void:
	if outline > 0:
		draw_string_outline(_font, p, s, align, width, size, outline, Color(0.05, 0.03, 0.1, 0.9 * col.a))
	draw_string(_font, p, s, align, width, size, col)

func _bar(pos: Vector2, w: float, h: float, v: float, col: Color, label: String) -> void:
	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.05, 0.03, 0.1, 0.75))
	draw_rect(Rect2(pos + Vector2(2, 2), Vector2((w - 4) * clampf(v, 0.0, 1.0), h - 4)), col)
	_txt(pos + Vector2(6, h - 5), label, 14, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 4)

func _draw() -> void:
	if world == null or world.player == null or world.camera == null:
		return
	var S := size
	var p = world.player
	var spd: float = world.speed()
	var safe_t: float = Platform.safe["top"] + 10.0
	var safe_l: float = Platform.safe["left"] + 12.0
	# speed lines
	if spd > 22.0:
		var a := clampf((spd - 22.0) / 35.0, 0.0, 0.55)
		var c := S * 0.5
		var t := Time.get_ticks_msec() * 0.001
		for i in 28:
			var ang := TAU * i / 28.0 + sin(i * 12.9 + floor(t * 12.0)) * 0.1
			var dir := Vector2(cos(ang), sin(ang))
			var r0 := S.length() * (0.32 + 0.08 * fmod(i * 0.37 + t * 3.0, 1.0))
			draw_line(c + dir * r0, c + dir * S.length() * 0.6, Color(0.85, 0.95, 1.0, a * 0.6), 2.0)
	# vignettes
	if world.red_flash > 0.0:
		_vignette(Color(1.0, 0.1, 0.15, world.red_flash * 0.55))
	if world.blue_flash > 0.0:
		_vignette(Color(0.3, 0.8, 1.0, world.blue_flash * 0.45))
	if world.perfect_buff > 0.0:
		_vignette(Color(1.0, 0.85, 0.3, 0.18 + 0.08 * sin(Time.get_ticks_msec() * 0.01)))
	# bars
	var bw := minf(260.0, S.x * 0.42)
	_bar(Vector2(safe_l, safe_t), bw, 22, p.hp / 100.0, Color(0.95, 0.35, 0.5), "夢光 %d" % int(maxf(p.hp, 0.0)))
	_bar(Vector2(safe_l, safe_t + 28), bw, 18, p.gas / 100.0, Color(0.4, 0.9, 1.0) if p.gas > 20.0 else Color(1.0, 0.5, 0.3), "星塵")
	# wave / tower
	var giants: int = world.alive_giants().size() + world._spawn_queue.size()
	var tw := minf(220.0, S.x * 0.3)
	var narrow := safe_l + bw + 12.0 > (S.x - tw) * 0.5
	var wy := safe_t + (60.0 if narrow else 0.0)
	_txt(Vector2(0, wy + 16), "第 %d / %d 波 · 巨夢 %d" % [world.wave + 1, world.WAVES.size(), giants], 18, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	var tcol := Color(1.0, 0.82, 0.45) if world.warn_t <= 0.0 or int(Time.get_ticks_msec() / 150) % 2 == 0 else Color(1, 0.3, 0.3)
	_bar(Vector2((S.x - tw) * 0.5, wy + 24), tw, 16, world.tower_hp / 100.0, tcol, "夢燈塔")
	if world.warn_t > 0.0:
		_txt(Vector2(0, wy + 62), "夢燈塔受到攻擊！", 18, Color(1, 0.45, 0.4), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# combo + speed
	var rx: float = S.x - Platform.safe["right"] - 14.0
	if world.combo > 1:
		var k := 1.0 + clampf(world.combo_t - 5.6, 0.0, 0.4)
		_txt(Vector2(rx - 300, safe_t + 30), "%d 連斬" % world.combo, int(30 * k), UI.C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	_txt(Vector2(rx - 300, safe_t + 56), "%d m/s" % int(spd), 16, Color(0.7, 0.95, 1.0) if spd < 30.0 else Color(1.0, 0.6, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 300)
	_txt(Vector2(rx - 300, safe_t + 76), "淨化 %d" % world.kills, 15, UI.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	# crosshair
	var cc := S * 0.5
	var ok: bool = world.aim_ok
	var ccol := Color(0.5, 1.0, 1.0) if ok else Color(1, 1, 1, 0.45)
	draw_arc(cc, 9.0, 0, TAU, 20, ccol, 2.0)
	draw_circle(cc, 2.0, ccol)
	if ok and world.lock_giant == null:
		_txt(cc + Vector2(14, 22), "%.0fm" % world.aim_dist, 14, ccol)
	# lock marker
	if world.lock_core != null and is_instance_valid(world.lock_giant):
		var cp: Vector3 = world.lock_giant.core_pos(world.lock_core)
		var d: float = p.global_position.distance_to(cp)
		_marker(cp, "%.1fm" % d, Color(1.0, 0.85, 0.35), true)
	# danger arrows for attacks aimed at you
	for g in world.alive_giants():
		if g.state == "windup":
			var tp: Vector3 = g.target_point
			var inside: bool = p.hand().distance_to(tp) < g.danger_r * 1.5 or g.attack_kind == "stomp"
			if inside:
				_marker(tp, "!", Color(1.0, 0.25, 0.25), false)
				if g.st_t < 0.45:
					_txt(Vector2(0, S.y * 0.5 + 64), "衝刺閃避！", 26, Color(1.0, 0.4, 0.4), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# banner
	if world.big_t > 0.0 and world.big_text != "":
		var a2 := clampf(world.big_t * 2.5, 0.0, 1.0)
		var col: Color = world.big_col
		col.a = a2
		_txt(Vector2(0, S.y * 0.3), world.big_text, 46 if S.x > 700 else 36, col, HORIZONTAL_ALIGNMENT_CENTER, S.x, 10)
		if world.big_sub != "":
			_txt(Vector2(0, S.y * 0.3 + 34), world.big_sub, 20, Color(1, 1, 1, a2), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# contextual coach line
	if world.kills < 2 and world.phase == "play":
		var tip := ""
		var touch: bool = screen != null and screen.touch_mode
		if world.lock_giant == null:
			tip = "點「鎖」鎖定巨夢的夢核" if touch else "按 F（或滑鼠中鍵）鎖定巨夢的夢核"
		elif not p.hooked:
			tip = "按住「鉤」射出月光絲" if touch else "按住右鍵（或 E）射出月光絲"
		elif p.global_position.distance_to(world.lock_giant.core_pos(world.lock_core) if world.lock_core != null else world.lock_giant.chest()) > 9.0:
			tip = "按住「噴」加速衝向夢核" if touch else "按住空白鍵噴射，加速衝向夢核"
		else:
			tip = "點「斬」！速度越快傷害越高" if touch else "左鍵斬擊！速度越快傷害越高"
		_txt(Vector2(0, S.y * 0.5 + 40), tip, 18, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	if screen != null:
		if screen.touch_mode:
			_draw_touch()
		elif show_help:
			_draw_help()
		if not screen.touch_mode and not screen.captured and world.phase == "play" and world.running:
			_txt(Vector2(0, S.y * 0.5 - 40), "點一下畫面開始操控視角", 22, Color(1, 1, 1, 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.006)), HORIZONTAL_ALIGNMENT_CENTER, S.x)

func _vignette(col: Color) -> void:
	var S := size
	var th := minf(S.x, S.y) * 0.18
	var clear := Color(col.r, col.g, col.b, 0.0)
	var rects := [
		[Vector2(0, 0), Vector2(S.x, 0), Vector2(S.x, th), Vector2(0, th), true],
		[Vector2(0, S.y - th), Vector2(S.x, S.y - th), Vector2(S.x, S.y), Vector2(0, S.y), false],
	]
	for r in rects:
		var top: bool = r[4]
		draw_polygon(PackedVector2Array([r[0], r[1], r[2], r[3]]), PackedColorArray([col, col, clear, clear] if top else [clear, clear, col, col]))
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(th, 0), Vector2(th, S.y), Vector2(0, S.y)]), PackedColorArray([col, clear, clear, col]))
	draw_polygon(PackedVector2Array([Vector2(S.x - th, 0), Vector2(S.x, 0), Vector2(S.x, S.y), Vector2(S.x - th, S.y)]), PackedColorArray([clear, col, col, clear]))

func _marker(wp: Vector3, label: String, col: Color, diamond: bool) -> void:
	var S := size
	var cam: Camera3D = world.camera
	var behind := cam.is_position_behind(wp)
	var sp := cam.unproject_position(wp)
	var vp := cam.get_viewport().get_visible_rect().size
	if vp.x > 0:
		sp *= S / vp
	var m := 40.0
	var onscreen := not behind and sp.x > m and sp.x < S.x - m and sp.y > m and sp.y < S.y - m
	if onscreen:
		var t := Time.get_ticks_msec() * 0.004
		if diamond:
			var r := 16.0 + 2.0 * sin(t * 2.0)
			var pts := PackedVector2Array()
			for i in 5:
				var a := t + PI / 2.0 * i
				pts.append(sp + Vector2(cos(a), sin(a)) * r)
			draw_polyline(pts, col, 2.5)
			draw_circle(sp, 3.0, col)
			_txt(sp + Vector2(22, -10), label, 16, col)
		else:
			draw_circle(sp, 16.0, Color(col.r, col.g, col.b, 0.35))
			_txt(sp + Vector2(-20, 9), label, 26, col, HORIZONTAL_ALIGNMENT_CENTER, 40)
	else:
		var c := S * 0.5
		var dir := sp - c
		if behind:
			dir = -dir
		if dir.length() < 1.0:
			dir = Vector2(0, 1)
		dir = dir.normalized()
		var edge := c + dir * minf((S.x * 0.5 - m) / maxf(absf(dir.x), 0.001), (S.y * 0.5 - m) / maxf(absf(dir.y), 0.001))
		var n := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([edge + dir * 16.0, edge - dir * 6.0 + n * 11.0, edge - dir * 6.0 - n * 11.0]), col)
		_txt(edge - dir * 26.0 + Vector2(-30, 6), label, 15, col, HORIZONTAL_ALIGNMENT_CENTER, 60)

func _draw_help() -> void:
	var S := size
	var lines := [
		"WASD 移動 · 滑鼠 轉視角",
		"右鍵 / E 按住：月光絲擺盪",
		"空白鍵：噴射加速（地面＝跳）",
		"Shift：衝刺　紅圈快打到時衝刺＝完美閃避",
		"F / 中鍵：鎖定夢核　左鍵：斬擊",
		"速度越快傷害越高 · H 隱藏說明 · Esc 暫停",
	]
	var x: float = Platform.safe["left"] + 12.0
	var y: float = S.y - Platform.safe["bottom"] - 14.0 - lines.size() * 20.0
	draw_rect(Rect2(x - 6, y - 18, 380, lines.size() * 20.0 + 10), Color(0.04, 0.03, 0.1, 0.55))
	for i in lines.size():
		_txt(Vector2(x, y + i * 20.0), lines[i], 15, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 4)

func _draw_touch() -> void:
	var sc = screen
	if sc.joy_id >= 0:
		draw_circle(sc.joy_origin, 62.0, Color(1, 1, 1, 0.12))
		draw_arc(sc.joy_origin, 62.0, 0, TAU, 32, Color(1, 1, 1, 0.35), 2.0)
		draw_circle(sc.joy_origin + sc.joy_vec * 62.0, 26.0, Color(1, 1, 1, 0.4))
	else:
		var hint_p := Vector2(110 + Platform.safe["left"], size.y - 110 - Platform.safe["bottom"])
		draw_arc(hint_p, 52.0, 0, TAU, 32, Color(1, 1, 1, 0.18), 2.0)
		_txt(hint_p + Vector2(-40, 6), "移動", 16, Color(1, 1, 1, 0.4), HORIZONTAL_ALIGNMENT_CENTER, 80)
	for b in sc.buttons():
		var held: bool = sc.btn_down.get(b["id"], false)
		var col: Color = b["col"]
		draw_circle(b["pos"], b["r"], Color(col.r, col.g, col.b, 0.55 if held else 0.28))
		draw_arc(b["pos"], b["r"], 0, TAU, 32, Color(col.r, col.g, col.b, 0.9), 2.5)
		_txt(b["pos"] + Vector2(-b["r"], 8), b["label"], 22 if b["r"] > 40 else 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, b["r"] * 2.0)
