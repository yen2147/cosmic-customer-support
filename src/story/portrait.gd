extends RefCounted
## Bust portraits drawn entirely in code (no external art): layered vector shapes with
## vertical gradients, anti-aliased outlines, shaded eyes, hair locks and accessories.
## `c` = centre of the head, `k` = scale (1.0 ~ 240 px tall bust), `dim` 0..1 darkens a
## speaker who is not talking. Each warden's look matches their 3D model in battle.

const Story = preload("res://src/story/story_data.gd")
const INK := Color(0.07, 0.05, 0.11)

static var C := Vector2.ZERO
static var R := 40.0
static var DIM := 0.0
static var CI: CanvasItem = null
static var T := 0.0

# ------------------------------------------------------------------ helpers

static func P(x: float, y: float) -> Vector2:
	return C + Vector2(x, y) * R

static func col(c: Color) -> Color:
	var d := c.lerp(Color(0.05, 0.04, 0.1, c.a), DIM * 0.62)
	return d

## [x0, y0, x1, y1, ...] in head-radius units -> screen points
static func pts(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, a.size(), 2):
		out.append(P(a[i], a[i + 1]))
	return out

## Right half (from the top centre line, clockwise, to the bottom centre line) mirrored into a closed loop.
static func mir(right: Array) -> Array:
	var out := right.duplicate()
	var n := right.size() / 2
	for i in range(n - 1, -1, -1):
		var x: float = right[i * 2]
		if absf(x) < 0.0001 and (i == 0 or i == n - 1):
			continue
		out.append(-x)
		out.append(right[i * 2 + 1])
	return out

static func flipx(a: Array) -> Array:
	var out := []
	for i in range(0, a.size(), 2):
		out.append(-float(a[i]))
		out.append(a[i + 1])
	return out

