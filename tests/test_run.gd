extends RefCounted
## Run-level tests + balance simulation (a swing bot plays complete runs with specialty preferences).

const RunState = preload("res://src/core/run_state.gd")
const MapGen = preload("res://src/core/map_gen.gd")
const Bot = preload("res://src/core/swing_bot.gd")
const Desk = preload("res://src/data/desk.gd")
const Events = preload("res://src/data/events.gd")
const Rng = preload("res://src/core/rng.gd")
const Meta = preload("res://src/data/meta.gd")

const SUITES := ["test_map_gen", "test_map_determinism", "test_save_roundtrip", "test_events_apply", "test_meta", "test_tracks",
	"test_daily", "test_reward_choices", "test_shop", "test_finish_shift", "test_full_runs", "test_archetype_balance"]

var runner

func check(c: bool, msg: String) -> void:
	runner.check(c, msg)

func test_map_gen() -> void:
	for s in 60:
		var m := MapGen.generate(s * 31 + 7)
		var nodes: Dictionary = m["nodes"]
		check(nodes.has(m["boss"]), "boss exists")
		var types := {}
		for key in nodes.keys():
			types[nodes[key]["type"]] = true
			var n: Dictionary = nodes[key]
			if n["row"] < MapGen.ROWS:
				check(not n["next"].is_empty(), "node %s has exits (seed %d)" % [key, s])
			for c in n["next"]:
				check(nodes.has("%d:%d" % [n["row"] + 1, c]), "edge target exists")
		check(types.has("shop"), "map has shop (seed %d)" % s)
		check(types.has("elite"), "map has elite (seed %d)" % s)
		check(types.has("rest"), "map has rest")
		# every row-0 node reaches boss
		var reach := {}
		var frontier := []
		for key in nodes.keys():
			if nodes[key]["row"] == 0:
				frontier.append(key)
		while not frontier.is_empty():
			var k: String = frontier.pop_back()
			if reach.has(k):
				continue
			reach[k] = true
			for c in nodes[k]["next"]:
				frontier.append("%d:%d" % [nodes[k]["row"] + 1, c])
		check(reach.has(m["boss"]), "boss reachable (seed %d)" % s)

func test_map_determinism() -> void:
	check(JSON.stringify(MapGen.generate(1234)) == JSON.stringify(MapGen.generate(1234)), "same seed same map")
	check(JSON.stringify(MapGen.generate(1234)) != JSON.stringify(MapGen.generate(1235)), "different seed different map")

func test_save_roundtrip() -> void:
	var r = RunState.new()
	r.new_run(4242)
	var key: String = r.available_nodes()[0]
	r.enter_node(key)
	r.upgrade_tool("blade")
	r.add_perk("zen_plant")
	var json := JSON.stringify(r.data)
	var r2 = RunState.new()
	check(r2.load_data(JSON.parse_string(json)), "load ok")
	check(r2.data["perks"] == r.data["perks"], "perks preserved")
	check(typeof(r2.data["tools"]["blade"]) == TYPE_INT and int(r2.data["tools"]["blade"]) == 2, "tool levels int after load")
	check(r2.available_nodes() == r.available_nodes(), "map navigation preserved after JSON")
	check(typeof(r2.data["hp"]) == TYPE_INT, "hp int after load")
	check(r2.shift_seed(key) == r.shift_seed(key), "same shift seed after reload")
	var bad = RunState.new()
	check(not bad.load_data({"version": 1}), "rejects old card-game saves")

func test_events_apply() -> void:
	var meta := {"flags": {}, "clues": 0}
	for id in Events.EVENTS.keys() + Events.VISITORS.keys():
		var ev := Events.resolved(id, meta["flags"])
		check(ev.has("text") and not ev["options"].is_empty(), "event %s has options" % id)
		var r = RunState.new()
		r.new_run(77)
		var any_available := false
		for i in ev["options"].size():
			var opt: Dictionary = ev["options"][i]
			if r.option_available(opt, meta):
				any_available = true
				var r3 = RunState.new()
				r3.new_run(77)
				var res: Dictionary = r3.apply_effects(opt["effects"], meta, "t%d" % i)
				check(r3.data["hp"] >= 1, "event %s keeps hp >= 1" % id)
				check(res.has("pending"), "event %s returns pending" % id)
		check(any_available, "event %s has an available option at start" % id)
	# memory: flags change the event next time
	var flags := {"dog_friend": true}
	check(Events.resolved("dog_lawsuit", flags)["options"].size() == 2, "dog event remembers friendship")

