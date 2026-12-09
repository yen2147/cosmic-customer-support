extends SceneTree
## Headless play-through of the 3D prototype with a simple bot.
##   godot --headless --fixed-fps 60 --path . -s res://tests/proto3d_test.gd
## Env: P3_SKILL=0..1 (dodge reliability, default 0.8), P3_SEED.
## Exits 0 when the run reaches an end state with the rules behaving; prints stats.

const DreamWorld = preload("res://src/proto3d/world3d.gd")

var w
var frames := 0
var fails: Array = []
var skill := 1.0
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

var _cool := 0

func _bot() -> void:
	# Hold = fly, release = slash. Skilled bots release in the green ring, dodge and mash.
	var p = w.player
	w.inp["move"] = Vector2.ZERO
	if w.grab_giant != null:
		w.inp["hook"] = frames % 2 == 0 and randf() < maxf(skill, 0.3) + 0.4
		return
	var hold: bool = not w.alive_giants().is_empty()
	if skill > 0.0:
		if w.lock_giant != null:
			var core: Vector3 = w.lock_giant.core_pos(w.lock_core) if w.lock_core != null else w.lock_giant.chest()
			w.aim_at(core)
		if w.strike_zone == "perfect" and randf() < skill:
			_cool = 8
		elif w.strike_zone == "good" and randf() < (1.0 - skill) * 0.15:
			_cool = 8
	if _cool > 0:
		_cool -= 1
		hold = false
	w.inp["hook"] = hold
	if p.hooked:
		hooks += 1
	for g in w.alive_giants():
		if g.state == "windup" and g.st_t < 0.5 and g.st_t > 0.05 and randf() < skill * 0.25:
			var pp: Vector3 = p.hand()
			if pp.distance_to(g.target_point) < g.danger_r * 1.4:
				w.inp["dash"] = true

func _report() -> void:
	var stats := {
		"phase": w.phase, "time": snappedf(w.play_time, 0.1), "wave": w.wave + 1, "kills": w.kills,
		"hp": snappedf(w.player.hp, 0.1), "tower": w.tower_hp, "best_combo": w.best_combo,
		"perfects": w.perfects, "max_speed": snappedf(w.max_speed, 0.1), "min_y": snappedf(min_y, 0.1),
		"score": w.score, "rank": w.rank, "pstrikes": w.perfect_strikes, "near": w.near_misses, "escapes": w.escapes, "dmg": w.dmg_log,
	}
	print("P3 ", JSON.stringify(stats))
	if skill >= 0.7 and w.phase != "won":
		fails.append("skilled bot should win")
	if skill <= 0.0 and w.phase == "won":
		fails.append("hold-only bot should not win (no skill needed)")
	if min_y < -40.0:
		fails.append("player fell below the world")
	if skill > 0.0 and w.max_speed < 15.0:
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
