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
		"test_data_integrity", "test_rope", "test_anchor_pick", "test_cut", "test_slow", "test_ordered", "test_armored",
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

func test_rope() -> void:
	var sh = quiet()
	check(sh.on_ground or sh.pos.y >= sh.GROUND - sh.PR - 1.0, "player starts on the ground")
	var target: Vector2 = sh.anchors_static[2]
	check(target.distance_to(sh.pos) <= sh.rope_range() and target.x > sh.pos.x, "a ring ahead is in reach from the start")
	var c0: float = sh.coffee
	check(sh.press(target), "press near an anchor hooks it")
	check(sh.hook >= 0 and types(sh).has("hook"), "hook event")
	var d0: float = sh.pos.distance_to(target)
	run(sh, 0.4)
	check(sh.pos.distance_to(target) < d0 - 50.0, "holding reels you toward the anchor")
	check(sh.coffee < c0, "holding burns coffee")
	check(sh.pos.distance_to(target) <= sh.rope_len + 2.0, "rope length respected")
	sh.release()
	check(sh.hook < 0 and not sh.holding, "release lets go")
	var c1: float = sh.coffee
	run(sh, 1.0)
	check(sh.coffee > c1, "coffee refills when not reeling")
	var s2 = quiet()
	s2.coffee = 0.0
	s2.zip_cd = 1.0
	s2.press(s2.anchors_static[2])
	check(not s2.pulling(), "no reeling without coffee")
	var s3 = quiet()
	s3.press(s3.anchors_static[2])
	check(s3.vel.length() > 300.0 and s3.zip_cd > 0.0, "hook zip impulse")

func test_anchor_pick() -> void:
	var s2 = quiet()
	s2.pos = Vector2(750, 100)
	s2.anchors_static = [Vector2(1400, 700)]
	s2.events.clear()
	check(not s2.press(Vector2(1400, 700)), "anchor out of rope range: miss")
	check(types(s2).has("miss"), "miss event")
	var s3 = quiet()
	var g: Dictionary = s3.spawn_giant("monday_clone", 600.0, 2)
	var n := 0
	for a in s3.anchor_list():
		if int(a["giant"]) == int(g["uid"]):
			n += 1
			check(s3.anchor_pos(int(a["id"])) == a["pos"], "giant anchor position lookup")
	check(n == Desk.GIANT_ANCHORS.size(), "giant has head/shoulder anchors")
	s3.anchors_static = []
	s3.pos = Vector2(600.0 - 150.0, s3.GROUND - 200.0)
	var head := Vector2(600.0, s3.GROUND - 1.02 * float(g["h"]))
	check(s3.press(head) and s3.hook >= 10000, "can hook a giant")
	g["x"] = 640.0
	s3.tick(Shift.STEP)
	check(s3.hook_pos.x > head.x, "rope follows a walking giant")
	# Direction fallback: a tap far beyond an anchor still grabs the anchor in that direction.
	var s4 = quiet()
	s4.pos = Vector2(400, 500)
	s4.anchors_static = [Vector2(700, 300)]
	check(s4.press(Vector2(1300, -100)) and s4.hook == 0, "direction fallback")
	# Finger-friendly: a sloppy tap well off the lamp (but within TAP_RADIUS) still grabs it.
	var s5 = quiet()
	s5.pos = Vector2(400, 600)
	s5.anchors_static = [Vector2(600, 350), Vector2(200, 350)]
	check(s5.press(Vector2(600 + 150, 350 + 140)) and s5.hook == 0, "sloppy tap near a lamp grabs it")
	# Even a tap in an odd direction grabs SOMETHING when any anchor is in range.
	var s6 = quiet()
	s6.pos = Vector2(400, 600)
	s6.anchors_static = [Vector2(600, 350)]
	check(s6.press(Vector2(100, 740)), "tap away from every lamp still hooks the in-range one")
	check(s6.HIT_PAD > 0.0 and s6.TAP_RADIUS >= 200.0, "touch assist constants set")

func test_cut() -> void:
	var sh = quiet()
	var g: Dictionary = sh.spawn_giant("monday_clone", 700.0, 2)
	g["speed"] = 0.0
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

func test_slow() -> void:
	var sh = quiet()
	var g: Dictionary = sh.spawn_giant("monday_clone", 700.0, 1)
	var p = first_alive(g)
	sh.events.clear()
	fly_through(sh, g, p, 200.0)
	check(p["alive"], "slow fly-through does not cut")
	check(types(sh).has("slow"), "slow feedback")
	check(sh.combo == 0, "no combo from a slow pass")

