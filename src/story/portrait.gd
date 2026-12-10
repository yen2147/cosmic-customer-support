extends RefCounted
## Bust portraits drawn from primitives (no external art). `c` = centre of the head,
## `k` = scale (1.0 ~ 240 px tall bust), `dim` 0..1 darkens a speaker who is not talking.

const Story = preload("res://src/story/story_data.gd")

static func _d(col: Color, dim: float) -> Color:
	return col.lerp(Color(0.06, 0.05, 0.12), dim * 0.6)

static func draw(ci: CanvasItem, id: String, c: Vector2, k: float, dim: float = 0.0, t: float = 0.0) -> void:
	if not Story.CAST.has(id):
		return
	var m: Dictionary = Story.CAST[id]
	var style: String = m["style"]
	var skin := _d(m["skin"], dim)
	var hair := _d(m["hair"], dim)
	var outfit := _d(m["outfit"], dim)
	var glow := _d(m["col"], dim)
	var bob := sin(t * 1.6) * 2.0 * k
	c.y += bob
	match style:
		"sheep":
			_sheep(ci, c, k, skin, hair, glow, dim)
			return
		"clock":
			_clock(ci, c, k, skin, hair, outfit, glow, dim)
			return
	var r := 40.0 * k
	# long hair falls behind the shoulders
	if style == "long":
		ci.draw_rect(Rect2(c + Vector2(-r * 1.08, -r * 0.3), Vector2(r * 2.16, r * 2.6)), hair)
	# shoulders / outfit
	var sh := PackedVector2Array([c + Vector2(-r * 2.3, r * 3.2), c + Vector2(-r * 1.6, r * 1.45), c + Vector2(-r * 0.45, r * 1.15),
		c + Vector2(r * 0.45, r * 1.15), c + Vector2(r * 1.6, r * 1.45), c + Vector2(r * 2.3, r * 3.2)])
	ci.draw_colored_polygon(sh, outfit)
	# collar / scarf accent
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.6, r * 1.15), c + Vector2(r * 0.6, r * 1.15), c + Vector2(r * 0.25, r * 1.7), c + Vector2(-r * 0.25, r * 1.7)]), glow.darkened(0.25))
	ci.draw_rect(Rect2(c + Vector2(-r * 0.28, r * 0.7), Vector2(r * 0.56, r * 0.55)), skin.darkened(0.12))
	# twin tails behind the head
	if style == "twin":
		ci.draw_circle(c + Vector2(-r * 1.25, r * 0.35), r * 0.5, hair)
		ci.draw_circle(c + Vector2(r * 1.25, r * 0.35), r * 0.5, hair)
		ci.draw_circle(c + Vector2(-r * 1.35, r * 0.95), r * 0.38, hair)
		ci.draw_circle(c + Vector2(r * 1.35, r * 0.95), r * 0.38, hair)
	# head
	ci.draw_circle(c, r, skin)
	# hair cap + fringe
	ci.draw_colored_polygon(_arc_poly(c, r * 1.06, PI * 1.02, TAU * 0.99), hair)
	var fringe := PackedVector2Array([c + Vector2(-r * 1.02, -r * 0.05), c + Vector2(-r * 0.7, -r * 0.55), c + Vector2(-r * 0.35, -r * 0.2),
		c + Vector2(0, -r * 0.62), c + Vector2(r * 0.35, -r * 0.22), c + Vector2(r * 0.72, -r * 0.55), c + Vector2(r * 1.02, -r * 0.05), c + Vector2(r * 1.0, -r * 0.7), c + Vector2(-r * 1.0, -r * 0.7)])
	ci.draw_colored_polygon(fringe, hair)
	# eyes
	var eye_col := _d(Color(0.12, 0.1, 0.18), dim)
	if style == "crown":
		eye_col = glow.lightened(0.3)
	for sx in [-1.0, 1.0]:
		var e := c + Vector2(sx * r * 0.38, r * 0.12)
		if style == "crown":
			ci.draw_line(e + Vector2(-r * 0.16, 0), e + Vector2(r * 0.16, 0), eye_col, 3.0 * k)
		else:
			ci.draw_rect(Rect2(e - Vector2(r * 0.09, r * 0.14), Vector2(r * 0.18, r * 0.28)), eye_col)
			ci.draw_rect(Rect2(e - Vector2(r * 0.05, r * 0.12), Vector2(r * 0.07, r * 0.08)), Color(1, 1, 1, 0.85 * (1.0 - dim * 0.6)))
	ci.draw_line(c + Vector2(-r * 0.14, r * 0.55), c + Vector2(r * 0.14, r * 0.55), skin.darkened(0.35), 2.0 * k)
	match style:
		"beard":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.9, r * 0.25), c + Vector2(r * 0.9, r * 0.25), c + Vector2(r * 0.55, r * 0.95), c + Vector2(0, r * 1.12), c + Vector2(-r * 0.55, r * 0.95)]), hair)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.3, r * 0.5), Vector2(r * 0.6, r * 0.12)), skin.darkened(0.3))
			ci.draw_line(c + Vector2(r * 0.25, -r * 0.15), c + Vector2(r * 0.6, r * 0.3), skin.darkened(0.3), 2.0 * k)
		"crown":
			var cy := c + Vector2(0, -r * 0.95)
			var crown := PackedVector2Array([cy + Vector2(-r * 0.8, r * 0.2), cy + Vector2(-r * 0.8, -r * 0.35), cy + Vector2(-r * 0.4, -r * 0.05),
				cy + Vector2(0, -r * 0.6), cy + Vector2(r * 0.4, -r * 0.05), cy + Vector2(r * 0.8, -r * 0.35), cy + Vector2(r * 0.8, r * 0.2)])
			ci.draw_colored_polygon(crown, _d(Color(0.95, 0.8, 0.4), dim))
			ci.draw_circle(cy + Vector2(0, -r * 0.05), r * 0.12, glow.lightened(0.2))
			# cloak collar
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.9, r * 1.6), c + Vector2(-r * 1.2, r * 0.6), c + Vector2(-r * 0.6, r * 1.3)]), outfit.darkened(0.3))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 1.9, r * 1.6), c + Vector2(r * 1.2, r * 0.6), c + Vector2(r * 0.6, r * 1.3)]), outfit.darkened(0.3))
		"long":
			ci.draw_circle(c + Vector2(r * 0.75, -r * 0.6), r * 0.16, glow)
		"short":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.6, r * 1.55), c + Vector2(-r * 0.4, r * 1.2), c + Vector2(-r * 0.2, r * 1.6), c + Vector2(-r * 1.5, r * 2.1)]), _d(Color(0.75, 0.12, 0.16), dim))

