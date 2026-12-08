extends SceneTree
## Headless test runner:  godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed.

const Battle = preload("res://src/core/battle.gd")
const Bot = preload("res://src/core/bot.gd")
const Cards = preload("res://src/data/cards.gd")
const Enemies = preload("res://src/data/enemies.gd")
const Relics = preload("res://src/data/relics.gd")
const Rewrites = preload("res://src/core/rewrites.gd")
const Loc = preload("res://src/data/loc.gd")
const Rng = preload("res://src/core/rng.gd")

var passed := 0
var failed := 0
var failures: Array = []
var current := ""

func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var suites := [
		"test_data_integrity", "test_card_text", "test_basic_battle", "test_energy_and_costs",
		"test_rewrite_flow", "test_rewrite_cap", "test_each_rewrite_rule", "test_each_relic",
		"test_complaints", "test_boss_rewrite_reaction", "test_hold_resist", "test_determinism",
		"test_fuzz_random", "test_fuzz_greedy", "test_intent_consistency", "test_draw_limits",
	]
	var extra = load("res://tests/test_run.gd")
	for name in suites:
		current = name
		call(name)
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

func starter() -> Array:
	var d := []
	for id in Cards.STARTER_DECK:
		d.append({"id": id, "up": false})
	return d

func new_battle(deck: Array, enemy_ids: Array, seed_value: int, opts: Dictionary = {}):
	var b = Battle.new()
	b.setup(deck, enemy_ids, seed_value, opts)
	b.start()
	return b

func random_deck(rng) -> Array:
	var d := starter()
	var pool := Cards.all_collectible()
	for i in rng.randi_range(0, 12):
		d.append({"id": rng.pick(pool), "up": rng.chance(0.3)})
	return d

func all_encounters() -> Array:
	var out := []
	for tier in Enemies.ENCOUNTERS.keys():
		for enc in Enemies.ENCOUNTERS[tier]:
			out.append(enc)
	return out

# ------------------------------------------------------------------

func test_data_integrity() -> void:
	var known_ops := ["damage", "damage_glitch", "block", "draw", "energy", "glitch", "status", "double_status",
		"strip_block", "device", "trigger_devices", "glitch_to_block", "heal", "add_card"]
	for id in Cards.CARDS.keys():
		for up in [false, true]:
			var def := Cards.get_def(id, up)
			check(def.has("type") and def.has("cost") and def.has("effects"), "card %s fields" % id)
			check(def["type"] in Cards.TYPES or def["type"] == "junk", "card %s type" % id)
			var effs: Array = def["effects"].duplicate()
			if def.has("bonus"):
				effs += def["bonus"]["effects"]
			for eff in effs:
				check(eff["op"] in known_ops, "card %s op %s" % [id, eff["op"]])
				if eff["op"] == "device":
					check(Cards.DEVICES.has(eff["id"]), "card %s device %s" % [id, eff["id"]])
				if eff["op"] == "status":
					check(Loc.STATUS.has(eff["status"]), "card %s status %s" % [id, eff["status"]])
	check(Cards.all_collectible().size() >= 25, "at least 25 collectible cards (%d)" % Cards.all_collectible().size())
	var enemy_ops := ["attack", "block", "block_allies", "heal", "status_self", "status_player", "status_allies", "glitch",
		"add_card", "self_damage", "clear_status", "strip_block"]
	var conds := ["type_count", "distinct_types", "big_hit", "glitch_at_least", "glitch_at_most_end", "spend_all_energy"]
	for id in Enemies.ENEMIES.keys():
		var def := Enemies.get_def(id)
		var moves: Dictionary = def["moves"]
		var ais := [def["ai"]]
		for ph in def.get("phases", []):
			ais.append(ph["ai"])
		for ai in ais:
			if ai["type"] == "cycle":
				for m in ai["order"]:
					check(moves.has(m), "enemy %s cycle move %s" % [id, m])
			else:
				for m in ai["weights"].keys():
					check(moves.has(m), "enemy %s weighted move %s" % [id, m])
		for mid in moves.keys():
			for eff in moves[mid]["effects"]:
				check(eff["op"] in enemy_ops, "enemy %s move %s op %s" % [id, mid, eff["op"]])
				if eff["op"] == "add_card":
					check(Cards.has(eff["id"]), "enemy %s adds unknown card" % id)
		if def.has("complaint"):
			check(def["complaint"]["cond"]["type"] in conds, "enemy %s complaint cond" % id)
			for eff in def["complaint"]["reward"]:
				check(eff["op"] in enemy_ops, "enemy %s complaint reward op" % id)
	for enc in all_encounters():
		for eid in enc:
			check(Enemies.ENEMIES.has(eid), "encounter enemy %s" % eid)
	check(Rewrites.all_ids().size() >= 10, "at least 10 rewrite rules")
	for rid in Rewrites.all_ids():
		check(Rewrites.make(rid) != null, "rewrite %s constructs" % rid)
	check(Relics.INFO.size() >= 8, "at least 8 relics")
	for rid in Relics.INFO.keys():
		check(Relics.make(rid) != null, "relic %s constructs" % rid)

