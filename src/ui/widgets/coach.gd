extends Control
## Tutorial coach: Lil' Print points at one thing on screen and explains it in one or two lines.
## Never blocks the game except its own buttons, so the player can do what it asks.

const UI = preload("res://src/ui/ui.gd")
const Loc = preload("res://src/data/loc.gd")

signal next_pressed
signal skip_pressed

var _arrow: Label
var _box: PanelContainer
var _t := 0.0
var _arrow_base := Vector2.ZERO
var _arrow_dir := 1.0

func _ready() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 120

## target: global point to point at. button: "" = wait for the player to act.
func show_step(text: String, target: Vector2, button: String, step_no: int, steps: int, below: bool, box_y: float = -1.0) -> void:
	for c in get_children():
		c.queue_free()
	var view := get_viewport_rect().size
	_arrow = UI.label("▲" if below else "▼", 44, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_arrow.add_theme_color_override("font_outline_color", UI.C_EDGE)
	_arrow.add_theme_constant_override("outline_size", 10)
	_arrow.size = Vector2(60, 50)
	_arrow_dir = -1.0 if below else 1.0
	_arrow_base = target + Vector2(-30, 6 if below else -56)
	_arrow.position = _arrow_base
	add_child(_arrow)

	_box = UI.panel(Color("2b2148"), 4)
	var sb: StyleBoxFlat = _box.get_theme_stylebox("panel")
	sb.border_color = UI.C_GOLD
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(hb)
	var ic := UI.icon("xiaoyin", 3.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(ic)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var head := UI.label(("Lil' Print's tip %d/%d" % [step_no, steps]) if Loc.lang == "en" else ("小印教學 %d/%d" % [step_no, steps]), 15, UI.C_GOLD)
	vb.add_child(head)
	vb.add_child(UI.wrap_label(text, 20, UI.C_TEXT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skip := UI.button("Skip tutorial" if Loc.lang == "en" else "跳過教學", func(): skip_pressed.emit(), 15, Color("3a3456"))
	row.add_child(skip)
	row.add_child(UI.expand_spacer())
	if button != "":
		var nb := UI.button(button, func(): next_pressed.emit(), 20, Color("2f6f5a"))
		nb.custom_minimum_size = Vector2(130, 52)
		row.add_child(nb)
	vb.add_child(row)
	add_child(_box)
	var w := minf(view.x - 24.0, 620.0)
	_box.size = Vector2(w, 0)
	_box.position = Vector2(clampf(target.x - w / 2.0, 12.0, view.x - w - 12.0), 0)
	_box.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(_box):
		return
	_box.size = Vector2(w, 0)
	await get_tree().process_frame
	if not is_instance_valid(_box):
		return
	var h := _box.get_combined_minimum_size().y
	_box.size = Vector2(w, h)
	var y := target.y + 58 if below else target.y - 58 - h
	if box_y >= 0.0:
		y = box_y
	_box.position.y = clampf(y, 8.0, view.y - h - 8.0)
	_box.modulate.a = 0.0
	create_tween().tween_property(_box, "modulate:a", 1.0, 0.18)

## Re-point the arrow without rebuilding the tip box (for moving targets).
func move_target(target: Vector2, below: bool) -> void:
	if _arrow == null or not is_instance_valid(_arrow):
		return
	_arrow.text = "▲" if below else "▼"
	_arrow_dir = -1.0 if below else 1.0
	_arrow_base = target + Vector2(-30, 6 if below else -56)

func _process(delta: float) -> void:
	_t += delta
	if _arrow != null and is_instance_valid(_arrow):
		_arrow.position = _arrow_base + Vector2(0, sin(_t * 7.0) * 8.0 * _arrow_dir)
