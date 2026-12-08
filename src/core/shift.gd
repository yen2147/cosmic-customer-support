extends RefCounted
## One shift of 巨型奧客來襲 — pure, deterministic, real-time swing-action logic (no nodes).
## The UI calls tick(dt) every frame and press(world_point)/release() on touch, then drains
## `events` to animate. Same seed + same inputs = same shift.
##
## Core loop: giants walk from the right toward the Customer Center on the left. Tap near a
## lamp, sign or a giant's head/shoulder to fire your rope; HOLD to reel in (burns coffee),
## RELEASE to fly. Fly THROUGH a glowing weak point faster than your blade's threshold to cut
## it. Cut all of a giant's weak points to resolve it. Cuts chain into a COMBO multiplier.
## Giants swat at you (red warning zone) and stomp the Center if they reach it: both cost Sanity.
## Time and hits raise Reality Glitch; at 100 you rewrite a law of physics for the shift.

const Desk = preload("res://src/data/desk.gd")
const Rng = preload("res://src/core/rng.gd")

const W := 1500.0
const GROUND := 760.0
const BASE_X := 150.0
const PR := 14.0               # player radius
const WR := 24.0               # weak point radius (drawn)
const HIT_PAD := 14.0          # extra cut reach beyond PR + WR (fingers are imprecise)
const TAP_RADIUS := 260.0      # tap within this of an in-range anchor = that anchor
const MAGNET_R := 150.0        # fast flight bends toward an active weak point this close
const GRAV := 1500.0
const STEP := 1.0 / 120.0
const DRAIN := 22.0            # coffee per second while reeling
const MAX_SPEED := 1750.0
const COMBO_WINDOW := 4.5
const MAX_MULT := 4.0
const GLITCH_HIT := 12.0
const GLITCH_STOMP := 10.0
const GLITCH_AFTER_REWRITE := 20.0
const CUT_SCORE := 12.0
const RESOLVE_SCORE := 40.0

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
var pos := Vector2(BASE_X + 70.0, GROUND - PR)
var vel := Vector2.ZERO
var hook := -1                 # anchor id or -1
var hook_pos := Vector2.ZERO
var rope_len := 0.0
var holding := false
var coffee := 100.0
var coffee_max := 100.0
var on_ground := true
var invuln := 0.0
var air_time := 0.0
var zip_cd := 0.0

var anchors_static: Array = []  # Vector2
var giants: Array = []
var shots: Array = []           # {pos, vel, life}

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
			quota_n = 5 + (floor_n * 4) / 10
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
			quota_n = 3 + (floor_n * 5) / 10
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
	_make_anchors()

func _make_anchors() -> void:
	anchors_static = [Vector2(40, 420), Vector2(120, 330)]
	var x := 260.0
	var hi := false   # first ring low, so one is always in reach from the start
	while x < W - 60.0:
		var y := (170.0 + rng.randf() * 120.0) if hi else (320.0 + rng.randf() * 130.0)
		anchors_static.append(Vector2(x + (rng.randf() - 0.5) * 50.0, y))
		x += 125.0 + rng.randf() * 45.0
		hi = not hi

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
	var p := Desk.tool_val("rope", "pull", tools["rope"])
	return p * (1.15 if has("long_rope") else 1.0)

func gravity() -> float:
	var g := GRAV
	if glitch_tier >= 1:
		g *= 1.0 + 0.2 * sin(t * 1.7)
	if rules.has("low_gravity"):
		g *= 0.4
	return g

func pulling() -> bool:
	return holding and hook >= 0 and (coffee > 0.0 or rules.has("free_coffee"))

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
			return [int(2600 * fs), int(4200 * fs)]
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

## World position of a weak point.
func point_pos(g: Dictionary, p: Dictionary) -> Vector2:
	return Vector2(float(g["x"]) + float(p["ox"]), GROUND - float(p["oy"]))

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

## Every rope anchor: [{id, pos, giant}] (giant = uid or -1).
func anchor_list() -> Array:
	var out := []
	for i in anchors_static.size():
		out.append({"id": i, "pos": anchors_static[i], "giant": -1})
	for g in giants:
		var h := float(g["h"])
		for k in Desk.GIANT_ANCHORS.size():
			var a: Vector2 = Desk.GIANT_ANCHORS[k]
			out.append({"id": 10000 + int(g["uid"]) * 4 + k, "pos": Vector2(float(g["x"]) + a.x * h, GROUND - a.y * h), "giant": int(g["uid"])})
	return out

func anchor_pos(id: int):
	if id < 10000:
		return anchors_static[id] if id >= 0 and id < anchors_static.size() else null
	var found = find((id - 10000) / 4)
	if not (found is Dictionary):
		return null
	var gd: Dictionary = found
	var a: Vector2 = Desk.GIANT_ANCHORS[(id - 10000) % 4]
	return Vector2(float(gd["x"]) + a.x * float(gd["h"]), GROUND - a.y * float(gd["h"]))

