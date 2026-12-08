extends RefCounted
## One shift of 巨型奧客來襲 — pure, deterministic, real-time logic (no nodes).
## v0.8 "高空飛行": a top-down city map you fly over in any direction (360°).
## The UI calls tick(dt) every frame plus set_move(dir) / dash() / grapple_press() /
## grapple_release(), then drains `events` to animate. Same seed + same inputs = same shift.
##
## Map: a square city with the Customer Center in the MIDDLE. Giants walk in from every side.
## You fly at "flight altitude" (all play happens on one plane; height is only drawn).
## - Joystick: fly in any direction.
## - DASH: a burst of speed (costs coffee). While your speed is above the blade's threshold your
##   trail is GOLD: fly THROUGH a glowing weak point to cut it. Dash auto-aims at a nearby point.
## - GRAPPLE (hold): hook the nearest giant and swing around it on the rope; holding reels in
##   (burns coffee). Weak points ring each giant, so orbiting slices several in one lap.
## Cut all of a giant's weak points to resolve it. Cuts chain into a COMBO multiplier.
## Giants swat (red warning zone) and stomp the Center if they reach it: both cost Sanity.
## Time and hits raise Reality Glitch; at 100 you rewrite a law of physics for the shift.

const Desk = preload("res://src/data/desk.gd")
const Rng = preload("res://src/core/rng.gd")

const W := 2400.0              # map is W × W
const CENTER := Vector2(1200.0, 1200.0)
const BASE_R := 130.0          # Customer Center footprint radius
const SPAWN_R := 1080.0        # giants appear on this ring around the Center
const PR := 16.0               # player radius
const WR := 24.0               # weak point radius (drawn)
const HIT_PAD := 16.0          # extra cut reach beyond PR + WR (fingers are imprecise)
const MAGNET_R := 150.0        # fast flight bends toward an active weak point this close
const STEP := 1.0 / 120.0
const FLY_SPEED := 330.0       # cruising speed with the joystick fully pushed
const FLY_ACCEL := 1500.0
const DASH_SPEED := 820.0
const DASH_DRAG := 3.2         # how fast dash speed bleeds back to cruising (per second, exp)
const DASH_COST := 16.0
const DASH_CD := 0.3
const DASH_AIM_R := 340.0      # dash auto-aims at an active weak point this close…
const DASH_AIM_DEG := 55.0     # …within this angle of the stick direction
const DRAIN := 22.0            # coffee per second while reeling the grapple
const MAX_SPEED := 1500.0
const COMBO_WINDOW := 4.5
const MAX_MULT := 4.0
const GLITCH_HIT := 12.0
const GLITCH_STOMP := 10.0
const GLITCH_AFTER_REWRITE := 20.0
const CUT_SCORE := 12.0
const RESOLVE_SCORE := 40.0
# v0.9 flow mechanics
const CUT_REFUND := 5.0         # stardust back on every cut (and the dash cooldown resets)
const SHARD_MAGNET := 150.0     # star shards fly to you inside this radius
const SHARD_DUST := 7.0
const SHARD_LIGHT := 2
const SHARD_LIFE := 9.0
const BURST_EVERY := 10         # every N combo fires a Starburst…
const BURST_R := 300.0          # …cutting one core on each nightmare this close
## Weak-point layout around a giant: [angle deg, radius × body radius]. A ring, so an orbit on the
## grapple sweeps through them; inner and outer spots so reeling in matters.
const RING := [[-90, 1.05], [-45, 1.5], [0, 1.05], [45, 1.5], [90, 1.05], [135, 1.5], [180, 1.05], [225, 1.5], [-67, 1.9], [113, 1.9]]

var rng: Rng
var kind := "battle"           # battle | elite | boss | training
var floor_n := 1
var duration := 60.0
var t := 0.0
var phase := "play"            # play | rewrite | done
var tools := {}
var perks: Array = []
var hp := 50
var max_hp := 50
var score := 0
var pay := 0
var combo := 0
var combo_t := 0.0
var glitch := 0.0
var glitch_tier := 0
var rewrites_left := 1
var rewrite_choices: Array = []
var rules := {}                # rule id -> seconds left (-1 = rest of shift)
var served := 0
var quota_n := 3
var angry := 0
var stress := 0
var mistakes := 0              # hits taken
var max_combo := 0
var best_customer := 0
var boss_defeated := false
var manual_spawn := false
var attacks_on := true         # training turns giant attacks off until taught
var walk_scale := 1.0
var pressure := 1.0            # specialty difficulty: giant speed, hit/stomp damage, spawn rate
var events: Array = []
var result := {}

# Player.
var pos := CENTER + Vector2(0, BASE_R + 90.0)
var vel := Vector2.ZERO
var move_dir := Vector2.ZERO   # joystick, length 0..1
var facing := Vector2(0, -1)
var hook := -1                 # giant uid or -1
var hook_pos := Vector2.ZERO
var rope_len := 0.0
var holding := false
var coffee := 100.0
var coffee_max := 100.0
var invuln := 0.0
var dash_cd := 0.0
var flown := 0.0               # distance flown (tutorial)
var dash_lock := 0.0           # seconds an aimed dash keeps homing on its weak point
var _dash_g := -1
var _dash_p := -1

var giants: Array = []
var shots: Array = []           # {pos, vel, life}
var shards: Array = []          # {pos, vel, life, kind: "dust" | "light"}
var bursts := 0
var _burst_pending := false

