extends RefCounted
## UI kit: palette, theme, and small builders shared by all screens.

const PixelArt = preload("res://src/art/pixel_art.gd")
const FONT_PATH := "res://assets/fonts/Cubic_11.ttf"

const C_BG := Color("120f1f")
const C_PANEL := Color("231d3a")
const C_PANEL2 := Color("2e2650")
const C_EDGE := Color("0b0814")
const C_TEXT := Color("f4f1e8")
const C_DIM := Color("9a93b8")
const C_ACCENT := Color("5ee3ff")
const C_GLITCH := Color("ff5ef2")
const C_GOLD := Color("ffd166")
const C_HP := Color("e8434f")
const C_BLOCK := Color("6fa8ff")
const C_GOOD := Color("5bd16b")
const C_WARN := Color("ff8a3d")

const TYPE_COLORS := {
	"enforce": Color("d9434f"), "negotiate": Color("3f8fd8"), "exploit": Color("b04fe0"),
	"device": Color("e8a23a"), "junk": Color("6d6880"),
}

static var _theme: Theme = null
static var _font: Font = null

static func font() -> Font:
	if _font == null:
		_font = load(FONT_PATH)
	return _font

static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 20
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_outline_color", "Label", C_EDGE)
	t.set_constant("outline_size", "Label", 0)
	t.set_constant("line_spacing", "Label", 2)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "Button", button_box(state))
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", C_ACCENT)
	t.set_color("font_disabled_color", "Button", Color("6a6488"))
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_font_size("font_size", "Button", 22)
	t.set_stylebox("panel", "PanelContainer", panel_box(C_PANEL))
	t.set_stylebox("panel", "Panel", panel_box(C_PANEL))
	t.set_stylebox("normal", "LineEdit", panel_box(Color("16122a"), 3))
	t.set_stylebox("focus", "LineEdit", panel_box(Color("16122a"), 3, C_ACCENT))
	t.set_color("font_color", "LineEdit", C_TEXT)
	t.set_stylebox("slider", "HSlider", flat(Color("16122a"), 0, C_EDGE, 2))
	t.set_stylebox("grabber_area", "HSlider", flat(C_ACCENT, 0, C_EDGE, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(C_ACCENT, 0, C_EDGE, 2))
	t.set_icon("grabber", "HSlider", _grabber())
	t.set_icon("grabber_highlight", "HSlider", _grabber())
	t.set_stylebox("panel", "TooltipPanel", panel_box(C_PANEL2, 3))
	t.set_stylebox("scroll", "VScrollBar", flat(Color(0, 0, 0, 0.2)))
	t.set_stylebox("grabber", "VScrollBar", flat(Color(1, 1, 1, 0.25)))
	t.set_stylebox("grabber_highlight", "VScrollBar", flat(Color(1, 1, 1, 0.4)))
	t.set_stylebox("grabber_pressed", "VScrollBar", flat(Color(1, 1, 1, 0.5)))
	t.set_stylebox("scroll", "HScrollBar", flat(Color(0, 0, 0, 0.2)))
	t.set_stylebox("grabber", "HScrollBar", flat(Color(1, 1, 1, 0.25)))
	t.set_icon("checked", "CheckBox", _check(true))
	t.set_icon("unchecked", "CheckBox", _check(false))
	t.set_color("font_color", "CheckBox", C_TEXT)
	_theme = t
	return t

static func _grabber() -> Texture2D:
	var img := Image.create(16, 24, false, Image.FORMAT_RGBA8)
	img.fill(C_EDGE)
	img.fill_rect(Rect2i(2, 2, 12, 20), C_TEXT)
	img.fill_rect(Rect2i(2, 18, 12, 4), C_DIM)
	return ImageTexture.create_from_image(img)

static func _check(on: bool) -> Texture2D:
	var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	img.fill(C_EDGE)
	img.fill_rect(Rect2i(3, 3, 16, 16), Color("16122a"))
	if on:
		img.fill_rect(Rect2i(6, 6, 10, 10), C_ACCENT)
	return ImageTexture.create_from_image(img)

static func flat(col: Color, radius: int = 0, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	return sb

static func panel_box(col: Color, bw: int = 4, border: Color = C_EDGE) -> StyleBoxFlat:
	var sb := flat(col, 0, border, bw)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_offset = Vector2(4, 4)
	sb.shadow_size = 0
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func button_box(state: String, base: Color = Color("3a3166")) -> StyleBoxFlat:
	var col := base
	match state:
		"hover": col = base.lightened(0.15)
		"pressed": col = base.darkened(0.25)
		"disabled": col = Color("2a2540")
		"focus": col = base.lightened(0.1)
	var sb := flat(col, 0, C_EDGE, 4)
	if state == "focus":
		sb.border_color = C_ACCENT
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	if state != "pressed" and state != "disabled":
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_offset = Vector2(0, 4)
		sb.shadow_size = 1
	return sb

static func label(text: String, size: int = 20, col: Color = C_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap_label(text: String, size: int = 18, col: Color = C_TEXT) -> Label:
	var l := label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

## Button with click sound; callback with no args.
static func button(text: String, cb: Callable, size: int = 22, base: Color = Color("3a3166")) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	if base != Color("3a3166"):
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, button_box(state, base))
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func():
		Audio.sfx("click")
		cb.call())
	return b

static func icon(id: String, scale: float = 3.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = PixelArt.tex(id)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var s := PixelArt.size_of(id)
	tr.custom_minimum_size = Vector2(s.x, s.y) * scale
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

static func margin(child: Control, l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(child)
	return m

static func panel(col: Color = C_PANEL, bw: int = 4) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_box(col, bw))
	return p

static func spacer(h: int = 0, w: int = 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func expand_spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func full_rect(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
	return c

static func intent_icon(intent: String) -> String:
	match intent:
		"attack": return "i_attack"
		"defend": return "i_defend"
		"buff": return "i_buff"
		"debuff": return "i_debuff"
		"glitch": return "i_glitch"
	return "i_unknown"

static func node_icon(type: String) -> String:
	return "n_" + type if PixelArt.ICONS.has("n_" + type) else "n_event"
