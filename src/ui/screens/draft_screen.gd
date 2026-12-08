extends "res://src/ui/screens/screen_base.gd"
## 入職面談 / Interview: pick a specialty before each shift. The pick gives a signature card +
## relic and steers card rewards, so every run starts with a clear plan.

const Meta = preload("res://src/data/meta.gd")
const Cards = preload("res://src/data/cards.gd")

var _pick := ""
var _overtime := false
var _panels := {}
var _go: Button

func build() -> void:
	Audio.music("office")
	var en := Loc.lang == "en"
	var rank := Game.rank()
	if _pick == "":
		_pick = Game.last_track if Game.last_track != "" and rank >= int(Meta.TRACKS[Game.last_track]["rank"]) else "enforce"
	_panels.clear()
	var vb := content_root(8 if Platform.landscape else 12)
	var top := HBoxContainer.new()
	top.add_child(UI.button("← " + ("Back" if en else "返回"), func(): Game.goto("title"), 18))
	top.add_child(UI.expand_spacer())
	top.add_child(_rank_badge(rank))
	vb.add_child(top)
	var title := UI.label("Interview: pick your specialty" if en else "入職面談：選擇你的專長", 30 if Platform.landscape else 32, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 8)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(title)
	vb.add_child(UI.label("Your specialty adds a card + item, and rewards lean that way." if en else "專長會給你 1 張招牌卡 + 1 個道具，之後的選卡也會偏向它。", 16, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 4 if Platform.landscape else 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lw := Platform.logical_size().x - 24.0
	var cw := (lw - 30.0) / 4.0 if Platform.landscape else (lw - 10.0) / 2.0
	for id in Meta.TRACKS.keys():
		grid.add_child(_track_panel(id, rank, cw))
	vb.add_child(grid)
	if Meta.has(rank, "overtime"):
		var ot := CheckBox.new()
		ot.text = ("Overtime: enemies +20% HP, XP ×1.5" if en else "加班模式：敵人生命 +20%，經驗 ×1.5")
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
	var t := ("Rank %d" % rank) if en else ("職級 %d" % rank)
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
	var pitch := UI.wrap_label(Loc.pick(tr, "pitch"), 16, UI.C_TEXT)
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pitch)
	var card: Dictionary = Cards.get_def(tr["card"])
	var relic: Dictionary = Relics.INFO.get(tr["relic"], {})
	var gift := UI.wrap_label(("+ %s\n+ %s" % [Loc.pick(card, "name"), Loc.pick(relic, "name")]), 15, UI.C_GOLD)
	gift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gift)
	if locked:
		p.modulate = Color(0.55, 0.55, 0.6)
		var lk := UI.label(("Unlocks at Rank %d" % int(tr["rank"])) if en else ("職級 %d 解鎖" % int(tr["rank"])), 16, UI.C_WARN, HORIZONTAL_ALIGNMENT_CENTER)
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(lk)
	var tid := id
	p.gui_input.connect(func(ev: InputEvent):
		var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
		if not tap:
			return
		if locked:
			Audio.sfx("error")
			Overlays.toast(overlay_parent(), ("Reach Rank %d to unlock" % int(tr["rank"])) if en else ("升到職級 %d 才能選" % int(tr["rank"])), UI.C_WARN)
			return
		Audio.sfx("click")
		_pick = tid
		_refresh())
	_panels[id] = p
	return p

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
		_go.text = ("Start shift: %s" % Loc.pick(tr, "name")) if Loc.lang == "en" else ("開始值班：%s" % Loc.pick(tr, "name"))

func _start() -> void:
	Audio.sfx("stamp")
	Game.new_run(int(params.get("seed", -1)), _pick, _overtime)
	Game.resume_run()
