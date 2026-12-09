extends SceneTree
## Boots the real game straight into the 3D screen (DREAM_3D=1) and saves one screenshot.
##   DREAM_3D=1 SHOT_DIR=/tmp/x SHOT_W=1280 SHOT_H=720 godot --path . -s res://tools/shot_screen3d.gd
var t := 0.0
func _initialize() -> void:
	var sw := int(OS.get_environment("SHOT_W")) if OS.get_environment("SHOT_W") != "" else 1280
	var shh := int(OS.get_environment("SHOT_H")) if OS.get_environment("SHOT_H") != "" else 720
	DisplayServer.window_set_size(Vector2i(sw, shh))
	root.size = Vector2i(sw, shh)
	root.add_child(load("res://scenes/main.tscn").instantiate())
func _process(d: float) -> bool:
	t += d
	if t > 4.0:
		var out := OS.get_environment("SHOT_DIR")
		root.get_texture().get_image().save_png(out.path_join("screen3d_%dx%d.png" % [root.size.x, root.size.y]))
		quit(0)
		return true
	return false
