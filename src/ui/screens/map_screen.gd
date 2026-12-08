extends "res://src/ui/screens/screen_base.gd"

const Story = preload("res://src/data/story.gd")
const ROW_H := 112.0

var _map_canvas: Control
var _scroll: ScrollContainer
var _avail: Array = []
var _t := 0.0
var _node_buttons := {}

func build() -> void:
	Audio.music("office")
	var r: Dictionary = Game.run.data
	_avail = Game.run.available_nodes()
	var vb := content_root(8)
	vb.add_child(top_bar())
	var title_row := HBoxContainer.new()
	var title := UI.label(Loc.t("map_title") + "  ·  " + ("Chapter 1: The Cracked Light" if Loc.lang == "en" else "第一章：裂光之夜"), 24, UI.C_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	vb.add_child(title_row)
	# Always-visible goal so the player knows why they're climbing.
	var goal := UI.panel(Color(0.2, 0.08, 0.14, 0.9), 3)
	var ghb := HBoxContainer.new()
	ghb.add_theme_constant_override("separation", 10)
	goal.add_child(ghb)
	ghb.add_child(UI.icon("n_boss", 2.2))
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 2)
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows_total: int = r["map"]["rows"]
	var en := Loc.lang == "en"
	gv.add_child(UI.wrap_label("GOAL: hold every night until dawn and beat the boss (night %d / %d)" % [mini(int(r["floor"]) + 1, rows_total + 1), rows_total + 1] if en else "目標：撐到天亮，打倒永夜之王（第 %d / %d 夜）" % [mini(int(r["floor"]) + 1, rows_total + 1), rows_total + 1], 18, UI.C_GOLD))
	gv.add_child(UI.wrap_label("Tap a glowing icon to move. Red X = nightmare raid, ? = dream encounter, cup = rest." if en else "點「發光」的圖示前進。紅叉＝巨夢來襲　？＝夢中奇遇　茶杯＝休息", 16, UI.C_TEXT))
	ghb.add_child(gv)
	vb.add_child(goal)

	var body: Container = HBoxContainer.new() if Platform.landscape else VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	vb.add_child(body)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var sp := UI.panel(Color(0.08, 0.06, 0.14, 0.82), 3)
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.add_child(_scroll)
	body.add_child(sp)

	_map_canvas = Control.new()
	_map_canvas.custom_minimum_size = Vector2(0, (r["map"]["rows"]) * ROW_H + 80)
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.draw.connect(_draw_paths)
	_scroll.add_child(_map_canvas)
	_map_canvas.resized.connect(_layout_nodes)

	var legend_box: Container = VBoxContainer.new() if Platform.landscape else HFlowContainer.new()
	if Platform.landscape:
		legend_box.custom_minimum_size = Vector2(260, 0)
	legend_box.add_theme_constant_override("separation", 6)
	for t in ["battle", "elite", "event", "shop", "rest", "special", "boss"]:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		hb.add_child(UI.icon(UI.node_icon(t), 2.5))
		hb.add_child(UI.label(Loc.t(t), 17, UI.C_TEXT))
		legend_box.add_child(hb)
	if Platform.landscape:
		legend_box.add_child(UI.spacer(12))
		legend_box.add_child(UI.wrap_label(("Dream Zero clues found: %d" % int(Game.meta["clues"])) if Loc.lang == "en" else ("第零號夢線索：%d" % int(Game.meta["clues"])), 16, UI.C_GLITCH))
		legend_box.add_child(UI.wrap_label("Seed %d" % int(r["seed"]), 14, Color("5a5478")))
	body.add_child(legend_box)

	for key in r["map"]["nodes"].keys():
		var n: Dictionary = r["map"]["nodes"][key]
		var b := TextureButton.new()
		b.texture_normal = PixelArt.tex(UI.node_icon(n["type"]))
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sz := 100.0 if n["type"] == "boss" else 72.0
		b.custom_minimum_size = Vector2(sz, sz)
		b.size = Vector2(sz, sz)
		b.pivot_offset = b.size / 2.0
		var k: String = key
		var avail: bool = key in _avail
		b.disabled = not avail
		if not avail:
			var visited := _is_visited(key)
			b.modulate = Color(1, 1, 1, 0.9) if visited else Color(0.55, 0.52, 0.65, 0.75)
		b.pressed.connect(func(): _choose(k))
		b.tooltip_text = Loc.t(n["type"])
		_map_canvas.add_child(b)
		_node_buttons[key] = b
	_layout_nodes.call_deferred()
	_scroll_to_current.call_deferred()
	if params.get("story", "") != "":
		var story_id: String = params["story"]
		params.erase("story")
		Overlays.dialogue(overlay_parent(), Story.SCENES[story_id], func(): pass)

