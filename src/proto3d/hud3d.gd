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

## Every glyph the 3D HUD uses, drawn once (nearly invisible) at every size while loading,
## so no text has to be rasterized mid-fight.
const WARM_GLYPHS := "·–—…→★　、。《》「」一七三上下不且丟並中久之也了事二亮人什今仍他代以任份但位低住何作你佳使來保修個們倒候借值做停傳傷像價兇先光入內全兩公共其再冰冷凝出刀刃分切判別利到刺刻前剛剩劇力加動勾化匠十半卡即卻去又反叔取受口另只叫可台右同向吞吧吸呀告呼命和咦哄哥哪哭問喔嗎嗯器噬四回因圈國圍圓在地均城場塊塔塵境墜壞外多夜夠夢大天太央失她好妳妹姊始子孩學它守安完定害家密寒寫射對小就尺局岩岸川工左巧巨己已帶幫年度座延建式引弟弱張強彈影很後得從復循心必忘快恢恨恩息情想愧慢成我或所手才打找把抓拆拉拖拚拜拿指按捏掉排掙推換揹搖撐撞擁擇擊擋擔擦攔收改攻放效敗教敢散整數斬新斷方於日旦早明星是時晚晨晶暈暖暗暫暮曲曳更最會月有望束查核桿條標樣橘機檢欠次歌正此步每比民氣永汐決沉沒法波活流海消淨深清準溫滅滑滯滿漂為然照熄熱燈父牆片牠牲特犧狂猛獲王玩班現理環生用界留畫疚疾痛發白百的盡直盹省看眠眩眼睡瞄知矩砍破碎示秒秘移種穩空立章第等節範築籃紀紅紋累終結絲經綠綻緊縮總繞繼續罐罪羊美羽老者而耐耗耳聲聽肩背能脫腳臂自舊色著藏行衝衡被裡襲要見規視親覺角託記訴評試話該誌說誰調護變讓貪走起趁足跟跪路跳踝身較載輕輪轉辦近退這通速造連週進遍過道遠遲選避還邊那部都醒重量金針鈴鋒錄錯錶鍵鎖鏡鐘鐵長閃開間關附陌限陽隊隨險隻離雲震露靈靠面音響頂領頭頸題願風飛首骨高鬧魂麼黑默點鼠齒！（），：＝？"
const WARM_SIZES := [13, 14, 15, 16, 17, 18, 20, 21, 22, 26, 30, 36, 46, 52, 64]

