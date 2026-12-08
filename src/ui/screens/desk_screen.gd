extends "res://src/ui/screens/screen_base.gd"
## 宇宙客服櫃台 — the real-time shift screen. Portrait = phone (windows on top, big tool pad at
## the bottom for thumbs); landscape = desktop (windows left, tool pad right).
## Input: tap a customer to select, tap a tool to serve. Keys: 1-6 tools, Q/W/E/R or ←/→ windows.

const CustomerView = preload("res://src/ui/widgets/customer_view.gd")
const ToolButton = preload("res://src/ui/widgets/tool_button.gd")
const GlitchMeter = preload("res://src/ui/widgets/glitch_meter.gd")
const Coach = preload("res://src/ui/widgets/coach.gd")
const Story = preload("res://src/data/story.gd")

const WINDOW_KEYS := ["Q", "W", "E", "R"]

var sh = null
var views: Array = []
var tool_btns := {}
var tool_grid: GridContainer
var glitch_meter = null
var fx: Control
var timer_label: Label
var score_label: Label
var quota_label: Label
var star_bar: Control
var combo_label: Label
var mult_label: Label
var rules_row: HBoxContainer
var hp_label: Label
var _state := "intro"          # intro | countdown | play | rewrite | end
var _count := 0.0
var _modal: Control = null
var _shown_combo := 0
var _last_tier := -1
var _ended := false
var _coach = null
var _tr := -1
var _tr_uids := {}

func build() -> void:
	sh = Game.shift
	if sh == null:
		Game.goto("map")
		return
	var boss: bool = sh.kind == "boss"
	Audio.music("boss" if boss else "battle")
	views.clear()
	tool_btns.clear()
	if Platform.landscape:
		_build_landscape()
	else:
		_build_portrait()
	fx = Control.new()
	UI.full_rect(fx)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 90
	add_child(fx)
	_sync_hud()
	_last_tier = -1
	if _coach != null and is_instance_valid(_coach):
		_coach.queue_free()
	_coach = null
	# Rebuilt mid-shift (rotation / language): keep going where we were.
	if _state == "play" or _state == "countdown":
		return
	if sh.phase == "rewrite":
		_show_rewrite.call_deferred()
		return
	if sh.phase == "done":
		_show_end.call_deferred()
		return
	if Game.training:
		_state = "play"
		if _tr < 0:
			_tr = 0
		_tr_show.call_deferred()
		return
	if boss and Game.run != null and not Game.run.data.get("boss_intro_seen", false):
		Game.run.data["boss_intro_seen"] = true
		_modal = Overlays.dialogue(overlay_parent(), Story.SCENES["boss_pre"], func():
			_modal = null
			_show_intro())
		return
	_show_intro.call_deferred()

# ------------------------------------------------------------------ layout

func _hud_panel() -> PanelContainer:
	var p := UI.panel(Color(0.07, 0.06, 0.14, 0.92), 3)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	p.add_child(hb)
	timer_label = UI.label("1:00", 34, UI.C_TEXT)
	timer_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
	timer_label.add_theme_constant_override("outline_size", 6)
	timer_label.custom_minimum_size = Vector2(88, 0)
	hb.add_child(timer_label)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 2)
	score_label = UI.label("", 22, UI.C_GOLD)
	mid.add_child(score_label)
	star_bar = Control.new()
	star_bar.custom_minimum_size = Vector2(0, 16)
	star_bar.draw.connect(_draw_star_bar.bind(star_bar))
	mid.add_child(star_bar)
	hb.add_child(mid)
	quota_label = UI.label("", 20, UI.C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	hb.add_child(quota_label)
	var help := UI.button("？", _show_help, 20, Color("3a3456"))
	help.custom_minimum_size = Vector2(44, 44)
	hb.add_child(help)
	return p

func _desk_top_bar() -> PanelContainer:
	var p := UI.panel(Color("1a1530"), 3)
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	p.add_child(hb)
	hp_label = UI.label("", 19, UI.C_HP)
	hb.add_child(hp_label)
	if Game.run != null and not Game.training:
		hb.add_child(UI.label("$%d" % int(Game.run.data["gold"]), 19, UI.C_GOLD))
		hb.add_child(UI.label("F%d" % int(Game.run.data["floor"]), 17, UI.C_DIM))
	hb.add_child(perk_row(sh.perks))
	hb.add_child(UI.button("II", func(): Game.main.open_settings(), 20))
	return p

func _make_counter() -> HBoxContainer:
	var counter := HBoxContainer.new()
	counter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	counter.add_theme_constant_override("separation", 6)
	for i in sh.windows:
		var v := CustomerView.new()
		v.sh = sh
		v.slot = i
		v.key_hint = WINDOW_KEYS[i] if i < WINDOW_KEYS.size() else ""
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.custom_minimum_size = Vector2(0, 250)
		v.tapped.connect(_on_window)
		counter.add_child(v)
		views.append(v)
	return counter

func _make_combo_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size = Vector2(0, 44)
	combo_label = UI.label("", 30, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	combo_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
	combo_label.add_theme_constant_override("outline_size", 8)
	row.add_child(combo_label)
	mult_label = UI.label("", 24, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	mult_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
	mult_label.add_theme_constant_override("outline_size", 6)
	row.add_child(mult_label)
	rules_row = HBoxContainer.new()
	rules_row.add_theme_constant_override("separation", 6)
	row.add_child(rules_row)
	return row

func _make_tools(cols: int, btn_h: float) -> GridContainer:
	tool_grid = GridContainer.new()
	tool_grid.columns = cols
	tool_grid.add_theme_constant_override("h_separation", 6)
	tool_grid.add_theme_constant_override("v_separation", 6)
	for id in Desk.TOOL_ORDER:
		var b := ToolButton.new()
		b.sh = sh
		b.tool = id
		b.custom_minimum_size = Vector2(0, btn_h)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_tool)
		tool_btns[id] = b
	_order_tools()
	return tool_grid

func _order_tools() -> void:
	for c in tool_grid.get_children():
		tool_grid.remove_child(c)
	for i in sh.tool_order.size():
		var b = tool_btns[sh.tool_order[i]]
		b.key_hint = str(i + 1)
		tool_grid.add_child(b)

func _build_portrait() -> void:
	var vb := content_root(6)
	vb.add_child(_desk_top_bar())
	vb.add_child(_hud_panel())
	glitch_meter = GlitchMeter.new()
	glitch_meter.show_hint = true
	glitch_meter.max_rewrites = 2 if sh.has("rewrite_manual") else 1
	glitch_meter.tapped.connect(_explain_glitch)
	if Game.training:
		glitch_meter.visible = false
	vb.add_child(_backed(glitch_meter))
	vb.add_child(_make_counter())
	vb.add_child(_make_combo_row())
	vb.add_child(_make_tools(3, 96.0))

func _build_landscape() -> void:
	var vb := content_root(6)
	vb.add_child(_desk_top_bar())
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.0
	left.add_theme_constant_override("separation", 6)
	hb.add_child(left)
	left.add_child(_hud_panel())
	left.add_child(_make_counter())
	left.add_child(_make_combo_row())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	hb.add_child(right)
	glitch_meter = GlitchMeter.new()
	glitch_meter.show_hint = false
	glitch_meter.max_rewrites = 2 if sh.has("rewrite_manual") else 1
	glitch_meter.tapped.connect(_explain_glitch)
	if Game.training:
		glitch_meter.visible = false
	right.add_child(_backed(glitch_meter))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sp)
	right.add_child(_make_tools(2, 108.0))
	for v in views:
		v.custom_minimum_size = Vector2(0, 230)

## Dark backing so the office wallpaper doesn't show through busy HUD widgets.
func _backed(w: Control) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.flat(Color(0.05, 0.04, 0.1, 0.85)))
	p.add_child(w)
	w.visibility_changed.connect(func(): p.visible = w.visible)
	p.visible = w.visible
	return p

