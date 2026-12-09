extends SceneTree
## Headless play-through of the 3D prototype with a simple bot.
##   godot --headless --fixed-fps 60 --path . -s res://tests/proto3d_test.gd
## Env: P3_SKILL=0..1 (dodge reliability, default 0.8), P3_SEED.
## Exits 0 when the run reaches an end state with the rules behaving; prints stats.

const DreamWorld = preload("res://src/proto3d/world3d.gd")

var w
var frames := 0
var fails: Array = []
var skill := 0.8
var _hook_hold := false
var _rehook := 0
var min_y := 999.0
var hooks := 0
var strikes_seen := 0

func _initialize() -> void:
	if OS.get_environment("P3_SKILL") != "":
		skill = float(OS.get_environment("P3_SKILL"))
	seed(int(OS.get_environment("P3_SEED")) if OS.get_environment("P3_SEED") != "" else 1)
	w = DreamWorld.new()
	root.add_child(w)

func _process(_delta: float) -> bool:
	frames += 1
	if w == null or not is_instance_valid(w):
		return false
	_bot()
	min_y = minf(min_y, w.player.global_position.y)
	if w.phase in ["won", "lost"] or w.play_time > 420.0 or frames > 60 * 4000:
		_report()
		return true
	return false

func _bot() -> void:
	var p = w.player
	w.inp["move"] = Vector2.ZERO
	if w.lock_giant == null:
		if not w.alive_giants().is_empty():
			w.inp["lock"] = true
		w.inp["hook"] = false
		w.inp["gas"] = false
		return
	var core: Vector3 = w.lock_giant.core_pos(w.lock_core) if w.lock_core != null else w.lock_giant.chest()
	w.aim_at(core)
	var d: float = p.global_position.distance_to(core)
	# re-press the hook when we are not attached
	if not p.hooked:
		_rehook += 1
		_hook_hold = _rehook % 6 >= 3
		if _hook_hold and _rehook % 6 == 3:
			hooks += 1
	else:
		_hook_hold = d > 3.0
	w.inp["hook"] = _hook_hold
	w.inp["gas"] = p.hooked and d > 4.0 and p.gas > 10.0
	if not p.hooked and d > 80.0:
		w.inp["move"] = Vector2(0, 1)
		w.inp["gas"] = p.gas > 30.0 and p.is_on_floor()
	if d < 6.0:
		w.inp["slash"] = true
		strikes_seen += 1
	# dodge incoming attacks
	for g in w.alive_giants():
		if g.state == "windup" and g.st_t < 0.35 and g.st_t > 0.05 and randf() < skill * 0.25:
			var pp: Vector3 = p.hand()
			if pp.distance_to(g.target_point) < g.danger_r * 1.3:
				w.inp["dash"] = true

func _report() -> void:
	var stats := {
		"phase": w.phase, "time": snappedf(w.play_time, 0.1), "wave": w.wave + 1, "kills": w.kills,
		"hp": snappedf(w.player.hp, 0.1), "tower": w.tower_hp, "best_combo": w.best_combo,
		"perfects": w.perfects, "max_speed": snappedf(w.max_speed, 0.1), "hooks": hooks, "min_y": snappedf(min_y, 0.1),
	}
	print("P3 ", JSON.stringify(stats))
	if w.kills == 0:
		fails.append("bot never purified a giant")
	if min_y < -40.0:
		fails.append("player fell below the world")
	if w.max_speed < 15.0:
		fails.append("never reached swing speed")
	if w.phase not in ["won", "lost"]:
		fails.append("run did not finish in 420 s")
	Engine.time_scale = 1.0
	if fails.is_empty():
		print("P3 OK")
		quit(0)
	else:
		print("P3 FAIL ", fails)
		quit(1)
