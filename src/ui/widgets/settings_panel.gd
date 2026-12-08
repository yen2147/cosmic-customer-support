extends Control
## Pause / settings overlay: volumes, mute, language, UI scale, fullscreen (desktop), abandon run.

const UI = preload("res://src/ui/ui.gd")
const Loc = preload("res://src/data/loc.gd")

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
	var scroll := ScrollContainer.new()
	UI.full_rect(scroll)
	scroll.offset_top = 20 + Platform.safe["top"]
	scroll.offset_bottom = -20 - Platform.safe["bottom"]
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var p := UI.panel(UI.C_PANEL2)
	center.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(minf(520.0, Platform.logical_size().x - 60), 0)
	p.add_child(vb)
	vb.add_child(UI.label(Loc.t("paused") + " · " + Loc.t("settings"), 28, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var s: Dictionary = Game.settings
	for pair in [["master", "volume_master"], ["music", "volume_music"], ["sfx", "volume_sfx"]]:
		var key: String = pair[0]
		var row := HBoxContainer.new()
		var l := UI.label(Loc.t(pair[1]), 20)
		l.custom_minimum_size = Vector2(130, 0)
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
	mute.text = Loc.t("mute")
	mute.button_pressed = bool(s["mute"])
	mute.add_theme_font_size_override("font_size", 20)
	mute.toggled.connect(func(v):
		Game.settings["mute"] = v
		Game.apply_settings()
		Game.save_settings())
	vb.add_child(mute)
	var hp := CheckBox.new()
	hp.text = Loc.t("haptics")
	hp.button_pressed = bool(s.get("haptics", true))
	hp.add_theme_font_size_override("font_size", 20)
	hp.toggled.connect(func(v):
		Game.settings["haptics"] = v
		Game.save_settings())
	vb.add_child(hp)
	if not Platform.is_mobile:
		var fs := CheckBox.new()
		fs.text = Loc.t("fullscreen") + "  (F11)"
		fs.button_pressed = Platform.is_fullscreen()
		fs.add_theme_font_size_override("font_size", 20)
		fs.toggled.connect(func(v):
			if v != Platform.is_fullscreen():
				Platform.toggle_fullscreen()
			Game.settings["fullscreen"] = v
			Game.save_settings())
		vb.add_child(fs)
	var sc_row := HBoxContainer.new()
	sc_row.add_child(UI.label(Loc.t("ui_scale"), 20))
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
	var lang_row := HBoxContainer.new()
	lang_row.add_child(UI.label(Loc.t("language"), 20))
	lang_row.add_child(UI.expand_spacer())
	for pair in [["zh", "繁體中文"], ["en", "English"]]:
		var code: String = pair[0]
		var b2 := UI.button(pair[1], func():
			Game.settings["lang"] = code
			Game.apply_settings()
			Game.save_settings()
			if Game.main.current != null and Game.main.current.has_method("rebuild"):
				Game.main.current.rebuild()
			_build.call_deferred(), 18)
		if s["lang"] == code:
			b2.add_theme_color_override("font_color", UI.C_ACCENT)
		lang_row.add_child(b2)
	vb.add_child(lang_row)
	if not Platform.is_mobile:
		vb.add_child(UI.wrap_label(Loc.t("keyboard_hint"), 15, UI.C_DIM))
	vb.add_child(UI.spacer(6))
	vb.add_child(UI.button(Loc.t("resume"), func(): queue_free(), 24, Color("2f6f5a")))
	if Game.run != null and Game.main.current_name != "title":
		vb.add_child(UI.button(Loc.t("abandon"), func():
			Game.abandon_run()
			Game.goto("title"), 20, Color("7a2a3a")))
	if Platform.is_desktop and not Platform.is_web:
		vb.add_child(UI.button(Loc.t("quit"), func():
			Game.save_run()
			get_tree().quit(), 20))
	vb.add_child(UI.label("v%s · seed %s" % [Game.VERSION, str(Game.run.data["seed"]) if Game.run != null else "-"], 14, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