## Which anchor a tap at `at` would grab (-1 = none in range).
func pick_anchor(at: Vector2) -> int:
	## Finger-friendly: a tap never has to land ON a lamp. Any in-range anchor near the tap wins;
	## otherwise the in-range anchor best matching the tap's DIRECTION (wide cone); otherwise the
	## in-range anchor nearest the tap. Only "nothing in rope range at all" is a miss.
	var rr := rope_range()
	var near_id := -1
	var near_d := 1e9
	for a in anchor_list():
		var ap: Vector2 = a["pos"]
		if ap.distance_to(pos) > rr:
			continue
		var d := ap.distance_to(at)
		if d < near_d:
			near_d = d
			near_id = int(a["id"])
	if near_id < 0:
		return -1
	if near_d <= TAP_RADIUS:
		return near_id
	var dir := (at - pos).normalized()
	if dir != Vector2.ZERO:
		var best2 := -1
		var best_s := -1e9
		for a in anchor_list():
			var ap2: Vector2 = a["pos"]
			var dd := ap2.distance_to(pos)
			if dd > rr or dd < 30.0:
				continue
			var dt := (ap2 - pos).normalized().dot(dir)
			if dt < cos(deg_to_rad(70.0)):
				continue
			var s2 := dt - ap2.distance_to(at) / 2000.0
			if s2 > best_s:
				best_s = s2
				best2 = int(a["id"])
		if best2 >= 0:
			return best2
	return near_id

# ---------------------------------------------------------------- input

## Touch down at a world point: fire the rope. Holding keeps reeling in.
func press(at: Vector2) -> bool:
	if phase != "play":
		return false
	holding = true
	var id := pick_anchor(at)
	if id < 0:
		events.append({"type": "miss", "at": at})
		return false
	hook = id
	hook_pos = anchor_pos(id)
	rope_len = maxf(30.0, hook_pos.distance_to(pos))
	# Every hook gives a small free zip toward the anchor (0.5 s cooldown), so a tap always moves you.
	if zip_cd <= 0.0 and rope_len > 40.0:
		vel += (hook_pos - pos).normalized() * 330.0
		zip_cd = 0.5
	events.append({"type": "hook", "id": id, "at": hook_pos})
	return true

func release() -> void:
	holding = false
	if hook >= 0:
		hook = -1
		events.append({"type": "release", "speed": speed()})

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

## Training/scripts: put a specific giant on the field. n = weak points (-1 = roll).
func spawn_giant(id: String, x: float = -1.0, n: int = -1) -> Dictionary:
	var g := _make(id, x if x >= 0.0 else W - 70.0, n)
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
	zip_cd = maxf(0.0, zip_cd - dt)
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
	_step_giants(dt)
	_step_shots(dt)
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
	if hook >= 0:
		var ap = anchor_pos(hook)
		if ap == null:
			hook = -1
			events.append({"type": "snap"})
		else:
			hook_pos = ap
	var reel := pulling()
	if reel:
		var d := hook_pos - pos
		var dist := d.length()
		if dist > 1.0:
			vel += d / dist * pull_force() * dt
		if dist < 60.0:
			vel *= 1.0 - 3.0 * dt
		if not rules.has("free_coffee"):
			coffee = maxf(0.0, coffee - DRAIN * (0.6 if has("energy_drink") else 1.0) * dt)
	else:
		var rg := Desk.tool_val("tank", "regen", tools["tank"]) * (2.0 if has("coffee_machine") else 1.0)
		if on_ground:
			rg *= 2.0
		coffee = minf(coffee_max, coffee + rg * dt)
	vel.y += gravity() * dt
	vel *= 1.0 - 0.08 * dt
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
			rope_len = maxf(30.0, minf(rope_len, dist2))
	# World bounds.
	on_ground = false
	if pos.y >= GROUND - PR:
		pos.y = GROUND - PR
		if vel.y > 0.0:
			vel.y = 0.0
		vel.x *= 1.0 - minf(1.0, 7.0 * dt)
		on_ground = true
	if pos.y < 20.0:
		pos.y = 20.0
		vel.y = maxf(vel.y, 0.0)
	if pos.x < PR:
		pos.x = PR
		vel.x = absf(vel.x) * 0.3
	elif pos.x > W - PR:
		pos.x = W - PR
		vel.x = -absf(vel.x) * 0.3
	air_time = 0.0 if on_ground else air_time + dt
	_check_cuts(p0, pos)