## Closed Catmull-Rom smoothing (for organic shapes; keep sharp ones raw).
static func smooth(p: PackedVector2Array, seg: int = 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := p.size()
	for i in n:
		var p0 := p[(i - 1 + n) % n]
		var p1 := p[i]
		var p2 := p[(i + 1) % n]
		var p3 := p[(i + 2) % n]
		for s in seg:
			var t := float(s) / seg
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out

static func fill(p: PackedVector2Array, top: Color, bot: Color) -> void:
	if p.size() < 3:
		return
	var y0 := INF
	var y1 := -INF
	for v in p:
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
	var cols := PackedColorArray()
	var tc := col(top)
	var bc := col(bot)
	for v in p:
		cols.append(tc.lerp(bc, (v.y - y0) / maxf(1.0, y1 - y0)))
	CI.draw_polygon(p, cols)

static func outline(p: PackedVector2Array, w: float = 1.0, c: Color = INK) -> void:
	var q := p.duplicate()
	q.append(p[0])
	CI.draw_polyline(q, col(c), maxf(1.0, w * R / 40.0), true)

static func shape(p: PackedVector2Array, top: Color, bot: Color, ow: float = 1.6) -> void:
	fill(p, top, bot)
	if ow > 0.0:
		outline(p, ow)

static func ell(x: float, y: float, rx: float, ry: float, top: Color, bot: Color, ow: float = 0.0, n: int = 28) -> void:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		p.append(P(x + cos(a) * rx, y + sin(a) * ry))
	shape(p, top, bot, ow)

static func ln(a: Array, c: Color, w: float = 1.0) -> void:
	CI.draw_polyline(pts(a), col(c), maxf(1.0, w * R / 40.0), true)

static func star(x: float, y: float, r: float, c: Color) -> void:
	var p := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * i / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		p.append(P(x + cos(a) * rr, y + sin(a) * rr))
	shape(p, c.lightened(0.3), c, 0.8)

# ------------------------------------------------------------------ entry

static func draw(ci: CanvasItem, id: String, c: Vector2, k: float, dim: float = 0.0, t: float = 0.0) -> void:
	if not Story.CAST.has(id):
		return
	CI = ci
	R = 40.0 * k
	DIM = dim
	T = t
	C = c + Vector2(0, sin(t * 1.6) * 2.0 * k)
	match id:
		"xingyu": _xingyu()
		"tieyan": _tieyan()
		"xiaoling": _xiaoling()
		"xi": _xi()
		"king": _king()
		"sheep": _sheep()
		"clock": _clock()

# ------------------------------------------------------------------ shared body parts

const BODY := [0.0, 0.82, 0.34, 0.82, 0.44, 1.18, 1.35, 1.48, 2.05, 1.95, 2.45, 2.7, 2.6, 3.5, 0.0, 3.5]

static func _neck(skin: Color) -> void:
	shape(pts([-0.3, 0.55, 0.3, 0.55, 0.34, 1.05, -0.34, 1.05]), skin.darkened(0.18), skin.darkened(0.3), 1.2)

static func _face(skin: Color, wide: float = 1.0, chin: float = 1.12) -> void:
	# ears
	for sx in [-1.0, 1.0]:
		ell(sx * 0.96 * wide, 0.18, 0.16, 0.24, skin, skin.darkened(0.15), 1.2)
	var f := pts(mir([0.0, -1.05, 0.72 * wide, -0.86, 0.98 * wide, -0.28, 0.94 * wide, 0.32, 0.66 * wide, 0.84, 0.0, chin]))
	shape(smooth(f), skin.lightened(0.05), skin.darkened(0.08), 1.6)
	# soft shade under the hairline and rim light on one side
	ln([0.86 * wide, -0.3, 0.9 * wide, 0.3, 0.62 * wide, 0.78], Color(1, 1, 1, 0.35), 1.6)

static func _blush(a: float = 0.28) -> void:
	for sx in [-1.0, 1.0]:
		ell(sx * 0.58, 0.5, 0.17, 0.08, Color(1.0, 0.45, 0.45, a), Color(1.0, 0.45, 0.45, a))

## mood: "open" | "half" | "narrow" | "glow" | "sad"
static func _eyes(iris: Color, mood: String = "open", y: float = 0.12, gap: float = 0.38, size: float = 1.0) -> void:
	for sx in [-1.0, 1.0]:
		var ex: float = sx * gap
		var h := 0.13 * size * (0.62 if mood == "narrow" else 1.0)
		var w := 0.2 * size
		var sclera := pts([ex - w * sx, y + 0.02, ex - w * 0.3 * sx, y - h, ex + w * 0.75 * sx, y - h * 0.75, ex + w * sx, y + 0.01, ex + w * 0.3 * sx, y + h * 0.8, ex - w * 0.6 * sx, y + h * 0.7])
		if sx < 0:
			sclera.reverse()
		fill(smooth(sclera, 3), Color(1, 1, 1), Color(0.88, 0.88, 0.95))
		var ir := 0.105 * size * (0.8 if mood == "narrow" else 1.0)
		var ic := iris.lightened(0.5) if mood == "glow" else iris
		ell(ex + 0.01 * sx, y + 0.01, ir, ir * 1.1, ic.lightened(0.25), ic.darkened(0.35), 0.0, 20)
		ell(ex + 0.01 * sx, y + 0.02, ir * 0.45, ir * 0.5, INK, INK, 0.0, 14)
		if mood == "glow":
			ell(ex, y, ir * 1.6, ir * 1.6, Color(ic, 0.18), Color(ic, 0.05), 0.0, 18)
		ell(ex - ir * 0.35, y - ir * 0.4, ir * 0.3, ir * 0.3, Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.95), 0.0, 10)
		ell(ex + ir * 0.4, y + ir * 0.35, ir * 0.14, ir * 0.14, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.8), 0.0, 8)
		# upper lid / lashes
		var lid_y := y - h
		if mood in ["half", "glow", "sad"]:
			lid_y = y - h * 0.15
		var lid := [ex - w * 1.08 * sx, y + 0.02, ex - w * 0.3 * sx, lid_y, ex + w * 0.8 * sx, lid_y + h * 0.15, ex + w * 1.12 * sx, y]
		if mood in ["half", "glow", "sad"]:
			# skin-coloured lid drops over the top of the eye
			var lp := pts([ex - w * 1.1 * sx, y + 0.02, ex - w * 1.1 * sx, y - h * 1.3, ex + w * 1.15 * sx, y - h * 1.3, ex + w * 1.15 * sx, y, ex + w * 0.8 * sx, lid_y + h * 0.15, ex - w * 0.3 * sx, lid_y])
			if sx < 0:
				lp.reverse()
			fill(lp, _lid_col, _lid_col)
		ln(lid, INK, 2.6)
		ln([ex + w * 0.9 * sx, y - h * 0.4, ex + w * 1.25 * sx, y - h * 0.9], INK, 1.6)
		ln([ex - w * 0.4 * sx, y + h * 0.85, ex + w * 0.6 * sx, y + h * 0.75], Color(INK, 0.35), 1.0)

static var _lid_col := Color(0.9, 0.8, 0.75)

static func _brows(c: Color, tilt: float = 0.0, y: float = -0.14, thick: float = 1.0) -> void:
	for sx in [-1.0, 1.0]:
		var p := pts([sx * 0.16, y + tilt * 0.6, sx * 0.6, y - 0.06 - tilt * 0.3, sx * 0.62, y - 0.02 - tilt * 0.3, sx * 0.17, y + 0.06 * thick + tilt * 0.6])
		if sx < 0:
			p.reverse()
		shape(p, c, c.darkened(0.2), 0.0)

static func _nose() -> void:
	ln([0.03, 0.34, 0.08, 0.47, 0.0, 0.5], Color(INK, 0.45), 1.3)

