extends Control
## Player or enemy display: sprite, HP bar, block, statuses, intent (enemy), complaint bubble (enemy).
## Shows "display" HP/block that the battle screen animates event-by-event, then syncs to truth.

const UI = preload("res://src/ui/ui.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Loc = preload("res://src/data/loc.gd")

signal tapped(view)
signal complaint_tapped(view)

var data: Dictionary = {}    # battle combatant dict (live reference)
var battle = null
var is_player := false
var sprite_id := ""
var sprite_scale := 4.0
var disp_hp := 0
var disp_block := 0
var incoming := 0          # player only: damage that will land this turn after block (preview)
var incoming_total := 0
var _incoming_label: Label
var targetable := false
var targeted := false

var _sprite: TextureRect
var _hp_bar: Control
var _hp_label: Label
var _block_badge: PanelContainer
var _block_label: Label
var _status_row: HFlowContainer
var _intent_box: HBoxContainer
var _intent_icon: TextureRect
var _intent_label: Label
var _complaint_btn: Button
var _target_marker: Label
var _base_sprite_pos := Vector2.ZERO
var _idle_t := 0.0

func setup(d: Dictionary, b, sprite: String, scale_f: float) -> void:
	data = d
	battle = b
	is_player = d.get("is_player", false)
	sprite_id = sprite
	sprite_scale = scale_f
	disp_hp = int(d["hp"])
	disp_block = int(d["block"])
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	sync()

func _build() -> void:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_theme_constant_override("separation", 4)
	UI.full_rect(vb)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vb)

	if not is_player:
		_intent_box = HBoxContainer.new()
		_intent_box.alignment = BoxContainer.ALIGNMENT_CENTER
		_intent_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_intent_icon = UI.icon("i_attack", 3.5)
		_intent_box.add_child(_intent_icon)
		_intent_label = UI.label("", 26, Color.WHITE)
		_intent_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
		_intent_label.add_theme_constant_override("outline_size", 6)
		_intent_box.add_child(_intent_label)
		vb.add_child(_intent_box)

	var sprite_holder := Control.new()
	var ssz := PixelArt.size_of(sprite_id)
	sprite_holder.custom_minimum_size = Vector2(ssz.x, ssz.y) * sprite_scale
	sprite_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sprite_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprite = TextureRect.new()
	_sprite.texture = PixelArt.tex(sprite_id, "ghost" if sprite_id == "yesterday" else "")
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.size = sprite_holder.custom_minimum_size
	_sprite.pivot_offset = Vector2(_sprite.size.x / 2.0, _sprite.size.y)
	_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_player:
		_sprite.flip_h = false
	sprite_holder.add_child(_sprite)
	_target_marker = UI.label("▼", 26, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_target_marker.position = Vector2(0, -30)
	_target_marker.size = Vector2(sprite_holder.custom_minimum_size.x, 30)
	_target_marker.visible = false
	sprite_holder.add_child(_target_marker)
	if not is_player and data["def"].has("complaint"):
		_complaint_btn = Button.new()
		_complaint_btn.text = "!"
		_complaint_btn.add_theme_font_size_override("font_size", 18)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := UI.button_box(st, Color("e8a23a"))
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			sb.content_margin_top = 2
			sb.content_margin_bottom = 4
			_complaint_btn.add_theme_stylebox_override(st, sb)
		_complaint_btn.position = Vector2(sprite_holder.custom_minimum_size.x - 30, -10)
		_complaint_btn.focus_mode = Control.FOCUS_NONE
		_complaint_btn.pressed.connect(func(): complaint_tapped.emit(self))
		sprite_holder.add_child(_complaint_btn)
	vb.add_child(sprite_holder)

	var name_l := UI.label(Loc.pick(data["def"], "name") if not is_player else "", 17, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.add_theme_color_override("font_outline_color", UI.C_EDGE)
	name_l.add_theme_constant_override("outline_size", 5)
	if not is_player:
		vb.add_child(name_l)

	var bar_row := HBoxContainer.new()
	bar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_row.add_theme_constant_override("separation", 4)
	_block_badge = UI.panel(UI.C_BLOCK.darkened(0.3), 3)
	_block_badge.get_theme_stylebox("panel").content_margin_left = 6
	_block_badge.get_theme_stylebox("panel").content_margin_right = 6
	_block_badge.get_theme_stylebox("panel").content_margin_top = 0
	_block_badge.get_theme_stylebox("panel").content_margin_bottom = 2
	var bb := HBoxContainer.new()
	bb.add_theme_constant_override("separation", 2)
	bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bb.add_child(UI.icon("i_defend", 2.0))
	_block_label = UI.label("0", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	bb.add_child(_block_label)
	_block_badge.add_child(bb)
	_block_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_row.add_child(_block_badge)
	_hp_bar = Control.new()
	_hp_bar.custom_minimum_size = Vector2(maxf(110.0, minf(180.0, sprite_holder.custom_minimum_size.x)), 26)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.draw.connect(_draw_hp)
	_hp_label = UI.label("", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_hp_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
	_hp_label.add_theme_constant_override("outline_size", 5)
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.full_rect(_hp_label)
	_hp_bar.add_child(_hp_label)
	bar_row.add_child(_hp_bar)
	vb.add_child(bar_row)

	_status_row = HFlowContainer.new()
	_status_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_status_row.custom_minimum_size = Vector2(0, 26)
	_status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_status_row)

func _draw_hp() -> void:
	var r := Rect2(Vector2.ZERO, _hp_bar.size)
	_hp_bar.draw_rect(r, UI.C_EDGE)
	var inner := r.grow(-3)
	_hp_bar.draw_rect(inner, Color("3a1420"))
	var frac := clampf(float(disp_hp) / maxf(1.0, float(data["max_hp"])), 0.0, 1.0)
	var col := UI.C_HP
	var pw: int = data["statuses"].get("paperwork", 0)
	if pw > 0:
		col = Color("c4a35a")
	_hp_bar.draw_rect(Rect2(inner.position, Vector2(inner.size.x * frac, inner.size.y)), col)
	_hp_bar.draw_rect(Rect2(inner.position, Vector2(inner.size.x * frac, 3)), col.lightened(0.3))
	if is_player and incoming > 0:
		# Flashing chunk = HP you will lose if you end the turn now.
		var ifrac := clampf(float(incoming) / maxf(1.0, float(data["max_hp"])), 0.0, frac)
		var a := 0.45 + 0.4 * absf(sin(_idle_t * 5.0))
		_hp_bar.draw_rect(Rect2(inner.position + Vector2(inner.size.x * (frac - ifrac), 0), Vector2(inner.size.x * ifrac, inner.size.y)), Color(1, 1, 1, a))
	if pw > 0:
		var pfrac := clampf(float(pw) / maxf(1.0, float(data["max_hp"])), 0.0, frac)
		_hp_bar.draw_rect(Rect2(inner.position + Vector2(inner.size.x * (frac - pfrac), 0), Vector2(inner.size.x * pfrac, inner.size.y)), Color("f4e3a1", 0.6))

## Pull display values from the live battle data.
func sync() -> void:
	disp_hp = int(data["hp"])
	disp_block = int(data["block"])
	refresh()

func refresh() -> void:
	_hp_label.text = "%d/%d" % [maxi(disp_hp, 0), int(data["max_hp"])]
	_block_badge.visible = disp_block > 0
	_block_label.text = str(disp_block)
	if _incoming_label != null:
		if incoming_total > 0:
			var en := Loc.lang == "en"
			if incoming_total > incoming:
				_incoming_label.text = ("Incoming %d → Block saves %d → lose %d" % [incoming_total, incoming_total - incoming, incoming]) if en else ("將受到 %d → 格擋擋 %d → 扣 %d" % [incoming_total, incoming_total - incoming, incoming])
			else:
				_incoming_label.text = ("Incoming: lose %d HP" % incoming) if en else ("下回合將扣 %d 血" % incoming)
		else:
			_incoming_label.text = ""
	_hp_bar.queue_redraw()
	for c in _status_row.get_children():
		c.queue_free()
	var sts: Dictionary = data["statuses"]
	var keys := sts.keys()
	keys.sort()
	for s in keys:
		if not Loc.STATUS.has(s):
			continue
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 1)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(UI.icon(Loc.STATUS[s]["icon"], 3.0))
		var good: bool = Loc.STATUS[s]["good"]
		if s == "strength" and int(sts[s]) < 0:
			good = false
		var l := UI.label(str(sts[s]), 18, UI.C_GOOD if good else UI.C_WARN)
		l.add_theme_color_override("font_outline_color", UI.C_EDGE)
		l.add_theme_constant_override("outline_size", 4)
		hb.add_child(l)
		_status_row.add_child(hb)
	if not is_player:
		_refresh_intent()
		if _complaint_btn != null:
			_complaint_btn.text = ("○ OK" if Loc.lang == "en" else "○ 已受理") if data["complaint_done"] else ("! Wants" if Loc.lang == "en" else "! 訴求")
			_complaint_btn.modulate = Color(0.6, 1, 0.6) if data["complaint_done"] else Color.WHITE
	_target_marker.visible = targeted or targetable
	_target_marker.modulate = Color(1, 1, 1, 1) if targeted else Color(1, 1, 1, 0.45)
	visible = is_player or data["alive"] or modulate.a > 0.01

func _refresh_intent() -> void:
	if not data["alive"] or battle == null:
		_intent_box.visible = false
		return
	_intent_box.visible = true
	var info: Dictionary = battle.intent_info(data)
	if info["held"]:
		_intent_icon.texture = PixelArt.tex("i_sleep")
		_intent_label.text = ""
		return
	var ic := UI.intent_icon(info["intent"])
	if info["glitch"] > 0 and info["damage"] == 0:
		ic = "i_glitch"
	_intent_icon.texture = PixelArt.tex(ic)
	if info["hits"] > 0:
		_intent_label.text = ("%d×%d" % [info["damage"], info["hits"]]) if info["hits"] > 1 else str(info["damage"])
		_intent_label.add_theme_color_override("font_color", Color("ffb0b0"))
	elif info["block"] > 0:
		_intent_label.text = str(info["block"])
		_intent_label.add_theme_color_override("font_color", Color("b0d0ff"))
	else:
		_intent_label.text = ""
	if info["glitch"] > 0:
		_intent_label.text += " +%d" % info["glitch"] if _intent_label.text != "" else "+%d" % info["glitch"]

func intent_text() -> String:
	if is_player or battle == null or not data["alive"]:
		return ""
	var info: Dictionary = battle.intent_info(data)
	if info["held"]:
		return Loc.t("intent_held")
	var parts := [info["name"]]
	if info["hits"] > 0:
		parts.append(("%d×%d" % [info["damage"], info["hits"]]) if info["hits"] > 1 else ("%d dmg" % info["damage"] if Loc.lang == "en" else "%d 傷害" % info["damage"]))
	if info["block"] > 0:
		parts.append(("+%d Block" % info["block"]) if Loc.lang == "en" else ("+%d 格擋" % info["block"]))
	if info["glitch"] != 0:
		parts.append(("Glitch %+d" % info["glitch"]) if Loc.lang == "en" else ("崩壞 %+d" % info["glitch"]))
	for d in info["debuffs"]:
		parts.append(Loc.status_name(d) if Loc.STATUS.has(d) else ("Junk card" if Loc.lang == "en" else "塞雜務卡"))
	return " · ".join(parts)

func sprite_center_global() -> Vector2:
	return _sprite.global_position + _sprite.size / 2.0

func flash() -> void:
	_sprite.texture = PixelArt.tex(sprite_id, "flash")
	var tw := create_tween()
	tw.tween_interval(0.07)
	tw.tween_callback(func(): _sprite.texture = PixelArt.tex(sprite_id, "ghost" if sprite_id == "yesterday" else ""))
	var t2 := create_tween()
	var p0 := _sprite.position
	t2.tween_property(_sprite, "position", p0 + Vector2(10 if not is_player else -10, 0), 0.04)
	t2.tween_property(_sprite, "position", p0 - Vector2(6, 0), 0.05)
	t2.tween_property(_sprite, "position", p0, 0.05)

func lunge() -> void:
	var tw := create_tween()
	var p0 := _sprite.position
	var dir := Vector2(0, 26) if not is_player else Vector2(26, 0)
	tw.tween_property(_sprite, "position", p0 + dir, 0.08).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_sprite, "position", p0, 0.16)

func die() -> void:
	# A big red "CASE CLOSED" stamp so it's obvious the enemy was dealt with, not just gone.
	if _intent_box != null:
		_intent_box.visible = false
	if _complaint_btn != null:
		_complaint_btn.visible = false
	var stamp := UI.label("CLOSED" if Loc.lang == "en" else "結案", 44, Color("ff4a5a"), HORIZONTAL_ALIGNMENT_CENTER)
	stamp.add_theme_color_override("font_outline_color", Color("2a0008"))
	stamp.add_theme_constant_override("outline_size", 10)
	stamp.size = Vector2(_sprite.size.x + 40, 60)
	stamp.position = _sprite.position + Vector2(-20, _sprite.size.y / 2.0 - 30)
	stamp.pivot_offset = stamp.size / 2.0
	stamp.rotation = -0.22
	stamp.scale = Vector2(2.4, 2.4)
	stamp.modulate.a = 0.0
	_sprite.get_parent().add_child(stamp)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(stamp, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(stamp, "modulate:a", 1.0, 0.1)
	tw.tween_property(_sprite, "modulate", Color(0.45, 0.42, 0.55, 1), 0.2)
	tw.chain().tween_interval(0.75)
	tw.chain().tween_property(self, "modulate", Color(1, 1, 1, 0), 0.4)

func _process(delta: float) -> void:
	_idle_t += delta
	if _sprite != null and (is_player or data.get("alive", false)):
		_sprite.scale = Vector2(1.0, 1.0 + sin(_idle_t * 2.4 + float(data.get("uid", 0))) * 0.025)
	if is_player and incoming > 0 and _hp_bar != null:
		_hp_bar.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		tapped.emit(self)
		accept_event()
