extends Control
## Story mode hub: chapter list (locked / playable / cleared), hero choice, character archive.
## params: {just: int} after a chapter's ending; {free: true} to pick a hero for free mode.

const UI = preload("res://src/ui/ui.gd")
const Story = preload("res://src/story/story_data.gd")
const Portrait = preload("res://src/story/portrait.gd")

var params: Dictionary = {}
var _root: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var au = get_node_or_null("/root/Audio")
	if au != null:
		au.music("office")
	rebuild()
	if params.get("free", false):
		pick_hero(-1)

func rebuild() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	UI.full_rect(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.03, 0.1)
	UI.full_rect(bg)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var sc := ScrollContainer.new()
	UI.full_rect(sc)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(sc)
	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	cc.add_child(vb)
	var w := minf(560.0, Platform.logical_size().x - 32.0)
	vb.add_child(UI.spacer(10 + int(Platform.safe["top"])))
	vb.add_child(UI.label("故事模式", 40, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var cl := Story.cleared()
	var note := "眠城與夜岸——沒有誰是壞人，大家都只想拯救自己的世界。"
	if cl >= Story.CHAPTERS.size():
		note = "全部章節通關！感謝你守護了兩個世界。"
	var nl := UI.wrap_label(note, 17, Color(0.8, 0.78, 0.95))
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.custom_minimum_size = Vector2(w, 0)
	vb.add_child(nl)
	vb.add_child(UI.spacer(4))
	for i in Story.CHAPTERS.size():
		var ch: Dictionary = Story.CHAPTERS[i]
		var open := i <= cl
		var done := i < cl
		var hero_txt := ("主角：%s" % Story.CAST[ch["hero"]]["name"]) if String(ch["hero"]) != "" else "主角：自選"
		var state := "★ 已通關" if done else ("可挑戰" if open else "未解鎖")
		var lab := "%s\n%s · %s · %s" % [ch["title"], ch["sub"], hero_txt, state] if open else "%s\n通關上一章後解鎖" % ch["title"]
		var col := Color("2f6f5a") if done else (Color("6a4a8f") if open else Color("2a2438"))
		var b := UI.button(lab, _play.bind(i), 20, col)
		b.custom_minimum_size = Vector2(w, 76)
		b.disabled = not open
		if i == cl and open:
			b.add_theme_color_override("font_color", UI.C_GOLD)
		vb.add_child(b)
	vb.add_child(UI.spacer(6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var arc := UI.button("人物檔案", show_archive, 20, Color("4a3a6a"))
	arc.custom_minimum_size = Vector2((w - 10) * 0.5, 52)
	row.add_child(arc)
	var back := UI.button("回到標題", func(): Game.main.show_screen("title", {}), 20, Color("3a2f5a"))
	back.custom_minimum_size = Vector2((w - 10) * 0.5, 52)
	row.add_child(back)
	vb.add_child(row)
	vb.add_child(UI.spacer(16 + int(Platform.safe["bottom"])))

func _play(i: int) -> void:
	var ch: Dictionary = Story.CHAPTERS[i]
	if String(ch["hero"]) != "":
		_go_story(i, String(ch["hero"]))
	else:
		pick_hero(i)

func _go_story(i: int, hero: String) -> void:
	Game.main.show_screen("story", {"chapter": i, "part": "pre", "hero": hero})

func _overlay() -> Array:
	var ov := Control.new()
	UI.full_rect(ov)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	Game.main.overlay_layer.add_child(ov)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.985)
	UI.full_rect(dim)
	ov.add_child(dim)
	var sc := ScrollContainer.new()
	UI.full_rect(sc)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ov.add_child(sc)
	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	cc.add_child(vb)
	vb.add_child(UI.spacer(10 + int(Platform.safe["top"])))
	return [ov, vb]

## chapter -1 = free mode (endless night with the classic five waves).
func pick_hero(chapter: int) -> void:
	var o := _overlay()
	var ov: Control = o[0]
	var vb: VBoxContainer = o[1]
	var w := minf(560.0, Platform.logical_size().x - 32.0)
	vb.add_child(UI.label("選擇守夜人", 34, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var unlocked := Story.unlocked_heroes()
	for id in Story.HEROES.keys():
		var hs: Dictionary = Story.HEROES[id]
		var hrow := HBoxContainer.new()
		hrow.add_theme_constant_override("separation", 8)
		var pic := _portrait_box(id, 132.0, id in unlocked)
		hrow.add_child(pic)
		var ok: bool = id in unlocked
		var txt := "%s\n%s" % [Story.CAST[id]["name"], hs["tag"]] if ok else "%s\n在故事模式裡帶領過一章後解鎖" % Story.CAST[id]["name"]
		var hid: String = id
		var b := UI.button(txt, func():
			ov.queue_free()
			if chapter < 0:
				Game.main.show_screen("proto3d", {"hero": hid})
			else:
				_go_story(chapter, hid), 19, Color("4a3a6a") if ok else Color("2a2438"))
		b.custom_minimum_size = Vector2(w - 140, 132)
		b.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		b.disabled = not ok
		hrow.add_child(b)
		vb.add_child(hrow)
	var back := UI.button("返回", func():
		ov.queue_free()
		if chapter < 0 and params.get("free", false):
			Game.main.show_screen("title", {}), 20, Color("3a2f5a"))
	back.custom_minimum_size = Vector2(w, 50)
	vb.add_child(back)

func show_archive() -> void:
	var o := _overlay()
	var ov: Control = o[0]
	var vb: VBoxContainer = o[1]
	var w := minf(600.0, Platform.logical_size().x - 32.0)
	vb.add_child(UI.label("人物檔案", 34, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var open := Story.unlocked_cast()
	var last_side := ""
	for id in ["xingyu", "tieyan", "xiaoling", "xi", "king", "sheep", "clock"]:
		var m: Dictionary = Story.CAST[id]
		var side: String = String(m["side"]).split(" · ")[0]
		if side != last_side:
			last_side = side
			vb.add_child(UI.label("── %s ──" % side, 20, Color(0.75, 0.72, 0.95), HORIZONTAL_ALIGNMENT_CENTER))
		var ok: bool = id in open
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(_portrait_box(id, 96.0, ok))
		var col := VBoxContainer.new()
		col.add_child(UI.label(String(m["name"]) if ok else "？？？", 21, m["col"] if ok else UI.C_DIM))
		col.add_child(UI.label(String(m["side"]) if ok else "", 15, UI.C_DIM))
		var bio := UI.wrap_label(String(m["bio"]) if ok else "繼續故事來解開這份檔案。", 16, UI.C_TEXT)
		bio.custom_minimum_size = Vector2(w - 110, 0)
		col.add_child(bio)
		row.add_child(col)
		vb.add_child(row)
	var back := UI.button("返回", func(): ov.queue_free(), 20, Color("2f6f5a"))
	back.custom_minimum_size = Vector2(w, 50)
	vb.add_child(back)
	vb.add_child(UI.spacer(16 + int(Platform.safe["bottom"])))

func _portrait_box(id: String, sz: float, shown: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.1, 0.08, 0.2))
		if shown:
			Portrait.draw(c, id, Vector2(sz * 0.5, sz * 0.42), sz / 190.0)
		else:
			c.draw_circle(Vector2(sz * 0.5, sz * 0.42), sz * 0.22, Color(0.2, 0.18, 0.3))
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Story.CAST[id]["col"] if shown else Color(0.25, 0.22, 0.35), false, 2.0))
	return c
