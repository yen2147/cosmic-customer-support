extends "res://src/ui/screens/screen_base.gd"

func build() -> void:
	Audio.music("office")
	var vb := content_root(8 if Platform.landscape else 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.add_child(UI.expand_spacer())
	var snd := UI.button("", func(): pass, 18)
	var upd := func():
		snd.text = ("♪ Sound OFF" if Loc.lang == "en" else "♪ 聲音：關") if Game.settings["mute"] else ("♪ Sound ON" if Loc.lang == "en" else "♪ 聲音：開")
	upd.call()
	snd.pressed.connect(func():
		Game.settings["mute"] = not Game.settings["mute"]
		Game.apply_settings()
		Game.save_settings()
		upd.call())
	top.add_child(snd)
	top.add_child(UI.button("II", func(): Game.main.open_settings(), 20))
	vb.add_child(top)
	vb.add_child(UI.expand_spacer())
	var case_l := UI.label("DREAM #0 · " + ("WARDEN: UNKNOWN" if Loc.lang == "en" else "守夢人：未知"), 15, UI.C_GLITCH, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(case_l)
	var title := UI.label(Loc.UI["title"][0], 48 if Platform.landscape else 60, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_shadow_color", UI.C_GLITCH)
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 0)
	vb.add_child(title)
	var sub := UI.label(Loc.UI["subtitle"][0] + "  ·  " + Loc.UI["title"][1], 22, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)
	var genre := UI.label("Sky-flight action roguelite" if Loc.lang == "en" else "高空飛行斬夢 · Roguelite", 17, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(genre)
	var chars := HBoxContainer.new()
	chars.alignment = BoxContainer.ALIGNMENT_CENTER
	chars.add_theme_constant_override("separation", 18)
	var art_k := 0.5 if Platform.landscape else 1.0
	var row_items := [["player", 6.0 * art_k], ["vs", 0.0], ["monday_clone", 4.0 * art_k], ["eternal_monday", 4.5 * art_k]]
	for pair in row_items:
		if pair[0] == "vs":
			var vs := UI.label("VS", 34, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
			vs.add_theme_color_override("font_outline_color", UI.C_EDGE)
			vs.add_theme_constant_override("outline_size", 8)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chars.add_child(vs)
			continue
		var ic := UI.icon(pair[0], pair[1])
		ic.size_flags_vertical = Control.SIZE_SHRINK_END
		chars.add_child(ic)
		var tw := ic.create_tween().set_loops()
		tw.tween_property(ic, "modulate", Color(1, 1, 1, 1), 0.01)
		tw.tween_interval(randf_range(1.5, 3.0))
		tw.tween_property(ic, "modulate", Color(1.4, 0.8, 1.4, 1), 0.05)
		tw.tween_property(ic, "modulate", Color(1, 1, 1, 1), 0.08)
	vb.add_child(chars)
	# One-glance pitch: what you are, what you do, what you're aiming for.
	var pitch := UI.panel(Color(0.08, 0.06, 0.16, 0.9), 3)
	pitch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	pitch.add_child(pv)
	var en := Loc.lang == "en"
	var lines := [
		["i_cord", "Fly 360° over a floating city and slash GIANT nightmares. Chain slashes for COMBOS." if en else "在漂浮的眠城上空 360° 自由飛行，斬開巨大的惡夢，衝高連斬"],
		["i_glitch", "Let the dream collapse to 100 and rewrite one of its laws." if en else "夢境崩壞到 100，就能改寫一條夢境法則"],
		["n_boss", "Hold the Lighthouse until dawn and defeat the King of Endless Night." if en else "守住夢燈塔撐到天亮，打倒「永夜之王」"],
	]
	for ln in lines:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		hb.add_child(UI.icon(ln[0], 2.0))
		var l := UI.wrap_label(ln[1], 18, UI.C_TEXT)
		l.custom_minimum_size = Vector2(minf(420.0, Platform.logical_size().x - 110.0), 0)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(l)
		pv.add_child(hb)
	var lower: BoxContainer = HBoxContainer.new() if Platform.landscape else VBoxContainer.new()
	lower.alignment = BoxContainer.ALIGNMENT_CENTER
	lower.add_theme_constant_override("separation", 24 if Platform.landscape else 14)
	lower.add_child(pitch)
	vb.add_child(lower)
	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 8 if Platform.landscape else 12)
	btns.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btns.custom_minimum_size = Vector2(minf(400.0, Platform.logical_size().x - 60.0), 0)
	if Game.has_saved_run():
		btns.add_child(UI.button(Loc.t("continue"), func():
			if Game.continue_run():
				Game.resume_run()
			else:
				Overlays.toast(overlay_parent(), "Save could not be loaded" if Loc.lang == "en" else "存檔無法讀取", UI.C_WARN), 22 if Platform.landscape else 26, Color("2f6f5a")))
	var b3 := UI.button("⚔ 3D 試玩版 BETA" if not en else "⚔ 3D PROTOTYPE (BETA)", func():
		Audio.sfx("click")
		Game.main.show_screen("proto3d", {}), 22 if Platform.landscape else 26, Color("8a5a1f"))
	btns.add_child(b3)
	btns.add_child(UI.button(Loc.t("new_run"), func(): _start(-1), 22 if Platform.landscape else 26, Color("6a2f7a") if Game.has_saved_run() else Color("2f6f5a")))
	btns.add_child(_daily_button())
	var help_row := HBoxContainer.new()
	help_row.add_theme_constant_override("separation", 8)
	var tb := UI.button("Training" if en else "新人訓練", func():
		Audio.sfx("click")
		Game.start_training(), 22, Color("2f5a6f"))
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_row.add_child(tb)
	var hbtn := UI.button(Loc.t("how_to"), _handbook, 22)
	hbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_row.add_child(hbtn)
	btns.add_child(help_row)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	var seed_edit := LineEdit.new()
	seed_edit.placeholder_text = Loc.t("seed") + " (optional)" if Loc.lang == "en" else Loc.t("seed") + "（可留空）"
	seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_edit.add_theme_font_size_override("font_size", 18)
	seed_edit.custom_minimum_size = Vector2(0, 44)
	seed_row.add_child(seed_edit)
	seed_row.add_child(UI.button("→", func():
		var t := seed_edit.text.strip_edges()
		if t.is_valid_int():
			_start(int(t))
		elif t != "":
			_start(absi(t.hash()) % 1000000000)
		else:
			_start(-1), 20))
	if Platform.landscape and not Platform.is_web:
		btns.add_child(seed_row)
	if Platform.is_desktop and not Platform.is_web:
		seed_row.add_child(UI.button(Loc.t("quit"), func(): get_tree().quit(), 18))
		if not seed_row.is_inside_tree() and seed_row.get_parent() == null:
			btns.add_child(seed_row)
	lower.add_child(btns)
	if Platform.landscape:
		pitch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btns.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if OS.has_feature("web_ios"):
		vb.add_child(UI.label("No sound? Turn off the iPhone silent switch." if en else "沒有聲音？請關閉 iPhone 的靜音開關", 15, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UI.expand_spacer())
	var m: Dictionary = Game.meta
	var stats := ("Nights %d · Dawns %d · Best night %d" % [int(m["runs"]), int(m["wins"]), int(m["best_floor"])]) if Loc.lang == "en" else ("守夜 %d 次 · 迎來天亮 %d 次 · 最遠第 %d 夜" % [int(m["runs"]), int(m["wins"]), int(m["best_floor"])])
	vb.add_child(UI.label(stats, 16, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var Meta = load("res://src/data/meta.gd")
	var rk: int = Game.rank()
	var pr: Array = Meta.xp_to_next(int(m.get("xp", 0)))
	var u: Dictionary = Meta.next_unlock(rk)
	var rank_t := ("Rank %d" % rk) if en else ("守夢階級 %d" % rk)
	if not u.is_empty():
		rank_t += ("  ·  next: %s (%d XP)" % [Loc.pick(u, "name"), int(pr[1]) - int(pr[0])]) if en else ("  ·  下一個解鎖：%s（還差 %d XP）" % [Loc.pick(u, "name"), int(pr[1]) - int(pr[0])])
	var rl := UI.label(rank_t, 16, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(rl)
	vb.add_child(UI.label("v%s · Godot · Font: Cubic 11 (free license)" % Game.VERSION, 13, Color("5a5478"), HORIZONTAL_ALIGNMENT_CENTER))

func _start(seed_value: int) -> void:
	Audio.sfx("click")
	if not Game.training_done() and seed_value < 0:
		Game.start_training()   # first time: learn by doing (2 short turns)
		return
	Game.goto("draft", {"seed": seed_value})

func _handbook() -> void:
	var en := Loc.lang == "en"
	var body := ""
	if en:
		body = "GOAL: hold the Dream Lighthouse through the night and defeat the King of Endless Night.\n\n1. Nightmares have swollen into GIANTS walking in from every side toward the Lighthouse.\n2. Drag anywhere for a joystick and fly in any direction. DASH auto-aims at a core; hold MOONTHREAD to orbit a giant (both burn stardust, which refills).\n3. Fly THROUGH a glowing core while your trail is GOLD to slash it. Slash them all to purify the giant. Each slash refreshes your dash: chain them!\n4. Purified giants drop star shards: fly through them for stardust (and sometimes Dream Light).\n5. Chain slashes for a COMBO; every 10 sets off a STARBURST. Red circle = a swat coming: get out!\n6. Giants reaching the Lighthouse, and hits, cost DREAM LIGHT. At 0 the light goes out.\n7. Each night has a timer and a PURIFY goal. More stars = better rewards.\n8. Hits and time raise DREAM COLLAPSE; at 100, rewrite a law of the dream."
	else:
		body = "目標：守住夢燈塔撐到天亮，打倒「永夜之王」。\n\n1. 惡夢膨脹成「巨夢」，從四面八方走向中央的夢燈塔。\n2. 在畫面上拖曳出現搖桿，往 360° 任意方向飛；「衝刺」自動瞄準夢核，按住「月光絲」繞著巨夢轉（都會耗星塵，星塵會回復）。\n3. 軌跡變「金色」時穿過發光的夢核就能斬開；斬光夢核＝淨化巨夢。每斬中一次，衝刺立刻再充能：連續衝起來！\n4. 淨化後會掉落「星屑」：飛過去收集，補充星塵（有時還能回復夢光）。\n5. 連續斬中會累積「連斬」，每 10 連斬引爆一次「流星爆發」。紅色圓圈＝巨夢要拍你，快離開！\n6. 巨夢撞上燈塔、被打中都會失去「夢光」，歸零燈塔就熄滅了。\n7. 每一夜有時間限制和「淨化目標」，星星越多獎勵越好。\n8. 被打中和時間會讓「夢境崩壞」上升，滿 100 可以改寫一條夢境法則。"
	Overlays.info(overlay_parent(), Loc.t("how_to"), body, "i_lanyard")


const Daily = preload("res://src/data/daily.gd")
const MetaD = preload("res://src/data/meta.gd")

func _daily_button() -> Button:
	var en := Loc.lang == "en"
	var d: Dictionary = Daily.ensure(Game.meta)
	var ready := 0
	for m in d["missions"]:
		if Daily.is_done(m) and not m["claimed"]:
			ready += 1
	if d["challenge_won"] and not d["challenge_claimed"]:
		ready += 1
	var t := "Daily missions & challenge" if en else "每日任務・今日挑戰"
	if ready > 0:
		t += ("  (%d to claim!)" % ready) if en else ("（%d 個可領取！）" % ready)
	var b := UI.button(t, _daily_panel, 20, Color("7a5a1a") if ready > 0 else Color("4a3a6a"))
	if ready > 0:
		var tw := b.create_tween().set_loops()
		tw.tween_property(b, "modulate", Color(1.25, 1.15, 0.8), 0.5)
		tw.tween_property(b, "modulate", Color.WHITE, 0.5)
	return b

func _daily_panel() -> void:
	Audio.sfx("click")
	var en := Loc.lang == "en"
	var d: Dictionary = Daily.ensure(Game.meta)
	var root := Overlays._dim(overlay_parent(), 0.7)
	var p := UI.panel(UI.C_PANEL2, 4)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var w := minf(600.0, Platform.logical_size().x - 28)
	p.custom_minimum_size = Vector2(w, 0)
	root.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	vb.add_child(UI.label(("Daily missions · %s" if en else "每日任務 · %s") % d["date"], 24, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UI.label("Progress counts across every night today. Resets at midnight." if en else "今天所有守夜都會累積進度，午夜重置。", 15, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var refresh := func():
		root.queue_free()
		Game.save_meta()
		rebuild()
		_daily_panel.call_deferred()
	for i in d["missions"].size():
		var m: Dictionary = d["missions"][i]
		var info: Dictionary = Daily.MISSIONS[m["id"]]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.label(Daily.label(m, en), 19, UI.C_TEXT))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 14)
		bar.max_value = float(info["goal"])
		bar.value = minf(float(m["prog"]), float(info["goal"]))
		bar.add_theme_stylebox_override("fill", UI.flat(UI.C_GOOD if Daily.is_done(m) else UI.C_ACCENT, 3))
		bar.add_theme_stylebox_override("background", UI.flat(Color("15112a"), 3))
		tv.add_child(bar)
		tv.add_child(UI.label("%d / %d  ·  +%d XP" % [mini(int(m["prog"]), int(info["goal"])), int(info["goal"]), int(info["xp"])], 14, UI.C_DIM))
		row.add_child(tv)
		var idx: int = i
		var cb: Button
		if m["claimed"]:
			cb = UI.button("Claimed" if en else "已領取", func(): pass, 16)
			cb.disabled = true
		elif Daily.is_done(m):
			cb = UI.button("Claim" if en else "領取", func():
				var r0 := Game.rank()
				var xp := Daily.claim(Game.meta, idx)
				Audio.sfx("coin")
				_claimed_toast(xp, r0)
				refresh.call(), 18, Color("2f6f5a"))
		else:
			cb = UI.button("—", func(): pass, 16)
			cb.disabled = true
		cb.custom_minimum_size = Vector2(96, 52)
		row.add_child(cb)
		vb.add_child(row)
	vb.add_child(UI.spacer(4))
	var c := Daily.challenge(d["date"])
	var tw: Dictionary = Daily.TWISTS[c["twist"]]
	var tr: Dictionary = MetaD.TRACKS[c["track"]]
	var cp := UI.panel(Color("3a1a50"), 3)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cp.add_child(cv)
	cv.add_child(UI.label(("Today's challenge: %s" if en else "今日挑戰：%s") % Loc.pick(tw, "name"), 21, UI.C_GLITCH))
	var dl := UI.wrap_label(("Same map for everyone today. Specialty: %s. %s" if en else "今天每個人都是同一張地圖。專長固定：%s。%s") % [Loc.pick(tr, "name"), Loc.pick(tw, "desc")], 16, UI.C_TEXT)
	cv.add_child(dl)
	cv.add_child(UI.label(("Best today: floor %d%s · clear reward +%d XP" if en else "今日最佳：第 %d 層%s · 通關獎勵 +%d XP") % [int(d["challenge_best"]), ("  ○ cleared" if en else "  ○ 已通關") if d["challenge_won"] else "", Daily.CHALLENGE_XP], 15, UI.C_DIM))
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	crow.add_child(UI.button("Take the challenge" if en else "挑戰今日關卡", func():
		root.queue_free()
		Audio.sfx("stamp")
		Game.start_daily_challenge(), 20, Color("6a2f7a")))
	if d["challenge_won"] and not d["challenge_claimed"]:
		crow.add_child(UI.button("Claim +%d XP" % Daily.CHALLENGE_XP if en else "領取 +%d XP" % Daily.CHALLENGE_XP, func():
			var r0 := Game.rank()
			d["challenge_claimed"] = true
			Game.meta["xp"] = int(Game.meta.get("xp", 0)) + Daily.CHALLENGE_XP
			Audio.sfx("coin")
			_claimed_toast(Daily.CHALLENGE_XP, r0)
			refresh.call(), 18, Color("2f6f5a")))
	cv.add_child(crow)
	vb.add_child(cp)
	if Game.has_saved_run():
		vb.add_child(UI.label("Starting the challenge replaces your saved run." if en else "注意：開始挑戰會取代目前存檔中的守夜。", 14, UI.C_WARN, HORIZONTAL_ALIGNMENT_CENTER))
	var close := UI.button(Loc.t("close"), func(): root.queue_free(), 20)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(close)

func _claimed_toast(xp: int, rank_before: int) -> void:
	var en := Loc.lang == "en"
	var r1 := Game.rank()
	var t := "+%d XP" % xp
	if r1 > rank_before:
		var u: Dictionary = MetaD.UNLOCKS.get(r1, {})
		t += ("  RANK UP! Rank %d" % r1) if en else ("  升職！職級 %d" % r1)
		if not u.is_empty():
			t += "\n" + (("Unlocked: %s" if en else "解鎖：%s") % Loc.pick(u, "name"))
	Overlays.toast(overlay_parent(), t, UI.C_GOLD, Vector2(-1, -1), 2.4)
