extends Control
## Visual card. Works for hand cards (tap / drag / keyboard), rewards, shop and deck lists.
## Tap = select (never requires drag). Drag beyond threshold = drag-to-play.

const UI = preload("res://src/ui/ui.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Cards = preload("res://src/data/cards.gd")
const Loc = preload("res://src/data/loc.gd")

signal tapped(view)
signal drag_started(view)
signal drag_moved(view, global_pos: Vector2)
signal drag_released(view, global_pos: Vector2)

var card: Dictionary = {}     # {id, up, uid}
var def: Dictionary = {}
var hand_index := -1
var playable := true
var selected := false
var bonus_on := false
var cost_shown := -1
var draggable := false
var battle = null
var target = null
var home_pos := Vector2.ZERO
var home_rot := 0.0
## Compact = small hand card: big name + art + short summary ("傷害 6"). Full text on selection.
var compact := false

var _press_pos := Vector2.ZERO
var _pressing := false
var _dragging := false
var _drag_offset := Vector2.ZERO
var _desc: Label
var _cost_label: Label
var _name_label: Label
var _frame: Panel
var _glow: Panel

func setup(c: Dictionary, size_px: Vector2, b = null) -> void:
	card = c
	battle = b
	def = Cards.get_def(c["id"], c.get("up", false))
	custom_minimum_size = size_px
	size = size_px
	pivot_offset = size_px / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	var w := size.x
	var h := size.y
	var k := w / 140.0
	var tcol: Color = UI.TYPE_COLORS.get(def.get("type", "junk"), UI.TYPE_COLORS["junk"])

	_glow = Panel.new()
	_glow.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), 0, UI.C_ACCENT, 4))
	_glow.position = Vector2(-5, -5)
	_glow.size = size + Vector2(10, 10)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.visible = false
	add_child(_glow)

	_frame = Panel.new()
	var sb := UI.flat(Color("efe6d2"), 0, UI.C_EDGE, maxi(3, int(4 * k)))
	_frame.add_theme_stylebox_override("panel", sb)
	_frame.size = size
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)

	var header := ColorRect.new()
	header.color = tcol
	header.position = Vector2(4 * k, 4 * k)
	header.size = Vector2(w - 8 * k, 30 * k)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)

	# Readability floors: on a phone the logical canvas is shrunk ~0.7x, so never go below these.
	var portrait := not Platform.landscape
	var name_fs := maxi(int(15 * k), 17) if compact else maxi(int(15 * k), 16 if portrait else 13)
	_name_label = UI.label(Loc.pick(def, "name") + ("+" if def.get("upgraded", false) else ""), name_fs, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_name_label.add_theme_color_override("font_outline_color", UI.C_EDGE)
	_name_label.add_theme_constant_override("outline_size", maxi(2, int(4 * k)))
	if def.get("upgraded", false):
		_name_label.add_theme_color_override("font_color", Color("b8ffb0"))
	_name_label.position = Vector2(24 * k, 6 * k)
	_name_label.size = Vector2(w - 30 * k, 26 * k)
	if compact:
		_name_label.position = Vector2(22 * k, 4 * k)
		_name_label.size = Vector2(w - 26 * k, 30 * k)
	_name_label.clip_text = true
	# Shrink long names until they fit the banner instead of clipping them.
	var nfs := name_fs
	var nfont: Font = _name_label.get_theme_font("font")
	while nfs > (13 if compact else int(10 * k)) and nfont.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > _name_label.size.x - 6 - 2 * maxi(2, int(4 * k)):
		nfs -= 1
	_name_label.add_theme_font_size_override("font_size", nfs)
	add_child(_name_label)

	# art window
	var art_bg := ColorRect.new()
	art_bg.color = tcol.darkened(0.55)
	art_bg.position = Vector2(10 * k, 38 * k)
	art_bg.size = Vector2(w - 20 * k, 62 * k)
	art_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_bg)
	var art := TextureRect.new()
	art.texture = PixelArt.tex(def.get("icon", "i_unknown"))
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = art_bg.position + Vector2(0, 2 * k)
	art.size = art_bg.size - Vector2(0, 4 * k)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)

	if not compact:
		var type_l := UI.label(Loc.type_name(def.get("type", "junk")), maxi(int(11 * k), 13 if portrait else 11), tcol.darkened(0.2), HORIZONTAL_ALIGNMENT_CENTER)
		type_l.position = Vector2(0, 101 * k)
		type_l.size = Vector2(w, 16 * k)
		add_child(type_l)

	_desc = UI.wrap_label("", maxi(int(12.5 * k), 15 if portrait else 12) if not compact else 17, Color("2a2238"))
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desc.position = Vector2(8 * k, 117 * k)
	_desc.size = Vector2(w - 16 * k, h - 123 * k)
	if compact:
		_desc.position = Vector2(4, 102 * k)
		_desc.size = Vector2(w - 8, h - 102 * k - 4)
		_desc.add_theme_constant_override("line_spacing", -2)
	_desc.clip_text = true
	add_child(_desc)

	# cost gem
	var gem := Panel.new()
	gem.add_theme_stylebox_override("panel", UI.flat(Color("2a1f4a"), 0, UI.C_EDGE, maxi(2, int(3 * k))))
	gem.position = Vector2(-6 * k, -6 * k)
	gem.size = Vector2(30 * k, 30 * k)
	if compact:
		gem.size = Vector2(34, 34)
		gem.position = Vector2(-8, -8)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gem)
	_cost_label = UI.label("", int(20 * k) if not compact else 24, UI.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cost_label.position = gem.position
	_cost_label.size = gem.size
	add_child(_cost_label)
	refresh()

func refresh() -> void:
	if _desc == null:
		return
	_desc.text = Loc.card_summary(def, battle, target) if compact else Loc.card_text(def, battle, target)
	var cost := int(def.get("cost", 0))
	if battle != null and hand_index >= 0 and hand_index < battle.hand.size():
		cost = battle.get_cost(battle.hand[hand_index])
		bonus_on = battle.bonus_active(battle.hand[hand_index])
	if def.get("unplayable", false):
		_cost_label.text = "-"
	else:
		_cost_label.text = str(cost)
	var base_cost := int(def.get("cost", 0))
	_cost_label.add_theme_color_override("font_color", UI.C_GOOD if cost < base_cost else UI.C_ACCENT)
	modulate = Color(1, 1, 1, 1) if playable else Color(0.62, 0.6, 0.7, 1)
	_glow.visible = selected or bonus_on
	if bonus_on and not selected:
		_glow.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), 0, UI.C_GLITCH, 4))
	else:
		_glow.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), 0, UI.C_ACCENT, 4))

func set_selected(v: bool) -> void:
	selected = v
	refresh()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_dragging = false
			_press_pos = event.global_position
			_drag_offset = global_position - event.global_position
			accept_event()
		elif _pressing:
			_pressing = false
			if _dragging:
				_dragging = false
				drag_released.emit(self, event.global_position)
			else:
				tapped.emit(self)
			accept_event()
	elif event is InputEventMouseMotion and _pressing and draggable:
		if not _dragging and event.global_position.distance_to(_press_pos) > 18.0:
			_dragging = true
			drag_started.emit(self)
		if _dragging:
			global_position = event.global_position + _drag_offset
			drag_moved.emit(self, event.global_position)
			accept_event()

func is_dragging() -> bool:
	return _dragging
