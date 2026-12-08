extends "res://src/ui/screens/screen_base.gd"
## 巨夢來襲 — the top-down flight night screen (v0.9 夢境守望者).
## Layout (both orientations): top bar, HUD, glitch meter, the 2.5D arena (camera follows you), and a
## gauge strip (coffee, speed vs. cut threshold, combo). Left thumb: floating joystick (360° flight);
## right thumb: DASH (auto-aimed slash) and GRAPPLE (hold to orbit a giant). Keyboard: WASD/arrows,
## Space/J = dash, Shift/K = grapple.

const ArenaView = preload("res://src/ui/widgets/arena_view.gd")
const GlitchMeter = preload("res://src/ui/widgets/glitch_meter.gd")
const Coach = preload("res://src/ui/widgets/coach.gd")
const Story = preload("res://src/data/story.gd")

var sh = null
var arena = null
var glitch_meter = null
var fx: Control
var timer_label: Label
var score_label: Label
var quota_label: Label
var star_bar: Control
var gauges: Control
var combo_label: Label
var _hitstop := 0.0     # real seconds the sim stays frozen after a hit (impact feel)
var _slowmo := 0.0      # real seconds of slow motion after a giant goes down
var rules_row: HBoxContainer
var hp_label: Label
var _state := "intro"          # intro | countdown | play | end
var _count := 0.0
var _modal: Control = null
var _last_tier := -1
var _ended := false
var _coach = null
var _tr := -1
var _tr_wait := 0.0

func build() -> void:
	sh = Game.shift
	if sh == null:
		Game.goto("map")
		return
	var boss: bool = sh.kind == "boss"
	Audio.music("boss" if boss else "battle")
	var vb := content_root(4)
	vb.add_child(_top())
	vb.add_child(_hud_panel())
	glitch_meter = GlitchMeter.new()
	glitch_meter.show_hint = not Platform.landscape
	glitch_meter.max_rewrites = 2 if sh.has("rewrite_manual") else 1
	glitch_meter.tapped.connect(_explain_glitch)
	glitch_meter.visible = not Game.training or _tr >= 7 or _tr == -2
	vb.add_child(_backed(glitch_meter))
	arena = ArenaView.new()
	arena.sh = sh
	arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena.move_changed.connect(_on_stick)
	arena.dash_pressed.connect(_on_dash)
	arena.grapple_down.connect(_on_grapple_down)
	arena.grapple_up.connect(_on_release)
	vb.add_child(arena)
	vb.add_child(_gauge_row())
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
	if _state == "play" or _state == "countdown":
		if Game.training and _tr >= 0:
			_tr_show.call_deferred()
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

func _top() -> PanelContainer:
	var p := UI.panel(Color("1a1530"), 3)
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	p.add_child(hb)
	hp_label = UI.label("", 19, UI.C_HP)
	hb.add_child(hp_label)
	if Game.run != null and not Game.training:
		hb.add_child(UI.label("$%d" % int(Game.run.data["gold"]), 19, UI.C_GOLD))
		hb.add_child(UI.label("F%d" % int(Game.run.data["floor"]), 17, UI.C_DIM))
	hb.add_child(perk_row(sh.perks))
	hb.add_child(UI.button("II", func():
		_on_release()
		Game.main.open_settings(), 20))
	return p

