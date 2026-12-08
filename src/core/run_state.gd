extends RefCounted
## Run state + rules. Pure logic, JSON-serializable `data`. Shared by every platform and tests.
## A run = climbing the department map; each fight node is a real-time SHIFT at the counter.
## Your build = tool levels + perks (辦公小物). Sanity (data.hp) carries between shifts.

const Rng = preload("res://src/core/rng.gd")
const MapGen = preload("res://src/core/map_gen.gd")
const Desk = preload("res://src/data/desk.gd")
const Events = preload("res://src/data/events.gd")
const Shift = preload("res://src/core/shift.gd")
const Meta = preload("res://src/data/meta.gd")

const VERSION := 3
const START_SANITY := 50
const STAR_GOLD := [0, 6, 14, 24]

var data: Dictionary = {}

## opts: {track: specialty id or "", rank: meta rank (unlocks), overtime: bool}
## Defaults (no opts) = everything unlocked, no specialty — used by tests and simulations.
func new_run(seed_value: int, opts: Dictionary = {}) -> void:
	var rank := int(opts.get("rank", 99))
	var track: String = opts.get("track", "")
	var tools := {}
	for id in Desk.TOOL_ORDER:
		tools[id] = 1
	var perks := ["lanyard"]
	if Desk.TRACK_KITS.has(track):
		var kit: Dictionary = Desk.TRACK_KITS[track]
		for p in kit["perks"]:
			perks.append(p)
		for tid in kit["tools"].keys():
			tools[tid] = int(kit["tools"][tid])
	if Meta.has(rank, "mug_start") and opts.has("rank") and not "coffee_machine" in perks:
		perks.append("coffee_machine")
	var gold := 60 + (40 if Meta.has(rank, "bonus_gold") and opts.has("rank") else 0)
	data = {
		"version": VERSION, "seed": seed_value, "hp": START_SANITY, "max_hp": START_SANITY, "gold": gold,
		"track": track, "rank": rank, "overtime": bool(opts.get("overtime", false)), "meta_run": opts.has("rank"),
		"tools": tools, "perks": perks, "map": MapGen.generate(seed_value),
		"pos": "", "floor": 0, "seen_events": [], "events_at": {}, "shops": {},
		"stats": {"shifts": 0, "elites": 0, "served": 0, "stars": 0, "three_stars": 0, "rewrites": 0,
			"score": 0, "max_combo": 0, "best_customer": 0, "angry": 0, "mistakes": 0},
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
	for k in data["tools"].keys():
		data["tools"][k] = int(data["tools"][k])
	for k in data["stats"].keys():
		data["stats"][k] = int(data["stats"][k])

func rng_for(tag: String):
	return Rng.new(Rng.derive(int(data["seed"]), tag))

func has_perk(id: String) -> bool:
	return id in data["perks"]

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

# ------------------------------------------------------------------ shifts

func shift_kind(key: String) -> String:
	match String(node(key).get("type", "battle")):
		"elite": return "elite"
		"boss": return "boss"
	return "battle"

func shift_seed(key: String) -> int:
	return Rng.derive(int(data["seed"]), "shift:" + key)

func make_shift(key: String):
	return Shift.new({"kind": shift_kind(key), "floor": int(data["floor"]), "seed": shift_seed(key),
		"tools": data["tools"], "perks": data["perks"], "hp": data["hp"], "max_hp": data["max_hp"],
		"overtime": data.get("overtime", false), "pressure": Meta.pressure(String(data.get("track", "")))})

## Apply a finished shift. Returns the rewards dict for the reward screen ({} = run over).
func finish_shift(sh, key: String) -> Dictionary:
	var res: Dictionary = sh.result
	var s: Dictionary = data["stats"]
	s["shifts"] += 1
	s["served"] += int(res.get("served", 0))
	s["stars"] += int(res.get("stars", 0))
	s["three_stars"] += 1 if int(res.get("stars", 0)) >= 3 else 0
	s["rewrites"] += (2 if sh.has("rewrite_manual") else 1) - int(sh.rewrites_left)
	s["score"] += int(res.get("score", 0))
	s["max_combo"] = maxi(int(s["max_combo"]), int(res.get("max_combo", 0)))
	s["best_customer"] = maxi(int(s["best_customer"]), int(res.get("best_customer", 0)))
	s["angry"] += int(res.get("angry", 0))
	s["mistakes"] += int(res.get("mistakes", 0))
	data["hp"] = int(sh.hp)
	if data["hp"] <= 0:
		return {}
	var kind := shift_kind(key)
	if kind == "boss" and not bool(res.get("boss_defeated", false)):
		return {}
	var stars := int(res.get("stars", 0))
	var heal := 3 if has_perk("lanyard") else 0
	data["hp"] = mini(int(data["max_hp"]), int(data["hp"]) + heal)
	var gold := int(res.get("pay", 0)) + int(STAR_GOLD[clampi(stars, 0, 3)])
	if kind == "elite":
		s["elites"] += 1
		gold += 20
	data["gold"] = int(data["gold"]) + gold
	var rng = rng_for("reward:" + key)
	var mode := kind if kind != "battle" else ("good" if stars >= 3 else "normal")
	var n := 3 if res.get("met", false) else 2
	if data.get("meta_run", false) and Meta.has(int(data.get("rank", 99)), "four_choices"):
		n += 1
	return {"gold": gold, "stars": stars, "healed": heal, "choices": reward_choices(rng, mode, n), "result": res}

func roll_rarity(rng, mode: String) -> String:
	var w := {"common": 60, "uncommon": 32, "rare": 8}
	match mode:
		"good": w = {"common": 45, "uncommon": 40, "rare": 15}
		"elite": w = {"common": 30, "uncommon": 45, "rare": 25}
		"boss": return "rare"
		"shop": w = {"common": 50, "uncommon": 35, "rare": 15}
	var r: String = rng.weighted(w)
	if r == "rare" and not Meta.has(int(data.get("rank", 99)), "rares"):
		r = "uncommon"
	return r

func perk_pool(rarity: String) -> Array:
	var out := []
	for id in Desk.perk_pool(rarity):
		if not id in data["perks"]:
			out.append(id)
	return out

func upgradable_tools() -> Array:
	var out := []
	for id in Desk.TOOL_ORDER:
		if int(data["tools"].get(id, 1)) < 3:
			out.append(id)
	return out

## Pick-1-of-N offer: perks and tool upgrades. One choice always fits your specialty.
## Choice = {"type": "perk"|"tool", "id": String}
func reward_choices(rng, mode: String, n: int = 3) -> Array:
	var out := []
	var track: String = data.get("track", "")
	if track != "" and mode != "shop":
		var tp := []
		for id in Desk.perks_for_track(track):
			if not id in data["perks"] and (Desk.PERKS[id]["rarity"] != "rare" or Meta.has(int(data.get("rank", 99)), "rares")):
				tp.append(id)
		if not tp.is_empty():
			out.append({"type": "perk", "id": rng.pick(tp)})
	# One tool upgrade per offer keeps the "level a tool vs take a perk" decision alive.
	var ups := upgradable_tools()
	if not ups.is_empty() and out.size() < n:
		out.append({"type": "tool", "id": rng.pick(ups)})
	var guard := 0
	while out.size() < n and guard < 60:
		guard += 1
		var pool := perk_pool(roll_rarity(rng, mode))
		if pool.is_empty():
			continue
		var id: String = rng.pick(pool)
		var dup := false
		for c in out:
			if c["id"] == id:
				dup = true
		if not dup:
			out.append({"type": "perk", "id": id})
	rng.shuffle(out)
	return out

func take_choice(c: Dictionary) -> void:
	if c.is_empty():
		return
	if c["type"] == "perk":
		add_perk(String(c["id"]))
	else:
		upgrade_tool(String(c["id"]))

func add_perk(id: String) -> void:
	if id != "" and Desk.PERKS.has(id) and not id in data["perks"]:
		data["perks"].append(id)

func upgrade_tool(id: String) -> void:
	if data["tools"].has(id):
		data["tools"][id] = mini(3, int(data["tools"][id]) + 1)

func random_perk(rng, rarity: String = "") -> String:
	var r := rarity if rarity != "" else String(rng.pick(["common", "common", "uncommon", "uncommon", "rare"]))
	if r == "rare" and not Meta.has(int(data.get("rank", 99)), "rares"):
		r = "uncommon"
	var pool := perk_pool(r)
	if pool.is_empty():
		for rr in ["common", "uncommon", "rare"]:
			pool.append_array(perk_pool(rr))
	if pool.is_empty():
		return ""
	return rng.pick(pool)

func heal(n: int) -> void:
	data["hp"] = clampi(int(data["hp"]) + n, 0, int(data["max_hp"]))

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
	if cond.has("track") and data.get("track", "") != cond["track"]:
		return false
	if cond.has("clues") and int(meta.get("clues", 0)) < int(cond["clues"]):
		return false
	if cond.has("flag") and not meta.get("flags", {}).get(cond["flag"], false):
		return false
	return true

## Applies effects. Returns UI choice ops still to resolve (upgrade_choice) and gained items.
func apply_effects(effects: Array, meta: Dictionary, tag: String) -> Dictionary:
	var rng = rng_for("fx:" + tag)
	var pending := []
	var gained := {"perks": [], "tools": []}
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
			"perk":
				var pid: String = eff.get("id", "")
				if pid == "" or pid in data["perks"]:
					pid = random_perk(rng, eff.get("rarity", ""))
				if pid != "":
					add_perk(pid)
					gained["perks"].append(pid)
			"upgrade_random":
				for tid in rng.sample(upgradable_tools(), int(eff["n"])):
					upgrade_tool(tid)
					gained["tools"].append(tid)
			"meta_flag":
				if not meta.has("flags"):
					meta["flags"] = {}
				meta["flags"][eff["key"]] = true
			"clue":
				meta["clues"] = int(meta.get("clues", 0)) + 1
			"upgrade_choice":
				pending.append(eff["op"])
	return {"pending": pending, "gained": gained}

# ------------------------------------------------------------------ shop

const PERK_PRICE := {"common": 70, "uncommon": 100, "rare": 140}
const UPGRADE_PRICE := 60

func shop_stock(key: String) -> Dictionary:
	if data["shops"].has(key):
		return data["shops"][key]
	var rng = rng_for("shop:" + key)
	var perks := []
	var guard := 0
	while perks.size() < 3 and guard < 40:
		guard += 1
		var id := random_perk(rng, roll_rarity(rng, "shop"))
		if id == "" or perks.any(func(x): return x["id"] == id):
			continue
		perks.append({"id": id, "price": int(PERK_PRICE[Desk.PERKS[id]["rarity"]]) + rng.randi_range(-8, 8), "sold": false})
	var ups := []
	for tid in rng.sample(upgradable_tools(), 2):
		ups.append({"id": tid, "price": UPGRADE_PRICE + rng.randi_range(-6, 10), "sold": false})
	var stock := {"perks": perks, "upgrades": ups, "heal_cost": 40, "healed": false}
	data["shops"][key] = stock
	return stock
