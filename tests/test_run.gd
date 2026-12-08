extends RefCounted
## Run-level tests + balance simulation (bot plays complete shifts with archetype preferences).

const RunState = preload("res://src/core/run_state.gd")
const MapGen = preload("res://src/core/map_gen.gd")
const Bot = preload("res://src/core/bot.gd")
const Cards = preload("res://src/data/cards.gd")
const Events = preload("res://src/data/events.gd")
const Rng = preload("res://src/core/rng.gd")

const SUITES := ["test_map_gen", "test_map_determinism", "test_save_roundtrip", "test_events_apply", "test_full_runs", "test_archetype_balance"]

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
func sim_run(seed_value: int, pref: String) -> Dictionary:
	var r = RunState.new()
	r.new_run(seed_value)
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
				var picks: Array = rewards["cards"]
				var chosen := ""
				for id in picks:
					if pref == "" or Cards.CARDS[id]["type"] == pref:
						chosen = id
						break
				if chosen == "" and pref == "" and not picks.is_empty():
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
	for pref in ["enforce", "negotiate", "exploit", "device"]:
		var wins := 0
		var floor_sum := 0
		for s in n:
			var res := sim_run(20000 + s, pref)
			if res["won"]:
				wins += 1
			floor_sum += int(res["floor"])
		print("  archetype %-9s : win %3.0f%%  avg floor %.1f" % [pref, 100.0 * wins / n, floor_sum / float(n)])
	check(true, "archetype sims completed")