var _uid := 0
var _acc := 0.0
var _spawn_t := 1.0
var _schedule: Array = []       # [[time, giant_id], ...]
var _auto := {}
var _quota_flag := false
var _forgive := false

## opts: kind, floor, tools{}, perks[], hp, max_hp, seed, manual_spawn, overtime(bool), pressure(float)
func _init(opts: Dictionary = {}) -> void:
	rng = Rng.new(int(opts.get("seed", 1)))
	kind = String(opts.get("kind", "battle"))
	floor_n = int(opts.get("floor", 1))
	perks = Array(opts.get("perks", [])).duplicate()
	hp = int(opts.get("hp", 50))
	max_hp = int(opts.get("max_hp", 50))
	manual_spawn = bool(opts.get("manual_spawn", false))
	pressure = float(opts.get("pressure", 1.0))
	var tl: Dictionary = opts.get("tools", {})
	for id in Desk.TOOL_ORDER:
		tools[id] = int(tl.get(id, 1))
	match kind:
		"elite":
			duration = 75.0
			quota_n = 7 + (floor_n * 5) / 10
			_schedule = [[3.0, "courier"], [38.0, "courier"]]
		"boss":
			duration = 120.0
			quota_n = 0
			_schedule = [[2.0, "eternal_monday"]]
			_spawn_t = 12.0
		"training":
			duration = 9999.0
			quota_n = 1
		_:
			duration = 60.0
			quota_n = 4 + (floor_n * 6) / 10
	if bool(opts.get("overtime", false)) and kind != "training":
		quota_n += 1
	if has("overtime_clock"):
		duration += 10.0
	rewrites_left = 2 if has("rewrite_manual") else 1
	coffee_max = Desk.tool_val("tank", "cap", tools["tank"])
	coffee = coffee_max
	_forgive = has("undo_sticker")
	if has("glitch_crystal"):
		glitch = 40.0
		glitch_tier = _tier_of(glitch)
	if has("energy_drink"):
		_hurt(4)
	if has("auto_stamper"):
		_auto["auto_stamper"] = 8.0

func has(perk: String) -> bool:
	return perks.has(perk)

# ---------------------------------------------------------------- queries

func time_left() -> float:
	return maxf(0.0, duration - t)

func speed() -> float:
	return vel.length()

func slash_speed() -> float:
	var s := Desk.tool_val("blade", "slash", tools["blade"])
	if rules.has("free_coffee"):
		s *= 0.7
	return s

func rope_range() -> float:
	var r := Desk.tool_val("rope", "range", tools["rope"])
	return r * (1.25 if has("long_rope") else 1.0)

func pull_force() -> float:
	var p := Desk.tool_val("rope", "pull", tools["rope"]) * 0.45
	return p * (1.15 if has("long_rope") else 1.0)

func fly_speed() -> float:
	return FLY_SPEED * (1.4 if rules.has("low_gravity") else 1.0)

## Turbulence (glitch tier 1+): a slowly turning push.
func wind() -> Vector2:
	if glitch_tier < 1:
		return Vector2.ZERO
	return Vector2(cos(t * 0.6), sin(t * 0.9)) * 110.0

func pulling() -> bool:
	return holding and hook >= 0 and (coffee > 0.0 or rules.has("free_coffee"))

func dash_cost() -> float:
	return 0.0 if rules.has("free_coffee") else DASH_COST * (0.7 if has("energy_drink") else 1.0)

func can_dash() -> bool:
	return dash_cd <= 0.0 and coffee >= dash_cost()

func combo_mult() -> float:
	var step := 0.25 if has("combo_badge") else 0.15
	return minf(MAX_MULT, 1.0 + step * combo)

func glitch_mult() -> float:
	var m := 1.0
	if glitch >= 90.0:
		m = 2.0
	elif glitch >= 60.0:
		m = 1.5
	if glitch >= 60.0 and has("glitch_crystal"):
		m += 0.25
	if rules.has("double_pay"):
		m *= 2.0
	return m

func quota_met() -> bool:
	if kind == "boss":
		return boss_defeated
	return served >= quota_n

## Score thresholds for 2 and 3 stars (1 star = quota met).
func star_targets() -> Array:
	var fs := 1.0 + 0.15 * (floor_n - 1)
	match kind:
		"boss":
			var bf := 1.0 + 0.03 * (floor_n - 1)
			return [int(2800 * bf), int(4000 * bf)]
		"elite":
			return [int(1500 * fs), int(2500 * fs)]
	return [int(900 * fs), int(1500 * fs)]

func stars() -> int:
	if not quota_met():
		return 0
	var tg := star_targets()
	if score >= int(tg[1]):
		return 3
	if score >= int(tg[0]):
		return 2
	return 1

func find(uid: int):
	for g in giants:
		if int(g["uid"]) == uid:
			return g
	return null

func giant_pos(g: Dictionary) -> Vector2:
	return Vector2(float(g["x"]), float(g["y"]))

## Body radius on the map (weak points ring this).
func body_r(g: Dictionary) -> float:
	return float(g["h"]) * 0.28

## Map position of a weak point.
func point_pos(g: Dictionary, p: Dictionary) -> Vector2:
	return giant_pos(g) + Vector2(float(p["ox"]), float(p["oy"]))

func point_visible(g: Dictionary, p: Dictionary) -> bool:
	if g.get("special", "") == "blink":
		return fmod(float(g["age"]) + float(p["phase"]), 3.4) < 2.2
	return true

