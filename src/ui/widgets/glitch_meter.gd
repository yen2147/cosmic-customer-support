extends Control
## Reality Glitch meter: 4 tier bands, animated value, jitter at high tiers. Tap for tier explanation.

const UI = preload("res://src/ui/ui.gd")
const Loc = preload("res://src/data/loc.gd")

signal tapped

var value := 0.0
var target := 0.0
var rewrites := 0
var max_rewrites := 3
var _t := 0.0
var _pulse := 0.0
var show_hint := true   # plain-language line under the bar (off in tight landscape layout)

const BAND_COLORS := [Color("3fb6a8"), Color("e8c03a"), Color("e8653a"), Color("ff3fd8")]

func _ready() -> void:
	custom_minimum_size = Vector2(0, 72 if show_hint else 54)
	mouse_filter = Control.MOUSE_FILTER_STOP

func set_value(v: int, instant: bool = false) -> void:
	if v > target:
		_pulse = 1.0
	target = float(v)
	if instant:
		value = target
	queue_redraw()

func tier() -> int:
	if target >= 90:
		return 3
	if target >= 60:
		return 2
	if target >= 30:
		return 1
	return 0

func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 2.0)
	if absf(value - target) > 0.1:
		value = lerpf(value, target, minf(1.0, delta * 8.0))
	queue_redraw()

func _draw() -> void:
	var f: Font = UI.font()
	var w := size.x
	var bar := Rect2(8, 24, w - 16, 22)
	var tr := tier()
	var jitter := Vector2.ZERO
	if tr >= 2:
		jitter = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (1.0 if tr == 2 else 2.5)
	var title := "%s  %d" % [Loc.t("glitch"), int(round(value))]
	draw_string(f, Vector2(10, 18) + jitter, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, BAND_COLORS[tr].lightened(0.3))
	var tier_txt := "【%s】" % Loc.tier_name(tr)
	var tier_w := f.get_string_size(tier_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(f, Vector2(w - 10 - tier_w, 18), tier_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, BAND_COLORS[tr].lightened(0.2))
	var rw := ("改寫 %d/%d" % [rewrites, max_rewrites]) if Loc.lang != "en" else ("Rewrites %d/%d" % [rewrites, max_rewrites])
	var rw_w := f.get_string_size(rw, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var title_w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	if title_w + rw_w + tier_w + 40.0 < w:
		draw_string(f, Vector2(maxf(w * 0.5 - rw_w * 0.5, 18.0 + title_w), 18), rw, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.C_DIM)
	draw_rect(bar.grow(3), UI.C_EDGE)
	draw_rect(bar, Color("1a1530"))
	var bounds := [0, 30, 60, 90, 100]
	for i in 4:
		var x0: float = bar.position.x + bar.size.x * bounds[i] / 100.0
		var x1: float = bar.position.x + bar.size.x * bounds[i + 1] / 100.0
		draw_rect(Rect2(x0, bar.position.y, x1 - x0, bar.size.y), BAND_COLORS[i].darkened(0.75))
	var fill_w := bar.size.x * clampf(value / 100.0, 0.0, 1.0)
	var col: Color = BAND_COLORS[tr]
	if _pulse > 0:
		col = col.lerp(Color.WHITE, _pulse * 0.6)
	draw_rect(Rect2(bar.position, Vector2(fill_w, bar.size.y)), col)
	draw_rect(Rect2(bar.position, Vector2(fill_w, 4)), col.lightened(0.35))
	# scanline glitch blocks
	if tr >= 1:
		var n := tr * 3
		for i in n:
			var gx := bar.position.x + fmod(_t * 90.0 * (i + 1) + i * 53.0, bar.size.x)
			if gx < bar.position.x + fill_w:
				draw_rect(Rect2(gx, bar.position.y + (i % 3) * 7, 6 + (i % 4) * 3, 3), Color(1, 1, 1, 0.35))
	for i in [1, 2, 3]:
		var x: float = bar.position.x + bar.size.x * bounds[i] / 100.0
		draw_rect(Rect2(x - 1, bar.position.y - 3, 2, bar.size.y + 6), UI.C_EDGE)
	# plain-language hint: what the next threshold does
	if not show_hint:
		_draw_marker(bar)
		return
	var nxt := ""
	var en := Loc.lang == "en"
	if target < 30:
		nxt = "Hits, Lighthouse impacts & time raise it · at 30: dream winds" if en else "被打中、燈塔被撞、時間會讓它上升 · 到 30：夢之亂流"
	elif target < 60:
		nxt = "At 60: starlight ×1.5 (giants walk faster)" if en else "到 60：星光 ×1.5（巨夢走更快）"
	elif target < 90:
		nxt = "Starlight ×1.5 · at 90: ×2 · at 100: REWRITE" if en else "星光 ×1.5 中 · 到 90：×2 · 滿 100：改寫夢境"
	elif rewrites < max_rewrites:
		nxt = "Starlight ×2 · hit 100 to rewrite a law of the dream!" if en else "星光 ×2 · 滿 100 就能改寫夢境法則！"
	else:
		nxt = "No rewrites left tonight · starlight ×2" if en else "今夜改寫已用完 · 星光 ×2 中"
	draw_string(f, Vector2(10, 66), nxt, HORIZONTAL_ALIGNMENT_LEFT, w - 20, 14, UI.C_DIM)
	_draw_marker(bar)

func _draw_marker(bar: Rect2) -> void:
	var star_x := bar.position.x + bar.size.x - 2
	draw_rect(Rect2(star_x - 3, bar.position.y - 5, 6, bar.size.y + 10), UI.C_GLITCH if rewrites < max_rewrites else UI.C_DIM)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		tapped.emit()
		accept_event()