static func _mouth(kind: String) -> void:
	match kind:
		"smile":
			ln([-0.2, 0.68, -0.08, 0.74, 0.08, 0.74, 0.2, 0.67], INK, 1.8)
		"open":
			var m := pts([-0.2, 0.66, 0.2, 0.66, 0.12, 0.82, 0.0, 0.86, -0.12, 0.82])
			shape(smooth(m, 3), Color(0.45, 0.12, 0.16), Color(0.3, 0.06, 0.1), 1.4)
			ell(0.0, 0.8, 0.08, 0.04, Color(0.95, 0.45, 0.45), Color(0.9, 0.4, 0.4))
		"line":
			ln([-0.17, 0.72, 0.17, 0.72], INK, 1.8)
		"soft":
			ln([-0.13, 0.71, 0.0, 0.73, 0.13, 0.71], INK, 1.5)
		"sad":
			ln([-0.16, 0.75, 0.0, 0.71, 0.16, 0.75], INK, 1.6)

static func _scarf(c: Color, tail_side: float = -1.0) -> void:
	var band := pts(mir([0.0, 0.78, 0.5, 0.8, 0.62, 0.98, 0.56, 1.24, 0.0, 1.3]))
	shape(smooth(band, 3), c.lightened(0.15), c.darkened(0.2), 1.6)
	ln([-0.45, 1.0, 0.0, 1.08, 0.45, 1.0], Color(c.darkened(0.4), 0.8), 1.2)
	ln([-0.4, 1.14, 0.0, 1.2, 0.4, 1.14], Color(c.darkened(0.4), 0.6), 1.0)
	var tail := pts([0.25, 1.12, 0.6, 1.2, 0.92, 2.1, 0.78, 2.5, 0.6, 2.15, 0.42, 1.4])
	if tail_side < 0:
		tail = pts(flipx([0.25, 1.12, 0.6, 1.2, 0.92, 2.1, 0.78, 2.5, 0.6, 2.15, 0.42, 1.4]))
		tail.reverse()
	shape(tail, c.lightened(0.05), c.darkened(0.3), 1.6)

# ------------------------------------------------------------------ 星羽

static func _xingyu() -> void:
	var skin := Color(0.98, 0.84, 0.72)
	var hair := Color(0.2, 0.13, 0.1)
	var navy := Color(0.16, 0.2, 0.38)
	var cape := Color(0.18, 0.4, 0.32)
	var scarf := Color(0.8, 0.14, 0.18)
	_lid_col = skin
	# back hair
	shape(smooth(pts(mir([0.0, -1.32, 0.92, -1.06, 1.2, -0.4, 1.16, 0.32, 0.9, 0.7, 0.0, 0.7]))), hair.lightened(0.08), hair.darkened(0.2), 1.6)
	# cape behind the shoulders
	shape(pts(mir([0.0, 1.0, 1.0, 1.2, 2.3, 1.75, 2.9, 3.5, 0.0, 3.5])), cape.lightened(0.1), cape.darkened(0.35), 1.6)
	# jacket
	shape(pts(mir(BODY)), navy.lightened(0.12), navy.darkened(0.3), 1.6)
	# lapels and harness
	for sx in [-1.0, 1.0]:
		var lap := pts([sx * 0.36, 1.05, sx * 0.95, 1.45, sx * 0.55, 2.4, sx * 0.12, 1.5])
		if sx < 0:
			lap.reverse()
		shape(lap, navy.lightened(0.28), navy.lightened(0.05), 1.2)
		ln([sx * 1.55, 1.6, sx * 0.3, 3.5], Color(0.38, 0.24, 0.14), 4.0)
		ln([sx * 1.55, 1.6, sx * 0.3, 3.5], Color(0.55, 0.38, 0.22), 1.6)
	star(0.85, 2.05, 0.2, Color(1.0, 0.8, 0.3))
	_neck(skin)
	_scarf(scarf, -1.0)
	_face(skin)
	_blush(0.22)
	_eyes(Color(0.2, 0.62, 0.7), "open", 0.15, 0.4, 1.38)
	_brows(hair, -0.05)
	_nose()
	_mouth("smile")
	# messy fringe
	var fr := [-1.12, 0.3, -1.14, -0.3, -0.98, -0.86, -0.56, -1.2, 0.0, -1.3, 0.56, -1.2, 0.98, -0.86, 1.14, -0.3, 1.12, 0.3,
		0.96, 0.05, 0.86, -0.32, 0.7, 0.0, 0.55, -0.42, 0.36, -0.08, 0.18, -0.48, 0.0, -0.14, -0.2, -0.5, -0.38, -0.1, -0.56, -0.44, -0.72, -0.02, -0.86, -0.34, -0.97, 0.05]
	shape(pts(fr), hair.lightened(0.12), hair.darkened(0.1), 1.6)
	shape(pts([0.05, -1.24, 0.38, -1.62, 0.42, -1.16]), hair.lightened(0.1), hair, 1.4)
	ln([-0.7, -0.95, -0.2, -1.15, 0.3, -1.12], Color(1, 1, 1, 0.22), 2.0)

# ------------------------------------------------------------------ 鐵岩

