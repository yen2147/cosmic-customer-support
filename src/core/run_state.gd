extends RefCounted
## Run (one shift) state + rules. Pure logic, JSON-serializable `data`. Shared by every platform and tests.

const Rng = preload("res://src/core/rng.gd")
const MapGen = preload("res://src/core/map_gen.gd")
const Cards = preload("res://src/data/cards.gd")
const Enemies = preload("res://src/data/enemies.gd")
const Relics = preload("res://src/data/relics.gd")
const Events = preload("res://src/data/events.gd")
const Battle = preload("res://src/core/battle.gd")
const Meta = preload("res://src/data/meta.gd")
## Global enemy toughness (tuned with the bot sims after specialties + combo rewards were added).
const ENEMY_HP := 1.15
const ENEMY_DMG := 1.3

const VERSION := 1

var data: Dictionary = {}

## opts: {track: specialty id or "", rank: meta rank (unlocks), overtime: bool}
## Defaults (no opts) = everything unlocked, no specialty — used by tests and simulations.
func new_run(seed_value: int, opts: Dictionary = {}) -> void:
	var deck := []
	for id in Cards.STARTER_DECK:
		deck.append({"id": id, "up": false})
	var rank := int(opts.get("rank", 99))
	var track: String = opts.get("track", "")
	var relics := ["lanyard"]
	if Meta.TRACKS.has(track):
		deck.append({"id": Meta.TRACKS[track]["card"], "up": false})
		relics.append(Meta.TRACKS[track]["relic"])
	if Meta.has(rank, "mug_start") and opts.has("rank"):
		relics.append("coffee_mug")
	var gold := 99 + (40 if Meta.has(rank, "bonus_gold") and opts.has("rank") else 0)
	data = {
		"version": VERSION, "seed": seed_value, "hp": 60, "max_hp": 60, "gold": gold,
		"track": track, "rank": rank, "overtime": bool(opts.get("overtime", false)), "meta_run": opts.has("rank"),
		"deck": deck, "relics": relics, "map": MapGen.generate(seed_value),
		"pos": "", "floor": 0, "seen_events": [], "events_at": {}, "shops": {}, "last_encounter": [],
		"stats": {"battles": 0, "elites": 0, "complaints": 0, "rewrites": 0, "damage": 0, "cards_played": 0, "max_glitch": 0},
		"finished": false, "victory": false, "intro_seen": false, "boss_intro_seen": false,
	}

func load_data(d: Dictionary) -> bool:
	if d.is_empty() or int(d.get("version", 0)) != VERSION:
		return false
	data = d
	_normalize()
	return true

## JSON turns ints into floats; restore the types the game logic expects.
func _normalize() -> void:
	for k in ["seed", "hp", "max_hp", "gold", "floor"]:
		data[k] = int(data[k])
	data["rank"] = int(data.get("rank", 99))
	var nodes: Dictionary = data["map"]["nodes"]
	for key in nodes.keys():
		var n: Dictionary = nodes[key]
		n["row"] = int(n["row"])
		n["col"] = int(n["col"])
		var nx := []
		for c in n["next"]:
			nx.append(int(c))
		n["next"] = nx
	for c in data["deck"]:
		c["up"] = bool(c.get("up", false))
	for k in data["stats"].keys():
		data["stats"][k] = int(data["stats"][k])

func rng_for(tag: String):
	return Rng.new(Rng.derive(int(data["seed"]), tag))

# ------------------------------------------------------------------ map

func node(key: String) -> Dictionary:
	return data["map"]["nodes"].get(key, {})

func available_nodes() -> Array:
	var out := []
	var nodes: Dictionary = data["map"]["nodes"]
	if data["pos"] == "":
		for key in nodes.keys():
			if nodes[key]["row"] == 0:
				out.append(key)
	else:
		var cur: Dictionary = nodes[data["pos"]]
		for c in cur["next"]:
			out.append("%d:%d" % [int(cur["row"]) + 1, int(c)])
	out.sort()
	return out

func enter_node(key: String) -> Dictionary:
	data["pos"] = key
	if not data.has("path"):
		data["path"] = []
	if not key in data["path"]:
		data["path"].append(key)
	var n := node(key)
	data["floor"] = int(n["row"]) + 1
	return n

func is_boss_node(key: String) -> bool:
	return key == data["map"]["boss"]

# ------------------------------------------------------------------ battles

func encounter_for(key: String) -> Array:
	var n := node(key)
	var tier := "normal"
	match n["type"]:
		"elite": tier = "elite"
		"boss": tier = "boss"
		_:
			tier = "easy" if int(n["row"]) <= 2 else "normal"
	var pool: Array = Enemies.ENCOUNTERS[tier].duplicate(true)
	if pool.size() > 1:
		pool.erase(data.get("last_encounter", []))
	var enc: Array = rng_for("enc:" + key).pick(pool)
	return enc.duplicate()

func battle_seed(key: String) -> int:
	return Rng.derive(int(data["seed"]), "battle:" + key)

