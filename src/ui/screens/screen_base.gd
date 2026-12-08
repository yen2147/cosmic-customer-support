extends Control
## Base for screens: rebuilds itself on layout (portrait/landscape) or language change.

const UI = preload("res://src/ui/ui.gd")
const Loc = preload("res://src/data/loc.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Overlays = preload("res://src/ui/widgets/overlays.gd")
const Desk = preload("res://src/data/desk.gd")
const OfficeBG = preload("res://src/ui/widgets/office_bg.gd")

var params: Dictionary = {}
var bg = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rebuild()

func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	bg = OfficeBG.new()
	UI.full_rect(bg)
	add_child(bg)
	build()

func build() -> void:
	pass

func overlay_parent() -> Control:
	return Game.main.overlay_layer if Game.main != null else self

## Safe-area aware content root (VBox).
func content_root(sep: int = 10) -> VBoxContainer:
	var vb := VBoxContainer.new()
	UI.full_rect(vb)
	vb.offset_top = 8 + Platform.safe["top"]
	vb.offset_bottom = -8 - Platform.safe["bottom"]
	vb.offset_left = 12 + Platform.safe["left"]
	vb.offset_right = -12 - Platform.safe["right"]
	vb.add_theme_constant_override("separation", sep)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vb)
	return vb

func top_bar(extra_hp: int = -1) -> PanelContainer:
	var en := Loc.lang == "en"
	var p := UI.panel(Color("1a1530"), 3)
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	p.add_child(hb)
	var r: Dictionary = Game.run.data if Game.run != null else {}
	if not r.is_empty():
		var hp := int(r["hp"]) if extra_hp < 0 else extra_hp
		var narrow := not Platform.landscape
		hb.add_theme_constant_override("separation", 8 if narrow else 12)
		hb.add_child(UI.label(("Sanity %d/%d" if en else "理智 %d/%d") % [hp, int(r["max_hp"])], 18 if narrow else 20, UI.C_HP))
		hb.add_child(UI.label("$%d" % int(r["gold"]), 18 if narrow else 20, UI.C_GOLD))
		hb.add_child(UI.label(("F%d" if narrow else Loc.t("floor") + " %d") % int(r["floor"]), 17 if narrow else 18, UI.C_DIM))
		var relic_row := HBoxContainer.new()
		relic_row.add_theme_constant_override("separation", 2)
		relic_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		relic_row.clip_contents = true
		for pid in r["perks"]:
			var info: Dictionary = Desk.PERKS.get(pid, {})
			if info.is_empty():
				continue
			var b := TextureButton.new()
			b.texture_normal = PixelArt.tex(info.get("icon", "i_unknown"))
			b.ignore_texture_size = true
			b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b.custom_minimum_size = Vector2(30, 30) if not Platform.landscape else Vector2(36, 36)
			var inf := info
			b.pressed.connect(func():
				Audio.sfx("click")
				Overlays.info(overlay_parent(), Loc.pick(inf, "name"), Loc.pick(inf, "desc"), inf["icon"]))
			relic_row.add_child(b)
		hb.add_child(relic_row)
		hb.add_child(UI.button("Tools" if en else "工具", func(): show_tools(), 16))
	else:
		hb.add_child(UI.expand_spacer())
	hb.add_child(UI.button("II", func(): Game.main.open_settings(), 20))
	return p

## Tool levels overview (tap 工具 in the top bar).
func show_tools() -> void:
	Audio.sfx("click")
	var lines := []
	for id in Desk.TOOL_ORDER:
		var info: Dictionary = Desk.TOOLS[id]
		lines.append("%s  Lv%d\n%s" % [Loc.pick(info, "name"), int(Game.run.data["tools"].get(id, 1)), Loc.pick(info, "desc")])
	Overlays.info(overlay_parent(), "Your tools" if Loc.lang == "en" else "你的工具", "\n\n".join(lines), "stamp")

## A wide button for one reward/shop offer: {"type": "perk"|"tool", "id"}.
func choice_button(c: Dictionary, on_pick: Callable, price: int = -1) -> Button:
	var en := Loc.lang == "en"
	var track: String = Game.run.data.get("track", "") if Game.run != null else ""
	var icon_id := ""
	var title := ""
	var desc := ""
	var fits := false
	var tag := ""
	if c["type"] == "perk":
		var info: Dictionary = Desk.PERKS[c["id"]]
		icon_id = info["icon"]
		title = Loc.pick(info, "name")
		desc = Loc.pick(info, "desc")
		fits = track != "" and info.get("track", "") == track
		match String(info["rarity"]):
			"uncommon": tag = "Uncommon" if en else "罕見"
			"rare": tag = "Rare" if en else "稀有"
			_: tag = "Common" if en else "普通"
	else:
		var tinfo: Dictionary = Desk.TOOLS[c["id"]]
		var lv := int(Game.run.data["tools"].get(c["id"], 1))
		icon_id = tinfo["icon"]
		title = ("Upgrade %s  Lv%d → Lv%d" if en else "升級 %s  Lv%d → Lv%d") % [Loc.pick(tinfo, "name"), lv, mini(3, lv + 1)]
		desc = Loc.pick(tinfo, "desc")
		tag = "Tool" if en else "工具"
	var b := Button.new()
	b.custom_minimum_size = Vector2(minf(600.0, Platform.logical_size().x - 32), 96)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var base := Color("3a2f5a")
	if c["type"] == "tool":
		base = Color("2f4a3a")
	elif fits:
		base = Color("2f4a5a")
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, UI.button_box(st if st != "disabled" else "normal", base))
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(hb)
	hb.offset_left = 10
	hb.offset_right = -10
	hb.add_theme_constant_override("separation", 10)
	var ic := UI.icon(icon_id, 4.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := title + (("  ★ fits your specialty" if en else "  ★ 符合專長") if fits else "")
	tv.add_child(UI.label(head, 20, UI.C_GOLD if fits else (UI.C_GOOD if c["type"] == "tool" else UI.C_ACCENT)))
	var d := UI.wrap_label(desc, 16)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(d)
	hb.add_child(tv)
	var right := VBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(UI.label(tag, 14, UI.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT))
	if price >= 0:
		right.add_child(UI.label("$ %d" % price, 20, UI.C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	hb.add_child(right)
	b.add_child(hb)
	b.pressed.connect(on_pick)
	return b

## Overlay: pick one of your tools to upgrade (rest stop, events).
func tool_picker(title: String, on_pick: Callable) -> void:
	var root := Control.new()
	UI.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 150
	overlay_parent().add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.85)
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
	vb.add_theme_constant_override("separation", 10)
	center.add_child(vb)
	vb.add_child(UI.label(title, 28, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	for id in Game.run.upgradable_tools():
		var tid: String = id
		vb.add_child(choice_button({"type": "tool", "id": tid}, func():
			root.queue_free()
			on_pick.call(tid)))
	if Game.run.upgradable_tools().is_empty():
		vb.add_child(UI.label("All tools are maxed!" if Loc.lang == "en" else "所有工具都滿級了！", 20, UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
		vb.add_child(UI.button("OK", func():
			root.queue_free()
			on_pick.call(""), 22))
