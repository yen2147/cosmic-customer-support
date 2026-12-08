extends Control
## Procedural pixel-style office corridor: Department of Time Management.
## Endless hallway, wall clocks running at different speeds, flickering lights. `glitch` (0..100) distorts it.

var glitch := 0.0
var theme_name := "time"   # time | menu
var _t := 0.0
const PX := 4.0   # chunky pixel size

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _px(r: Rect2, c: Color) -> void:
	var p := (r.position / PX).floor() * PX
	var s := (r.size / PX).ceil() * PX
	draw_rect(Rect2(p, s), c)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var g := glitch / 100.0
	# back wall gradient bands
	var top := Color("1d1838").lerp(Color("2a1240"), g)
	var bot := Color("2c2550").lerp(Color("3a1850"), g)
	var bands := 12
	for i in bands:
		var c := top.lerp(bot, float(i) / bands)
		_px(Rect2(0, h * i / bands, w, h / bands + PX), c)
	# vanishing point corridor
	var vp := Vector2(w * 0.5, h * 0.40)
	var floor_y := h * 0.62
	# floor
	for i in 10:
		var y0 := floor_y + (h - floor_y) * pow(float(i) / 10.0, 1.6)
		var y1 := floor_y + (h - floor_y) * pow(float(i + 1) / 10.0, 1.6)
		var c := Color("3b3358") if i % 2 == 0 else Color("443b66")
		_px(Rect2(0, y0, w, y1 - y0 + PX), c.lerp(Color("4a2a5a"), g))
	# corridor depth frames
	for i in range(7, 0, -1):
		var k := float(i) / 7.0
		var fw := w * (0.12 + 0.95 * k * k)
		var fh := h * (0.10 + 0.75 * k * k)
		var rect := Rect2(vp.x - fw / 2.0, vp.y - fh * 0.55, fw, fh)
		var edge := Color("120e24").lerp(Color("2d0f3a"), g)
		_px(Rect2(rect.position.x, rect.position.y, rect.size.x, PX * 2), edge)
		_px(Rect2(rect.position.x, rect.position.y, PX * 2, rect.size.y), edge)
		_px(Rect2(rect.end.x - PX * 2, rect.position.y, PX * 2, rect.size.y), edge)
		# doors
		if i < 7:
			var dw := fw * 0.09
			var dh := fh * 0.45
			for side in [-1, 1]:
				var dx: float = vp.x + side * fw * 0.36 - dw / 2.0
				var dy := rect.position.y + fh * 0.48
				_px(Rect2(dx, dy, dw, dh), Color("5a4a7e").lerp(Color("7a3a7e"), g))
				_px(Rect2(dx + dw * 0.75, dy + dh * 0.5, PX, PX), Color("ffd166"))
		# wall clocks with different speeds
		if i % 2 == 1:
			var cx := vp.x + (fw * 0.18 if i % 4 == 1 else -fw * 0.18)
			var cy := rect.position.y + fh * 0.22
			var cr := maxf(PX * 2, fw * 0.035)
			_px(Rect2(cx - cr, cy - cr, cr * 2, cr * 2), Color("f4f1e8"))
			var ang := _t * (0.6 + i * 0.7) * (1.0 + g * 6.0) * (1 if i % 3 else -1)
			var hand := Vector2(cos(ang), sin(ang)) * cr * 0.8
			for s in 4:
				_px(Rect2(Vector2(cx, cy) + hand * s / 4.0 - Vector2(PX / 2, PX / 2), Vector2(PX, PX)), Color("e8434f"))
	# ceiling lights
	for i in 5:
		var lx := w * (0.1 + i * 0.2)
		var flick := 1.0
		if (int(_t * 7.0 + i * 3) % 23) == 0:
			flick = 0.3
		_px(Rect2(lx - w * 0.05, PX * 2, w * 0.1, PX * 2), Color(0.95, 0.95, 1.0, 0.25 * flick))
	# floating documents
	for i in 8:
		var fx := fmod(i * 197.0 + _t * (12.0 + i * 3.0), w + 60.0) - 30.0
		var fy := h * 0.15 + fmod(i * 131.0, h * 0.5) + sin(_t + i) * 10.0
		_px(Rect2(fx, fy, PX * 4, PX * 5), Color(1, 0.96, 0.84, 0.18))
	# glitch tears
	if g > 0.25:
		var n := int(g * 14)
		for i in n:
			var yy := fmod(i * 97.0 + _t * 230.0 * (1 + i % 3), h)
			var off := sin(_t * 30.0 + i) * 30.0 * g
			_px(Rect2(off, yy, w, PX * (1 + i % 3)), Color(1.0, 0.37, 0.95, 0.10 + 0.1 * g) if i % 2 else Color(0.37, 0.89, 1.0, 0.10 + 0.1 * g))
	# vignette
	_px(Rect2(0, 0, w, PX * 3), Color(0, 0, 0, 0.3))
	_px(Rect2(0, h - PX * 3, w, PX * 3), Color(0, 0, 0, 0.3))