func make_battle(key: String):
	var b = Battle.new()
	var enc := encounter_for(key)
	data["last_encounter"] = enc
	b.setup(data["deck"], enc, battle_seed(key), {"hp": data["hp"], "max_hp": data["max_hp"], "relics": data["relics"],
		"enemy_hp_mult": ENEMY_HP * (1.2 if data.get("overtime", false) else 1.0), "enemy_dmg_mult": ENEMY_DMG})
	return b

## Apply battle outcome. Returns rewards dict for the reward screen.
func finish_battle(b, key: String) -> Dictionary:
	var n := node(key)
	var s: Dictionary = data["stats"]
	s["battles"] += 1
	s["complaints"] += int(b.stats["complaints"])
	s["rewrites"] += int(b.stats["rewrites"])
	s["damage"] += int(b.stats["damage_dealt"])
	s["cards_played"] += int(b.stats["cards_played"])
	s["max_glitch"] = maxi(int(s["max_glitch"]), int(b.stats["max_glitch"]))
	data["hp"] = int(b.player["hp"])
	if b.phase != "won":
		return {}
	var heal := Relics.run_effect(data["relics"], "heal_after_battle")
	var bonus_gold := Relics.run_effect(data["relics"], "gold_after_battle")
	data["hp"] = mini(int(data["max_hp"]), int(data["hp"]) + heal)
	var rng = rng_for("reward:" + key)
	var gold := rng.randi_range(12, 20)
	var rarity_mode := "normal"
	var relic_choices := []
	match n["type"]:
		"elite":
			s["elites"] += 1
			gold = rng.randi_range(28, 36)
			rarity_mode = "elite"
			relic_choices = relic_choices_for(rng, 3)
		"boss":
			gold = 90
			rarity_mode = "boss"
	gold += int(b.complaint_gold) + bonus_gold
	data["gold"] = int(data["gold"]) + gold
	return {"gold": gold, "complaint_gold": int(b.complaint_gold), "cards": card_choices(rng, rarity_mode), "relic": "",
		"relic_choices": relic_choices, "healed": heal}

## Pick-1-of-N relic offer (elites). One always fits your specialty, if any are left.
func relic_choices_for(rng, n: int) -> Array:
	var out := []
	var track: String = data.get("track", "")
	if track != "":
		var tp := []
		for id in Relics.for_track(track):
			if not id in data["relics"]:
				tp.append(id)
		if not tp.is_empty():
			out.append(rng.pick(tp))
	var guard := 0
	while out.size() < n and guard < 40:
		guard += 1
		var id := random_relic(rng)
		if id != "" and not id in out:
			out.append(id)
	return out

func take_relic(id: String) -> void:
	if id != "" and not id in data["relics"]:
		data["relics"].append(id)

func roll_rarity(rng, mode: String) -> String:
	var w := {"common": 58, "uncommon": 34, "rare": 8}
	if mode == "elite":
		w = {"common": 40, "uncommon": 42, "rare": 18}
	elif mode == "boss":
		return "rare"
	elif mode == "shop":
		w = {"common": 50, "uncommon": 36, "rare": 14}
	return rng.weighted(w)

func card_choices(rng, mode: String, n: int = 3) -> Array:
	if mode != "shop" and data.get("meta_run", false) and Meta.has(int(data.get("rank", 99)), "four_choices"):
		n = maxi(n, 4)
	var out := []
	var guard := 0
	var track: String = data.get("track", "")
	# One choice always fits your specialty, so the deck grows an identity.
	if track != "" and mode != "shop":
		var tp := []
		var rars: Array = ["common", "uncommon"] if mode == "normal" else ["common", "uncommon", "rare"]
		for r in rars:
			for id in _unlocked_pool(r):
				if Cards.CARDS[id]["type"] == track:
					tp.append(id)
		if not tp.is_empty():
			out.append(rng.pick(tp))
	while out.size() < n and guard < 50:
		guard += 1
		var pool: Array = _unlocked_pool(roll_rarity(rng, mode))
		var id = rng.pick(pool)
		if id != null and not id in out:
			out.append(id)
	return out

func _unlocked_pool(rarity: String) -> Array:
	var pool: Array = Cards.reward_pool(rarity)
	if not Meta.has(int(data.get("rank", 99)), "rares"):
		var filtered := []
		for id in pool:
			if not id in Meta.LOCKED_RARES:
				filtered.append(id)
		# Every rare is locked before rank 3: a rare roll becomes an uncommon one.
		return filtered if not filtered.is_empty() else _unlocked_pool("uncommon")
	return pool

func random_relic(rng, rarity: String = "") -> String:
	var pool := []
	var rarities := [rarity] if rarity != "" else ["common", "common", "uncommon", "uncommon", "rare"]
	var r: String = rng.pick(rarities)
	for id in Relics.pool(r):
		if not id in data["relics"]:
			pool.append(id)
	if pool.is_empty():
		for rr in ["common", "uncommon", "rare"]:
			for id in Relics.pool(rr):
				if not id in data["relics"]:
					pool.append(id)
	if pool.is_empty():
		return ""
	return rng.pick(pool)

# ------------------------------------------------------------------ deck ops

func add_card(id: String, up: bool = false) -> void:
	data["deck"].append({"id": id, "up": up})