## The weak point that can be cut right now on an ordered giant (or null).
func next_ordered(g: Dictionary):
	var best = null
	for p in g["points"]:
		if p["alive"] and (best == null or int(p["order"]) < int(best["order"])):
			best = p
	return best

func point_active(g: Dictionary, p: Dictionary) -> bool:
	if not p["alive"] or not point_visible(g, p):
		return false
	if g["ordered"]:
		return next_ordered(g) == p
	return true

func alive_points(g: Dictionary) -> int:
	var n := 0
	for p in g["points"]:
		if p["alive"]:
			n += 1
	return n

## Giants the grapple can reach right now, nearest first.
func grapple_targets() -> Array:
	var out := []
	for g in giants:
		var d := giant_pos(g).distance_to(pos)
		if d <= rope_range() + body_r(g):
			out.append(g)
	out.sort_custom(func(a, b): return giant_pos(a).distance_to(pos) < giant_pos(b).distance_to(pos))
	return out

## Nearest cuttable weak point (any giant), or {} — used for dash auto-aim and the HUD.
func nearest_point(max_d: float, dir: Vector2 = Vector2.ZERO, max_deg: float = 180.0) -> Dictionary:
	var best := {}
	var best_d := max_d
	for g in giants:
		for p in g["points"]:
			if not point_active(g, p):
				continue
			var off := point_pos(g, p) - pos
			var d := off.length()
			if d > best_d or d < 1.0:
				continue
			if dir != Vector2.ZERO and off.normalized().dot(dir) < cos(deg_to_rad(max_deg)):
				continue
			best_d = d
			best = {"g": g, "p": p, "pos": point_pos(g, p)}
	return best

# ---------------------------------------------------------------- input

## Joystick direction (length 0..1). Persistent until changed.
func set_move(dir: Vector2) -> void:
	move_dir = dir.limit_length(1.0)
	if move_dir.length() > 0.2:
		facing = move_dir.normalized()

## Dash toward the stick (or facing). Auto-aims at a weak point close to that direction.
func dash() -> bool:
	if phase != "play":
		return false
	if not can_dash():
		events.append({"type": "tired", "at": pos})
		return false
	var dir := move_dir.normalized() if move_dir.length() > 0.2 else facing
	var tgt := nearest_point(DASH_AIM_R, dir, DASH_AIM_DEG)
	if tgt.is_empty() and move_dir.length() <= 0.2:
		tgt = nearest_point(DASH_AIM_R)   # stick released: aim at the closest point anywhere
	var aimed := not tgt.is_empty()
	if aimed:
		dir = (Vector2(tgt["pos"]) - pos).normalized()
	coffee = maxf(0.0, coffee - dash_cost())
	dash_cd = DASH_CD
	dash_lock = 0.0
	if aimed and hook < 0:
		# An aimed dash homes on its weak point at full speed, so it reliably slashes.
		_dash_g = int(tgt["g"]["uid"])
		_dash_p = tgt["g"]["points"].find(tgt["p"])
		dash_lock = minf(0.5, pos.distance_to(Vector2(tgt["pos"])) / DASH_SPEED + 0.12)
	var base := vel.dot(dir) if hook >= 0 else 0.0
	vel = dir * maxf(DASH_SPEED, base + DASH_SPEED * 0.6)
	facing = dir
	events.append({"type": "dash", "at": pos, "dir": dir, "aimed": aimed})
	return true

## Hold: hook the nearest giant in reach (preferring one in the stick direction) and reel in.
func grapple_press() -> bool:
	if phase != "play":
		return false
	holding = true
	var cands := grapple_targets()
	if cands.is_empty():
		events.append({"type": "miss", "at": pos + facing * rope_range() * 0.6})
		return false
	var pick: Dictionary = cands[0]
	if move_dir.length() > 0.2:
		var best_s := -1e9
		for g in cands:
			var off: Vector2 = giant_pos(g) - pos
			var s: float = off.normalized().dot(move_dir.normalized()) - off.length() / 1500.0
			if s > best_s:
				best_s = s
				pick = g
	hook = int(pick["uid"])
	hook_pos = giant_pos(pick)
	rope_len = maxf(body_r(pick) * 0.9, hook_pos.distance_to(pos))
	# A small free zip toward the giant, so a tap always does something.
	vel += (hook_pos - pos).normalized() * 220.0
	events.append({"type": "hook", "id": hook, "at": hook_pos})
	return true

func grapple_release() -> void:
	holding = false
	if hook >= 0:
		hook = -1
		events.append({"type": "release", "speed": speed()})

## Legacy names (training/tests): press = grapple, release = let go.
func release() -> void:
	grapple_release()

func choose_rewrite(rule: String) -> void:
	if phase != "rewrite" or not rewrite_choices.has(rule):
		return
	rewrite_choices = []
	rewrites_left -= 1
	glitch = GLITCH_AFTER_REWRITE
	glitch_tier = _tier_of(glitch)
	phase = "play"
	events.append({"type": "rule", "id": rule})
	match rule:
		"freeze":
			rules["freeze"] = 8.0
		"low_gravity":
			rules["low_gravity"] = 12.0
		"double_pay":
			rules["double_pay"] = -1.0
		"free_coffee":
			rules["free_coffee"] = 15.0
			coffee = coffee_max
		"auto_reply":
			rules["auto_reply"] = 15.0
			_auto["auto_reply"] = 0.5
		"mass_resolve":
			for g in giants.duplicate():
				for i in 2:
					if find(int(g["uid"])) != null:
						_auto_cut(g, "rule")