func test_ordered() -> void:
	var sh = quiet()
	var g: Dictionary = sh.spawn_giant("courier", 800.0)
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
	var g: Dictionary = sh.spawn_giant("shredder", 800.0, 1)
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
	var g: Dictionary = sh.spawn_giant("monday_clone", 800.0, 4)
	g["speed"] = 0.0
	for i in 3:
		fly_through(sh, g, first_alive(g), 900.0)
	check(sh.combo == 3 and sh.max_combo == 3, "combo counts cuts")
	check(is_equal_approx(sh.combo_mult(), 1.0 + 0.15 * 3), "combo multiplier")
	sh.events.clear()
	sh.pos = Vector2(300, sh.GROUND - sh.PR)
	sh.vel = Vector2.ZERO
	run(sh, Shift.COMBO_WINDOW + 0.2)
	check(sh.combo == 0 and types(sh).has("combo_break"), "combo expires when you stop cutting")

func test_attacks() -> void:
	var sh = quiet()
	sh.attacks_on = true
	var g: Dictionary = sh.spawn_giant("monday_clone", 600.0, 2)
	g["speed"] = 0.0
	sh.pos = Vector2(600.0, sh.GROUND - 120.0)
	sh.vel = Vector2.ZERO
	sh.hp = 40
	g["attack_t"] = 0.0
	sh.events.clear()
	sh.tick(Shift.STEP * 2.0)
	check(float(g["tele"]) > 0.0 and types(sh).has("warn"), "giant telegraphs a swat when you're close")
	var zc: Vector2 = Vector2(float(g["x"]), sh.GROUND) + Vector2(g["zone"])
	check(sh.pos.distance_to(zc) < float(g["zone_r"]), "zone is placed where you are")
	var t := 0.0
	while t < 1.4:
		sh.pos = Vector2(600.0, sh.GROUND - 120.0)
		sh.vel = Vector2.ZERO
		sh.tick(1.0 / 60.0)
		t += 1.0 / 60.0
	check(sh.hp < 40 and sh.mistakes == 1, "standing in the red zone hurts")
	check(sh.glitch >= Shift.GLITCH_HIT, "getting hit raises glitch")
	check(sh.invuln > 0.0, "brief invulnerability after a hit")
	var s2 = quiet()
	s2.attacks_on = true
	var g2: Dictionary = s2.spawn_giant("monday_clone", 600.0, 2)
	g2["speed"] = 0.0
	s2.pos = Vector2(600.0, s2.GROUND - 120.0)
	g2["attack_t"] = 0.0
	s2.tick(Shift.STEP * 2.0)
	s2.pos = Vector2(200.0, s2.GROUND - s2.PR)
	s2.vel = Vector2.ZERO
	run(s2, 1.3)
	check(s2.hp == 50 and s2.mistakes == 0, "dodging the zone avoids damage")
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
	var s6 = quiet()
	s6.press(s6.anchors_static[2])
	s6._hit_player(null, true, s6.pos)
	check(s6.hook < 0, "hit cuts the rope")

func test_stomp() -> void:
	var sh = quiet()
	var g: Dictionary = sh.spawn_giant("monday_clone", sh.BASE_X + 120.0, 2)
	sh.events.clear()
	run(sh, 2.0)
	check(sh.find(int(g["uid"])) == null and types(sh).has("stomp"), "giant reaching the Center stomps")
	check(sh.hp < 50 and sh.angry == 1, "stomp costs sanity")
	var s2 = quiet({"perks": ["headphones"]})
	s2.spawn_giant("monday_clone", s2.BASE_X + 120.0, 2)
	run(s2, 2.0)
	check(50 - s2.hp < 50 - sh.hp, "headphones halve stomps")

func test_glitch_rewrite() -> void:
	var sh = quiet()
	sh.events.clear()
	sh._add_glitch(31.0)
	check(sh.glitch_tier == 1 and types(sh).has("glitch_tier"), "tier 1 at 30")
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
	var s3 = quiet()
	s3._add_glitch(40.0)
	var gs := {}
	for i in 30:
		s3.t = i * 0.3
		gs[snappedf(s3.gravity(), 1.0)] = true
	check(gs.size() > 5, "gravity wobbles while glitched")

func _rule_shift(rule: String):
	var sh = quiet()
	sh.force_rewrite([rule])
	sh.choose_rewrite(rule)
	return sh

