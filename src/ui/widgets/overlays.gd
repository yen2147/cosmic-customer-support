extends RefCounted
## Overlay builders: dialogue, info popup, deck picker, toast. All are touch-first (no hover needed).

const UI = preload("res://src/ui/ui.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Loc = preload("res://src/data/loc.gd")
const Story = preload("res://src/data/story.gd")
const CardView = preload("res://src/ui/widgets/card_view.gd")

const EMOTE := {"angry": "#!", "shock": "!!", "sad": "…", "happy": "♪", "smug": "~", "neutral": ""}

static func _dim(parent: Node, alpha: float = 0.6) -> Control:
	var root := Control.new()
	UI.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 150   # above hand cards, which use z_index for fanning
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.08, alpha)
	UI.full_rect(bg)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	parent.add_child(root)
	return root

## Shows a story scene (array of [speaker, emotion, zh, en]). Calls on_done when finished.
static func dialogue(parent: Node, lines: Array, on_done: Callable) -> Control:
	var root := _dim(parent, 0.45)
	var state := {"i": -1, "typing": false, "tween": null}
	var box := UI.panel(Color("1b1630"), 4)
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = 16
	box.offset_right = -16
	box.offset_top = -300
	if Platform.landscape:
		# Shorter, centred box so the scene stays visible on wide screens.
		var side := maxf(16.0, (Platform.logical_size().x - 1000.0) / 2.0)
		box.offset_left = side
		box.offset_right = -side
		box.offset_top = -230
	box.offset_bottom = -24 - Platform.safe["bottom"]
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hb)
	var portrait_holder := Control.new()
	portrait_holder.custom_minimum_size = Vector2(130, 150)
	portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(portrait_holder)
	var portrait := TextureRect.new()
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size = Vector2(130, 150)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_holder.add_child(portrait)
	var emote := UI.label("", 30, UI.C_GOLD)
	emote.add_theme_color_override("font_outline_color", UI.C_EDGE)
	emote.add_theme_constant_override("outline_size", 6)
	emote.position = Vector2(96, -6)
	portrait_holder.add_child(emote)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var name_l := UI.label("", 22, UI.C_ACCENT)
	vb.add_child(name_l)
	var text_l := UI.wrap_label("", 20)
	text_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(text_l)
	var hint := UI.label("→", 18, UI.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	vb.add_child(hint)

	var advance := func(self_ref: Callable) -> void:
		if state["typing"]:
			if state["tween"] != null:
				state["tween"].kill()
			text_l.visible_ratio = 1.0
			state["typing"] = false
			return
		state["i"] += 1
		if state["i"] >= lines.size():
			root.queue_free()
			on_done.call()
			return
		var line: Array = lines[state["i"]]
		var spk: String = line[0]
		name_l.text = Story.speaker_name(spk, Loc.lang)
		text_l.text = line[3] if Loc.lang == "en" else line[2]
		var sprite_id := spk
		if not PixelArt.has_sprite(sprite_id):
			sprite_id = "system"
		portrait.texture = PixelArt.tex(sprite_id)
		emote.text = EMOTE.get(line[1], "")
		text_l.visible_ratio = 0.0
		state["typing"] = true
		var tw := root.create_tween()
		tw.tween_property(text_l, "visible_ratio", 1.0, clampf(text_l.text.length() * 0.03, 0.25, 2.2))
		tw.tween_callback(func(): state["typing"] = false)
		state["tween"] = tw
		if line[1] in ["angry", "shock"]:
			var t2 := root.create_tween()
			t2.tween_property(portrait, "position", Vector2(6, 0), 0.04)
			t2.tween_property(portrait, "position", Vector2(-6, 0), 0.06)
			t2.tween_property(portrait, "position", Vector2.ZERO, 0.05)
			Audio.sfx("error" if line[1] == "angry" else "glitch", 0.05, -6.0)
		elif spk == "xiaoyin":
			Audio.sfx("printer_jam", 0.1, -10.0)
		else:
			Audio.sfx("draw", 0.1, -8.0)
	var adv_ref := Callable()
	adv_ref = func(): advance.call(adv_ref)
	root.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			adv_ref.call()
		elif ev is InputEventKey and ev.pressed and ev.keycode in [KEY_SPACE, KEY_ENTER]:
			adv_ref.call())
	root.focus_mode = Control.FOCUS_ALL
	root.grab_focus.call_deferred()
	var skip := UI.button("SKIP >>" if Loc.lang == "en" else "略過 >>", func():
		root.queue_free()
		on_done.call(), 16)
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.offset_left = -150
	skip.offset_right = -16
	skip.offset_top = 16 + Platform.safe["top"]
	root.add_child(skip)
	adv_ref.call()
	return root