## Small perk icons (tap = what it does). Shared with other screens' look.
func perk_row(perks: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.clip_contents = true
	for pid in perks:
		var info: Dictionary = Desk.PERKS.get(pid, {})
		if info.is_empty():
			continue
		var b := TextureButton.new()
		b.texture_normal = PixelArt.tex(info.get("icon", "i_unknown"))
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.custom_minimum_size = Vector2(34, 34)
		var inf := info
		b.pressed.connect(func():
			Audio.sfx("click")
			_modal = Overlays.info(overlay_parent(), Loc.pick(inf, "name"), Loc.pick(inf, "desc"), inf["icon"]))
		row.add_child(b)
	return row

# ------------------------------------------------------------------ loop

func _paused() -> bool:
	if _modal != null and is_instance_valid(_modal):
		return true
	_modal = null
	var so = Game.main._settings_open if Game.main != null else null
	return so != null and is_instance_valid(so)

func _process(delta: float) -> void:
	if sh == null:
		return
	if _state == "countdown":
		if _paused():
			return
		var before := ceili(_count)
		_count -= delta
		if ceili(_count) != before and _count > 0.0:
			Audio.sfx("click")
			_big_text(str(ceili(_count)), UI.C_TEXT)
		if _count <= 0.0:
			_state = "play"
			_big_text("GO!" if Loc.lang == "en" else "開始營業！", UI.C_GOLD)
			Audio.sfx("phone")
	elif _state == "play" and not _paused():
		sh.tick(minf(delta, 0.1))
	_drain_events()
	_sync_hud()

func _drain_events() -> void:
	while not sh.events.is_empty():
		var e: Dictionary = sh.events.pop_front()
		_handle(e)
		if Game.training:
			_tr_event(e)

func _view_for(uid: int):
	var i: int = sh.slot_of(uid)
	if i >= 0 and i < views.size():
		return views[i]
	return null

func _handle(e: Dictionary) -> void:
	var en := Loc.lang == "en"
	match String(e["type"]):
		"spawn":
			var c = sh.find(int(e["uid"]))
			if c != null and c["vip"]:
				Audio.sfx("phone")
				_big_text(("VIP: in order!" if en else "VIP 來了：依順序處理！") if not c["boss"] else ("BOSS!" if en else "魔王降臨！"), UI.C_GOLD)
			else:
				Audio.sfx("draw", 0.1, -4.0)
		"answer":
			var v = _view_for(int(e["uid"]))
			if v != null:
				v.on_answer()
			Audio.sfx("stamp" if e["tool"] == "stamp" else "card", 0.1, -2.0)
		"auto":
			var v2 = _view_for(int(e["uid"]))
			if v2 != null:
				Overlays.float_number(fx, "AUTO" if en else "自動", UI.C_ACCENT, v2.bubble_point())
		"wrong":
			var v3 = _view_for(int(e["uid"]))
			if v3 != null:
				v3.on_wrong()
				Overlays.float_number(fx, "MISS!" if en else "失誤！", UI.C_HP, v3.bubble_point())
			if tool_btns.has(e["tool"]):
				tool_btns[e["tool"]].buzz()
			Audio.sfx("error")
			Game.main.shake(5.0)
		"forgiven":
			var v4 = _view_for(int(e["uid"]))
			if v4 != null:
				Overlays.float_number(fx, "Forgiven" if en else "便利貼：不算！", UI.C_ACCENT, v4.bubble_point())
			Audio.sfx("block")
		"shred":
			var v5 = _view_for(int(e["uid"]))
			if v5 != null:
				Overlays.float_number(fx, "SHREDDED!" if en else "全部碎掉重來！", UI.C_WARN, v5.center())
			Audio.sfx("printer_jam")
		"complete":
			var v6 = _view_for(int(e["uid"]))
			var at: Vector2 = v6.center() if v6 != null else fx.size * 0.5
			if v6 != null:
				v6.on_leave(true)
			Overlays.float_number(fx, "+%d" % int(e["score"]), UI.C_GOLD, at, true)
			Overlays.float_number(fx, "$+%d" % int(e["pay"]), UI.C_GOOD, at + Vector2(0, 40))
			Audio.sfx("coin", 0.05 + 0.02 * mini(10, int(e["combo"])))
			var cb := int(e["combo"])
			if cb in [5, 10, 15, 20, 30, 40, 50]:
				_big_text(("%d COMBO!" % cb) if en else ("連段 %d！" % cb), UI.C_GOLD)
				Audio.sfx("buff")
			if combo_label != null:
				combo_label.pivot_offset = combo_label.size * 0.5
				var tw := combo_label.create_tween()
				tw.tween_property(combo_label, "scale", Vector2.ONE, 0.18).from(Vector2(1.35, 1.35))
		"stage":
			var v7 = _view_for(int(e["uid"]))
			if v7 != null:
				v7.on_answer()
				Overlays.float_number(fx, "+%d" % int(e["score"]), UI.C_GOLD, v7.center(), true)
			_big_text(("Stage %d!" % int(e["stage"])) if en else ("第 %d 階段！" % int(e["stage"])), UI.C_GLITCH)
			Audio.sfx("rewrite")
			Game.main.shake(8.0)
		"angry":
			var v8 = _view_for(int(e["uid"]))
			var at2: Vector2 = v8.center() if v8 != null else fx.size * 0.5
			if v8 != null and not e.get("stays", false):
				v8.on_leave(false)
			Overlays.float_number(fx, ("-%d Sanity" if en else "-%d 理智") % int(e["stress"]), UI.C_HP, at2, true)
			Audio.sfx("hit_player")
			Game.main.shake(10.0)
		"transfer":
			var v9 = _view_for(int(e["uid"]))
			if v9 != null:
				v9.on_leave(true)
				Overlays.float_number(fx, "Transferred" if en else "已轉接", UI.C_ACCENT, v9.center())
			Audio.sfx("phone", 0.05, -4.0)
		"calm":
			var v10 = _view_for(int(e["uid"]))
			if v10 != null:
				Overlays.float_number(fx, "+Patience" if en else "+耐心", UI.C_GOOD, v10.center())
			Audio.sfx("heal", 0.05, -4.0)
		"calm_all":
			for v11 in views:
				if v11.cust() != null and int(v11.cust()["uid"]) != int(e["uid"]):
					Overlays.float_number(fx, "+" + ("Patience" if en else "耐心"), UI.C_GOOD, v11.center())
			Audio.sfx("heal", 0.05, -4.0)
		"jam":
			if tool_btns.has(e["tool"]):
				tool_btns[e["tool"]].buzz()
			Audio.sfx("printer_jam")
			var tn: String = Loc.pick(Desk.TOOLS[e["tool"]], "name")
			Overlays.toast(fx, ("%s is JAMMED! (Reboot fixes)" % tn) if en else ("「%s」卡住了！（重開機可以修）" % tn), UI.C_WARN, Vector2(fx.size.x / 2.0, tool_grid.global_position.y - 30))
		"jammed", "cooling", "no_target":
			if tool_btns.has(e["tool"]):
				tool_btns[e["tool"]].buzz()
			Audio.sfx("error", 0.0, -8.0)
		"combo_break":
			if int(e["combo"]) >= 3:
				var why := ""
				match String(e["why"]):
					"idle": why = "Too slow" if en else "太慢了"
					"mistake": why = "Mistake" if en else "失誤"
					"angry": why = "Angry customer" if en else "客戶生氣"
				Overlays.float_number(fx, ("Combo lost · %s" if en else "連段中斷・%s") % why, UI.C_DIM, combo_label.global_position + combo_label.size * 0.5)
				Audio.sfx("debuff", 0.0, -4.0)
		"glitch_tier":
			Audio.sfx("glitch")
			Game.main.set_glitch(_glitch_intensity(), 1.0)
			_big_text("【%s】" % Loc.tier_name(int(e["tier"])), GlitchMeter.BAND_COLORS[int(e["tier"])])
		"shuffle":
			_order_tools()
			Overlays.toast(fx, "Reality hiccup: buttons moved!" if en else "現實打嗝：按鈕位置換了！", UI.C_GLITCH, Vector2(fx.size.x / 2.0, tool_grid.global_position.y - 30))
		"quota":
			_big_text("QUOTA MET! Keep scoring!" if en else "業績達標！繼續衝分數！", UI.C_GOOD)
			Audio.sfx("victory", 0.0, -6.0)
		"rewrite":
			_show_rewrite.call_deferred()
		"rule":
			var ri: Dictionary = Desk.RULES[e["id"]]
			_big_text(Loc.pick(ri, "name"), UI.C_GLITCH)
			Audio.sfx("rewrite")
			Game.main.set_glitch(_glitch_intensity(), 1.0)
		"rule_end":
			var ri2: Dictionary = Desk.RULES[e["id"]]
			Overlays.toast(fx, ("%s ended" if en else "「%s」結束了") % Loc.pick(ri2, "name"), UI.C_DIM)
		"end":
			if not Game.training:
				_show_end.call_deferred()

func _glitch_intensity() -> float:
	return clampf((sh.glitch - 30.0) / 70.0, 0.0, 1.0) * 0.35

func _sync_hud() -> void:
	if timer_label == null:
		return
	var en := Loc.lang == "en"
	var tl: float = sh.time_left()
	if Game.training:
		timer_label.text = "--:--"
	else:
		timer_label.text = "%d:%02d" % [int(tl) / 60, int(tl) % 60]
		timer_label.add_theme_color_override("font_color", UI.C_HP if tl < 10.0 and fmod(tl, 1.0) > 0.5 else UI.C_TEXT)
	score_label.text = ("Score %d" if en else "業績 %d") % sh.score
	if sh.kind == "boss":
		var b = null
		for c in sh.customers():
			if c["boss"]:
				b = c
		quota_label.text = ("Boss beaten!" if en else "魔王擊退！") if sh.boss_defeated else (("Beat the boss" if en else "目標：擊退魔王") if b == null else (("Boss %d/%d" if en else "魔王 %d/%d 階段") % [int(b["stage"]), int(b["stages"])]))
	else:
		quota_label.text = ("Served %d/%d" if en else "服務 %d/%d") % [sh.served, sh.quota_n]
	quota_label.add_theme_color_override("font_color", UI.C_GOOD if sh.quota_met() else UI.C_TEXT)
	hp_label.text = ("Sanity %d/%d" if en else "理智 %d/%d") % [maxi(0, sh.hp), sh.max_hp]
	if sh.combo >= 2:
		combo_label.text = ("%d COMBO" if en else "連段 %d") % sh.combo
		mult_label.text = "×%.2f" % (sh.combo_mult() * sh.glitch_mult())
		var k: float = clampf(sh.combo_t / 5.0, 0.0, 1.0)
		combo_label.modulate.a = 0.45 + 0.55 * k
	else:
		combo_label.text = ""
		mult_label.text = ("×%.2f" % sh.glitch_mult()) if sh.glitch_mult() > 1.01 else ""
	if glitch_meter != null:
		glitch_meter.set_value(int(sh.glitch))
		glitch_meter.rewrites = glitch_meter.max_rewrites - sh.rewrites_left
	if sh.glitch_tier != _last_tier:
		_last_tier = sh.glitch_tier
		Game.main.set_glitch(_glitch_intensity())
	_sync_rules()
	star_bar.queue_redraw()

var _rules_sig := ""
func _sync_rules() -> void:
	var sig := ""
	for r in sh.rules.keys():
		sig += "%s:%d;" % [r, ceili(float(sh.rules[r]))]
	if sig == _rules_sig:
		return
	_rules_sig = sig
	for c in rules_row.get_children():
		c.queue_free()
	for r in sh.rules.keys():
		var info: Dictionary = Desk.RULES[r]
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 2)
		hb.add_child(UI.icon(info["icon"], 1.6))
		var left := float(sh.rules[r])
		if left > 0.0:
			hb.add_child(UI.label("%d" % ceili(left), 16, UI.C_GLITCH))
		rules_row.add_child(hb)

