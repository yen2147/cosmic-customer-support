extends "res://src/ui/screens/screen_base.gd"
## Battle screen. Portrait = phone layout (one-hand, big hit areas); landscape = desktop layout.
## Input: tap card to select, tap again / tap enemy to play, or drag. Keyboard: 1-0, Tab, Enter, E, Esc.

const CardView = preload("res://src/ui/widgets/card_view.gd")
const CombatantView = preload("res://src/ui/widgets/combatant_view.gd")
const GlitchMeter = preload("res://src/ui/widgets/glitch_meter.gd")
const Rewrites = preload("res://src/core/rewrites.gd")
const Cards = preload("res://src/data/cards.gd")
const Story = preload("res://src/data/story.gd")
const Enemies = preload("res://src/data/enemies.gd")
const Coach = preload("res://src/ui/widgets/coach.gd")

var b = null
var busy := false
var selected_idx := -1
var target_uid := -1
var enemy_views := {}
var player_view = null
var card_views: Array = []
var hand_area: Control
var glitch_meter = null
var energy_label: Label
var draw_btn: Button
var discard_btn: Button
var end_btn: Button
var info_label: Label
var rules_row: HFlowContainer
var devices_row: HBoxContainer
var _gen := 0
var _known_uids := {}
var _card_size := Vector2(132, 190)
var _ended := false

func build() -> void:
	_gen += 1
	busy = false
	selected_idx = -1
	b = Game.battle
	if b == null:
		Game.goto("map")
		return
	var is_boss: bool = Game.run != null and not Game.training and Game.run.is_boss_node(Game.battle_key)
	Audio.music("boss" if is_boss else "battle")
	enemy_views.clear()
	card_views.clear()
	_known_uids.clear()
	if Platform.landscape:
		_build_landscape()
	else:
		_build_portrait()
	_sync_all(false)
	if b.phase == "rewrite":
		_show_rewrite.call_deferred()
	elif b.is_over():
		_post_action_checks.call_deferred()
	if _coach != null and is_instance_valid(_coach):
		_coach.queue_free()
	_coach = null
	if Game.training:
		if _tr < 0:
			_tr = 0
		_tr_show.call_deferred()
	else:
		if _tut < 0 and not Game.meta.get("tutorial_done", false) and not is_boss and b.turn <= 1:
			_tut = 0
		if _tut >= 0:
			_tut_show.call_deferred()
	_add_help_button()
	_build_tally()
	if is_boss and not Game.run.data.get("boss_intro_seen", false):
		Game.run.data["boss_intro_seen"] = true
		Overlays.dialogue(overlay_parent(), Story.SCENES["boss_pre"], func(): pass)

# ------------------------------------------------------------------ layout

func _build_portrait() -> void:
	var lw := Platform.logical_size().x - 24.0
	var cw := clampf(lw / 4.1, 108.0, 140.0)
	_card_size = Vector2(cw, roundf(cw * 1.42))
	var vb := content_root(6)
	vb.add_child(top_bar(int(b.player["hp"])))
	glitch_meter = GlitchMeter.new()
	glitch_meter.tapped.connect(_explain_glitch)
	vb.add_child(glitch_meter)
	rules_row = HFlowContainer.new()
	rules_row.custom_minimum_size = Vector2(0, 26)
	vb.add_child(rules_row)
	var enemy_area := HBoxContainer.new()
	enemy_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	enemy_area.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_area.add_theme_constant_override("separation", 4)
	vb.add_child(enemy_area)
	_add_enemies(enemy_area, 8.0)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	player_view = CombatantView.new()
	player_view.setup(b.player, b, "player", 5.0)
	player_view.tapped.connect(func(_v): _explain_player())
	player_view.custom_minimum_size = Vector2(150, 150)
	prow.add_child(player_view)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_END
	devices_row = HBoxContainer.new()
	devices_row.custom_minimum_size = Vector2(0, 44)
	devices_row.add_theme_constant_override("separation", 6)
	side.add_child(devices_row)
	var info_panel := UI.panel(Color(0.06, 0.05, 0.12, 0.88), 3)
	info_panel.custom_minimum_size = Vector2(0, 96)
	info_label = UI.wrap_label("", 17, UI.C_TEXT)
	info_panel.add_child(info_label)
	side.add_child(info_panel)
	prow.add_child(side)
	vb.add_child(prow)
	hand_area = Control.new()
	hand_area.custom_minimum_size = Vector2(0, _card_size.y + 40)
	hand_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_area.resized.connect(func(): _layout_hand(false))
	vb.add_child(hand_area)
	vb.add_child(_bottom_bar())

func _build_landscape() -> void:
	_card_size = Vector2(128, 182)
	var vb := content_root(6)
	vb.add_child(top_bar(int(b.player["hp"])))
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 14)
	vb.add_child(mid)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(320, 0)
	left.add_theme_constant_override("separation", 6)
	mid.add_child(left)
	player_view = CombatantView.new()
	player_view.setup(b.player, b, "player", 3.6)
	player_view.tapped.connect(func(_v): _explain_player())
	player_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(player_view)
	devices_row = HBoxContainer.new()
	devices_row.custom_minimum_size = Vector2(0, 36)
	devices_row.add_theme_constant_override("separation", 6)
	left.add_child(devices_row)
	var info_panel := UI.panel(Color(0.06, 0.05, 0.12, 0.85), 3)
	info_panel.custom_minimum_size = Vector2(0, 96)
	info_label = UI.wrap_label("", 15, UI.C_TEXT)
	info_panel.add_child(info_label)
	left.add_child(info_panel)
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 6)
	mid.add_child(center)
	glitch_meter = GlitchMeter.new()
	glitch_meter.show_hint = false
	glitch_meter.tapped.connect(_explain_glitch)
	center.add_child(glitch_meter)
	rules_row = HFlowContainer.new()
	rules_row.custom_minimum_size = Vector2(0, 30)
	center.add_child(rules_row)
	var enemy_area := HBoxContainer.new()
	enemy_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	enemy_area.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_area.add_theme_constant_override("separation", 24)
	center.add_child(enemy_area)
	_add_enemies(enemy_area, 5.0)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	vb.add_child(bottom)
	var piles := _piles_box(true)
	piles.custom_minimum_size = Vector2(150, 0)
	bottom.add_child(piles)
	hand_area = Control.new()
	hand_area.custom_minimum_size = Vector2(0, _card_size.y + 24)
	hand_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_area.resized.connect(func(): _layout_hand(false))
	bottom.add_child(hand_area)
	var endbox := VBoxContainer.new()
	endbox.alignment = BoxContainer.ALIGNMENT_END
	endbox.custom_minimum_size = Vector2(170, 0)
	end_btn = UI.button(Loc.t("end_turn") + " (E)", _end_turn, 22, Color("7a3a2a"))
	end_btn.custom_minimum_size = Vector2(165, 64)
	endbox.add_child(end_btn)
	bottom.add_child(endbox)

func _add_enemies(area: HBoxContainer, scale_f: float) -> void:
	var n: int = b.enemies.size()
	for e in b.enemies:
		var spr: String = e["def"].get("sprite", e["id"])
		var sc := scale_f
		var w := PixelArt.size_of(spr).x
		if w > 30:
			sc = scale_f * 0.95
		if n >= 3:
			sc = scale_f * 0.72
		elif n == 2 and not Platform.landscape:
			sc = scale_f * 0.85
		var v = CombatantView.new()
		v.setup(e, b, spr, sc)
		var sz := PixelArt.size_of(spr)
		v.custom_minimum_size = Vector2(maxf(sz.x * sc, 150.0 if n < 3 else 120.0), sz.y * sc + 130)
		v.size_flags_vertical = Control.SIZE_SHRINK_END if Platform.landscape else Control.SIZE_SHRINK_CENTER
		v.tapped.connect(_on_enemy_tapped)
		v.complaint_tapped.connect(_on_complaint_tapped)
		if not e["alive"]:
			v.modulate.a = 0.0
		area.add_child(v)
		enemy_views[e["uid"]] = v