func remove_card(idx: int) -> void:
	if idx >= 0 and idx < data["deck"].size():
		data["deck"].remove_at(idx)

func upgrade_card(idx: int) -> void:
	if idx >= 0 and idx < data["deck"].size():
		data["deck"][idx]["up"] = true

func can_upgrade(idx: int) -> bool:
	if idx < 0 or idx >= data["deck"].size():
		return false
	var c: Dictionary = data["deck"][idx]
	return not c["up"] and Cards.CARDS[c["id"]].has("up")

func heal(n: int) -> void:
	data["hp"] = clampi(int(data["hp"]) + n, 0, int(data["max_hp"]))

func count_type(type: String) -> int:
	var n := 0
	for c in data["deck"]:
		if Cards.CARDS[c["id"]]["type"] == type:
			n += 1
	return n

# ------------------------------------------------------------------ events

func event_for(key: String, node_type: String) -> String:
	if not data.has("events_at"):
		data["events_at"] = {}
	if data["events_at"].has(key):
		return data["events_at"][key]
	var rng = rng_for("event:" + key)
	if node_type == "special":
		var vkeys := Events.VISITORS.keys()
		vkeys.sort()
		var vid: String = rng.pick(vkeys)
		data["events_at"][key] = vid
		return vid
	var pool := []
	for id in Events.EVENTS.keys():
		if not id in data["seen_events"]:
			pool.append(id)
	if pool.is_empty():
		pool = Events.EVENTS.keys()
	pool.sort()
	var id: String = rng.pick(pool)
	data["seen_events"].append(id)
	data["events_at"][key] = id
	return id

func option_available(opt: Dictionary, meta: Dictionary) -> bool:
	var cond: Dictionary = opt.get("cond", {})
	if cond.has("gold") and int(data["gold"]) < int(cond["gold"]):
		return false
	if cond.has("negotiate_cards") and count_type("negotiate") < int(cond["negotiate_cards"]):
		return false
	if cond.has("clues") and int(meta.get("clues", 0)) < int(cond["clues"]):
		return false
	if cond.has("flag") and not meta.get("flags", {}).get(cond["flag"], false):
		return false
	return true

## Applies effects. Returns list of UI choice ops still to resolve (remove_choice etc.) and gained items.
func apply_effects(effects: Array, meta: Dictionary, tag: String) -> Dictionary:
	var rng = rng_for("fx:" + tag)
	var pending := []
	var gained := {"cards": [], "relics": []}
	for eff in effects:
		match eff["op"]:
			"gold":
				data["gold"] = maxi(0, int(data["gold"]) + int(eff["n"]))
			"hp":
				data["hp"] = clampi(int(data["hp"]) + int(eff["n"]), 1, int(data["max_hp"]))
			"heal":
				heal(int(eff["n"]))
			"max_hp":
				data["max_hp"] = maxi(10, int(data["max_hp"]) + int(eff["n"]))
				data["hp"] = clampi(int(data["hp"]) + maxi(0, int(eff["n"])), 1, int(data["max_hp"]))
			"add_card":
				add_card(eff["id"], bool(eff.get("up", false)))
				gained["cards"].append(eff["id"])
			"add_random":
				var id = rng.pick(Cards.reward_pool(eff["rarity"]))
				if id != null:
					add_card(id)
					gained["cards"].append(id)
			"upgrade_random":
				var idxs := []
				for i in data["deck"].size():
					if can_upgrade(i):
						idxs.append(i)
				for i in rng.sample(idxs, int(eff["n"])):
					upgrade_card(i)
			"relic":
				var rid: String = eff.get("id", "")
				if rid == "" or rid in data["relics"]:
					rid = random_relic(rng, eff.get("rarity", ""))
				if rid != "":
					data["relics"].append(rid)
					gained["relics"].append(rid)
			"meta_flag":
				if not meta.has("flags"):
					meta["flags"] = {}
				meta["flags"][eff["key"]] = true
			"clue":
				meta["clues"] = int(meta.get("clues", 0)) + 1
			"remove_choice", "upgrade_choice", "duplicate_choice":
				pending.append(eff["op"])
	return {"pending": pending, "gained": gained}

# ------------------------------------------------------------------ shop

func shop_stock(key: String) -> Dictionary:
	if data["shops"].has(key):
		return data["shops"][key]
	var rng = rng_for("shop:" + key)
	var cards := []
	for id in card_choices(rng, "shop", 5):
		var r: String = Cards.CARDS[id]["rarity"]
		cards.append({"id": id, "price": Cards.price(r) + rng.randi_range(-6, 8), "sold": false})
	var relics := []
	for i in 2:
		var rid := random_relic(rng)
		if rid != "" and not rid in relics.map(func(x): return x["id"]):
			var price := 150
			match Relics.INFO[rid]["rarity"]:
				"common": price = 140
				"uncommon": price = 190
				"rare": price = 260
			relics.append({"id": rid, "price": price + rng.randi_range(-10, 10), "sold": false})
	var stock := {"cards": cards, "relics": relics, "remove_cost": 75, "removed": false, "heal_cost": 40, "healed": false}
	data["shops"][key] = stock
	return stock