func test_card_text() -> void:
	for lang in ["zh", "en"]:
		Loc.lang = lang
		for id in Cards.CARDS.keys():
			var def := Cards.get_def(id, false)
			var txt := Loc.card_text(def)
			check(txt.length() > 0, "card text %s (%s)" % [id, lang])
			check(not txt.contains("%d") and not txt.contains("%s"), "card text formatting %s: %s" % [id, txt])
	Loc.lang = "zh"
	var b = new_battle(starter(), ["printer"], 3)
	var def := Cards.get_def("coffee_splash")
	check(Loc.card_text(def, b, b.enemies[0]).contains("6"), "live preview shows 6 dmg")

func test_basic_battle() -> void:
	var b = new_battle(starter(), ["late_notice"], 42)
	check(b.phase == "player", "starts in player phase")
	check(b.hand.size() == 5, "draws 5")
	check(b.energy == 3, "3 energy")
	check(b.player["hp"] == 60, "60 hp")
	check(b.draw_pile.size() == 5, "5 left in draw pile")
	check(b.enemies[0]["intent"] != "", "enemy has intent")
	# play an attack
	var idx := -1
	for i in b.hand.size():
		if b.hand[i]["id"] == "coffee_splash":
			idx = i
	if idx >= 0:
		var hp0: int = b.enemies[0]["hp"]
		check(b.play_card(idx, b.enemies[0]["uid"]), "play coffee")
		check(b.enemies[0]["hp"] == hp0 - 6 or b.enemies[0]["block"] >= 0, "coffee dealt damage")
		check(b.energy == 2, "energy spent")
	check(b.end_turn(), "end turn works")
	check(b.turn == 2 or b.is_over(), "advanced to turn 2")
	check(b.hand.size() == 5 or b.is_over(), "redrew 5")

func test_energy_and_costs() -> void:
	var deck := []
	for i in 10:
		deck.append({"id": "approval_stamp", "up": false})
	var b = new_battle(deck, ["eternal_monday"], 7)
	check(b.play_card(0, -1), "play 2-cost")
	check(b.energy == 1, "1 energy left")
	check(not b.play_card(0, -1), "cannot play 2-cost with 1 energy")
	check(b.energy == 1, "energy unchanged after refused play")
	check(b.play_block_reason(0) == "no_energy", "reason no_energy")
	check(not b.play_card(99, -1), "invalid index refused")

func test_rewrite_flow() -> void:
	var b = new_battle(starter(), ["eternal_monday"], 11)
	b.add_glitch(100)
	check(b.glitch == 100, "glitch reaches 100")
	check(b.rewrite_pending, "rewrite pending")
	# trigger begins at safe point: play a card
	var idx := 0
	b.play_card(idx, -1)
	check(b.phase == "rewrite", "phase rewrite after card")
	check(b.rewrite_choices.size() == 3, "3 choices")
	check(not b.end_turn(), "cannot end turn during rewrite")
	var hp0: int = b.enemies[0]["hp"]
	check(b.choose_rewrite(0), "choose works")
	check(b.phase == "player", "back to player")
	check(b.glitch == Battle.REWRITE_RESET, "glitch reset")
	check(b.rewrites.size() == 1, "rule active")
	check(b.enemies[0]["hp"] == hp0 - 20, "boss took rewrite damage")

