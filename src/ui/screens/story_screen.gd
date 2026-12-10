extends Control
## Story scene player: drawn backdrop, both sides' portraits, typewriter dialogue.
## params: {chapter: int, part: "pre"|"post", hero: String}
## pre → the chapter's battle; post → back to the chapter list.

const UI = preload("res://src/ui/ui.gd")
const Story = preload("res://src/story/story_data.gd")
const Portrait = preload("res://src/story/portrait.gd")

const OURS := ["xingyu", "tieyan", "xiaoling"]
const CPS := 32.0              # typewriter speed, characters per second

var params: Dictionary = {}
var lines: Array = []
var idx := -1
var bg := "city"
var left_id := ""
var right_id := ""
var speaker := ""
var shown := 0.0
var _t := 0.0
var _stars: Array = []
var _name: Label
var _text: Label
var _narr: Label
var _skip: Button
var _done := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var ch: Dictionary = Story.CHAPTERS[int(params.get("chapter", 0))]
	lines = ch[String(params.get("part", "pre"))]
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for i in 120:
		_stars.append([Vector2(r.randf(), r.randf() * 0.7), r.randf_range(0.6, 2.0), r.randf() * TAU])
	var au = get_node_or_null("/root/Audio")
	if au != null:
		au.music("office")
	_name = UI.label("", 22, UI.C_GOLD)
	add_child(_name)
	_text = UI.wrap_label("", 21, UI.C_TEXT)
	add_child(_text)
	_narr = UI.wrap_label("", 23, Color(0.9, 0.88, 1.0))
	_narr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_narr)
	_skip = UI.button("跳過 →", _finish, 18, Color("3a2f5a"))
	add_child(_skip)
	_layout()
	resized.connect(_layout)
	_next()

func _layout() -> void:
	var S := size
	var sb: float = Platform.safe["bottom"]
	var bh := 150.0 if S.x > S.y else 176.0
	var box := Rect2(16, S.y - bh - 16 - sb, S.x - 32, bh)
	_name.position = box.position + Vector2(24, -17)
	_text.position = box.position + Vector2(22, 26)
	_text.size = Vector2(box.size.x - 44, box.size.y - 36)
	_narr.position = Vector2(30, S.y * 0.38)
	_narr.size = Vector2(S.x - 60, 120)
	_skip.position = Vector2(S.x - 150 - Platform.safe["right"], 14 + Platform.safe["top"])
	_skip.size = Vector2(136, 44)

func _box_rect() -> Rect2:
	var S := size
	var bh := 150.0 if S.x > S.y else 176.0
	return Rect2(16, S.y - bh - 16 - Platform.safe["bottom"], S.x - 32, bh)

func _next() -> void:
	while true:
		idx += 1
		if idx >= lines.size():
			_finish()
			return
		var ln: Array = lines[idx]
		if String(ln[0]) == "@bg":
			if idx > 0:
				left_id = ""
				right_id = ""
			bg = String(ln[1])
			continue
		break
	var ln2: Array = lines[idx]
	speaker = String(ln2[0])
	if speaker != "":
		if speaker in OURS:
			left_id = speaker
		else:
			right_id = speaker
	shown = 0.0
	var narr := speaker == ""
	_narr.visible = narr
	_text.visible = not narr
	_name.visible = not narr
	if narr:
		_narr.text = ln2[1]
		_narr.visible_characters = 0
	else:
		_text.text = ln2[1]
		_text.visible_characters = 0
		_name.text = Story.CAST[speaker]["name"]
		_name.add_theme_color_override("font_color", Story.CAST[speaker]["col"])

func _current_label() -> Label:
	return _narr if speaker == "" else _text

func _advance() -> void:
	if _done:
		return
	var lab := _current_label()
	if lab.visible_characters >= 0 and lab.visible_characters < lab.text.length():
		lab.visible_characters = -1
		shown = 9999.0
		return
	_next()