func _draw_star_bar(bar: Control) -> void:
	if bar != star_bar:
		return
	var f: Font = UI.font()
	var w := star_bar.size.x
	var h := star_bar.size.y
	var tg: Array = sh.star_targets()
	var top := float(tg[1]) * 1.15
	star_bar.draw_rect(Rect2(0, 3, w, h - 6), Color("1a1424"))
	var k := clampf(float(sh.score) / top, 0.0, 1.0)
	star_bar.draw_rect(Rect2(0, 3, w * k, h - 6), UI.C_GOLD if sh.quota_met() else Color("8a7a3a"))
	for i in 2:
		var x := w * float(tg[i]) / top
		var got: bool = sh.score >= int(tg[i]) and sh.quota_met()
		star_bar.draw_rect(Rect2(x - 1, 0, 2, h), UI.C_EDGE)
		star_bar.draw_string(f, Vector2(x - 8, h - 1), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.C_GOLD if got else UI.C_DIM)

# ------------------------------------------------------------------ input

func _on_window(slot: int) -> void:
	if _state != "play" or sh.phase != "play":
		return
	var c = sh.slots[slot] if slot < sh.slots.size() else null
	if c == null:
		return
	if Game.training and not _tr_select_ok(int(c["uid"])):
		return
	Audio.sfx("click", 0.1, -6.0)
	sh.select(int(c["uid"]))

