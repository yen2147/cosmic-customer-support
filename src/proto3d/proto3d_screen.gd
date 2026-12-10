extends Control
## Screen hosting the 3D prototype: SubViewport with the world, HUD on top, and all input
## (mouse-look with pointer lock, keyboard, or touch joystick + buttons).

const UI = preload("res://src/ui/ui.gd")
const DreamWorld = preload("res://src/proto3d/world3d.gd")
const Hud3D = preload("res://src/proto3d/hud3d.gd")

const MOUSE_SENS := 0.0028
const TOUCH_SENS := 0.0065

var params: Dictionary = {}
var world
var hud
var viewport: SubViewport
var overlay: Control = null
var captured := false
var touch_mode := false
var joy_id := -1
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO
var look_ids := {}            # touch index -> last position
var btn_touch := {}           # touch index -> button id
var btn_down := {}            # button id -> bool
var _drag_look := false
var _press_pos := Vector2.ZERO
var _end_shown := false
var _end_t := 0.0
var low_quality := false
var _lock_init := false
var _fps_t := 0.0
var _fps_frames := 0
var view: TextureRect
var tier := 0                 # 0 high, 1 mid, 2 low
var _q_mode := "auto"         # auto | high | mid | low (settings)
var _q_grace := 2.0
var _q_good := 0
var _q_ups := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_mode = Platform.is_touch and (Platform.is_mobile or not Platform.is_desktop)
	if Platform.is_mobile:
		touch_mode = true
	var au = get_node_or_null("/root/Audio")
	if au != null:
		au.music("battle")
	low_quality = Platform.is_mobile or touch_mode   # phone budget (pixel cap, MSAA, particles)
	# The 3D view renders into an offscreen viewport sized to the screen's REAL pixels
	# (capped per quality tier), then is shown full-screen. Sizing it in logical UI units
	# made phones render at a quarter of their resolution.
	view = TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.full_rect(view)
	add_child(view)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.audio_listener_enable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	view.texture = viewport.get_texture()
	if low_quality:
		Engine.max_fps = 60
	world = DreamWorld.new()
	world.low_quality = low_quality
	world.chapter = int(params.get("chapter", -1))
	world.hero = String(params.get("hero", "xingyu"))
	viewport.add_child(world)
	_q_mode = str(Game.settings.get("quality", "auto"))
	_set_tier({"high": 0, "mid": 1, "low": 2}.get(_q_mode, 0))
	hud = Hud3D.new()
	hud.world = world
	hud.screen = self
	UI.full_rect(hud)
	add_child(hud)
	resized.connect(_on_resized)
	_on_resized()
	world.auto_draft = false
	if params.get("demo", false) or not DreamWorld.demo_seen():
		world.call_deferred("start_demo")

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Engine.max_fps = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func rebuild() -> void:
	_on_resized()

func _on_resized() -> void:
	_size_viewport()
	if world != null and world.camera != null:
		world.camera.keep_aspect = Camera3D.KEEP_WIDTH if size.x < size.y else Camera3D.KEEP_HEIGHT

# ------------------------------------------------------------------ per-frame input

func _process(dt: float) -> void:
	if world == null:
		return
	_auto_quality()
	var now_captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if captured and not now_captured and world.running and world.phase == "play":
		_pause()
	captured = now_captured
	var mv := Vector2.ZERO
	var gas := false
	var hook := false
	if touch_mode:
		mv = Vector2(joy_vec.x, -joy_vec.y)
		hook = btn_down.get("fly", false)
	if overlay == null:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			mv.y += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			mv.y -= 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			mv.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			mv.x += 1.0
		hook = hook or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_E)
		if not touch_mode and world.phase == "play":
			hook = hook or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	world.inp["move"] = mv.limit_length(1.0)
	world.inp["gas"] = gas
	world.inp["hook"] = hook
	world.magnet_deg = 7.0 if touch_mode else 4.5
	if touch_mode and not _lock_init and world.phase == "play" and world.demo == null:
		_lock_init = true
		world.set_lock(true)
	if world.phase == "draft" and overlay == null:
		_show_draft()
	if world.phase in ["won", "lost"]:
		_end_t += dt
		if _end_t > 2.2 and not _end_shown:
			_end_shown = true
			_show_end()

