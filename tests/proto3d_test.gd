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
	if OS.get_environment("P3_CHAPTER") != "":
		w.chapter = int(OS.get_environment("P3_CHAPTER"))
	if OS.get_environment("P3_HERO") != "":
		w.hero = OS.get_environment("P3_HERO")
	root.add_child(w)

func _process(_delta: float) -> bool:
	frames += 1
	if w == null or not is_instance_valid(w):
		return false
	if OS.get_environment("P3_LOCK") != "" and w.phase == "play" and not w.lock_cam:
		w.set_lock(true)
	_bot()
	min_y = minf(min_y, w.player.global_position.y)
	if w.phase in ["won", "lost"] or w.play_time > 420.0 or frames > 60 * 4000:
		_report()
		return true
	return false

var _cool := 0
var _stall := 0

func _bot() -> void:
	# Hold = shoot the thread at the crosshair, release = slash. The skilled bot aims by itself:
	# hook the giant's leg, cut the ankle, then dive at the open nape.
	var p = w.player
	w.inp["move"] = Vector2.ZERO
	if w.grab_giant != null:
		w.inp["hook"] = frames % 2 == 0 and randf() < maxf(skill, 0.3) + 0.4
		return
	if w.alive_giants().is_empty():
		w.inp["hook"] = false
		return
	if skill <= 0.0:
		w.inp["hook"] = true
		return
	if OS.get_environment("P3_PHONE") != "":
		_phone_bot()
		return
	var hold := true
	var g = w.lock_giant
	if g != null and w.lock_core != null:
		var core: Vector3 = g.core_pos(w.lock_core)
		var pp: Vector3 = p.global_position + Vector3(0, 0.9, 0)
		var open: bool = g.is_behind(pp) and not g.guarding()
		if open:
			w.aim_at(core)
			var on_core: bool = p.hooked and p.anchor.distance_to(core) < 2.5
			if p.hooked and not on_core and w.aim_core:
				hold = false
			if w.strike_zone == "perfect" and randf() < skill:
				_cool = 6
			if g.guarding():
				hold = false
		else:
			var best_a := Vector3.ZERO
			var best_d := INF
			for side: int in [-1, 1]:
				var ap: Vector3 = g.ankle_pos(side)
				var d := pp.distance_to(ap)
				if d < best_d:
					best_d = d
					best_a = ap
			if pp.distance_to(g.chest()) > 80.0:
				_travel(g.chest())
			elif pp.distance_to(g.chest()) > 55.0:
				w.aim_at(g.chest() + Vector3(0, g.H * 0.3, 0))
			elif g.ankle_cd > 0.0:
				# ankle not ready: swing around on the giant's side
				var side_v: Vector3 = g.global_basis.x * (1.0 if frames / 300 % 2 == 0 else -1.0)
				w.aim_at(g.chest() + side_v * g.H * 0.3 + g.back_dir() * g.H * 0.2)
				w.inp["move"] = Vector2(1.0 if frames / 300 % 2 == 0 else -1.0, 0.3)
			else:
				w.aim_at(best_a + Vector3(0, 0.5, 0))
				if best_d < 4.5 and w.speed() > 15.0:
					_cool = 6
	# dangling right next to the anchor with nothing to strike: let go and re-aim
	if p.hooked and p.anchor_node == null and p.anchor.distance_to(p.hand()) < 7.0 and w.speed() < 25.0:
		_stall += 1
		if _stall > 40:
			_stall = 0
			_cool = 4
	else:
		_stall = 0
	if _cool > 0:
		_cool -= 1
		hold = false
	w.inp["hook"] = hold
	if p.hooked:
		hooks += 1
	if OS.get_environment("P3_TRACE") != "" and frames % 60 == 0 and g != null:
		var ga: Vector3 = g.ankle_pos(-1)
		print("T %d tw=%.0f k=%d pos=%s v=%.0f hk=%s ancG=%s anc=%s gpos=%s st=%s behind=%s dA=%.1f dC=%.1f zone=%s aimok=%s" % [frames, w.tower_hp, w.kills, str(p.global_position.snapped(Vector3.ONE)), w.speed(), p.hooked, p.anchor_giant != null, str(p.anchor.snapped(Vector3.ONE)), str(g.global_position.snapped(Vector3.ONE)), g.state, g.is_behind(p.global_position), p.global_position.distance_to(ga), w.core_dist(), w.strike_zone, w.aim_ok])
	for g2 in w.alive_giants():
		if g2.state == "windup" and g2.st_t < 0.5 and g2.st_t > 0.05 and randf() < skill * 0.25:
			if p.hand().distance_to(g2.target_point) < g2.danger_r * 1.4:
				w.inp["dash"] = true

