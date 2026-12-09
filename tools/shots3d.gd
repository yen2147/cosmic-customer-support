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
	if w._focus_s > 0.95 and not _fshot:
		_fshot = true
		root.get_texture().get_image().save_png(out.path_join("s3d_focus.png"))
	if w.perfect_strikes + w.ankle_cuts > _hits:
		_hits = w.perfect_strikes + w.ankle_cuts
		_hit_at = t + 0.25
	if _hit_at > 0.0 and t >= _hit_at and _hshots < 3:
		_hit_at = 0.0
		root.get_texture().get_image().save_png(out.path_join("s3d_hit%d.png" % _hshots))
		_hshots += 1
	if t >= next_shot:
		next_shot += 3.5
		var img := root.get_texture().get_image()
		img.save_png(out.path_join("s3d_%02d.png" % n))
		print("shot ", n, " phase=", w.phase, " kills=", w.kills)
		n += 1
	if n >= 14 or w.phase in ["won", "lost"]:
		Engine.time_scale = 1.0
		quit(0)
		return true
	return false

var _cool := 0
var _fshot := false
var _hits := 0
var _hit_at := 0.0
var _hshots := 0
func _bot() -> void:
	if w.grab_giant != null:
		w.inp["hook"] = Engine.get_process_frames() % 2 == 0
		return
	var hold: bool = not w.alive_giants().is_empty()
	var g = w.lock_giant
	if g != null and w.lock_core != null:
		var core: Vector3 = g.core_pos(w.lock_core)
		if g.is_behind(w.player.global_position):
			w.aim_at(core)
		else:
			w.aim_at(g.ankle_pos(1) + Vector3(0, 0.5, 0))
			if w.player.global_position.distance_to(g.ankle_pos(1)) < 4.5:
				_cool = 6
	if w.strike_zone == "perfect" and randf() < 0.05:
		_cool = 8
	if _cool > 0:
		_cool -= 1
		hold = false
	w.inp["hook"] = hold
