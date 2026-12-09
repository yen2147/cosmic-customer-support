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
	var p = w.player
	w.inp["move"] = Vector2.ZERO
	if w.lock_giant == null:
		w.inp["lock"] = not w.alive_giants().is_empty()
		w.inp["hook"] = false
		w.inp["gas"] = false
		return
	var core: Vector3 = w.lock_giant.core_pos(w.lock_core) if w.lock_core != null else w.lock_giant.chest()
	var pivot: Vector3 = p.global_position + Vector3(0, 1.6, 0)
	var d0 := (core - pivot).normalized()
	w.yaw = lerp_angle(w.yaw, atan2(-d0.x, -d0.z), 0.15)
	w.pitch = lerpf(w.pitch, clampf(asin(d0.y), -1.2, 1.1) - 0.1, 0.15)
	var d: float = p.global_position.distance_to(core)
	if not p.hooked:
		_rehook += 1
		w.inp["hook"] = _rehook % 6 >= 3
	else:
		w.inp["hook"] = d > 3.0
	w.inp["gas"] = p.hooked and d > 4.0 and p.gas > 10.0
	if not p.hooked and d > 80.0:
		w.inp["move"] = Vector2(0, 1)
		w.inp["gas"] = p.gas > 30.0 and p.is_on_floor()
	if d < 6.0:
		w.inp["slash"] = true