## Plays like a phone player with lock-on: never aims, just holds, steers around with the
## stick and lets go in the green ring.
func _phone_bot() -> void:
	var p = w.player
	var hold := true
	var g = w.lock_giant
	if g != null:
		var pp: Vector3 = p.global_position + Vector3(0, 0.9, 0)
		if not g.is_behind(pp) and pp.distance_to(g.chest()) < 40.0:
			w.inp["move"] = Vector2(1.0, 0.0)
		if w.strike_zone == "perfect":
			_cool = 6
		if p.hooked and p.anchor_node == null and g.is_behind(pp) and w.aim_core:
			hold = false
	if p.hooked and p.anchor.distance_to(p.hand()) < 7.0 and w.speed() < 25.0 and p.anchor_node == null:
		_stall += 1
		if _stall > 40:
			_stall = 0
			_cool = 4
	if _cool > 0:
		_cool -= 1
		hold = false
	w.inp["hook"] = hold

## Far away: swing on buildings in the giant's direction (aim where a ray actually hits).
func _travel(goal: Vector3) -> void:
	var p = w.player
	if p.hooked and p.anchor.distance_to(p.global_position) > 12.0:
		return
	var hand: Vector3 = p.hand()
	var tdir := Vector3(goal.x - hand.x, 0, goal.z - hand.z).normalized()
	for elev: float in [0.3, 0.5, 0.15, 0.8]:
		for off: float in [0.0, 0.3, -0.3, 0.6, -0.6]:
			var dir := (tdir.rotated(Vector3.UP, off) + Vector3.UP * elev).normalized()
			var h: Dictionary = w._ray_len(hand, dir, 85.0, 1)
			if not h.is_empty() and hand.distance_to(h["position"]) > 18.0 and (h["position"] as Vector3).y > 3.0:
				w.aim_at(h["position"])
				if p.hooked:
					w.inp["hook"] = false
					_cool = 1
				return
	w.aim_at(goal + Vector3(0, 30, 0))

func _report() -> void:
	var stats := {
		"phase": w.phase, "time": snappedf(w.play_time, 0.1), "wave": w.wave + 1, "kills": w.kills,
		"hp": snappedf(w.player.hp, 0.1), "tower": w.tower_hp, "best_combo": w.best_combo,
		"perfects": w.perfects, "max_speed": snappedf(w.max_speed, 0.1), "min_y": snappedf(min_y, 0.1),
		"score": w.score, "rank": w.rank, "pstrikes": w.perfect_strikes, "near": w.near_misses, "escapes": w.escapes, "ankles": w.ankle_cuts, "focus": w.focuses, "dmg": w.dmg_log,
		"perks": w.perks, "boss": w.boss_moves,
	}
	print("P3 ", JSON.stringify(stats))
	if skill >= 0.7 and w.phase != "won":
		fails.append("skilled bot should win")
	if w.phase == "won":
		var lv := 0
		for k in w.perks.keys():
			lv += int(w.perks[k])
		if lv != w.waves.size() - 1:
			fails.append("one sigil per cleared wave (got %d)" % lv)
		var bm := 0
		for k in w.boss_moves.keys():
			bm += int(w.boss_moves[k])
		var has_boss := str(w.waves).contains("king")
		if has_boss and bm < 2:
			fails.append("boss fight too short (%d moves)" % bm)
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
