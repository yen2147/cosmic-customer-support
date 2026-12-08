extends "res://src/ui/screens/screen_base.gd"

const Story = preload("res://src/data/story.gd")

var _story_shown := false

func build() -> void:
	var victory: bool = params.get("victory", false)
	Audio.music("office" if victory else "")
	if not victory:
		Audio.stop_music()
	var vb := content_root(14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(UI.expand_spacer())
	var title := UI.label(Loc.t("run_won") if victory else Loc.t("defeat"), 48, UI.C_GOLD if victory else UI.C_HP, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 10)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(title)
	var portrait := UI.icon("player" if victory else "wang", 6.0)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(portrait)
	var r: Dictionary = Game.run.data if Game.run != null else {}
	if not r.is_empty():
		var s: Dictionary = r["stats"]
		var p := UI.panel(UI.C_PANEL2)
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 30)
		g.add_theme_constant_override("v_separation", 6)
		var en := Loc.lang == "en"
		var rows := [
			[("Floor reached" if en else "抵達樓層"), str(r["floor"])],
			[("Cases closed" if en else "結案數"), str(s["battles"])],
			[("Elite cases" if en else "精英案件"), str(s["elites"])],
			[("Complaints resolved" if en else "受理訴求"), str(s["complaints"])],
			[("Reality Rewrites" if en else "現實重寫"), str(s["rewrites"])],
			[("Peak Glitch" if en else "最高崩壞值"), str(s["max_glitch"])],
			[("Damage dealt" if en else "總傷害"), str(s["damage"])],
			[("Deck size" if en else "牌組張數"), str(r["deck"].size())],
			[Loc.t("seed"), str(r["seed"])],
		]
		for row in rows:
			g.add_child(UI.label(row[0], 18, UI.C_DIM))
			g.add_child(UI.label(row[1], 18, UI.C_TEXT))
		p.add_child(g)
		vb.add_child(p)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	btns.add_child(UI.button(Loc.t("retry"), func():
		Game.new_run(-1)
		Game.resume_run(), 22, Color("2f6f5a")))
	btns.add_child(UI.button(Loc.t("main_menu"), func(): Game.goto("title"), 22))
	vb.add_child(btns)
	vb.add_child(UI.expand_spacer())
	if not victory and not _story_shown:
		_story_shown = true
		Overlays.dialogue(overlay_parent(), Story.SCENES["defeat"], func(): pass)
