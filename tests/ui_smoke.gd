extends SceneTree
## UI smoke test: boots the real main scene and drives every screen in both layouts.
##   godot --headless --path . -s res://tests/ui_smoke.gd
## Any SCRIPT ERROR in the output = failure (checked by tools/run_ui_smoke.sh).

var step := 0
var wait := 0.0
var log_lines: Array = []
var main: Node

func _initialize() -> void:
	var font: Font = load("res://assets/fonts/Cubic_11.ttf")
	var missing := []
	for ch in "♥⚙▼▶✓×…♪【】「」·—！？：，。$%+-→▲●":
		if not font.has_char(ch.unicode_at(0)):
			missing.append(ch)
	print("FONT missing glyphs: ", "".join(missing) if not missing.is_empty() else "none")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(delta: float) -> bool:
	wait -= delta
	if wait > 0:
		return false
	wait = 0.25
	var G = root.get_node("Game")
	var P = root.get_node("Platform")
	match step:
		0:
			print("screen: ", main.current_name)
			G.new_run(12345)
			G.run.data["intro_seen"] = true
			G.resume_run()
		1:
			print("screen: ", main.current_name, " avail ", G.run.available_nodes())
			G.enter_node(G.run.available_nodes()[0])
		2:
			print("screen: ", main.current_name)
			var bs = main.current
			# play every playable card, prefer targeting first living enemy
			for i in 6:
				if bs.b.phase != "player" or bs.busy:
					break
				for j in bs.b.hand.size():
					if bs.b.play_block_reason(j) == "":
						bs._select(j)
						bs._try_play_selected()
						break
			wait = 1.5
		3:
			var bs = main.current
			if main.current_name == "battle" and bs.b != null and bs.b.phase == "player" and not bs.busy:
				bs._end_turn()
			wait = 3.0
		4:
			# switch to landscape layout and back while in battle
			root.size = Vector2i(1600, 900)
			wait = 0.5
		5:
			print("layout landscape=", P.landscape, " screen ", main.current_name)
			if main.current_name == "battle":
				var bs = main.current
				# force a rewrite to test the overlay
				bs.b.add_glitch(100)
				for j in bs.b.hand.size():
					if bs.b.play_block_reason(j) == "":
						bs._select(j)
						bs._try_play_selected()
						break
			wait = 1.5
		6:
			if main.current_name == "battle":
				var bs = main.current
				print("battle phase ", bs.b.phase, " rewrites ", bs.b.rewrite_count)
				if bs.b.phase == "rewrite":
					bs.b.choose_rewrite(0)
					bs.busy = false
					bs._sync_all(true)
				# win instantly
				for e in bs.b.enemies:
					if e["alive"]:
						bs.b.deal_damage(e, 999, "test")
				bs.b._check_end()
				bs.busy = false
				bs._post_action_checks()
			wait = 2.5
		7:
			print("screen after battle: ", main.current_name)
			root.size = Vector2i(720, 1400)
			wait = 0.5
		8:
			print("layout landscape=", P.landscape)
			if main.current_name == "reward":
				main.current._done()
		9:
			print("screen: ", main.current_name)
			for t in ["shop", "rest", "event"]:
				pass
			G.goto("shop", {"key": G.run.available_nodes()[0]})
		10:
			print("screen: ", main.current_name)
			G.goto("rest", {"key": "x"})
		11:
			print("screen: ", main.current_name)
			G.goto("event", {"key": G.run.available_nodes()[0], "type": "event"})
		12:
			print("screen: ", main.current_name)
			var es = main.current
			var opt = es._ev["options"][es._ev["options"].size() - 1]
			es._choose(opt)
		13:
			main.open_settings()
		14:
			main.open_settings()
			G.goto("event", {"key": "9:9", "type": "special"})
		15:
			print("screen: ", main.current_name)
			G.goto("result", {"victory": false})
		16:
			print("screen: ", main.current_name)
			root.size = Vector2i(1280, 720)
			G.goto("result", {"victory": true})
		17:
			G.goto("draft", {"seed": 99})
		18:
			print("screen: ", main.current_name)
			main.current._pick = "negotiate"
			main.current._overtime = true
			main.current._start()
		19:
			print("screen: ", main.current_name, " track=", G.run.data["track"])
			G.start_training()
		20:
			print("screen: ", main.current_name, " training=", G.training)
			main.current._show_help()
		21:
			G.finish_training(false)
		22:
			print("screen: ", main.current_name, " training_done=", G.training_done())
			G.goto("title")
		23:
			main.current._daily_panel()
		24:
			print("screen: ", main.current_name, " daily ok")
			G.start_daily_challenge()
		25:
			print("screen: ", main.current_name, " twist=", G.run.data.get("twist", ""))
			G.goto("title")
		26:
			print("screen: ", main.current_name)
			print("UI SMOKE DONE")
			quit(0)
			return true
	step += 1
	return false
