extends RefCounted
## A simulated player for tests and balance. Every `think` seconds it plans: for each anchor in
## range it simulates "tap there, hold" with the real rope physics and looks for a path that
## flies through a weak point fast enough, then releases right after the planned cut.
## Skill knobs: think (reaction time), err (tap error in px; also jitters release timing).
## It also dodges red warning zones and printer wads.

const Rng = preload("res://src/core/rng.gd")

var think := 0.25
var err := 30.0
var skill := 1.0     # chance a planned swing is judged right (humans misjudge paths)
var rng: Rng
var _t := 0.0
var _held := 0.0
var _release_at := -1.0

func _init(think_s: float = 0.25, err_px: float = 30.0, seed_value: int = 7, skill_p: float = 1.0) -> void:
	think = think_s
	err = err_px
	skill = skill_p
	rng = Rng.new(seed_value)

## Play a whole shift; returns the shift's result dict.
static func play(sh, think_s: float = 0.25, err_px: float = 30.0, seed_value: int = 7, skill_p: float = 1.0) -> Dictionary:
	var b = load("res://src/core/swing_bot.gd").new(think_s, err_px, seed_value, skill_p)
	var guard := 0
	while sh.phase != "done" and guard < 200000:
		guard += 1
		if sh.phase == "rewrite":
			sh.choose_rewrite(b.pick_rule(sh))
			continue
		b.update(sh, 1.0 / 30.0)
		sh.tick(1.0 / 30.0)
		sh.events.clear()
	return sh.result

func pick_rule(sh) -> String:
	for r in ["mass_resolve", "freeze", "double_pay", "auto_reply", "free_coffee", "low_gravity"]:
		if sh.rewrite_choices.has(r):
			return r
	return sh.rewrite_choices[0]

func update(sh, dt: float) -> void:
	if sh.hook >= 0:
		_held += dt
		if _release_at >= 0.0 and _held >= _release_at:
			sh.release()
			_release_at = -1.0
	else:
		_held = 0.0
	_t -= dt
	if _t > 0.0:
		return
	_t = think * (0.7 + 0.6 * rng.randf())
	decide(sh)

func _tap(sh, at: Vector2, release_after: float) -> void:
	var a := rng.randf() * TAU
	if sh.holding:
		sh.release()
	if sh.press(at + Vector2(cos(a), sin(a)) * err * rng.randf()):
		_held = 0.0
		_release_at = release_after + (rng.randf() - 0.5) * err / 400.0 if release_after >= 0.0 else -1.0

func _danger(sh) -> Variant:
	for g in sh.giants:
		if float(g["tele"]) > 0.0:
			var zc: Vector2 = Vector2(float(g["x"]), sh.GROUND) + Vector2(g["zone"])
			if sh.pos.distance_to(zc) < float(g["zone_r"]) + 50.0:
				return zc
	for s in sh.shots:
		var sp: Vector2 = s["pos"]
		if sp.distance_to(sh.pos) < 160.0 and Vector2(s["vel"]).dot(sh.pos - sp) > 0.0:
			return sp
	return null

func decide(sh) -> void:
	var dz = _danger(sh)
	if dz != null:
		_escape(sh, dz)
		return
	if sh.hook >= 0 and _release_at >= 0.0:
		return   # following a plan
	var plan := _plan(sh)
	if not plan.is_empty():
		if rng.randf() > skill:
			# Misjudged: grab a nearby anchor instead and hope.
			var alts := []
			for a in sh.anchor_list():
				var ap0: Vector2 = a["pos"]
				if ap0 != plan["anchor"] and ap0.distance_to(plan["anchor"]) < 220.0 and ap0.distance_to(sh.pos) <= sh.rope_range():
					alts.append(ap0)
			if not alts.is_empty():
				_tap(sh, rng.pick(alts), 0.4 + rng.randf() * 0.4)
				return
		_tap(sh, plan["anchor"], plan["t"] + 0.05)
		return
	if sh.hook >= 0 and sh.holding and _held > 0.9:
		sh.release()
	# Reposition: a high static anchor ~340 px from the front target, for a run-up.
	var tp = _front_target(sh)
	if tp == null:
		return
	var best = null
	var best_s := 1e9
	for a in sh.anchor_list():
		var ap: Vector2 = a["pos"]
		if ap.distance_to(sh.pos) > sh.rope_range() * 0.95 or int(a["giant"]) >= 0:
			continue
		var s2: float = absf(ap.distance_to(tp) - 340.0) + (0.0 if ap.y < Vector2(tp).y else 150.0) + ap.distance_to(sh.pos) * 0.2
		if s2 < best_s:
			best_s = s2
			best = ap
	if best != null and sh.hook < 0 and (sh.on_ground or sh.vel.y > 0.0):
		_tap(sh, best, 0.6)