func _hud_panel() -> PanelContainer:
	var p := UI.panel(Color(0.07, 0.06, 0.14, 1.0), 3)
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	p.add_child(hb)
	timer_label = UI.label("1:00", 32, UI.C_TEXT)
	timer_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
	timer_label.add_theme_constant_override("outline_size", 6)
	timer_label.custom_minimum_size = Vector2(84, 0)
	hb.add_child(timer_label)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 1)
	score_label = UI.label("", 20, UI.C_GOLD)
	mid.add_child(score_label)
	star_bar = Control.new()
	star_bar.custom_minimum_size = Vector2(0, 14)
	star_bar.draw.connect(_draw_star_bar.bind(star_bar))
	mid.add_child(star_bar)
	hb.add_child(mid)
	quota_label = UI.label("", 19, UI.C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	hb.add_child(quota_label)
	var help := UI.button("？", func():
		_on_release()
		_show_help(), 20, Color("3a3456"))
	help.custom_minimum_size = Vector2(44, 40)
	hb.add_child(help)
	return p

func _gauge_row() -> PanelContainer:
	var p := PanelContainer.new()
	var st := UI.flat(Color(0.05, 0.04, 0.1, 0.92))
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	p.add_child(hb)
	gauges = Control.new()
	gauges.custom_minimum_size = Vector2(0, 48)
	gauges.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauges.draw.connect(_draw_gauges.bind(gauges))
	hb.add_child(gauges)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(150, 0)
	right.add_theme_constant_override("separation", 0)
	combo_label = UI.label("", 24, UI.C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	combo_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
	combo_label.add_theme_constant_override("outline_size", 6)
	right.add_child(combo_label)
	rules_row = HBoxContainer.new()
	rules_row.alignment = BoxContainer.ALIGNMENT_END
	rules_row.add_theme_constant_override("separation", 4)
	right.add_child(rules_row)
	hb.add_child(right)
	return p

func _backed(w: Control) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.flat(Color(0.05, 0.04, 0.1, 1.0)))
	p.add_child(w)
	w.visibility_changed.connect(func(): p.visible = w.visible)
	p.visible = w.visible
	return p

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
		b.custom_minimum_size = Vector2(32, 32)
		var inf := info
		b.pressed.connect(func():
			Audio.sfx("click")
			_on_release()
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
	if arena != null:
		arena.input_enabled = _state == "play" and sh.phase == "play" and not _paused()
	_poll_keys()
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
			_big_text("GO!" if Loc.lang == "en" else "起飛！", UI.C_GOLD)
			Audio.sfx("phone")
	elif _state == "play" and not _paused():
		if _hitstop > 0.0:
			_hitstop -= delta
		else:
			var ts := 1.0
			if _slowmo > 0.0:
				_slowmo -= delta
				ts = 0.35
			sh.tick(minf(delta, 0.1) * ts)
		if Game.training:
			_tr_tick(delta)
	elif _paused() and sh.holding:
		sh.release()
	if _paused() and arena != null:
		arena.release_all()
	_drain_events()
	_sync_hud()

func _drain_events() -> void:
	while not sh.events.is_empty():
		var e: Dictionary = sh.events.pop_front()
		_handle(e)
		if Game.training:
			_tr_event(e)

## Short phone vibration (Android browsers / native; silently ignored where unsupported).
func _buzz(ms: int) -> void:
	if not bool(Game.settings.get("haptics", true)):
		return
	Input.vibrate_handheld(ms)

func _g(w) -> Vector2:
	return arena.world_to_global(w) if arena != null else Vector2.ZERO

func _handle(e: Dictionary) -> void:
	var en := Loc.lang == "en"
	match String(e["type"]):
		"spawn":
			var g = sh.find(int(e["uid"]))
			if g != null and g["vip"]:
				Audio.sfx("phone")
				_big_text(("Constellation Beast: cut the stars in order!" if en else "星座巨獸：依星序淨化！") if not g["boss"] else ("THE KING OF NIGHT!" if en else "永夜之王降臨！"), UI.C_GOLD)
			else:
				Audio.sfx("complaint", 0.1, -6.0)
		"hook":
			arena.on_hook()
			Audio.sfx("whoosh", 0.12, -5.0)
			_buzz(8)
		"dash":
			arena.on_dash()
			Audio.sfx_pitch("whoosh", 1.15 if e.get("aimed", false) else 0.95, -3.0)
			_buzz(12)
		"tired":
			Overlays.float_number(fx, "No stardust!" if en else "星塵不夠！", UI.C_DIM, _g(e["at"]))
			Audio.sfx("block", 0.0, -8.0)
		"miss":
			arena.on_miss(e["at"])
			Audio.sfx("error", 0.0, -10.0)
		"cut":
			arena.on_cut(e["at"], e["crit"], e["killed"])
			arena.flash_giant(int(e["uid"]))
			var txt := "+%d" % int(e["score"])
			if e["crit"]:
				txt = ("CRIT +%d" if en else "暴擊 +%d") % int(e["score"])
			Overlays.float_number(fx, txt, UI.C_GLITCH if e["crit"] else UI.C_GOLD, _g(e["at"]), e["crit"])
			var cb0 := mini(12, int(e["combo"]))
			Audio.sfx_pitch("slash", 0.9 + 0.05 * cb0, -1.0)
			Audio.sfx("shatter" if e["killed"] else "stamp", 0.08, -3.0 if e["killed"] else -6.0)
			if e["crit"]:
				Audio.sfx("crit", 0.05, -2.0)
			_hitstop = maxf(_hitstop, (0.075 if e["crit"] else 0.045) + (0.025 if e["killed"] else 0.0))
			_buzz(45 if e["crit"] else 25)
			var cb := int(e["combo"])
			if cb in [5, 15, 25, 35] or (cb > 40 and cb % 10 == 5):
				_big_text(("%d COMBO!" % cb) if en else ("連段 %d！" % cb), UI.C_GOLD)
				Audio.sfx("buff")
			if combo_label != null:
				combo_label.pivot_offset = combo_label.size * Vector2(1.0, 0.5)
				var tw := combo_label.create_tween()
				tw.tween_property(combo_label, "scale", Vector2.ONE, 0.18).from(Vector2(1.35, 1.35))
		"auto":
			arena.on_cut(e["at"], false, true)
			if e.get("src", "") == "burst":
				Overlays.float_number(fx, "+%d" % int(e["score"]), UI.C_GOLD, _g(e["at"]))
			else:
				Overlays.float_number(fx, "AUTO" if en else "自動", UI.C_ACCENT, _g(e["at"]))
				Audio.sfx("card", 0.1, -4.0)
		"starburst":
			arena.on_starburst(e["at"], sh.BURST_R)
			_big_text("STARBURST!" if en else "流星爆發！", UI.C_GOLD)
			Audio.sfx("crit", 0.0, -1.0)
			Audio.sfx("buff", 0.05, -3.0)
			_hitstop = maxf(_hitstop, 0.09)
			_buzz(60)
		"shard":
			if e["kind"] == "light":
				Overlays.float_number(fx, ("+%d Light" if en else "+%d 夢光") % sh.SHARD_LIGHT, UI.C_GOOD, _g(e["at"]))
				Audio.sfx("heal", 0.1, -6.0)
			else:
				Overlays.float_number(fx, ("+%d Stardust" if en else "+%d 星塵") % int(sh.SHARD_DUST), Color("e0b48a"), _g(e["at"]))
				Audio.sfx_pitch("card", 1.5, -8.0)
		"slow":
			Overlays.float_number(fx, "TOO SLOW" if en else "太慢！斬不動", UI.C_DIM, _g(e["at"]))
			Audio.sfx("block", 0.0, -4.0)
		"order":
			Overlays.float_number(fx, "In order!" if en else "照星序！", UI.C_WARN, _g(e["at"]))
			Audio.sfx("error", 0.0, -6.0)
		"resolve":
			var rp := Vector2(float(e["x"]), float(e["y"]))
			arena.on_resolve(String(e["id"]), rp, float(e["h"]), true)
			var at := _g(rp)
			Overlays.float_number(fx, "+%d" % int(e["score"]), UI.C_GOLD, at, true)
			Overlays.float_number(fx, "$+%d" % int(e["pay"]), UI.C_GOOD, at + Vector2(0, 42))
			Audio.sfx("coin")
			Audio.sfx("topple", 0.05, 0.0)
			Audio.sfx("victory", 0.0, -12.0)
			_hitstop = maxf(_hitstop, 0.12)
			_slowmo = 0.45
			_buzz(80)
		"stage":
			_big_text(("Stage %d!" % int(e["stage"])) if en else ("第 %d 階段！" % int(e["stage"])), UI.C_GLITCH)
			Audio.sfx("rewrite")
			Game.main.shake(8.0)
		"warn":
			Audio.sfx("error", 0.0, -8.0)
		"swing":
			Audio.sfx("hit", 0.1, -3.0)
		"aim":
			Audio.sfx("printer_jam", 0.1, -8.0)
		"shoot":
			Audio.sfx("card", 0.1, -2.0)
		"hurt":
			Overlays.float_number(fx, ("-%d Light" if en else "-%d 夢光") % int(e["dmg"]), UI.C_HP, _g(e["at"]), true)
			Audio.sfx("hit_player")
			arena.on_hurt()
			Game.main.shake(6.0)
			_hitstop = maxf(_hitstop, 0.06)
			_buzz(120)
		"forgiven":
			Overlays.float_number(fx, "Undo!" if en else "殘影復原了！", UI.C_ACCENT, _g(e["at"]))
			Audio.sfx("block")
		"snap":
			Audio.sfx("debuff", 0.1, -6.0)
		"stomp":
			var sg = sh.find(int(e["uid"]))
			arena.on_resolve(String(sg["id"]) if sg != null else "monday_clone", Vector2(float(e["x"]), float(e["y"])), float(sg["h"]) if sg != null else 320.0, false)
			Overlays.toast(fx, ("A nightmare reached the Lighthouse! -%d Light" if en else "巨夢撞上了夢燈塔！-%d 夢光") % int(e["stress"]), UI.C_HP)
			Audio.sfx("death")
			Game.main.shake(14.0)
		"grow":
			Overlays.float_number(fx, "+1!" if en else "又冒出一個！", UI.C_WARN, _g(e["at"]))
		"restore":
			Overlays.toast(fx, "The Rust Knight re-forged a core!" if en else "鏽甲騎士重鑄了一顆夢核！", UI.C_WARN)
		"combo_break":
			if int(e["combo"]) >= 3:
				var why := ""
				match String(e["why"]):
					"idle": why = "Too slow" if en else "太久沒斬"
					"hit": why = "Got hit" if en else "被打中"
					"stomp": why = "Lighthouse hit" if en else "燈塔被撞"
				Overlays.float_number(fx, ("Combo lost · %s" if en else "連段中斷・%s") % why, UI.C_DIM, combo_label.global_position + combo_label.size * 0.5)
				Audio.sfx("debuff", 0.0, -4.0)
		"glitch_tier":
			Audio.sfx("glitch")
			Game.main.set_glitch(_glitch_intensity(), 1.0)
			_big_text("【%s】" % Loc.tier_name(int(e["tier"])), GlitchMeter.BAND_COLORS[int(e["tier"])])
		"quota":
			_big_text("GOAL MET! Keep shining!" if en else "守夜目標達成！繼續收集星光！", UI.C_GOOD)
			Audio.sfx("victory", 0.0, -6.0)
		"rewrite":
			_on_release()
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
	return clampf((sh.glitch - 30.0) / 70.0, 0.0, 1.0) * 0.3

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
	score_label.text = ("Starlight %d" if en else "星光 %d") % sh.score
	if sh.kind == "boss":
		var b = null
		for g in sh.giants:
			if g["boss"]:
				b = g
		quota_label.text = ("Night lifted!" if en else "永夜退散！") if sh.boss_defeated else (("Break the King" if en else "目標：淨化永夜之王") if b == null else (("King %d/%d" if en else "永夜 %d/%d 階段") % [int(b["stage"]), int(b["stages"])]))
	else:
		quota_label.text = ("Purified %d/%d" if en else "淨化 %d/%d") % [sh.served, sh.quota_n]
	quota_label.add_theme_color_override("font_color", UI.C_GOOD if sh.quota_met() else UI.C_TEXT)
	hp_label.text = ("Light %d/%d" if en else "夢光 %d/%d") % [maxi(0, sh.hp), sh.max_hp]
	if sh.combo >= 2:
		combo_label.text = ("%d COMBO ×%.1f" if en else "連段 %d ×%.1f") % [sh.combo, sh.combo_mult() * sh.glitch_mult()]
		combo_label.modulate.a = 0.45 + 0.55 * clampf(sh.combo_t / 3.0, 0.0, 1.0)
	else:
		combo_label.text = ("×%.2f" % sh.glitch_mult()) if sh.glitch_mult() > 1.01 else ""
		combo_label.modulate.a = 1.0
	if glitch_meter != null:
		glitch_meter.set_value(int(sh.glitch))
		glitch_meter.rewrites = glitch_meter.max_rewrites - sh.rewrites_left
	if sh.glitch_tier != _last_tier:
		_last_tier = sh.glitch_tier
		Game.main.set_glitch(_glitch_intensity())
	_sync_rules()
	star_bar.queue_redraw()
	gauges.queue_redraw()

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
		hb.add_child(UI.icon(info["icon"], 1.4))
		var left := float(sh.rules[r])
		if left > 0.0:
			hb.add_child(UI.label("%d" % ceili(left), 15, UI.C_GLITCH))
		rules_row.add_child(hb)

func _draw_star_bar(bar: Control) -> void:
	if bar != star_bar:
		return
	var w := star_bar.size.x
	var h := star_bar.size.y
	var f: Font = UI.font()
	var tg: Array = sh.star_targets()
	var top := float(tg[1]) * 1.15
	star_bar.draw_rect(Rect2(0, 3, w, h - 6), Color("1a1424"))
	var k := clampf(float(sh.score) / top, 0.0, 1.0)
	star_bar.draw_rect(Rect2(0, 3, w * k, h - 6), UI.C_GOLD if sh.quota_met() else Color("8a7a3a"))
	for i in 2:
		var x := w * float(tg[i]) / top
		var got: bool = sh.score >= int(tg[i]) and sh.quota_met()
		star_bar.draw_rect(Rect2(x - 1, 0, 2, h), UI.C_EDGE)
		star_bar.draw_string(f, Vector2(x - 8, h), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.C_GOLD if got else UI.C_DIM)

## Coffee and speed gauges. The speed bar's notch = how fast you must fly to cut.
func _draw_gauges(c: Control) -> void:
	if c != gauges:
		return
	var en := Loc.lang == "en"
	var f: Font = UI.font()
	var w := c.size.x
	var lw := 64.0
	var bw := w - lw - 8.0
	# Coffee.
	c.draw_string(f, Vector2(0, 19), "Stardust" if en else "星塵", HORIZONTAL_ALIGNMENT_LEFT, lw, 16, Color("e0b48a"))
	var cr := Rect2(lw, 6, bw, 14)
	c.draw_rect(cr, Color("1a1424"))
	var ck: float = sh.coffee / maxf(1.0, sh.coffee_max)
	var ccol := Color("a9734a") if ck > 0.2 else (UI.C_HP if fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25 else Color("a9734a"))
	if sh.rules.has("free_coffee"):
		ccol = UI.C_GLITCH
	c.draw_rect(Rect2(cr.position, Vector2(cr.size.x * ck, cr.size.y)), ccol)
	c.draw_rect(cr, UI.C_EDGE, false, 2.0)
	# Speed.
	c.draw_string(f, Vector2(0, 42), "Speed" if en else "速度", HORIZONTAL_ALIGNMENT_LEFT, lw, 16, UI.C_ACCENT)
	var sr := Rect2(lw, 29, bw, 14)
	c.draw_rect(sr, Color("1a1424"))
	var top := 1400.0
	var need: float = sh.slash_speed()
	var sk := clampf(sh.speed() / top, 0.0, 1.0)
	var fast: bool = sh.speed() >= need
	c.draw_rect(Rect2(sr.position, Vector2(sr.size.x * sk, sr.size.y)), UI.C_GOLD if fast else Color("5a7a9a"))
	var nx: float = sr.position.x + sr.size.x * clampf(need / top, 0.0, 1.0)
	c.draw_rect(Rect2(nx - 2, sr.position.y - 4, 4, sr.size.y + 8), UI.C_HP)
	c.draw_rect(sr, UI.C_EDGE, false, 2.0)
	if fast:
		c.draw_string(f, Vector2(nx + 6, sr.position.y + 12), "CUT!" if en else "斬得動！", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.C_EDGE)

# ------------------------------------------------------------------ input

func _can_act() -> bool:
	return sh != null and _state == "play" and sh.phase == "play" and not _paused()

func _on_stick(dir: Vector2) -> void:
	if sh == null:
		return
	if not _can_act() or (Game.training and not _tr_move_ok()):
		sh.set_move(Vector2.ZERO)
		return
	sh.set_move(dir)

func _on_dash() -> void:
	if not _can_act():
		return
	if Game.training and not _tr_press_ok():
		return
	sh.dash()

func _on_grapple_down() -> void:
	if not _can_act():
		return
	if Game.training and not _tr_press_ok():
		return
	sh.grapple_press()

func _on_release() -> void:
	if sh != null and sh.holding:
		sh.release()

## Keyboard play (desktop browsers): WASD/arrows move, Space/J dash, Shift/K grapple.
var _kb_move := false
var _kb_dash := false
var _kb_grap := false
func _poll_keys() -> void:
	if sh == null or not is_visible_in_tree():
		return
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v.y += 1.0
	if v != Vector2.ZERO:
		_kb_move = true
		_on_stick(v.normalized())
	elif _kb_move:
		_kb_move = false
		_on_stick(Vector2.ZERO)
	var dk := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J)
	if dk and not _kb_dash:
		_on_dash()
	_kb_dash = dk
	var gk := Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_K)
	if gk and not _kb_grap:
		_on_grapple_down()
	elif not gk and _kb_grap:
		_on_release()
	_kb_grap = gk

