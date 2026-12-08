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
			var ds = main.current
			# skip the intro, let the bot swing for a few seconds through the real screen input
			ds._close_modal()
			ds._state = "play"
			var bot = load("res://src/core/swing_bot.gd").new(0.25, 30.0, 3, 0.9)
			for i in 300:
				bot.update(ds.sh, 0.05)
				ds.sh.tick(0.05)
				ds._drain_events()
			ds._on_stick(Vector2(1, 0))
			ds._on_dash()
			ds._on_grapple_down()
			ds.sh.tick(0.1)
			ds._on_release()
			ds._on_stick(Vector2.ZERO)
			ds._poll_keys()
			ds._drain_events()
			print("swing served ", ds.sh.served, " score ", ds.sh.score)
			wait = 0.6
		3:
			main.current._show_help()
			wait = 0.4
		4:
			main.current._close_modal()
			# switch to landscape layout while on the desk
			root.size = Vector2i(1600, 900)
			wait = 0.5
		5:
			print("layout landscape=", P.landscape, " screen ", main.current_name)
			var ds = main.current
			ds.sh._add_glitch(100.0)
			ds.sh.tick(0.01)
			ds._drain_events()
			wait = 0.6
		6:
			var ds = main.current
			print("desk phase ", ds.sh.phase)
			if ds.sh.phase == "rewrite":
				ds._close_modal()
				ds.sh.choose_rewrite(ds.sh.rewrite_choices[0])
			ds.sh.served = ds.sh.quota_n
			ds.sh.t = ds.sh.duration
			ds.sh.tick(0.01)
			ds._drain_events()
			wait = 1.5
		7:
			print("end panel modal=", main.current._modal != null)
			main.current._close_modal()
			G.finish_shift()
			print("screen after shift: ", main.current_name)
			root.size = Vector2i(720, 1400)
			wait = 0.5
		8:
			print("layout landscape=", P.landscape)
			if main.current_name == "reward":
				var rs = main.current
				var ch: Array = G.run.data["pending_rewards"].get("choices", [])
				if not ch.is_empty():
					G.run.take_choice(ch[0])
				rs._done()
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
			var ds = main.current
			ds._tr_next()
			ds._on_stick(Vector2(1, 0))
			ds.sh.tick(0.5)
			ds.sh.flown += 500.0
			ds._tr_tick(0.0)
			ds._on_dash()
			ds._drain_events()
			ds._on_release()
			ds._drain_events()
			print("training step ", ds._tr)
			wait = 0.5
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