static func _tieyan() -> void:
	var skin := Color(0.86, 0.67, 0.54)
	var hair := Color(0.62, 0.62, 0.66)
	var coat := Color(0.4, 0.26, 0.16)
	var scarf := Color(0.88, 0.55, 0.16)
	var metal := Color(0.66, 0.7, 0.76)
	_lid_col = skin
	shape(smooth(pts(mir([0.0, -1.24, 0.86, -1.02, 1.1, -0.45, 1.06, 0.2, 0.0, 0.3]))), hair.darkened(0.1), hair.darkened(0.3), 1.6)
	# broad leather coat
	var body := pts(mir([0.0, 0.82, 0.38, 0.82, 0.5, 1.15, 1.6, 1.42, 2.35, 1.9, 2.75, 2.7, 2.9, 3.5, 0.0, 3.5]))
	shape(body, coat.lightened(0.12), coat.darkened(0.35), 1.6)
	# high turned-up collar
	for sx in [-1.0, 1.0]:
		var cl := pts([sx * 0.3, 1.25, sx * 0.62, 0.45, sx * 1.15, 0.7, sx * 1.2, 1.45])
		if sx < 0:
			cl.reverse()
		shape(cl, coat.lightened(0.2), coat.darkened(0.15), 1.4)
	# buttons and medal
	for i in 3:
		ell(0.0, 1.8 + i * 0.5, 0.07, 0.07, Color(0.85, 0.7, 0.4), Color(0.6, 0.45, 0.2), 1.0, 12)
	ell(-0.95, 2.1, 0.16, 0.16, Color(1.0, 0.8, 0.35), Color(0.75, 0.5, 0.2), 1.0, 16)
	ln([-0.95, 1.6, -0.95, 1.95], Color(0.7, 0.15, 0.18), 3.0)
	# metal shoulder plate (right shoulder, like the 3D model)
	var pad := smooth(pts([1.15, 1.42, 1.85, 1.38, 2.5, 1.85, 2.6, 2.4, 1.6, 2.05, 1.2, 1.75]), 3)
	shape(pad, metal.lightened(0.25), metal.darkened(0.3), 1.6)
	for rv in [[1.7, 1.6], [2.2, 1.85], [2.35, 2.25]]:
		ell(rv[0], rv[1], 0.05, 0.05, Color(0.95, 0.95, 1.0), metal.darkened(0.2), 0.8, 10)
	_neck(skin)
	_scarf(scarf, 1.0)
	_face(skin, 1.08, 1.05)
	_eyes(Color(0.75, 0.5, 0.2), "narrow", 0.15, 0.4, 1.25)
	_brows(hair.darkened(0.25), 0.1, -0.12, 1.5)
	# wrinkles and scar over the left eye
	ln([-0.62, -0.42, -0.2, -0.46], Color(INK, 0.3), 1.0)
	ln([0.2, -0.46, 0.62, -0.42], Color(INK, 0.3), 1.0)
	ln([-0.52, -0.3, -0.24, 0.48], Color(0.85, 0.45, 0.42), 2.4)
	for i in 3:
		var sy := -0.18 + i * 0.22
		var sxx := -0.47 + i * 0.08
		ln([sxx - 0.07, sy - 0.02, sxx + 0.07, sy + 0.03], Color(0.75, 0.38, 0.36), 1.2)
	_nose()
	# grey beard + moustache
	var beard := pts([-0.98, 0.08, -0.92, 0.55, -0.64, 0.98, -0.3, 1.22, 0.0, 1.3, 0.3, 1.22, 0.64, 0.98, 0.92, 0.55, 0.98, 0.08,
		0.8, 0.32, 0.56, 0.6, 0.3, 0.62, 0.0, 0.58, -0.3, 0.62, -0.56, 0.6, -0.8, 0.32])
	shape(beard, hair.lightened(0.05), hair.darkened(0.2), 1.4)
	for i in 6:
		var bx := -0.6 + i * 0.24
		ln([bx, 0.75, bx + 0.05, 1.0], Color(INK, 0.25), 1.0)
	shape(pts([-0.4, 0.6, -0.15, 0.48, 0.0, 0.53, 0.15, 0.48, 0.4, 0.6, 0.2, 0.67, 0.0, 0.62, -0.2, 0.67]), hair.lightened(0.15), hair.darkened(0.1), 1.2)
	ln([-0.14, 0.76, 0.14, 0.76], INK, 1.6)
	# cropped hair with a receding line
	var fr := [-1.08, -0.05, -1.04, -0.56, -0.82, -0.98, -0.42, -1.18, 0.0, -1.22, 0.42, -1.18, 0.82, -0.98, 1.04, -0.56, 1.08, -0.05,
		0.96, -0.22, 0.86, -0.52, 0.6, -0.64, 0.3, -0.6, 0.0, -0.68, -0.3, -0.6, -0.6, -0.64, -0.86, -0.52, -0.96, -0.22]
	shape(pts(fr), hair.lightened(0.12), hair.darkened(0.1), 1.6)
	for i in 5:
		var hx := -0.7 + i * 0.35
		ln([hx, -1.05, hx + 0.1, -0.7], Color(INK, 0.2), 1.0)