## Plays a whole run with a bot. pref = specialty whose perks it prefers ("" = any).
func sim_run(seed_value: int, pref: String, opts := {}) -> Dictionary:
	var r = RunState.new()
	var o := {"track": pref}
	if opts.has("rank"):
		o["rank"] = int(opts["rank"])
	r.new_run(seed_value, o)
	var think: float = float(opts.get("think", 0.38))
	var err: float = float(opts.get("err", 70.0))
	var skill: float = float(opts.get("skill", 0.55))
	var rng = Rng.new(seed_value)
	var meta := {"flags": {}, "clues": 0}
	var stars_total := 0
	var shifts := 0
	while true:
		var avail: Array = r.available_nodes()
		if avail.is_empty():
			break
		# Prefer rest when hurt, otherwise fights (more rewards).
		var key: String = avail[0]
		var best := -999
		for k in avail:
			var t: String = r.node(k)["type"]
			var score := rng.randi_range(0, 3)
			var hurt: bool = int(r.data["hp"]) < int(r.data["max_hp"]) * 0.5
			match t:
				"rest": score += 6 if hurt else 0
				"shop": score += 4 if int(r.data["gold"]) >= 90 else 0
				"elite": score += -4 if hurt else 3
				"battle": score += 2
				"event", "special": score += 1
			if score > best:
				best = score
				key = k
		var n: Dictionary = r.enter_node(key)
		match n["type"]:
			"battle", "elite", "boss":
				var sh = r.make_shift(key)
				Bot.play(sh, think, err, seed_value + shifts, skill)
				shifts += 1
				stars_total += int(sh.result.get("stars", 0))
				var rw: Dictionary = r.finish_shift(sh, key)
				if rw.is_empty():
					return {"won": false, "floor": int(r.data["floor"]), "stars": stars_total, "shifts": shifts, "perks": r.data["perks"].size()}
				if n["type"] == "boss":
					return {"won": true, "floor": int(r.data["floor"]), "stars": stars_total, "shifts": shifts, "perks": r.data["perks"].size()}
				_bot_pick(r, rw["choices"], pref)
			"shop":
				var st: Dictionary = r.shop_stock(key)
				for it in st["perks"]:
					if int(r.data["gold"]) >= int(it["price"]) and not it["sold"]:
						r.data["gold"] = int(r.data["gold"]) - int(it["price"])
						it["sold"] = true
						r.add_perk(it["id"])
				for it in st["upgrades"]:
					if int(r.data["gold"]) >= int(it["price"]) and not it["sold"]:
						r.data["gold"] = int(r.data["gold"]) - int(it["price"])
						it["sold"] = true
						r.upgrade_tool(it["id"])
				if int(r.data["hp"]) < int(r.data["max_hp"]) / 2 and int(r.data["gold"]) >= int(st["heal_cost"]):
					r.data["gold"] = int(r.data["gold"]) - int(st["heal_cost"])
					r.heal(15)
			"rest":
				if int(r.data["hp"]) < int(r.data["max_hp"]) * 0.7 or r.upgradable_tools().is_empty():
					r.heal(int(int(r.data["max_hp"]) * 0.35))
				else:
					r.upgrade_tool(r.upgradable_tools()[0])
			"event", "special":
				var eid: String = r.event_for(key, n["type"])
				var ev := Events.resolved(eid, meta["flags"])
				for opt in ev["options"]:
					if r.option_available(opt, meta):
						var res: Dictionary = r.apply_effects(opt["effects"], meta, key)
						for p in res["pending"]:
							if not r.upgradable_tools().is_empty():
								r.upgrade_tool(r.upgradable_tools()[0])
						break
	return {"won": false, "floor": int(r.data["floor"]), "stars": stars_total, "shifts": shifts, "perks": r.data["perks"].size()}

func _bot_pick(r, choices: Array, pref: String) -> void:
	if choices.is_empty():
		return
	for c in choices:
		if c["type"] == "perk" and pref != "" and Desk.PERKS[c["id"]].get("track", "") == pref:
			r.take_choice(c)
			return
	for c in choices:
		if c["type"] == "perk" and Desk.PERKS[c["id"]]["rarity"] == "rare":
			r.take_choice(c)
			return
	r.take_choice(choices[0])