# ------------------------------------------------------------------ overlays

func _big_text(text: String, col: Color) -> void:
	var l := UI.label(text, 42, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", UI.C_EDGE)
	l.add_theme_constant_override("outline_size", 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := Platform.logical_size()
	l.size = Vector2(vs.x - 40, 120)
	l.position = Vector2(20, vs.y * 0.3)
	l.pivot_offset = l.size * 0.5
	fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).from(Vector2(1.6, 1.6)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)

func _modal_root(alpha: float = 0.78) -> VBoxContainer:
	_on_release()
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
		"elite": return "Constellation Beast" if en else "星座巨獸"
		"boss": return "Final Night: King of Endless Night" if en else "最終夜：永夜之王"
	return "Nightmares Rising" if en else "巨夢來襲"

func _show_intro() -> void:
	_state = "intro"
	var en := Loc.lang == "en"
	var vb := _modal_root()
	var fl := int(Game.run.data["floor"]) if Game.run != null else 1
	var t := UI.label(("Night %d · " % fl if en else "第 %d 夜・" % fl) + _shift_title(), 30, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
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
		goal = "Goal: purify all 3 phases of the King of Endless Night before dawn runs out." if en else "目標：在時間內淨化永夜之王的 3 個階段。"
	else:
		goal = ("Goal: purify %d nightmares in %d seconds." if en else "目標：%d 秒內淨化 %d 個巨夢。") % ([sh.quota_n, int(sh.duration)] if en else [int(sh.duration), sh.quota_n])
	pv.add_child(UI.wrap_label(goal, 22, UI.C_TEXT))
	var tg: Array = sh.star_targets()
	pv.add_child(UI.wrap_label(("★ goal met   ★★ %d pts   ★★★ %d pts" if en else "★ 達成目標　★★ %d 星光　★★★ %d 星光") % [int(tg[0]), int(tg[1])], 19, UI.C_GOLD))
	if sh.kind == "elite":
		pv.add_child(UI.wrap_label("Constellation Whales: cut their 5 star-cores IN NUMBER ORDER. Count as 2 and give ×3 starlight." if en else "星座巨鯨：5 顆星核要「依星序」淨化。算 2 隻、星光 ×3。", 18, UI.C_ACCENT))
	var news := _new_giant_note()
	if news != "":
		pv.add_child(UI.wrap_label(news, 18, UI.C_ACCENT))
	pv.add_child(UI.wrap_label("Left thumb: drag anywhere to fly. Right: DASH slashes the nearest core (each cut refunds your dash!); hold MOONTHREAD to orbit a giant. Keyboard: WASD + Space / Shift." if en else "左手：任意處拖曳＝360° 飛行。右手：「衝刺」自動瞄準附近夢核（每斬一顆就立刻刷新衝刺！）；按住「月光絲」繞著巨夢轉。鍵盤：WASD＋空白鍵／Shift。", 17, UI.C_DIM))
	vb.add_child(p)
	var go := UI.button("Go!" if en else "起飛！", func():
		_close_modal()
		_state = "countdown"
		_count = 3.0
		_big_text("3", UI.C_TEXT)
		Audio.sfx("click"), 28, Color("2f6f5a"))
	go.custom_minimum_size = Vector2(0, 70)
	vb.add_child(go)

func _new_giant_note() -> String:
	var en := Loc.lang == "en"
	var ids := []
	match int(sh.floor_n):
		2: ids = ["intern", "yesterday"]
		3: ids = ["printer"]
		4: ids = ["shredder"]
	var lines := []
	for id in ids:
		lines.append("%s：%s" % [Loc.pick(Desk.CUSTOMERS[id], "name"), Loc.pick(Desk.CUSTOMERS[id], "tip")])
	if lines.is_empty():
		return ""
	return ("New nightmares!\n" if en else "新的巨夢出現！\n") + "\n".join(lines)

func _show_rewrite() -> void:
	if sh.phase != "rewrite" or (_modal != null and is_instance_valid(_modal)):
		return
	var en := Loc.lang == "en"
	Audio.sfx("rewrite")
	Game.main.set_glitch(0.5, 1.0)
	var vb := _modal_root(0.85)
	var title := UI.label(Loc.t("rewrite_title"), 44, UI.C_GLITCH, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 10)
	vb.add_child(title)
	var sub := "Dream Collapse hit 100! The dream holds its breath. Choose a new law for tonight:" if en else "夢境崩壞滿 100！夢屏住了呼吸。選一條今晚生效的夢境法則："
	vb.add_child(UI.wrap_label(sub, 19, UI.C_TEXT))
	for rid in sh.rewrite_choices:
		var info: Dictionary = Desk.RULES[rid]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 100)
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
			title = "Your Dream Light ran out…" if en else "夢光耗盡了……"
			col = UI.C_HP
		"boss":
			title = "Dawn breaks over Somnia!" if en else "眠城，天亮了！"
		_:
			if r.get("met", false):
				title = "Night held!" if en else "守住這一夜！"
			else:
				title = "Goal missed…" if en else "守夜目標未達成……"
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
	tw2.tween_method(func(v: float): score_l.text = (("Starlight %d" if en else "星光 %d") % int(v)), 0.0, float(target_score), 1.0)
	var p := UI.panel(Color("231d3a"), 4)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	p.add_child(grid)
	var rows := []
	if sh.kind != "boss":
		rows.append([("Nightmares purified" if en else "淨化巨夢"), "%d / %d" % [int(r["served"]), int(r["quota"])], UI.C_GOOD if r["met"] else UI.C_WARN])
	rows.append([("Best combo" if en else "最高連段"), str(int(r["max_combo"])), UI.C_TEXT])
	rows.append([("Best nightmare" if en else "單隻最高星光"), str(int(r["best_customer"])), UI.C_TEXT])
	rows.append([("Lighthouse hits" if en else "燈塔被撞"), str(int(r["angry"])), UI.C_HP if int(r["angry"]) > 0 else UI.C_TEXT])
	rows.append([("Hits taken" if en else "被打中"), str(int(r["mistakes"])), UI.C_TEXT])
	if int(r.get("time_bonus", 0)) > 0:
		rows.append([("Time bonus" if en else "提早完成加分"), "+%d" % int(r["time_bonus"]), UI.C_GOLD])
	if int(r.get("missing", 0)) > 0:
		rows.append([("Missed goal" if en else "未達標懲罰"), ("-%d Light" if en else "-%d 夢光") % (4 * int(r["missing"])), UI.C_HP])
	rows.append([("Light lost" if en else "失去夢光"), str(int(r["stress"])), UI.C_HP if int(r["stress"]) > 0 else UI.C_TEXT])
	for row in rows:
		grid.add_child(UI.label(row[0], 20, UI.C_DIM))
		grid.add_child(UI.label(row[1], 20, row[2], HORIZONTAL_ALIGNMENT_RIGHT))
	vb.add_child(p)
	var next_txt := "Continue" if en else "繼續"
	if String(r.get("why", "")) == "fired" or (sh.kind == "boss" and not r.get("boss_defeated", false)):
		next_txt = "See results" if en else "查看結果"
	elif not r.get("met", false):
		vb.add_child(UI.wrap_label("Missing the goal costs Dream Light and gives fewer reward choices." if en else "沒達標會扣夢光，獎勵選項也比較少。", 17, UI.C_WARN))
	var go := UI.button(next_txt, func():
		_close_modal()
		Game.finish_shift(), 26, Color("2f6f5a"))
	go.custom_minimum_size = Vector2(0, 66)
	vb.add_child(go)

func _show_help() -> void:
	var en := Loc.lang == "en"
	var vb := _modal_root(0.85)
	vb.add_child(UI.label("How to purify nightmares" if en else "怎麼淨化巨夢", 32, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var lines := []
	if en:
		lines = ["1. Drag anywhere: a joystick appears. Fly 360° over Somnia (keyboard: WASD / arrows).",
			"2. DASH (big button, Space) bursts forward and auto-aims at a core near your stick direction. Costs STARDUST, which refills.",
			"3. Fly THROUGH a glowing core while your trail is GOLD to cut it. Every cut refunds your dash and a little stardust: chain them!",
			"4. Hold MOONTHREAD (Shift) to hook a nightmare and orbit it; push the stick sideways to spin faster.",
			"5. Purified nightmares drop STAR SHARDS (stardust, sometimes Dream Light). Fly near to collect them.",
			"6. Every 10 COMBO fires a STARBURST that cuts one core on every nightmare nearby.",
			"7. Red circle = a swat is coming. Get out! Nightmares walk toward the Dream Lighthouse; if they reach it you lose Dream Light.",
			"8. Numbered star-cores must be cut IN ORDER. Iron cores need 2 cuts. Collapse 30/60/90/100: winds · ×1.5 · ×2 · rewrite the dream!"]
	else:
		lines = ["1. 在畫面任意處拖曳會出現搖桿，在眠城上空 360° 自由飛行（鍵盤：WASD／方向鍵）。",
			"2. 「衝刺」（大按鈕、空白鍵）＝瞬間加速，自動瞄準搖桿方向附近的夢核。消耗「星塵」，會自動回復。",
			"3. 軌跡變「金色」時穿過發光的夢核就能斬斷。每斬一顆都會刷新衝刺並回一點星塵——連續斬下去！",
			"4. 按住「月光絲」（Shift）勾住巨夢繞圈，搖桿往側面推會越轉越快。",
			"5. 淨化的巨夢會掉落「星之碎片」（星塵，偶爾有夢光），飛過去就能撿。",
			"6. 每 10 連段發動「流星爆發」：附近每隻巨夢各被斬掉一顆夢核。",
			"7. 紅色圓圈＝要被拍了，快離開！巨夢會走向中央的夢燈塔，撞上會扣夢光。",
			"8. 有編號的星核要「依星序」斬。鐵核要斬 2 下。崩壞 30/60/90/100：亂流・×1.5・×2・改寫夢境！"]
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
	_on_release()
	var t: int = sh.glitch_tier
	_modal = Overlays.info(overlay_parent(), "%s %d【%s】" % [Loc.t("glitch"), int(sh.glitch), Loc.tier_name(t)],
		"\n".join([Loc.tier_desc(0), Loc.tier_desc(1), Loc.tier_desc(2), Loc.tier_desc(3)]), "i_glitch")

# ------------------------------------------------------------------ training (小燈教學)

const TR_STEPS := 9
var _tr_g := -1     # uid of the current practice giant

func _tr_text(i: int) -> Array:
	## [zh, en, button?]
	match i:
		0: return ["我是小燈！惡夢膨脹成了巨夢，正往夢燈塔走。你的星光斗篷能讓你飛——先學怎麼飛。", "I'm Lumi! Nightmares have swollen into giants and they're marching on the Lighthouse. Your starlight cloak lets you fly. First, flying.", true]
		1: return ["用左手在畫面上「拖曳」會出現搖桿，往任何方向推就能飛。繞一圈試試！（鍵盤：WASD）", "DRAG anywhere on the screen: a joystick appears. Push it in any direction to fly. Try a loop! (Keyboard: WASD)", false]
		2: return ["很好！按右下的「衝刺」大按鈕＝瞬間加速。（鍵盤：空白鍵）", "Nice! Tap the big DASH button (bottom right) for a burst of speed. (Keyboard: Space)", false]
		3: return ["巨夢身上發光的星星是「夢核」。朝它推搖桿再按「衝刺」，會自動瞄準，軌跡變金色穿過去就能斬斷！", "The glowing stars on a nightmare are its CORES. Push toward one and DASH: it auto-aims, and a GOLD trail through it cuts it!", false]
		4: return ["淨化了！斬到夢核會立刻刷新衝刺。接著按住「月光絲」勾住巨夢繞圈，搖桿往側面推越轉越快！", "Purified! Each cut refreshes your dash. Now HOLD Moonthread to hook a nightmare and orbit it; push the stick sideways to spin faster!", false]
		5: return ["小心！地上出現「紅色圓圈」＝巨夢要拍你了。立刻飛離圓圈！", "Careful! A RED CIRCLE on the ground means a swat is coming. Fly out of it!", false]
		6: return ["衝刺和月光絲會消耗下方的「星塵」。淨化後掉落的星之碎片可以補充星塵。每 10 連段會發動「流星爆發」！", "Dash and Moonthread burn STARDUST (bottom bar). Star shards dropped by purified nightmares refill it. Every 10 combo fires a STARBURST!", true]
		7: return ["被打中、巨夢撞上燈塔、時間流逝都會讓「夢境崩壞」上升。滿 100 就能改寫夢境法則！來試一次。", "Hits, Lighthouse impacts and time raise DREAM COLLAPSE. At 100 you rewrite the dream! Try it.", true]
		8: return ["這就是守夜！巨夢會從雲海四面八方來，看邊緣箭頭和小地圖。每夜有時間限制和目標，星星越多獎勵越好。起飛吧！", "That's a night watch! Nightmares rise from the cloud sea on every side: watch the edge arrows and minimap. Each night has a timer and a goal. More stars, better rewards. Fly!", true]
	return ["", "", true]

func _tr_target(i: int) -> Array:
	## [global point, below]
	var mid := Vector2(Platform.logical_size().x / 2.0, Platform.logical_size().y * 0.3)
	match i:
		1:
			return [arena.global_position + Vector2(arena.size.x * 0.3, arena.size.y * 0.7), false]
		2:
			return [arena.global_position + arena.dash_center() - Vector2(0, arena.dash_radius()), false]
		4:
			return [arena.global_position + arena.grapple_center() - Vector2(0, arena.grapple_radius()), false]
		3, 5:
			var g = sh.find(_tr_g)
			if g != null:
				for p in g["points"]:
					if p["alive"]:
						return [_g(sh.point_pos(g, p)) - Vector2(0, 30), false]
		6:
			return [gauges.global_position + Vector2(gauges.size.x * 0.5, 0), false]
	return [mid, true]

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
	var box_y: float = 8.0 + float(Platform.safe["top"]) + 40.0
	var btn := ""
	if tx[2]:
		btn = ("Start!" if Loc.lang == "en" else "起飛！") if _tr == 8 else ("Next" if Loc.lang == "en" else "下一步")
	_coach.show_step(tx[1] if Loc.lang == "en" else tx[0], tg[0], btn, mini(_tr + 1, TR_STEPS), TR_STEPS, tg[1], box_y)

## Put a practice giant `dist` ahead of the player (along its facing), kept inside the map.
func _tr_spawn(n: int, dist: float, walk: float) -> void:
	var at: Vector2 = sh.pos + sh.facing * dist
	if at.distance_to(sh.CENTER) < sh.BASE_R + 260.0:
		at = sh.pos + (sh.pos - sh.CENTER).normalized() * dist
	at = at.clamp(Vector2(160, 160), Vector2(sh.W - 160.0, sh.W - 160.0))
	var g: Dictionary = sh.spawn_giant("trainee", at, n)
	g["speed"] = walk
	_tr_g = int(g["uid"])

var _tr_flown0 := 0.0

func _tr_next() -> void:
	Audio.sfx("click")
	match _tr:
		0:
			sh.attacks_on = false
			_tr = 1
			_tr_flown0 = sh.flown
		6:
			_tr = 7
		7:
			glitch_meter.visible = true
			_tr = -2   # waiting on the rewrite overlay
			if _coach != null and is_instance_valid(_coach):
				_coach.queue_free()
			_coach = null
			sh.force_rewrite(["low_gravity", "double_pay", "freeze"])
			return
		8:
			_tr_finish(true)
			return
	_tr_show()

## Re-point the coach as things move (camera, walking giant); check the flying step.
func _tr_tick(delta: float) -> void:
	_tr_wait += delta
	if _coach != null and is_instance_valid(_coach) and _tr in [3, 4, 5] and _tr_wait > 0.1:
		_tr_wait = 0.0
		var tg := _tr_target(_tr)
		_coach.move_target(tg[0], tg[1])
	if _tr == 1 and sh.flown - _tr_flown0 > 420.0:
		_tr = 2
		_tr_show()
	if _tr == 5:
		var g = sh.find(_tr_g)
		if g != null and float(g["tele"]) <= 0.0 and sh.pos.distance_to(sh.giant_pos(g)) < sh.body_r(g) * 2.4:
			g["attack_t"] = minf(float(g["attack_t"]), 0.3)

func _tr_event(e: Dictionary) -> void:
	var t := String(e["type"])
	match _tr:
		2:
			if t == "dash":
				_tr = 3
				_tr_spawn(1, 380.0, 0.0)
				_tr_show()
		3:
			if t == "slow":
				_tr_nudge("Too slow! DASH right before you reach it so your trail is GOLD." if Loc.lang == "en" else "太慢了！靠近時按「衝刺」，讓軌跡變金色再穿過去。")
			elif t == "resolve":
				_tr = 4
				_tr_spawn(3, 420.0, 12.0)
				_tr_show()
		4:
			if t == "miss":
				_tr_nudge("Get closer to the nightmare, then hold Moonthread." if Loc.lang == "en" else "再靠近巨夢一點，然後按住「月光絲」。")
			if t == "resolve":
				_tr = 5
				_tr_spawn(2, 400.0, 8.0)
				sh.attacks_on = true
				_tr_show()
			elif t == "stomp":
				_tr_spawn(3, 420.0, 12.0)
		5:
			if t == "swing":
				_tr_nudge("That's a swat. Keep cutting and stay out of red circles!" if Loc.lang == "en" else "這就是拍擊！繼續斬，記得避開紅圈！")
			if t == "resolve" or t == "stomp":
				sh.attacks_on = false
				_tr = 6
				_tr_show()
		-2:
			if t == "rule":
				_tr = 8
				_tr_show.call_deferred()

## Dash / grapple are taught from step 2; reading steps block them.
func _tr_press_ok() -> bool:
	if _tr in [0, 1, 6, 7, 8]:
		_tr_nudge("Read Lumi's tip first ↑" if Loc.lang == "en" else "先看小燈的說明喔")
		return false
	return true

func _tr_move_ok() -> bool:
	return not (_tr in [0, 6, 7, 8])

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
