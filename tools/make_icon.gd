extends SceneTree
## Draws the app / home-screen icon entirely in code (no external art) and saves it to
## res://icon.png (1024x1024, opaque; iOS and Android round the corners themselves).
##   godot --path . -s res://tools/make_icon.gd        (OUT=/path.png to write elsewhere)
const Portrait = preload("res://src/story/portrait.gd")
const N := 1024.0
var vp: SubViewport
var c: Control
var f := 0

func _initialize() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(int(N), int(N))
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_2d = Viewport.MSAA_8X
	root.add_child(vp)
	c = Control.new()
	c.size = Vector2(N, N)
	vp.add_child(c)
	c.draw.connect(_draw_icon)

func _process(_d: float) -> bool:
	f += 1
	if f == 5:
		c.queue_redraw()
	if f == 12:
		var out := OS.get_environment("OUT")
		if out == "":
			out = ProjectSettings.globalize_path("res://icon.png")
		vp.get_texture().get_image().save_png(out)
		print("icon -> ", out)
		quit(0)
		return true
	return false

func _grad_rect(r: Rect2, top: Color, bot: Color) -> void:
	c.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bot, bot]))

## Smooth radial glow using Godot's radial GradientTexture2D.
var _tex := {}
func _glow(p: Vector2, r: float, col: Color, _steps: int = 0) -> void:
	# textures are generated lazily, so they are cached and the icon is drawn twice
	if _tex.has(col):
		c.draw_texture_rect(_tex[col], Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false)
		return
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(col, col.a * 0.75), Color(col, col.a * 0.3), Color(col, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	_tex[col] = t
	c.draw_texture_rect(t, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false)

func _draw_icon() -> void:
	# night sky
	_grad_rect(Rect2(0, 0, N, N * 0.62), Color(0.05, 0.04, 0.15), Color(0.2, 0.11, 0.36))
	_grad_rect(Rect2(0, N * 0.62, N, N * 0.38), Color(0.2, 0.11, 0.36), Color(0.36, 0.17, 0.42))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		var p := Vector2(rng.randf() * N, rng.randf() * N * 0.62)
		c.draw_circle(p, rng.randf_range(1.5, 4.5), Color(1, 1, 1, rng.randf_range(0.35, 0.95)))
	for s in [Vector2(120, 150), Vector2(330, 90), Vector2(560, 210)]:
		_sparkle(s, 18.0, Color(1, 0.95, 0.8))
	# moon behind the giant
	var moon := Vector2(735, 330)
	_glow(moon, 420, Color(0.85, 0.8, 1.0, 0.9))
	c.draw_circle(moon, 205, Color(1.0, 0.96, 0.84))
	c.draw_circle(moon + Vector2(-60, -40), 40, Color(0.93, 0.88, 0.76))
	c.draw_circle(moon + Vector2(55, 60), 28, Color(0.93, 0.88, 0.76))
	# the giant dream: silhouette, glowing eyes, golden nape core
	var g := Color(0.11, 0.06, 0.2)
	c.draw_circle(Vector2(760, 330), 120, g)
	c.draw_colored_polygon(PackedVector2Array([Vector2(560, 1024), Vector2(590, 560), Vector2(660, 450), Vector2(860, 450),
		Vector2(950, 560), Vector2(990, 1024)]), g)
	c.draw_colored_polygon(PackedVector2Array([Vector2(700, 440), Vector2(820, 440), Vector2(810, 480), Vector2(710, 480)]), g)
	for ex in [715.0, 805.0]:
		_glow(Vector2(ex, 320), 60, Color(1.0, 0.85, 0.3, 1.0), 10)
		c.draw_circle(Vector2(ex, 320), 19, Color(1.0, 0.9, 0.45))
	_glow(Vector2(900, 420), 46, Color(1.0, 0.75, 0.25, 1.0), 8)
	# city skyline and the dream lighthouse
	var city := Color(0.08, 0.05, 0.15)
	var x := -10.0
	rng.seed = 3
	while x < N:
		var w := rng.randf_range(60, 120)
		var h := rng.randf_range(120, 260)
		c.draw_rect(Rect2(x, N - h, w - 6, h), city)
		for wy in range(int(N - h + 20), int(N) - 10, 34):
			for wx in range(int(x + 12), int(x + w - 20), 26):
				if rng.randf() < 0.45:
					c.draw_rect(Rect2(wx, wy, 10, 14), Color(1.0, 0.82, 0.42, 0.9))
		x += w
	c.draw_colored_polygon(PackedVector2Array([Vector2(118, 1024), Vector2(138, 640), Vector2(178, 640), Vector2(198, 1024)]), Color(0.13, 0.08, 0.22))
	_glow(Vector2(158, 615), 70, Color(1.0, 0.9, 0.55, 1.0), 10)
	c.draw_circle(Vector2(158, 615), 20, Color(1.0, 0.95, 0.7))
	# moonlight thread the hero swings on
	c.draw_line(Vector2(600, 790), Vector2(1024, 250), Color(0.5, 0.95, 1.0, 0.25), 22, true)
	c.draw_line(Vector2(600, 790), Vector2(1024, 250), Color(0.75, 1.0, 1.0, 0.95), 7, true)
	# hero (same drawing as the story portrait) with a soft cyan rim glow
	_glow(Vector2(400, 640), 380, Color(0.45, 0.85, 1.0, 0.55))
	Portrait.draw(c, "xingyu", Vector2(400, 600), 4.4)
	_sparkle(Vector2(610, 470), 34.0, Color(1.0, 0.85, 0.35))
	# vignette for depth
	for i in 10:
		var a := 0.035
		var m := i * 10.0
		c.draw_rect(Rect2(m, m, N - m * 2, N - m * 2), Color(0, 0, 0, a), false, 20.0)

func _sparkle(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * i / 8.0
		var rr := r if i % 2 == 0 else r * 0.22
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
	_glow(p, r * 1.6, Color(col, 0.8), 6)
	c.draw_colored_polygon(pts, col)
