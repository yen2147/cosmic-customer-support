extends SceneTree
## Screenshot tour for visual QA (needs a real window, not --headless):
##   SHOT_W=375 SHOT_H=812 SHOT_DIR=/tmp/shots godot --path . -s res://tools/shots.gd
## Window size = CSS pixels of the target device, so the PNGs show true on-screen text size.

var step := 0
var wait := 1.0
var main: Node
var out := ""
var drafted := false

func _initialize() -> void:
	out = OS.get_environment("SHOT_DIR")
	if out == "":
		out = "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var w := int(OS.get_environment("SHOT_W")) if OS.get_environment("SHOT_W") != "" else 375
	var h := int(OS.get_environment("SHOT_H")) if OS.get_environment("SHOT_H") != "" else 812
	DisplayServer.window_set_size(Vector2i(w, h))
	root.size = Vector2i(w, h)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(out.path_join("%02d_%s.png" % [step, name]))
	print("shot ", name)

func _process(delta: float) -> bool:
	if Time.get_ticks_msec() > 50000:
		print("shots: timeout")
		quit(1)
		return true
	wait -= delta
	if wait > 0:
		return false
	wait = 0.8
	var G = root.get_node("Game")
	if step == 1 and not drafted:
		drafted = true
		_shot("draft")
		G.meta["tutorial_done"] = false
		main.current._start()
		wait = 1.2
		return false
	match step:
		0:
			_shot("title")
			G.goto("draft", {"seed": 4242})
		1:
			_shot("intro")
			for c in main.overlay_layer.get_children():
				c.queue_free()
		2:
			_shot("map")
			G.enter_node(G.run.available_nodes()[0])
			wait = 1.5
		3:
			_shot("battle")
			var bs = main.current
			if bs.has_method("_select") and bs.b.hand.size() > 0:
				bs._select(0)
			wait = 0.8
		4:
			_shot("battle_selected")
			var bs = main.current
			for i in 3:
				if bs.b.phase != "player":
					break
				for j in bs.b.hand.size():
					if bs.b.play_block_reason(j) == "":
						bs.selected_idx = -1
						bs.busy = false
						bs._play(j, bs.b.living_enemies()[0]["uid"])
						break
			wait = float(OS.get_environment("SHOT_COMBO_WAIT")) if OS.get_environment("SHOT_COMBO_WAIT") != "" else 2.0
		5:
			_shot("battle_after")
			var bs = main.current
			for e in bs.b.enemies:
				e["hp"] = 1
			bs.selected_idx = -1
			bs.busy = false
			for j in bs.b.hand.size():
				if bs.b.play_block_reason(j) == "" and bs.b.card_def(bs.b.hand[j]).get("target", "") == "enemy":
					bs._play(j, bs.b.living_enemies()[0]["uid"])
					break
			wait = 0.45
		6:
			_shot("enemy_closed")
			var bs = main.current
			if main.current_name == "battle":
				for e in bs.b.enemies:
					if e["alive"]:
						bs.b.deal_damage(e, 999, "test")
				bs.b._check_end()
				bs.busy = false
				bs._post_action_checks()
			wait = 2.5
		7:
			_shot("reward")
			G.node_done()
			wait = 1.0
		8:
			_shot("map2")
			G.goto("shop", {"key": G.run.available_nodes()[0]})
		9:
			_shot("shop")
			G.goto("rest", {"key": "x"})
		10:
			_shot("rest")
			G.goto("event", {"key": G.run.available_nodes()[0], "type": "event"})
		11:
			_shot("event")
			main.open_settings()
		12:
			_shot("settings")
			main.open_settings()
			var M = load("res://src/data/meta.gd")
			var rows: Array = M.run_xp(G.run.data)
			G.last_xp = {"rows": rows, "before": 80, "after": 80 + M.total(rows) + 40}
			G.goto("result", {"victory": false})
			wait = 3.0
		13:
			_shot("result")
			for c in main.overlay_layer.get_children():
				c.queue_free()
			G.goto("title")
			main.current._handbook()
		14:
			_shot("handbook")
			for c in main.overlay_layer.get_children():
				c.queue_free()
			G.new_run(4242, "negotiate")
			var rw := {"gold": 30, "complaint_gold": 0, "cards": G.run.card_choices(load("res://src/core/rng.gd").new(3), "elite"), "relic": "",
				"relic_choices": G.run.relic_choices_for(load("res://src/core/rng.gd").new(3), 3), "healed": 0}
			G.run.data["pending_rewards"] = rw
			G.mission_news = [G.Daily.ensure(G.meta)["missions"][0]["id"]]
			G.goto("reward", {"rewards": rw})
		15:
			_shot("relic_choice")
			G.goto("title")
		16:
			main.current._daily_panel()
		17:
			_shot("daily")
			quit()
	step += 1
	return false