## Training/scripts: open the rewrite choice right now.
func force_rewrite(choices: Array) -> void:
	glitch = 100.0
	rewrites_left = maxi(1, rewrites_left)
	rewrite_choices = choices.duplicate()
	phase = "rewrite"
	holding = false
	hook = -1
	events.append({"type": "rewrite", "choices": rewrite_choices.duplicate()})

## Training/scripts: put a specific giant on the map. n = weak points (-1 = roll).
func spawn_giant(id: String, at: Vector2 = Vector2(-1, -1), n: int = -1) -> Dictionary:
	var g := _make(id, at if at.x >= 0.0 else _spawn_point(), n)
	giants.append(g)
	events.append({"type": "spawn", "uid": int(g["uid"])})
	return g

# ---------------------------------------------------------------- time

func tick(dt: float) -> void:
	if phase != "play":
		return
	_acc += dt
	while _acc >= STEP and phase == "play":
		_acc -= STEP
		_step(STEP)

func _step(dt: float) -> void:
	t += dt
	invuln = maxf(0.0, invuln - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	for r in rules.keys():
		if float(rules[r]) > 0.0:
			rules[r] = float(rules[r]) - dt
			if float(rules[r]) <= 0.0:
				rules.erase(r)
				events.append({"type": "rule_end", "id": r})
	if combo > 0:
		combo_t -= dt
		if combo_t <= 0.0:
			_break_combo("idle")
	_add_glitch(dt * (2.0 if has("overclock_chip") else 1.0) * (0.0 if kind == "training" else 1.0))
	_step_player(dt)
	if _burst_pending:
		_burst_pending = false
		_starburst()
	_step_giants(dt)
	_step_shots(dt)
	_step_shards(dt)
	_step_helpers(dt)
	if not manual_spawn:
		_step_spawns(dt)
	if not _quota_flag and kind != "boss" and kind != "training" and served >= quota_n:
		_quota_flag = true
		events.append({"type": "quota"})
	if hp <= 0:
		_finish("fired")
	elif boss_defeated:
		_finish("boss")
	elif t >= duration:
		_finish("time")
	elif phase == "play" and glitch >= 100.0 and rewrites_left > 0 and kind != "training":
		var n := 4 if has("rewrite_manual") else 3
		rewrite_choices = rng.sample(Desk.RULES.keys(), n)
		phase = "rewrite"
		events.append({"type": "rewrite", "choices": rewrite_choices.duplicate()})

func _step_player(dt: float) -> void:
	var p0 := pos
	var hg = find(hook) if hook >= 0 else null
	if hook >= 0 and hg == null:
		hook = -1
		events.append({"type": "snap"})
	var reel := pulling()
	if hook >= 0:
		hook_pos = giant_pos(hg)
		# On the rope: the stick pumps the swing, reeling pulls you in.
		vel += move_dir * FLY_ACCEL * 0.7 * dt
		if reel:
			var d := hook_pos - pos
			var dist := d.length()
			if dist > 1.0:
				vel += d / dist * pull_force() * dt
		vel *= 1.0 - 0.25 * dt
	else:
		var sp := vel.length()
		var lock_to := _dash_lock_target()
		if dash_lock > 0.0 and lock_to.x >= 0.0:
			dash_lock -= dt
			vel = (lock_to - pos).normalized() * maxf(sp, DASH_SPEED)
		elif sp > fly_speed() * 1.02:
			# Dashing: speed bleeds back toward cruising; the stick bends the path a little.
			var keep := maxf(fly_speed(), sp * exp(-DASH_DRAG * (0.6 if rules.has("low_gravity") else 1.0) * dt))
			var dir := vel / sp
			if move_dir.length() > 0.2:
				dir = dir.rotated(clampf(dir.angle_to(move_dir), -3.0 * dt, 3.0 * dt))
			vel = dir * keep
		else:
			vel = vel.move_toward(move_dir * fly_speed(), FLY_ACCEL * dt)
	if reel:
		if not rules.has("free_coffee"):
			coffee = maxf(0.0, coffee - DRAIN * (0.6 if has("energy_drink") else 1.0) * dt)
	else:
		var rg := Desk.tool_val("tank", "regen", tools["tank"]) * (2.0 if has("coffee_machine") else 1.0)
		if hook < 0 and vel.length() < fly_speed() * 0.5:
			rg *= 1.6   # hovering refills faster
		coffee = minf(coffee_max, coffee + rg * dt)
	vel += wind() * dt
	_magnet(dt)
	if vel.length() > MAX_SPEED:
		vel = vel.normalized() * MAX_SPEED
	pos += vel * dt
	if hook >= 0:
		var d2 := pos - hook_pos
		var dist2 := d2.length()
		if dist2 > rope_len and dist2 > 0.001:
			var n := d2 / dist2
			pos = hook_pos + n * rope_len
			var radial := vel.dot(n)
			if radial > 0.0:
				vel -= n * radial
		if reel:
			rope_len = maxf(body_r(hg) * 0.9, minf(rope_len, dist2))
	# Map bounds (soft bounce).
	for ax in 2:
		if pos[ax] < PR:
			pos[ax] = PR
			vel[ax] = absf(vel[ax]) * 0.3
		elif pos[ax] > W - PR:
			pos[ax] = W - PR
			vel[ax] = -absf(vel[ax]) * 0.3
	flown += pos.distance_to(p0)
	_check_cuts(p0, pos)

func _dash_lock_target() -> Vector2:
	if dash_lock <= 0.0:
		return Vector2(-1, -1)
	var gv: Variant = find(_dash_g)
	if gv == null:
		dash_lock = 0.0
		return Vector2(-1, -1)
	var g: Dictionary = gv
	if _dash_p < 0 or _dash_p >= g["points"].size() or not point_active(g, g["points"][_dash_p]):
		dash_lock = 0.0
		return Vector2(-1, -1)
	var tp := point_pos(g, g["points"][_dash_p])
	if tp.distance_to(pos) < 6.0:
		return pos + vel.normalized() * 40.0   # passing through: keep going straight
	return tp

## Cut assist: when flying fast enough, bend the flight path a little toward the nearest active
## weak point ahead, so near-misses become hits.
func _magnet(dt: float) -> void:
	var s := vel.length()
	if s < slash_speed() * 0.9:
		return
	var vd := vel / s
	var tgt := nearest_point(MAGNET_R, vd, 40.0)
	if tgt.is_empty():
		return
	var ang := vd.angle_to(Vector2(tgt["pos"]) - pos)
	vel = vel.rotated(clampf(ang, -2.5 * dt, 2.5 * dt))

func _check_cuts(a: Vector2, b: Vector2) -> void:
	var s := speed()
	var need := slash_speed()
	for g in giants.duplicate():
		if find(int(g["uid"])) == null:
			continue
		for p in g["points"]:
			if not p["alive"]:
				continue
			p["cd"] = maxf(0.0, float(p["cd"]) - STEP)
			if float(p["cd"]) > 0.0:
				continue
			var wp := point_pos(g, p)
			if Geometry2D.get_closest_point_to_segment(wp, a, b).distance_to(wp) > PR + WR + HIT_PAD:
				continue
			if not point_visible(g, p):
				continue
			if not point_active(g, p):
				p["cd"] = 0.6
				events.append({"type": "order", "uid": int(g["uid"]), "at": wp})
				continue
			var req := need * (1.25 if p["armored"] else 1.0)
			if s < req:
				p["cd"] = 0.6
				events.append({"type": "slow", "uid": int(g["uid"]), "at": wp, "speed": s, "need": req})
				continue
			_cut(g, p, s, need)
			if find(int(g["uid"])) == null:
				break

func _cut(g: Dictionary, p: Dictionary, s: float, need: float) -> void:
	var crit := s >= need * 1.6
	var dmg := 1 + (1 if crit and has("stamp_ink") else 0)
	p["hp"] = int(p["hp"]) - dmg
	p["cd"] = 0.35
	combo += 1
	combo_t = COMBO_WINDOW
	max_combo = maxi(max_combo, combo)
	# Flow: every cut refreshes the dash and refunds a little stardust, so cuts chain.
	dash_cd = 0.0
	coffee = minf(coffee_max, coffee + CUT_REFUND)
	if combo % BURST_EVERY == 0:
		_burst_pending = true
	var k := clampf(s / need, 1.0, 2.0)
	var m := CUT_SCORE * k * combo_mult() * glitch_mult() * (1.5 if crit else 1.0)
	if has("speed_folder"):
		m *= 1.0 + 0.5 * clampf((s - need) / need, 0.0, 1.0)
	var pts := int(round(m))
	score += pts
	var killed := int(p["hp"]) <= 0
	if killed:
		p["alive"] = false
	vel *= 0.94
	if int(g["uid"]) == _dash_g:
		dash_lock = minf(dash_lock, 0.06)   # carry through the point, then let the stick steer again
	events.append({"type": "cut", "uid": int(g["uid"]), "at": point_pos(g, p), "score": pts, "crit": crit, "killed": killed, "combo": combo})
	if alive_points(g) == 0:
		_resolve(g)

func _auto_cut(g: Dictionary, src: String) -> void:
	var target = next_ordered(g) if g["ordered"] else null
	if target == null:
		for p in g["points"]:
			if p["alive"]:
				target = p
				break
	if target == null:
		return
	target["hp"] = 0
	target["alive"] = false
	var pts := int(round(CUT_SCORE * glitch_mult()))
	score += pts
	events.append({"type": "auto", "uid": int(g["uid"]), "at": point_pos(g, target), "score": pts, "src": src})
	if alive_points(g) == 0:
		_resolve(g)

func _resolve(g: Dictionary) -> void:
	if g["boss"] and int(g["stage"]) < int(g["stages"]):
		_boss_stage(g)
		return
	var path := maxf(1.0, float(g["d0"]) - BASE_R)
	var frac := clampf((giant_pos(g).distance_to(CENTER) - BASE_R) / path, 0.0, 1.0)
	var m := RESOLVE_SCORE * float(g["score"]) * combo_mult() * glitch_mult() * (1.0 + 0.5 * frac)
	if g["vip"] and has("vip_card"):
		m *= 1.5
	var pts := int(round(m))
	score += pts
	best_customer = maxi(best_customer, pts)
	var got := 3 + (3 if has("lucky_cat") else 0) + (4 if g["vip"] else 0)
	pay += got
	served += 2 if (g["vip"] and not g["boss"]) else 1
	if has("smile"):
		hp = mini(max_hp, hp + 1)
	if g["boss"]:
		boss_defeated = true
	if hook == int(g["uid"]):
		hook = -1
	giants.erase(g)
	_drop_shards(giant_pos(g), 3 if g["vip"] else 2)
	events.append({"type": "resolve", "uid": int(g["uid"]), "id": g["id"], "x": float(g["x"]), "y": float(g["y"]), "h": float(g["h"]), "score": pts, "pay": got, "combo": combo})

## Starburst: one free cut on every nightmare near you.
func _starburst() -> void:
	var hit := 0
	for g in giants.duplicate():
		if find(int(g["uid"])) == null or giant_pos(g).distance_to(pos) > BURST_R + body_r(g):
			continue
		_auto_cut(g, "burst")
		hit += 1
	bursts += 1
	events.append({"type": "starburst", "at": pos, "n": hit, "combo": combo})

func _drop_shards(at: Vector2, n: int) -> void:
	for i in n:
		var a := rng.randf() * TAU
		var kind := "light" if (i == 0 and rng.randf() < 0.25) else "dust"
		shards.append({"pos": at + Vector2(cos(a), sin(a)) * 30.0, "vel": Vector2(cos(a), sin(a)) * (120.0 + 100.0 * rng.randf()), "life": SHARD_LIFE, "kind": kind})

func _step_shards(dt: float) -> void:
	for sd in shards.duplicate():
		sd["life"] = float(sd["life"]) - dt
		var sp: Vector2 = sd["pos"]
		var to := pos - sp
		var d := to.length()
		var v: Vector2 = sd["vel"]
		if d < SHARD_MAGNET:
			v = v.lerp(to.normalized() * maxf(520.0, speed() + 200.0), clampf(dt * 10.0, 0.0, 1.0))
		else:
			v *= exp(-3.0 * dt)
		sd["vel"] = v
		sd["pos"] = sp + v * dt
		if d < PR + 20.0:
			shards.erase(sd)
			if sd["kind"] == "light":
				hp = mini(max_hp, hp + SHARD_LIGHT)
			else:
				coffee = minf(coffee_max, coffee + SHARD_DUST)
			events.append({"type": "shard", "kind": sd["kind"], "at": pos})
		elif float(sd["life"]) <= 0.0:
			shards.erase(sd)

func _boss_stage(g: Dictionary) -> void:
	g["stage"] = int(g["stage"]) + 1
	var n := 5
	g["points"] = _roll_points(float(g["h"]), n, true, int(g["stage"]) >= 3)
	g["total"] = n
	_push_out(g, 150.0)
	var pts := int(round(RESOLVE_SCORE * 2.0 * combo_mult() * glitch_mult()))
	score += pts
	events.append({"type": "stage", "uid": int(g["uid"]), "stage": int(g["stage"]), "score": pts})
	for i in 2:
		var c := _make("monday_clone", _spawn_point(), 2)
		giants.append(c)
		events.append({"type": "spawn", "uid": int(c["uid"])})

func _push_out(g: Dictionary, d: float) -> void:
	var away := (giant_pos(g) - CENTER).normalized()
	if away == Vector2.ZERO:
		away = Vector2(1, 0)
	var np := CENTER + away * minf(SPAWN_R, giant_pos(g).distance_to(CENTER) + d)
	g["x"] = np.x
	g["y"] = np.y

func _walk_speed(g: Dictionary) -> float:
	if rules.has("freeze"):
		return 0.0
	var s := float(g["speed"]) * (1.08 + 0.07 * (floor_n - 1)) * walk_scale * pressure
	if has("zen_plant"):
		s *= 0.8
	if g["vip"] and has("vip_card"):
		s *= 0.75
	if glitch >= 60.0:
		s *= 1.15
	return s

func _step_giants(dt: float) -> void:
	for g in giants.duplicate():
		g["age"] = float(g["age"]) + dt
		var gp := giant_pos(g)
		var to_c := CENTER - gp
		if to_c.length() > 1.0:
			var np := gp + to_c.normalized() * _walk_speed(g) * dt
			g["x"] = np.x
			g["y"] = np.y
		if g.get("special", "") == "grows" and alive_points(g) > 0:
			g["grow_t"] = float(g["grow_t"]) - dt
			if float(g["grow_t"]) <= 0.0:
				g["grow_t"] = 6.0
				if alive_points(g) < 5:
					_grow(g)
		if attacks_on and not rules.has("freeze"):
			_step_attack(g, dt)
			if g.get("special", "") == "shoot":
				_step_shooter(g, dt)
		if giant_pos(g).distance_to(CENTER) <= BASE_R + body_r(g) * 0.5:
			_stomp(g)

func _step_attack(g: Dictionary, dt: float) -> void:
	var h := float(g["h"])
	var gp := giant_pos(g)
	if float(g["tele"]) > 0.0:
		g["tele"] = float(g["tele"]) - dt
		if float(g["tele"]) <= 0.0:
			var zc := gp + Vector2(g["zone"])
			events.append({"type": "swing", "uid": int(g["uid"]), "at": zc, "r": float(g["zone_r"])})
			if pos.distance_to(zc) <= float(g["zone_r"]) + PR:
				_hit_player(g, false, zc)
			g["attack_t"] = _attack_cd(g)
		return
	var reach := body_r(g) * 2.6
	g["attack_t"] = float(g["attack_t"]) - dt
	if pos.distance_to(gp) > reach + 60.0:
		return   # a loaded swat waits for you to come close
	if float(g["attack_t"]) <= 0.0:
		g["zone"] = (pos - gp).limit_length(reach)
		g["zone_r"] = h * (0.3 if not g["boss"] else 0.26)
		g["tele"] = 0.85 * (1.75 if has("intern_helper") else 1.0)
		g["tele_max"] = g["tele"]
		events.append({"type": "warn", "uid": int(g["uid"])})

func _attack_cd(g: Dictionary) -> float:
	if g["boss"]:
		return 3.6 + rng.randf() * 1.5
	return maxf(3.0, 5.6 - 0.28 * floor_n) + rng.randf() * 1.6

func _step_shooter(g: Dictionary, dt: float) -> void:
	var gp := giant_pos(g)
	if float(g["aim"]) > 0.0:
		g["aim"] = float(g["aim"]) - dt
		if float(g["aim"]) <= 0.0:
			var sp := 360.0 * (0.7 if has("intern_helper") else 1.0)
			shots.append({"pos": gp, "vel": (pos - gp).normalized() * sp, "life": 3.5})
			events.append({"type": "shoot", "uid": int(g["uid"]), "at": gp})
		return
	g["shot_t"] = float(g["shot_t"]) - dt
	if float(g["shot_t"]) <= 0.0 and pos.distance_to(gp) < 650.0:
		g["shot_t"] = 5.0 + rng.randf() * 1.5
		g["aim"] = 0.7
		events.append({"type": "aim", "uid": int(g["uid"])})

func _step_shots(dt: float) -> void:
	for s in shots.duplicate():
		s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * dt
		s["life"] = float(s["life"]) - dt
		if Vector2(s["pos"]).distance_to(pos) < PR + 16.0:
			shots.erase(s)
			_hit_player(null, true, Vector2(s["pos"]))
		elif float(s["life"]) <= 0.0:
			shots.erase(s)

func _step_helpers(dt: float) -> void:
	for h in _auto.keys():
		if h == "auto_reply" and not rules.has("auto_reply"):
			continue
		_auto[h] = float(_auto[h]) - dt
		if float(_auto[h]) > 0.0:
			continue
		_auto[h] = 8.0 if h == "auto_stamper" else 2.5
		var g = _front_giant()
		if g != null:
			_auto_cut(g, h)

## The giant closest to the Center (the most urgent threat).
func _front_giant():
	var best = null
	for g in giants:
		if best == null or giant_pos(g).distance_to(CENTER) < giant_pos(best).distance_to(CENTER):
			best = g
	return best

func _hit_player(g, small: bool, from: Vector2) -> void:
	if invuln > 0.0 or phase != "play":
		return
	invuln = 1.3
	var away := (pos - from).normalized()
	if away == Vector2.ZERO:
		away = -facing
	if _forgive:
		_forgive = false
		events.append({"type": "forgiven", "at": pos})
		return
	mistakes += 1
	var armor := Desk.tool_val("suit", "armor", tools["suit"])
	var dmg := int(round((3.0 + floor_n * 0.3 if small else 5.0 + floor_n * 0.7) * armor * pressure))
	_hurt(dmg)
	if not has("overclock_chip"):
		_add_glitch(GLITCH_HIT)
	_break_combo("hit")
	if hook >= 0:
		hook = -1
		events.append({"type": "snap"})
	vel = away * 560.0
	dash_lock = 0.0
	if g != null and g.get("special", "") == "armored":
		for p in g["points"]:
			if not p["alive"]:
				p["alive"] = true
				p["hp"] = int(p["max_hp"])
				events.append({"type": "restore", "uid": int(g["uid"])})
				break
	events.append({"type": "hurt", "at": pos, "dmg": dmg, "small": small})

func _stomp(g: Dictionary) -> void:
	var n := 6 + int(floor_n * 0.6) + (5 if g["vip"] else 0)
	if g["boss"]:
		n = 20
	n = int(round(n * pressure))
	if has("headphones"):
		n = int(ceil(n * 0.5))
	_hurt(n)
	angry += 1
	_add_glitch(GLITCH_STOMP)
	_break_combo("stomp")
	events.append({"type": "stomp", "uid": int(g["uid"]), "stress": n, "x": float(g["x"]), "y": float(g["y"])})
	if g["boss"]:
		_push_out(g, 420.0)
	else:
		if hook == int(g["uid"]):
			hook = -1
		giants.erase(g)

## A spawn point on the ring, away from the player and from other fresh giants.
func _spawn_point() -> Vector2:
	var best := CENTER + Vector2(SPAWN_R, 0)
	var best_s := -1e9
	for i in 6:
		var a := rng.randf() * TAU
		var p := CENTER + Vector2(cos(a), sin(a)) * SPAWN_R
		var s := minf(p.distance_to(pos), 700.0)
		for g in giants:
			s = minf(s, giant_pos(g).distance_to(p) * 1.2)
		if s > best_s:
			best_s = s
			best = p
	return best

func _step_spawns(dt: float) -> void:
	for s in _schedule.duplicate():
		if t >= float(s[0]):
			_schedule.erase(s)
			var g := _make(String(s[1]), _spawn_point(), -1)
			giants.append(g)
			events.append({"type": "spawn", "uid": int(g["uid"])})
	_spawn_t -= dt
	if _spawn_t > 0.0:
		return
	var cap := (3 + floor_n / 3) if kind != "boss" else 3
	if giants.size() >= cap:
		_spawn_t = 1.0
		return
	_spawn_t = _spawn_interval()
	var g2 := _make(_roll_giant(), _spawn_point(), -1)
	giants.append(g2)
	events.append({"type": "spawn", "uid": int(g2["uid"])})

func _spawn_interval() -> float:
	var base := maxf(4.5, 8.5 - 0.5 * (floor_n - 1))
	if kind == "elite":
		base *= 1.1
	elif kind == "boss":
		base = 14.0
	return base * (0.85 + rng.randf() * 0.3) / sqrt(pressure)

func _roll_giant() -> String:
	if kind == "boss":
		return "monday_clone"
	var w := {"monday_clone": 50, "late_notice": 18}
	if floor_n >= 2:
		w["intern"] = 16
		w["yesterday"] = 16
	if floor_n >= 3:
		w["printer"] = 16
	if floor_n >= 4:
		w["shredder"] = 14
	return rng.weighted(w)

func _spot_offset(h: float, si: int) -> Vector2:
	var sp: Array = RING[si]
	var r := h * 0.28 * float(sp[1])
	var a := deg_to_rad(float(sp[0]))
	return Vector2(cos(a), sin(a)) * r

func _roll_points(h: float, n: int, ordered: bool, armored: bool) -> Array:
	var spots := range(RING.size())
	rng.shuffle(spots)
	var out := []
	for i in mini(n, spots.size()):
		var off := _spot_offset(h, int(spots[i]))
		var hpv := 2 if armored else 1
		out.append({"ox": off.x, "oy": off.y, "hp": hpv, "max_hp": hpv, "armored": armored, "alive": true,
			"order": i + 1, "icon": Desk.TICKET_ICONS[rng.randi_range(0, Desk.TICKET_ICONS.size() - 1)],
			"phase": rng.randf() * 3.4, "cd": 0.0, "spot": spots[i]})
	return out

func _grow(g: Dictionary) -> void:
	var used := {}
	for p in g["points"]:
		if p["alive"]:
			used[int(p["spot"])] = true
	var free := []
	for i in RING.size():
		if not used.has(i):
			free.append(i)
	if free.is_empty():
		return
	var si: int = rng.pick(free)
	var off := _spot_offset(float(g["h"]), si)
	g["points"].append({"ox": off.x, "oy": off.y, "hp": 1, "max_hp": 1, "armored": false, "alive": true,
		"order": g["points"].size() + 1, "icon": "palm", "phase": 0.0, "cd": 0.0, "spot": si})
	g["total"] = int(g["total"]) + 1
	events.append({"type": "grow", "uid": int(g["uid"]), "at": point_pos(g, g["points"][-1])})

func _make(id: String, at: Vector2, n: int) -> Dictionary:
	var info: Dictionary = Desk.CUSTOMERS[id]
	_uid += 1
	var h := float(info["h"])
	if n < 0:
		n = rng.randi_range(int(info["points"][0]), int(info["points"][1]))
		if not info.get("vip", false):
			n += (1 if floor_n >= 4 else 0) + (1 if floor_n >= 8 else 0)
	var ordered := bool(info.get("ordered", false))
	var armored: bool = info.get("special", "") == "armored"
	return {"uid": _uid, "id": id, "x": at.x, "y": at.y, "d0": at.distance_to(CENTER), "h": h, "speed": float(info["speed"]), "score": float(info["score"]),
		"special": info.get("special", ""), "vip": bool(info.get("vip", false)), "boss": bool(info.get("boss", false)),
		"ordered": ordered, "stage": 1, "stages": int(info.get("stages", 1)),
		"points": _roll_points(h, n, ordered, armored), "total": n, "age": 0.0,
		"attack_t": 1.5 + rng.randf() * 1.5, "tele": 0.0, "tele_max": 1.1, "zone": Vector2.ZERO, "zone_r": 0.0,
		"shot_t": 2.5, "aim": 0.0, "grow_t": 6.0}

func _hurt(n: int) -> void:
	hp -= n
	stress += n

func _break_combo(why: String) -> void:
	if combo > 0:
		events.append({"type": "combo_break", "combo": combo, "why": why})
	combo = 0
	combo_t = 0.0

func _tier_of(g: float) -> int:
	if g >= 90.0:
		return 3
	if g >= 60.0:
		return 2
	if g >= 30.0:
		return 1
	return 0

func _add_glitch(v: float) -> void:
	glitch = clampf(glitch + v, 0.0, 100.0)
	var tier := _tier_of(glitch)
	if tier > glitch_tier:
		glitch_tier = tier
		events.append({"type": "glitch_tier", "tier": tier})
	elif tier < glitch_tier:
		glitch_tier = tier

func _finish(why: String) -> void:
	if phase == "done":
		return
	phase = "done"
	holding = false
	hook = -1
	move_dir = Vector2.ZERO
	var met := quota_met()
	var missing := 0
	if not met and kind != "boss" and kind != "training":
		missing = quota_n - served
		_hurt(4 * missing)
	elif not met and kind == "boss":
		_hurt(15)
	var bonus := 0
	if why == "boss":
		bonus = int(time_left() * 10.0)
		score += bonus
	result = {"why": why, "served": served, "quota": quota_n, "met": met, "stars": stars(), "score": score,
		"pay": pay, "stress": stress, "angry": angry, "mistakes": mistakes, "max_combo": max_combo,
		"best_customer": best_customer, "boss_defeated": boss_defeated, "time_bonus": bonus,
		"hp": hp, "missing": missing}
	events.append({"type": "end", "result": result})
