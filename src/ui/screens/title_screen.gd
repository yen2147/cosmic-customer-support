extends Control
## Title screen: start the night, watch the demo, spend dream crystals, settings.

const UI = preload("res://src/ui/ui.gd")
const DreamWorld = preload("res://src/proto3d/world3d.gd")
const Story = preload("res://src/story/story_data.gd")

var params: Dictionary = {}
var _stars: Array = []
var _t := 0.0
var _box: VBoxContainer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var au = get_node_or_null("/root/Audio")
	if au != null:
		au.music("office")
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in 140:
		_stars.append([Vector2(r.randf(), r.randf() * 0.75), r.randf_range(0.6, 2.2), r.randf() * TAU])
	rebuild()

func rebuild() -> void:
	if _box != null:
		_box.get_parent().queue_free()
	var cc := CenterContainer.new()
	UI.full_rect(cc)
	add_child(cc)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	cc.add_child(_box)
	_box.add_child(UI.label("夢境守望者", 64, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_box.add_child(UI.label("巨 夢 來 襲", 30, Color(0.85, 0.8, 1.0), HORIZONTAL_ALIGNMENT_CENTER))
	_box.add_child(UI.label("眠城與夜岸，兩個世界都只想迎來天亮", 18, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var cfg := ConfigFile.new()
	cfg.load(DreamWorld.BEST_PATH)
	var best := int(cfg.get_value("dream3d", "best", 0))
	_box.add_child(UI.label(("最佳分數 %d · " % best if best > 0 else "") + "夢晶 %d" % DreamWorld.crystals(), 18, Color(0.75, 0.75, 0.9), HORIZONTAL_ALIGNMENT_CENTER))
	_box.add_child(UI.spacer(10))
	for b in [
		["故事模式", func(): Game.main.show_screen("chapters", {}), Color("2f6f5a")],
		["自由守夜", _free, Color("3f5f7a")],
		["看示範教學", func(): _go({"demo": true}), Color("6a4a8f")],
		["永久強化", _upgrades, Color("4a3a6a")],
		["設定", func(): Game.main.open_settings(), Color("3a2f5a")],
	]:
		var bt := UI.button(b[0], b[1], 26, b[2])
		bt.custom_minimum_size = Vector2(320, 52)
		bt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_box.add_child(bt)
	if Platform.is_desktop and not Platform.is_web:
		var q := UI.button("離開", func(): get_tree().quit(), 20)
		q.custom_minimum_size = Vector2(320, 46)
		q.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_box.add_child(q)

## Free mode: the classic five waves; pick a hero once more than one is unlocked.
func _free() -> void:
	if Story.unlocked_heroes().size() > 1:
		Game.main.show_screen("chapters", {"free": true})
	else:
		_go({})

func _go(p: Dictionary) -> void:
	Game.main.show_screen("proto3d", p)

## Spend dream crystals (earned by clearing waves and breaking the boss) on permanent boosts.
func _upgrades() -> void:
	var ov := Control.new()
	UI.full_rect(ov)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	Game.main.overlay_layer.add_child(ov)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.82)
	UI.full_rect(dim)
	ov.add_child(dim)
	var cc := CenterContainer.new()
	UI.full_rect(cc)
	ov.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	cc.add_child(vb)
	vb.add_child(UI.label("永久強化", 38, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UI.label("夢晶 %d（每過一波 +1、斷臂 +3、淨化永夜之王 +5、天亮 +5）" % DreamWorld.crystals(), 18, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	for id in DreamWorld.UPGRADES.keys():
		var c: int = DreamWorld.up_cost(id)
		var lab := "%s（Lv%d/%d · %s）" % [DreamWorld.UPGRADES[id]["name"], DreamWorld.up_level(id), int(DreamWorld.UPGRADES[id]["max"]), "已滿" if c < 0 else "%d 夢晶" % c]
		var bt := UI.button(lab, func():
			if DreamWorld.buy_upgrade(id):
				Audio.sfx("buff")
			ov.queue_free()
			_upgrades()
			rebuild(), 22, Color("4a3a6a") if c >= 0 and DreamWorld.crystals() >= c else Color("2a2438"))
		bt.custom_minimum_size = Vector2(420, 54)
		bt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(bt)
	var back := UI.button("返回", func(): ov.queue_free(), 22, Color("2f6f5a"))
	back.custom_minimum_size = Vector2(420, 50)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(back)

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

func _draw() -> void:
	var S := size
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.04, 0.03, 0.1))
	for i in 12:
		var y := S.y * (0.45 + i * 0.05)
		draw_rect(Rect2(0, y, S.x, S.y * 0.05 + 1), Color(0.08 + i * 0.012, 0.05 + i * 0.006, 0.16 + i * 0.01))
	for st in _stars:
		var a: float = 0.5 + 0.5 * sin(_t * 1.5 + float(st[2]))
		draw_circle(Vector2(st[0].x * S.x, st[0].y * S.y), float(st[1]), Color(1, 1, 1, 0.25 + 0.6 * a))
	draw_circle(Vector2(S.x * 0.8, S.y * 0.16), minf(S.x, S.y) * 0.07, Color(1.0, 0.95, 0.85))
	# city skyline and a giant silhouette walking past
	var base := S.y * 0.86
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var x := 0.0
	while x < S.x:
		var w := r.randf_range(30.0, 70.0)
		var h := r.randf_range(40.0, 140.0)
		draw_rect(Rect2(x, base - h, w - 4, h), Color(0.07, 0.05, 0.14))
		for wy in range(int(h / 18.0) - 1):
			for wx in range(int(w / 16.0)):
				if r.randf() < 0.35:
					draw_rect(Rect2(x + 5 + wx * 14, base - h + 8 + wy * 18, 6, 8), Color(1.0, 0.85, 0.5, 0.7))
		x += w
	var gx := fmod(_t * 18.0 + S.x * 0.35, S.x + 300.0) - 150.0
	var gh := S.y * 0.42
	var col := Color(0.12, 0.08, 0.22)
	var bob := sin(_t * 2.4) * 4.0
	draw_circle(Vector2(gx, base - gh + bob), gh * 0.09, col)
	draw_rect(Rect2(gx - gh * 0.13, base - gh * 0.9 + bob, gh * 0.26, gh * 0.4), col)
	draw_rect(Rect2(gx - gh * 0.1, base - gh * 0.5, gh * 0.08, gh * 0.5), col)
	draw_rect(Rect2(gx + gh * 0.02, base - gh * 0.5, gh * 0.08, gh * 0.5), col)
	draw_circle(Vector2(gx - gh * 0.06, base - gh + bob - gh * 0.01), gh * 0.015, Color(1.0, 0.85, 0.3))
	draw_circle(Vector2(gx + gh * 0.03, base - gh + bob - gh * 0.01), gh * 0.015, Color(1.0, 0.85, 0.3))
	draw_rect(Rect2(0, base, S.x, S.y - base), Color(0.05, 0.04, 0.1))