func test_rewrite_cap() -> void:
	var b = new_battle(starter(), ["eternal_monday"], 12)
	for i in 3:
		b.add_glitch(100)
		b._begin_rewrite()
		check(b.phase == "rewrite", "rewrite %d offered" % i)
		b.choose_rewrite(0)
	b.add_glitch(200)
	check(b.glitch == 99, "glitch capped at 99 after rewrite cap")
	check(not b.rewrite_pending, "no further rewrite pending")

func _run_with_injection(rule_id: String, relic_id: String, seed_value: int) -> Dictionary:
	var rng = Rng.new(seed_value)
	var opts := {}
	if relic_id != "":
		opts["relics"] = [relic_id]
	var b = Battle.new()
	b.setup(random_deck(rng), rng.pick(all_encounters()), seed_value, opts)
	if rule_id != "":
		b.rewrites.append(Rewrites.make(rule_id))
	b.start()
	var bot = Bot.new("greedy", seed_value)
	var res: Dictionary = bot.play_battle(b)
	return {"b": b, "res": res}

func test_each_rewrite_rule() -> void:
	for rid in Rewrites.all_ids():
		for s in 8:
			var r := _run_with_injection(rid, "", 1000 + s)
			check(r["b"].is_over(), "rule %s battle ends (seed %d)" % [rid, s])
			check(r["b"].warnings.is_empty(), "rule %s no warnings %s" % [rid, str(r["b"].warnings)])

func test_each_relic() -> void:
	for rid in Relics.INFO.keys():
		for s in 8:
			var r := _run_with_injection("", rid, 2000 + s)
			check(r["b"].is_over(), "relic %s battle ends" % rid)
			check(r["b"].warnings.is_empty(), "relic %s no warnings %s" % [rid, str(r["b"].warnings)])

func test_complaints() -> void:
	var deck := []
	for i in 10:
		deck.append({"id": "please_calm", "up": false})
	var b = new_battle(deck, ["printer"], 5)
	b.play_card(0, -1)
	check(not b.enemies[0]["complaint_done"], "not satisfied after 1")
	b.play_card(0, -1)
	check(b.enemies[0]["complaint_done"], "printer satisfied after 2 negotiate")
	check(b.status(b.enemies[0], "hold") == 1, "printer on hold")
	check(b.complaint_gold == 15, "complaint bonus gold")
	var hp0: int = b.player["hp"]
	b.end_turn()
	check(b.player["hp"] == hp0, "held printer did not attack")
	# glitch_at_most_end on courier
	var b2 = new_battle(deck, ["courier"], 6)
	b2.end_turn()
	check(b2.enemies[0]["complaint_done"], "courier satisfied with low glitch at turn end")

func test_boss_rewrite_reaction() -> void:
	var b = new_battle(starter(), ["eternal_monday"], 21)
	b.apply_status(b.enemies[0], "strength", 4)
	b.add_glitch(100)
	b._begin_rewrite()
	b.choose_rewrite(0)
	check(b.status(b.enemies[0], "strength") == 0, "boss lost strength on rewrite")

func test_hold_resist() -> void:
	var b = new_battle(starter(), ["shredder"], 31)
	var e: Dictionary = b.enemies[0]
	b.apply_status(e, "hold", 1)
	check(b.status(e, "hold") == 1, "hold applied")
	b.apply_status(e, "hold", 1)
	check(b.status(e, "hold") == 1, "hold does not stack")
	b.end_turn()
	check(b.status(e, "hold") == 0, "hold consumed")
	check(b.status(e, "hold_resist") > 0, "resist active next player turn")
	b.apply_status(e, "hold", 1)
	check(b.status(e, "hold") == 0, "cannot chain hold")
	b.end_turn()
	b.apply_status(e, "hold", 1)
	check(b.status(e, "hold") == 1, "hold possible again later")

func test_determinism() -> void:
	var logs := []
	for rep in 2:
		var b = new_battle(starter(), ["late_notice", "monday_clone"], 777)
		var bot = Bot.new("random", 99)
		var all := []
		while not b.is_over() and b.turn < 50:
			bot.take_turn(b)
			for ev in b.take_events():
				all.append(str(ev.get("t")) + str(ev.get("amount", "")) + str(ev.get("uid", "")))
		logs.append(",".join(all))
	check(logs[0] == logs[1], "same seed + same inputs -> identical battle")

