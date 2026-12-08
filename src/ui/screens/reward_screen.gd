extends "res://src/ui/screens/screen_base.gd"

const CardView = preload("res://src/ui/widgets/card_view.gd")
const Story = preload("res://src/data/story.gd")

var _picked := false

func build() -> void:
	Audio.music("office")
	var rw: Dictionary = params.get("rewards", {})
	var vb := content_root(12)
	vb.add_child(top_bar())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 14)
	scroll.add_child(inner)
	var title := UI.label(Loc.t("victory"), 44, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 10)
	inner.add_child(title)
	var gold_txt := "+%d %s" % [int(rw.get("gold", 0)), Loc.t("gold")]
	if int(rw.get("complaint_gold", 0)) > 0:
		gold_txt += ("  (incl. %d complaint bonus)" % int(rw["complaint_gold"])) if Loc.lang == "en" else ("（含客訴處理獎金 %d）" % int(rw["complaint_gold"]))
	inner.add_child(UI.label(gold_txt, 24, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	if int(rw.get("healed", 0)) > 0:
		inner.add_child(UI.label(("Lanyard: +%d HP" if Loc.lang == "en" else "識別證：回復 %d 生命") % int(rw["healed"]), 18, UI.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER))
	var relic: String = rw.get("relic", "")
	if relic != "":
		var info: Dictionary = Relics.INFO[relic]
		var rp := UI.panel(UI.C_PANEL2)
		rp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.add_child(UI.icon(info["icon"], 5.0))
		var tv := VBoxContainer.new()
		tv.add_child(UI.label(Loc.t("relic_get") + "：" + Loc.pick(info, "name"), 22, UI.C_ACCENT))
		var d := UI.wrap_label(Loc.pick(info, "desc"), 17)
		d.custom_minimum_size = Vector2(minf(460.0, Platform.logical_size().x - 200), 0)
		tv.add_child(d)
		hb.add_child(tv)
		rp.add_child(hb)
		inner.add_child(rp)
		Audio.sfx("coin")
	if not Game.mission_news.is_empty():
		var Daily = load("res://src/data/daily.gd")
		var d: Dictionary = Daily.ensure(Game.meta)
		for m in d["missions"]:
			if m["id"] in Game.mission_news:
				inner.add_child(UI.label(("○ Daily mission done: %s (claim on the title screen)" if Loc.lang == "en" else "○ 每日任務完成：%s（回標題畫面領取）") % Daily.label(m, Loc.lang == "en"), 18, UI.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER))
		Game.mission_news.clear()
	var rchoices: Array = rw.get("relic_choices", [])
	if not rchoices.is_empty():
		inner.add_child(_relic_choice_box(rchoices))
	inner.add_child(UI.label(Loc.t("choose_card"), 22, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 16)
	row.add_theme_constant_override("v_separation", 16)
	var csize := Vector2(190, 272) if Platform.landscape else Vector2(206, 294)
	for id in rw.get("cards", []):
		var cv = CardView.new()
		cv.setup({"id": id, "up": false}, csize)
		var cid: String = id
		cv.tapped.connect(func(v): _pick(cid, v))
		row.add_child(cv)
	inner.add_child(row)
	var skip := UI.button(Loc.t("skip"), _done, 22)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(skip)

## Elite reward: choose 1 of 3 office trinkets. Each one pushes a different playstyle.
func _relic_choice_box(ids: Array) -> Control:
	var en := Loc.lang == "en"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UI.label("Pick 1 item (it changes how you play!)" if en else "選 1 個辦公小物（會改變你的玩法！）", 22, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var track: String = Game.run.data.get("track", "")
	var btns := []
	for id in ids:
		var info: Dictionary = Relics.INFO[id]
		var b := Button.new()
		b.custom_minimum_size = Vector2(minf(560.0, Platform.logical_size().x - 40), 86)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var fits: bool = info.get("track", "") == track and track != ""
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, UI.button_box(st, Color("3a2f5a") if not fits else Color("2f4a5a")))
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.full_rect(hb)
		hb.offset_left = 10
		hb.offset_right = -10
		hb.add_theme_constant_override("separation", 10)
		var ic := UI.icon(info["icon"], 4.5)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ic)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nm := Loc.pick(info, "name") + (("  ★ fits your specialty" if en else "  ★ 符合你的專長") if fits else "")
		tv.add_child(UI.label(nm, 20, UI.C_GOLD if fits else UI.C_ACCENT))
		var d := UI.wrap_label(Loc.pick(info, "desc"), 16)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(d)
		hb.add_child(tv)
		b.add_child(hb)
		var rid: String = id
		b.pressed.connect(func():
			Audio.sfx("coin")
			Game.run.take_relic(rid)
			Game.run.data["pending_rewards"]["relic_choices"] = []
			Game.save_run()
			for o in btns:
				o.disabled = true
				if o != b:
					o.modulate.a = 0.35
			b.modulate = Color(1.3, 1.3, 0.9)
			Overlays.toast(overlay_parent(), ("Got: %s" if en else "獲得：%s") % Loc.pick(Relics.INFO[rid], "name"), UI.C_GOLD))
		btns.append(b)
		box.add_child(b)
	return box

func _pick(id: String, v) -> void:
	if _picked:
		return
	_picked = true
	Audio.sfx("stamp")
	Game.run.add_card(id)
	var tw: Tween = v.create_tween()
	tw.tween_property(v, "scale", Vector2(1.15, 1.15), 0.12)
	tw.tween_property(v, "modulate:a", 0.0, 0.25)
	tw.tween_callback(_done)

func _done() -> void:
	if params.get("boss", false):
		Game.run.data["pending_rewards"] = {}
		Overlays.dialogue(overlay_parent(), Story.SCENES["boss_post"], func(): Game.win_run())
		return
	Game.node_done()