## Simple info popup with title, body, optional icon. Tap anywhere / Close.
static func info(parent: Node, title: String, body: String, icon_id: String = "") -> Control:
	var root := _dim(parent, 0.55)
	var p := UI.panel(UI.C_PANEL2, 4)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(minf(560.0, Platform.logical_size().x - 48), 0)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	if icon_id != "":
		hb.add_child(UI.icon(icon_id, 4.0))
	var t := UI.label(title, 26, UI.C_ACCENT)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(t)
	vb.add_child(hb)
	var b := UI.wrap_label(body, 20)
	b.custom_minimum_size = Vector2(minf(520.0, Platform.logical_size().x - 88), 0)
	vb.add_child(b)
	var close := UI.button(Loc.t("close"), func(): root.queue_free(), 20)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(close)
	root.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			root.queue_free())
	return root

## Deck grid. mode: "view" | "pick". filter: Callable(idx)->bool. on_pick(idx).
static func deck_picker(parent: Node, deck: Array, title: String, on_pick: Callable, filter: Callable = Callable(), show_upgraded: bool = false) -> Control:
	var root := _dim(parent, 0.82)
	var vb := VBoxContainer.new()
	UI.full_rect(vb)
	vb.offset_top = 16 + Platform.safe["top"]
	vb.offset_bottom = -16 - Platform.safe["bottom"]
	vb.offset_left = 12
	vb.offset_right = -12
	vb.add_theme_constant_override("separation", 10)
	root.add_child(vb)
	var top := HBoxContainer.new()
	var tl := UI.label(title, 26, UI.C_ACCENT)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tl)
	top.add_child(UI.button(Loc.t("cancel") if on_pick.is_valid() else Loc.t("close"), func(): root.queue_free(), 20))
	vb.add_child(top)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	scroll.add_child(grid)
	var order := range(deck.size())
	order.sort_custom(func(a, b):
		var ta: String = deck[a]["id"]
		var tb: String = deck[b]["id"]
		return ta < tb)
	var csize := Vector2(150, 214) if Platform.landscape else Vector2(156, 222)
	for i in order:
		var c: Dictionary = deck[i].duplicate()
		if show_upgraded:
			c["up"] = true
		var ok: bool = not filter.is_valid() or filter.call(i)
		var cv = CardView.new()
		cv.setup(c, csize)
		cv.playable = ok
		cv.refresh()
		var idx: int = i
		if on_pick.is_valid() and ok:
			cv.tapped.connect(func(_v):
				Audio.sfx("stamp")
				root.queue_free()
				on_pick.call(idx))
		grid.add_child(cv)
	return root

static func toast(parent: Node, text: String, col: Color = UI.C_TEXT, at: Vector2 = Vector2(-1, -1), dur: float = 1.6) -> void:
	var l := UI.label(text, 24, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", UI.C_EDGE)
	l.add_theme_constant_override("outline_size", 8)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var vs := Platform.logical_size()
	l.size = Vector2(minf(620.0, vs.x - 40), 80)
	if at.x < 0:
		at = Vector2(vs.x / 2.0, vs.y * 0.42)
	l.position = at - Vector2(l.size.x / 2.0, 20)
	l.z_index = 200
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 40, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, dur * 0.5).set_delay(dur * 0.5)
	tw.tween_callback(l.queue_free)

## Floating number at a global position.
static func float_number(parent: Node, text: String, col: Color, at: Vector2, big: bool = false) -> void:
	var l := UI.label(text, 34 if big else 28, col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_outline_color", UI.C_EDGE)
	l.add_theme_constant_override("outline_size", 8)
	l.size = Vector2(160, 40)
	l.position = at - Vector2(80, 20) + Vector2(randf_range(-18, 18), 0)
	l.z_index = 210
	parent.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 70, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "scale", Vector2(1.0, 1.0), 0.15).from(Vector2(1.4, 1.4))
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.tween_callback(l.queue_free)