# ------------------------------------------------------------------ 小鈴

static func _xiaoling() -> void:
	var skin := Color(1.0, 0.87, 0.77)
	var hair := Color(0.92, 0.48, 0.2)
	var jacket := Color(0.5, 0.3, 0.64)
	var scarf := Color(1.0, 0.8, 0.25)
	var brass := Color(0.85, 0.62, 0.3)
	_lid_col = skin
	# twin tails behind
	for sx in [-1.0, 1.0]:
		var tl := smooth(pts([sx * 0.9, -0.62, sx * 1.55, -0.5, sx * 1.9, 0.1, sx * 1.95, 0.95, sx * 1.65, 1.65, sx * 1.28, 1.95, sx * 1.18, 1.42, sx * 1.33, 0.82, sx * 1.18, 0.1, sx * 0.88, -0.2]))
		if sx < 0:
			tl.reverse()
		shape(tl, hair.lightened(0.12), hair.darkened(0.25), 1.6)
		ln([sx * 1.55, 0.0, sx * 1.62, 0.9, sx * 1.4, 1.6], Color(1, 1, 1, 0.22), 1.6)
	shape(smooth(pts(mir([0.0, -1.3, 0.92, -1.08, 1.16, -0.42, 1.12, 0.3, 0.9, 0.6, 0.0, 0.62]))), hair.lightened(0.05), hair.darkened(0.2), 1.6)
	for sx in [-1.0, 1.0]:
		ell(sx * 1.22, -0.48, 0.16, 0.16, scarf.lightened(0.2), scarf.darkened(0.2), 1.2, 14)
	shape(pts(mir(BODY)), jacket.lightened(0.15), jacket.darkened(0.3), 1.6)
	# tool straps and gear pin
	ln([-1.5, 1.6, 0.6, 3.5], Color(0.35, 0.22, 0.14), 4.0)
	for i in 3:
		ell(-1.05 + i * 0.42, 2.0 + i * 0.38, 0.09, 0.12, Color(0.72, 0.76, 0.82), Color(0.5, 0.55, 0.62), 1.0, 10)
	var gx := 0.95
	var gy := 1.95
	var gear := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		var rr := 0.2 if i % 2 == 0 else 0.15
		gear.append(P(gx + cos(a) * rr, gy + sin(a) * rr))
	shape(gear, brass.lightened(0.2), brass.darkened(0.2), 1.0)
	ell(gx, gy, 0.06, 0.06, jacket, jacket, 0.0, 10)
	_neck(skin)
	_scarf(scarf, 1.0)
	_face(skin, 0.96, 1.08)
	_blush(0.32)
	# freckles
	for f in [[-0.62, 0.42], [-0.5, 0.48], [-0.66, 0.53], [0.62, 0.42], [0.5, 0.48], [0.66, 0.53]]:
		ell(f[0], f[1], 0.022, 0.022, Color(0.75, 0.42, 0.28), Color(0.75, 0.42, 0.28), 0.0, 8)
	_eyes(Color(0.3, 0.7, 0.3), "open", 0.16, 0.41, 1.5)
	_brows(hair.darkened(0.2), -0.12, -0.16, 0.8)
	_nose()
	_mouth("open")
	# rounded bangs
	var fr := [-1.12, 0.32, -1.14, -0.3, -0.98, -0.86, -0.56, -1.2, 0.0, -1.3, 0.56, -1.2, 0.98, -0.86, 1.14, -0.3, 1.12, 0.32,
		1.0, 0.1, 0.9, -0.2, 0.76, -0.14, 0.66, -0.4, 0.5, -0.16, 0.36, -0.44, 0.16, -0.18, 0.0, -0.44, -0.16, -0.18, -0.36, -0.44, -0.5, -0.16, -0.66, -0.4, -0.76, -0.14, -0.9, -0.2, -1.0, 0.1]
	shape(pts(fr), hair.lightened(0.15), hair.darkened(0.05), 1.6)
	# goggles pushed up on the head
	shape(pts([-1.12, -0.7, 1.12, -0.7, 1.08, -0.52, -1.08, -0.52]), Color(0.36, 0.24, 0.16), Color(0.26, 0.16, 0.1), 1.2)
	for sx in [-1.0, 1.0]:
		ell(sx * 0.36, -0.78, 0.27, 0.25, brass.lightened(0.25), brass.darkened(0.3), 1.6, 24)
		ell(sx * 0.36, -0.78, 0.19, 0.17, Color(0.55, 0.95, 1.0), Color(0.15, 0.45, 0.6), 1.0, 20)
		ell(sx * 0.36 - 0.07, -0.84, 0.06, 0.04, Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.9), 0.0, 10)
	ln([-0.1, -0.78, 0.1, -0.78], brass.darkened(0.3), 3.0)

# ------------------------------------------------------------------ 汐