func _on_tool(tool: String) -> void:
	if _state != "play" or sh.phase != "play" or _paused():
		return
	if Game.training and not _tr_tool_ok(tool):
		return
	sh.use_tool(tool)

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if _state != "play":
		return
	var k: int = ev.keycode
	if k >= KEY_1 and k <= KEY_6:
		var i := k - KEY_1
		if i < sh.tool_order.size():
			_on_tool(String(sh.tool_order[i]))
		get_viewport().set_input_as_handled()
		return
	var wk := [KEY_Q, KEY_W, KEY_E, KEY_R]
	var wi := wk.find(k)
	if wi >= 0 and wi < views.size():
		_on_window(wi)
		get_viewport().set_input_as_handled()
		return
	if k == KEY_LEFT or k == KEY_RIGHT or k == KEY_TAB:
		var cur: int = sh.slot_of(sh.selected)
		var dir := -1 if k == KEY_LEFT else 1
		for step in range(1, views.size() + 1):
			var j := posmod(cur + dir * step, views.size())
			if sh.slots[j] != null:
				_on_window(j)
				break
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ overlays

func _big_text(text: String, col: Color) -> void:
	var l := UI.label(text, 44, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", UI.C_EDGE)
	l.add_theme_constant_override("outline_size", 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var vs := Platform.logical_size()
	l.size = Vector2(vs.x - 40, 120)
	l.position = Vector2(20, vs.y * 0.36)
	l.pivot_offset = l.size * 0.5
	fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).from(Vector2(1.6, 1.6)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)

func _modal_root(alpha: float = 0.78) -> VBoxContainer:
	var root := Control.new()
	UI.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 150
	overlay_parent().add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, alpha)
	UI.full_rect(dim)
	root.add_child(dim)
	var scroll := ScrollContainer.new()
	UI.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(minf(620.0, Platform.logical_size().x - 32), 0)
	center.add_child(vb)
	_modal = root
	return vb

