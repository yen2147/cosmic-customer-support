extends SceneTree
## Walks through the 新人訓練 battle and screenshots each step (needs a real window).
##   SHOT_W=375 SHOT_H=812 SHOT_DIR=/tmp/t godot --path . -s res://tools/train_shots.gd

var step := 0
var wait := 1.5
var main: Node
var out := ""

func _initialize() -> void:
	out = OS.get_environment("SHOT_DIR")
	if out == "":
		out = "user://train_shots"
	DirAccess.make_dir_recursive_absolute(out)
	var w := int(OS.get_environment("SHOT_W")) if OS.get_environment("SHOT_W") != "" else 375
	var h := int(OS.get_environment("SHOT_H")) if OS.get_environment("SHOT_H") != "" else 812
	DisplayServer.window_set_size(Vector2i(w, h))
	root.size = Vector2i(w, h)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join("%02d_%s.png" % [step, name]))
	print("shot ", name, " tr=", main.current.get("_tr") if main.current != null else "-")

func _play_id(bs, id: String) -> void:
	for i in bs.b.hand.size():
		if bs.b.hand[i]["id"] == id:
			bs._play(i, bs.b.living_enemies()[0]["uid"])
			return
	print("card not in hand: ", id)

func _process(delta: float) -> bool:
	if Time.get_ticks_msec() > 60000:
		print("train_shots: timeout")
		quit(1)
		return true
	wait -= delta
	if wait > 0:
		return false
	wait = 1.6
	var G = root.get_node("Game")
	var bs = main.current
	match step:
		0:
			G.start_training()
		1:
			_shot("t0_customer")
			bs._coach.next_pressed.emit()
		2:
			_shot("t1_play_attack")
			bs._select(1)   # wrong card -> nudge
		3:
			_shot("t1_nudge")
			_play_id(bs, "coffee_splash")
			wait = 2.2
		4:
			_shot("t2_intent")
			bs._coach.next_pressed.emit()
		5:
			_shot("t3_block_card")
			_play_id(bs, "please_calm")
			wait = 2.2
		6:
			_shot("t4_block_explained")
			bs._coach.next_pressed.emit()
		7:
			_shot("t5_end_turn")
			bs._end_turn()
			wait = 3.5
		8:
			_shot("t6_after_hit")
			bs._coach.next_pressed.emit()
			wait = 3.0
		9:
			_shot("t7_glitch")
			bs._coach.next_pressed.emit()
		10:
			_shot("t8_purple")
			_play_id(bs, "system_error")
			wait = 2.5
		11:
			_shot("t8_rewrite_picker")
			var ov = main.overlay_layer
			for c in ov.get_children():
				var btns = c.find_children("*", "Button", true, false)
				if btns.size() > 0:
					btns[0].pressed.emit()
					break
			wait = 2.5
		12:
			_shot("t9_rule")
			bs._coach.next_pressed.emit()
		13:
			_shot("t10_finish")
			for k in 4:
				if bs.b.is_over():
					break
				bs.busy = false
				for i in bs.b.hand.size():
					if bs.b.play_block_reason(i) == "" and bs.b.card_def(bs.b.hand[i]).get("target", "") == "enemy":
						bs._play(i, bs.b.living_enemies()[0]["uid"])
						break
			wait = 4.0
		14:
			_shot("t11_complete")
			bs._show_help()
			wait = 1.0
		15:
			_shot("help")
			quit()
	step += 1
	return false
