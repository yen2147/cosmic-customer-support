extends SceneTree
## UI smoke test: boots the real main scene and drives title → game → draft → pause → title → settings.
##   godot --headless --path . -s res://tests/ui_smoke.gd
## Any SCRIPT ERROR in the output = failure.

var step := 0
var wait := 0.0
var main: Node
var fails: Array = []

func _initialize() -> void:
	var font: Font = load("res://assets/fonts/Cubic_11.ttf")
	var missing := []
	var glyphs: String = load("res://src/proto3d/hud3d.gd").WARM_GLYPHS
	for ch in glyphs:
		if not font.has_char(ch.unicode_at(0)):
			missing.append(ch)
	print("FONT missing glyphs: ", "".join(missing) if not missing.is_empty() else "none")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _process(delta: float) -> bool:
	wait -= delta
	if wait > 0:
		return false
	wait = 0.3
	match step:
		0:
			print("screen: ", main.current_name)
			_check(main.current_name == "title", "boots to the title screen")
			main.current._upgrades()
		1:
			_check(main.overlay_layer.get_child_count() > 0, "upgrade panel opens")
			for c in main.overlay_layer.get_children():
				c.queue_free()
			main.show_screen("proto3d", {})
		2:
			print("screen: ", main.current_name)
			var sc = main.current
			_check(sc.world != null, "game world exists")
			if sc.world.demo != null:
				sc.world.end_demo()
			wait = 2.0
		3:
			var sc = main.current
			# clear the wave by hand: the sigil draft must appear
			for g in sc.world.giants:
				g.queue_free()
			sc.world.giants.clear()
			sc.world._spawn_queue.clear()
			sc.world.phase = "play"
			sc.world._check_waves()
		4:
			var sc = main.current
			print("phase: ", sc.world.phase, " draft ", sc.world.draft)
			_check(sc.world.phase == "draft" and sc.overlay != null, "sigil draft shows")
			sc._pick(sc.world.draft[0])
			_check(sc.world.perks.size() == 1 and sc.world.wave == 1, "picking a sigil starts the next wave")
		5:
			var sc = main.current
			sc._pause()
			_check(sc.overlay != null, "pause menu opens")
		6:
			main.current._to_title()
		7:
			print("screen: ", main.current_name)
			_check(main.current_name == "title", "back to title")
			main.open_settings()
		8:
			_check(main.overlay_layer.get_child_count() > 0, "settings open")
			print("UI SMOKE ", "OK" if fails.is_empty() else "FAIL " + str(fails))
			quit(0 if fails.is_empty() else 1)
			return true
	step += 1
	return false
