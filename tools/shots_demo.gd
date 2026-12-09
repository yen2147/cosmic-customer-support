extends SceneTree
## Phone-size screenshots of the watch-me demo (touch layout).
##   DREAM_3D=1 SHOT_DIR=/tmp/x godot --path . -s res://tools/shots_demo.gd
var t := 0.0
var sc = null
var n := 0
var _dshot := false
var next := 2.0
func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(390, 844))
	root.size = Vector2i(390, 844)
	root.add_child(load("res://scenes/main.tscn").instantiate())
func _process(d: float) -> bool:
	t += d / maxf(Engine.time_scale, 0.04)
	if sc == null:
		for c in root.find_children("*", "", true, false):
			if c.get_script() != null and str(c.get_script().resource_path).ends_with("proto3d_screen.gd"):
				sc = c
				sc.touch_mode = true
	if sc != null and t > 1.0 and sc.world.demo == null and n == 0 and t < 1.5:
		sc.world.start_demo()
	if sc != null and sc.world.danger_on > 0.9 and not _dshot:
		_dshot = true
		root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join("d_danger.png"))
	if t >= next:
		next += 2.2
		root.get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join("d_%02d.png" % n))
		n += 1
	if n >= 16:
		quit(0)
		return true
	return false