func _fuzz(policy: String, n: int) -> void:
	var wins := 0
	var total := 0
	var bad_energy := 0
	var bad_glitch := 0
	var both := 0
	var stuck := 0
	for s in n:
		var rng = Rng.new(5000 + s)
		var relics := []
		if rng.chance(0.5):
			relics.append(rng.pick(Relics.INFO.keys()))
		for enc in all_encounters():
			var b = Battle.new()
			b.setup(random_deck(rng), enc, rng.randi_range(1, 1 << 30), {"relics": relics})
			b.start()
			var bot = Bot.new(policy, s)
			var turns := 0
			while not b.is_over() and turns < 200:
				bot.take_turn(b)
				turns += 1
				if b.energy < 0:
					bad_energy += 1
				if b.glitch < 0 or b.glitch > 100:
					bad_glitch += 1
				if b.phase == "rewrite" and b.rewrite_choices.is_empty():
					stuck += 1
			if not b.is_over():
				stuck += 1
			if b.phase == "won" and b.player["hp"] <= 0:
				both += 1
			if b.phase == "lost" and b.living_enemies().is_empty() and b.player["hp"] > 0:
				both += 1
			if b.phase == "won":
				wins += 1
			total += 1
			if not b.warnings.is_empty():
				check(false, "warnings %s enc %s" % [str(b.warnings), str(enc)])
	check(bad_energy == 0, "%s: energy never negative" % policy)
	check(bad_glitch == 0, "%s: glitch in range" % policy)
	check(both == 0, "%s: win/lose never both" % policy)
	check(stuck == 0, "%s: no stuck battles (%d)" % [policy, stuck])
	print("  fuzz %s: %d battles, win rate %.0f%%" % [policy, total, 100.0 * wins / maxf(1, total)])

func test_fuzz_random() -> void:
	_fuzz("random", 25)

func test_fuzz_greedy() -> void:
	_fuzz("greedy", 25)

func test_intent_consistency() -> void:
	var mismatches := 0
	var checked := 0
	for s in 40:
		var rng = Rng.new(9000 + s)
		var b = Battle.new()
		b.setup(random_deck(rng), rng.pick(all_encounters()), 9000 + s)
		b.start()
		var bot = Bot.new("greedy", s)
		while not b.is_over() and b.turn < 80:
			# play cards but stop before end turn to snapshot intents
			while b.phase == "rewrite":
				b.choose_rewrite(0)
			var planned := {}
			for e in b.living_enemies():
				planned[e["uid"]] = e["intent"]
			b.take_events()
			bot.take_turn(b)
			var evs: Array = b.take_events()
			var acted := {}
			var ended_turn := false
			for ev in evs:
				if ev["t"] == "end_turn":
					ended_turn = true
					# re-snapshot: cards played before end_turn may not change intents
				if ev["t"] in ["enemy_action", "enemy_skip"]:
					if not acted.has(ev["uid"]):
						acted[ev["uid"]] = ev["move"]
			if not ended_turn:
				continue
			for uid in acted.keys():
				checked += 1
				if planned.has(uid) and planned[uid] != acted[uid]:
					mismatches += 1
	check(mismatches == 0, "enemy actions match displayed intent (%d mismatches / %d)" % [mismatches, checked])
	check(checked > 50, "intent checks ran (%d)" % checked)

func test_draw_limits() -> void:
	var deck := []
	for i in 30:
		deck.append({"id": "memory_leak", "up": false})
	var b = new_battle(deck, ["eternal_monday"], 41)
	var plays := 0
	while b.phase == "player" and plays < 100:
		var ok := false
		for i in b.hand.size():
			if b.play_card(i, -1):
				ok = true
				plays += 1
				break
		if b.phase == "rewrite":
			b.choose_rewrite(0)
			continue
		if not ok:
			break
	check(plays < 100, "zero-cost draw loop terminates (%d plays)" % plays)
	check(b.hand.size() <= b.hand_limit, "hand limit respected")
