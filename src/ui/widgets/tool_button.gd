extends Control
## A big tool button: icon, name, level pips, cooldown sweep, JAMMED state, and a glow when the
## selected customer needs it. Pure _draw so it stays cheap at 60 fps on phones.

const UI = preload("res://src/ui/ui.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Loc = preload("res://src/data/loc.gd")
const Desk = preload("res://src/data/desk.gd")

signal pressed(tool: String)

var sh = null
var tool := "stamp"
var key_hint := ""
var _t := 0.0
var _press := 0.0
var _buzz := 0.0
var _glow := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func center() -> Vector2:
	return global_position + size * 0.5

func buzz() -> void:
	_buzz = 1.0

func _process(delta: float) -> void:
	_t += delta
	_press = maxf(0.0, _press - delta * 6.0)
	_buzz = maxf(0.0, _buzz - delta * 3.0)
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if tap:
		_press = 1.0
		pressed.emit(tool)
		accept_event()

func _wanted() -> bool:
	if sh == null:
		return false
	var c = sh.find(sh.selected)
	return c != null and sh.accepts(c, tool)

func _draw() -> void:
	var f: Font = UI.font()
	var info: Dictionary = Desk.TOOLS[tool]
	var base := Color(info["color"])
	var r := Rect2(Vector2.ZERO, size).grow(-3)
	var off := Vector2(sin(_t * 70.0) * 5.0 * _buzz, 3.0 * _press)
	r.position += off
	var ok: bool = sh == null or sh.tool_ready(tool)
	var jam: bool = sh != null and float(sh.jammed.get(tool, 0.0)) > 0.0
	var wanted := _wanted()
	# Body.
	draw_rect(Rect2(r.position + Vector2(0, 5), r.size), base.darkened(0.7))
	var body := base.darkened(0.25) if ok else base.darkened(0.6)
	draw_rect(r, body)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 6)), base.lightened(0.25) if ok else base.darkened(0.4))
	# Icon + name.
	var it := PixelArt.tex(String(info["icon"]))
	var isz := it.get_size()
	var ih := minf(r.size.y * 0.5, 46.0)
	var s := ih / maxf(isz.x, isz.y)
	var nm: String = Loc.pick(info, "name")
	var fs := 20 if r.size.x >= 120 else 17
	if Platform.landscape:
		fs = 18
	var horiz := r.size.x > r.size.y * 1.7
	if horiz:
		var ip := r.position + Vector2(12, (r.size.y - isz.y * s) * 0.5)
		draw_texture_rect(it, Rect2(ip, isz * s), false, Color(1, 1, 1, 1.0 if ok else 0.5))
		draw_string(f, Vector2(ip.x + isz.x * s + 10, r.position.y + r.size.y * 0.5 + fs * 0.35), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.C_TEXT if ok else UI.C_DIM)
	else:
		var ip2 := r.position + Vector2((r.size.x - isz.x * s) * 0.5, 10)
		draw_texture_rect(it, Rect2(ip2, isz * s), false, Color(1, 1, 1, 1.0 if ok else 0.5))
		draw_string(f, Vector2(r.position.x, r.position.y + r.size.y - 12), nm, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UI.C_TEXT if ok else UI.C_DIM)
	# Level pips.
	var lv := int(sh.tools.get(tool, 1)) if sh != null else 1
	for i in lv:
		draw_rect(Rect2(r.position + Vector2(r.size.x - 12 - i * 10, 10), Vector2(7, 7)), UI.C_GOLD)
	if key_hint != "" and not Platform.is_mobile:
		draw_string(f, r.position + Vector2(6, 22), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.6))
	# Cooldown sweep: a dark shutter that lifts as the tool recharges, with the seconds left.
	if sh != null and not jam:
		var cd := float(sh.cooldown.get(tool, 0.0))
		var mx: float = sh.cd_max(tool)
		if cd > 0.0 and mx > 0.0:
			var k := cd / mx
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * k)), Color(0, 0, 0, 0.6))
			var txt := "%.1f" % cd
			draw_string(f, r.position + Vector2(0, 30), txt, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10, 22, UI.C_TEXT)
	if jam:
		draw_rect(r, Color(0.1, 0.1, 0.1, 0.65))
		var jt := "JAMMED" if Loc.lang == "en" else "卡住！"
		draw_string(f, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 9), jt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, UI.C_WARN)
	# Outline / glow.
	if wanted and ok:
		var a := 0.55 + 0.45 * sin(_t * 9.0)
		draw_rect(r.grow(1), Color(UI.C_GOLD, a), false, 5.0)
	else:
		draw_rect(r, UI.C_EDGE, false, 3.0)
