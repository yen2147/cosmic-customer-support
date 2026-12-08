extends RefCounted
## A simulated player for tests and balance (v0.8 top-down flight).
## Every `think` seconds it decides: dodge a red swat zone or a paper wad; otherwise pick the most
## urgent giant (closest to the Center, weighted by distance to itself), fly toward one of its weak
## points and DASH through it from close range; sometimes it grapples a giant with several points
## left and orbits it, pumping the stick tangentially.
## Skill knobs: think (reaction time), err (aim error, px at 200 px), skill (good decisions).

const Rng = preload("res://src/core/rng.gd")

var think := 0.25
var err := 30.0
var skill := 1.0
var rng: Rng
var _t := 0.0
var _orbit_t := 0.0
var _orbit_dir := 1.0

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
	if _orbit_t > 0.0:
		_orbit_t -= dt
		if sh.hook >= 0:
			# Pump the swing: push the stick along the orbit's tangent.
			var r: Vector2 = sh.pos - sh.hook_pos
			sh.set_move(r.orthogonal().normalized() * _orbit_dir)
		if _orbit_t <= 0.0 or sh.hook < 0:
			_orbit_t = 0.0
			sh.grapple_release()
	_t -= dt
	if _t > 0.0:
		return
	_t = think * (0.7 + 0.6 * rng.randf())
	decide(sh)

func _jitter(dir: Vector2) -> Vector2:
	return dir.rotated((rng.randf() - 0.5) * 2.0 * err / 200.0)

func _danger(sh) -> Variant:
	for g in sh.giants:
		if float(g["tele"]) > 0.0:
			var zc: Vector2 = sh.giant_pos(g) + Vector2(g["zone"])
			if sh.pos.distance_to(zc) < float(g["zone_r"]) + 60.0:
				return zc
	for s in sh.shots:
		var sp: Vector2 = s["pos"]
		if sp.distance_to(sh.pos) < 170.0 and Vector2(s["vel"]).dot(sh.pos - sp) > 0.0:
			return sp
	return null

func decide(sh) -> void:
	var dz = _danger(sh)
	# Humans miss some warnings while focused on a target (novices more often).
	if dz != null and rng.randf() > 0.45 + 0.5 * skill:
		dz = null
	if dz != null:
		if _orbit_t > 0.0:
			_orbit_t = 0.0
			sh.grapple_release()
		var away: Vector2 = (sh.pos - Vector2(dz)).normalized()
		if away == Vector2.ZERO:
			away = Vector2(1, 0)
		sh.set_move(_jitter(away))
		if sh.can_dash() and rng.randf() < skill:
			sh.dash()
		return
	if _orbit_t > 0.0:
		return
	if sh.coffee < sh.coffee_max * 0.5 and rng.randf() < skill:
		for sd in sh.shards:
			var to_s: Vector2 = Vector2(sd["pos"]) - sh.pos
			if to_s.length() < 320.0:
				sh.set_move(_jitter(to_s.normalized()))
				return
	var g = _target_giant(sh)
	if g == null:
		# Nothing to do: drift back toward the Center and rest.
		var home: Vector2 = sh.CENTER + Vector2(0, 220) - sh.pos
		sh.set_move(home.normalized() * clampf(home.length() / 200.0, 0.0, 1.0))
		return
	var gp: Vector2 = sh.giant_pos(g)
	var alive: int = sh.alive_points(g)
	# Orbit play: skilled players grapple a giant with several points and swing around it.
	if alive >= 3 and not g["ordered"] and sh.coffee > sh.coffee_max * 0.5 and sh.pos.distance_to(gp) < sh.rope_range() and rng.randf() < skill * 0.45:
		if sh.grapple_press():
			_orbit_dir = 1.0 if rng.randf() < 0.5 else -1.0
			_orbit_t = 1.0 + rng.randf() * 0.8
			return
	var tp = _target_point(sh, g)
	if tp == null:
		sh.set_move((gp - sh.pos).normalized())
		return
	var to: Vector2 = Vector2(tp) - sh.pos
	var d := to.length()
	if d < 230.0 and sh.can_dash():
		if rng.randf() < skill:
			sh.set_move(_jitter(to.normalized()))
		else:
			sh.set_move(to.normalized().rotated((rng.randf() - 0.5) * 1.6))   # misjudged
		sh.dash()
		return
	if d < 230.0:
		# Out of coffee: hang back a little and wait for a refill.
		sh.set_move(-to.normalized() * 0.4)
		return
	sh.set_move(_jitter(to.normalized()))

func _target_giant(sh):
	var best = null
	var best_s := 1e9
	for g in sh.giants:
		var gp: Vector2 = sh.giant_pos(g)
		var s: float = gp.distance_to(sh.CENTER) * 0.6 + gp.distance_to(sh.pos)
		if s < best_s:
			best_s = s
			best = g
	return best

func _target_point(sh, g):
	var best = null
	var bd := 1e9
	for p in g["points"]:
		if sh.point_active(g, p):
			var pp: Vector2 = sh.point_pos(g, p)
			var d: float = pp.distance_to(sh.pos)
			if d < bd:
				bd = d
				best = pp
	if best == null and g["ordered"]:
		var nx = sh.next_ordered(g)
		if nx != null:
			best = sh.point_pos(g, nx)
	return best
