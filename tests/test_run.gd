extends RefCounted
## Run-level tests + balance simulation (bot plays complete shifts with archetype preferences).

const RunState = preload("res://src/core/run_state.gd")
const MapGen = preload("res://src/core/map_gen.gd")
const Bot = preload("res://src/core/bot.gd")
const Cards = preload("res://src/data/cards.gd")
const Events = preload("res://src/data/events.gd")
const Rng = preload("res://src/core/rng.gd")
const Meta = preload("res://src/data/meta.gd")
const Battle = preload("res://src/core/battle.gd")
const Relics = preload("res://src/data/relics.gd")

const SUITES := ["test_map_gen", "test_map_determinism", "test_save_roundtrip", "test_events_apply", "test_meta", "test_tracks", "test_chain", "test_daily", "test_relic_choices", "test_training_deck", "test_full_runs", "test_archetype_balance"]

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
	r.add_card("kpi_slam", true)
	var json := JSON.stringify(r.data)
	var r2 = RunState.new()
	check(r2.load_data(JSON.parse_string(json)), "load ok")
	check(r2.data["deck"].size() == r.data["deck"].size(), "deck preserved")
	check(r2.available_nodes() == r.available_nodes(), "map navigation preserved after JSON")
	check(typeof(r2.data["hp"]) == TYPE_INT, "hp int after load")
	check(r2.encounter_for(key) == r.encounter_for(key), "same encounter after reload")
	var bad = RunState.new()
	check(not bad.load_data({"version": 999}), "rejects incompatible save version")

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

## Plays a whole run with a bot. pref = preferred card type for picks ("" = any). Returns summary.
func sim_run(seed_value: int, pref: String, opts := {}) -> Dictionary:
	var r = RunState.new()
	r.new_run(seed_value, opts)
	var meta := {"flags": {}, "clues": 0}
	var rng = Rng.new(seed_value + 1)
	var floors := 0
	while true:
		var avail: Array = r.available_nodes()
		if avail.is_empty():
			break
		var key: String = rng.pick(avail)
		var n: Dictionary = r.enter_node(key)
		floors += 1
		match n["type"]:
			"battle", "elite", "boss":
				var b = r.make_battle(key)
				b.start()
				var bot = Bot.new("greedy", seed_value + floors)
				bot.play_battle(b)
				check(b.is_over(), "run battle finished")
				var rewards: Dictionary = r.finish_battle(b, key)
				if b.phase != "won":
					return {"won": false, "floor": floors, "deck": r.data["deck"].size()}
				if not rewards.get("relic_choices", []).is_empty():
					r.take_relic(rewards["relic_choices"][0])
				var picks: Array = rewards["cards"]
				var chosen := ""
				# Like a person: lean into the specialty, but stop at ~6 cards of it and take other good cards.
				var have := 0
				for c in r.data["deck"]:
					if Cards.CARDS[c["id"]]["type"] == pref:
						have += 1
				var p2: String = pref if have < 6 else ""
				for id in picks:
					if p2 == "" or Cards.CARDS[id]["type"] == p2:
						chosen = id
						break
				if chosen == "" and p2 == "" and not picks.is_empty():
					chosen = picks[0]
				if chosen != "":
					r.add_card(chosen)
				if n["type"] == "boss":
					return {"won": true, "floor": floors, "deck": r.data["deck"].size()}
			"rest":
				if r.data["hp"] < r.data["max_hp"] * 0.6:
					r.heal(int(r.data["max_hp"] * 0.3))
				else:
					for i in r.data["deck"].size():
						if r.can_upgrade(i):
							r.upgrade_card(i)
							break
			"shop":
				var stock: Dictionary = r.shop_stock(key)
				for c in stock["cards"]:
					if not c["sold"] and r.data["gold"] >= c["price"] and (pref == "" or Cards.CARDS[c["id"]]["type"] == pref):
						r.data["gold"] -= int(c["price"])
						c["sold"] = true
						r.add_card(c["id"])
				if not stock["removed"] and r.data["gold"] >= stock["remove_cost"]:
					for i in r.data["deck"].size():
						if r.data["deck"][i]["id"] in ["coffee_splash", "please_calm"]:
							r.remove_card(i)
							r.data["gold"] -= int(stock["remove_cost"])
							stock["removed"] = true
							break
			"event", "special":
				var eid: String = r.event_for(key, n["type"])
				var ev := Events.resolved(eid, meta["flags"])
				for opt in ev["options"]:
					if r.option_available(opt, meta):
						var res: Dictionary = r.apply_effects(opt["effects"], meta, key)
						for p in res["pending"]:
							if p == "remove_choice" and r.data["deck"].size() > 5:
								r.remove_card(0)
							elif p == "duplicate_choice":
								r.add_card(r.data["deck"][r.data["deck"].size() - 1]["id"])
						break
		check(r.data["hp"] >= 0, "hp non-negative")
	return {"won": false, "floor": floors, "deck": r.data["deck"].size()}