func _input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch_mode = true
		if overlay == null:
			_touch(event)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if overlay != null and world.phase == "play":
					_resume()
				elif world.phase == "draft":
					pass
				elif overlay == null:
					_pause()
				get_viewport().set_input_as_handled()
				return
			KEY_H:
				hud.show_help = not hud.show_help
			KEY_ENTER, KEY_KP_ENTER:
				if world.demo != null and overlay == null:
					world.end_demo()
			KEY_1, KEY_2, KEY_3, KEY_4:
				var k: int = event.physical_keycode - KEY_1
				if world.phase == "draft" and k < world.draft.size():
					_pick(world.draft[k])
					get_viewport().set_input_as_handled()
					return
		if overlay != null:
			return
		match event.physical_keycode:
			KEY_SHIFT:
				world.inp["dash"] = true
			KEY_F, KEY_TAB, KEY_Q:
				world.inp["lock"] = true
			KEY_J, KEY_K:
				world.inp["slash"] = true
		if event.physical_keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
		return
	if overlay != null:
		return
	if event is InputEventMouseButton:
		touch_mode = false
		if event.pressed:
			if not captured:
				if event.button_index == MOUSE_BUTTON_RIGHT:
					world.inp["dash"] = true
				_press_pos = event.position
				_drag_look = true
				return
			match event.button_index:
				MOUSE_BUTTON_RIGHT:
					world.inp["dash"] = true
				MOUSE_BUTTON_MIDDLE:
					world.inp["lock"] = true
		else:
			if not captured and _drag_look:
				_drag_look = false
				if event.position.distance_to(_press_pos) < 8.0 and world.phase == "play":
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion:
		if captured:
			world.add_look(event.relative.x * MOUSE_SENS, event.relative.y * MOUSE_SENS)
		elif _drag_look:
			world.add_look(event.relative.x * MOUSE_SENS * 1.4, event.relative.y * MOUSE_SENS * 1.4)

# ------------------------------------------------------------------ touch

func buttons() -> Array:
	var S := size
	var r: float = S.x - Platform.safe["right"]
	var b: float = S.y - Platform.safe["bottom"]
	var k := clampf(minf(S.x, S.y) / 560.0, 0.75, 1.3)
	return [
		{"id": "fly", "label": "按住 飛", "pos": Vector2(r - 105 * k, b - 110 * k), "r": 66.0 * k, "col": Color(0.4, 0.9, 1.0)},
		{"id": "dash", "label": "閃避", "pos": Vector2(r - 245 * k, b - 80 * k), "r": 54.0 * k, "col": Color(0.85, 0.6, 1.0)},
		{"id": "lock", "label": "鎖定開" if world != null and world.lock_cam else "鎖定關", "pos": Vector2(r - 62 * k, b - 245 * k), "r": 36.0 * k, "col": Color(1.0, 0.85, 0.35) if world != null and world.lock_cam else Color(0.7, 0.7, 0.8)},
		{"id": "skip", "label": "跳過示範", "pos": Vector2(r - 52, Platform.safe["top"] + 250.0), "r": 40.0 if world != null and world.demo != null else 0.0, "col": Color(1, 1, 1)},
		{"id": "pause", "label": "II", "pos": Vector2(r - 40, Platform.safe["top"] + 120.0), "r": 24.0, "col": Color(1, 1, 1)},
	]

func _button_at(p: Vector2) -> String:
	for b in buttons():
		if p.distance_to(b["pos"]) <= float(b["r"]) * 1.15:
			return b["id"]
	return ""

