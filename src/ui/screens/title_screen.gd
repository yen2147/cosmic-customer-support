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
	var case_l := UI.label("CASE #000000 · " + ("STATUS: NOT CREATED" if Loc.lang == "en" else "狀態：未建立"), 15, UI.C_GLITCH, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(case_l)
	var title := UI.label(Loc.UI["title"][0], 60, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_shadow_color", UI.C_GLITCH)
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 0)
	vb.add_child(title)
	var sub := UI.label(Loc.UI["subtitle"][0] + "  ·  " + Loc.UI["title"][1], 22, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)
	var genre := UI.label("Turn-based card roguelike" if Loc.lang == "en" else "回合制卡牌冒險 · Roguelike", 17, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(genre)
	var chars := HBoxContainer.new()
	chars.alignment = BoxContainer.ALIGNMENT_CENTER
	chars.add_theme_constant_override("separation", 18)
	var art_k := 0.5 if Platform.landscape else 1.0
	var row_items := [["player", 6.0 * art_k], ["vs", 0.0], ["late_notice", 4.5 * art_k], ["eternal_monday", 4.5 * art_k]]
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
		["stamp", "You're cosmic customer support. Use CARDS to deal with absurd complaints." if en else "你是宇宙客服：用「卡牌」打發荒謬客訴"],
		["i_glitch", "Break reality to 100% and rewrite a law of physics." if en else "把現實搞壞到 100，就能改寫一條宇宙規則"],
		["n_boss", "Climb the floors and beat the boss: the Eternal Monday." if en else "一路往上，打倒魔王「永恆星期一」"],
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
				Overlays.toast(overlay_parent(), "Save could not be loaded" if Loc.lang == "en" else "存檔無法讀取", UI.C_WARN), 26, Color("2f6f5a")))
	btns.add_child(UI.button(Loc.t("new_run"), func(): _start(-1), 26, Color("6a2f7a") if Game.has_saved_run() else Color("2f6f5a")))
	btns.add_child(UI.button(Loc.t("how_to"), _handbook, 22))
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
	if Platform.landscape:
		btns.add_child(seed_row)
	if Platform.is_desktop and not Platform.is_web:
		btns.add_child(UI.button(Loc.t("quit"), func(): get_tree().quit(), 20))
	lower.add_child(btns)
	if Platform.landscape:
		pitch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btns.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if OS.has_feature("web_ios"):
		vb.add_child(UI.label("No sound? Turn off the iPhone silent switch." if en else "沒有聲音？請關閉 iPhone 的靜音開關", 15, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UI.expand_spacer())
	var m: Dictionary = Game.meta
	var stats := ("Shifts %d · Cleared %d · Best floor %d" % [int(m["runs"]), int(m["wins"]), int(m["best_floor"])]) if Loc.lang == "en" else ("值班 %d 次 · 通關 %d 次 · 最高樓層 %d" % [int(m["runs"]), int(m["wins"]), int(m["best_floor"])])
	vb.add_child(UI.label(stats, 16, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var Meta = load("res://src/data/meta.gd")
	var rk: int = Game.rank()
	var pr: Array = Meta.xp_to_next(int(m.get("xp", 0)))
	var u: Dictionary = Meta.next_unlock(rk)
	var rank_t := ("Rank %d" % rk) if en else ("職級 %d" % rk)
	if not u.is_empty():
		rank_t += ("  ·  next: %s (%d XP)" % [Loc.pick(u, "name"), int(pr[1]) - int(pr[0])]) if en else ("  ·  下一個解鎖：%s（還差 %d XP）" % [Loc.pick(u, "name"), int(pr[1]) - int(pr[0])])
	var rl := UI.label(rank_t, 16, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(rl)
	vb.add_child(UI.label("v%s · Godot · Font: Cubic 11 (free license)" % Game.VERSION, 13, Color("5a5478"), HORIZONTAL_ALIGNMENT_CENTER))

func _start(seed_value: int) -> void:
	Audio.sfx("click")
	Game.goto("draft", {"seed": seed_value})

func _handbook() -> void:
	var en := Loc.lang == "en"
	var body := ""
	if en:
		body = "GOAL: climb the floors and defeat the boss, the Eternal Monday.\n\n1. Play cards to bring a customer's HP to 0 = case closed.\n2. The icon above an enemy shows its NEXT move. Sword = it will hit you.\n3. 3 Energy per turn. When it's gone, press END TURN. Blue Block soaks up damage.\n4. The yellow \"! Wants\" tag: do what it asks, the enemy skips a turn and you get paid.\n5. Purple cards raise REALITY GLITCH. At 100, rewrite a law of physics for this fight.\n6. Win fights to add new cards. Lose and you start a new shift (the story continues)."
	else:
		body = "目標：一路往上，打倒魔王「永恆星期一」。\n\n1. 打出卡牌，把客戶的生命打到 0 ＝ 結案。\n2. 敵人頭上的圖示是他「下回合」要做的事，劍＝要打你。\n3. 每回合 3 點能量，用完就按「結束回合」。藍色格擋可以擋傷害。\n4. 黃色「! 訴求」：照做的話，客戶會暫停一回合，你還有獎金。\n5. 紫色卡會提升「現實崩壞指數」，滿 100 可以改寫一條宇宙規則。\n6. 打贏可以挑新卡，牌組越來越強。輸了就重新值班（故事會延續）。"
	Overlays.info(overlay_parent(), Loc.t("how_to"), body, "i_lanyard")