func _close_modal() -> void:
	if _modal != null and is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null

func _shift_title() -> String:
	var en := Loc.lang == "en"
	match sh.kind:
		"elite": return "VIP Shift" if en else "VIP 加班"
		"boss": return "Final Shift: The Eternal Monday" if en else "最終班：永恆星期一"
	return "Regular Shift" if en else "一般值班"

func _show_intro() -> void:
	_state = "intro"
	var en := Loc.lang == "en"
	var vb := _modal_root()
	var fl := int(Game.run.data["floor"]) if Game.run != null else 1
	var t := UI.label(("Floor %d · " % fl if en else "第 %d 層・" % fl) + _shift_title(), 32, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_color_override("font_outline_color", UI.C_EDGE)
	t.add_theme_constant_override("outline_size", 8)
	vb.add_child(t)
	var p := UI.panel(Color("231d3a"), 4)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	p.add_child(pv)
	var goal := ""
	if sh.kind == "boss":
		goal = "Goal: clear all 3 stages of the Eternal Monday before time runs out." if en else "目標：時間內處理完永恆星期一的 3 個階段。"
	else:
		goal = ("Goal: serve %d customers in %d seconds." if en else "目標：%d 秒內服務 %d 位客戶。") % ([sh.quota_n, int(sh.duration)] if en else [int(sh.duration), sh.quota_n])
	pv.add_child(UI.wrap_label(goal, 22, UI.C_TEXT))
	var tg: Array = sh.star_targets()
	pv.add_child(UI.wrap_label(("★ goal met   ★★ %d pts   ★★★ %d pts" if en else "★ 達成目標　★★ %d 分　★★★ %d 分") % [int(tg[0]), int(tg[1])], 19, UI.C_GOLD))
	if sh.kind == "elite":
		pv.add_child(UI.wrap_label("VIP couriers will arrive: 5 needs IN ORDER, worth 3 customers and ×3 score." if en else "VIP 快遞員會出現：5 個需求要「依順序」處理，算 3 位客戶、分數 ×3。", 18, UI.C_ACCENT))
	var news := _new_customer_note()
	if news != "":
		pv.add_child(UI.wrap_label(news, 18, UI.C_ACCENT))
	pv.add_child(UI.wrap_label("Tap a customer, then tap the tool in their bubble. Chain customers for COMBO!" if en else "點客戶 → 按泡泡裡的工具。不失誤地連續服務，衝高「連段」倍率！", 17, UI.C_DIM))
	vb.add_child(p)
	var go := UI.button("Open the counter!" if en else "開始營業！", func():
		_close_modal()
		_state = "countdown"
		_count = 3.0
		_big_text("3", UI.C_TEXT)
		Audio.sfx("click"), 28, Color("2f6f5a"))
	go.custom_minimum_size = Vector2(0, 70)
	vb.add_child(go)

## A one-line heads-up the first floor each special customer can appear.
func _new_customer_note() -> String:
	var en := Loc.lang == "en"
	var fl: int = sh.floor_n
	var ids := []
	match fl:
		2: ids = ["intern", "yesterday"]
		3: ids = ["printer"]
		4: ids = ["shredder"]
	if fl == 3:
		return ("New: %s. Also TRANSFER and REBOOT needs from now on." if en else "新客戶：%s。從這層開始也會出現「轉接」「重開機」需求。") % Loc.pick(Desk.CUSTOMERS["printer"], "name") + "\n" + Loc.pick(Desk.CUSTOMERS["printer"], "tip")
	var lines := []
	for id in ids:
		lines.append("%s：%s" % [Loc.pick(Desk.CUSTOMERS[id], "name"), Loc.pick(Desk.CUSTOMERS[id], "tip")])
	if lines.is_empty():
		return ""
	return ("New customers!\n" if en else "新客戶出現！\n") + "\n".join(lines)

func _show_rewrite() -> void:
	if sh.phase != "rewrite" or (_modal != null and is_instance_valid(_modal)):
		return
	var en := Loc.lang == "en"
	Audio.sfx("rewrite")
	Game.main.set_glitch(0.5, 1.0)
	var vb := _modal_root(0.85)
	var title := UI.label(Loc.t("rewrite_title"), 46, UI.C_GLITCH, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 10)
	vb.add_child(title)
	var sub := "Glitch hit 100! Time stops. Choose a new law of the universe for this shift:" if en else "崩壞指數滿 100！時間暫停。選一條這班生效的新宇宙規則："
	vb.add_child(UI.wrap_label(sub, 19, UI.C_TEXT))
	for rid in sh.rewrite_choices:
		var info: Dictionary = Desk.RULES[rid]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 104)
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, UI.button_box(st, Color("3a1a50")))
		var inner := HBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.full_rect(inner)
		inner.offset_left = 14
		inner.offset_right = -14
		inner.add_theme_constant_override("separation", 12)
		var ic := UI.icon(info["icon"], 4.5)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		inner.add_child(ic)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(UI.label(Loc.pick(info, "name"), 26, UI.C_GLITCH))
		var d := UI.wrap_label(Loc.pick(info, "desc"), 18)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(d)
		inner.add_child(tv)
		btn.add_child(inner)
		var id: String = rid
		btn.pressed.connect(func():
			_close_modal()
			sh.choose_rewrite(id))
		vb.add_child(btn)