func _finish() -> void:
	if _done:
		return
	_done = true
	var ch := int(params.get("chapter", 0))
	if String(params.get("part", "pre")) == "pre":
		Game.main.show_screen("proto3d", {"chapter": ch, "hero": String(params.get("hero", "xingyu"))})
	else:
		Game.main.show_screen("chapters", {"just": ch})

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		_advance()
		accept_event()

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
		_advance()
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	_t += dt
	if not _done and idx < lines.size():
		shown += dt * CPS
		var lab := _current_label()
		if lab.visible_characters >= 0:
			lab.visible_characters = mini(int(shown), lab.text.length())
			if lab.visible_characters >= lab.text.length():
				lab.visible_characters = -1
	queue_redraw()

# ------------------------------------------------------------------ drawing

const SKY := {
	"city": [Color(0.04, 0.03, 0.1), Color(0.16, 0.1, 0.26)],
	"tower": [Color(0.03, 0.03, 0.09), Color(0.12, 0.1, 0.24)],
	"dream": [Color(0.1, 0.05, 0.2), Color(0.32, 0.18, 0.4)],
	"night": [Color(0.01, 0.01, 0.04), Color(0.08, 0.05, 0.16)],
	"dawn": [Color(0.22, 0.2, 0.42), Color(1.0, 0.62, 0.42)],
}

