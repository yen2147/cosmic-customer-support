extends "res://src/ui/screens/screen_base.gd"

func build() -> void:
	Audio.music("office")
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
	vb.add_child(UI.wrap_label("小印：「喀喀……休息一下吧。茶水間的熱水器是全宇宙唯一準時的東西。」" if Loc.lang != "en" else "Lil' Print: \"Take a break. The break-room kettle is the only punctual thing in the universe.\"", 19, UI.C_DIM))
	var r: Dictionary = Game.run.data
	var heal_amt := int(int(r["max_hp"]) * 0.3)
	var heal_btn := UI.button("%s  (+%d)" % [Loc.t("rest_heal"), heal_amt], func():
		Game.run.heal(heal_amt)
		Audio.sfx("heal")
		Game.node_done(), 24, Color("2f6f5a"))
	heal_btn.custom_minimum_size = Vector2(0, 76)
	vb.add_child(heal_btn)
	var any_up := false
	for i in r["deck"].size():
		if Game.run.can_upgrade(i):
			any_up = true
	var up_btn := UI.button(Loc.t("rest_upgrade"), func():
		Overlays.deck_picker(overlay_parent(), Game.run.data["deck"], Loc.t("choose_upgrade"), func(idx):
			Game.run.upgrade_card(idx)
			Audio.sfx("buff")
			Game.node_done(), func(idx): return Game.run.can_upgrade(idx), true), 24, Color("4a3a8a"))
	up_btn.custom_minimum_size = Vector2(0, 76)
	up_btn.disabled = not any_up
	vb.add_child(up_btn)
	vb.add_child(UI.expand_spacer())