func _piles_box(vertical: bool) -> Container:
	var box: Container = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var orb := UI.panel(Color("2a1f4a"), 4)
	energy_label = UI.label("3/3", 30, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 0)
	ev.add_child(UI.label(Loc.t("energy"), 13, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	ev.add_child(energy_label)
	orb.add_child(ev)
	orb.custom_minimum_size = Vector2(100, 0)
	box.add_child(orb)
	draw_btn = UI.button("", func(): _view_pile("draw"), 16)
	discard_btn = UI.button("", func(): _view_pile("discard"), 16)
	box.add_child(draw_btn)
	box.add_child(discard_btn)
	return box

func _bottom_bar() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var piles := _piles_box(false)
	piles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(piles)
	end_btn = UI.button(Loc.t("end_turn"), _end_turn, 24, Color("7a3a2a"))
	end_btn.custom_minimum_size = Vector2(190, 72)
	hb.add_child(end_btn)
	return hb

# ------------------------------------------------------------------ sync

func _sync_all(animate_hand: bool = true) -> void:
	if b == null:
		return
	if player_view != null:
		var inc: Dictionary = b.incoming_damage() if b.phase == "player" else {"total": 0, "after_block": 0}
		player_view.incoming = int(inc["after_block"])
		player_view.incoming_total = int(inc["total"])
		player_view.sync()
	for uid in enemy_views.keys():
		var v = enemy_views[uid]
		v.targetable = selected_idx >= 0 and _selected_needs_target() and v.data["alive"]
		v.targeted = v.targetable and uid == target_uid
		v.sync()
	glitch_meter.rewrites = b.rewrite_count
	glitch_meter.set_value(b.glitch, not animate_hand)
	_apply_glitch_fx()
	energy_label.text = "%d/%d" % [b.energy, b.base_energy]
	energy_label.add_theme_color_override("font_color", UI.C_ACCENT if b.energy > 0 else UI.C_DIM)
	draw_btn.text = "%s %d" % [Loc.t("draw_pile"), b.draw_pile.size()]
	discard_btn.text = "%s %d" % [Loc.t("discard_pile"), b.discard.size()]
	end_btn.disabled = b.phase != "player" or busy
	_refresh_rules()
	_refresh_devices()
	_rebuild_hand(animate_hand)
	_update_info()
	# top bar HP mirrors battle HP
	var tb := get_child(get_child_count() - 1)
	if tb != null and tb.get_child_count() > 0:
		var top_panel = tb.get_child(0)
		if top_panel is PanelContainer:
			var hpl = top_panel.get_child(0).get_child(0)
			if hpl is Label:
				hpl.text = "HP %d/%d" % [int(b.player["hp"]), int(b.player["max_hp"])]

func _apply_glitch_fx() -> void:
	var tier: int = b.glitch_tier()
	var fx: float = [0.0, 0.06, 0.18, 0.38][tier]
	Game.main.set_glitch(fx)
	if bg != null:
		bg.glitch = b.glitch

func _refresh_rules() -> void:
	for c in rules_row.get_children():
		c.queue_free()
	if b.rewrites.is_empty():
		var l := UI.label(("Rules: standard reality" if Loc.lang == "en" else "現行宇宙規則：標準現實"), 14, UI.C_DIM)
		rules_row.add_child(l)
		return
	for m in b.rewrites:
		var info: Dictionary = Rewrites.INFO[m.id]
		var btn := Button.new()
		btn.text = Loc.pick(info, "name")
		btn.icon = PixelArt.tex(info["icon"])
		btn.expand_icon = false
		btn.add_theme_font_size_override("font_size", 15)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := UI.button_box(st, Color("5a2a6e"))
			sb.content_margin_top = 2
			sb.content_margin_bottom = 4
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			btn.add_theme_stylebox_override(st, sb)
		btn.focus_mode = Control.FOCUS_NONE
		var rid: String = m.id
		btn.pressed.connect(func():
			var inf: Dictionary = Rewrites.INFO[rid]
			Overlays.info(overlay_parent(), Loc.pick(inf, "name"), Loc.pick(inf, "desc"), inf["icon"]))
		rules_row.add_child(btn)

func _refresh_devices() -> void:
	for c in devices_row.get_children():
		c.queue_free()
	if b.devices.is_empty():
		devices_row.add_child(UI.label("—", 16, UI.C_DIM))
		return
	for d in b.devices:
		var dd: Dictionary = Cards.DEVICES[d["id"]]
		var btn := TextureButton.new()
		btn.texture_normal = PixelArt.tex(dd["icon"])
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.custom_minimum_size = Vector2(48, 48)
		var did: Dictionary = d
		btn.pressed.connect(func():
			var ddd: Dictionary = Cards.DEVICES[did["id"]]
			Overlays.info(overlay_parent(), Loc.pick(ddd, "name") + ("+" if did["up"] else ""), Loc.device_text(ddd, did["up"]), ddd["icon"]))
		if int(dd["every"]) > 1:
			var l := UI.label("%d/%d" % [int(d["timer"]), int(dd["every"])], 13, UI.C_GOLD)
			l.position = Vector2(26, 30)
			btn.add_child(l)
		devices_row.add_child(btn)

func _rebuild_hand(animate: bool) -> void:
	for cv in card_views:
		if is_instance_valid(cv) and not cv.is_dragging():
			cv.queue_free()
	card_views.clear()
	for i in b.hand.size():
		var c: Dictionary = b.hand[i]
		var cv = CardView.new()
		cv.hand_index = i
		cv.draggable = true
		cv.compact = not Platform.landscape
		var tgt = null
		if target_uid >= 0:
			tgt = b.find_enemy(target_uid)
		elif b.living_enemies().size() == 1:
			tgt = b.living_enemies()[0]
		cv.target = tgt
		cv.setup(c, _card_size, b)
		cv.playable = b.play_block_reason(i) == "" and _tr_card_ok(i)
		cv.selected = i == selected_idx
		cv.refresh()
		cv.tapped.connect(_on_card_tapped)
		cv.drag_started.connect(_on_drag_started)
		cv.drag_released.connect(_on_drag_released)
		hand_area.add_child(cv)
		card_views.append(cv)
		if animate and not _known_uids.has(c["uid"]):
			cv.position = Vector2(-_card_size.x, hand_area.size.y)
			cv.modulate.a = 0.0
		_known_uids[c["uid"]] = true
	_layout_hand(animate)

func _layout_hand(animate: bool) -> void:
	if hand_area == null:
		return
	var n := card_views.size()
	if n == 0:
		return
	var avail := hand_area.size.x
	var cw := _card_size.x
	var step := minf(cw + 8.0, (avail - cw) / maxf(1.0, n - 1.0))
	var total := cw + step * (n - 1)
	var x0 := (avail - total) / 2.0
	for i in n:
		var cv = card_views[i]
		if not is_instance_valid(cv) or cv.is_dragging():
			continue
		var y := 30.0 if not Platform.landscape else 14.0
		var center_off := (i - (n - 1) / 2.0)
		var rot := center_off * 0.025 if n > 3 else 0.0
		y += absf(center_off) * absf(center_off) * 1.6
		if i == selected_idx:
			y -= 34.0
			rot = 0.0
		var pos := Vector2(x0 + step * i, y)
		cv.z_index = 10 if i == selected_idx else i
		cv.home_pos = pos
		if animate:
			var tw: Tween = cv.create_tween().set_parallel(true)
			tw.tween_property(cv, "position", pos, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(cv, "rotation", rot, 0.22)
			tw.tween_property(cv, "modulate:a", 1.0, 0.18)
			tw.tween_property(cv, "scale", Vector2(1.06, 1.06) if i == selected_idx else Vector2.ONE, 0.15)
		else:
			cv.position = pos
			cv.rotation = rot
			cv.modulate.a = 1.0
			cv.scale = Vector2(1.06, 1.06) if i == selected_idx else Vector2.ONE

## "Cards played this turn" ladder: next reward is shown so the player plans a combo.
func _chain_hint() -> String:
	var n := int(b.turn_stats.get("played", 0))
	var en := Loc.lang == "en"
	var sh: int = b.chain_shift()
	for k in [3, 5, 7]:
		if n < k - sh:
			return ("Combo %d/%d → %s" % [n, k - sh, _chain_reward_text(b.CHAIN_REWARDS[k])]) if en else ("連續處理 %d/%d → %s" % [n, k - sh, _chain_reward_text(b.CHAIN_REWARDS[k])])
	return ("Combo ×%d!" % n) if en else ("連續處理 ×%d！" % n)

func _chain_reward_text(r: String) -> String:
	var en := Loc.lang == "en"
	match r:
		"draw": return "Draw 1" if en else "抽 1 張"
		"energy": return "+1 Energy" if en else "+1 能量"
		"blast": return "6 dmg to ALL" if en else "全體 6 傷害"
	return ""

var _combo_box: Control = null

func _combo_popup(n: int, reward: String) -> void:
	var op: Control = overlay_parent()
	if _combo_box != null and is_instance_valid(_combo_box):
		_combo_box.queue_free()
	var en := Loc.lang == "en"
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 40
	var big := UI.label(("COMBO ×%d" % n) if en else ("連續處理 ×%d" % n), 34 + mini(n, 7) * 3, UI.C_GOLD if reward != "" else UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	big.add_theme_color_override("font_outline_color", UI.C_EDGE)
	big.add_theme_constant_override("outline_size", 10)
	box.add_child(big)
	if reward != "":
		var rl := UI.label(_chain_reward_text(reward), 24, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
		rl.add_theme_color_override("font_outline_color", UI.C_EDGE)
		rl.add_theme_constant_override("outline_size", 8)
		box.add_child(rl)
	op.add_child(box)
	_combo_box = box
	var view := op.get_viewport_rect().size
	box.size = Vector2(view.x, 0)
	box.position = Vector2(0, view.y * 0.36)
	box.pivot_offset = Vector2(view.x / 2.0, 30)
	box.scale = Vector2(1.6, 1.6)
	var tw := box.create_tween()
	tw.tween_property(box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5 if reward == "" else 0.9)
	tw.parallel().tween_property(box, "position:y", box.position.y - 30, 0.9)
	tw.tween_property(box, "modulate:a", 0.0, 0.25)
	tw.tween_callback(box.queue_free)

## Closed-case burst: a puff of paperwork flying out of the defeated customer.
func _paper_burst(at: Vector2) -> void:
	var op: Control = overlay_parent()
	var cols := [Color("f4f1e8"), Color("ffd166"), Color("e8434f"), Color("cfc9e8")]
	for i in 14:
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.color = cols[i % cols.size()]
		r.size = Vector2(randf_range(8, 14), randf_range(10, 16))
		r.pivot_offset = r.size / 2.0
		r.position = at - r.size / 2.0
		r.z_index = 30
		op.add_child(r)
		var ang := randf() * TAU
		var dist := randf_range(60, 150)
		var dest := r.position + Vector2(cos(ang), sin(ang)) * dist + Vector2(0, 40)
		var tw := r.create_tween().set_parallel()
		tw.tween_property(r, "position", dest, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(r, "rotation", randf_range(-6, 6), 0.7)
		tw.tween_property(r, "modulate:a", 0.0, 0.7).set_delay(0.25)
		tw.chain().tween_callback(r.queue_free)

func _update_info() -> void:
	if info_label == null:
		return
	_update_zoom()
	if selected_idx >= 0 and selected_idx < b.hand.size():
		var def: Dictionary = b.card_def(b.hand[selected_idx])
		var tgt = b.find_enemy(target_uid) if target_uid >= 0 else null
		var txt := "【%s】%s" % [Loc.pick(def, "name"), Loc.card_text(def, b, tgt).replace("\n", " ")]
		var reason: String = b.play_block_reason(selected_idx)
		if reason != "":
			txt = "(%s) " % Loc.t(reason if reason in ["no_energy", "unplayable"] else "unplayable") + txt
		txt += _glossary(def)
		info_label.text = txt
		return
	if b.phase == "player":
		var en := Loc.lang == "en"
		var lines := []
		var inc: Dictionary = b.incoming_damage()
		if int(inc["total"]) > 0:
			var saved := int(inc["total"]) - int(inc["after_block"])
			if saved > 0:
				lines.append(("! Incoming %d − Block %d = lose %d HP" % [int(inc["total"]), saved, int(inc["after_block"])]) if en else ("！敵人會打 %d − 格擋 %d ＝ 你扣 %d 血" % [int(inc["total"]), saved, int(inc["after_block"])]))
			else:
				lines.append(("! Incoming: you'll lose %d HP (play Block to reduce)" % int(inc["total"])) if en else ("！敵人會打你 %d 點（打格擋卡可以減少）" % int(inc["total"])))
		lines.append(_chain_hint())
		for e in b.living_enemies():
			var v = enemy_views.get(e["uid"])
			if v != null:
				lines.append("%s：%s" % [Loc.pick(e["def"], "name"), v.intent_text()])
		if lines.size() < 4:
			lines.append("Tap a card to read, tap again to play." if en else "點卡＝看說明，再點一次＝打出")
		info_label.text = "\n".join(lines.slice(0, 4))
	else:
		info_label.text = ""

var _zoom: Control = null

## Portrait: the selected card is shown big above the hand, with its keywords explained.
func _update_zoom() -> void:
	if _zoom != null and is_instance_valid(_zoom):
		_zoom.queue_free()
	_zoom = null
	if _coach != null and is_instance_valid(_coach):
		_coach.visible = selected_idx < 0  # the big card preview needs the space
	if Platform.landscape or selected_idx < 0 or selected_idx >= b.hand.size() or b.phase != "player":
		return
	var def: Dictionary = b.card_def(b.hand[selected_idx])
	var tgt = b.find_enemy(target_uid) if target_uid >= 0 else (b.living_enemies()[0] if b.living_enemies().size() == 1 else null)
	var panel := UI.panel(Color(0.07, 0.05, 0.14, 1.0), 4)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)
	var big = CardView.new()
	big.target = tgt
	big.compact = true
	big.setup(b.hand[selected_idx], Vector2(150, 214), b)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(150, 214)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(big)
	hb.add_child(holder)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 8)
	hb.add_child(tv)
	var cost: int = b.get_cost(b.hand[selected_idx])
	tv.add_child(UI.label(Loc.pick(def, "name"), 22, UI.TYPE_COLORS.get(def.get("type", "junk"), UI.C_TEXT).lightened(0.35)))
	tv.add_child(UI.label(("Costs %d Energy" % cost) if Loc.lang == "en" else ("花費 %d 能量" % cost), 17, UI.C_ACCENT))
	tv.add_child(UI.wrap_label(Loc.card_text(def, b, tgt), 19, UI.C_TEXT))
	var gl := _glossary(def).strip_edges()
	if gl != "":
		tv.add_child(UI.wrap_label(gl.replace("· ", ""), 15, UI.C_DIM))
	tv.add_child(UI.expand_spacer())
	var reason: String = b.play_block_reason(selected_idx)
	var how := ""
	if reason != "":
		how = Loc.t(reason if reason in ["no_energy", "unplayable"] else "unplayable")
	elif _selected_needs_target() and b.living_enemies().size() > 1 and target_uid < 0:
		how = "Tap an enemy to use it on" if Loc.lang == "en" else "點一個敵人來使用"
	else:
		how = "Tap the card again to play" if Loc.lang == "en" else "再點一次卡牌就打出"
	tv.add_child(UI.wrap_label("→ " + how, 19, UI.C_WARN if reason != "" else UI.C_GOOD))
	add_child(panel)
	_zoom = panel
	var lw := Platform.logical_size().x
	var pw: float = lw - 24 - Platform.safe["left"] - Platform.safe["right"]
	panel.z_index = 5
	panel.modulate.a = 0.0
	panel.size = Vector2(pw, 0)
	panel.position = Vector2(12 + Platform.safe["left"], 0)
	await get_tree().process_frame
	if not is_instance_valid(panel):
		return
	panel.size = Vector2(pw, 0)
	await get_tree().process_frame
	if not is_instance_valid(panel):
		return
	var ph := panel.get_combined_minimum_size().y
	panel.size = Vector2(pw, ph)
	panel.position.y = hand_area.global_position.y - 14 - ph  # clear of the raised selected card
	panel.modulate.a = 1.0

func _glossary(def: Dictionary) -> String:
	var seen := {}
	var out := ""
	var effs: Array = def.get("effects", []).duplicate()
	if def.has("bonus"):
		effs += def["bonus"]["effects"]
	for eff in effs:
		if eff["op"] == "status" and not seen.has(eff["status"]):
			seen[eff["status"]] = true
			var st: Dictionary = Loc.STATUS[eff["status"]]
			out += "\n· %s：%s" % [Loc.pick(st, "name"), Loc.pick(st, "desc")]
	if def.has("bonus"):
		var tier := int(def["bonus"]["tier"])
		out += ("\n· Glitch Bonus: active while Glitch is %s or higher (%s)" % [Loc.tier_name(tier), "ON" if b.glitch_tier() >= tier else "off"]) if Loc.lang == "en" else ("\n· 崩壞加成：崩壞指數達【%s】以上時啟動（目前%s）" % [Loc.tier_name(tier), "啟動中" if b.glitch_tier() >= tier else "未啟動"])
	return out

func _selected_needs_target() -> bool:
	if selected_idx < 0 or selected_idx >= b.hand.size():
		return false
	return b.card_def(b.hand[selected_idx]).get("target", "") == "enemy"

# ------------------------------------------------------------------ input

func _on_card_tapped(cv) -> void:
	if busy or b.phase != "player":
		return
	var i: int = cv.hand_index
	if i == selected_idx:
		_try_play_selected()
		return
	_select(i)

func _select(i: int) -> void:
	if not _tr_card_ok(i):
		_tr_nudge()
		return
	selected_idx = i
	Audio.sfx("card", 0.1, -6.0)
	if _selected_needs_target():
		var living: Array = b.living_enemies()
		if target_uid < 0 or b.find_enemy(target_uid) == null or not b.find_enemy(target_uid)["alive"]:
			target_uid = living[0]["uid"] if living.size() == 1 else -1
	_sync_all(true)

func _try_play_selected() -> void:
	if selected_idx < 0:
		return
	var reason: String = b.play_block_reason(selected_idx)
	if reason != "":
		Audio.sfx("error")
		Overlays.toast(overlay_parent(), Loc.t(reason if reason in ["no_energy", "unplayable"] else "unplayable"), UI.C_WARN)
		if selected_idx < card_views.size():
			var cv = card_views[selected_idx]
			var tw: Tween = cv.create_tween()
			tw.tween_property(cv, "rotation", 0.08, 0.05)
			tw.tween_property(cv, "rotation", -0.08, 0.08)
			tw.tween_property(cv, "rotation", 0.0, 0.05)
		return
	if _selected_needs_target():
		var t = b.find_enemy(target_uid)
		if t == null or not t["alive"]:
			var living: Array = b.living_enemies()
			if living.size() == 1:
				target_uid = living[0]["uid"]
			else:
				Overlays.toast(overlay_parent(), Loc.t("tap_target"), UI.C_ACCENT)
				return
	_play(selected_idx, target_uid)

func _on_enemy_tapped(v) -> void:
	if busy:
		return
	var uid: int = v.data["uid"]
	if not v.data["alive"]:
		return
	if selected_idx >= 0 and _selected_needs_target():
		target_uid = uid
		_try_play_selected()
		return
	target_uid = uid
	var txt: String = "%s — %s" % [Loc.pick(v.data["def"], "name"), v.intent_text()]
	if v.data["def"].has("reaction_note"):
		txt += "\n" + Loc.pick(v.data["def"], "reaction_note")
	info_label.text = txt
	_sync_all(false)
	info_label.text = txt

func _on_complaint_tapped(v) -> void:
	var c: Dictionary = v.data["def"]["complaint"]
	var body := "「%s」\n\n%s：%s" % [Loc.pick(c, "text"), ("Resolve by" if Loc.lang == "en" else "受理條件"), Loc.pick(c, "hint")]
	body += ("\n\nReward: they go On Hold (skip next action) + 15 bonus pay." if Loc.lang == "en" else "\n\n受理後：對方進入【保留中】（跳過下次行動），並獲得 15 處理獎金。")
	if v.data["complaint_done"]:
		body += ("\n\n○ RESOLVED" if Loc.lang == "en" else "\n\n○ 已受理")
	if v.data["def"].has("reaction_note"):
		body += "\n\n" + Loc.pick(v.data["def"], "reaction_note")
	Overlays.info(overlay_parent(), "%s %s %s" % [Loc.t("complaint"), v.data["def"].get("case", ""), Loc.pick(v.data["def"], "name")], body, v.sprite_id)

func _on_drag_started(cv) -> void:
	if busy or b.phase != "player":
		return
	selected_idx = cv.hand_index
	cv.z_index = 100
	cv.rotation = 0.0
	cv.scale = Vector2(1.08, 1.08)

func _on_drag_released(cv, gpos: Vector2) -> void:
	if busy or b.phase != "player":
		_layout_hand(true)
		return
	var i: int = cv.hand_index
	var line := hand_area.global_position.y + 10.0
	if gpos.y < line and b.play_block_reason(i) == "":
		var def: Dictionary = b.card_def(b.hand[i])
		if def.get("target", "") == "enemy":
			var hit := -1
			var best := 1e9
			for uid in enemy_views.keys():
				var v = enemy_views[uid]
				if not v.data["alive"]:
					continue
				var r := Rect2(v.global_position, v.size)
				if r.grow(20).has_point(gpos):
					hit = uid
					break
				var d: float = v.sprite_center_global().distance_to(gpos)
				if d < best:
					best = d
					if b.living_enemies().size() == 1:
						hit = uid
			if hit >= 0:
				_play(i, hit)
				return
		else:
			_play(i, -1)
			return
	elif gpos.y < line:
		Audio.sfx("error")
		Overlays.toast(overlay_parent(), Loc.t(b.play_block_reason(i) if b.play_block_reason(i) in ["no_energy", "unplayable"] else "unplayable"), UI.C_WARN)
	selected_idx = i
	_sync_all(true)

func _unhandled_input(event: InputEvent) -> void:
	if b == null or busy or b.phase != "player":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k >= KEY_1 and k <= KEY_9:
			var idx: int = k - KEY_1
			if idx < b.hand.size():
				if idx == selected_idx:
					_try_play_selected()
				else:
					_select(idx)
			get_viewport().set_input_as_handled()
		elif k == KEY_0:
			if b.hand.size() >= 10:
				_select(9)
			get_viewport().set_input_as_handled()
		elif k == KEY_TAB or k == KEY_UP or k == KEY_DOWN:
			var living: Array = b.living_enemies()
			if not living.is_empty():
				var pos := 0
				for j in living.size():
					if living[j]["uid"] == target_uid:
						pos = (j + 1) % living.size()
				target_uid = living[pos]["uid"]
				_sync_all(false)
			get_viewport().set_input_as_handled()
		elif k == KEY_LEFT or k == KEY_RIGHT:
			if not b.hand.is_empty():
				var d := -1 if k == KEY_LEFT else 1
				_select(posmod(selected_idx + d if selected_idx >= 0 else 0, b.hand.size()))
			get_viewport().set_input_as_handled()
		elif k == KEY_ENTER or k == KEY_SPACE or k == KEY_KP_ENTER:
			_try_play_selected()
			get_viewport().set_input_as_handled()
		elif k == KEY_E:
			_end_turn()
			get_viewport().set_input_as_handled()

func _view_pile(which: String) -> void:
	if b == null:
		return
	var pile: Array = b.draw_pile if which == "draw" else b.discard
	var title := Loc.t("draw_pile") if which == "draw" else Loc.t("discard_pile")
	if which == "draw":
		title += (" (order hidden)" if Loc.lang == "en" else "（順序隱藏）")
	Overlays.deck_picker(overlay_parent(), pile, title, Callable())

func _explain_glitch() -> void:
	var body := ""
	for t in 4:
		body += "【%s】%s\n" % [Loc.tier_name(t), Loc.tier_desc(t)]
	body += ("\nReality Rewrites this battle: %d / %d" % [b.rewrite_count, b.REWRITE_CAP]) if Loc.lang == "en" else ("\n本場現實重寫次數：%d / %d" % [b.rewrite_count, b.REWRITE_CAP])
	Overlays.info(overlay_parent(), Loc.t("glitch") + " %d" % b.glitch, body, "i_glitch")

# ------------------------------------------------------------------ actions

func _play(idx: int, tuid: int) -> void:
	if busy or b.phase != "player":
		return
	if not _tr_card_ok(idx):
		_tr_nudge()
		_sync_all(true)
		return
	var gen := _gen
	var cv = card_views[idx] if idx < card_views.size() else null
	var def: Dictionary = b.card_def(b.hand[idx])
	busy = true
	if not b.play_card(idx, tuid):
		busy = false
		return
	match def["type"]:
		"enforce": Audio.sfx("stamp")
		"exploit": Audio.sfx("glitch", 0.1, -3.0)
		"device": Audio.sfx("printer_jam", 0.05, -4.0)
		_: Audio.sfx("card")
	selected_idx = -1
	if cv != null and is_instance_valid(cv):
		card_views.erase(cv)
		var dest := Vector2(hand_area.size.x / 2.0 - _card_size.x / 2.0, -260)
		if tuid >= 0 and enemy_views.has(tuid):
			dest = enemy_views[tuid].sprite_center_global() - hand_area.global_position - _card_size / 2.0
		cv.z_index = 100
		var tw: Tween = cv.create_tween().set_parallel(true)
		tw.tween_property(cv, "position", dest, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(cv, "scale", Vector2(0.6, 0.6), 0.18)
		tw.tween_property(cv, "modulate:a", 0.0, 0.22).set_delay(0.08)
		tw.chain().tween_callback(cv.queue_free)
	await get_tree().create_timer(0.12).timeout
	if gen != _gen:
		return
	await _process_events(b.take_events(), gen)
	if gen != _gen:
		return
	busy = false
	_sync_all(true)
	_post_action_checks()
	_tut_event("played")
	_tr_event("played")

func _end_turn() -> void:
	if busy or b == null or b.phase != "player":
		return
	if Game.training and _tr >= 0 and not _tr_allow_end:
		_tr_nudge()
		return
	var gen := _gen
	busy = true
	selected_idx = -1
	end_btn.disabled = true
	Audio.sfx("turn")
	for cv in card_views:
		if is_instance_valid(cv):
			var tw: Tween = cv.create_tween().set_parallel(true)
			tw.tween_property(cv, "position", Vector2(hand_area.size.x, cv.position.y + 60), 0.25)
			tw.tween_property(cv, "modulate:a", 0.0, 0.25)
	_tally_finish()
	b.end_turn()
	await get_tree().create_timer(0.25).timeout
	if gen != _gen:
		return
	await _process_events(b.take_events(), gen)
	if gen != _gen:
		return
	busy = false
	_sync_all(true)
	_post_action_checks()
	_tut_event("turn")
	_tr_event("turn")

func _speed() -> float:
	return 0.5 if Game.settings.get("fast", false) else 1.0

func _view_for(uid: int):
	if uid == 0:
		return player_view
	return enemy_views.get(uid)

func _process_events(evs: Array, gen: int) -> void:
	var sp := _speed()
	var op: Control = overlay_parent()
	for ev in evs:
		if gen != _gen:
			return
		var t: String = ev["t"]
		match t:
			"damage":
				var v = _view_for(int(ev["uid"]))
				if v == null or not is_instance_valid(v):
					continue
				v.disp_block = maxi(0, v.disp_block - int(ev["blocked"]))
				v.disp_hp -= int(ev["lost"])
				v.refresh()
				if int(ev["lost"]) > 0:
					Overlays.float_number(op, "-%d" % int(ev["lost"]), Color("ff6b6b"), v.sprite_center_global(), int(ev["lost"]) >= 12)
					if int(ev["uid"]) != 0 and b.phase in ["player", "rewrite", "won"]:
						_tally_add(int(ev["lost"]))
					v.flash()
				elif int(ev["blocked"]) > 0:
					Overlays.float_number(op, ("Blocked" if Loc.lang == "en" else "格擋"), UI.C_BLOCK, v.sprite_center_global())
				if int(ev["uid"]) == 0:
					Audio.sfx("hit_player")
					if int(ev["lost"]) > 0:
						Game.main.shake(8.0)
				else:
					Audio.sfx("hit")
					if int(ev["lost"]) >= 12:
						Game.main.shake(4.0 + minf(float(ev["lost"]) / 3.0, 10.0))
						Overlays.float_number(op, ("CRITICAL!" if Loc.lang == "en" else "重擊！"), UI.C_GOLD, v.sprite_center_global() - Vector2(0, 54), true)
						await get_tree().create_timer(0.08 * sp).timeout
				await get_tree().create_timer(0.09 * sp).timeout
			"hp_loss":
				var v2 = _view_for(int(ev["uid"]))
				if v2 == null or not is_instance_valid(v2):
					continue
				v2.disp_hp -= int(ev["amount"])
				v2.refresh()
				Overlays.float_number(op, "-%d" % int(ev["amount"]), Color("e0c060"), v2.sprite_center_global())
				await get_tree().create_timer(0.08 * sp).timeout
			"block":
				var v3 = _view_for(int(ev["uid"]))
				if v3 == null or not is_instance_valid(v3):
					continue
				v3.disp_block += int(ev["amount"])
				v3.refresh()
				Overlays.float_number(op, "+%d" % int(ev["amount"]), UI.C_BLOCK, v3.sprite_center_global())
				Audio.sfx("block", 0.08, -3.0)
			"heal":
				var v4 = _view_for(int(ev["uid"]))
				if v4 != null and is_instance_valid(v4):
					v4.disp_hp += int(ev["amount"])
					v4.refresh()
					Overlays.float_number(op, "+%d" % int(ev["amount"]), UI.C_GOOD, v4.sprite_center_global())
					Audio.sfx("heal")
			"status":
				var v5 = _view_for(int(ev["uid"]))
				if v5 != null and is_instance_valid(v5):
					v5.refresh()
					var s: String = ev["status"]
					var amt := int(ev["amount"])
					var good: bool = Loc.STATUS.get(s, {}).get("good", false)
					if s == "hold":
						Overlays.float_number(op, Loc.status_name(s) + "!", UI.C_ACCENT, v5.sprite_center_global() - Vector2(0, 30))
						Audio.sfx("phone")
					else:
						Overlays.float_number(op, "%s %+d" % [Loc.status_name(s), amt], UI.C_GOOD if good else UI.C_WARN, v5.sprite_center_global() - Vector2(0, 30))
						Audio.sfx("buff" if good else "debuff", 0.05, -4.0)
					await get_tree().create_timer(0.05 * sp).timeout
			"immune":
				var v6 = _view_for(int(ev["uid"]))
				if v6 != null and is_instance_valid(v6):
					Overlays.float_number(op, ("Processed" if Loc.lang == "en" else "已受理，無法保留"), UI.C_DIM, v6.sprite_center_global() - Vector2(0, 30))
			"glitch":
				glitch_meter.set_value(int(ev["value"]))
				glitch_meter.rewrites = b.rewrite_count
				if bg != null:
					bg.glitch = int(ev["value"])
				if int(ev["tier"]) > int(ev["old_tier"]):
					Audio.sfx("glitch")
					Game.main.set_glitch([0.0, 0.06, 0.18, 0.38][int(ev["tier"])], 0.6)
					Overlays.toast(op, "%s【%s】" % [Loc.t("glitch"), Loc.tier_name(int(ev["tier"]))], [UI.C_TEXT, UI.C_GOLD, UI.C_WARN, UI.C_GLITCH][int(ev["tier"])])
					await get_tree().create_timer(0.25 * sp).timeout
				elif int(ev["tier"]) < int(ev["old_tier"]):
					Game.main.set_glitch([0.0, 0.06, 0.18, 0.38][int(ev["tier"])])
			"death":
				var v7 = _view_for(int(ev["uid"]))
				if v7 != null and is_instance_valid(v7) and v7 != player_view:
					v7.disp_hp = 0
					v7.refresh()
					_paper_burst(v7.sprite_center_global())
					v7.die()
					Audio.sfx("stamp")
					Audio.sfx("death", 0.06, -4.0)
					Game.main.shake(6.0)
					if target_uid == int(ev["uid"]):
						target_uid = -1
					await get_tree().create_timer(0.5 * sp).timeout
			"enemy_action":
				var v8 = _view_for(int(ev["uid"]))
				if v8 != null and is_instance_valid(v8):
					await get_tree().create_timer(0.28 * sp).timeout
					v8.lunge()
					var intent: String = ev.get("intent", "")
					if intent == "defend":
						Audio.sfx("block")
					elif intent == "buff":
						Audio.sfx("buff")
					elif intent == "debuff":
						Audio.sfx("debuff")
					var mv: Dictionary = v8.data["def"]["moves"].get(ev["move"], {})
					Overlays.float_number(op, str(mv.get("name", "")), Color.WHITE, v8.sprite_center_global() - Vector2(0, 70))
					await get_tree().create_timer(0.18 * sp).timeout
			"enemy_skip":
				var v9 = _view_for(int(ev["uid"]))
				if v9 != null and is_instance_valid(v9):
					await get_tree().create_timer(0.2 * sp).timeout
					Overlays.float_number(op, ("On Hold... zzz" if Loc.lang == "en" else "保留中……zzz"), UI.C_ACCENT, v9.sprite_center_global() - Vector2(0, 60))
					Audio.sfx("phone", 0.0, -6.0)
					await get_tree().create_timer(0.35 * sp).timeout
			"complaint":
				var v10 = _view_for(int(ev["uid"]))
				Audio.sfx("complaint")
				if v10 != null and is_instance_valid(v10):
					v10.refresh()
					var e: Dictionary = v10.data
					var line := Loc.pick(e["def"]["complaint"], "line")
					Overlays.toast(op, "○ %s\n「%s」 +15$" % [Loc.t("satisfied"), line], UI.C_GOOD, v10.sprite_center_global() - Vector2(0, 40), 2.4)
				await get_tree().create_timer(0.6 * sp).timeout
			"rewrite":
				var info: Dictionary = Rewrites.INFO[ev["id"]]
				Audio.sfx("rewrite")
				Game.main.set_glitch(0.06, 1.0)
				Overlays.toast(op, "%s：%s" % [Loc.t("rewrite_title"), Loc.pick(info, "name")], UI.C_GLITCH, Vector2(-1, -1), 2.0)
				_refresh_rules()
				await get_tree().create_timer(0.5 * sp).timeout
			"enemy_react":
				var v11 = _view_for(int(ev["uid"]))
				if v11 != null and is_instance_valid(v11) and v11.data["def"].has("reaction_note"):
					v11.flash()
					Overlays.float_number(op, ("Reacts!" if Loc.lang == "en" else "反應！"), UI.C_GLITCH, v11.sprite_center_global() - Vector2(0, 50))
					await get_tree().create_timer(0.3 * sp).timeout
			"enemy_phase":
				var line2: String = ev.get("line", "")
				if line2 != "":
					Audio.sfx("error")
					Game.main.shake(12.0)
					Overlays.toast(op, "「%s」" % line2, UI.C_HP, Vector2(-1, -1), 2.4)
					await get_tree().create_timer(0.8 * sp).timeout
			"chain":
				var rw: String = ev.get("reward", "")
				_combo_popup(int(ev["n"]), rw)
				if rw != "":
					Audio.sfx("coin", 0.0, -2.0)
					await get_tree().create_timer(0.25 * sp).timeout
			"overtime":
				Overlays.toast(op, Loc.t("overtime"), UI.C_WARN)
				Audio.sfx("phone")
			"reality_tear":
				Overlays.toast(op, Loc.t("tear"), UI.C_GLITCH)
				Game.main.set_glitch(0.38, 0.8)
			"execute":
				var v12 = _view_for(int(ev["uid"]))
				if v12 != null and is_instance_valid(v12):
					Overlays.float_number(op, ("CASE CLOSED!" if Loc.lang == "en" else "強制結案！"), UI.C_HP, v12.sprite_center_global() - Vector2(0, 60), true)
					Game.main.shake(10.0)
			"counter":
				var v13 = _view_for(int(ev["uid"]))
				if v13 != null and is_instance_valid(v13):
					Overlays.float_number(op, ("Countersuit!" if Loc.lang == "en" else "反訴！"), UI.C_GOLD, v13.sprite_center_global() - Vector2(0, 50))
			"junk":
				Overlays.toast(op, ("+%d junk card(s) in discard" % int(ev["count"])) if Loc.lang == "en" else ("棄牌堆被塞了 %d 張雜務卡" % int(ev["count"])), UI.C_DIM)
			"strip":
				var v14 = _view_for(int(ev["uid"]))
				if v14 != null and is_instance_valid(v14):
					v14.disp_block = 0
					v14.refresh()
			"bonus":
				Overlays.toast(op, Loc.t("bonus_tag") + "!", UI.C_GLITCH, Vector2(-1, Platform.logical_size().y * 0.55), 0.9)
			"replay":
				Overlays.toast(op, ("Déjà vu!" if Loc.lang == "en" else "既視感！"), UI.C_GLITCH, Vector2(-1, Platform.logical_size().y * 0.5), 0.9)
			"device":
				Audio.sfx("printer_jam", 0.15, -10.0)
				await get_tree().create_timer(0.12 * sp).timeout
			"device_added", "device_removed":
				_refresh_devices()
			"shuffle":
				Audio.sfx("draw", 0.1, -4.0)
			"turn_start":
				_tally_reset()
				if int(ev["turn"]) > 1:
					Overlays.toast(op, ("Turn %d" if Loc.lang == "en" else "第 %d 回合") % int(ev["turn"]), UI.C_DIM, Vector2(-1, Platform.logical_size().y * 0.62), 0.8)
			"warning":
				preload("res://src/core/save_system.gd").log_error("battle warning: %s" % str(ev))
	_sync_all(true)

func _post_action_checks() -> void:
	if b == null or _ended:
		return
	if b.phase == "rewrite":
		_show_rewrite()
	elif Game.training and b.phase in ["won", "lost"]:
		_tally_reset()
		_ended = true
		busy = true
		_tr_close_coach()
		Audio.sfx("victory")
		Game.main.set_glitch(0.0)
		await get_tree().create_timer(1.0).timeout
		_tr_complete(b.phase == "won")
	elif b.phase == "won":
		_tally_reset()
		_ended = true
		busy = true
		Audio.sfx("victory")
		Game.main.set_glitch(0.0)
		Overlays.toast(overlay_parent(), Loc.t("victory"), UI.C_GOLD, Vector2(-1, -1), 1.6)
		await get_tree().create_timer(1.4).timeout
		Game.finish_battle()
	elif b.phase == "lost":
		_ended = true
		busy = true
		Audio.sfx("defeat")
		Game.main.set_glitch(0.3, 1.0)
		Overlays.toast(overlay_parent(), Loc.t("defeat"), UI.C_HP, Vector2(-1, -1), 1.8)
		await get_tree().create_timer(1.6).timeout
		Game.finish_battle()

func _show_rewrite() -> void:
	if b.phase != "rewrite":
		return
	busy = true
	Audio.sfx("rewrite")
	Game.main.set_glitch(0.5, 1.0)
	var root := Control.new()
	UI.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 150
	overlay_parent().add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.0, 0.12, 0.85)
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
	vb.add_theme_constant_override("separation", 14)
	vb.custom_minimum_size = Vector2(minf(1100.0, Platform.logical_size().x - 32), 0)
	center.add_child(vb)
	var title := UI.label(Loc.t("rewrite_title"), 48, UI.C_GLITCH, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", UI.C_EDGE)
	title.add_theme_constant_override("outline_size", 10)
	vb.add_child(title)
	vb.add_child(UI.wrap_label(Loc.t("rewrite_sub"), 20, UI.C_TEXT))
	var choices: Container = HBoxContainer.new() if Platform.landscape else VBoxContainer.new()
	choices.add_theme_constant_override("separation", 14)
	vb.add_child(choices)
	for i in b.rewrite_choices.size():
		var rid: String = b.rewrite_choices[i]
		var info: Dictionary = Rewrites.INFO[rid]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 120) if not Platform.landscape else Vector2(250, 280)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, UI.button_box(st, Color("3a1a50")))
		var inner: Container = HBoxContainer.new() if not Platform.landscape else VBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.full_rect(inner)
		inner.offset_left = 14
		inner.offset_right = -14
		inner.offset_top = 10
		inner.offset_bottom = -10
		inner.add_theme_constant_override("separation", 12)
		inner.add_child(UI.icon(info["icon"], 5.0))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(UI.label(Loc.pick(info, "name"), 26, UI.C_GLITCH))
		var d := UI.wrap_label(Loc.pick(info, "desc"), 19)
		tv.add_child(d)
		inner.add_child(tv)
		btn.add_child(inner)
		var idx: int = i
		btn.pressed.connect(func():
			Audio.sfx("stamp")
			root.queue_free()
			b.choose_rewrite(idx)
			busy = false
			var gen := _gen
			busy = true
			await _process_events(b.take_events(), gen)
			if gen != _gen:
				return
			busy = false
			_sync_all(true)
			_post_action_checks()
			_tr_event("rewrite"))
		choices.add_child(btn)
		btn.modulate.a = 0.0
		var tw := btn.create_tween()
		tw.tween_interval(0.15 * i)
		tw.tween_property(btn, "modulate:a", 1.0, 0.25)
	vb.add_child(UI.label(("Rewrite %d / %d this battle" % [b.rewrite_count + 1, b.REWRITE_CAP]) if Loc.lang == "en" else ("本場第 %d / %d 次重寫" % [b.rewrite_count + 1, b.REWRITE_CAP]), 16, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))

# ------------------------------------------------------------------ tutorial (first battle only)

var _tut := -1
var _coach = null
const TUT_STEPS := 6

func _tut_show() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _tut < 0 or b == null or b.is_over() or not is_inside_tree():
		return
	var en := Loc.lang == "en"
	var enemy_v = null
	for e in b.living_enemies():
		enemy_v = enemy_views.get(e["uid"])
		break
	var txt := ""
	var pos := Vector2.ZERO
	var btn := ""
	match _tut:
		0:
			if enemy_v == null:
				return _tut_finish()
			txt = "These are angry CUSTOMERS. Bring their HP (red bar) to 0 to close the case!" if en else "這些是來客訴的「客戶」。把他們的紅色生命條打到 0，就能「結案」！"
			pos = enemy_v._hp_bar.global_position + Vector2(enemy_v._hp_bar.size.x / 2.0, enemy_v._hp_bar.size.y)
			btn = "Next" if en else "下一步"
		1:
			if enemy_v == null:
				return _tut_finish()
			txt = "The icon above them is what they'll do NEXT turn. Sword + number = how hard they'll hit you (4×2 = twice for 4)." if en else "頭上的圖示＝他「下回合」要做的事。劍＋數字＝要打你幾點（4×2 就是打 2 次，每次 4 點）。"
			pos = enemy_v._intent_box.global_position + Vector2(enemy_v._intent_box.size.x / 2.0, 0)
			btn = "Next" if en else "下一步"
		2:
			txt = "These are your cards. Tap one to read it, tap it again to play it. Try it now!" if en else "下面是你的卡牌。點一下看說明，再點一次就打出去。現在試試看！"
			pos = hand_area.global_position + Vector2(hand_area.size.x / 2.0, 20)
		3:
			txt = "Each card costs Energy (number in the corner). You get 3 per turn. Out of energy? Press END TURN." if en else "卡牌左上角的數字是「能量」花費，每回合 3 點。用完了就按右下角「結束回合」。"
			pos = end_btn.global_position + Vector2(end_btn.size.x / 2.0, 0)
		4:
			var cv = enemy_v._complaint_btn if enemy_v != null else null
			if cv == null:
				_tut = 5
				return _tut_show()
			txt = "The yellow COMPLAINT tag is what they really want. Tap it! Do what it says and they skip a turn, plus you get bonus pay." if en else "黃色「! 訴求」是客戶真正想要的。點它看條件，照做的話他會暫停一回合，你還有獎金！"
			pos = cv.global_position + Vector2(cv.size.x / 2.0, cv.size.y)
			btn = "Got it" if en else "知道了"
		5:
			txt = "Purple Exploit cards raise REALITY GLITCH. Higher = some cards get stronger. At 100 you rewrite a law of physics!" if en else "紫色「系統漏洞」卡會讓上面的「現實崩壞指數」上升。越高某些卡越強，滿 100 還能改寫一條宇宙規則！"
			pos = glitch_meter.global_position + Vector2(glitch_meter.size.x / 2.0, glitch_meter.size.y)
			btn = "Let's work!" if en else "開始上班！"
		_:
			return _tut_finish()
	if _coach == null or not is_instance_valid(_coach):
		_coach = Coach.new()
		overlay_parent().add_child(_coach)
		_coach.next_pressed.connect(func():
			Audio.sfx("click")
			_tut += 1
			_tut_show())
		_coach.skip_pressed.connect(_tut_finish)
	_coach.show_step(txt, pos, btn, _tut + 1, TUT_STEPS, _tut in [0, 4, 5])

func _tut_event(what: String) -> void:
	if _tut < 0 or b == null:
		return
	if b.is_over():
		_tut_finish()
		return
	if (_tut == 2 and what == "played") or (_tut == 3 and what == "turn"):
		_tut += 1
		_tut_show()

func _tut_finish() -> void:
	_tut = -1
	if _coach != null and is_instance_valid(_coach):
		_coach.queue_free()
	_coach = null
	Game.meta["tutorial_done"] = true
	Game.save_meta()

# ------------------------------------------------------------------ help (always available)

func _add_help_button() -> void:
	# "? 說明" sits on the rules line (the top bar is full on phones) and opens the picture guide.
	if rules_row == null:
		return
	var parent := rules_row.get_parent()
	var idx := rules_row.get_index()
	parent.remove_child(rules_row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	rules_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(rules_row)
	var q := UI.button("? Help" if Loc.lang == "en" else "？說明", _show_help, 17, Color("2f6f5a"))
	q.custom_minimum_size = Vector2(0, 28)
	q.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(q)
	parent.add_child(hb)
	parent.move_child(hb, idx)

func _show_help() -> void:
	Audio.sfx("click")
	var en := Loc.lang == "en"
	var root := Overlays._dim(overlay_parent(), 0.7)
	var p := UI.panel(UI.C_PANEL2, 4)
	UI.full_rect(p)
	p.offset_left = 14
	p.offset_right = -14
	p.offset_top = 20 + Platform.safe["top"]
	p.offset_bottom = -20 - Platform.safe["bottom"]
	root.add_child(p)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	p.add_child(outer)
	outer.add_child(UI.label("How battles work" if en else "戰鬥看圖說明", 26, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	sc.add_child(list)
	var rows := [
		["i_mug", "生命（紅條）", "HP (red bar)", "歸 0 就輸了；客戶歸 0 就「結案」。", "Hit 0 and you lose. Bring a customer to 0 to close the case."],
		["i_attack", "敵人意圖", "Enemy intent", "頭上的圖示＝他下回合要做什麼。劍＋數字＝要打你幾點。", "The icon over a customer = their NEXT move. Sword + number = damage to you."],
		["i_defend", "格擋（藍盾）", "Block (blue shield)", "先幫你吸收傷害。打 6、擋 5 → 只扣 1。下回合開始會歸零，每回合要重新擋。你的生命條閃爍那段＝這回合預計會扣的血。", "Soaks damage first: 6 damage vs 5 Block = lose 1. Resets at the start of your next turn. The flashing part of your HP bar = what you'll lose this turn."],
		["i_buff", "能量", "Energy", "左下的數字。每回合 3 點，卡牌左上角是花費。用完就按「結束回合」。", "Bottom-left number. 3 per turn; each card shows its cost. Out of energy? End the turn."],
		["i_glitch", "現實崩壞指數", "Reality Glitch", "紫色卡讓它上升。30：★ 卡變強；60：每回合多抽 1；90：紫卡便宜 1；滿 100：改寫一條宇宙規則（每場最多 3 次）。", "Purple cards raise it. 30: ★ cards boosted. 60: draw +1. 90: purple cards cost 1 less. 100: rewrite a law of physics (3 per battle)."],
		["i_form", "! 訴求", "! Wants", "客戶身上的黃色標籤。點開看條件，照做的話他暫停一回合，你還拿到獎金。", "Yellow tag on a customer. Tap to read it; do it and they skip a turn + you get paid."],
		["i_plane", "連續處理", "Combo", "同一回合打第 3 張：抽 1；第 5 張：+1 能量；第 7 張：全體 6 傷害。", "Same turn: 3rd card draws 1, 5th gives +1 Energy, 7th hits everyone for 6."],
	]
	for r in rows:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var ic := UI.icon(r[0], 4.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		hb.add_child(ic)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UI.label(r[2] if en else r[1], 21, UI.C_ACCENT))
		v.add_child(UI.wrap_label(r[4] if en else r[3], 18, UI.C_TEXT))
		hb.add_child(v)
		list.add_child(hb)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	if not Game.training:
		row.add_child(UI.button("Replay training" if en else "重玩新人訓練", func():
			Overlays.toast(overlay_parent(), "From the title screen: 新人訓練" if en else "回標題畫面按「新人訓練」就能重玩", UI.C_ACCENT), 18))
	row.add_child(UI.button(Loc.t("close"), func(): root.queue_free(), 22))
	outer.add_child(row)

func _explain_player() -> void:
	var en := Loc.lang == "en"
	var inc: Dictionary = b.incoming_damage()
	var body := ("HP %d / %d\nBlock %d\n\nThis turn the customers will hit for %d. Your Block soaks %d, so you'll lose %d HP.\n\nBlock goes away at the start of your next turn." if en else "生命 %d / %d\n格擋 %d\n\n這回合客戶總共會打 %d 點，格擋擋下 %d 點，你會扣 %d 血。\n\n格擋在你下回合開始時歸零。") % [int(b.player["hp"]), int(b.player["max_hp"]), int(b.player["block"]), int(inc["total"]), int(inc["total"]) - int(inc["after_block"]), int(inc["after_block"])]
	Overlays.info(overlay_parent(), "You" if en else "你（客服專員）", body, "i_defend")

# ------------------------------------------------------------------ 新人訓練 (hands-on training battle)

var _tr := -1
var _tr_allow_card := ""     # card id the player may play now; "*" any; "" none
var _tr_allow_end := false
var _tr_wait := ""           # event that advances: "played" | "turn" | "rewrite" | "" (Next button)
const TR_STEPS := 11

func _tr_card_ok(i: int) -> bool:
	if not Game.training or _tr < 0 or b == null:
		return true
	if i < 0 or i >= b.hand.size():
		return false
	return _tr_allow_card == "*" or b.hand[i]["id"] == _tr_allow_card

func _tr_nudge() -> void:
	Audio.sfx("error")
	Overlays.toast(overlay_parent(), "Follow Lil' Print: use the glowing card / button" if Loc.lang == "en" else "先照小印說的做：用發亮的卡或按鈕", UI.C_GOLD)

func _tr_card_point(id: String) -> Vector2:
	for i in b.hand.size():
		if b.hand[i]["id"] == id and i < card_views.size() and is_instance_valid(card_views[i]):
			var cv = card_views[i]
			_tr_glow(cv)
			return cv.global_position + Vector2(cv.size.x / 2.0, 0)
	return hand_area.global_position + Vector2(hand_area.size.x / 2.0, 0)

func _tr_glow(cv: Control) -> void:
	var tw := cv.create_tween().set_loops(4)
	tw.tween_property(cv, "modulate", Color(1.5, 1.4, 0.8), 0.25)
	tw.tween_property(cv, "modulate", Color.WHITE, 0.25)

func _tr_show() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	if _tr < 0 or b == null or b.is_over() or not is_inside_tree() or not Game.training:
		return
	var en := Loc.lang == "en"
	var ev = null
	for e in b.living_enemies():
		ev = enemy_views.get(e["uid"])
		break
	if ev == null:
		return
	var txt := ""
	var pos := Vector2.ZERO
	var btn := ""
	var below := false
	_tr_allow_card = ""
	_tr_allow_end = false
	_tr_wait = ""
	match _tr:
		0:
			txt = "Welcome to training! This is a CUSTOMER. The red bar is their HP. Bring it to 0 to close the case (win)." if en else "歡迎來到新人訓練！這位是「客戶」。紅色條＝他的生命，打到 0 就「結案」＝打贏。"
			pos = ev._hp_bar.global_position + Vector2(ev._hp_bar.size.x / 2.0, ev._hp_bar.size.y)
			btn = "Next" if en else "下一步"
			below = true
		1:
			_tr_allow_card = "coffee_splash"
			_tr_wait = "played"
			_rebuild_hand(false)
			await get_tree().process_frame
			txt = "Tap the glowing [Coffee Splash] to read it, then tap it AGAIN (or drag it onto the customer) to attack!" if en else "點一下發亮的【咖啡潑灑】看說明，再點一次（或直接拖到客戶身上）就能攻擊！"
			pos = _tr_card_point("coffee_splash")
		2:
			txt = "Nice hit! Now look ABOVE the customer: sword + 6 = they'll hit YOU for 6 on their turn." if en else "打中了！現在看客戶「頭上」：劍＋6＝輪到他時，會打你 6 點。"
			pos = ev._intent_box.global_position + Vector2(ev._intent_box.size.x / 2.0, ev._intent_box.size.y)
			btn = "Next" if en else "下一步"
			below = true
		3:
			_tr_allow_card = "please_calm"
			_tr_wait = "played"
			_rebuild_hand(false)
			await get_tree().process_frame
			txt = "Don't just take it! Play the blue [Please Calm Down] to gain 5 BLOCK (a blue shield)." if en else "別硬吃這一下！打出藍色【請冷靜】，獲得 5 點「格擋」（藍色盾牌）。"
			pos = _tr_card_point("please_calm")
		4:
			txt = "See your HP bar: shield 5 = Block. Block soaks damage first: 6 − 5 = you only lose 1. The flashing part shows the HP you're about to lose." if en else "看你的生命條：盾牌 5＝格擋。格擋會先吸收傷害：6 − 5 ＝ 只扣 1 血。生命條上「閃爍」的那一小段＝等一下會被扣的血。"
			pos = player_view._hp_bar.global_position + Vector2(player_view._hp_bar.size.x / 2.0, 0)
			btn = "Next" if en else "下一步"
		5:
			_tr_allow_end = true
			_tr_wait = "turn"
			_rebuild_hand(false)
			txt = "Each card costs Energy (3 per turn, bottom-left). You've done enough: press END TURN and let the customer act." if en else "每張卡要花「能量」（每回合 3 點，在左下）。這回合做得夠了，按「結束回合」，換客戶出手。"
			pos = end_btn.global_position + Vector2(end_btn.size.x / 2.0, 0)
		6:
			txt = "Block took 5 of the 6 damage: you lost only 1 HP! Block only lasts one turn, so raise it again each turn you get attacked." if en else "格擋擋掉了 6 點裡的 5 點，你只扣 1 血！格擋只撐一回合，被攻擊的回合要重新擋。"
			pos = player_view._hp_bar.global_position + Vector2(player_view._hp_bar.size.x / 2.0, 0)
			btn = "Next" if en else "下一步"
		7:
			txt = "Up top: REALITY GLITCH. Purple cards raise it. At 30 / 60 / 90 new effects kick in (tap the bar to read them). We've pushed it to 85 for you." if en else "最上面是「現實崩壞指數」。紫色卡會讓它上升，到 30／60／90 會出現新效果（點這條可以看說明）。我們先幫你調到 85。"
			if b.glitch < 85:
				b.add_glitch(85 - b.glitch)
				await _process_events(b.take_events(), _gen)
				_sync_all(false)
			pos = glitch_meter.global_position + Vector2(glitch_meter.size.x / 2.0, glitch_meter.size.y)
			btn = "Next" if en else "下一步"
			below = true
		8:
			_tr_allow_card = "system_error"
			_tr_wait = "played"
			_rebuild_hand(false)
			await get_tree().process_frame
			txt = "Play the purple [System Error]: +15 Glitch hits 100 and you get to REWRITE a law of physics!" if en else "打出紫色【系統錯誤】：崩壞 +15 衝到 100，你就能「改寫一條宇宙規則」！"
			pos = _tr_card_point("system_error")
		9:
			txt = "You rewrote reality! The new rule lasts this whole battle (purple tag up top, tap it to read)." if en else "你改寫了現實！新規則整場戰鬥都有效（上方紫色標籤，點它可以看說明）。"
			pos = rules_row.global_position + Vector2(rules_row.size.x / 2.0, rules_row.size.y)
			btn = "Next" if en else "下一步"
			below = true
		10:
			_tr_allow_card = "*"
			_tr_allow_end = true
			_tr_wait = "won"
			_rebuild_hand(false)
			txt = "Last step: play your remaining attacks and close this case! Tip: 3 cards in one turn = Combo, draw 1." if en else "最後一步：把剩下的攻擊牌打出去，結案吧！小技巧：同一回合打第 3 張＝連續處理，抽 1 張。"
			pos = hand_area.global_position + Vector2(hand_area.size.x / 2.0, 0)
		_:
			return
	if _coach == null or not is_instance_valid(_coach):
		_coach = Coach.new()
		overlay_parent().add_child(_coach)
		_coach.next_pressed.connect(func():
			Audio.sfx("click")
			_tr += 1
			_tr_show())
		_coach.skip_pressed.connect(func():
			_tr_close_coach()
			_tr = -1
			Game.finish_training(false))
	_coach.show_step(txt, pos, btn, _tr + 1, TR_STEPS, below)

func _tr_event(what: String) -> void:
	if not Game.training or _tr < 0 or b == null or b.is_over():
		return
	if _tr == 8 and what == "played" and b.phase == "rewrite":
		_tr_close_coach()   # the rewrite picker is up; continue after the choice
		return
	if what == _tr_wait or (_tr == 8 and what == "rewrite"):
		_tr += 1
		_tr_show()
	elif _tr_wait == "played" and what == "played":
		pass

func _tr_close_coach() -> void:
	if _coach != null and is_instance_valid(_coach):
		_coach.queue_free()
	_coach = null

func _tr_complete(won: bool) -> void:
	var en := Loc.lang == "en"
	var body := ""
	if won:
		body = "○ Play cards to attack customers\n○ Read the icon above them to see their next move\n○ Block soaks damage (lasts one turn)\n○ Glitch 100 = rewrite a rule\n\nAlso: the yellow \"! Wants\" tag makes a customer skip a turn, and 3 cards in one turn is a Combo.\nTap \"?\" in battle any time to see this again.  (+20 XP)" if en else "○ 打出卡牌攻擊客戶\n○ 看頭上圖示，預判他下一步\n○ 格擋可以吸收傷害（只撐一回合）\n○ 崩壞滿 100＝改寫一條規則\n\n另外：黃色「! 訴求」照做可以讓客戶暫停一回合；同回合連打 3 張是「連續處理」。\n戰鬥中隨時按右上「?」可以再看說明。（+20 經驗）"
	else:
		body = "That's okay! Tap \"?\" in battle any time for the picture guide." if en else "沒關係！戰鬥中隨時按右上「?」可以看圖解說明。"
	var root := Overlays._dim(overlay_parent(), 0.7)
	var p := UI.panel(UI.C_PANEL2, 4)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size = Vector2(minf(560.0, Platform.logical_size().x - 40), 0)
	root.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	p.add_child(vb)
	var t := UI.label(("Training complete!" if en else "新人訓練完成！") if won else ("Training over" if en else "訓練結束"), 32, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(t)
	var ic := UI.icon("xiaoyin", 5.0)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(ic)
	var l := UI.wrap_label(body, 19, UI.C_TEXT)
	l.custom_minimum_size = Vector2(minf(520.0, Platform.logical_size().x - 80), 0)
	vb.add_child(l)
	var go := UI.button("Start my first shift" if en else "開始第一次值班", func():
		root.queue_free()
		Game.finish_training(won), 24, Color("2f6f5a"))
	go.custom_minimum_size = Vector2(0, 62)
	vb.add_child(go)

# ------------------------------------------------------------------ turn damage tally (score-style)

var _tally := 0
var _tally_label: Label = null

func _build_tally() -> void:
	_tally = 0
	_tally_label = UI.label("", 26, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_tally_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
	_tally_label.add_theme_constant_override("outline_size", 8)
	_tally_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tally_label.z_index = 20
	add_child(_tally_label)
	var lw := Platform.logical_size().x
	_tally_label.size = Vector2(lw, 36)
	_tally_label.position = Vector2(0, (178.0 if not Platform.landscape else 150.0) + Platform.safe["top"])
	_tally_label.pivot_offset = Vector2(lw / 2.0, 18)
	_tally_label.visible = false

func _tally_add(n: int) -> void:
	if _tally_label == null:
		return
	_tally += n
	_tally_label.visible = true
	_tally_label.text = ("Turn damage %d" % _tally) if Loc.lang == "en" else ("本回合傷害 %d" % _tally)
	var col := UI.C_TEXT
	if _tally >= 40:
		col = UI.C_GLITCH
	elif _tally >= 25:
		col = UI.C_WARN
	elif _tally >= 12:
		col = UI.C_GOLD
	_tally_label.add_theme_color_override("font_color", col)
	_tally_label.add_theme_font_size_override("font_size", 26 + mini(_tally / 6, 14))
	var tw := _tally_label.create_tween()
	_tally_label.scale = Vector2(1.35, 1.35)
	tw.tween_property(_tally_label, "scale", Vector2.ONE, 0.15)

func _tally_reset() -> void:
	_tally = 0
	if _tally_label != null:
		_tally_label.visible = false

func _tally_finish() -> void:
	if _tally <= 0 or Game.training:
		_tally_reset()
		return
	var en := Loc.lang == "en"
	var best := int(Game.meta.get("best_turn", 0))
	var grade := ""
	if _tally >= 40:
		grade = "LEGENDARY!" if en else "神操作！"
	elif _tally >= 25:
		grade = "AMAZING!" if en else "漂亮！"
	elif _tally >= 14:
		grade = "Nice!" if en else "不錯！"
	if _tally > best and best > 0:
		grade = ("NEW RECORD %d!" % _tally) if en else ("新紀錄 %d！" % _tally)
		Audio.sfx("victory", 0.0, -6.0)
	if _tally > best:
		Game.meta["best_turn"] = _tally
	if grade != "":
		Overlays.toast(overlay_parent(), grade, UI.C_GOLD, Vector2(-1, Platform.logical_size().y * 0.3), 1.2)
	_tally_reset()
