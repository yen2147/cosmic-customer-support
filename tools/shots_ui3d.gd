extends SceneTree
## Screenshots of the between-wave sigil draft, the boss fight and the end panel.
##   DREAM_3D=1 SHOT_DIR=/tmp/x SHOT_W=1280 SHOT_H=720 godot --path . -s res://tools/shots_ui3d.gd
var t := 0.0
var sc = null
var stage := 0
var at := 0.0
var out := ""
func _initialize() -> void:
	out = OS.get_environment("SHOT_DIR")
	var sw := int(OS.get_environment("SHOT_W")) if OS.get_environment("SHOT_W") != "" else 1280
	var sh := int(OS.get_environment("SHOT_H")) if OS.get_environment("SHOT_H") != "" else 720
	DisplayServer.window_set_size(Vector2i(sw, sh))
	root.size = Vector2i(sw, sh)
	root.add_child(load("res://scenes/main.tscn").instantiate())

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)

func _process(d: float) -> bool:
	t += d / maxf(Engine.time_scale, 0.04)
	if sc == null:
		for c in root.find_children("*", "", true, false):
			if c.get_script() != null and str(c.get_script().resource_path).ends_with("proto3d_screen.gd"):
				sc = c
				sc.touch_mode = OS.get_environment("SHOT_TOUCH") != ""
		return false
	var w = sc.world
	match stage:
		0:
			if t > 2.0:
				if w.demo != null:
					w.end_demo()
				stage = 1
				at = t
		1:
			if t > at + 2.0 and w.phase == "play":
				for g in w.giants:
					g.queue_free()
				w.giants.clear()
				w._spawn_queue.clear()
				w._check_waves()
				stage = 2
				at = t
		2:
			if t > at + 1.0:
				_shot("u_draft")
				sc._pick(w.draft[0])
				for g in w.giants:
					g.queue_free()
				w.giants.clear()
				w._spawn_queue.clear()
				w.wave = 3
				w._check_waves()
				stage = 3
				at = t
		3:
			if t > at + 0.8:
				_shot("u_draft2")
				sc._pick(w.draft[1])
				stage = 4
				at = t
		4:
			# wave 5 = boss: put the player near it
			var boss = null
			for g in w.alive_giants():
				if g.is_boss():
					boss = g
			if boss != null and t > at + 1.0:
				var bp: Vector3 = boss.global_position
				var dir: Vector3 = Vector3(bp.x, 0, bp.z).normalized()
				w.player.global_position = bp + dir * -(boss.H * 1.1) + Vector3(0, 14, 0)
				w.player.velocity = Vector3.ZERO
				w.yaw = atan2(-dir.x, -dir.z)
				w.pitch = 0.25
				stage = 5
				at = t
		5:
			if t > at + 1.2:
				_shot("u_boss")
				for g in w.alive_giants():
					if g.is_boss():
						g.spikes_t = 3.0
						g.attack_cd = 0.0
						g.force_kind = ""
				stage = 6
				at = t
		6:
			if t > at + 0.9:
				_shot("u_boss_spikes")
				stage = 7
				at = t
		7:
			if t > at + 0.8:
				_shot("u_boss_move")
				w._end(false)
				stage = 8
				at = t
		8:
			if t > at + 5.0:
				_shot("u_end")
				quit(0)
				return true
	return false