static func _arc_poly(c: Vector2, r: float, a0: float, a1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 17:
		var a := lerpf(a0, a1, i / 16.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts

static func _sheep(ci: CanvasItem, c: Vector2, k: float, face: Color, wool: Color, glow: Color, dim: float) -> void:
	var r := 44.0 * k
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 2.1, r * 3.0), c + Vector2(-r * 1.4, r * 1.2), c + Vector2(r * 1.4, r * 1.2), c + Vector2(r * 2.1, r * 3.0)]), wool.darkened(0.15))
	for i in 9:
		var a := TAU * i / 9.0
		ci.draw_circle(c + Vector2(cos(a), sin(a) * 0.85) * r * 0.95, r * 0.5, wool)
	for sx in [-1.0, 1.0]:
		ci.draw_arc(c + Vector2(sx * r * 1.05, -r * 0.05), r * 0.42, PI * 0.2, PI * 1.9, 18, _d(Color(0.7, 0.6, 0.5), dim), 7.0 * k)
	ci.draw_colored_polygon(_oval(c + Vector2(0, r * 0.25), r * 0.62, r * 0.78), face)
	for sx in [-1.0, 1.0]:
		ci.draw_arc(c + Vector2(sx * r * 0.26, r * 0.15), r * 0.13, 0.1, PI - 0.1, 8, Color(0.08, 0.06, 0.12), 3.0 * k)
	ci.draw_circle(c + Vector2(0, -r * 0.95), r * 0.14, glow)

static func _clock(ci: CanvasItem, c: Vector2, k: float, face: Color, brass: Color, body: Color, glow: Color, dim: float) -> void:
	var r := 50.0 * k
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.6, r * 2.6), c + Vector2(-r * 0.9, r * 0.9), c + Vector2(r * 0.9, r * 0.9), c + Vector2(r * 1.6, r * 2.6)]), body)
	for sx in [-1.0, 1.0]:
		ci.draw_circle(c + Vector2(sx * r * 0.7, -r * 0.95), r * 0.32, brass)
	ci.draw_circle(c, r * 1.05, brass)
	ci.draw_circle(c, r * 0.9, face)
	for i in 12:
		var a := TAU * i / 12.0
		ci.draw_line(c + Vector2(sin(a), -cos(a)) * r * 0.72, c + Vector2(sin(a), -cos(a)) * r * 0.84, brass.darkened(0.3), 3.0 * k)
	# stuck at 4:12 — the last sunrise
	var ha := TAU * (4.0 + 12.0 / 60.0) / 12.0
	var ma := TAU * 12.0 / 60.0
	ci.draw_line(c, c + Vector2(sin(ha), -cos(ha)) * r * 0.45, Color(0.1, 0.08, 0.1), 5.0 * k)
	ci.draw_line(c, c + Vector2(sin(ma), -cos(ma)) * r * 0.7, Color(0.1, 0.08, 0.1), 3.0 * k)
	ci.draw_circle(c, r * 0.07, glow)

static func _oval(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