func _touch(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var idx: int = e.index
		if e.pressed:
			var bid := _button_at(e.position)
			if bid != "":
				btn_touch[idx] = bid
				btn_down[bid] = true
				match bid:
					"dash": world.inp["dash"] = true
					"lock": world.set_lock(not world.lock_cam)
					"skip":
						if world.demo != null:
							world.end_demo()
					"pause": _pause()
			elif e.position.x < size.x * 0.42 and joy_id < 0:
				joy_id = idx
				joy_origin = e.position
				joy_vec = Vector2.ZERO
			else:
				look_ids[idx] = e.position
		else:
			if btn_touch.has(idx):
				btn_down[btn_touch[idx]] = false
				btn_touch.erase(idx)
			if idx == joy_id:
				joy_id = -1
				joy_vec = Vector2.ZERO
			look_ids.erase(idx)
	elif e is InputEventScreenDrag:
		var idx2: int = e.index
		if idx2 == joy_id:
			joy_vec = ((e.position - joy_origin) / 62.0).limit_length(1.0)
		elif look_ids.has(idx2):
			var last: Vector2 = look_ids[idx2]
			var d: Vector2 = e.position - last
			look_ids[idx2] = e.position
			world.add_look(d.x * TOUCH_SENS, d.y * TOUCH_SENS)

# ------------------------------------------------------------------ overlays

func _panel(title: String, lines: Array, btns: Array) -> void:
	if overlay != null:
		overlay.queue_free()
	overlay = Control.new()
	UI.full_rect(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.72)
	UI.full_rect(dim)
	overlay.add_child(dim)
	var cc := CenterContainer.new()
	UI.full_rect(cc)
	overlay.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	cc.add_child(vb)
	vb.add_child(UI.label(title, 40, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	for l in lines:
		vb.add_child(UI.label(l, 20, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	for b in btns:
		var bt := UI.button(b[0], b[1], 24, b[2] if b.size() > 2 else Color("3a2f5a"))
		bt.custom_minimum_size = Vector2(300, 52)
		bt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(bt)

func _pause() -> void:
	if overlay != null or world.phase != "play":
		return
	world.running = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	captured = false
	btn_down.clear()
	btn_touch.clear()
	joy_id = -1
	joy_vec = Vector2.ZERO
	var have := []
	for id in world.perks.keys():
		have.append("%s Lv%d" % [world.Perks.LIST[id]["name"], world.perks[id]])
	_panel("暫停", ["夢境守望者", ("夢紋：" + "、".join(have)) if not have.is_empty() else "打完一波就能選夢紋"], [
		["繼續", _resume, Color("2f6f5a")],
		["跳過示範" if world.demo != null else "看示範教學", _demo_btn, Color("6a4a8f")],
		["重新開始", _restart],
		["回到標題", _to_title],
	])

## Between waves: pick one of the offered dream sigils.
func _show_draft() -> void:
	world.running = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	captured = false
	btn_down.clear()
	btn_touch.clear()
	joy_id = -1
	joy_vec = Vector2.ZERO
	if overlay != null:
		overlay.queue_free()
	overlay = Control.new()
	UI.full_rect(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.78)
	UI.full_rect(dim)
	overlay.add_child(dim)
	var cc := CenterContainer.new()
	UI.full_rect(cc)
	overlay.add_child(cc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	cc.add_child(vb)
	vb.add_child(UI.label("第 %d 波 完成！" % (world.wave + 1), 38, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	vb.add_child(UI.label("選一個夢紋，這一局都有效（夢晶 +1）", 20, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var narrow := size.x < 700
	var row: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	var i := 0
	for id in world.draft:
		i += 1
		var info: Dictionary = world.Perks.LIST[id]
		var lv: int = world.perk(id)
		var txt := "%s%s\n\n%s" % [info["name"], ("  Lv%d→%d" % [lv, lv + 1]) if lv > 0 else "", info["desc"]]
		if not touch_mode:
			txt = "[%d] " % i + txt
		var bt := UI.button(txt, _pick.bind(id), 21, (info["col"] as Color).darkened(0.62))
		bt.custom_minimum_size = Vector2(320, 96) if narrow else Vector2(250, 190)
		bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(bt)
	if not world.perks.is_empty():
		var have := []
		for id in world.perks.keys():
			have.append("%s Lv%d" % [world.Perks.LIST[id]["name"], world.perks[id]])
		vb.add_child(UI.label("已擁有：" + "、".join(have), 16, Color(0.75, 0.75, 0.9), HORIZONTAL_ALIGNMENT_CENTER))

func _pick(id: String) -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null
	world.pick_perk(id)
	world.running = true
	if not touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _demo_btn() -> void:
	if world.demo != null:
		world.end_demo()
		_resume()
	else:
		Engine.time_scale = 1.0
		if Game.main != null:
			Game.main.show_screen("proto3d", {"demo": true})

func _resume() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null
	world.running = true
	if not touch_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Watches real frame rate for the first ~20 s and lowers the 3D resolution if it is slow.
## Quality tiers. Pixel caps keep phones (3x screens) from rendering 3+ megapixels.
## [max megapixels desktop, max megapixels phone, MSAA desktop, MSAA phone, shadows, glow]
const TIERS := [
	[4.2, 2.2, Viewport.MSAA_4X, Viewport.MSAA_2X, true, true],
	[2.0, 1.2, Viewport.MSAA_2X, Viewport.MSAA_DISABLED, true, true],
	[0.9, 0.55, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, false, false],
]

func _set_tier(t: int) -> void:
	tier = clampi(t, 0, TIERS.size() - 1)
	var row: Array = TIERS[tier]
	viewport.msaa_3d = row[3] if low_quality else row[2]
	world.set_quality(row[4], row[5])
	_size_viewport()

func _size_viewport() -> void:
	if viewport == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var phys := size * get_viewport().get_final_transform().get_scale().x
	var cap: float = float(TIERS[tier][1 if low_quality else 0]) * 1e6
	var k := minf(1.0, sqrt(cap / maxf(1.0, phys.x * phys.y)))
	viewport.size = Vector2i(maxi(64, int(phys.x * k)), maxi(64, int(phys.y * k)))

func _auto_quality() -> void:
	var want := str(Game.settings.get("quality", "auto"))
	if want != _q_mode:
		_q_mode = want
		_q_ups = 0
		_set_tier({"high": 0, "mid": 1, "low": 2}.get(_q_mode, 0))
	if _q_mode != "auto":
		return
	# Measure only real gameplay: not the loading screen, not the first seconds after it,
	# and not one-off stalls (those are hitches, not a slow device). A drop is undone if the
	# device turns out to be fast enough, so one bad moment cannot lower quality for good.
	if not world.running or world.warm_frames > 0 or _q_ups >= 2:
		_fps_t = 0.0
		_fps_frames = 0
		return
	var dt := get_process_delta_time() / maxf(Engine.time_scale, 0.04)
	if _q_grace > 0.0:
		_q_grace -= dt
		return
	if dt > 0.2:
		return
	_fps_frames += 1
	_fps_t += dt
	if _fps_t < 3.0:
		return
	var fps := _fps_frames / _fps_t
	_fps_t = 0.0
	_fps_frames = 0
	if fps < 40.0 and tier < TIERS.size() - 1:
		_set_tier(tier + 1)
		_q_good = 0
		_q_grace = 1.0
	elif fps >= 57.0 and tier > 0:
		_q_good += 1
		if _q_good >= 2:
			_set_tier(tier - 1)
			_q_ups += 1
			_q_good = 0
			_q_grace = 2.0
	else:
		_q_good = 0

func _show_end() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var won: bool = world.phase == "won"
	var t := int(world.play_time)
	var have := []
	for id in world.perks.keys():
		have.append("%s Lv%d" % [world.Perks.LIST[id]["name"], world.perks[id]])
	var btns := []
	for id in world.UPGRADES.keys():
		var c: int = DreamWorld.up_cost(id)
		var lv: int = DreamWorld.up_level(id)
		var mx: int = int(world.UPGRADES[id]["max"])
		var lab := "%s（Lv%d/%d · %s）" % [world.UPGRADES[id]["name"], lv, mx, "已滿" if c < 0 else "%d 夢晶" % c]
		btns.append([lab, _buy.bind(id), Color("4a3a6a") if c >= 0 and DreamWorld.crystals() >= c else Color("2a2438")])
	var title := ("評價 %s · 天亮了！" % world.rank) if won else "守夜失敗……（評價 C）"
	if world.chapter >= 0:
		var ch: Dictionary = world.Story.CHAPTERS[world.chapter]
		title = ("%s · 通關！（評價 %s）" % [ch["title"], world.rank]) if won else "%s · 守夜失敗……" % ch["title"]
		if won:
			btns.insert(0, ["繼續劇情 →", _story_post, Color("2f6f5a")])
			btns.append(["再玩一次", _restart, Color("3a2f5a")])
		else:
			btns.insert(0, ["再試一次", _restart, Color("2f6f5a")])
		btns.append(["回到章節", func(): _leave("chapters")])
	else:
		btns.append(["再玩一次", _restart, Color("2f6f5a")])
		btns.append(["回到標題", _to_title])
	_panel(title, [
		"分數 %d%s" % [world.score, "  ★ 新紀錄！" if world.new_best else "  （最佳 %d）" % world.best_score],
		"時間 %d:%02d · 淨化 %d 隻 · 第 %d / %d 波" % [t / 60, t % 60, world.kills, world.wave + 1, world.waves.size()],
		"完美斬擊 %d · 完美閃避 %d · 擦身而過 %d · 最高連斬 %d" % [world.perfect_strikes, world.perfects, world.near_misses, world.best_combo],
		("夢紋：" + "、".join(have)) if not have.is_empty() else "這局沒有取得夢紋",
		"夢晶 +%d（共 %d）· 用夢晶永久強化：" % [world.crystals_run, DreamWorld.crystals()],
	], btns)

func _buy(id: String) -> void:
	if DreamWorld.buy_upgrade(id):
		var au = get_node_or_null("/root/Audio")
		if au != null:
			au.sfx("buff", 0.0, 0.0)
	_show_end()

func _restart() -> void:
	Engine.time_scale = 1.0
	if Game.main != null:
		Game.main.show_screen("proto3d", {"chapter": world.chapter, "hero": world.hero})

func _story_post() -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.main.show_screen("story", {"chapter": world.chapter, "part": "post", "hero": world.hero})

func _leave(where: String) -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.main.show_screen(where, {})

func _to_title() -> void:
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Game.main != null:
		Game.main.show_screen("title", {})