func _plan(sh) -> Dictionary:
	var targets := []
	var gs: Array = sh.giants.duplicate()
	gs.sort_custom(func(a, b): return float(a["x"]) < float(b["x"]))
	for gi in mini(2, gs.size()):
		var g: Dictionary = gs[gi]
		for p in g["points"]:
			if sh.point_active(g, p):
				targets.append({"pos": sh.point_pos(g, p), "v": sh._walk_speed(g), "need": sh.slash_speed() * (1.25 if p["armored"] else 1.0), "pri": gi})
	if targets.is_empty():
		return {}
	var best := {}
	var best_s := 1e9
	for a in sh.anchor_list():
		var ap: Vector2 = a["pos"]
		if ap.distance_to(sh.pos) > sh.rope_range():
			continue
		for tg in targets:
			if Vector2(tg["pos"]).distance_to(sh.pos) > 700.0:
				continue
			var tt := _sim(sh, ap, tg["pos"], float(tg["v"]), float(tg["need"]))
			if tt < 0.0:
				continue
			var s: float = tt + 0.6 * int(tg["pri"])
			if s < best_s:
				best_s = s
				best = {"anchor": ap, "t": tt}
	return best

## Simulate tap-and-hold on `ap`; returns seconds until the path cuts the target, or -1.
func _sim(sh, ap: Vector2, tp: Vector2, tv: float, need: float) -> float:
	var p: Vector2 = sh.pos
	var v: Vector2 = sh.vel
	var L := maxf(30.0, ap.distance_to(p))
	if sh.zip_cd <= 0.0 and L > 40.0:
		v += (ap - p).normalized() * 330.0
	var coffee: float = sh.coffee
	var free: bool = sh.rules.has("free_coffee")
	var dt := 1.0 / 60.0
	var g: float = sh.gravity()
	var pf: float = sh.pull_force()
	var reach: float = sh.PR + sh.WR + sh.HIT_PAD - 6.0
	for i in 66:
		var tt := (i + 1) * dt
		var d := ap - p
		var dist := d.length()
		if coffee > 0.0 or free:
			if dist > 1.0:
				v += d / dist * pf * dt
			if not free:
				coffee -= sh.DRAIN * dt
		v.y += g * dt
		var p0 := p
		p += v * dt
		var d2 := p - ap
		var dd := d2.length()
		if dd > L and dd > 0.001:
			var n := d2 / dd
			p = ap + n * L
			var radial := v.dot(n)
			if radial > 0.0:
				v -= n * radial
		L = maxf(30.0, minf(L, dd))
		if p.y > sh.GROUND - sh.PR:
			return -1.0
		var tgt := tp - Vector2(tv * tt, 0.0)
		if Geometry2D.get_closest_point_to_segment(tgt, p0, p).distance_to(tgt) <= reach and v.length() >= need * 1.08:
			return tt
		if dd < 45.0:
			return -1.0
	return -1.0

func _front_target(sh):
	var front = null
	for g in sh.giants:
		if front == null or float(g["x"]) < float(front["x"]):
			front = g
	if front == null:
		return null
	for p in front["points"]:
		if sh.point_active(front, p):
			return sh.point_pos(front, p)
	var nx = sh.next_ordered(front) if front["ordered"] else null
	if nx != null:
		return sh.point_pos(front, nx)
	for p in front["points"]:
		if p["alive"]:
			return sh.point_pos(front, p)
	return null

func _escape(sh, from: Vector2) -> void:
	var best = null
	var best_d := -1.0
	for a in sh.anchor_list():
		var ap: Vector2 = a["pos"]
		if ap.distance_to(sh.pos) > sh.rope_range() * 0.95 or int(a["giant"]) >= 0:
			continue
		var d := ap.distance_to(from)
		if d > best_d:
			best_d = d
			best = ap
	if best != null:
		_tap(sh, best, 0.45)