func test_meta() -> void:
	check(Meta.rank_for(0) == 1, "rank 1 at 0 xp")
	check(Meta.rank_for(99) == 1 and Meta.rank_for(100) == 2, "rank 2 at 100 xp")
	check(Meta.rank_for(999999) == Meta.RANK_XP.size(), "max rank")
	check(Meta.xp_to_next(150) == [50, 150], "xp_to_next mid rank")
	check(Meta.xp_to_next(999999)[1] == 0, "xp_to_next at max")
	check(Meta.has(2, "device_track") and not Meta.has(1, "device_track"), "unlock gating")
	check(Meta.next_unlock(1)["rank"] == 2 and Meta.next_unlock(99).is_empty(), "next_unlock")
	var run := {"floor": 5, "stats": {"battles": 3, "elites": 1, "complaints": 2, "rewrites": 1}}
	var t := Meta.total(Meta.run_xp(run))
	check(t == 40 + 15 + 25 + 12 + 10, "run xp sum (%d)" % t)
	check(t > 0, "a lost run still earns xp")
	run["victory"] = true
	check(Meta.total(Meta.run_xp(run)) == t + 150, "victory bonus")
	run["overtime"] = true
	check(Meta.total(Meta.run_xp(run)) == (t + 150) + (t + 150) / 2, "overtime x1.5")

func test_tracks() -> void:
	for id in Meta.TRACKS.keys():
		var tr: Dictionary = Meta.TRACKS[id]
		check(Cards.has(tr["card"]), "track card exists " + id)
		var r = RunState.new()
		r.new_run(777, {"track": id, "rank": int(tr["rank"])})
		var ids := []
		for c in r.data["deck"]:
			ids.append(c["id"])
		check(ids.has(tr["card"]), "track adds card " + id)
		check(r.data["relics"].has(tr["relic"]), "track adds relic " + id)
		for i in 30:
			var ch: Array = r.card_choices(Rng.new(i), "elite")
			check(ch.size() == 3, "rank 1 gets 3 choices")
			var match_type := false
			for c in ch:
				check(not Meta.LOCKED_RARES.has(c), "locked rare not offered below rank 3")
				if Cards.get_def(c)["type"] == id:
					match_type = true
			check(match_type, "a choice matches the specialty " + id)
	var r2 = RunState.new()
	r2.new_run(778, {"track": "exploit", "rank": 7})
	check(r2.card_choices(Rng.new(1), "normal").size() == 4, "rank 5+ gets 4 choices")
	check(r2.data["relics"].has("coffee_mug"), "rank 7 starts with the mug")
	var r3 = RunState.new()
	r3.new_run(779)
	check(r3.card_choices(Rng.new(1), "normal").size() == 3, "default run keeps 3 choices")
	var r4 = RunState.new()
	r4.new_run(780, {"track": "enforce", "rank": 6, "overtime": true})
	var b = r4.make_battle(r4.available_nodes()[0])
	check(b.enemy_hp_mult > 1.1, "overtime raises enemy hp")

func test_chain() -> void:
	var b = Battle.new()
	var deck := []
	for i in 10:
		deck.append({"id": "coffee_splash", "up": false})
	b.setup(deck, ["late_notice", "late_notice"], 5, {"hp": 60, "max_hp": 60, "relics": [], "enemy_hp_mult": 5.0})
	b.start()
	b.take_events()
	b.energy = 99
	var hand_before: int = b.hand.size()
	var en_before: int = b.energy
	var chain_n := []
	for i in 3:
		b.play_card(0, b.living_enemies()[0]["uid"])
		for ev in b.take_events():
			if ev["t"] == "chain":
				chain_n.append(int(ev["n"]))
		if b.is_over():
			break
	check(chain_n.has(2), "chain event from 2nd card")
	check(b.is_over() or b.hand.size() == hand_before - 3 + 1, "3rd card draws 1 (%d -> %d)" % [hand_before, b.hand.size()])

