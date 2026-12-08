extends "res://src/ui/screens/screen_base.gd"

func build() -> void:
	Audio.music("office")
	var vb := content_root(14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := HBoxContainer.new()
	top.add_child(UI.expand_spacer())
	top.add_child(UI.button("II", func(): Game.main.open_settings(), 20))
	vb.add_child(top)
	vb.add_child(UI.expand_spacer())
	var case_l := UI.label("CASE #000000 · " + ("STATUS: NOT CREATED" if Loc.lang == "en" else "狀態：未建立"), 16, UI.C_GLITCH, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(case_l)
	var title := UI.label(Loc.UI["title"][0], 64 if not Platform.landscape else 72, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_shadow_color", UI.C_GLITCH)
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 0)
	vb.add_child(title)
	var sub := UI.label(Loc.UI["subtitle"][0] + "  ·  " + Loc.UI["title"][1], 22, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)
	vb.add_child(UI.label(Loc.UI["subtitle"][1], 18, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var chars := HBoxContainer.new()
	chars.alignment = BoxContainer.ALIGNMENT_CENTER
	chars.add_theme_constant_override("separation", 26)
	for pair in [["xiaoyin", 5.0], ["player", 6.0], ["meow", 5.0]]:
		var ic := UI.icon(pair[0], pair[1])
		chars.add_child(ic)
		var tw := ic.create_tween().set_loops()
		tw.tween_property(ic, "modulate", Color(1, 1, 1, 1), 0.01)
		tw.tween_interval(randf_range(1.5, 3.0))
		tw.tween_property(ic, "modulate", Color(1.4, 0.8, 1.4, 1), 0.05)
		tw.tween_property(ic, "modulate", Color(1, 1, 1, 1), 0.08)
	vb.add_child(chars)
	vb.add_child(UI.spacer(10))
	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	btns.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btns.custom_minimum_size = Vector2(380, 0)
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
	btns.add_child(seed_row)
	if Platform.is_desktop and not Platform.is_web:
		btns.add_child(UI.button(Loc.t("quit"), func(): get_tree().quit(), 20))
	vb.add_child(btns)
	vb.add_child(UI.expand_spacer())
	var m: Dictionary = Game.meta
	var stats := ("Shifts %d · Cleared %d · Best floor %d" % [int(m["runs"]), int(m["wins"]), int(m["best_floor"])]) if Loc.lang == "en" else ("值班 %d 次 · 通關 %d 次 · 最高樓層 %d" % [int(m["runs"]), int(m["wins"]), int(m["best_floor"])])
	vb.add_child(UI.label(stats, 16, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UI.label("v%s · Godot · Font: Cubic 11 (free license)" % Game.VERSION, 13, Color("5a5478"), HORIZONTAL_ALIGNMENT_CENTER))

func _start(seed_value: int) -> void:
	Audio.sfx("stamp")
	Game.new_run(seed_value)
	Game.resume_run()

func _handbook() -> void:
	var en := Loc.lang == "en"
	var body := ""
	if en:
		body = "• Play cards with Energy (3 per turn). Tap a card, then tap an enemy — or drag it.\n• Enemies show their next move. Block absorbs damage until your next turn.\n• Every complainant has a COMPLAINT (the ! bubble). Satisfy it: they go On Hold, and you earn bonus pay.\n• REALITY GLITCH (0-100): Exploit cards raise it. Higher tiers power up [Glitch Bonus] cards and give extra draws — but Critical hurts you each turn.\n• At 100, REALITY REWRITES: choose a new law of physics for this battle (max 3 per battle).\n• Card types mix freely: Enforce (burst), Negotiate (control), Exploit (glitch), Device (automation)."
	else:
		body = "• 用能量打出卡牌（每回合 3 點）。點選卡牌再點敵人，或直接拖曳。\n• 敵人頭上顯示下一步行動。格擋可抵銷傷害，到你下回合開始時消失。\n• 每位客訴者都有【案件訴求】（驚嘆號泡泡）。滿足它，對方會進入【保留中】，你還能拿到處理獎金。\n• 【現實崩壞指數】0-100：系統漏洞卡會提高它。階段越高，【崩壞加成】卡越強、抽牌越多——但臨界階段每回合會傷害你。\n• 達到 100 觸發【現實重寫】：為這場戰鬥選一條新的宇宙規則（每場最多 3 次）。\n• 四種卡牌可自由混搭：強制執行（爆發）、協商談判（控制）、系統漏洞（崩壞）、辦公裝置（自動化）。"
	Overlays.info(overlay_parent(), Loc.t("how_to"), body, "i_lanyard")
