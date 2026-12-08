extends SceneTree
## Headless test runner:  godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed. Shift-engine tests live here; run-level tests in test_run.gd.

const Shift = preload("res://src/core/shift.gd")
const Bot = preload("res://src/core/desk_bot.gd")
const Desk = preload("res://src/data/desk.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")
const Rng = preload("res://src/core/rng.gd")

var passed := 0
var failed := 0
var failures: Array = []
var current := ""

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var suites := [
		"test_data_integrity", "test_serve_basic", "test_wrong_tool", "test_combo", "test_ordered_vip",
		"test_utility_tools", "test_jam_reboot", "test_glitch_tiers", "test_rewrite_rules", "test_perks",
		"test_boss", "test_quota_stars", "test_angry", "test_specials", "test_determinism", "test_fuzz", "test_bot_shifts",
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

## A quiet shift for unit tests: no automatic arrivals, no drain unless asked.
func quiet(opts: Dictionary = {}):
	var o := {"kind": "battle", "floor": 1, "seed": 5, "manual_spawn": true, "hp": 50, "max_hp": 50}
	for k in opts.keys():
		o[k] = opts[k]
	return Shift.new(o)

func types(sh) -> Array:
	var out := []
	for e in sh.events:
		out.append(e["type"])
	return out

func test_data_integrity() -> void:
	for id in Desk.TOOLS.keys():
		var t: Dictionary = Desk.TOOLS[id]
		check(PixelArt.ICONS.has(t["icon"]) or PixelArt.has_sprite(t["icon"]), "tool icon exists " + id)
		check(t["cd"].size() == 3, "tool has 3 cooldown levels " + id)
		check(t.has("name_en") and t.has("desc_en"), "tool translated " + id)
	check(Desk.TOOL_ORDER.size() == Desk.TOOLS.size(), "tool order covers all tools")
	for id in Desk.CUSTOMERS.keys():
		var c: Dictionary = Desk.CUSTOMERS[id]
		check(PixelArt.has_sprite(c["sprite"]), "customer sprite exists " + id)
		check(int(c["needs"][0]) <= int(c["needs"][1]), "needs range ok " + id)
		check(c.has("name_en") and c.has("tip_en"), "customer translated " + id)
	for id in Desk.PERKS.keys():
		var p: Dictionary = Desk.PERKS[id]
		check(PixelArt.ICONS.has(p["icon"]) or PixelArt.has_sprite(p["icon"]), "perk icon exists " + id)
		check(p["rarity"] in ["starter", "common", "uncommon", "rare"], "perk rarity valid " + id)
		check(p.has("name_en") and p.has("desc_en"), "perk translated " + id)
	for id in Desk.RULES.keys():
		var r: Dictionary = Desk.RULES[id]
		check(PixelArt.ICONS.has(r["icon"]), "rule icon exists " + id)
		check(r.has("name_en") and r.has("desc_en"), "rule translated " + id)
	for tr in Desk.TRACK_KITS.keys():
		for p in Desk.TRACK_KITS[tr]["perks"]:
			check(Desk.PERKS.has(p), "kit perk exists %s/%s" % [tr, p])
		for t in Desk.TRACK_KITS[tr]["tools"].keys():
			check(Desk.TOOLS.has(t), "kit tool exists %s/%s" % [tr, t])
		check(not Desk.perks_for_track(tr).is_empty(), "track has perks " + tr)

func test_serve_basic() -> void:
	var sh = quiet()
	var c: Dictionary = sh.spawn_customer("monday_clone", ["stamp", "form"], 0)
	check(sh.selected == int(c["uid"]), "first customer auto-selected")
	check(sh.use_tool("stamp"), "correct tool works")
	check(c["needs"] == ["form"], "stamp removed from needs")
	check(sh.served == 0 and sh.score == 0, "not complete yet")
	sh.use_tool("form")
	check(sh.served == 1, "served counted")
	check(sh.score > 0 and sh.pay == 3, "score and pay granted (pay %d)" % sh.pay)
	check(sh.slots[0] == null, "window freed")
	check(sh.selected == -1, "selection cleared when empty")
	check(types(sh).has("complete"), "complete event")
	# Speed bonus: a fresh customer is worth more than a nearly-angry one.
	var a = quiet()
	var ca: Dictionary = a.spawn_customer("monday_clone", ["stamp"], 0)
	a.use_tool("stamp")
	var b = quiet()
	var cb: Dictionary = b.spawn_customer("monday_clone", ["stamp"], 0)
	cb["patience"] = 0.5
	b.use_tool("stamp")
	check(a.score > b.score, "faster service scores more (%d vs %d)" % [a.score, b.score])

func test_wrong_tool() -> void:
	var sh = quiet()
	var c: Dictionary = sh.spawn_customer("monday_clone", ["stamp", "stamp"], 0)
	var p0 := float(c["patience"])
	check(not sh.use_tool("form"), "wrong tool returns false")
	check(float(c["patience"]) < p0, "mistake costs patience")
	check(sh.mistakes == 1, "mistake counted")
	check(sh.glitch >= Shift.GLITCH_MISTAKE, "mistake raises glitch")
	check(types(sh).has("wrong"), "wrong event")

func test_combo() -> void:
	var sh = quiet()
	for i in 4:
		sh.spawn_customer("monday_clone", ["stamp"], 0)
		sh.use_tool("stamp")
	check(sh.combo == 4, "combo counts customers (%d)" % sh.combo)
	check(is_equal_approx(sh.combo_mult(), 2.0), "combo mult 1 + 0.25×4")
	sh.tick(Shift.COMBO_WINDOW + 0.1)
	check(sh.combo == 0, "combo breaks when idle")
	check(types(sh).has("combo_break"), "combo_break event")
	var s2 = quiet()
	for i in 3:
		s2.spawn_customer("monday_clone", ["stamp"], 0)
		s2.use_tool("stamp")
	s2.spawn_customer("monday_clone", ["stamp"], 0)
	s2.use_tool("form")
	check(s2.combo == 0, "mistake breaks combo")
	var s3 = quiet({"perks": ["combo_badge"]})
	for i in 4:
		s3.spawn_customer("monday_clone", ["stamp"], 0)
		s3.use_tool("stamp")
	check(is_equal_approx(s3.combo_mult(), 2.6), "combo badge +0.4 per customer")
	var s4 = quiet()
	s4.combo = 999
	check(s4.combo_mult() <= Shift.MAX_MULT, "combo mult capped")

func test_ordered_vip() -> void:
	var sh = quiet({"kind": "elite"})
	var c: Dictionary = sh.spawn_customer("courier", ["form", "stamp", "coffee"], 0)
	check(c["ordered"] and c["vip"], "courier is ordered VIP")
	check(not sh.accepts(c, "stamp"), "out-of-order need not accepted")
	sh.use_tool("stamp")
	check(sh.mistakes == 1 and c["needs"].size() == 3, "out of order = mistake")
	sh.use_tool("form")
	sh.use_tool("stamp")
	sh.cooldown["coffee"] = 0.0
	sh.use_tool("coffee")
	check(sh.served == 3, "VIP counts as 3 customers (%d)" % sh.served)
	check(sh.pay == 10, "VIP pays 10")
	var s2 = quiet({"kind": "elite"})
	var v: Dictionary = s2.spawn_customer("courier", ["form"], 0)
	s2.use_tool("transfer")
	check(s2.find(int(v["uid"])) != null, "VIPs cannot be transferred")

func test_utility_tools() -> void:
	var sh = quiet()
	var c: Dictionary = sh.spawn_customer("monday_clone", ["stamp"], 0)
	var o: Dictionary = sh.spawn_customer("monday_clone", ["form"], 1)
	c["patience"] = 2.0
	o["patience"] = 2.0
	check(sh.use_tool("coffee"), "coffee on non-coffee customer is not a mistake")
	check(float(c["patience"]) > 2.0 and sh.mistakes == 0, "coffee restores patience")
	check(sh.cooldown["coffee"] > 0.0, "coffee cools down")
	check(not sh.use_tool("coffee"), "cannot use while cooling")
	check(types(sh).has("cooling"), "cooling event")
	sh.use_tool("apology")
	check(float(o["patience"]) > 2.0, "apology calms the others")
	sh.use_tool("transfer")
	check(sh.find(int(c["uid"])) == null and sh.served == 0, "transfer sends away without score")
	check(sh.hp == 50, "transfer costs no sanity")
	var s2 = quiet({"perks": ["coffee_machine"]})
	check(is_equal_approx(s2.cd_max("coffee"), 2.0), "coffee machine halves cooldown")
	var s3 = quiet({"tools": {"coffee": 3}})
	check(s3.cd_max("coffee") < sh.cd_max("coffee"), "upgrades shorten cooldowns")
	var s4 = quiet({"tools": {"stamp": 2}})
	var c4: Dictionary = s4.spawn_customer("monday_clone", ["stamp", "form", "stamp", "stamp"], 0)
	s4.use_tool("stamp")
	check(c4["needs"] == ["form", "stamp"], "Lv2 stamp handles 2 at once")

func test_jam_reboot() -> void:
	var sh = quiet()
	sh.jammed["stamp"] = 4.0
	sh.spawn_customer("monday_clone", ["stamp"], 0)
	check(not sh.use_tool("stamp"), "jammed tool does nothing")
	check(types(sh).has("jammed"), "jammed event")
	sh.glitch = 50.0
	sh.use_tool("reboot")
	check(sh.jammed["stamp"] <= 0.0, "reboot unjams")
	check(sh.glitch <= 40.0, "reboot lowers glitch")
	var s2 = quiet({"manual_spawn": false, "floor": 3, "seed": 1})
	var saw_jam := false
	for i in 4000:
		s2.tick(0.05)
		for e in s2.events:
			if e["type"] == "jam":
				saw_jam = true
		s2.events.clear()
		for j in s2.slots.size():
			s2.slots[j] = null
		if saw_jam or s2.phase != "play":
			break
	check(saw_jam, "printers jam tools on arrival")

func test_glitch_tiers() -> void:
	var sh = quiet()
	var order0: Array = sh.tool_order.duplicate()
	sh._add_glitch(31.0)
	check(sh.glitch_tier == 1, "tier 1 at 30")
	check(types(sh).has("shuffle"), "tier change shuffles buttons")
	check(sh.tool_order.size() == order0.size(), "shuffle keeps all tools")
	sh._add_glitch(30.0)
	check(is_equal_approx(sh.glitch_mult(), 1.5), "x1.5 at 60")
	sh._add_glitch(30.0)
	check(is_equal_approx(sh.glitch_mult(), 2.0), "x2 at 90")
	sh.events.clear()
	sh._add_glitch(20.0)
	sh.tick(0.01)
	check(sh.phase == "rewrite", "rewrite at 100")
	check(sh.rewrite_choices.size() == 3, "3 rewrite choices")
	var t0: float = sh.t
	sh.tick(1.0)
	check(sh.t == t0, "time stops during rewrite")
	sh.choose_rewrite(sh.rewrite_choices[0])
	check(sh.phase == "play" and sh.rewrites_left == 0, "rewrite consumed")
	check(sh.glitch == Shift.GLITCH_AFTER_REWRITE, "glitch resets after rewrite")
	sh._add_glitch(100.0)
	sh.tick(0.01)
	check(sh.phase == "play", "no second rewrite without the manual")
	var s2 = quiet({"perks": ["rewrite_manual"]})
	s2._add_glitch(100.0)
	s2.tick(0.01)
	check(s2.rewrite_choices.size() == 4, "manual gives 4 choices")

func test_rewrite_rules() -> void:
	for rid in Desk.RULES.keys():
		var sh = quiet()
		var c: Dictionary = sh.spawn_customer("monday_clone", ["form", "coffee"], 0)
		sh.spawn_customer("monday_clone", ["stamp"], 1)
		c["patience"] = 3.0
		sh.force_rewrite([rid])
		sh.choose_rewrite(rid)
		check(sh.phase == "play", "rule %s resumes play" % rid)
		match rid:
			"freeze":
				var p := float(c["patience"])
				sh.tick(2.0)
				check(float(c["patience"]) == p, "freeze stops patience")
			"wild_stamp":
				check(sh.use_tool("stamp") and c["needs"].size() == 1, "wild stamp answers any need")
			"double_pay":
				check(sh.glitch_mult() >= 2.0, "double pay doubles score mult")
			"calm":
				check(float(c["patience"]) == float(c["max_patience"]), "calm refills patience")
			"auto_reply":
				sh.drain_scale = 0.0
				sh.tick(3.0)
				check(c["needs"].size() < 2 or sh.find(int(c["uid"])) == null, "auto-reply serves needs")
			"mass_resolve":
				check(sh.served == 2 and sh.customers().is_empty(), "mass resolution clears the counter")

func test_perks() -> void:
	var s1 = quiet({"perks": ["stamp_ink"]})
	var c1: Dictionary = s1.spawn_customer("monday_clone", ["stamp", "stamp", "stamp"], 0)
	s1.use_tool("stamp")
	check(s1.served == 1, "stamp ink stamps all at once")
	var a = quiet()
	var ca: Dictionary = a.spawn_customer("monday_clone", ["stamp"], 0)
	a.drain_scale = 1.0
	var z = quiet({"perks": ["zen_plant"]})
	var cz: Dictionary = z.spawn_customer("monday_clone", ["stamp"], 0)
	a.tick(2.0)
	z.tick(2.0)
	check(float(cz["patience"]) > float(ca["patience"]), "zen plant slows patience loss")
	var u = quiet({"perks": ["undo_sticker"]})
	u.spawn_customer("monday_clone", ["stamp", "stamp"], 0)
	u.use_tool("form")
	check(u.mistakes == 0, "undo sticker forgives the first mistake")
	u.use_tool("form")
	check(u.mistakes == 1, "only the first")
	var h = quiet({"perks": ["headphones"]})
	var ch: Dictionary = h.spawn_customer("monday_clone", ["stamp"], 0)
	ch["patience"] = 0.01
	h.tick(0.1)
	var n = quiet()
	var cn: Dictionary = n.spawn_customer("monday_clone", ["stamp"], 0)
	cn["patience"] = 0.01
	n.tick(0.1)
	check(h.stress < n.stress, "headphones halve stress")
	var g = quiet({"perks": ["glitch_crystal"]})
	check(g.glitch >= 40.0, "glitch crystal starts at 40")
	var oc = quiet({"perks": ["overclock_chip"]})
	oc.spawn_customer("monday_clone", ["stamp"], 0)
	oc.use_tool("form")
	check(oc.glitch < 1.0, "overclock: mistakes add no glitch")
	var au = quiet({"perks": ["auto_stamper"]})
	var cau: Dictionary = au.spawn_customer("monday_clone", ["stamp", "form"], 0)
	au.drain_scale = 0.0
	au.tick(6.1)
	check(cau["needs"] == ["form"], "auto-stamper stamps")
	var ih = quiet({"perks": ["intern_helper"]})
	var cih: Dictionary = ih.spawn_customer("monday_clone", ["coffee", "form"], 0)
	ih.drain_scale = 0.0
	ih.tick(8.1)
	check(cih["needs"].size() == 1, "intern helper answers a need")
	var lc = quiet({"perks": ["lucky_cat"]})
	lc.spawn_customer("monday_clone", ["stamp"], 0)
	lc.use_tool("stamp")
	check(lc.pay == 5, "lucky cat +2 pay")
	var sm = quiet({"perks": ["smile"], "hp": 40})
	sm.spawn_customer("monday_clone", ["stamp"], 0)
	sm.use_tool("stamp")
	check(sm.hp == 41, "smile heals 1")
	check(quiet({"perks": ["extra_window"]}).windows == 4, "extra window = 4 windows")
	check(quiet({"perks": ["overtime_clock"]}).duration == 70.0, "overtime clock +10 s")
	var ed = quiet({"perks": ["energy_drink"]})
	check(ed.hp == 46 and ed.cd_max("coffee") < quiet().cd_max("coffee"), "energy drink: faster tools, -4 sanity")
	var sf = quiet({"perks": ["speed_folder"]})
	sf.spawn_customer("monday_clone", ["stamp"], 0)
	sf.use_tool("stamp")
	var base = quiet()
	base.spawn_customer("monday_clone", ["stamp"], 0)
	base.use_tool("stamp")
	check(sf.score > base.score, "speed folder boosts fast service")
	var vc = quiet({"perks": ["vip_card"], "kind": "elite"})
	var cv: Dictionary = vc.spawn_customer("courier", ["stamp"], 0)
	check(float(cv["max_patience"]) > float(Desk.CUSTOMERS["courier"]["patience"]), "vip card adds patience")

func test_boss() -> void:
	var sh = quiet({"kind": "boss", "manual_spawn": false, "seed": 3})
	sh.drain_scale = 0.0
	var boss = null
	for i in 200:
		sh.tick(0.05)
		for c in sh.customers():
			if c["boss"]:
				boss = c
		if boss != null:
			break
	check(boss != null, "boss arrives")
	if boss == null:
		return
	var stages := 0
	var guard := 0
	while sh.phase == "play" and guard < 200:
		guard += 1
		var b2 = sh.find(int(boss["uid"]))
		if b2 == null:
			break
		var need: String = b2["needs"][0]
		sh.cooldown[need] = 0.0
		sh.jammed[need] = 0.0
		sh.use_tool(need, int(boss["uid"]))
		for e in sh.events:
			if e["type"] == "stage":
				stages += 1
		sh.events.clear()
		sh.tick(0.01)
	check(stages == 2, "boss has 3 stages (%d transitions)" % stages)
	check(sh.boss_defeated and sh.phase == "done", "boss defeat ends the shift")
	check(sh.result["why"] == "boss" and int(sh.result["time_bonus"]) > 0, "time bonus for early win")
	check(sh.stars() >= 1, "boss win gives a star")
	var s2 = quiet({"kind": "boss"})
	var b3: Dictionary = s2.spawn_customer("eternal_monday", [], 0)
	b3["patience"] = 0.01
	s2.tick(0.1)
	check(s2.find(int(b3["uid"])) != null, "angry boss stays")
	check(s2.stress > 0, "angry boss costs sanity")

func test_quota_stars() -> void:
	var sh = quiet()
	check(sh.stars() == 0, "no stars before quota")
	sh.served = sh.quota_n
	check(sh.stars() == 1, "1 star at quota")
	sh.score = int(sh.star_targets()[0])
	check(sh.stars() == 2, "2 stars")
	sh.score = int(sh.star_targets()[1])
	check(sh.stars() == 3, "3 stars")
	var s2 = quiet()
	s2.served = s2.quota_n - 2
	s2.t = s2.duration
	s2.tick(0.01)
	check(s2.phase == "done" and not s2.result["met"], "shift ends at time")
	check(int(s2.result["missing"]) == 2 and s2.stress == 8, "missing quota costs 4 sanity each")
	check(quiet({"overtime": true}).quota_n == quiet().quota_n + 1, "overtime +1 quota")

func test_angry() -> void:
	var sh = quiet()
	var c: Dictionary = sh.spawn_customer("monday_clone", ["stamp"], 0)
	sh.combo = 5
	c["patience"] = 0.05
	sh.tick(0.1)
	check(sh.slots[0] == null, "angry customer leaves")
	check(sh.angry == 1 and sh.stress > 0 and sh.hp < 50, "costs sanity")
	check(sh.combo == 0, "breaks combo")
	var s2 = quiet({"hp": 3})
	var c2: Dictionary = s2.spawn_customer("monday_clone", ["stamp"], 0)
	c2["patience"] = 0.05
	s2.tick(0.1)
	check(s2.phase == "done" and s2.result["why"] == "fired", "sanity 0 ends the shift")

func test_specials() -> void:
	var sh = quiet({"floor": 4})
	var sc: Dictionary = sh.spawn_customer("shredder", ["stamp", "form", "coffee"], 0)
	sh.use_tool("stamp")
	sh.use_tool("form")
	check(sc["needs"] == ["coffee"], "progress before shred")
	sh.use_tool("apology")   # utility: not a mistake
	check(sc["needs"] == ["coffee"], "utility tools do not shred")
	sh.use_tool("stamp")
	check(sc["needs"].size() == 3, "mistake shreds progress")
	var g = quiet()
	g.drain_scale = 0.0
	var ic: Dictionary = g.spawn_customer("intern", ["stamp"], 0)
	g.tick(5.1)
	check(ic["needs"].size() == 2 and int(ic["total"]) == 2, "intern adds needs over time")
	var y = quiet()
	y._make("monday_clone")
	var prev: Array = y._last_needs.duplicate()
	var yc: Dictionary = y._make("yesterday")
	check(yc["needs"] == prev, "yesterday copies the previous request")

func test_determinism() -> void:
	var a = Shift.new({"kind": "battle", "floor": 4, "seed": 99})
	var b = Shift.new({"kind": "battle", "floor": 4, "seed": 99})
	var ra: Dictionary = Bot.play(a, 0.45, 0.06, 3)
	var rb: Dictionary = Bot.play(b, 0.45, 0.06, 3)
	check(JSON.stringify(ra) == JSON.stringify(rb), "same seed + same inputs = same shift")
	var c = Shift.new({"kind": "battle", "floor": 4, "seed": 100})
	check(JSON.stringify(Bot.play(c, 0.45, 0.06, 3)) != JSON.stringify(ra), "different seed differs")

func test_fuzz() -> void:
	var rng = Rng.new(2024)
	for s in 60:
		var kinds := ["battle", "elite", "boss"]
		var perks := Desk.PERKS.keys()
		var sh = Shift.new({"kind": kinds[s % 3], "floor": 1 + s % 11, "seed": s, "perks": rng.sample(perks, rng.randi_range(0, 6)),
			"tools": {"stamp": rng.randi_range(1, 3), "coffee": rng.randi_range(1, 3)}, "hp": 999, "max_hp": 999})
		var guard := 0
		while sh.phase != "done" and guard < 6000:
			guard += 1
			if sh.phase == "rewrite":
				sh.choose_rewrite(rng.pick(sh.rewrite_choices))
				continue
			sh.tick(0.05)
			if rng.chance(0.3):
				var cs: Array = sh.customers()
				if not cs.is_empty() and rng.chance(0.3):
					sh.select(int(rng.pick(cs)["uid"]))
				sh.use_tool(rng.pick(Desk.TOOL_ORDER))
			sh.events.clear()
			for c in sh.customers():
				check(c["needs"].size() <= 6, "needs bounded")
				check(float(c["patience"]) <= float(c["max_patience"]) + 0.001, "patience <= max")
			check(sh.glitch >= 0.0 and sh.glitch <= 100.0, "glitch in range")
		check(sh.phase == "done", "fuzz shift %d finishes" % s)
		check(sh.result.has("stars") and sh.result.has("score"), "result complete %d" % s)

## Reference player (0.5 s per tap, 7% mistakes): shifts should be passable but not trivial.
func test_bot_shifts() -> void:
	var met := 0
	var three := 0
	var n := 30
	for s in n:
		var sh = Shift.new({"kind": "battle", "floor": 1 + (s % 6), "seed": 500 + s, "hp": 999, "max_hp": 999})
		var r: Dictionary = Bot.play(sh, 0.5, 0.07, s)
		if r["met"]:
			met += 1
		if int(r["stars"]) >= 3:
			three += 1
	print("  bot shifts F1-6: quota met %d/%d, 3★ %d/%d" % [met, n, three, n])
	check(met >= n * 0.7, "average player usually meets quota (%d/%d)" % [met, n])
	check(three < n, "3 stars is not automatic (%d/%d)" % [three, n])
