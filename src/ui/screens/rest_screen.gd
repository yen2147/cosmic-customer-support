extends "res://src/ui/screens/screen_base.gd"
## 燈塔小憩: recover Dream Light or tune a piece of gear (upgrade).

func build() -> void:
	Audio.music("office")
	var en := Loc.lang == "en"
	var vb := content_root(16)
	vb.add_child(top_bar())
	vb.add_child(UI.expand_spacer())
	vb.add_child(UI.label(Loc.t("rest"), 40, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var chars := HBoxContainer.new()
	chars.alignment = BoxContainer.ALIGNMENT_CENTER
	chars.add_theme_constant_override("separation", 30)
	chars.add_child(UI.icon("player", 5.0))
	chars.add_child(UI.icon("xiaoyin", 4.0))
	vb.add_child(chars)
	vb.add_child(UI.wrap_label("小燈：「在燈塔的光底下休息一下吧。這裡是全眠城唯一不會做惡夢的地方。」" if not en else "Lumi: \"Rest a while under the lighthouse's glow. It's the only place in Somnia without nightmares.\"", 19, UI.C_DIM))
	var r: Dictionary = Game.run.data
	var heal_amt := int(int(r["max_hp"]) * 0.35)
	var heal_btn := UI.button(("Rest  (+%d Dream Light)" if en else "休息一下（+%d 夢光）") % heal_amt, func():
		Game.run.heal(heal_amt)
		Audio.sfx("heal")
		Game.node_done(), 24, Color("2f6f5a"))
	heal_btn.custom_minimum_size = Vector2(0, 76)
	vb.add_child(heal_btn)
	var up_btn := UI.button("Tune your gear (upgrade 1)" if en else "保養裝備（升級 1 個）", func():
		tool_picker("Upgrade which gear?" if en else "要升級哪個裝備？", func(tid: String):
			if tid != "":
				Game.run.upgrade_tool(tid)
				Audio.sfx("buff")
			Game.node_done()), 24, Color("4a3a8a"))
	up_btn.custom_minimum_size = Vector2(0, 76)
	up_btn.disabled = Game.run.upgradable_tools().is_empty()
	vb.add_child(up_btn)
	vb.add_child(UI.expand_spacer())