func test_rules() -> void:
	var sh = _rule_shift("freeze")
	var g: Dictionary = sh.spawn_giant("monday_clone", 900.0, 2)
	run(sh, 2.0)
	check(is_equal_approx(float(g["x"]), 900.0), "time stop freezes giants")
	run(sh, 7.0)
	check(not sh.rules.has("freeze"), "time stop ends")
	var s2 = _rule_shift("low_gravity")
	check(s2.gravity() < Shift.GRAV * 0.5, "low gravity")
	var s3 = _rule_shift("double_pay")
	check(is_equal_approx(s3.glitch_mult(), 2.0), "double pay")
	var s4 = _rule_shift("free_coffee")
	s4.press(s4.anchors_static[2])
	var c0: float = s4.coffee
	run(s4, 0.5)
	check(is_equal_approx(s4.coffee, c0) and s4.slash_speed() < Desk.tool_val("blade", "slash", 1), "free coffee: no drain, lower threshold")
	var s5 = _rule_shift("auto_reply")
	var g5: Dictionary = s5.spawn_giant("monday_clone", 900.0, 3)
	g5["speed"] = 0.0
	s5.events.clear()
	run(s5, 3.5)
	check(types(s5).has("auto"), "auto-reply cuts weak points")
	var s6 = quiet()
	var g6: Dictionary = s6.spawn_giant("monday_clone", 900.0, 3)
	s6.force_rewrite(["mass_resolve"])
	s6.choose_rewrite("mass_resolve")
	check(s6.alive_points(g6) == 1, "mass resolution removes 2 weak points")

func test_perks() -> void:
	var base = quiet()
	var g0: Dictionary = base.spawn_giant("monday_clone", 900.0, 2)
	var zen = quiet({"perks": ["zen_plant"]})
	var g1: Dictionary = zen.spawn_giant("monday_clone", 900.0, 2)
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
	e.press(e.anchors_static[2])
	n.press(n.anchors_static[2])
	run(e, 0.5)
	run(n, 0.5)
	check(e.coffee > n.coffee, "energy drink burns less coffee")
	var au = quiet({"perks": ["auto_stamper"]})
	var ga: Dictionary = au.spawn_giant("monday_clone", 900.0, 3)
	ga["speed"] = 0.0
	au.events.clear()
	run(au, 8.5)
	check(types(au).has("auto") and au.alive_points(ga) == 2, "auto-stamper cuts every 8 s")
	var si = quiet({"perks": ["stamp_ink"]})
	var gs: Dictionary = si.spawn_giant("shredder", 900.0, 1)
	fly_through(si, gs, first_alive(gs), si.slash_speed() * 1.7)
	check(si.find(int(gs["uid"])) == null, "extra ink crit breaks armor in one cut")
	var sm = quiet({"perks": ["smile", "lucky_cat"]})
	sm.hp = 40
	var gm: Dictionary = sm.spawn_giant("monday_clone", 900.0, 1)
	fly_through(sm, gm, first_alive(gm), 900.0)
	check(sm.hp == 41 and sm.pay == 6, "smile heals, lucky cat pays")
	var sf = quiet({"perks": ["speed_folder"]})
	var nf = quiet()
	var gf: Dictionary = sf.spawn_giant("monday_clone", 900.0, 2)
	var gn: Dictionary = nf.spawn_giant("monday_clone", 900.0, 2)
	fly_through(sf, gf, first_alive(gf), 1300.0)
	fly_through(nf, gn, first_alive(gn), 1300.0)
	check(sf.score > nf.score, "speed folder bonus")
	var ih = quiet({"perks": ["intern_helper"]})
	ih.attacks_on = true
	var gi: Dictionary = ih.spawn_giant("monday_clone", 600.0, 2)
	gi["speed"] = 0.0
	ih.pos = Vector2(600.0, ih.GROUND - 120.0)
	gi["attack_t"] = 0.0
	ih.tick(Shift.STEP * 2.0)
	check(float(gi["tele_max"]) >= 1.45, "intern helper lengthens warnings")
	var vc = quiet({"perks": ["vip_card"]})
	var gv: Dictionary = vc.spawn_giant("courier", 900.0)
	var gb: Dictionary = base.spawn_giant("courier", 900.0)
	check(vc._walk_speed(gv) < base._walk_speed(gb), "vip card slows VIPs")