## Cut assist: when flying fast enough, bend the flight path a little toward the nearest active
## weak point ahead, so near-misses become hits.
func _magnet(dt: float) -> void:
	var s := vel.length()
	if s < slash_speed() * 0.9:
		return
	var vd := vel / s
	var best := Vector2.ZERO
	var best_d := MAGNET_R
	for g in giants:
		for p in g["points"]:
			if not p["alive"] or not point_active(g, p) or not point_visible(g, p):
				continue
			var off := point_pos(g, p) - pos
			var d := off.length()
			if d < best_d and d > 1.0 and off.dot(vd) / d > cos(deg_to_rad(40.0)):
				best_d = d
				best = off
	if best == Vector2.ZERO:
		return
	var ang := vd.angle_to(best)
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
	var path := maxf(1.0, float(g["x0"]) - BASE_X)
	var frac := clampf((float(g["x"]) - BASE_X) / path, 0.0, 1.0)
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
	giants.erase(g)
	events.append({"type": "resolve", "uid": int(g["uid"]), "id": g["id"], "x": float(g["x"]), "h": float(g["h"]), "score": pts, "pay": got, "combo": combo})

func _boss_stage(g: Dictionary) -> void:
	g["stage"] = int(g["stage"]) + 1
	var n := 5
	g["points"] = _roll_points(float(g["h"]), n, true, int(g["stage"]) >= 3)
	g["total"] = n
	g["x"] = minf(W - 120.0, float(g["x"]) + 150.0)
	var pts := int(round(RESOLVE_SCORE * 2.0 * combo_mult() * glitch_mult()))
	score += pts
	events.append({"type": "stage", "uid": int(g["uid"]), "stage": int(g["stage"]), "score": pts})
	for i in 2:
		var c := _make("monday_clone", W - 60.0 - i * 120.0, 2)
		giants.append(c)
		events.append({"type": "spawn", "uid": int(c["uid"])})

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
		g["x"] = float(g["x"]) - _walk_speed(g) * dt
		var h := float(g["h"])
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
		if float(g["x"]) - h * 0.3 <= BASE_X:
			_stomp(g)

func _step_attack(g: Dictionary, dt: float) -> void:
	var h := float(g["h"])
	if float(g["tele"]) > 0.0:
		g["tele"] = float(g["tele"]) - dt
		if float(g["tele"]) <= 0.0:
			var zc := Vector2(float(g["x"]), GROUND) + Vector2(g["zone"])
			events.append({"type": "swing", "uid": int(g["uid"]), "at": zc, "r": float(g["zone_r"])})
			if pos.distance_to(zc) <= float(g["zone_r"]) + PR:
				_hit_player(g, false, zc)
			g["attack_t"] = _attack_cd(g)
		return
	var near := absf(pos.x - float(g["x"])) < h * 0.9 and pos.y > GROUND - h * 1.3
	if not near:
		return
	g["attack_t"] = float(g["attack_t"]) - dt
	if float(g["attack_t"]) <= 0.0:
		var rel := pos - Vector2(float(g["x"]), GROUND)
		g["zone"] = Vector2(clampf(rel.x, -0.45 * h, 0.45 * h), clampf(rel.y, -1.0 * h, -0.15 * h))
		g["zone_r"] = h * (0.3 if not g["boss"] else 0.26)
		g["tele"] = 1.0 * (1.5 if has("intern_helper") else 1.0)
		g["tele_max"] = g["tele"]
		events.append({"type": "warn", "uid": int(g["uid"])})

func _attack_cd(g: Dictionary) -> float:
	if g["boss"]:
		return 3.6 + rng.randf() * 1.5
	return maxf(3.8, 7.0 - 0.3 * floor_n) + rng.randf() * 2.0

func _step_shooter(g: Dictionary, dt: float) -> void:
	var h := float(g["h"])
	if float(g["aim"]) > 0.0:
		g["aim"] = float(g["aim"]) - dt
		if float(g["aim"]) <= 0.0:
			var from := Vector2(float(g["x"]), GROUND - h * 0.75)
			var sp := 360.0 * (0.7 if has("intern_helper") else 1.0)
			shots.append({"pos": from, "vel": (pos - from).normalized() * sp, "life": 3.5})
			events.append({"type": "shoot", "uid": int(g["uid"]), "at": from})
		return
	g["shot_t"] = float(g["shot_t"]) - dt
	if float(g["shot_t"]) <= 0.0 and absf(pos.x - float(g["x"])) < 650.0:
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
		elif float(s["life"]) <= 0.0 or Vector2(s["pos"]).y > GROUND:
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

func _front_giant():
	var best = null
	for g in giants:
		if best == null or float(g["x"]) < float(best["x"]):
			best = g
	return best