func _is_visited(key: String) -> bool:
	return key in Game.run.data.get("path", [])

func _node_pos(n: Dictionary) -> Vector2:
	var w := _map_canvas.size.x
	var lanes := 4
	var lane_w := minf(170.0, (w - 40.0) / lanes)
	var x0 := w / 2.0 - lane_w * (lanes - 1) / 2.0
	var rows: int = Game.run.data["map"]["rows"]
	var y := 50.0 + (rows - 1 - int(n["row"])) * ROW_H
	var jitter := float((int(n["row"]) * 7 + int(n["col"]) * 13) % 5 - 2) * 6.0
	return Vector2(x0 + int(n["col"]) * lane_w + jitter, y)

func _layout_nodes() -> void:
	var nodes: Dictionary = Game.run.data["map"]["nodes"]
	for key in _node_buttons.keys():
		var b: TextureButton = _node_buttons[key]
		b.position = _node_pos(nodes[key]) - b.size / 2.0
	_map_canvas.queue_redraw()

func _draw_paths() -> void:
	var nodes: Dictionary = Game.run.data["map"]["nodes"]
	var pos: String = Game.run.data["pos"]
	for key in nodes.keys():
		var n: Dictionary = nodes[key]
		var a := _node_pos(n)
		for c in n["next"]:
			var k2 := "%d:%d" % [int(n["row"]) + 1, int(c)]
			if not nodes.has(k2):
				continue
			var b := _node_pos(nodes[k2])
			var active: bool = key == pos and k2 in _avail
			var walked: bool = key in Game.run.data.get("path", []) and k2 in Game.run.data.get("path", [])
			var col := UI.C_ACCENT if active else (UI.C_GOLD if walked else Color(0.6, 0.55, 0.8, 0.35))
			var dist := a.distance_to(b)
			var steps := int(dist / 12.0)
			for i in range(2, steps - 1):
				var p := a.lerp(b, float(i) / steps)
				_map_canvas.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), col)
	if pos != "" and nodes.has(pos):
		var cp := _node_pos(nodes[pos])
		_map_canvas.draw_rect(Rect2(cp - Vector2(38, 38), Vector2(76, 76)), Color(0.37, 0.89, 1.0, 0.25))
		var pl: Texture2D = PixelArt.tex("player")
		_map_canvas.draw_texture_rect(pl, Rect2(cp + Vector2(30, -40), Vector2(PixelArt.size_of("player")) * 1.6), false)

func _scroll_to_current() -> void:
	# Wait for layout so the ScrollContainer knows its size and scroll range.
	await get_tree().process_frame
	await get_tree().process_frame
	if _scroll == null or not is_instance_valid(_scroll) or Game.run == null:
		return
	var rows: int = Game.run.data["map"]["rows"]
	var cur_row := 0 if Game.run.data["pos"] == "" else int(Game.run.data["pos"].split(":")[0]) + 1
	var y := 50.0 + (rows - 1 - cur_row) * ROW_H
	_scroll.scroll_vertical = int(maxf(0.0, y - _scroll.size.y * 0.6))

func _process(delta: float) -> void:
	_t += delta
	for key in _avail:
		if _node_buttons.has(key):
			var b: TextureButton = _node_buttons[key]
			var s := 1.0 + sin(_t * 5.0) * 0.08
			b.scale = Vector2(s, s)

func _choose(key: String) -> void:
	Audio.sfx("stamp")
	set_process(false)
	var b: TextureButton = _node_buttons[key]
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(1.4, 1.4), 0.12)
	tw.tween_callback(func(): Game.enter_node(key))
