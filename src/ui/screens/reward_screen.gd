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