func test_specials() -> void:
	var sh = quiet()
	var gi: Dictionary = sh.spawn_giant("intern", 1200.0, 2)
	gi["speed"] = 0.0
	run(sh, 6.5)
	check(sh.alive_points(gi) == 3, "intern grows a weak point")
	var s2 = quiet()
	s2.attacks_on = true
	var gp: Dictionary = s2.spawn_giant("printer", 900.0, 2)
	gp["speed"] = 0.0
	s2.pos = Vector2(600, s2.GROUND - s2.PR)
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
	var gy: Dictionary = s3.spawn_giant("yesterday", 900.0, 2)
	var p = gy["points"][0]
	var seen := {}
	for i in 40:
		gy["age"] = i * 0.1
		seen[s3.point_visible(gy, p)] = true
	check(seen.size() == 2, "yesterday's weak points blink")
	var s4 = quiet()
	var gl: Dictionary = s4.spawn_giant("late_notice", 900.0)
	var gm: Dictionary = s4.spawn_giant("monday_clone", 900.0)
	check(s4._walk_speed(gl) > s4._walk_speed(gm) * 1.5, "late notice walks fast")

func test_boss() -> void:
	var sh = quiet({"kind": "boss"})
	var b: Dictionary = sh.spawn_giant("eternal_monday", 1200.0)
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
	var b2: Dictionary = s2.spawn_giant("eternal_monday", s2.BASE_X + 170.0)
	run(s2, 0.5)
	check(s2.find(int(b2["uid"])) != null and s2.hp <= 30 and float(b2["x"]) > 500.0, "boss stomp pushes it back")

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
	check(a.anchors_static == b.anchors_static, "same anchors")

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
			if r.chance(0.08):
				sh.press(Vector2(r.randf() * sh.W, r.randf() * sh.GROUND))
			elif r.chance(0.06):
				sh.release()
			sh.tick(1.0 / 30.0)
			sh.events.clear()
			if sh.pos.x < 0.0 or sh.pos.x > sh.W or sh.pos.y > sh.GROUND or is_nan(sh.pos.x):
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
	var g: Dictionary = sh.spawn_giant("monday_clone", 900.0, 2)
	var p: Dictionary = g["points"][0]
	var wp: Vector2 = sh.point_pos(g, p)
	sh.pos = wp - Vector2(40, sh.PR + sh.WR + sh.HIT_PAD - 4.0)
	sh.vel = Vector2(sh.slash_speed() * 1.3, 0)
	sh.tick(Shift.STEP * 6.0)
	check(types(sh).has("cut"), "slightly wide pass still cuts (hit pad)")
	# Magnet: fast flight aimed just past a point bends toward it.
	var m = quiet()
	var g2: Dictionary = m.spawn_giant("monday_clone", 900.0, 2)
	var p2: Dictionary = g2["points"][0]
	var wp2: Vector2 = m.point_pos(g2, p2)
	m.pos = wp2 - Vector2(130, 30)
	var v0 := Vector2(m.slash_speed() * 1.2, 0)
	m.vel = v0
	m.tick(Shift.STEP)
	check(m.vel.angle_to(wp2 - m.pos) * v0.angle_to(wp2 - m.pos) >= 0.0 and absf(m.vel.angle_to(wp2 - m.pos)) < absf(v0.angle_to(wp2 - m.pos)), "magnet steers toward the weak point")
	var slow = quiet()
	var g3: Dictionary = slow.spawn_giant("monday_clone", 900.0, 2)
	var wp3: Vector2 = slow.point_pos(g3, g3["points"][0])
	slow.pos = wp3 - Vector2(130, 30)
	slow.vel = Vector2(slow.slash_speed() * 0.5, 0)
	var vs: Vector2 = slow.vel
	slow._magnet(Shift.STEP)
	check(slow.vel == vs, "no magnet when too slow to cut")
	# Pressure: specialty difficulty scales giant speed and spawn rate.
	var lo = quiet({"pressure": 1.0})
	var hi = quiet({"pressure": 1.5})
	var ga: Dictionary = lo.spawn_giant("monday_clone", 900.0, 2)
	var gb: Dictionary = hi.spawn_giant("monday_clone", 900.0, 2)
	check(absf(hi._walk_speed(gb) - lo._walk_speed(ga) * 1.5) < 0.01, "pressure scales walk speed")
	# Difficulty labels: sorted easy -> hard, distinct, easiest is unlocked at rank 1.
	var order: Array = Meta.tracks_by_difficulty()
	check(order.size() == Meta.TRACKS.size(), "all tracks ordered")
	for i in range(1, order.size()):
		check(int(Meta.TRACKS[order[i]]["diff"]) > int(Meta.TRACKS[order[i - 1]]["diff"]), "difficulty strictly increasing")
	check(int(Meta.TRACKS[order[0]]["rank"]) == 1, "recommended (easiest) track is unlocked from the start")
	check(Meta.pressure("") == 1.0, "no specialty = neutral pressure")