static func _xi() -> void:
	var skin := Color(0.84, 0.85, 0.95)
	var hair := Color(0.86, 0.88, 1.0)
	var cloak := Color(0.16, 0.18, 0.4)
	var glow := Color(0.65, 0.7, 1.0)
	_lid_col = skin
	# dream aura
	for i in 3:
		ell(0.0, 0.6, 2.2 + i * 0.35, 2.4 + i * 0.35, Color(glow, 0.06), Color(glow, 0.0), 0.0, 32)
	# long hair behind everything
	shape(smooth(pts(mir([0.0, -1.3, 0.92, -1.08, 1.22, -0.35, 1.28, 0.8, 1.4, 1.8, 1.58, 2.9, 1.2, 3.2, 0.7, 3.05, 0.0, 3.0]))), hair, hair.darkened(0.25), 1.6)
	# hooded cloak (hood folded behind the neck)
	shape(smooth(pts(mir([0.0, 0.9, 0.8, 0.82, 1.3, 1.1, 0.0, 1.3])), 3), cloak.lightened(0.2), cloak, 1.4)
	shape(pts(mir(BODY)), cloak.lightened(0.15), cloak.darkened(0.35), 1.6)
	for s in [[-1.6, 2.4], [-0.9, 2.9], [1.2, 2.2], [1.9, 3.0], [0.5, 3.1], [-2.0, 3.2], [1.6, 1.7]]:
		ell(s[0], s[1], 0.05, 0.05, Color(0.9, 0.92, 1.0, 0.9), glow, 0.0, 8)
	_neck(skin)
	# crescent brooch
	ell(0.0, 1.35, 0.2, 0.2, Color(1.0, 0.92, 0.6), Color(0.9, 0.7, 0.3), 1.2, 20)
	ell(0.08, 1.31, 0.16, 0.16, cloak.lightened(0.15), cloak, 0.0, 20)
	_face(skin, 0.94, 1.12)
	_blush(0.15)
	_eyes(Color(0.6, 0.55, 1.0), "glow", 0.15, 0.39, 1.3)
	_brows(hair.darkened(0.2), -0.02, -0.16, 0.7)
	_nose()
	_mouth("soft")
	# centre-parted fringe with long locks in front of the shoulders
	for sx in [-1.0, 1.0]:
		var lk := pts([0.02 * sx, -1.28, 0.6 * sx, -1.2, 1.0 * sx, -0.86, 1.18 * sx, -0.3, 1.16 * sx, 0.6, 1.1 * sx, 1.4, 1.0 * sx, 2.05, 0.82 * sx, 1.5, 0.78 * sx, 0.7, 0.72 * sx, 0.0, 0.56 * sx, -0.5, 0.3 * sx, -0.78, 0.06 * sx, -0.96])
		if sx < 0:
			lk.reverse()
		shape(lk, hair.lightened(0.05), hair.darkened(0.12), 1.6)
		ln([0.5 * sx, -1.1, 0.95 * sx, -0.4, 0.98 * sx, 0.8], Color(1, 1, 1, 0.5), 1.4)
	star(0.74, -0.7, 0.16, Color(1.0, 0.88, 0.45))
	# floating motes
	for i in 5:
		var a := T * 0.6 + i * 1.3
		ell(cos(a) * 1.9, -0.6 + sin(a * 1.3) * 0.8 + i * 0.3, 0.05, 0.05, Color(glow, 0.8), Color(glow, 0.4), 0.0, 8)

# ------------------------------------------------------------------ 永夜之王

