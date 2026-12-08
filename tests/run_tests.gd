extends SceneTree
## Headless test runner:  godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed. Swing-engine tests live here; run-level tests in test_run.gd.

const Shift = preload("res://src/core/shift.gd")
const Bot = preload("res://src/core/swing_bot.gd")
const Desk = preload("res://src/data/desk.gd")
const Meta = preload("res://src/data/meta.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Rng = preload("res://src/core/rng.gd")

var passed := 0
var failed := 0
var failures: Array = []
var current := ""

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var suites := [
		"test_data_integrity", "test_flight", "test_dash", "test_flow", "test_grapple", "test_spawns", "test_cut", "test_slow", "test_ordered", "test_armored",
		"test_combo", "test_attacks", "test_stomp", "test_glitch_rewrite", "test_rules", "test_perks", "test_specials",
		"test_boss", "test_quota_stars", "test_determinism", "test_fuzz", "test_bot_shifts", "test_assist_pressure",
	]
	for name in suites:
		current = name
		call(name)
	var extra = load("res://tests/test_run.gd")
	if extra != null:
		var ext = extra.new()
		ext.runner = self
		for name in ext.SUITES:
			current = name
			ext.call(name)
	var dt := Time.get_ticks_msec() - t0
	print("")
	print("==== TESTS: %d passed, %d failed (%.1fs) ====" % [passed, failed, dt / 1000.0])
	for f in failures:
		print("  FAIL ", f)
	quit(0 if failed == 0 else 1)

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		failures.append("[%s] %s" % [current, msg])

## A quiet shift for unit tests: no automatic arrivals, giants don't attack unless asked.
func quiet(opts: Dictionary = {}):
	var o := {"kind": "battle", "floor": 1, "seed": 5, "manual_spawn": true, "hp": 50, "max_hp": 50}
	for k in opts.keys():
		o[k] = opts[k]
	var sh = Shift.new(o)
	sh.attacks_on = false
	return sh

func types(sh) -> Array:
	var out := []
	for e in sh.events:
		out.append(e["type"])
	return out

func run(sh, secs: float) -> void:
	var t := 0.0
	while t < secs and sh.phase == "play":
		sh.tick(1.0 / 60.0)
		t += 1.0 / 60.0

## Put the player just left of a weak point, flying right at `v` px/s through it.
func fly_through(sh, g: Dictionary, p: Dictionary, v: float) -> void:
	var wp: Vector2 = sh.point_pos(g, p)
	sh.pos = wp - Vector2(40, 0)
	sh.vel = Vector2(v, 0)
	sh.tick(Shift.STEP * 6.0)

func first_alive(g: Dictionary) -> Dictionary:
	for p in g["points"]:
		if p["alive"]:
			return p
	return {}

func test_data_integrity() -> void:
	for id in Desk.CUSTOMERS.keys():
		var c: Dictionary = Desk.CUSTOMERS[id]
		check(PixelArt.has_sprite(String(c["sprite"])), "giant sprite exists: " + id)
		check(float(c["h"]) > 100.0 and int(c["points"][0]) <= int(c["points"][1]), "giant numbers sane: " + id)
		check(c.has("name_en") and c.has("tip_en"), "giant translated: " + id)
	for id in Desk.PERKS.keys():
		var p: Dictionary = Desk.PERKS[id]
		check(PixelArt.tex(String(p["icon"])) != null, "perk icon: " + id)
		check(p.has("desc_en") and p["rarity"] in ["common", "uncommon", "rare", "starter"], "perk data: " + id)
	for id in Desk.RULES.keys():
		check(PixelArt.tex(String(Desk.RULES[id]["icon"])) != null and Desk.RULES[id].has("desc_en"), "rule data: " + id)
	for id in Desk.TOOL_ORDER:
		check(Desk.TOOLS.has(id) and Desk.TOOLS[id].has("desc_en"), "gear data: " + id)
	check(Desk.tool_val("blade", "slash", 1) > Desk.tool_val("blade", "slash", 3), "blade upgrades lower the threshold")
	for k in Desk.TRACK_KITS.keys():
		for p in Desk.TRACK_KITS[k]["perks"]:
			check(Desk.PERKS.has(p), "kit perk exists " + p)
		for t in Desk.TRACK_KITS[k]["tools"].keys():
			check(Desk.TOOLS.has(t), "kit gear exists " + t)
	for k in Meta.TRACKS.keys():
		check(Desk.TOOLS.has(Meta.TRACKS[k]["tool"]) and Desk.PERKS.has(Meta.TRACKS[k]["perk"]), "meta track refs valid " + k)
	for tw in Desk.TWIST_PERKS.values():
		check(Desk.PERKS.has(tw), "twist perk exists " + tw)

const SPOT := Vector2(1200, 500)     # a quiet spot 700 px north of the Center

## Spawn a standing giant (speed 0) at `at`.
func G(sh, id: String, n: int = -1, at: Vector2 = SPOT) -> Dictionary:
	var g: Dictionary = sh.spawn_giant(id, at, n)
	g["speed"] = 0.0
	return g

func test_flight() -> void:
	var sh = quiet()
	check(sh.pos.distance_to(sh.CENTER) < 300.0, "player starts next to the Center")
	var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for d in dirs:
		var s = quiet()
		var p0: Vector2 = s.pos
		s.set_move(Vector2(d).normalized())
		run(s, 1.0)
		var moved: Vector2 = s.pos - p0
		check(moved.length() > 200.0 and moved.normalized().dot(Vector2(d).normalized()) > 0.95, "flies in direction %s" % str(d))
		check(s.facing.dot(Vector2(d).normalized()) > 0.99, "facing follows the stick %s" % str(d))
	var c = quiet()
	c.set_move(Vector2(1, 0))
	run(c, 1.5)
	check(absf(c.speed() - c.fly_speed()) < 10.0, "cruising speed = fly_speed")
	c.set_move(Vector2.ZERO)
	run(c, 0.6)
	check(c.speed() < 5.0, "letting go of the stick hovers")
	var e = quiet()
	e.pos = Vector2(40, 40)
	e.set_move(Vector2(-1, -1).normalized())
	run(e, 2.0)
	check(e.pos.x >= e.PR - 0.01 and e.pos.y >= e.PR - 0.01, "map edge stops you")
	check(e.flown > 0.0, "distance flown tracked")

func test_dash() -> void:
	var sh = quiet()
	sh.set_move(Vector2(1, 0))
	var c0: float = sh.coffee
	check(sh.dash() and types(sh).has("dash"), "dash fires")
	check(sh.speed() >= sh.DASH_SPEED - 1.0 and sh.coffee < c0, "dash = burst of speed, costs coffee")
	check(not sh.dash(), "dash has a cooldown")
	run(sh, 1.5)
	check(sh.speed() < sh.fly_speed() * 1.1, "dash speed bleeds back to cruising")
	var t = quiet()
	t.coffee = 0.0
	t.events.clear()
	check(not t.dash() and types(t).has("tired"), "no coffee = no dash")
	# Auto-aim: a weak point 40° off the stick direction gets the dash.
	var a = quiet()
	var g: Dictionary = G(a, "monday_clone", 1)
	var wp: Vector2 = a.point_pos(g, g["points"][0])
	a.pos = wp + Vector2(-200, 0).rotated(deg_to_rad(40))
	a.set_move(Vector2(1, 0))
	a.events.clear()
	a.dash()
	check(a.vel.normalized().dot((wp - a.pos).normalized()) > 0.999 and a.events[-1]["aimed"], "dash auto-aims at a nearby weak point")
	run(a, 0.4)
	check(not g["points"][0]["alive"] or a.find(int(g["uid"])) == null, "an aimed dash cuts")
	var b = quiet()
	var g2: Dictionary = G(b, "monday_clone", 1)
	var wp2: Vector2 = b.point_pos(g2, g2["points"][0])
	b.pos = wp2 + Vector2(-200, 0)
	b.set_move(Vector2(-1, 0))   # pushing away from it
	b.dash()
	check(b.vel.x < 0.0, "no auto-aim behind you")

## v0.9 flow mechanics: cut refresh, star shards, Starburst.
func test_flow() -> void:
	# Every cut resets the dash cooldown and refunds stardust.
	var a = quiet()
	var g: Dictionary = G(a, "monday_clone", 3)
	var wp: Vector2 = a.point_pos(g, g["points"][0])
	a.pos = wp + Vector2(-200, 0)
	a.set_move(Vector2(1, 0))
	a.coffee = 50.0
	a.dash()
	var after_dash: float = a.coffee
	var cut_seen := false
	for i in 40:
		a.tick(1.0 / 60.0)
		if types(a).has("cut"):
			cut_seen = true
			break
		a.events.clear()
	check(cut_seen, "flow: aimed dash cuts")
	check(a.dash_cd == 0.0 and a.can_dash(), "flow: a cut refreshes the dash at once")
	check(a.coffee >= after_dash + a.CUT_REFUND - 0.01, "flow: a cut refunds stardust")
	# Purified nightmares drop star shards; flying close collects them.
	var b = quiet()
	var g2: Dictionary = G(b, "monday_clone", 1)
	b._auto_cut(g2, "test")
	check(b.find(int(g2["uid"])) == null and b.shards.size() == 2, "shards: a purified nightmare drops 2 shards")
	var v = quiet()
	var g3: Dictionary = G(v, "courier", 5)
	for i in 5:
		v._auto_cut(g3, "test")
	check(v.shards.size() == 3, "shards: a constellation whale drops 3")
	b.coffee = 10.0
	b.hp = 30
	b.pos = (Vector2(b.shards[0]["pos"]) + Vector2(b.shards[1]["pos"])) * 0.5 + Vector2(0, 50)
	b.events.clear()
	var got := 0
	for i in 120:
		b.tick(1.0 / 60.0)
		for e in b.events:
			if e["type"] == "shard":
				got += 1
		b.events.clear()
	check(got == 2 and b.shards.is_empty(), "shards: magnetize and collect")
	check(b.coffee > 10.0 or b.hp > 30, "shards: give stardust or Dream Light")
	var e2 = quiet()
	var g4: Dictionary = G(e2, "monday_clone", 1)
	e2._auto_cut(g4, "test")
	e2.pos = Vector2(200, 200)
	run(e2, e2.SHARD_LIFE + 0.5)
	check(e2.shards.is_empty(), "shards: uncollected shards fade away")
	var kinds := {}
	for seed in 60:
		var r = quiet({"seed": seed})
		var gg: Dictionary = G(r, "monday_clone", 1)
		r._auto_cut(gg, "test")
		for sd in r.shards:
			kinds[sd["kind"]] = true
	check(kinds.has("dust") and kinds.has("light"), "shards: both kinds drop")
	# Starburst every 10 combo: one free cut on each nearby nightmare.
	var c = quiet()
	var near1: Dictionary = G(c, "monday_clone", 3, c.pos + Vector2(150, 0))
	var near2: Dictionary = G(c, "monday_clone", 3, c.pos + Vector2(-150, 60))
	var far: Dictionary = G(c, "monday_clone", 3, c.pos + Vector2(0, -900))
	c.combo = c.BURST_EVERY - 1
	c._cut(near1, near1["points"][0], c.slash_speed(), c.slash_speed())
	c.events.clear()
	c.tick(1.0 / 60.0)
	var burst := false
	for e in c.events:
		if e["type"] == "starburst":
			burst = true
	check(burst and c.bursts == 1, "starburst fires at %d combo" % c.BURST_EVERY)
	check(c.alive_points(near2) == 2 and c.alive_points(far) == 3, "starburst cuts nearby nightmares only")
	check(c.alive_points(near1) == 1, "starburst also cuts the giant you just hit")

func test_grapple() -> void:
	var sh = quiet()
	sh.events.clear()
	check(not sh.grapple_press() and types(sh).has("miss"), "nothing in reach: miss")
	sh.grapple_release()
	var s = quiet()
	var g: Dictionary = G(s, "monday_clone", 3)
	var gp: Vector2 = s.giant_pos(g)
	s.pos = gp + Vector2(0, s.rope_range() * 0.8)
	s.events.clear()
	check(s.grapple_press() and s.hook == int(g["uid"]) and types(s).has("hook"), "grapple hooks a giant in reach")
	var c0: float = s.coffee
	var d0: float = s.pos.distance_to(gp)
	run(s, 0.6)
	check(s.pos.distance_to(gp) < d0 - 30.0, "holding reels you in")
	check(s.coffee < c0, "holding burns coffee")
	check(s.pos.distance_to(gp) <= s.rope_len + 2.0, "rope length respected")
	# Orbit: pushing the stick sideways swings you around the giant.
	var a0: float = (s.pos - gp).angle()
	s.set_move((s.pos - gp).orthogonal().normalized())
	run(s, 0.8)
	check(absf(angle_difference(a0, (s.pos - gp).angle())) > 0.6, "stick sideways = orbit around the giant")
	g["x"] = float(g["x"]) + 40.0
	s.tick(Shift.STEP)
	check(is_equal_approx(s.hook_pos.x, float(g["x"])), "rope follows a walking giant")
	s.grapple_release()
	check(s.hook < 0 and not s.holding and types(s).has("release"), "release lets go")
	var c1: float = s.coffee
	run(s, 1.0)
	check(s.coffee > c1, "coffee refills when not reeling")
	var z = quiet()
	G(z, "monday_clone", 2)
	z.pos = SPOT + Vector2(0, 200)
	z.coffee = 0.0
	z.grapple_press()
	check(not z.pulling(), "no reeling without coffee")
	# Stick direction picks between two giants in reach.
	var p = quiet()
	var left: Dictionary = G(p, "monday_clone", 2, SPOT + Vector2(-260, 0))
	var right: Dictionary = G(p, "monday_clone", 2, SPOT + Vector2(300, 0))
	p.pos = SPOT
	p.set_move(Vector2(1, 0))
	p.grapple_press()
	check(p.hook == int(right["uid"]), "stick direction picks the giant")
	p.grapple_release()
	p.set_move(Vector2.ZERO)
	p.grapple_press()
	check(p.hook == int(left["uid"]), "no stick: nearest giant")
	var h = quiet()
	G(h, "monday_clone", 2)
	h.pos = SPOT + Vector2(0, 200)
	h.grapple_press()
	h._hit_player(null, true, h.pos)
	check(h.hook < 0, "hit cuts the rope")
	check(h.HIT_PAD > 0.0, "touch assist constants set")

func test_spawns() -> void:
	var sh = Shift.new({"kind": "battle", "floor": 3, "seed": 9, "hp": 999, "max_hp": 999})
	run(sh, 12.0)
	check(sh.giants.size() >= 2, "giants arrive over time")
	var sides := {}
	var ok := true
	for g in sh.giants:
		var d: float = sh.giant_pos(g).distance_to(sh.CENTER)
		ok = ok and d <= sh.SPAWN_R + 1.0 and d < float(g["d0"]) + 1.0
		var a: float = (sh.giant_pos(g) - sh.CENTER).angle()
		sides[int(floor((a + PI) / (PI / 2.0))) % 4] = true
	check(ok, "giants start on the ring and walk inward")
	var s2 = Shift.new({"kind": "battle", "floor": 9, "seed": 4, "hp": 999, "max_hp": 999})
	var all_sides := {}
	for i in 40:
		var p: Vector2 = s2._spawn_point()
		all_sides[int(floor(((p - s2.CENTER).angle() + PI) / (PI / 2.0))) % 4] = true
	check(all_sides.size() == 4, "giants come from every side")

func test_cut() -> void:
	var sh = quiet()
	var g: Dictionary = G(sh, "monday_clone", 2)
	var p = first_alive(g)
	sh.events.clear()
	fly_through(sh, g, p, 900.0)
	check(not p["alive"], "fast fly-through cuts the weak point")
	check(types(sh).has("cut") and sh.score > 0, "cut scores")
	check(sh.combo == 1, "cut starts a combo")
	var p2 = first_alive(g)
	sh.events.clear()
	fly_through(sh, g, p2, 900.0)
	check(sh.find(int(g["uid"])) == null, "last weak point resolves the giant")
	check(types(sh).has("resolve") and sh.served == 1 and sh.pay > 0, "resolve: served + pay")
	check(sh.best_customer > 0, "best giant tracked")
	# Vertical (any-direction) passes cut too.
	var v = quiet()
	var gv: Dictionary = G(v, "monday_clone", 1)
	var wp: Vector2 = v.point_pos(gv, gv["points"][0])
	v.pos = wp + Vector2(0, 40)
	v.vel = Vector2(0, -900)
	v.tick(Shift.STEP * 6.0)
	check(v.find(int(gv["uid"])) == null, "a pass from below cuts")

func test_slow() -> void:
	var sh = quiet()
	var g: Dictionary = G(sh, "monday_clone", 1)
	var p = first_alive(g)
	sh.events.clear()
	fly_through(sh, g, p, 200.0)
	check(p["alive"], "slow fly-through does not cut")
	check(types(sh).has("slow"), "slow feedback")
	check(sh.combo == 0, "no combo from a slow pass")
	check(sh.slash_speed() > sh.FLY_SPEED, "cruising alone is too slow: you must dash or swing")

func test_ordered() -> void:
	var sh = quiet()
	var g: Dictionary = G(sh, "courier")
	check(g["ordered"] and g["points"].size() == 5, "courier: 5 ordered weak points")
	var second: Dictionary = {}
	for p in g["points"]:
		if int(p["order"]) == 2:
			second = p
	sh.events.clear()
	fly_through(sh, g, second, 900.0)
	check(second["alive"] and types(sh).has("order"), "wrong order is refused")
	var first = sh.next_ordered(g)
	check(int(first["order"]) == 1, "next ordered = #1")
	first["cd"] = 0.0
	fly_through(sh, g, first, 900.0)
	check(not first["alive"], "#1 cuts")
	check(int(sh.next_ordered(g)["order"]) == 2, "then #2 is next")
	for i in 4:
		var nx = sh.next_ordered(g)
		nx["cd"] = 0.0
		fly_through(sh, g, nx, 900.0)
	check(sh.find(int(g["uid"])) == null and sh.served == 2, "VIP resolved counts 2")

func test_armored() -> void:
	var sh = quiet()
	var g: Dictionary = G(sh, "shredder", 1)
	var p = first_alive(g)
	check(p["armored"] and int(p["hp"]) == 2, "shredder points armored hp2")
	var need: float = sh.slash_speed()
	sh.events.clear()
	fly_through(sh, g, p, need * 1.1)
	check(int(p["hp"]) == 2 and types(sh).has("slow"), "armor needs extra speed")
	p["cd"] = 0.0
	fly_through(sh, g, p, need * 1.4)
	check(int(p["hp"]) == 1 and p["alive"], "first cut chips armor")
	p["cd"] = 0.0
	fly_through(sh, g, p, need * 1.4)
	check(sh.find(int(g["uid"])) == null, "second cut breaks it")

func test_combo() -> void:
	var sh = quiet()
	var g: Dictionary = G(sh, "monday_clone", 4)
	for i in 3:
		fly_through(sh, g, first_alive(g), 900.0)
	check(sh.combo == 3 and sh.max_combo == 3, "combo counts cuts")
	check(is_equal_approx(sh.combo_mult(), 1.0 + 0.15 * 3), "combo multiplier")
	sh.events.clear()
	sh.pos = sh.CENTER + Vector2(0, 300)
	sh.vel = Vector2.ZERO
	run(sh, Shift.COMBO_WINDOW + 0.2)
	check(sh.combo == 0 and types(sh).has("combo_break"), "combo expires when you stop cutting")

func test_attacks() -> void:
	var sh = quiet()
	sh.attacks_on = true
	var g: Dictionary = G(sh, "monday_clone", 2)
	var gp: Vector2 = sh.giant_pos(g)
	var stand: Vector2 = gp + Vector2(sh.body_r(g) * 1.6, 0)
	sh.pos = stand
	sh.vel = Vector2.ZERO
	sh.hp = 40
	g["attack_t"] = 0.0
	sh.events.clear()
	sh.tick(Shift.STEP * 2.0)
	check(float(g["tele"]) > 0.0 and types(sh).has("warn"), "giant telegraphs a swat when you're close")
	var zc: Vector2 = gp + Vector2(g["zone"])
	check(sh.pos.distance_to(zc) < float(g["zone_r"]), "zone is placed where you are")
	var t := 0.0
	while t < 1.4:
		sh.pos = stand
		sh.vel = Vector2.ZERO
		sh.tick(1.0 / 60.0)
		t += 1.0 / 60.0
	check(sh.hp < 40 and sh.mistakes == 1, "standing in the red zone hurts")
	check(sh.glitch >= Shift.GLITCH_HIT, "getting hit raises glitch")
	check(sh.invuln > 0.0, "brief invulnerability after a hit")
	var s2 = quiet()
	s2.attacks_on = true
	var g2: Dictionary = G(s2, "monday_clone", 2)
	s2.pos = s2.giant_pos(g2) + Vector2(s2.body_r(g2) * 1.6, 0)
	g2["attack_t"] = 0.0
	s2.tick(Shift.STEP * 2.0)
	s2.pos = s2.giant_pos(g2) + Vector2(0, 600)
	s2.vel = Vector2.ZERO
	run(s2, 1.3)
	check(s2.hp == 50 and s2.mistakes == 0, "dodging the zone avoids damage")
	var far = quiet()
	far.attacks_on = true
	var g3: Dictionary = G(far, "monday_clone", 2)
	g3["attack_t"] = 0.0
	far.pos = far.giant_pos(g3) + Vector2(0, 700)
	run(far, 0.5)
	check(float(g3["tele"]) <= 0.0, "far away = no swat")
	var s3 = quiet({"perks": ["undo_sticker"]})
	s3._hit_player(null, false, s3.pos + Vector2(10, 0))
	check(s3.hp == 50 and types(s3).has("forgiven"), "undo sticker forgives the first hit")
	s3.invuln = 0.0
	s3._hit_player(null, false, s3.pos + Vector2(10, 0))
	check(s3.hp < 50, "second hit counts")
	var s4 = quiet({"tools": {"suit": 3}})
	s4._hit_player(null, false, s4.pos)
	var s5 = quiet()
	s5._hit_player(null, false, s5.pos)
	check(50 - s4.hp < 50 - s5.hp, "stress suit lowers damage")

func test_stomp() -> void:
	var sh = quiet()
	var g: Dictionary = sh.spawn_giant("monday_clone", sh.CENTER + Vector2(230, 0), 2)
	sh.events.clear()
	run(sh, 3.0)
	check(sh.find(int(g["uid"])) == null and types(sh).has("stomp"), "giant reaching the Center stomps")
	check(sh.hp < 50 and sh.angry == 1, "stomp costs sanity")
	var s2 = quiet({"perks": ["headphones"]})
	s2.spawn_giant("monday_clone", s2.CENTER + Vector2(0, -230), 2)
	run(s2, 3.0)
	check(50 - s2.hp < 50 - sh.hp, "headphones halve stomps")

func test_glitch_rewrite() -> void:
	var sh = quiet()
	sh.events.clear()
	check(sh.wind() == Vector2.ZERO, "no turbulence when calm")
	sh._add_glitch(31.0)
	check(sh.glitch_tier == 1 and types(sh).has("glitch_tier"), "tier 1 at 30")
	check(sh.wind().length() > 50.0, "tier 1 = turbulence")
	sh._add_glitch(30.0)
	check(sh.glitch_tier == 2 and is_equal_approx(sh.glitch_mult(), 1.5), "tier 2 score ×1.5")
	sh._add_glitch(30.0)
	check(sh.glitch_tier == 3 and is_equal_approx(sh.glitch_mult(), 2.0), "tier 3 ×2")
	sh._add_glitch(20.0)
	sh.tick(Shift.STEP)
	check(sh.phase == "rewrite" and sh.rewrite_choices.size() == 3, "100 glitch opens a rewrite")
	var t0: float = sh.t
	sh.tick(1.0)
	check(is_equal_approx(sh.t, t0), "time stops during the rewrite")
	sh.choose_rewrite(sh.rewrite_choices[0])
	check(sh.phase == "play" and sh.rewrites_left == 0 and sh.glitch == Shift.GLITCH_AFTER_REWRITE, "choosing resumes")
	sh._add_glitch(100.0)
	sh.tick(Shift.STEP)
	check(sh.phase == "play", "no rewrites left = no more rewrites")
	var s2 = quiet({"perks": ["rewrite_manual"]})
	s2._add_glitch(100.0)
	s2.tick(Shift.STEP)
	check(s2.rewrite_choices.size() == 4 and s2.rewrites_left == 2, "manual: +1 choice, +1 rewrite")

func _rule_shift(rule: String):
	var sh = quiet()
	sh.force_rewrite([rule])
	sh.choose_rewrite(rule)
	return sh

func test_rules() -> void:
	var sh = _rule_shift("freeze")
	var g: Dictionary = sh.spawn_giant("monday_clone", SPOT, 2)
	run(sh, 2.0)
	check(sh.giant_pos(g) == SPOT, "time stop freezes giants")
	run(sh, 7.0)
	check(not sh.rules.has("freeze"), "time stop ends")
	var s2 = _rule_shift("low_gravity")
	check(s2.fly_speed() > Shift.FLY_SPEED * 1.3, "weightless: faster flight")
	var s3 = _rule_shift("double_pay")
	check(is_equal_approx(s3.glitch_mult(), 2.0), "double pay")
	var s4 = _rule_shift("free_coffee")
	G(s4, "monday_clone", 2)
	s4.pos = SPOT + Vector2(0, 220)
	s4.grapple_press()
	var c0: float = s4.coffee
	run(s4, 0.5)
	check(is_equal_approx(s4.coffee, c0) and s4.slash_speed() < Desk.tool_val("blade", "slash", 1), "free coffee: no drain, lower threshold")
	check(s4.dash_cost() == 0.0, "free coffee: free dashes")
	var s5 = _rule_shift("auto_reply")
	G(s5, "monday_clone", 3)
	s5.events.clear()
	run(s5, 3.5)
	check(types(s5).has("auto"), "auto-reply cuts weak points")
	var s6 = quiet()
	var g6: Dictionary = G(s6, "monday_clone", 3)
	s6.force_rewrite(["mass_resolve"])
	s6.choose_rewrite("mass_resolve")
	check(s6.alive_points(g6) == 1, "mass resolution removes 2 weak points")

func test_perks() -> void:
	var base = quiet()
	var g0: Dictionary = base.spawn_giant("monday_clone", SPOT, 2)
	var zen = quiet({"perks": ["zen_plant"]})
	var g1: Dictionary = zen.spawn_giant("monday_clone", SPOT, 2)
	check(is_equal_approx(zen._walk_speed(g1), base._walk_speed(g0) * 0.8), "zen plant slows giants")
	check(is_equal_approx(quiet({"perks": ["long_rope"]}).rope_range(), base.rope_range() * 1.25), "retractable badge range")
	check(quiet({"perks": ["energy_drink"]}).hp == 46, "energy drink costs 4 sanity")
	check(quiet({"perks": ["glitch_crystal"]}).glitch == 40.0, "glitch crystal starts at 40")
	check(quiet({"perks": ["overtime_clock"]}).duration == base.duration + 10.0, "overtime clock")
	var cb = quiet({"perks": ["combo_badge"]})
	cb.combo = 4
	check(is_equal_approx(cb.combo_mult(), 2.0), "combo badge")
	var a = quiet()
	var b = quiet({"perks": ["coffee_machine"]})
	a.coffee = 0.0
	b.coffee = 0.0
	run(a, 1.0)
	run(b, 1.0)
	check(b.coffee > a.coffee * 1.8, "coffee machine doubles refill")
	var e = quiet({"perks": ["energy_drink"]})
	var n = quiet()
	for s in [e, n]:
		G(s, "monday_clone", 2)
		s.pos = SPOT + Vector2(0, 220)
		s.grapple_press()
	run(e, 0.5)
	run(n, 0.5)
	check(e.coffee > n.coffee, "energy drink burns less coffee")
	check(e.dash_cost() < n.dash_cost(), "energy drink: cheaper dashes")
	var au = quiet({"perks": ["auto_stamper"]})
	var ga: Dictionary = G(au, "monday_clone", 3)
	au.events.clear()
	run(au, 8.5)
	check(types(au).has("auto") and au.alive_points(ga) == 2, "auto-stamper cuts every 8 s")
	var si = quiet({"perks": ["stamp_ink"]})
	var gs: Dictionary = G(si, "shredder", 1)
	fly_through(si, gs, first_alive(gs), si.slash_speed() * 1.7)
	check(si.find(int(gs["uid"])) == null, "extra ink crit breaks armor in one cut")
	var sm = quiet({"perks": ["smile", "lucky_cat"]})
	sm.hp = 40
	var gm: Dictionary = G(sm, "monday_clone", 1)
	fly_through(sm, gm, first_alive(gm), 900.0)
	check(sm.hp == 41 and sm.pay == 6, "smile heals, lucky cat pays")
	var sf = quiet({"perks": ["speed_folder"]})
	var nf = quiet()
	var gf: Dictionary = G(sf, "monday_clone", 2)
	var gn: Dictionary = G(nf, "monday_clone", 2)
	fly_through(sf, gf, first_alive(gf), 1300.0)
	fly_through(nf, gn, first_alive(gn), 1300.0)
	check(sf.score > nf.score, "speed folder bonus")
	var ih = quiet({"perks": ["intern_helper"]})
	ih.attacks_on = true
	var gi: Dictionary = G(ih, "monday_clone", 2)
	ih.pos = ih.giant_pos(gi) + Vector2(ih.body_r(gi) * 1.6, 0)
	gi["attack_t"] = 0.0
	ih.tick(Shift.STEP * 2.0)
	check(float(gi["tele_max"]) >= 1.45, "intern helper lengthens warnings")
	var vc = quiet({"perks": ["vip_card"]})
	var gv: Dictionary = vc.spawn_giant("courier", SPOT)
	var gb: Dictionary = base.spawn_giant("courier", SPOT)
	check(vc._walk_speed(gv) < base._walk_speed(gb), "vip card slows VIPs")

func test_specials() -> void:
	var sh = quiet()
	var gi: Dictionary = G(sh, "intern", 2)
	run(sh, 6.5)
	check(sh.alive_points(gi) == 3, "intern grows a weak point")
	var s2 = quiet()
	s2.attacks_on = true
	var gp: Dictionary = G(s2, "printer", 2)
	s2.pos = s2.giant_pos(gp) + Vector2(0, 450)
	s2.events.clear()
	var seen_t := {}
	var t := 0.0
	while t < 4.0:
		s2.tick(1.0 / 60.0)
		t += 1.0 / 60.0
		for ev in s2.events:
			seen_t[ev["type"]] = true
		s2.events.clear()
	check(seen_t.has("aim") and seen_t.has("shoot"), "printer aims and fires")
	var s3 = quiet()
	var gy: Dictionary = G(s3, "yesterday", 2)
	var p = gy["points"][0]
	var seen := {}
	for i in 40:
		gy["age"] = i * 0.1
		seen[s3.point_visible(gy, p)] = true
	check(seen.size() == 2, "yesterday's weak points blink")
	var s4 = quiet()
	var gl: Dictionary = s4.spawn_giant("late_notice", SPOT)
	var gm: Dictionary = s4.spawn_giant("monday_clone", SPOT)
	check(s4._walk_speed(gl) > s4._walk_speed(gm) * 1.5, "late notice walks fast")

func test_boss() -> void:
	var sh = quiet({"kind": "boss"})
	var b: Dictionary = sh.spawn_giant("eternal_monday", SPOT)
	check(b["boss"] and int(b["stages"]) == 3, "boss has 3 stages")
	sh.events.clear()
	var guard := 0
	while sh.find(int(b["uid"])) != null and guard < 60:
		guard += 1
		sh._auto_cut(b, "test")
	check(types(sh).count("stage") == 2, "boss goes through stages")
	check(sh.boss_defeated, "boss defeated after stage 3")
	check(sh.giants.size() >= 4, "each stage summons clones")
	sh.tick(Shift.STEP)
	check(sh.phase == "done" and sh.result["why"] == "boss", "boss win ends the shift")
	check(int(sh.result["time_bonus"]) > 0, "early boss win = time bonus")
	var s2 = quiet({"kind": "boss"})
	var b2: Dictionary = s2.spawn_giant("eternal_monday", s2.CENTER + Vector2(s2.BASE_R + 560.0 * 0.28 * 0.5 + 3.0, 0))
	run(s2, 1.0)
	check(s2.find(int(b2["uid"])) != null and s2.hp <= 30 and s2.giant_pos(b2).distance_to(s2.CENTER) > 400.0, "boss stomp pushes it back")

func test_quota_stars() -> void:
	var sh = quiet()
	sh.served = sh.quota_n
	sh.score = 0
	check(sh.stars() == 1, "quota met = 1 star")
	sh.score = sh.star_targets()[1]
	check(sh.stars() == 3, "high score = 3 stars")
	var s2 = quiet()
	s2.served = s2.quota_n - 2
	s2.t = s2.duration
	s2.tick(Shift.STEP)
	check(s2.phase == "done" and s2.result["missing"] == 2 and s2.hp == 42, "missed quota costs 4 per giant")
	var hi = Shift.new({"kind": "battle", "floor": 9})
	var lo = Shift.new({"kind": "battle", "floor": 1})
	check(hi.quota_n > lo.quota_n and hi.star_targets()[0] > lo.star_targets()[0], "later floors ask more")
	check(Shift.new({"kind": "battle", "overtime": true}).quota_n == lo.quota_n + 1, "overtime +1 quota")

func test_determinism() -> void:
	var a = Shift.new({"kind": "battle", "floor": 3, "seed": 99, "hp": 999, "max_hp": 999})
	var b = Shift.new({"kind": "battle", "floor": 3, "seed": 99, "hp": 999, "max_hp": 999})
	var ra: Dictionary = Bot.play(a, 0.3, 40.0, 5, 0.7)
	var rb: Dictionary = Bot.play(b, 0.3, 40.0, 5, 0.7)
	check(JSON.stringify(ra) == JSON.stringify(rb), "same seed + same inputs = same shift")
	check(a.pos == b.pos, "same final position")

func test_fuzz() -> void:
	for s in 24:
		var kind: String = ["battle", "elite", "boss"][s % 3]
		var sh = Shift.new({"kind": kind, "floor": 1 + s % 9, "seed": 700 + s, "hp": 60, "max_hp": 60,
			"perks": Desk.PERKS.keys().slice(s % 6, s % 6 + 5), "tools": {"blade": 1 + s % 3, "rope": 1 + (s / 3) % 3}})
		var r := Rng.new(s)
		var guard := 0
		var ok := true
		while sh.phase != "done" and guard < 20000:
			guard += 1
			if sh.phase == "rewrite":
				sh.choose_rewrite(sh.rewrite_choices[r.randi_range(0, sh.rewrite_choices.size() - 1)])
			if r.chance(0.1):
				sh.set_move(Vector2(r.randf() * 2.0 - 1.0, r.randf() * 2.0 - 1.0))
			if r.chance(0.05):
				sh.dash()
			if r.chance(0.04):
				sh.grapple_press()
			elif r.chance(0.05):
				sh.grapple_release()
			sh.tick(1.0 / 30.0)
			sh.events.clear()
			if sh.pos.x < 0.0 or sh.pos.x > sh.W or sh.pos.y < 0.0 or sh.pos.y > sh.W or is_nan(sh.pos.x) or is_nan(sh.pos.y):
				ok = false
		check(ok, "player stays in the world (fuzz %d)" % s)
		check(sh.phase == "done", "fuzz shift %d finishes" % s)
		check(sh.result.has("stars") and sh.result.has("score"), "result complete %d" % s)

## Reference "average" player: shifts should be passable but not trivial.
func test_bot_shifts() -> void:
	var met := 0
	var three := 0
	var n := 24
	for s in n:
		var sh = Shift.new({"kind": "battle", "floor": 1 + (s % 6), "seed": 500 + s, "hp": 999, "max_hp": 999})
		var r: Dictionary = Bot.play(sh, 0.38, 70.0, s, 0.55)
		if r["met"]:
			met += 1
		if int(r["stars"]) >= 3:
			three += 1
	print("  bot shifts F1-6: quota met %d/%d, 3★ %d/%d" % [met, n, three, n])
	check(met >= n * 0.7, "average player usually meets quota (%d/%d)" % [met, n])
	check(three < n, "3 stars is not automatic (%d/%d)" % [three, n])

func test_assist_pressure() -> void:
	# Cut reach: passing a little wide of a weak point (inside the pad) still cuts.
	var sh = quiet()
	var g: Dictionary = sh.spawn_giant("monday_clone", SPOT, 2)
	var p: Dictionary = g["points"][0]
	var wp: Vector2 = sh.point_pos(g, p)
	sh.pos = wp - Vector2(40, sh.PR + sh.WR + sh.HIT_PAD - 4.0)
	sh.vel = Vector2(sh.slash_speed() * 1.3, 0)
	sh.tick(Shift.STEP * 6.0)
	check(types(sh).has("cut"), "slightly wide pass still cuts (hit pad)")
	# Magnet: fast flight aimed just past a point bends toward it.
	var m = quiet()
	var g2: Dictionary = m.spawn_giant("monday_clone", SPOT, 2)
	var p2: Dictionary = g2["points"][0]
	var wp2: Vector2 = m.point_pos(g2, p2)
	m.pos = wp2 - Vector2(130, 30)
	var v0 := Vector2(m.slash_speed() * 1.2, 0)
	m.vel = v0
	m.tick(Shift.STEP)
	check(m.vel.angle_to(wp2 - m.pos) * v0.angle_to(wp2 - m.pos) >= 0.0 and absf(m.vel.angle_to(wp2 - m.pos)) < absf(v0.angle_to(wp2 - m.pos)), "magnet steers toward the weak point")
	var slow = quiet()
	var g3: Dictionary = slow.spawn_giant("monday_clone", SPOT, 2)
	var wp3: Vector2 = slow.point_pos(g3, g3["points"][0])
	slow.pos = wp3 - Vector2(130, 30)
	slow.vel = Vector2(slow.slash_speed() * 0.5, 0)
	var vs: Vector2 = slow.vel
	slow._magnet(Shift.STEP)
	check(slow.vel == vs, "no magnet when too slow to cut")
	# Pressure: specialty difficulty scales giant speed and spawn rate.
	var lo = quiet({"pressure": 1.0})
	var hi = quiet({"pressure": 1.5})
	var ga: Dictionary = lo.spawn_giant("monday_clone", SPOT, 2)
	var gb: Dictionary = hi.spawn_giant("monday_clone", SPOT, 2)
	check(absf(hi._walk_speed(gb) - lo._walk_speed(ga) * 1.5) < 0.01, "pressure scales walk speed")
	# Difficulty labels: sorted easy -> hard, distinct, easiest is unlocked at rank 1.
	var order: Array = Meta.tracks_by_difficulty()
	check(order.size() == Meta.TRACKS.size(), "all tracks ordered")
	for i in range(1, order.size()):
		check(int(Meta.TRACKS[order[i]]["diff"]) > int(Meta.TRACKS[order[i - 1]]["diff"]), "difficulty strictly increasing")
	check(int(Meta.TRACKS[order[0]]["rank"]) == 1, "recommended (easiest) track is unlocked from the start")
	check(Meta.pressure("") == 1.0, "no specialty = neutral pressure")