func _draw() -> void:
	var S := size
	var sk: Array = SKY.get(bg, SKY["city"])
	var steps := 24
	for i in steps:
		var y0 := S.y * i / steps
		draw_rect(Rect2(0, y0, S.x, S.y / steps + 1), (sk[0] as Color).lerp(sk[1], float(i) / steps))
	if bg != "dawn":
		for st in _stars:
			var a: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(_t * 1.3 + float(st[2])))
			draw_circle(Vector2(st[0].x * S.x, st[0].y * S.y), st[1], Color(1, 1, 1, a * (0.5 if bg == "dream" else 0.9)))
	match bg:
		"city":
			draw_circle(Vector2(S.x * 0.8, S.y * 0.16), 40, Color(1.0, 0.96, 0.82))
			_skyline(S, S.y * 0.62, Color(0.07, 0.05, 0.14))
		"tower":
			var tx := S.x * 0.5
			var ty := S.y * 0.62
			var beam := PackedVector2Array([Vector2(tx, ty - S.y * 0.42), Vector2(tx + S.x * 0.9, ty - S.y * 0.62 + sin(_t * 0.5) * 60), Vector2(tx + S.x * 0.9, ty - S.y * 0.36 + sin(_t * 0.5) * 60)])
			draw_colored_polygon(beam, Color(1.0, 0.92, 0.6, 0.12))
			draw_colored_polygon(PackedVector2Array([Vector2(tx - 34, ty), Vector2(tx - 20, ty - S.y * 0.4), Vector2(tx + 20, ty - S.y * 0.4), Vector2(tx + 34, ty)]), Color(0.1, 0.08, 0.18))
			draw_circle(Vector2(tx, ty - S.y * 0.42), 16, Color(1.0, 0.92, 0.6))
			_skyline(S, ty, Color(0.06, 0.05, 0.13))
		"dream":
			for i in 7:
				var p := Vector2(S.x * (0.12 + 0.13 * i), S.y * (0.3 + 0.12 * sin(_t * 0.6 + i)))
				draw_circle(p, 30 + 16 * sin(_t + i * 1.7), Color(0.8, 0.6, 1.0, 0.08))
		"night":
			# a giant crowned shadow on the horizon
			var gx := S.x * 0.66
			var gy := S.y * 0.64
			draw_colored_polygon(PackedVector2Array([Vector2(gx - 110, gy), Vector2(gx - 70, gy - 230), Vector2(gx + 70, gy - 230), Vector2(gx + 110, gy)]), Color(0.04, 0.03, 0.08))
			draw_circle(Vector2(gx, gy - 270), 50, Color(0.04, 0.03, 0.08))
			draw_colored_polygon(PackedVector2Array([Vector2(gx - 40, gy - 310), Vector2(gx - 40, gy - 345), Vector2(gx - 15, gy - 325), Vector2(gx, gy - 355), Vector2(gx + 15, gy - 325), Vector2(gx + 40, gy - 345), Vector2(gx + 40, gy - 310)]), Color(0.35, 0.28, 0.12))
			for sx in [-1.0, 1.0]:
				draw_circle(Vector2(gx + sx * 18, gy - 272), 5, Color(0.8, 0.65, 1.0, 0.6 + 0.4 * sin(_t * 2.0)))
			draw_rect(Rect2(0, gy, S.x, S.y - gy), Color(0.02, 0.02, 0.05))
		"dawn":
			var sy := S.y * 0.6
			draw_circle(Vector2(S.x * 0.5, sy + 10), 90, Color(1.0, 0.85, 0.5, 0.95))
			draw_rect(Rect2(0, sy, S.x, S.y - sy), Color(0.2, 0.16, 0.3))
			_skyline_half(S, sy, Color(0.12, 0.08, 0.2), true)
			_skyline_half(S, sy, Color(0.1, 0.08, 0.22), false)
	# portraits stand on the dialogue box
	var box := _box_rect()
	var k := clampf(minf(S.y * 0.0021, S.x * 0.0024), 0.6, 1.25)
	var base_y := box.position.y - 132.0 * k
	if left_id != "":
		Portrait.draw(self, left_id, Vector2(S.x * (0.22 if S.x > S.y else 0.26), base_y), k, 0.0 if speaker == left_id else 0.7, _t)
	if right_id != "":
		Portrait.draw(self, right_id, Vector2(S.x * (0.78 if S.x > S.y else 0.74), base_y), k, 0.0 if speaker == right_id else 0.7, _t + 1.3)
	if speaker == "":
		draw_rect(Rect2(0, 0, S.x, S.y), Color(0, 0, 0, 0.35))
	else:
		var col: Color = Story.CAST[speaker]["col"]
		draw_rect(box, Color(0.05, 0.04, 0.12, 0.92))
		draw_rect(box, col, false, 3.0)
		# name plate sitting on the box's top edge
		var nw := _name.get_minimum_size().x + 28.0
		var plate := Rect2(box.position + Vector2(10, -20), Vector2(nw, 34))
		draw_rect(plate, Color(0.08, 0.06, 0.16))
		draw_rect(plate, col, false, 2.0)
	# "tap to continue" blink
	var lab := _current_label()
	if lab.visible_characters < 0 and int(_t * 2.0) % 2 == 0:
		var hp := Vector2(box.end.x - 30, box.end.y - 22) if speaker != "" else Vector2(S.x * 0.5, S.y * 0.62)
		draw_colored_polygon(PackedVector2Array([hp + Vector2(-8, -6), hp + Vector2(8, -6), hp + Vector2(0, 4)]), Color(1, 1, 1, 0.8))

func _skyline(S: Vector2, y: float, col: Color) -> void:
	var x := 0.0
	var i := 0
	while x < S.x:
		var w := 40.0 + float((i * 37) % 50)
		var h := 50.0 + float((i * 53) % 120)
		draw_rect(Rect2(x, y - h, w - 4, h), col)
		for wy in range(int(y - h + 10), int(y - 10), 18):
			for wx in range(int(x + 6), int(x + w - 12), 14):
				if (wx * 7 + wy * 3 + i) % 5 < 2:
					draw_rect(Rect2(wx, wy, 5, 7), Color(1.0, 0.82, 0.45, 0.7))
		x += w
		i += 1
	draw_rect(Rect2(0, y, S.x, S.y - y), col.darkened(0.3))

func _skyline_half(S: Vector2, y: float, col: Color, left: bool) -> void:
	var x0 := 0.0 if left else S.x * 0.62
	var x1 := S.x * 0.38 if left else S.x
	var x := x0
	var i := 0
	while x < x1:
		var w := 34.0 + float((i * 29) % 40)
		var h := 30.0 + float((i * 41) % 90)
		draw_rect(Rect2(x, y - h, w - 4, h), col)
		x += w
		i += 1