static func _king() -> void:
	var skin := Color(0.7, 0.66, 0.84)
	var hair := Color(0.18, 0.14, 0.28)
	var cloak := Color(0.26, 0.15, 0.42)
	var gold := Color(0.96, 0.78, 0.38)
	var glow := Color(0.8, 0.6, 1.0)
	_lid_col = skin
	shape(smooth(pts(mir([0.0, -1.24, 0.88, -1.05, 1.15, -0.35, 1.18, 0.9, 1.25, 2.1, 0.9, 2.4, 0.0, 2.3]))), hair.lightened(0.08), hair.darkened(0.2), 1.6)
	# tall collar wings behind the head
	for sx in [-1.0, 1.0]:
		var wg := pts([sx * 0.55, 1.0, sx * 1.6, 1.45, sx * 2.05, -0.35, sx * 1.35, 0.25, sx * 1.0, 0.75])
		if sx < 0:
			wg.reverse()
		shape(wg, cloak.lightened(0.1), cloak.darkened(0.3), 1.6)
		ln([sx * 1.6, 1.4, sx * 2.0, -0.3], gold, 1.6)
	shape(pts(mir([0.0, 0.82, 0.38, 0.82, 0.5, 1.15, 1.5, 1.45, 2.3, 2.0, 2.7, 2.8, 2.8, 3.5, 0.0, 3.5])), cloak.lightened(0.12), cloak.darkened(0.4), 1.6)
	for sx in [-1.0, 1.0]:
		ln([sx * 0.4, 1.2, sx * 0.9, 3.5], gold, 2.4)
	# chain of office
	var ch := []
	for i in 9:
		var a := lerpf(0.25, PI - 0.25, i / 8.0)
		ch.append(cos(a) * 1.0)
		ch.append(1.35 + sin(a) * 0.75)
	ln(ch, gold, 2.4)
	ell(0.0, 2.1, 0.18, 0.18, glow.lightened(0.2), glow.darkened(0.3), 1.4, 16)
	_neck(skin)
	_face(skin, 0.92, 1.2)
	# tired shadows under the eyes
	for sx in [-1.0, 1.0]:
		ln([sx * 0.22, 0.32, sx * 0.4, 0.36, sx * 0.56, 0.32], Color(0.45, 0.3, 0.6, 0.7), 1.6)
	_eyes(glow, "sad", 0.14, 0.39, 1.2)
	_brows(hair, -0.16, -0.14, 1.0)
	_nose()
	_mouth("sad")
	# swept-back hair with two framing strands
	shape(pts([-1.08, 0.2, -1.12, -0.4, -0.95, -0.9, -0.5, -1.18, 0.0, -1.25, 0.5, -1.18, 0.95, -0.9, 1.12, -0.4, 1.08, 0.2, 0.9, -0.3, 0.6, -0.75, 0.2, -0.88, -0.2, -0.88, -0.6, -0.75, -0.9, -0.3]), hair.lightened(0.12), hair, 1.6)
	for sx in [-1.0, 1.0]:
		var st := pts([sx * 0.62, -0.82, sx * 0.98, -0.4, sx * 1.04, 0.3, sx * 0.94, 0.95, sx * 0.84, 0.35, sx * 0.76, -0.3])
		if sx < 0:
			st.reverse()
		shape(st, hair.lightened(0.1), hair, 1.2)
	# crown
	var cr := pts([-0.85, -0.9, -0.88, -1.5, -0.6, -1.2, -0.3, -1.68, 0.0, -1.3, 0.3, -1.68, 0.6, -1.2, 0.88, -1.5, 0.85, -0.9])
	shape(cr, gold.lightened(0.2), gold.darkened(0.25), 1.6)
	for b in [[-0.88, -1.5], [-0.3, -1.68], [0.3, -1.68], [0.88, -1.5]]:
		ell(b[0], b[1], 0.07, 0.07, gold.lightened(0.3), gold, 1.0, 10)
	ell(0.0, -1.06, 0.12, 0.12, glow.lightened(0.3), glow.darkened(0.3), 1.2, 14)
	ell(0.0, -1.06, 0.3, 0.3, Color(glow, 0.2), Color(glow, 0.0), 0.0, 16)

# ------------------------------------------------------------------ 失眠羊

static func _sheep() -> void:
	var wool := Color(0.96, 0.94, 1.0)
	var face := Color(0.42, 0.38, 0.55)
	var horn := Color(0.8, 0.68, 0.5)
	# woolly body
	for i in 7:
		var a := lerpf(PI * 0.9, PI * 0.1, i / 6.0)
		ell(cos(a) * 1.9, 2.6 - sin(a) * 0.7, 0.75, 0.65, wool, wool.darkened(0.18), 1.4)
	# woolly head: ring of puffs
	for i in 10:
		var a := TAU * i / 10.0
		ell(cos(a) * 0.95, -0.1 + sin(a) * 0.85, 0.5, 0.48, wool.lightened(0.05), wool.darkened(0.15), 1.4, 20)
	ell(0.0, -0.1, 1.0, 0.95, wool, wool.darkened(0.1), 0.0)
	# curled horns
	for sx in [-1.0, 1.0]:
		var sp := []
		for i in 22:
			var a := lerpf(-0.6, TAU * 1.05, i / 21.0)
			var rr := lerpf(0.5, 0.12, i / 21.0)
			sp.append(sx * (1.1 + cos(a) * rr))
			sp.append(-0.15 + sin(a) * rr)
		ln(sp, horn.darkened(0.35), 9.0)
		ln(sp, horn, 6.0)
		ln(sp, horn.lightened(0.3), 1.5)
	# floppy ears
	for sx in [-1.0, 1.0]:
		var er := smooth(pts([sx * 0.55, 0.0, sx * 1.0, 0.1, sx * 1.15, 0.35, sx * 0.85, 0.35, sx * 0.55, 0.22]), 3)
		if sx < 0:
			er.reverse()
		shape(er, face.lightened(0.15), face.darkened(0.15), 1.2)
	# long face
	shape(smooth(pts(mir([0.0, -0.5, 0.42, -0.4, 0.56, 0.1, 0.48, 0.6, 0.3, 0.92, 0.0, 1.0]))), face.lightened(0.15), face.darkened(0.2), 1.6)
	# sleepy closed eyes + lashes
	for sx in [-1.0, 1.0]:
		ln([sx * 0.38, 0.12, sx * 0.25, 0.2, sx * 0.1, 0.13], Color(0.95, 0.92, 1.0), 2.2)
		ln([sx * 0.36, 0.18, sx * 0.42, 0.26], Color(0.95, 0.92, 1.0), 1.4)
	ell(-0.1, 0.72, 0.05, 0.04, Color(0.2, 0.15, 0.25), Color(0.2, 0.15, 0.25), 0.0, 8)
	ell(0.1, 0.72, 0.05, 0.04, Color(0.2, 0.15, 0.25), Color(0.2, 0.15, 0.25), 0.0, 8)
	ln([-0.1, 0.84, 0.0, 0.88, 0.1, 0.84], Color(0.95, 0.92, 1.0, 0.7), 1.2)
	# dream glow on the forehead
	ell(0.0, -0.75, 0.13, 0.13, Color(1.0, 0.95, 0.7), Color(0.95, 0.8, 0.4), 1.0, 14)
	ell(0.0, -0.75, 0.3, 0.3, Color(1.0, 0.9, 0.5, 0.2), Color(1.0, 0.9, 0.5, 0.0), 0.0, 16)
	# drifting "z"
	var zz := fmod(T * 0.5, 1.0)
	var zx := 1.3 + zz * 0.5
	var zy := -1.1 - zz * 0.6
	ln([zx, zy, zx + 0.18, zy, zx, zy + 0.18, zx + 0.18, zy + 0.18], Color(0.95, 0.92, 1.0, 1.0 - zz), 1.6)

