extends Control
## Base for screens: rebuilds itself on layout (portrait/landscape) or language change.

const UI = preload("res://src/ui/ui.gd")
const Loc = preload("res://src/data/loc.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Overlays = preload("res://src/ui/widgets/overlays.gd")
const Relics = preload("res://src/data/relics.gd")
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
	var p := UI.panel(Color("1a1530"), 3)
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	p.add_child(hb)
	var r: Dictionary = Game.run.data if Game.run != null else {}
	if not r.is_empty():
		var hp := int(r["hp"]) if extra_hp < 0 else extra_hp
		hb.add_child(UI.label("HP %d/%d" % [hp, int(r["max_hp"])], 20, UI.C_HP))
		hb.add_child(UI.label("$ %d" % int(r["gold"]), 20, UI.C_GOLD))
		hb.add_child(UI.label("%s %d" % [Loc.t("floor"), int(r["floor"])], 18, UI.C_DIM))
		var relic_row := HBoxContainer.new()
		relic_row.add_theme_constant_override("separation", 2)
		relic_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		relic_row.clip_contents = true
		for rid in r["relics"]:
			var info: Dictionary = Relics.INFO.get(rid, {})
			var b := TextureButton.new()
			b.texture_normal = PixelArt.tex(info.get("icon", "i_unknown"))
			b.ignore_texture_size = true
			b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			b.custom_minimum_size = Vector2(36, 36)
			var relic_id: String = rid
			b.pressed.connect(func():
				Audio.sfx("click")
				var inf: Dictionary = Relics.INFO[relic_id]
				Overlays.info(overlay_parent(), Loc.pick(inf, "name"), Loc.pick(inf, "desc"), inf["icon"]))
			relic_row.add_child(b)
		hb.add_child(relic_row)
		hb.add_child(UI.button(Loc.t("deck") + " %d" % r["deck"].size(), func():
			Overlays.deck_picker(overlay_parent(), Game.run.data["deck"], Loc.t("deck"), Callable()), 18))
	else:
		hb.add_child(UI.expand_spacer())
	hb.add_child(UI.button("II", func(): Game.main.open_settings(), 20))
	return p
