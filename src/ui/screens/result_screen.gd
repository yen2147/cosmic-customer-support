extends "res://src/ui/screens/screen_base.gd"

const Story = preload("res://src/data/story.gd")
const Meta = preload("res://src/data/meta.gd")

var _story_shown := false
var _bar_start := Callable()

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
	var portrait := UI.icon("player" if victory else "wang", 4.0)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(portrait)
	var en := Loc.lang == "en"
	var r: Dictionary = Game.run.data if Game.run != null else {}
	var xpd: Dictionary = Game.last_xp
	if not xpd.is_empty():
		var p := UI.panel(UI.C_PANEL2)
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 8)
		p.add_child(pv)
		pv.add_child(UI.label("Night summary" if en else "本次守夜成果", 20, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 40)
		g.add_theme_constant_override("v_separation", 4)
		for row in xpd["rows"]:
			g.add_child(UI.label(row[1] if en else row[0], 18, UI.C_DIM))
			var v := UI.label("+%d XP" % int(row[2]), 18, UI.C_TEXT if int(row[2]) > 0 else UI.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
			g.add_child(v)
		pv.add_child(g)
		var gained := int(xpd["after"]) - int(xpd["before"])
		pv.add_child(UI.label(("Total +%d XP" % gained) if en else ("合計 +%d XP" % gained), 22, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
		pv.add_child(_rank_bar(int(xpd["before"]), int(xpd["after"])))
		vb.add_child(p)
	if not r.is_empty():
		var s: Dictionary = r["stats"]
		var line := ("Purified %d · Best combo %d · Starlight %d · Trinkets %d · Seed %d" if en else "淨化 %d 隻 · 最高連斬 %d · 總星光 %d · 信物 %d 個 · 種子 %d") % [int(s.get("served", 0)), int(s.get("max_combo", 0)), int(s.get("score", 0)), r["perks"].size(), int(r["seed"])]
		var l := UI.wrap_label(line, 15, UI.C_DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(l)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	btns.add_child(UI.button(Loc.t("retry"), func(): Game.goto("draft"), 22, Color("2f6f5a")))
	btns.add_child(UI.button(Loc.t("main_menu"), func(): Game.goto("title"), 22))
	vb.add_child(btns)
	vb.add_child(UI.expand_spacer())
	if not victory and not _story_shown:
		_story_shown = true
		Overlays.dialogue(overlay_parent(), Story.SCENES["defeat"], func():
			if _bar_start.is_valid():
				_bar_start.call())
	elif _bar_start.is_valid():
		_bar_start.call()

## XP bar that fills from the old total to the new one; each rank-up flashes and announces its unlock.
func _rank_bar(before: int, after: int) -> Control:
	var en := Loc.lang == "en"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var head := UI.label("", 18, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(head)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(minf(360.0, Platform.logical_size().x - 90.0), 22)
	var fill := UI.flat(UI.C_ACCENT, 4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", UI.flat(Color("15112a"), 4, UI.C_EDGE, 2))
	box.add_child(bar)
	var nxt := UI.wrap_label("", 15, UI.C_DIM)
	nxt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(nxt)
	var show := func(xp: float):
		var xi := int(xp)
		var rk := Meta.rank_for(xi)
		var pr := Meta.xp_to_next(xi)
		head.text = ("Rank %d" % rk) if en else ("守夢階級 %d" % rk)
		if int(pr[1]) > 0:
			bar.max_value = float(pr[1])
			bar.value = float(pr[0])
			var u := Meta.next_unlock(rk)
			nxt.text = ("Next: %s (%d XP to go)" % [Loc.pick(u, "name"), int(pr[1]) - int(pr[0])]) if en else ("下一個解鎖：%s（還差 %d XP）" % [Loc.pick(u, "name"), int(pr[1]) - int(pr[0])])
		else:
			bar.max_value = 1.0
			bar.value = 1.0
			nxt.text = "Max rank" if en else "已達最高階級"
	show.call(float(before))
	var state := {"rank": Meta.rank_for(before)}
	_bar_start = func():
		var tw := create_tween()
		tw.tween_interval(0.4)
		tw.tween_method(func(x: float):
			show.call(x)
			var rk := Meta.rank_for(int(x))
			if rk > int(state["rank"]):
				state["rank"] = rk
				_rank_up(rk, bar), float(before), float(after), clampf(float(after - before) / 120.0, 0.6, 2.2))
	return box

func _rank_up(rk: int, bar: Control) -> void:
	Audio.sfx("rewrite")
	var tw := bar.create_tween()
	tw.tween_property(bar, "modulate", Color(2, 2, 1.2), 0.08)
	tw.tween_property(bar, "modulate", Color.WHITE, 0.3)
	var u: Dictionary = Meta.UNLOCKS.get(rk, {})
	if u.is_empty():
		return
	var title := ("RANK UP! Rank %d" % rk) if Loc.lang == "en" else ("晉階！守夢階級 %d" % rk)
	Overlays.info(overlay_parent(), title, ("Unlocked: %s\n\n%s" if Loc.lang == "en" else "解鎖：%s\n\n%s") % [Loc.pick(u, "name"), Loc.pick(u, "desc")], "i_buff")
