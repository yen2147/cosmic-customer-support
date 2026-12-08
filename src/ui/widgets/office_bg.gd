extends Control
## Procedural pixel-style dream sky (v0.9): the night above 眠城 Somnia.
## Gradient night, twinkling stars and shooting stars, a crescent moon, floating islands with the
## Dream Lighthouse sweeping its beam, drifting sky-lanterns and a layered sea of clouds.
## `glitch` (0..100) tints the sky and tears it (Dream Collapse). (File name kept from earlier builds.)

var glitch := 0.0
var theme_name := "time"   # kept for compatibility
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

func _disc(c: Vector2, r: float, col: Color) -> void:
	var y := -r
	while y <= r:
		var hw := sqrt(maxf(0.0, r * r - y * y))
		_px(Rect2(c.x - hw, c.y + y, hw * 2.0, PX), col)
		y += PX

func _hash(i: int) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var g := glitch / 100.0
	# night gradient
	var top := Color("0e0a26").lerp(Color("2a0d3a"), g)
	var bot := Color("3a2a6a").lerp(Color("5a1a5a"), g)
	var bands := 16
	for i in bands:
		var c := top.lerp(bot, pow(float(i) / bands, 1.4))
		_px(Rect2(0, h * i / bands, w, h / bands + PX), c)
	# stars
	for i in 70:
		var sx := _hash(i) * w
		var sy := _hash(i + 300) * h * 0.7
		var tw := 0.3 + 0.7 * absf(sin(_t * (0.8 + _hash(i + 77) * 2.0) + i))
		var big := i % 11 == 0
		_px(Rect2(sx, sy, PX * (2 if big else 1), PX * (2 if big else 1)), Color(1, 0.96, 0.85, 0.35 + 0.6 * tw))
		if big and tw > 0.8:
			_px(Rect2(sx - PX, sy + PX * 0.5, PX * 4, PX * 0.5 + 1), Color(1, 1, 1, 0.4))
	# crescent moon
	var mc := Vector2(w * 0.8, h * 0.12)
	var mr := minf(w, h) * 0.07
	_disc(mc, mr * 1.8, Color(1.0, 0.92, 0.7, 0.06))
	_disc(mc, mr, Color("fff1c4"))
	_disc(mc + Vector2(mr * 0.45, -mr * 0.25), mr * 0.85, top.lerp(bot, 0.08))
	# shooting star every few seconds
	var sp := fmod(_t, 5.0)
	if sp < 0.9:
		var k := sp / 0.9
		var s0 := Vector2(w * (0.15 + 0.5 * _hash(int(_t / 5.0))), h * 0.08)
		var s1 := s0 + Vector2(w * 0.35, h * 0.16) * k
		for j in 8:
			var q := s1 - Vector2(w * 0.35, h * 0.16).normalized() * j * PX * 2.0
			_px(Rect2(q, Vector2(PX, PX)), Color(1, 0.95, 0.75, (1.0 - j / 8.0) * (1.0 - k)))
	# far floating islands, one with the lighthouse
	var isl := [[0.18, 0.46, 0.16], [0.52, 0.40, 0.24], [0.86, 0.5, 0.12]]
	for n in isl.size():
		var ix: float = w * float(isl[n][0]) + sin(_t * 0.3 + n) * 6.0
		var iy: float = h * float(isl[n][1]) + sin(_t * 0.5 + n * 2.0) * 4.0
		var iw: float = w * float(isl[n][2])
		var dark := Color("241c48").lerp(Color("3a1446"), g)
		var y := 0.0
		while y < iw * 0.45:
			var hw := iw * 0.5 * (1.0 - y / (iw * 0.45))
			_px(Rect2(ix - hw, iy + y, hw * 2.0, PX), dark)
			y += PX
		_px(Rect2(ix - iw * 0.5, iy - PX * 2, iw, PX * 2), Color("3e3470"))
		for b in 4:
			var bx := ix - iw * 0.4 + b * iw * 0.22
			var bh := iw * (0.08 + 0.07 * _hash(n * 10 + b))
			_px(Rect2(bx, iy - PX * 2 - bh, iw * 0.12, bh), Color("2e2658"))
			if int(_t * 0.7 + b + n) % 3 != 0:
				_px(Rect2(bx + PX, iy - bh, PX, PX), Color(1, 0.84, 0.5, 0.8))
		if n == 1:
			var lx := ix
			var ly := iy - PX * 2
			var lh := iw * 0.45
			_px(Rect2(lx - PX * 2, ly - lh, PX * 4, lh), Color("d8d0f0"))
			_px(Rect2(lx - PX * 2, ly - lh * 0.6, PX * 4, PX * 2), Color("6a7fd0"))
			_px(Rect2(lx - PX * 2, ly - lh * 0.3, PX * 4, PX * 2), Color("6a7fd0"))
			var lamp := Vector2(lx, ly - lh - PX * 2)
			_disc(lamp, PX * 2.5, Color("ffd166"))
			var a := _t * 0.8
			var d := Vector2(cos(a), sin(a) * 0.35)
			var far := lamp + d * w * 0.6
			var nrm := Vector2(-d.y, d.x) * w * 0.06
			draw_polygon(PackedVector2Array([lamp, far + nrm, far - nrm]), PackedColorArray([Color(1, 0.9, 0.6, 0.22), Color(1, 0.9, 0.6, 0.0), Color(1, 0.9, 0.6, 0.0)]))
	# drifting sky-lanterns
	for i in 7:
		var fx := fmod(i * 173.0 + _t * (8.0 + i * 2.0), w + 60.0) - 30.0
		var fy := h * 0.75 - fmod(_t * (10.0 + i * 3.0) + i * 140.0, h * 0.7)
		var fl := 0.7 + 0.3 * sin(_t * 4.0 + i)
		_px(Rect2(fx - PX * 2, fy - PX * 2, PX * 5, PX * 5), Color(1.0, 0.75, 0.4, 0.12 * fl))
		_px(Rect2(fx, fy, PX * 2, PX * 3), Color(1.0, 0.7 * fl + 0.2, 0.4, 0.75))
	# sea of clouds (three drifting layers)
	for layer in 3:
		var base_y := h * (0.7 + layer * 0.1)
		var col := Color("4a3c86").lerp(Color("8a7ac8"), layer / 2.0).lerp(Color("7a3a7e"), g * 0.5)
		col.a = 0.55 + 0.15 * layer
		var speed := 6.0 + layer * 8.0
		var r0 := w * (0.09 + 0.03 * layer)
		var i := -1
		while i < int(w / (r0 * 1.4)) + 2:
			var cx := fposmod(i * r0 * 1.4 + _t * speed, w + r0 * 2.8) - r0 * 1.4
			var cr := r0 * (0.8 + 0.4 * _hash(i * 7 + layer * 31))
			_disc(Vector2(cx, base_y), cr, col)
			i += 1
		_px(Rect2(0, base_y, w, h - base_y), col)
	# Dream Collapse tears
	if g > 0.25:
		var n := int(g * 14)
		for i in n:
			var yy := fmod(i * 97.0 + _t * 230.0 * (1 + i % 3), h)
			var off := sin(_t * 30.0 + i) * 30.0 * g
			_px(Rect2(off, yy, w, PX * (1 + i % 3)), Color(1.0, 0.37, 0.95, 0.10 + 0.1 * g) if i % 2 else Color(0.37, 0.89, 1.0, 0.10 + 0.1 * g))
	# vignette
	_px(Rect2(0, 0, w, PX * 3), Color(0, 0, 0, 0.3))
	_px(Rect2(0, h - PX * 3, w, PX * 3), Color(0, 0, 0, 0.3))