func test_meta() -> void:
	check(Meta.rank_for(0) == 1, "rank 1 at 0 xp")
	check(Meta.rank_for(99) == 1 and Meta.rank_for(100) == 2, "rank 2 at 100 xp")
	check(Meta.rank_for(999999) == Meta.RANK_XP.size(), "max rank")
	check(Meta.xp_to_next(150) == [50, 150], "xp_to_next mid rank")
	check(Meta.xp_to_next(999999)[1] == 0, "xp_to_next at max")
	check(Meta.has(2, "device_track") and not Meta.has(1, "device_track"), "unlock gating")
	check(Meta.next_unlock(1)["rank"] == 2 and Meta.next_unlock(99).is_empty(), "next_unlock")
	var run := {"floor": 5, "stats": {"served": 30, "stars": 6, "elites": 1, "rewrites": 2}}
	var t := Meta.total(Meta.run_xp(run))
	check(t == 40 + 30 + 24 + 20 + 16, "run xp sum (%d)" % t)
	run["victory"] = true
	check(Meta.total(Meta.run_xp(run)) == t + 150, "victory bonus")
	run["overtime"] = true
	check(Meta.total(Meta.run_xp(run)) == (t + 150) + (t + 150) / 2, "overtime x1.5")

func test_tracks() -> void:
	for id in Meta.TRACKS.keys():
		var tr: Dictionary = Meta.TRACKS[id]
		check(Desk.PERKS.has(tr["perk"]) and Desk.TOOLS.has(tr["tool"]), "track kit exists " + id)
		var r = RunState.new()
		r.new_run(777, {"track": id, "rank": int(tr["rank"])})
		check(r.data["perks"].has(tr["perk"]), "track adds perk " + id)
		check(int(r.data["tools"][tr["tool"]]) == 2, "track adds Lv2 tool " + id)
		check(r.data["perks"].has("lanyard"), "everyone starts with the lanyard")
		var rng = Rng.new(5)
		var offer: Array = r.reward_choices(rng, "normal", 3)
		var fits := false
		for c in offer:
			if c["type"] == "perk" and Desk.PERKS[c["id"]].get("track", "") == id:
				fits = true
		check(fits or Desk.perks_for_track(id).all(func(p): return r.data["perks"].has(p)), "reward offer fits specialty " + id)
	var low = RunState.new()
	low.new_run(9, {"track": "", "rank": 1})
	for s in 40:
		for c in low.reward_choices(Rng.new(s), "elite", 4):
			check(c["type"] == "tool" or Desk.PERKS[c["id"]]["rarity"] != "rare", "rares locked below rank 3")
	var mug = RunState.new()
	mug.new_run(9, {"track": "", "rank": 7})
	check(mug.data["perks"].has("coffee_machine"), "rank 7 starts with coffee machine")

func test_daily() -> void:
	var Daily = load("res://src/data/daily.gd")
	var a: Array = Daily.missions_for("2026-12-08")
	check(a.size() == 3 and a == Daily.missions_for("2026-12-08"), "missions deterministic per date")
	check(a[0] != a[1] and a[1] != a[2] and a[0] != a[2], "missions distinct")
	var meta := {"xp": 0}
	Daily.ensure(meta)
	var big := {"served": 999, "stars": 99, "three_stars": 99, "rewrites": 99, "max_combo": 99, "best_customer": 9999, "elites": 99, "score": 999999, "floor": 99}
	var newly: Array = Daily.add_progress(meta, big)
	check(newly.size() == 3, "all missions complete with huge stats")
	var xp: int = Daily.claim(meta, 0)
	check(xp > 0 and int(meta["xp"]) == xp, "claim gives xp")
	check(Daily.claim(meta, 0) == 0, "cannot claim twice")
	var m2 := {"xp": 0}
	Daily.ensure(m2)
	Daily.add_progress(m2, {"max_combo": 9})
	Daily.add_progress(m2, {"max_combo": 4})
	for m in m2["daily"]["missions"]:
		if m["id"] == "combo":
			check(int(m["prog"]) == 9, "max missions keep best")
	for id in Daily.MISSIONS.keys():
		check(big.has(Daily.MISSIONS[id]["stat"]), "mission stat is fed by the game: " + id)
	var c: Dictionary = Daily.challenge("2026-12-08")
	check(c == Daily.challenge("2026-12-08") and Meta.TRACKS.has(c["track"]) and Daily.TWISTS.has(c["twist"]), "challenge deterministic")
	for tw in Daily.TWISTS.values():
		if tw.has("perk"):
			check(Desk.PERKS.has(tw["perk"]), "twist perk exists")

