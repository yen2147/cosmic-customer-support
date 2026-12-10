extends Control
## Settings overlay: volumes, mute, UI scale, fullscreen (desktop).

const UI = preload("res://src/ui/ui.gd")

func _ready() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.08, 0.78)
	UI.full_rect(bg)
	add_child(bg)
	var center := CenterContainer.new()
	UI.full_rect(center)
	add_child(center)
	var p := UI.panel(UI.C_PANEL2)
	center.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(minf(520.0, Platform.logical_size().x - 60), 0)
	p.add_child(vb)
	vb.add_child(UI.label("設定", 28, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var s: Dictionary = Game.settings
	for pair in [["master", "總音量"], ["music", "音樂"], ["sfx", "音效"]]:
		var key: String = pair[0]
		var row := HBoxContainer.new()
		var l := UI.label(pair[1], 20)
		l.custom_minimum_size = Vector2(110, 0)
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(s[key])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.custom_minimum_size = Vector2(0, 40)
		sl.value_changed.connect(func(v):
			Game.settings[key] = v
			Game.apply_settings()
			Game.save_settings()
			if key == "sfx":
				Audio.sfx("click"))
		row.add_child(sl)
		vb.add_child(row)
	var mute := CheckBox.new()
	mute.text = "靜音"
	mute.button_pressed = bool(s["mute"])
	mute.add_theme_font_size_override("font_size", 20)
	mute.toggled.connect(func(v):
		Game.settings["mute"] = v
		Game.apply_settings()
		Game.save_settings())
	vb.add_child(mute)
	if not Platform.is_mobile:
		var fs := CheckBox.new()
		fs.text = "全螢幕  (F11)"
		fs.button_pressed = Platform.is_fullscreen()
		fs.add_theme_font_size_override("font_size", 20)
		fs.toggled.connect(func(v):
			if v != Platform.is_fullscreen():
				Platform.toggle_fullscreen()
			Game.settings["fullscreen"] = v
			Game.save_settings())
		vb.add_child(fs)
	var sc_row := HBoxContainer.new()
	sc_row.add_child(UI.label("介面大小", 20))
	sc_row.add_child(UI.expand_spacer())
	for v in [0.85, 1.0, 1.15, 1.3]:
		var val: float = v
		var b := UI.button("%d%%" % int(round(v * 100)), func():
			Game.settings["ui_scale"] = val
			Game.apply_settings()
			Game.save_settings()
			_build.call_deferred(), 18)
		if absf(float(s["ui_scale"]) - v) < 0.01:
			b.add_theme_color_override("font_color", UI.C_ACCENT)
		sc_row.add_child(b)
	vb.add_child(sc_row)
	var q_row := HBoxContainer.new()
	q_row.add_child(UI.label("畫質", 20))
	q_row.add_child(UI.expand_spacer())
	for q in [["auto", "自動"], ["high", "高"], ["mid", "中"], ["low", "低"]]:
		var qid: String = q[0]
		var qb := UI.button(q[1], func():
			Game.settings["quality"] = qid
			Game.save_settings()
			_build.call_deferred(), 18)
		if str(s.get("quality", "auto")) == qid:
			qb.add_theme_color_override("font_color", UI.C_ACCENT)
		q_row.add_child(qb)
	vb.add_child(q_row)
	vb.add_child(UI.label("自動：從高畫質開始，太卡才調低", 14, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UI.spacer(6))
	vb.add_child(UI.button("返回", func(): queue_free(), 24, Color("2f6f5a")))
	if Platform.is_desktop and not Platform.is_web:
		vb.add_child(UI.button("離開遊戲", func(): get_tree().quit(), 20))
	vb.add_child(UI.label("v%s" % Game.VERSION, 14, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
