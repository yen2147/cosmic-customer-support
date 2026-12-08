extends "res://src/ui/screens/screen_base.gd"
## 入職面談 / Interview: pick a specialty before each run. The pick gives a starting perk + a
## level-2 tool and steers rewards, so every run starts with a clear plan.

const Meta = preload("res://src/data/meta.gd")

var _pick := ""
var _overtime := false
var _panels := {}
var _go: Button

func build() -> void:
	Audio.music("office")
	var en := Loc.lang == "en"
	var rank := Game.rank()
	if _pick == "":
		_pick = Game.last_track if Game.last_track != "" and rank >= int(Meta.TRACKS[Game.last_track]["rank"]) else Meta.tracks_by_difficulty()[0]
	_panels.clear()
	var vb := content_root(8 if Platform.landscape else 12)
	var top := HBoxContainer.new()
	top.add_child(UI.button("← " + ("Back" if en else "返回"), func(): Game.goto("title"), 18))
	top.add_child(UI.expand_spacer())
	top.add_child(_rank_badge(rank))
	vb.add_child(top)
	var title := UI.label("Warden's oath: choose your path" if en else "守夢人宣誓：選擇你的流派", 30 if Platform.landscape else 32, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 8)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var head := UI.panel(Color(0.05, 0.04, 0.1, 0.88), 2)
	head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.custom_minimum_size = Vector2(minf(620.0, Platform.logical_size().x - 30.0), 0)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	hv.add_child(title)
	var sub := UI.wrap_label("Sorted easy → hard. New here? Start with the lowest difficulty." if en else "由簡單排到困難。第一次玩建議從難度最低的開始。", 16, UI.C_TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hv.add_child(sub)
	vb.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 4 if Platform.landscape else 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lw := Platform.logical_size().x - 24.0
	var cw := (lw - 30.0) / 4.0 if Platform.landscape else (lw - 10.0) / 2.0
	for id in Meta.tracks_by_difficulty():
		grid.add_child(_track_panel(id, rank, cw))
	vb.add_child(grid)
	if Meta.has(rank, "overtime"):
		var ot := CheckBox.new()
		ot.text = ("Long Night: +1 purify goal every night, XP ×1.5" if en else "長夜模式：每夜淨化目標 +1，經驗 ×1.5")
		ot.add_theme_font_size_override("font_size", 18)
		ot.button_pressed = _overtime
		ot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ot.toggled.connect(func(on: bool):
			_overtime = on
			Audio.sfx("click"))
		vb.add_child(ot)
	_go = UI.button("", _start, 26, Color("2f6f5a"))
	_go.custom_minimum_size = Vector2(minf(400.0, lw - 40.0), 64)
	_go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(_go)
	_refresh()

func _rank_badge(rank: int) -> Control:
	var en := Loc.lang == "en"
	var xp := int(Game.meta.get("xp", 0))
	var prog := Meta.xp_to_next(xp)
	var t := ("Rank %d" % rank) if en else ("階級 %d" % rank)
	if int(prog[1]) > 0:
		t += "  ·  %d/%d XP" % [int(prog[0]), int(prog[1])]
	return UI.label(t, 17, UI.C_ACCENT)

func _track_panel(id: String, rank: int, w: float) -> Control:
	var en := Loc.lang == "en"
	var tr: Dictionary = Meta.TRACKS[id]
	var locked := rank < int(tr["rank"])
	var col: Color = UI.TYPE_COLORS.get(id, UI.C_TEXT)
	var p := UI.panel(col.darkened(0.72), 4)
	p.custom_minimum_size = Vector2(w, 0)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var ic := UI.icon(tr["icon"], 4.0 if not Platform.landscape else 3.5)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var nm := UI.label(Loc.pick(tr, "name"), 22, col.lightened(0.4), HORIZONTAL_ALIGNMENT_CENTER)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	v.add_child(_diff_row(int(tr["diff"]), id == Meta.tracks_by_difficulty()[0]))
	var pitch := UI.wrap_label(Loc.pick(tr, "pitch"), 16, UI.C_TEXT)
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pitch)
	var perk: Dictionary = Desk.PERKS.get(tr["perk"], {})
	var tool: Dictionary = Desk.TOOLS.get(tr["tool"], {})
	var gift := UI.wrap_label(("+ %s\n+ %s Lv2" % [Loc.pick(perk, "name"), Loc.pick(tool, "name")]), 15, UI.C_GOLD)
	gift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gift)
	if locked:
		p.modulate = Color(0.55, 0.55, 0.6)
		var lk := UI.label(("Unlocks at Rank %d" % int(tr["rank"])) if en else ("階級 %d 解鎖" % int(tr["rank"])), 16, UI.C_WARN, HORIZONTAL_ALIGNMENT_CENTER)
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(lk)
	var tid := id
	p.gui_input.connect(func(ev: InputEvent):
		var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
		if not tap:
			return
		if locked:
			Audio.sfx("error")
			Overlays.toast(overlay_parent(), ("Reach Rank %d to unlock" % int(tr["rank"])) if en else ("升到階級 %d 才能選" % int(tr["rank"])), UI.C_WARN)
			return
		Audio.sfx("click")
		_pick = tid
		_refresh())
	_panels[id] = p
	return p

## "難度 20%" + a 5-segment bar (green → red), and a "新手推薦" tag on the easiest.
func _diff_row(pct: int, recommended: bool) -> Control:
	var en := Loc.lang == "en"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Color("6ee08a").lerp(UI.C_HP, clampf((pct - 20) / 60.0, 0.0, 1.0))
	var t := UI.label(("Difficulty %d%%" if en else "難度 %d%%") % pct, 18, col, HORIZONTAL_ALIGNMENT_CENTER)
	t.add_theme_color_override("font_outline_color", UI.C_EDGE)
	t.add_theme_constant_override("outline_size", 5)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(t)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 3)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var filled := clampi(int(round(pct / 20.0)), 1, 5)
	for i in 5:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(18, 8)
		seg.color = col if i < filled else Color(1, 1, 1, 0.12)
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(seg)
	box.add_child(bar)
	if recommended:
		var rec := UI.label("★ Recommended for new players" if en else "★ 新手推薦", 15, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		rec.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(rec)
	return box

func _refresh() -> void:
	for id in _panels.keys():
		var p: PanelContainer = _panels[id]
		var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
		var on: bool = id == _pick
		sb.border_color = UI.C_GOLD if on else UI.C_EDGE
		sb.set_border_width_all(6 if on else 4)
		p.scale = Vector2.ONE
	if _go != null:
		var tr: Dictionary = Meta.TRACKS[_pick]
		_go.text = ("Begin the night: %s" % Loc.pick(tr, "name")) if Loc.lang == "en" else ("開始守夜：%s" % Loc.pick(tr, "name"))

func _start() -> void:
	Audio.sfx("stamp")
	Game.new_run(int(params.get("seed", -1)), _pick, _overtime)
	Game.resume_run()