func _hit_player(g, small: bool, from: Vector2) -> void:
	if invuln > 0.0 or phase != "play":
		return
	invuln = 1.3
	var away := (pos - from).normalized()
	if away == Vector2.ZERO:
		away = Vector2(-1, 0)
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
	vel = away * 520.0 + Vector2(0, -260.0)
	if g != null and g.get("special", "") == "armored":
		for p in g["points"]:
			if not p["alive"]:
				p["alive"] = true
				p["hp"] = int(p["max_hp"])
				events.append({"type": "restore", "uid": int(g["uid"])})
				break
	events.append({"type": "hurt", "at": pos, "dmg": dmg, "small": small})

func _stomp(g: Dictionary) -> void:
	var n := 8 + floor_n + (6 if g["vip"] else 0)
	if g["boss"]:
		n = 20
	n = int(round(n * pressure))
	if has("headphones"):
		n = int(ceil(n * 0.5))
	_hurt(n)
	angry += 1
	_add_glitch(GLITCH_STOMP)
	_break_combo("stomp")
	events.append({"type": "stomp", "uid": int(g["uid"]), "stress": n, "x": float(g["x"])})
	if g["boss"]:
		g["x"] = minf(W - 120.0, float(g["x"]) + 420.0)
	else:
		if hook >= 0 and hook >= 10000 and (hook - 10000) / 4 == int(g["uid"]):
			hook = -1
		giants.erase(g)

func _step_spawns(dt: float) -> void:
	for s in _schedule.duplicate():
		if t >= float(s[0]):
			_schedule.erase(s)
			var g := _make(String(s[1]), W - 70.0, -1)
			giants.append(g)
			events.append({"type": "spawn", "uid": int(g["uid"])})
	_spawn_t -= dt
	if _spawn_t > 0.0:
		return
	var cap := (3 + floor_n / 3) if kind != "boss" else 3
	if giants.size() >= cap:
		_spawn_t = 1.0
		return
	for g in giants:
		if float(g["x"]) > W - 220.0:
			_spawn_t = 0.8
			return
	_spawn_t = _spawn_interval()
	var g2 := _make(_roll_giant(), W - 70.0, -1)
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

func _roll_points(h: float, n: int, ordered: bool, armored: bool) -> Array:
	var spots := range(Desk.SPOTS.size())
	rng.shuffle(spots)
	var out := []
	for i in mini(n, spots.size()):
		var sp: Vector2 = Desk.SPOTS[spots[i]]
		var hpv := 2 if armored else 1
		out.append({"ox": sp.x * h, "oy": sp.y * h, "hp": hpv, "max_hp": hpv, "armored": armored, "alive": true,
			"order": i + 1, "icon": Desk.TICKET_ICONS[rng.randi_range(0, Desk.TICKET_ICONS.size() - 1)],
			"phase": rng.randf() * 3.4, "cd": 0.0, "spot": spots[i]})
	return out

func _grow(g: Dictionary) -> void:
	var used := {}
	for p in g["points"]:
		if p["alive"]:
			used[int(p["spot"])] = true
	var free := []
	for i in Desk.SPOTS.size():
		if not used.has(i):
			free.append(i)
	if free.is_empty():
		return
	var si: int = rng.pick(free)
	var sp: Vector2 = Desk.SPOTS[si]
	var h := float(g["h"])
	g["points"].append({"ox": sp.x * h, "oy": sp.y * h, "hp": 1, "max_hp": 1, "armored": false, "alive": true,
		"order": g["points"].size() + 1, "icon": "palm", "phase": 0.0, "cd": 0.0, "spot": si})
	g["total"] = int(g["total"]) + 1
	events.append({"type": "grow", "uid": int(g["uid"]), "at": point_pos(g, g["points"][-1])})

func _make(id: String, x: float, n: int) -> Dictionary:
	var info: Dictionary = Desk.CUSTOMERS[id]
	_uid += 1
	var h := float(info["h"])
	if n < 0:
		n = rng.randi_range(int(info["points"][0]), int(info["points"][1]))
		if not info.get("vip", false):
			n += (1 if floor_n >= 4 else 0) + (1 if floor_n >= 8 else 0)
	var ordered := bool(info.get("ordered", false))
	var armored: bool = info.get("special", "") == "armored"
	return {"uid": _uid, "id": id, "x": x, "x0": x, "h": h, "speed": float(info["speed"]), "score": float(info["score"]),
		"special": info.get("special", ""), "vip": bool(info.get("vip", false)), "boss": bool(info.get("boss", false)),
		"ordered": ordered, "stage": 1, "stages": int(info.get("stages", 1)),
		"points": _roll_points(h, n, ordered, armored), "total": n, "age": 0.0,
		"attack_t": 2.5 + rng.randf() * 2.0, "tele": 0.0, "tele_max": 1.1, "zone": Vector2.ZERO, "zone_r": 0.0,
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
