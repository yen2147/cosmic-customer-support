extends Control
## One counter window: the customer's need bubble, sprite, patience bar and selection frame.
## Reads the live customer dict from the shift every frame (pure _draw, no child nodes).

const UI = preload("res://src/ui/ui.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Loc = preload("res://src/data/loc.gd")
const Desk = preload("res://src/data/desk.gd")

signal tapped(slot: int)

var sh = null
var slot := 0
var key_hint := ""
var _uid := -1
var _shake := 0.0
var _flash := 0.0
var _pop := 0.0
var _enter := 0.0
var _t := 0.0
var _leave_tex: Texture2D = null
var _leave_t := 0.0
var _leave_good := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func cust():
	if sh == null or slot >= sh.slots.size():
		return null
	return sh.slots[slot]

func center() -> Vector2:
	return global_position + size * Vector2(0.5, 0.55)

func bubble_point() -> Vector2:
	return global_position + Vector2(size.x * 0.5, 40)

func on_spawn() -> void:
	_enter = 1.0
	_leave_t = 0.0

func on_answer() -> void:
	_flash = 1.0

func on_wrong() -> void:
	_shake = 1.0

func on_leave(good: bool) -> void:
	_leave_good = good
	_leave_t = 1.0
	_pop = 1.0

func remember_sprite(sprite_id: String) -> void:
	_leave_tex = PixelArt.tex(sprite_id, "ghost" if sprite_id == "yesterday" else "")

func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(0.0, _shake - delta * 3.0)
	_flash = maxf(0.0, _flash - delta * 4.0)
	_pop = maxf(0.0, _pop - delta * 3.0)
	_enter = maxf(0.0, _enter - delta * 3.5)
	_leave_t = maxf(0.0, _leave_t - delta * 2.2)
	var c = cust()
	var uid: int = int(c["uid"]) if c != null else -1
	if uid != _uid:
		if uid >= 0:
			on_spawn()
			remember_sprite(String(Desk.CUSTOMERS[c["id"]]["sprite"]))
		_uid = uid
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if tap:
		tapped.emit(slot)
		accept_event()

func _draw() -> void:
	var f: Font = UI.font()
	var w := size.x
	var h := size.y
	var c = cust()
	var selected: bool = c != null and sh != null and int(c["uid"]) == int(sh.selected)
	# Booth frame.
	var booth := Rect2(2, 2, w - 4, h - 4)
	draw_rect(booth, Color(0.08, 0.07, 0.16, 0.72))
	draw_rect(Rect2(2, h - 34, w - 4, 32), Color("3a2f5c"))
	draw_rect(Rect2(2, h - 34, w - 4, 4), Color("5a4b8a"))
	if key_hint != "" and not Platform.is_mobile:
		draw_string(f, Vector2(8, h - 12), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.C_DIM)
	if c == null:
		var msg := "Next…" if Loc.lang == "en" else "下一位…"
		draw_string(f, Vector2(0, h * 0.5), msg, HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color(UI.C_DIM, 0.6))
		if _leave_t > 0.0 and _leave_tex != null:
			_draw_leaving(w, h)
		draw_rect(booth, UI.C_EDGE, false, 3.0)
		return
	var info: Dictionary = Desk.CUSTOMERS[c["id"]]
	var frac: float = sh.patience_frac(c)
	var off := Vector2(sin(_t * 60.0) * 6.0 * _shake, 0)
	off.y += 40.0 * _enter * _enter
	# Sprite.
	var sid: String = info["sprite"]
	var tex := PixelArt.tex(sid, "flash" if _flash > 0.6 else ("ghost" if sid == "yesterday" else ""))
	var ts := tex.get_size()
	var max_h := minf(h * 0.42, 160.0)
	var max_w := w - 12.0
	var sc := minf(max_h / ts.y, max_w / ts.x)
	if c["boss"]:
		sc *= 1.08
	var bob := sin(_t * 3.0 + slot) * 2.0
	if frac < 0.25:
		bob = sin(_t * 30.0) * 2.0
	var sz := ts * sc * (1.0 + 0.12 * _pop)
	var sp := Vector2((w - sz.x) * 0.5, h - 56 - sz.y + bob) + off
	draw_texture_rect(tex, Rect2(sp, sz), false, Color(1, 1, 1, 1.0 - _enter))
	# Angry steam when low.
	if frac < 0.25:
		var a := 0.5 + 0.5 * sin(_t * 12.0)
		draw_string(f, sp + Vector2(sz.x - 10, 10), "#!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(UI.C_HP, a))
	# Need bubble.
	_draw_bubble(f, c, w, off, sp.y)
	# Patience bar.
	var pb := Rect2(10, h - 28, w - 20, 14)
	draw_rect(pb, Color("1a1424"))
	var col := UI.C_GOOD
	if frac < 0.5:
		col = Color("e8c03a")
	if frac < 0.25:
		col = UI.C_HP if fmod(_t, 0.4) < 0.25 else Color("ff8a8a")
	if sh.rules.has("freeze"):
		col = UI.C_ACCENT
	draw_rect(Rect2(pb.position, Vector2(pb.size.x * frac, pb.size.y)), col)
	draw_rect(pb, UI.C_EDGE, false, 2.0)
	# Name + tags.
	var nm: String = Loc.pick(info, "name")
	var tag := ""
	if c["boss"]:
		tag = ("Stage %d/%d" % [int(c["stage"]), int(c["stages"])]) if Loc.lang == "en" else ("階段 %d/%d" % [int(c["stage"]), int(c["stages"])])
	elif c["vip"]:
		tag = "VIP ×3"
	elif float(c["score"]) >= 2.0:
		tag = "×%d" % int(c["score"])
	var fs := 13 if w < 150 else 15
	draw_string(f, Vector2(0, h - 39), nm, HORIZONTAL_ALIGNMENT_CENTER, w, fs, UI.C_TEXT)
	if tag != "":
		var tw := f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 10
		draw_rect(Rect2(w - tw - 6, h - 76, tw, 20), Color("b8860b") if not c["boss"] else UI.C_GLITCH)
		draw_string(f, Vector2(w - tw - 1, h - 61), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.C_EDGE)
	# Selection frame.
	if selected:
		var pulse := 0.6 + 0.4 * sin(_t * 8.0)
		draw_rect(booth.grow(-1), Color(UI.C_GOLD, pulse), false, 5.0)
	else:
		draw_rect(booth, UI.C_EDGE, false, 3.0)

func _draw_bubble(f: Font, c: Dictionary, w: float, off: Vector2, sprite_top: float) -> void:
	var needs: Array = c["needs"]
	var total := int(c["total"])
	var done := total - needs.size()
	var n := needs.size()
	if n == 0:
		return
	var gap := 4.0
	var per_row := 2 if w < 135 else (3 if w < 190 else 4)
	var icon := minf(42.0, floorf((w - 18.0 - (per_row - 1) * gap) / per_row))
	var rows := int(ceil(n / float(per_row)))
	var cols := mini(n, per_row)
	var bw := cols * icon + (cols - 1) * gap + 16
	var bh := rows * icon + (rows - 1) * gap + 14
	var bx := (w - bw) * 0.5 + off.x * 0.5
	var by := maxf(8.0, sprite_top - bh - 18.0) + off.y * 0.3
	var br := Rect2(bx, by, bw, bh)
	var bcol := Color("fdf8ea")
	if c["ordered"]:
		bcol = Color("fff2c2")
	draw_rect(br, bcol)
	draw_rect(br, UI.C_EDGE, false, 3.0)
	# Tail.
	var tail := PackedVector2Array([Vector2(w * 0.5 - 8, by + bh - 1), Vector2(w * 0.5 + 8, by + bh - 1), Vector2(w * 0.5, by + bh + 10)])
	draw_colored_polygon(tail, bcol)
	for i in n:
		var r := i / per_row
		var col := i % per_row
		var p := Vector2(bx + 8 + col * (icon + gap), by + 7 + r * (icon + gap))
		var tool: String = needs[i]
		var tinfo: Dictionary = Desk.TOOLS[tool]
		var dim: bool = c["ordered"] and i > 0
		draw_rect(Rect2(p, Vector2(icon, icon)), Color(tinfo["color"]).darkened(0.1) if not dim else Color(tinfo["color"]).darkened(0.55))
		var it := PixelArt.tex(String(tinfo["icon"]))
		var isz := it.get_size()
		var s := (icon - 6) / maxf(isz.x, isz.y)
		var ip := p + (Vector2(icon, icon) - isz * s) * 0.5
		draw_texture_rect(it, Rect2(ip, isz * s), false, Color(1, 1, 1, 1.0 if not dim else 0.55))
		if c["ordered"]:
			draw_string(f, p + Vector2(2, 14), str(done + i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.C_EDGE if not dim else Color(0, 0, 0, 0.5))
		if c["ordered"] and i == 0:
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(icon + 4, icon + 4)), UI.C_GOLD, false, 3.0)
	if done > 0:
		var dt := "○%d" % done
		draw_string(f, Vector2(bx, by - 4), dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.C_GOOD)

func _draw_leaving(w: float, h: float) -> void:
	var ts := _leave_tex.get_size()
	var sc := minf(minf(h * 0.42, 160.0) / ts.y, (w - 12.0) / ts.x)
	var sz := ts * sc
	var k := 1.0 - _leave_t
	var dx := (w * 0.6) * k * (1.0 if _leave_good else -1.0)
	var dy := -20.0 * k if _leave_good else 10.0 * k
	draw_texture_rect(_leave_tex, Rect2(Vector2((w - sz.x) * 0.5 + dx, h - 56 - sz.y + dy), sz), false,
		Color(1, 1, 1, _leave_t) if _leave_good else Color(1, 0.4, 0.4, _leave_t))
