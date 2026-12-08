extends "res://src/ui/screens/screen_base.gd"
## After a shift: pay, stars, and pick 1 perk or tool upgrade. Stars decide how good the offer is.

const Story = preload("res://src/data/story.gd")

var _picked := false

func build() -> void:
	Audio.music("office")
	var en := Loc.lang == "en"
	var rw: Dictionary = params.get("rewards", {})
	var vb := content_root(12)
	vb.add_child(top_bar())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 12)
	scroll.add_child(inner)
	var stars := int(rw.get("stars", 0))
	var title := UI.label("Night report" if en else "守夜報告", 40, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 10)
	inner.add_child(title)
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		star_row.add_child(UI.label("★", 48, UI.C_GOLD if i < stars else Color(UI.C_DIM, 0.5)))
	inner.add_child(star_row)
	inner.add_child(UI.label("+%d %s" % [int(rw.get("gold", 0)), Loc.t("gold")], 24, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	if int(rw.get("healed", 0)) > 0:
		inner.add_child(UI.label(("Warden's Badge: +%d Dream Light" if en else "守夢人徽章：回復 %d 夢光") % int(rw["healed"]), 18, UI.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER))
	if not Game.mission_news.is_empty():
		var Daily = load("res://src/data/daily.gd")
		var d: Dictionary = Daily.ensure(Game.meta)
		for m in d["missions"]:
			if m["id"] in Game.mission_news:
				inner.add_child(UI.label(("○ Daily mission done: %s (claim on the title screen)" if en else "○ 每日任務完成：%s（回標題畫面領取）") % Daily.label(m, en), 18, UI.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER))
		Game.mission_news.clear()
	var choices: Array = rw.get("choices", [])
	if params.get("boss", false):
		choices = []
	if not choices.is_empty():
		var hint := "Pick 1: a new trinket or a gear upgrade" if en else "選 1 個：新的夢之信物，或升級裝備"
		if stars >= 3:
			hint += "  (3★: better odds!)" if en else "（三星：稀有機率提升！）"
		var hl := UI.wrap_label(hint, 20, UI.C_TEXT)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(hl)
		var btns := []
		for c in choices:
			var cc: Dictionary = c
			var b := choice_button(cc, func(): _pick(cc, btns))
			btns.append(b)
			inner.add_child(b)
	var skip := UI.button(Loc.t("skip") if not params.get("boss", false) else ("Continue" if en else "繼續"), _done, 22)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(skip)

func _pick(c: Dictionary, btns: Array) -> void:
	if _picked:
		return
	_picked = true
	Audio.sfx("stamp")
	Game.run.take_choice(c)
	Game.save_run()
	for b in btns:
		b.disabled = true
		b.modulate.a = 0.35
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(_done)

func _done() -> void:
	if params.get("boss", false):
		Game.run.data["pending_rewards"] = {}
		Overlays.dialogue(overlay_parent(), Story.SCENES["boss_post"], func(): Game.win_run())
		return
	Game.node_done()
