extends SceneTree
## Screenshot tour of the 3D prototype with a bot playing (needs a real window):
##   SHOT_DIR=/tmp/s3d SHOT_W=1280 SHOT_H=720 godot --path . -s res://tools/shots3d.gd


var w
var out := ""
var t := 0.0
var next_shot := 1.2
var n := 0
var _rehook := 0

func _initialize() -> void:
	out = OS.get_environment("SHOT_DIR") if OS.get_environment("SHOT_DIR") != "" else "user://shots3d"
	DirAccess.make_dir_recursive_absolute(out)
	var sw := int(OS.get_environment("SHOT_W")) if OS.get_environment("SHOT_W") != "" else 1280
	var shh := int(OS.get_environment("SHOT_H")) if OS.get_environment("SHOT_H") != "" else 720
	DisplayServer.window_set_size(Vector2i(sw, shh))
	root.size = Vector2i(sw, shh)
	w = load("res://src/proto3d/world3d.gd").new()
	root.add_child(w)
	var cl := CanvasLayer.new()
	root.add_child(cl)
	var hud = load("res://src/proto3d/hud3d.gd").new()
	hud.world = w
	hud.theme = load("res://src/ui/ui.gd").theme()
	hud.size = Vector2(sw, shh)
	cl.add_child(hud)

func _process(delta: float) -> bool:
	t += delta / maxf(Engine.time_scale, 0.04)
	if t > 0.8:
		_bot()
	if t >= next_shot:
		next_shot += 2.3
		var img := root.get_texture().get_image()
		img.save_png(out.path_join("s3d_%02d.png" % n))
		print("shot ", n, " phase=", w.phase, " kills=", w.kills)
		n += 1
	if n >= 14 or w.phase in ["won", "lost"]:
		Engine.time_scale = 1.0
		quit(0)
		return true
	return false

func _bot() -> void:
	w.inp["hook"] = not w.alive_giants().is_empty()