# ------------------------------------------------------------------ 遲到鬧鐘

static func _clock() -> void:
	var brass := Color(0.86, 0.62, 0.3)
	var dial := Color(0.97, 0.94, 0.85)
	var body := Color(0.55, 0.36, 0.2)
	# body and little legs
	shape(pts(mir([0.0, 1.1, 0.9, 1.0, 1.6, 1.8, 2.0, 3.5, 0.0, 3.5])), body.lightened(0.15), body.darkened(0.35), 1.6)
	for sx in [-1.0, 1.0]:
		ln([sx * 0.7, 0.9, sx * 1.0, 1.35], brass.darkened(0.3), 6.0)
	# bells and hammer
	for sx in [-1.0, 1.0]:
		var bl := smooth(pts([sx * 0.3, -1.2, sx * 0.55, -1.62, sx * 1.0, -1.72, sx * 1.3, -1.45, sx * 1.15, -1.0]), 3)
		if sx < 0:
			bl.reverse()
		shape(bl, brass.lightened(0.3), brass.darkened(0.25), 1.6)
		ell(sx * 0.82, -1.45, 0.1, 0.06, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.1), 0.0, 10)
	var shake := sin(T * 18.0) * 0.08
	ln([0.0, -1.1, shake, -1.75], brass.darkened(0.4), 3.0)
	ell(shake, -1.78, 0.08, 0.08, brass.lightened(0.2), brass.darkened(0.2), 1.0, 10)
	# case + dial
	ell(0.0, 0.0, 1.22, 1.2, brass.lightened(0.25), brass.darkened(0.35), 1.8, 40)
	ell(0.0, 0.0, 1.02, 1.0, dial, dial.darkened(0.12), 1.2, 40)
	for i in 12:
		var a := TAU * i / 12.0
		var w := 3.0 if i % 3 == 0 else 1.5
		ln([sin(a) * 0.8, -cos(a) * 0.8, sin(a) * 0.92, -cos(a) * 0.92], Color(0.3, 0.2, 0.12), w)
	# painted sad eyes on the dial
	for sx in [-1.0, 1.0]:
		ell(sx * 0.36, 0.25, 0.1, 0.12, Color(0.18, 0.12, 0.1), Color(0.1, 0.06, 0.05), 0.0, 14)
		ell(sx * 0.36 - 0.03, 0.21, 0.035, 0.035, Color(1, 1, 1), Color(1, 1, 1), 0.0, 8)
		ln([sx * 0.22, 0.05, sx * 0.48, 0.1], Color(0.25, 0.15, 0.1), 1.6)
	ln([-0.14, 0.55, 0.0, 0.5, 0.14, 0.55], Color(0.25, 0.15, 0.1), 1.6)
	# hands stuck at 4:12 — the last sunrise
	var ha := TAU * (4.0 + 12.0 / 60.0) / 12.0
	var ma := TAU * 12.0 / 60.0
	ln([0.0, 0.0, sin(ha) * 0.5, -cos(ha) * 0.5], Color(0.12, 0.08, 0.06), 4.0)
	ln([0.0, 0.0, sin(ma) * 0.78, -cos(ma) * 0.78], Color(0.12, 0.08, 0.06), 2.4)
	ell(0.0, 0.0, 0.08, 0.08, Color(1.0, 0.8, 0.4), Color(0.8, 0.5, 0.2), 1.0, 12)
	# glass glint
	ln([-0.65, -0.55, -0.35, -0.8], Color(1, 1, 1, 0.6), 3.0)
	ln([-0.72, -0.3, -0.62, -0.42], Color(1, 1, 1, 0.45), 2.0)