func _draw_warm() -> void:
	var S := size
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.03, 0.02, 0.08, 1.0))
	# glyphs: one size per loading frame, so no single frame does much work
	var i: int = world.warm_frames % WARM_SIZES.size()
	var fs: int = WARM_SIZES[i]
	var c := Color(1, 1, 1, 0.02)
	# drawn just above the top edge: glyphs get rasterized, nothing shows on screen
	draw_string_outline(_font, Vector2(0, -80), WARM_GLYPHS, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, c)
	draw_string(_font, Vector2(0, -80), WARM_GLYPHS, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
	var done := 1.0 - float(world.warm_frames) / maxf(1.0, float(world._warm_steps.size() * world.WARM_GAP + 8))
	var bw := minf(300.0, S.x * 0.6)
	draw_rect(Rect2((S.x - bw) * 0.5, S.y * 0.5 + 24, bw, 8), Color(0.2, 0.18, 0.35))
	draw_rect(Rect2((S.x - bw) * 0.5, S.y * 0.5 + 24, bw * done, 8), Color(0.85, 0.8, 1.0))
	var t := "夢境載入中…"
	_txt(Vector2(0, S.y * 0.5), t, 30, Color(0.85, 0.8, 1.0), HORIZONTAL_ALIGNMENT_CENTER, S.x, 6)

## Story chatter: who is talking and what they say, under the bars (top-left, out of the way).
func _draw_radio(p: Vector2, w: float) -> void:
	if world.radio_line.is_empty():
		return
	var cast: Dictionary = world.Story.CAST
	var who: String = world.radio_line[0]
	var text: String = world.radio_line[1]
	var a := clampf(world.radio_t * 3.0, 0.0, 1.0)
	var ts := _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w - 58.0, 16)
	var h := maxf(52.0, ts.y + 34.0)
	draw_rect(Rect2(p, Vector2(w, h)), Color(0.05, 0.04, 0.1, 0.72 * a))
	var col: Color = cast[who]["col"] if cast.has(who) else Color(0.8, 0.8, 0.9)
	draw_rect(Rect2(p, Vector2(4, h)), Color(col, a))
	var c := p + Vector2(26, 26)
	draw_circle(c, 17.0, Color(col.darkened(0.55), a))
	draw_arc(c, 17.0, 0, TAU, 28, Color(col, a), 2.0)
	var nm: String = cast[who]["name"] if cast.has(who) else ""
	_txt(c + Vector2(-17, 7), nm.substr(0, 1), 20, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, 34, 6)
	_txt(p + Vector2(52, 20), nm, 15, Color(col, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	draw_multiline_string_outline(_font, p + Vector2(52, 41), text, HORIZONTAL_ALIGNMENT_LEFT, w - 58.0, 16, -1, 6, Color(0, 0, 0, 0.7 * a))
	draw_multiline_string(_font, p + Vector2(52, 41), text, HORIZONTAL_ALIGNMENT_LEFT, w - 58.0, 16, -1, Color(1, 1, 1, a))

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
	if world.warm_frames > 0:
		_draw_warm()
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
	if world._focus_s > 0.02:
		var fk: float = world._focus_s
		draw_rect(Rect2(Vector2.ZERO, S), Color(0.02, 0.06, 0.2, 0.32 * fk))
		_vignette(Color(0.0, 0.02, 0.1, 0.85 * fk))
		_vignette(Color(0.4, 0.9, 1.0, 0.25 * fk))
		var c2 := S * 0.5
		for i in 40:
			var ang := TAU * i / 40.0
			var dv2 := Vector2(cos(ang), sin(ang))
			draw_line(c2 + dv2 * S.length() * 0.3, c2 + dv2 * S.length() * 0.6, Color(0.7, 0.95, 1.0, 0.25 * fk), 1.5)
		_txt(Vector2(0, S.y * 0.2), "— 子 彈 時 間 —", 26, Color(0.7, 0.95, 1.0, fk), HORIZONTAL_ALIGNMENT_CENTER, S.x, 6)
	if p.hp < 30.0 and world.phase == "play":
		_vignette(Color(1.0, 0.0, 0.1, 0.12 + 0.12 * sin(Time.get_ticks_msec() * 0.009)))
	if world.perfect_buff > 0.0:
		_vignette(Color(1.0, 0.85, 0.3, 0.18 + 0.08 * sin(Time.get_ticks_msec() * 0.01)))
	# bars
	var bw := minf(260.0, S.x * 0.42)
	_bar(Vector2(safe_l, safe_t), bw, 22, p.hp / p.hp_max, Color(0.95, 0.35, 0.5), "夢光 %d" % int(maxf(p.hp, 0.0)))
	var gcol := Color(0.4, 0.9, 1.0) if p.gas > 25.0 else (Color(1.0, 0.5, 0.3) if int(Time.get_ticks_msec() / 200) % 2 == 0 else Color(0.6, 0.3, 0.2))
	_bar(Vector2(safe_l, safe_t + 28), bw, 18, p.gas / 100.0, gcol, "星塵" if p.gas > 25.0 else "星塵不足！放開手可恢復")
	var dash_ok: bool = p.dash_cd <= 0.0
	_txt(Vector2(safe_l, safe_t + 66), "閃避 OK" if dash_ok else "閃避 冷卻中", 14, Color(0.85, 0.7, 1.0) if dash_ok else Color(0.5, 0.45, 0.6))
	# wave / tower
	var giants: int = world.alive_giants().size() + world._spawn_queue.size()
	var tw := minf(220.0, S.x * 0.3)
	var narrow := safe_l + bw + 12.0 > (S.x - tw) * 0.5
	var wy := safe_t + (60.0 if narrow else 0.0)
	# portrait: below the wave title, tower bar and boss bar; landscape: under the left bars
	var boss_up := false
	for g in world.alive_giants():
		boss_up = boss_up or g.is_boss()
	if narrow:
		_draw_radio(Vector2(safe_l, wy + (190.0 if boss_up else 64.0)), S.x - safe_l * 2.0)
	else:
		_draw_radio(Vector2(safe_l, safe_t + 84), minf(430.0, S.x * 0.32))
	_txt(Vector2(0, wy + 16), "第 %d / %d 波 · 巨夢 %d" % [world.wave + 1, world.waves.size(), giants], 18, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	var tcol := Color(1.0, 0.82, 0.45) if world.warn_t <= 0.0 or int(Time.get_ticks_msec() / 150) % 2 == 0 else Color(1, 0.3, 0.3)
	_bar(Vector2((S.x - tw) * 0.5, wy + 24), tw, 16, world.tower_hp / 100.0, tcol, "夢燈塔")
	if world.warn_t > 0.0:
		_txt(Vector2(0, wy + 62), "夢燈塔受到攻擊！", 18, Color(1, 0.45, 0.4), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# boss health + what it is doing
	for g in world.alive_giants():
		if g.is_boss():
			var tot := 0.0
			var have := 0.0
			for c in g.cores:
				tot += float(c["max"])
				if c["alive"]:
					have += maxf(0.0, float(c["hp"]))
			var bwid := minf(420.0, S.x * 0.6)
			var by := wy + 84.0
			_bar(Vector2((S.x - bwid) * 0.5, by), bwid, 18, have / maxf(tot, 1.0), Color(0.55, 0.45, 1.0), "永夜之王")
			var note := ""
			if g.spikes_up():
				note = "背上長刺！現在斬後頸會受傷——等刺收起來，或砍腳踝"
			elif g.state == "windup" and g.attack_kind == "leap":
				note = "牠要跳過來了！離開橘圈"
			elif g.state == "windup" and g.attack_kind == "throw":
				note = "牠要丟碎塊！看準時機閃避"
			elif g.arm_broken.size() < 2:
				note = "先斬兩肩的夢核（斷臂），後頸才會露出"
			if note != "":
				_txt(Vector2(0, by + 40), note, 17, Color(1.0, 0.7, 0.55), HORIZONTAL_ALIGNMENT_CENTER, S.x)
			break
	# combo + speed
	var rx: float = S.x - Platform.safe["right"] - 14.0
	if world.combo > 1:
		var k := 1.0 + clampf(world.combo_t - 5.6, 0.0, 0.4)
		# scale with a transform, not the font size (new sizes re-rasterize glyphs = hitches)
		var piv := Vector2(rx, safe_t + 22)
		draw_set_transform(piv * (1.0 - k), 0.0, Vector2(k, k))
		_txt(Vector2(rx - 300, safe_t + 30), "%d 連斬" % world.combo, 30, UI.C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 300)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_txt(Vector2(rx - 300, safe_t + 56), "%d m/s" % int(spd), 16, Color(0.7, 0.95, 1.0) if spd < 30.0 else Color(1.0, 0.6, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 300)
	_txt(Vector2(rx - 300, safe_t + 78), "分數 %d" % world.score, 17, UI.C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	# crosshair
	var cc := S * 0.5
	var ok: bool = world.aim_ok
	var ccol := Color(0.5, 1.0, 1.0) if ok else Color(1, 0.4, 0.4, 0.7)
	if world.aim_core:
		ccol = Color(1.0, 0.85, 0.3)
	draw_arc(cc, 12.0 if world.aim_core else 9.0, 0, TAU, 20, ccol, 2.5)
	draw_circle(cc, 2.0, ccol)
	for k in 4:
		var dv := Vector2.from_angle(PI / 2.0 * k)
		draw_line(cc + dv * 14.0, cc + dv * 20.0, ccol, 2.0)
	if ok:
		_txt(cc + Vector2(16, 24), ("夢核 %.0fm" if world.aim_core else "%.0fm") % world.aim_dist, 14, ccol)
	elif not p.hooked:
		_txt(cc + Vector2(16, 24), "勾不到", 14, ccol)
	# every giant gets a distance tag, even behind buildings
	for g in world.alive_giants():
		if g == world.lock_giant:
			continue
		var top: Vector3 = g.global_position + Vector3(0, g.H * 1.05, 0)
		_dot(top, "%dm" % int(p.global_position.distance_to(g.global_position)), Color(0.85, 0.75, 1.0, 0.8))
	# ankles of nearby giants
	for g in world.alive_giants():
		if g.state == "kneel" or g.ankle_cd > 0.0:
			continue
		for side: int in [-1, 1]:
			var ap: Vector3 = g.ankle_pos(side)
			if p.global_position.distance_to(ap) < 45.0:
				_dot(ap, "腳踝", Color(0.5, 0.9, 1.0))
	# lock marker
	if world.lock_core != null and is_instance_valid(world.lock_giant):
		var cp: Vector3 = world.lock_giant.core_pos(world.lock_core)
		var d: float = world.core_dist()
		var zone: String = world.strike_zone
		var mcol := Color(1.0, 0.85, 0.35)
		var lab := "%.1fm" % d
		match zone:
			"perfect":
				mcol = Color(0.4, 1.0, 0.5)
				lab = "放開！"
			"good":
				mcol = Color(1.0, 0.95, 0.6)
				lab = "再近一點…"
			"front":
				mcol = Color(1.0, 0.35, 0.35)
				lab = "繞到背後！"
			"guard":
				mcol = Color(1.0, 0.35, 0.35)
				lab = "護住了！"
		if world.lock_giant.state == "kneel":
			lab = "" if zone == "" else lab
		_marker(cp, lab, mcol, true)
		_strike_ring(cp, d, zone)
	# floating score popups
	for pp in world.popups:
		var wp: Vector3 = pp["p"] + Vector3(0, 2.5 * float(pp["t"]), 0)
		if world.camera.is_position_behind(wp):
			continue
		var spp: Vector2 = world.camera.unproject_position(wp) * (S / world.camera.get_viewport().get_visible_rect().size)
		var pc: Color = pp["col"]
		pc.a = clampf(1.0 - (float(pp["t"]) - 0.35) / 0.45, 0.0, 1.0)
		var fsz := 30 if float(pp["k"]) > 1.2 else 22
		_txt(spp + Vector2(-200, 0), pp["text"], fsz, pc, HORIZONTAL_ALIGNMENT_CENTER, 400, 6)
	# open napes: big gold call-out with a countdown ring while a giant kneels
	for g in world.alive_giants():
		if g.state == "kneel" and g.nape_core() != null:
			var np: Vector3 = g.core_pos(g.nape_core())
			if not world.camera.is_position_behind(np):
				var sp: Vector2 = world.camera.unproject_position(np) * (S / world.camera.get_viewport().get_visible_rect().size)
				var left := clampf(g.st_t / g.kneel_max, 0.0, 1.0)
				var pr := 34.0 + 6.0 * sin(Time.get_ticks_msec() * 0.015)
				draw_arc(sp, pr, 0.0, TAU, 40, Color(0, 0, 0, 0.35), 7.0)
				draw_arc(sp, pr, -PI / 2.0, -PI / 2.0 + TAU * left, 40, Color(1.0, 0.82, 0.3), 7.0)
				var f := get_theme_default_font()
				var fs := 30
				var txt := "後頸露出！"
				var ntw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string_outline(f, sp + Vector2(-ntw * 0.5, pr + 36.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.2, 0.08, 0.0))
				draw_string(f, sp + Vector2(-ntw * 0.5, pr + 36.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.85, 0.35))
	# green edge flash when you slip behind a giant
	if world.behind_cue > 0.0:
		var bc := Color(0.4, 1.0, 0.5, 0.45 * world.behind_cue)
		var ew := 26.0
		draw_rect(Rect2(0, 0, S.x, ew), bc)
		draw_rect(Rect2(0, S.y - ew, S.x, ew), bc)
		draw_rect(Rect2(0, 0, ew, S.y), bc)
		draw_rect(Rect2(S.x - ew, 0, ew, S.y), bc)
	# danger arrows for attacks aimed at you
	for g in world.alive_giants():
		if g.state == "windup":
			var tp: Vector3 = g.target_point
			var inside: bool = p.hand().distance_to(tp) < g.danger_r * 1.5 or g.attack_kind in ["stomp", "leap"]
			if inside:
				_marker(tp, "!", Color(1.0, 0.25, 0.25), false)
				pass
	# slash arc across the screen + blood on the lens
	if world.slash_arc_t > 0.0:
		var ak: float = world.slash_arc_t / 0.3
		var c3 := S * 0.5
		var rad := S.length() * 0.42
		var a0: float = world.slash_arc_a + PI * 0.15
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 25:
			var f := float(i) / 24.0
			var ang: float = a0 + f * PI * 0.7
			var wdt := sin(f * PI) * 26.0 * ak
			outer.append(c3 + Vector2(cos(ang), sin(ang)) * (rad + wdt) - Vector2(0, rad * 0.55))
			inner.append(c3 + Vector2(cos(ang), sin(ang)) * (rad - wdt * 0.3) - Vector2(0, rad * 0.55))
		inner.reverse()
		var poly := outer + inner
		draw_colored_polygon(poly, Color(1, 1, 1, 0.85 * ak))
	for sp in world.splats:
		var sa := clampf(float(sp["t"]) / 1.6, 0.0, 1.0)
		var spp: Vector2 = sp["p"] * S
		var sr: float = sp["r"]
		var bc := Color(0.5, 0.02, 0.06, 0.75 * sa)
		draw_circle(spp, sr, bc)
		var seedv := int(sp["r"] * 13.0)
		for j in 5:
			var ang2 := float((seedv * (j + 3)) % 628) / 100.0
			draw_circle(spp + Vector2(cos(ang2), sin(ang2)) * sr * (1.0 + 0.25 * j), sr * (0.35 - j * 0.05), bc)
		draw_rect(Rect2(spp.x - sr * 0.12, spp.y, sr * 0.24, sr * (1.6 - sa) * 1.5), bc)
	# DANGER: whole screen says it, no reading needed
	if world.danger_on > 0.0 and world.grab_giant == null:
		var dk: float = world.danger_on
		var pulse2 := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
		draw_rect(Rect2(Vector2.ZERO, S), Color(1.0, 0.0, 0.05, 0.16 * dk + 0.08 * pulse2 * dk))
		_vignette(Color(1.0, 0.0, 0.0, 0.7 * dk))
		var touch3: bool = screen != null and screen.touch_mode
		var big := "閃避！" if touch3 else "閃避！ 右鍵"
		var bk := 1.0 + 0.12 * pulse2
		var bp := Vector2(S.x * 0.5, S.y * 0.5 - 50)
		draw_set_transform(bp * (1.0 - bk), 0.0, Vector2(bk, bk))
		_txt(Vector2(0, S.y * 0.5 - 30), big, 64 if S.x > 600 else 52, Color(1, 1, 1, dk), HORIZONTAL_ALIGNMENT_CENTER, S.x, 12)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# demo caption
	if world.demo != null and world.demo.caption != "":
		var dm = world.demo
		var ca := clampf(dm.cap_t * 4.0, 0.0, 1.0)
		var bw2 := minf(S.x - 24.0, 640.0)
		var bx := (S.x - bw2) * 0.5
		var by: float = Platform.safe["top"] + 96.0
		draw_rect(Rect2(bx, by, bw2, 92), Color(0.04, 0.02, 0.1, 0.82 * ca))
		draw_rect(Rect2(bx, by, bw2, 92), Color(1.0, 0.85, 0.4, 0.9 * ca), false, 2.0)
		var head := ("示範 %d/5　" % dm.step if dm.step >= 1 and dm.step <= 5 else "示範　")
		_txt(Vector2(bx, by + 38), head + dm.caption, 26 if S.x > 600 else 21, Color(1.0, 0.9, 0.5, ca), HORIZONTAL_ALIGNMENT_CENTER, bw2, 6)
		if dm.sub != "":
			_txt(Vector2(bx, by + 72), dm.sub, 18 if S.x > 600 else 16, Color(1, 1, 1, ca), HORIZONTAL_ALIGNMENT_CENTER, bw2)
		if screen != null and not screen.touch_mode:
			_txt(Vector2(bx, by + 112), "按 Enter 跳過示範", 15, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, bw2)
	# banner
	if world.big_t > 0.0 and world.big_text != "":
		var a2 := clampf(world.big_t * 2.5, 0.0, 1.0)
		var col: Color = world.big_col
		col.a = a2
		_txt(Vector2(0, S.y * 0.3), world.big_text, 46 if S.x > 700 else 36, col, HORIZONTAL_ALIGNMENT_CENTER, S.x, 10)
		if world.big_sub != "":
			_txt(Vector2(0, S.y * 0.3 + 34), world.big_sub, 20, Color(1, 1, 1, a2), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# toast / near miss / grab
	if world.toast_t > 0.0 and world.toast != "":
		var tc: Color = world.toast_col
		tc.a = clampf(world.toast_t * 3.0, 0.0, 1.0)
		_txt(Vector2(0, S.y * 0.5 + 96), world.toast, 22, tc, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	if world.near_t > 0.0:
		_txt(Vector2(0, S.y * 0.5 - 70), "擦身而過！ +50", 22, Color(0.6, 1.0, 1.0, clampf(world.near_t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	if world.grab_giant != null:
		var w := minf(320.0, S.x * 0.6)
		var gx := (S.x - w) * 0.5
		var gy := S.y * 0.58
		var touch2: bool = screen != null and screen.touch_mode
		_txt(Vector2(0, gy - 14), "連打「飛」掙脫！" if touch2 else "連打左鍵（或空白鍵）掙脫！", 30, Color(1.0, 0.7, 0.3), HORIZONTAL_ALIGNMENT_CENTER, S.x, 8)
		draw_rect(Rect2(gx, gy, w, 22), Color(0.05, 0.03, 0.1, 0.85))
		draw_rect(Rect2(gx + 2, gy + 2, (w - 4) * clampf(float(world.mash) / float(world.mash_need), 0.0, 1.0), 18), Color(0.5, 1.0, 0.6))
		draw_rect(Rect2(gx, gy + 26, w * clampf(world.grab_t / 1.8, 0.0, 1.0), 6), Color(1.0, 0.35, 0.3))
	if world.white_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, S), Color(1, 1, 1, world.white_flash * 0.45))
	# contextual coach line
	if world.kills < 3 and world.phase == "play" and world.grab_giant == null and world.demo == null:
		var tip := ""
		var touch: bool = screen != null and screen.touch_mode
		if world.lock_giant == null:
			tip = "巨夢正在靠近……"
		elif not p.hooked:
			tip = "鏡頭已鎖定巨夢：按住「飛」射過去，用左搖桿繞到背後" if touch and world.lock_cam else ("拖曳右半邊畫面瞄準，按住「飛」射出月光絲" if touch else "滑鼠瞄準建築或巨夢，按住左鍵射出月光絲（F 鎖定）")
		elif world.lock_giant.state == "kneel":
			tip = "牠跪下了！瞄準金色夢核，按住飛過去"
		elif world.strike_zone == "front":
			tip = ("正面會被擋下！按住時推左搖桿繞到背後，或砍腳踝" if touch else "正面會被擋下！按住時按 A/D 繞到背後，或砍腳踝")
		elif world.strike_zone == "perfect":
			tip = "就是現在——放開！"
		else:
			tip = "準心對準金色夢核（變金色）按住，外圈變綠時「放開」"
		_txt(Vector2(0, S.y * 0.5 + 40), tip, 18, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	if screen != null:
		if screen.touch_mode:
			_draw_touch()
		elif show_help and world.demo == null:
			_draw_help()
		if not screen.touch_mode and not screen.captured and world.phase == "play" and world.running:
			_txt(Vector2(0, S.y - Platform.safe["bottom"] - (200.0 if show_help else 90.0)), "點一下畫面可用滑鼠轉視角", 16, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, S.x)

## Shrinking ring around the weak point: matches the fixed target ring when it is time to let go.
func _strike_ring(wp: Vector3, d: float, zone: String) -> void:
	var cam: Camera3D = world.camera
	if cam.is_position_behind(wp) or d > 40.0:
		return
	var sp := cam.unproject_position(wp)
	var vp := cam.get_viewport().get_visible_rect().size
	if vp.x > 0:
		sp *= size / vp
	var target_r: float = world.perfect_r() * 5.0
	var r := clampf(d * 5.0, 8.0, 200.0)
	var col := Color(0.4, 1.0, 0.5) if zone == "perfect" else (Color(1.0, 0.35, 0.35) if zone == "front" else Color(1.0, 0.85, 0.35))
	draw_arc(sp, target_r, 0, TAU, 40, Color(0.4, 1.0, 0.5, 0.7), 3.0)
	draw_arc(sp, r, 0, TAU, 48, Color(col.r, col.g, col.b, 0.9), 2.5 if zone == "perfect" else 2.0)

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

func _dot(wp: Vector3, label: String, col: Color) -> void:
	var cam: Camera3D = world.camera
	if cam.is_position_behind(wp):
		return
	var sp := cam.unproject_position(wp)
	var vp := cam.get_viewport().get_visible_rect().size
	if vp.x > 0:
		sp *= size / vp
	draw_arc(sp, 9.0, 0, TAU, 16, col, 2.0)
	_txt(sp + Vector2(-30, 24), label, 13, col, HORIZONTAL_ALIGNMENT_CENTER, 60)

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
		"滑鼠瞄準，按住左鍵（或空白鍵）：射絲飛過去　放開：斬擊",
		"繞到背後，綠圈時放開＝完美斬擊 · 砍腳踝讓巨夢跪下",
		"畫面變慢變紅 → 按右鍵（或 Shift）閃避＝完美閃避",
		"被抓住時連打左鍵掙脫 · 擦過建築加分、撞牆受傷",
		"F：鎖定視角（鏡頭跟著巨夢）· 護頸時別斬 · Esc 暫停",
	]
	var x: float = Platform.safe["left"] + 12.0
	var y: float = S.y - Platform.safe["bottom"] - 14.0 - lines.size() * 20.0
	draw_rect(Rect2(x - 6, y - 18, 470, lines.size() * 20.0 + 10), Color(0.04, 0.03, 0.1, 0.55))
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
		if float(b["r"]) <= 0.0:
			continue
		var held: bool = sc.btn_down.get(b["id"], false)
		var col: Color = b["col"]
		if b["id"] == "dash" and world.danger_on > 0.5:
			var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
			var rr: float = float(b["r"]) * (1.35 + 0.15 * pulse)
			draw_circle(b["pos"], rr, Color(1.0, 0.2, 0.2, 0.55 + 0.3 * pulse))
			draw_arc(b["pos"], rr + 10.0, 0, TAU, 40, Color(1, 1, 1, 0.9), 4.0)
			_txt(b["pos"] + Vector2(-rr, 10), "閃避！", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, rr * 2.0)
			continue
		draw_circle(b["pos"], b["r"], Color(col.r, col.g, col.b, 0.55 if held else 0.28))
		draw_arc(b["pos"], b["r"], 0, TAU, 32, Color(col.r, col.g, col.b, 0.9), 2.5)
		_txt(b["pos"] + Vector2(-b["r"], 8), b["label"], 22 if b["r"] > 40 else 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, b["r"] * 2.0)