func _show_end() -> void:
	if _ended:
		return
	_ended = true
	_state = "end"
	var en := Loc.lang == "en"
	var r: Dictionary = sh.result
	var stars := int(r.get("stars", 0))
	var title := ""
	var col := UI.C_GOLD
	match String(r.get("why", "time")):
		"fired":
			title = "Sanity hit zero…" if en else "理智歸零……"
			col = UI.C_HP
		"boss":
			title = "The Monday is over!" if en else "星期一，終於結束了！"
		_:
			if r.get("met", false):
				title = "Shift complete!" if en else "下班！"
			else:
				title = "Quota missed…" if en else "業績未達標……"
				col = UI.C_WARN
	Audio.sfx("victory" if r.get("met", false) else "defeat")
	Game.main.set_glitch(0.0)
	var vb := _modal_root(0.8)
	var t := UI.label(title, 40, col, HORIZONTAL_ALIGNMENT_CENTER)
	t.add_theme_color_override("font_outline_color", UI.C_EDGE)
	t.add_theme_constant_override("outline_size", 10)
	vb.add_child(t)
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 10)
	vb.add_child(star_row)
	for i in 3:
		var s := UI.label("★", 64, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
		s.add_theme_color_override("font_outline_color", UI.C_EDGE)
		s.add_theme_constant_override("outline_size", 10)
		star_row.add_child(s)
		if i < stars:
			s.pivot_offset = Vector2(32, 40)
			var tw := s.create_tween()
			tw.tween_interval(0.35 + 0.35 * i)
			tw.tween_callback(func():
				s.add_theme_color_override("font_color", UI.C_GOLD)
				Audio.sfx("coin", 0.0, 0.0))
			tw.tween_property(s, "scale", Vector2.ONE, 0.25).from(Vector2(1.8, 1.8)).set_trans(Tween.TRANS_BACK)
	var score_l := UI.label("0", 44, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(score_l)
	var target_score := int(r.get("score", 0))
	var tw2 := score_l.create_tween()
	tw2.tween_method(func(v: float): score_l.text = (("Score %d" if en else "業績 %d") % int(v)), 0.0, float(target_score), 1.0)
	var p := UI.panel(Color("231d3a"), 4)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	p.add_child(grid)
	var rows := []
	if sh.kind != "boss":
		rows.append([("Served" if en else "服務客戶"), "%d / %d" % [int(r["served"]), int(r["quota"])], UI.C_GOOD if r["met"] else UI.C_WARN])
	rows.append([("Best combo" if en else "最高連段"), str(int(r["max_combo"])), UI.C_TEXT])
	rows.append([("Best customer" if en else "單一客戶最高分"), str(int(r["best_customer"])), UI.C_TEXT])
	rows.append([("Angry customers" if en else "生氣離開"), str(int(r["angry"])), UI.C_HP if int(r["angry"]) > 0 else UI.C_TEXT])
	rows.append([("Mistakes" if en else "失誤"), str(int(r["mistakes"])), UI.C_TEXT])
	if int(r.get("time_bonus", 0)) > 0:
		rows.append([("Time bonus" if en else "提早完成加分"), "+%d" % int(r["time_bonus"]), UI.C_GOLD])
	if int(r.get("missing", 0)) > 0:
		rows.append([("Quota penalty" if en else "未達標懲罰"), ("-%d Sanity" if en else "-%d 理智") % (3 * int(r["missing"])), UI.C_HP])
	rows.append([("Sanity lost" if en else "失去理智"), str(int(r["stress"])), UI.C_HP if int(r["stress"]) > 0 else UI.C_TEXT])
	for row in rows:
		grid.add_child(UI.label(row[0], 20, UI.C_DIM))
		grid.add_child(UI.label(row[1], 20, row[2], HORIZONTAL_ALIGNMENT_RIGHT))
	vb.add_child(p)
	var next_txt := "Continue" if en else "繼續"
	if String(r.get("why", "")) == "fired" or (sh.kind == "boss" and not r.get("boss_defeated", false)):
		next_txt = "See results" if en else "查看結果"
	elif not r.get("met", false):
		vb.add_child(UI.wrap_label("Missing the quota costs Sanity and gives fewer reward choices." if en else "沒達標會扣理智，獎勵選項也比較少。", 17, UI.C_WARN))
	var go := UI.button(next_txt, func():
		_close_modal()
		Game.finish_shift(), 26, Color("2f6f5a"))
	go.custom_minimum_size = Vector2(0, 66)
	vb.add_child(go)

func _show_help() -> void:
	var en := Loc.lang == "en"
	var vb := _modal_root(0.85)
	vb.add_child(UI.label("How the counter works" if en else "櫃台怎麼玩", 32, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var lines := []
	if en:
		lines = ["1. Tap a customer (gold frame = selected).", "2. Tap the tool shown in their bubble. Gold-glowing buttons = what they need.",
			"3. Finish a customer to score: needs × COMBO × speed × Glitch.", "4. Mistakes, slowness (5 s) or angry customers break the combo.",
			"5. Patience bar empty = they storm off and you lose Sanity.", "6. Coffee / Apology / Reboot / Transfer have cooldowns, but work on ANYONE: Coffee +25% patience, Apology calms everyone else, Transfer sends a customer away safely.",
			"7. VIPs (yellow bubble) need things IN ORDER.", "8. Glitch: 30 buttons shuffle · 60 score ×1.5 · 90 ×2 · 100 rewrite a rule!",
			"Keys: 1-6 tools · Q/W/E/R or ←/→ customers."]
	else:
		lines = ["1. 點客戶選他（金框＝選中）。", "2. 按他泡泡裡的工具。發金光的按鈕＝他要的東西。",
			"3. 完成客戶得分：需求數 × 連段 × 速度 × 崩壞。", "4. 失誤、太慢（5 秒）或客戶生氣會中斷連段。",
			"5. 耐心條歸零＝客戶生氣離開，扣你的理智。", "6. 咖啡／道歉／重開機／轉接有冷卻，但對「任何人」都有用：咖啡 +25% 耐心、道歉安撫其他人、轉接安全送走客戶。",
			"7. VIP（黃色泡泡）要「依順序」處理。", "8. 崩壞：30 按鈕打亂・60 分數 ×1.5・90 ×2・100 改寫規則！",
			"鍵盤：1-6 工具・Q/W/E/R 或 ←/→ 選客戶。"]
	var p := UI.panel(Color("231d3a"), 4)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	p.add_child(pv)
	for l in lines:
		pv.add_child(UI.wrap_label(l, 18, UI.C_TEXT))
	vb.add_child(p)
	var b := UI.button("Got it" if en else "了解", _close_modal, 24, Color("2f6f5a"))
	b.custom_minimum_size = Vector2(0, 60)
	vb.add_child(b)

func _explain_glitch() -> void:
	var t: int = sh.glitch_tier
	_modal = Overlays.info(overlay_parent(), "%s %d【%s】" % [Loc.t("glitch"), int(sh.glitch), Loc.tier_name(t)],
		"\n".join([Loc.tier_desc(0), Loc.tier_desc(1), Loc.tier_desc(2), Loc.tier_desc(3)]), "i_glitch")

# ------------------------------------------------------------------ training (新人訓練)

const TR_STEPS := 10

func _tr_text(i: int) -> Array:
	## [zh, en, button?]
	match i:
		0: return ["歡迎來到宇宙客服櫃台！客戶會走到窗口，頭上的泡泡＝他要的東西。", "Welcome to the counter! Customers walk up; their bubble shows what they need.", true]
		1: return ["他要一個「蓋章」。按下發金光的「蓋章」按鈕！", "They want a STAMP. Tap the glowing Stamp button!", false]
		2: return ["完成！每完成一位客戶就得分。不失誤地連續完成，「連段」倍率會越來越高！", "Done! Every customer scores. Chain them without mistakes and the COMBO multiplier climbs!", true]
		3: return ["金框＝目前選中的客戶。點右邊那位，改成先服務他。", "Gold frame = selected customer. Tap the one on the right to serve them first.", false]
		4: return ["幫他蓋章！", "Stamp it!", false]
		5: return ["選取會自動換到下一位。他要「表格」和「咖啡」，順序不拘，兩個都給他！", "Selection jumps to the next customer. They want a FORM and a COFFEE, any order!", false]
		6: return ["看窗口下方的「耐心條」：等太久客戶會生氣離開，扣你左上角的「理智」。理智歸零就被開除！", "See the PATIENCE bar under each window. Empty = they storm off and you lose SANITY (top left). Zero sanity = fired!", true]
		7: return ["他快沒耐心了！「咖啡」對任何客戶都能回復耐心（用完要冷卻）。先給他咖啡！", "They're about to explode! COFFEE restores patience on anyone (then cools down). Coffee first!", false]
		8: return ["很好！現在處理他要的：蓋章和表格。", "Nice! Now give them what they want: stamp and form.", false]
		9: return ["用錯工具會扣耐心、斷連段，還會讓「現實崩壞指數」上升。崩壞越高分數越高，滿 100 就能改寫宇宙規則！來試一次。", "Wrong tools cost patience, break the combo and raise REALITY GLITCH. Higher Glitch = higher score, and at 100 you rewrite a law of the universe! Try it.", true]
		10: return ["這就是值班！每班有時間限制和「業績目標」，達標拿星星，星星越多獎勵越好。準備上工吧！", "That's a shift! Each has a timer and a QUOTA. Meet it for stars; more stars, better rewards. Let's go!", true]
	return ["", "", true]

func _tr_target(i: int) -> Array:
	## [global point, below]
	var mid := Vector2(Platform.logical_size().x / 2.0, Platform.logical_size().y * 0.3)
	match i:
		1, 4: return [tool_btns["stamp"].center() - Vector2(0, 50), false]
		3: return [_tr_view_point("b"), true]
		5: return [tool_btns["form"].center() - Vector2(0, 50), false]
		6: return [_tr_view_point("c") + Vector2(0, 90), true]
		7: return [tool_btns["coffee"].center() - Vector2(0, 50), false]
		8: return [tool_btns["stamp"].center() - Vector2(0, 50), false]
	return [mid, true]

func _tr_view_point(tag: String) -> Vector2:
	var uid := int(_tr_uids.get(tag, -1))
	var v = _view_for(uid)
	if v == null:
		return Vector2(Platform.logical_size().x / 2.0, 300)
	return v.global_position + Vector2(v.size.x / 2.0, v.size.y * 0.55)

func _tr_show() -> void:
	if _tr < 0 or not is_inside_tree():
		return
	if _coach == null or not is_instance_valid(_coach):
		_coach = Coach.new()
		overlay_parent().add_child(_coach)
		_coach.next_pressed.connect(_tr_next)
		_coach.skip_pressed.connect(func(): _tr_finish(false))
	await get_tree().process_frame
	if _coach == null or not is_instance_valid(_coach):
		return
	var tx := _tr_text(_tr)
	var tg := _tr_target(_tr)
	# Tool steps: keep the tip box up top so it never hides the customer being served.
	var box_y := -1.0
	if _tr in [1, 4, 5, 7, 8]:
		box_y = 8.0 + Platform.safe["top"] + 52.0
	var btn := ""
	if tx[2]:
		btn = ("Start!" if Loc.lang == "en" else "開始上工") if _tr == 10 else ("Next" if Loc.lang == "en" else "下一步")
	_coach.show_step(tx[1] if Loc.lang == "en" else tx[0], tg[0], btn, mini(_tr + 1, TR_STEPS), TR_STEPS, tg[1], box_y)

func _tr_spawn(tag: String, id: String, needs: Array, slot: int, patience_k: float = 1.0) -> void:
	var c: Dictionary = sh.spawn_customer(id, needs, slot)
	if c.is_empty():
		return
	c["max_patience"] = 30.0
	c["patience"] = 30.0 * patience_k
	_tr_uids[tag] = int(c["uid"])

func _tr_next() -> void:
	Audio.sfx("click")
	match _tr:
		0:
			sh.drain_scale = 0.0
			_tr_spawn("a", "monday_clone", ["stamp"], 1)
			_tr = 1
		2:
			_tr_spawn("a2", "monday_clone", ["form", "coffee"], 0)
			_tr_spawn("b", "late_notice", ["stamp"], 2)
			sh.select(int(_tr_uids["a2"]))
			_tr = 3
		6:
			_tr_spawn("c", "intern", ["stamp", "form"], 1, 0.2)
			sh.select(int(_tr_uids["c"]))
			sh.cooldown["coffee"] = 0.0
			_tr = 7
		9:
			_tr_spawn("d1", "monday_clone", ["stamp", "form"], 0)
			_tr_spawn("d2", "printer", ["coffee", "apology", "form"], 1)
			_tr_spawn("d3", "yesterday", ["form", "stamp"], 2)
			glitch_meter.visible = true
			_tr = -2   # waiting on the rewrite overlay
			if _coach != null and is_instance_valid(_coach):
				_coach.queue_free()
			_coach = null
			sh.force_rewrite(["mass_resolve", "double_pay", "freeze"])
			return
		10:
			_tr_finish(true)
			return
	_tr_show()

func _tr_event(e: Dictionary) -> void:
	var t := String(e["type"])
	match _tr:
		1:
			if t == "complete":
				_tr = 2
				_tr_show()
		3:
			if t == "select" and int(e["uid"]) == int(_tr_uids.get("b", -1)):
				_tr = 4
				_tr_show()
		4:
			if t == "complete":
				_tr = 5
				_tr_show()
		5:
			if t == "complete":
				_tr = 6
				_tr_show()
		7:
			if t == "calm":
				_tr = 8
				_tr_show()
		8:
			if t == "complete":
				_tr = 9
				_tr_show()
		-2:
			if t == "rule":
				_tr = 10
				_tr_show.call_deferred()

func _tr_select_ok(uid: int) -> bool:
	if _tr == 3:
		if uid != int(_tr_uids.get("b", -1)):
			_tr_nudge("Tap the customer on the RIGHT." if Loc.lang == "en" else "點右邊那位客戶喔！")
			return false
	return _tr >= 3 or _tr == -2 or _tr == 10

func _tr_tool_ok(tool: String) -> bool:
	if _tr == 0 or _tr == 2 or _tr == 6 or _tr == 9 or _tr == 3:
		_tr_nudge("Read Lil' Print's tip first ↑" if Loc.lang == "en" else "先看小印的說明喔")
		return false
	if _tr == 7:
		if tool != "coffee":
			_tr_nudge("Coffee first — they're about to explode!" if Loc.lang == "en" else "先給咖啡！他快爆炸了！")
			return false
		return true
	var c = sh.find(sh.selected)
	if c != null and not sh.accepts(c, tool):
		if tool_btns.has(tool):
			tool_btns[tool].buzz()
		_tr_nudge("Not that one — match the picture in the bubble!" if Loc.lang == "en" else "不是這個喔！對照泡泡裡的圖案！")
		return false
	return true

func _tr_nudge(text: String) -> void:
	Audio.sfx("error", 0.0, -6.0)
	Overlays.toast(fx, text, UI.C_WARN)

func _tr_finish(completed: bool) -> void:
	if _coach != null and is_instance_valid(_coach):
		_coach.queue_free()
	_coach = null
	_tr = -1
	Game.main.set_glitch(0.0)
	Game.finish_training(completed)
