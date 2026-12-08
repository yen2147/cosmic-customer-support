extends SceneTree
## Screenshot tour for visual QA (needs a real window, not --headless):
##   SHOT_W=375 SHOT_H=812 SHOT_DIR=/tmp/shots godot --path . -s res://tools/shots.gd
## Window size = CSS pixels of the target device, so the PNGs show true on-screen text size.

const Bot = preload("res://src/core/desk_bot.gd")

var step := 0
var wait := 1.0
var main: Node
var out := ""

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

func _clear_overlays() -> void:
	for c in main.overlay_layer.get_children():
		c.queue_free()

## Let the bot play the live desk for `secs` seconds of game time (fast-forward).
func _bot_play(ds, secs: float) -> void:
	var r = load("res://src/core/rng.gd").new(4)
	var t := 0.0
	var wait_t := 0.0
	while t < secs and ds.sh.phase == "play":
		ds.sh.tick(0.05)
		t += 0.05
		wait_t -= 0.05
		if wait_t <= 0.0:
			wait_t = 0.42
			Bot._act(ds.sh, r, 0.04)
	var keep := []
	for e in ds.sh.events:
		if e["type"] in ["end", "rewrite"]:
			keep.append(e)
	ds.sh.events = keep

func _process(delta: float) -> bool:
	if Time.get_ticks_msec() > 70000:
		print("shots: timeout")
		quit(1)
		return true
	wait -= delta
	if wait > 0:
		return false
	wait = 0.8
	var G = root.get_node("Game")
	match step:
		0:
			_shot("title")
			G.goto("draft", {"seed": 4242})
		1:
			_shot("draft")
			G.new_run(4242, "enforce")
			G.run.data["intro_seen"] = true
			G.resume_run()
		2:
			_shot("map")
			G.enter_node(G.run.available_nodes()[0])
			wait = 1.0
		3:
			_shot("desk_intro")
			var ds = main.current
			ds._close_modal()
			ds._state = "play"
			_bot_play(ds, 14.0)
			wait = 0.5
		4:
			_shot("desk_play")
			var ds = main.current
			_bot_play(ds, 6.0)
			var c = ds.sh.find(ds.sh.selected)
			if c != null:
				ds._on_tool("reboot" if not c["needs"].has("reboot") else "transfer")
			wait = 0.15
		5:
			_shot("desk_action")
			var ds = main.current
			ds.sh._add_glitch(100.0 - ds.sh.glitch)
			ds.sh.tick(0.01)
			wait = 0.6
		6:
			_shot("desk_rewrite")
			var ds = main.current
			ds._close_modal()
			ds.sh.choose_rewrite(ds.sh.rewrite_choices[0])
			_bot_play(ds, 40.0)
			ds.sh.t = ds.sh.duration
			ds.sh.tick(0.01)
			wait = 2.6
		7:
			_shot("desk_end")
			main.current._close_modal()
			G.finish_shift()
			wait = 0.8
		8:
			_shot("reward")
			main.current._done()
		9:
			_shot("map2")
			G.goto("shop", {"key": G.run.available_nodes()[0]})
		10:
			_shot("shop")
			G.goto("rest", {"key": "x"})
		11:
			_shot("rest")
			G.goto("event", {"key": G.run.available_nodes()[0], "type": "event"})
		12:
			_shot("event")
			# A later floor with an elite VIP courier.
			G.run.data["floor"] = 6
			G.shift = G.run.make_shift(G.run.available_nodes()[0])
			G.shift.kind = "elite"
			G.shift._schedule = [[0.5, "courier"]]
			G.goto("desk")
			wait = 0.6
		13:
			var ds = main.current
			ds._close_modal()
			ds._state = "play"
			_bot_play(ds, 1.2)
			wait = 0.5
		14:
			_shot("desk_vip")
			main.current._show_help()
			wait = 0.5
		15:
			_shot("desk_help")
			_clear_overlays()
			var M = load("res://src/data/meta.gd")
			var rows: Array = M.run_xp(G.run.data)
			G.last_xp = {"rows": rows, "before": 80, "after": 80 + M.total(rows) + 40}
			G.shift = null
			G.goto("result", {"victory": false})
			wait = 3.0
		16:
			_shot("result")
			_clear_overlays()
			G.start_training()
			wait = 1.0
		17:
			_shot("train0")
			main.current._tr_next()
			wait = 0.8
		18:
			_shot("train1")
			main.current._on_tool("stamp")
			wait = 0.8
		19:
			_shot("train2")
			main.current._tr_next()
			wait = 0.8
		20:
			_shot("train3")
			var ds = main.current
			ds._on_window(2)
			ds._drain_events()
			for t in ["stamp", "form", "coffee"]:
				ds._on_tool(t)
				ds._drain_events()
			wait = 0.8
		21:
			_shot("train6")
			main.current._tr_next()
			wait = 0.8
		22:
			_shot("train7")
			main.current._tr_next()
			_clear_overlays()
			var ds = main.current
			for t in ["coffee", "stamp", "form"]:
				ds._on_tool(t)
				ds._drain_events()
			wait = 0.8
		23:
			_shot("train9")
			main.current._tr_next()
			wait = 0.8
		24:
			_shot("train_rewrite")
			G.finish_training(false)
			_clear_overlays()
			G.goto("title")
		25:
			main.current._daily_panel()
		26:
			_shot("daily")
			quit()
	step += 1
	return false