func test_daily() -> void:
	var Daily = load("res://src/data/daily.gd")
	var a: Array = Daily.missions_for("2026-12-08")
	check(a.size() == 3 and a == Daily.missions_for("2026-12-08"), "missions deterministic per date")
	check(a[0] != a[1] and a[1] != a[2] and a[0] != a[2], "missions distinct")
	var meta := {"xp": 0}
	var d: Dictionary = Daily.ensure(meta, "2026-12-08")
	check(d["missions"].size() == 3, "daily ensure creates missions")
	var big := {"battles": 99, "complaints": 99, "rewrites": 99, "max_chain": 99, "max_hit": 99, "elites": 99, "damage": 9999, "floor": 99}
	var newly: Array = Daily.add_progress(meta, big) if Daily.today() == "2026-12-08" else []
	# progress for another date's dict: use ensure with today's date instead
	meta = {"xp": 0}
	Daily.ensure(meta)
	newly = Daily.add_progress(meta, big)
	check(newly.size() == 3, "all missions complete with huge stats")
	var xp: int = Daily.claim(meta, 0)
	check(xp > 0 and int(meta["xp"]) == xp, "claim gives xp")
	check(Daily.claim(meta, 0) == 0, "cannot claim twice")
	var m2 := {"xp": 0}
	Daily.ensure(m2)
	Daily.add_progress(m2, {"max_hit": 5})
	Daily.add_progress(m2, {"max_hit": 3})
	for m in m2["daily"]["missions"]:
		if m["id"] == "big_hit":
			check(int(m["prog"]) == 5, "max missions keep best")
	var c: Dictionary = Daily.challenge("2026-12-08")
	check(c == Daily.challenge("2026-12-08") and Meta.TRACKS.has(c["track"]) and Daily.TWISTS.has(c["twist"]), "challenge deterministic")
	for tw in Daily.TWISTS.values():
		if tw.has("relic"):
			check(Relics.INFO.has(tw["relic"]), "twist relic exists")

func test_relic_choices() -> void:
	for id in Relics.INFO.keys():
		check(load("res://src/art/pixel_art.gd").ICONS.has(Relics.INFO[id]["icon"]), "relic icon exists " + id)
	for track in Meta.TRACKS.keys():
		var r = RunState.new()
		r.new_run(4000, {"track": track, "rank": 9})
		for i in 10:
			var ch: Array = r.relic_choices_for(Rng.new(i), 3)
			check(ch.size() == 3, "3 relic choices")
			check(Relics.INFO[ch[0]].get("track", "") == track, "first relic choice fits specialty " + track)
			for id in ch:
				check(not id in r.data["relics"], "relic choice not owned")
			check(ch[0] != ch[1] and ch[1] != ch[2] and ch[0] != ch[2], "relic choices distinct")

func test_training_deck() -> void:
	var b = Battle.new()
	var deck := []
	for id in ["coffee_splash", "please_calm", "coffee_splash", "coffee_splash", "please_calm", "system_error", "coffee_splash", "coffee_splash", "coffee_splash", "please_calm"]:
		deck.append({"id": id, "up": false})
	b.setup(deck, ["trainee"], 1, {"hp": 60, "max_hp": 60, "relics": [], "no_shuffle": true})
	b.start()
	var ids := []
	for c in b.hand:
		ids.append(c["id"])
	check(ids == ["coffee_splash", "please_calm", "coffee_splash", "coffee_splash", "please_calm"], "training hand drawn in order")
	check(b.incoming_damage()["total"] == 6, "training enemy hits 6")
	var calm := ids.find("please_calm")
	b.play_card(calm, -1)
	check(b.incoming_damage()["after_block"] == 1, "block preview 6-5=1")

func test_full_runs() -> void:
	var wins := 0
	var n := 30
	var floor_sum := 0
	for s in n:
		var res := sim_run(10000 + s, "")
		if res["won"]:
			wins += 1
		floor_sum += int(res["floor"])
	print("  full runs (any picks): %d/%d won, avg floor %.1f" % [wins, n, floor_sum / float(n)])
	check(true, "full runs completed")

func test_archetype_balance() -> void:
	var n := int(OS.get_environment("BALANCE_N")) if OS.get_environment("BALANCE_N") != "" else 40
	for rank in [1, 7]:
		for pref in ["enforce", "negotiate", "exploit", "device"]:
			var wins := 0
			var floor_sum := 0
			for s in n:
				var res := sim_run(20000 + s, pref, {"track": pref, "rank": rank})
				if res["won"]:
					wins += 1
				floor_sum += int(res["floor"])
			print("  rank %d %-9s : win %3.0f%%  avg floor %.1f" % [rank, pref, 100.0 * wins / n, floor_sum / float(n)])
	check(true, "archetype sims completed")