func test_reward_choices() -> void:
	var r = RunState.new()
	r.new_run(31, {"track": "enforce"})
	for s in 30:
		var ch: Array = r.reward_choices(Rng.new(s), "normal", 3)
		check(ch.size() == 3, "3 choices")
		var ids := {}
		var tools := 0
		for c in ch:
			check(not ids.has(c["id"]), "no duplicate choices")
			ids[c["id"]] = true
			if c["type"] == "tool":
				tools += 1
			else:
				check(not r.data["perks"].has(c["id"]), "never offers an owned perk")
		check(tools == 1, "exactly one tool upgrade offered")
	for id in Desk.TOOL_ORDER:
		r.data["tools"][id] = 3
	var ch2: Array = r.reward_choices(Rng.new(1), "normal", 3)
	check(ch2.all(func(c): return c["type"] == "perk"), "no upgrades when all tools are maxed")
	r.upgrade_tool("blade")
	check(int(r.data["tools"]["blade"]) == 3, "tool level capped at 3")

func test_shop() -> void:
	var r = RunState.new()
	r.new_run(12)
	var st: Dictionary = r.shop_stock("3:1")
	check(st["perks"].size() == 3 and st["upgrades"].size() == 2, "shop stocks 3 perks + 2 upgrades")
	check(r.shop_stock("3:1") == st, "shop stock is stable")
	for it in st["perks"]:
		check(int(it["price"]) >= 60, "perk price sane")

func test_finish_shift() -> void:
	var r = RunState.new()
	r.new_run(55)
	var key: String = r.available_nodes()[0]
	r.enter_node(key)
	var sh = r.make_shift(key)
	check(sh.tools["blade"] == 1 and sh.perks.has("lanyard"), "shift gets the build")
	Bot.play(sh, 0.3, 40.0, 1, 0.8)
	var g0 := int(r.data["gold"])
	var rw: Dictionary = r.finish_shift(sh, key)
	check(not rw.is_empty(), "good shift gives rewards")
	check(int(r.data["gold"]) == g0 + int(rw["gold"]), "pay added")
	check(rw["choices"].size() >= 2, "reward choices offered")
	check(int(r.data["stats"]["shifts"]) == 1 and int(r.data["stats"]["served"]) > 0, "stats tracked")
	var r2 = RunState.new()
	r2.new_run(56)
	var k2: String = r2.available_nodes()[0]
	r2.enter_node(k2)
	var s2 = r2.make_shift(k2)
	s2.hp = 0
	s2.tick(0.1)
	check(r2.finish_shift(s2, k2).is_empty(), "sanity 0 ends the run")

func test_full_runs() -> void:
	var wins := 0
	var floors := 0
	var n := 12
	for s in n:
		var res := sim_run(1000 + s, ["enforce", "negotiate", "exploit", "device"][s % 4])
		check(int(res["floor"]) >= 1, "run progresses")
		check(int(res["shifts"]) >= 1, "run plays shifts")
		if res["won"]:
			wins += 1
		floors += int(res["floor"])
	print("  full runs (avg player): %d/%d wins, avg floor %.1f" % [wins, n, floors / float(n)])
	check(floors / float(n) >= 4.0, "average player gets reasonably far")

func test_archetype_balance() -> void:
	var line := "  balance (wins/%d):" % 10
	for pref in ["enforce", "negotiate", "exploit", "device", ""]:
		var wins := 0
		for s in 10:
			if sim_run(2000 + s * 13, pref, {"think": 0.45, "err": 90.0, "skill": 0.45})["won"]:
				wins += 1
		line += " %s %d" % [pref if pref != "" else "none", wins]
		check(wins >= 1, "%s can win" % (pref if pref != "" else "no specialty"))
		check(wins <= 10, "sanity")
	print(line)
