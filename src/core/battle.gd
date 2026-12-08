extends RefCounted
## Battle engine — pure game logic, no nodes, no autoloads. Shared by every platform and by tests.
## The UI calls play_card / end_turn / choose_rewrite and animates `events` (drained via take_events()).

const Cards = preload("res://src/data/cards.gd")
const Enemies = preload("res://src/data/enemies.gd")
const Rewrites = preload("res://src/core/rewrites.gd")
const Relics = preload("res://src/data/relics.gd")
const Rng = preload("res://src/core/rng.gd")

const GLITCH_MAX := 100
const REWRITE_CAP := 3
const REWRITE_RESET := 25
const OVERTIME_TURN := 15        # enemies gain Drive every turn after this: battles always end
const HARD_TURN_CAP := 60        # absolute safety net
const MAX_RESOLUTIONS := 300     # per action; guards against effect loops
const MAX_DEVICES := 4
const MAX_DRAW_PER_CALL := 10
const TIER_NAMES := ["正常", "異常", "扭曲", "臨界"]
const TIER_NAMES_EN := ["Normal", "Anomalous", "Distorted", "Critical"]

var rng
var player: Dictionary = {}
var enemies: Array = []
var draw_pile: Array = []
var hand: Array = []
var discard: Array = []
var exhaust_pile: Array = []
var energy := 0
var base_energy := 3
var draw_per_turn := 5
var hand_limit := 10
var glitch := 0
var rewrite_pending := false
var rewrite_count := 0
var rewrite_choices: Array = []
var rewrites: Array = []
var relics: Array = []
var devices: Array = []
var turn := 0
var phase := "init"   # init | player | rewrite | enemy | won | lost
var events: Array = []
var turn_stats: Dictionary = {}
var complaint_gold := 0
var stats := {"damage_dealt": 0, "damage_taken": 0, "cards_played": 0, "max_glitch": 0, "rewrites": 0, "complaints": 0, "turns": 0}
var warnings: Array = []
var _uid := 0
var _resolutions := 0
var enemy_hp_mult := 1.0
var enemy_dmg_mult := 1.0

## Chain (連續處理): rewards for the Nth card played in one turn. Makes sequencing matter.
const CHAIN_REWARDS := {3: "draw", 5: "energy", 7: "blast"}

# ------------------------------------------------------------------ setup

## deck: [{id, up}], enemy_ids: [String], opts: {hp, max_hp, relics:[ids]}
func setup(deck: Array, enemy_ids: Array, seed_value: int, opts: Dictionary = {}) -> void:
	rng = Rng.new(seed_value)
	enemy_hp_mult = float(opts.get("enemy_hp_mult", 1.0))
	enemy_dmg_mult = float(opts.get("enemy_dmg_mult", 1.0))
	player = {"is_player": true, "uid": 0, "hp": int(opts.get("hp", 60)), "max_hp": int(opts.get("max_hp", 60)), "block": 0, "statuses": {}}
	_uid = 1
	for c in deck:
		draw_pile.append(make_card(c["id"], bool(c.get("up", false))))
	for i in enemy_ids.size():
		enemies.append(_make_enemy(enemy_ids[i]))
	for rid in opts.get("relics", []):
		relics.append(Relics.make(rid))
	if opts.get("no_shuffle", false):
		draw_pile.reverse()   # scripted (training): the deck list is drawn in order
	else:
		rng.shuffle(draw_pile)

func make_card(id: String, up: bool = false, temp: bool = false) -> Dictionary:
	_uid += 1
	return {"uid": _uid, "id": id, "up": up, "temp": temp}

func _make_enemy(id: String) -> Dictionary:
	var def := Enemies.get_def(id)
	_uid += 1
	var hp: int = int(round(rng.randi_range(int(def["hp"][0]), int(def["hp"][1])) * enemy_hp_mult))
	var e := {"is_player": false, "uid": _uid, "id": id, "def": def, "hp": hp, "max_hp": hp, "block": 0,
		"statuses": {}, "alive": true, "intent": "", "ai_index": 0, "last_moves": [], "ai_phase": 0, "complaint_done": false}
	var ai: Dictionary = def["ai"]
	if ai.get("random_start", false):
		e["ai_index"] = rng.randi_range(0, ai["order"].size() - 1)
	return e

func start() -> void:
	for m in modifiers():
		m.on_battle_start(self)
	_start_player_turn()

# ------------------------------------------------------------------ queries

func modifiers() -> Array:
	return relics + rewrites

func living_enemies() -> Array:
	var out := []
	for e in enemies:
		if e["alive"]:
			out.append(e)
	return out

func find_enemy(uid: int):
	for e in enemies:
		if e["uid"] == uid:
			return e
	return null

func status(t: Dictionary, s: String) -> int:
	return int(t["statuses"].get(s, 0))

func card_def(card: Dictionary) -> Dictionary:
	return Cards.get_def(card["id"], card.get("up", false))

func glitch_tier() -> int:
	if glitch >= 90:
		return 3
	if glitch >= 60:
		return 2
	if glitch >= 30:
		return 1
	return 0

## What the enemies will hit you for this turn: {total, after_block}.
func incoming_damage() -> Dictionary:
	var total := 0
	for e in living_enemies():
		var info := intent_info(e)
		if info["held"]:
			continue
		total += int(info["damage"]) * maxi(1, int(info["hits"])) if int(info["damage"]) > 0 else 0
	return {"total": total, "after_block": maxi(0, total - int(player["block"]))}

func is_over() -> bool:
	return phase == "won" or phase == "lost"

func get_cost(card: Dictionary) -> int:
	var def := card_def(card)
	var cost := int(def.get("cost", 0))
	if card.get("cost_tmp", -1) >= 0:
		cost = int(card["cost_tmp"])
	for m in modifiers():
		cost = m.card_cost(self, card, def, cost)
	if glitch_tier() >= 3 and def.get("type", "") == "exploit":
		cost -= 1
	return maxi(cost, 0)

## "" if playable, otherwise a reason key.
func play_block_reason(idx: int) -> String:
	if phase != "player":
		return "not_your_turn"
	if idx < 0 or idx >= hand.size():
		return "invalid"
	var def := card_def(hand[idx])
	if def.get("unplayable", false):
		return "unplayable"
	if get_cost(hand[idx]) > energy:
		return "no_energy"
	return ""

func bonus_active(card: Dictionary) -> bool:
	var def := card_def(card)
	return def.has("bonus") and glitch_tier() >= int(def["bonus"]["tier"])

func take_events() -> Array:
	var out := events
	events = []
	return out

func _emit(ev: Dictionary) -> void:
	events.append(ev)

# ------------------------------------------------------------------ turn flow

func _start_player_turn() -> void:
	turn += 1
	stats["turns"] = turn
	var retain := 0.0
	for m in modifiers():
		retain = maxf(retain, m.block_retain(self))
	player["block"] = int(player["block"] * retain)
	player["statuses"].erase("counter")
	var bonus := 0
	for m in modifiers():
		bonus += m.energy_bonus(self)
	energy = base_energy + bonus
	turn_stats = {"played": 0, "energy_spent": 0, "max_hit": 0, "types": {}}
	for t in Cards.TYPES:
		turn_stats[t] = 0
	phase = "player"
	for e in living_enemies():
		_plan_intent(e)
	_emit({"t": "turn_start", "turn": turn})
	if turn > OVERTIME_TURN:
		for e in living_enemies():
			apply_status(e, "strength", 3)
		_emit({"t": "overtime"})
	for m in modifiers():
		m.on_turn_start(self)
		if _check_end():
			return
	_trigger_devices("turn_start")
	if _check_end():
		return
	var n := draw_per_turn
	for m in modifiers():
		n += m.draw_bonus(self)
	if glitch_tier() >= 2:
		n += 1
	draw_cards(n)
	if _check_end():
		return
	if rewrite_pending:
		_begin_rewrite()

func end_turn() -> bool:
	if phase != "player":
		return false
	phase = "enemy"
	_emit({"t": "end_turn"})
	for m in modifiers():
		m.on_turn_end(self)
	_trigger_devices("turn_end")
	if _check_end():
		return true
	if glitch_tier() >= 3:
		_emit({"t": "reality_tear"})
		deal_damage(player, 3, "glitch")
		if _check_end():
			return true
	_check_complaints("turn_end")
	for c in hand:
		if c.get("temp", false):
			continue
		var def := card_def(c)
		if def.get("ethereal", false):
			exhaust_pile.append(c)
		else:
			c.erase("cost_tmp")
			discard.append(c)
	hand.clear()
	_tick_end_of_turn(player)
	if _check_end():
		return true
	# ---- enemy turn
	for e in enemies.duplicate():
		if not e["alive"]:
			continue
		e["block"] = 0
		var reactions: Dictionary = e["def"].get("reactions", {})
		if reactions.has("tier_turn_start"):
			var tiers: Dictionary = reactions["tier_turn_start"]
			for tier_str in tiers.keys():
				if glitch_tier() >= int(tier_str):
					_emit({"t": "enemy_react", "uid": e["uid"]})
					_resolve_enemy(e, tiers[tier_str])
		_execute_intent(e)
		if _check_end():
			return true
	for e in living_enemies():
		_tick_end_of_turn(e)
	if _check_end():
		return true
	if turn >= HARD_TURN_CAP:
		phase = "lost"
		warnings.append("hard_turn_cap")
		_emit({"t": "lost", "reason": "timeout"})
		return true
	_start_player_turn()
	return true

func _tick_end_of_turn(t: Dictionary) -> void:
	var pw := status(t, "paperwork")
	if pw > 0:
		lose_hp(t, pw, "paperwork")
		_change_status(t, "paperwork", -1)
	for s in ["weak", "vulnerable", "hold_resist"]:
		if status(t, s) > 0:
			_change_status(t, s, -1)

# ------------------------------------------------------------------ playing cards

func play_card(idx: int, target_uid: int = -1) -> bool:
	if play_block_reason(idx) != "":
		return false
	var card: Dictionary = hand[idx]
	var def := card_def(card)
	var cost := get_cost(card)
	var target = null
	if def.get("target", "") == "enemy":
		target = find_enemy(target_uid)
		if target == null or not target["alive"]:
			var living := living_enemies()
			target = living[0] if not living.is_empty() else null
	var replay := false
	for m in modifiers():
		if m.replay_first_card(self):
			replay = true
	var with_bonus := bonus_active(card)
	energy -= cost
	turn_stats["energy_spent"] += cost
	hand.remove_at(idx)
	_resolutions = 0
	_emit({"t": "play", "card": card, "id": card["id"], "type": def["type"], "cost": cost, "target": target["uid"] if target != null else -1})
	var times := 2 if replay else 1
	for r in times:
		if r == 1:
			_emit({"t": "replay", "id": card["id"]})
			if target != null and not target["alive"]:
				var living2 := living_enemies()
				target = living2[0] if not living2.is_empty() else null
		_resolve(def["effects"], def, target)
		if with_bonus and not is_over():
			_emit({"t": "bonus", "id": card["id"]})
			_resolve(def["bonus"]["effects"], def, target)
		if is_over():
			break
	turn_stats["played"] += 1
	if turn_stats.has(def["type"]):
		turn_stats[def["type"]] += 1
		turn_stats["types"][def["type"]] = true
	stats["cards_played"] += 1
	if not is_over():
		for m in modifiers():
			m.on_card_played(self, card, def)
	if card.get("temp", false):
		pass
	elif def.get("exhaust", false) or def.has("device"):
		exhaust_pile.append(card)
		_emit({"t": "exhaust", "id": card["id"]})
	else:
		discard.append(card)
	if not is_over():
		_chain_reward(int(turn_stats["played"]))
	_check_complaints("play")
	if _check_end():
		return true
	if rewrite_pending and phase == "player":
		_begin_rewrite()
	return true

func chain_shift() -> int:
	var sh := 0
	for m in modifiers():
		sh = maxi(sh, m.combo_shift(self))
	return sh

func _chain_reward(n: int) -> void:
	var reward: String = CHAIN_REWARDS.get(n + chain_shift(), "")
	if n >= 2:
		_emit({"t": "chain", "n": n, "reward": reward})
		stats["max_chain"] = maxi(int(stats.get("max_chain", 0)), n)
	match reward:
		"draw":
			draw_cards(1)
		"energy":
			gain_energy(1)
		"blast":
			deal_damage_all(6, "chain")
	if reward != "":
		stats["chains"] = int(stats.get("chains", 0)) + 1

func _targets(mode: String, target) -> Array:
	match mode:
		"enemy":
			if target != null and target.get("alive", false):
				return [target]
			var living := living_enemies()
			return [living[0]] if not living.is_empty() else []
		"all":
			return living_enemies()
		"random":
			var living := living_enemies()
			return [rng.pick(living)] if not living.is_empty() else []
		"self":
			return [player]
	return []

func _default_mode(def: Dictionary, eff: Dictionary, fallback: String) -> String:
	if eff.has("target"):
		return eff["target"]
	var t: String = def.get("target", "none")
	if t == "enemy" or t == "all":
		return t
	return fallback

func _resolve(effects: Array, def: Dictionary, target) -> void:
	for eff in effects:
		_resolutions += 1
		if _resolutions > MAX_RESOLUTIONS:
			warnings.append("max_resolutions")
			_emit({"t": "warning", "msg": "resolution_cap"})
			return
		if is_over():
			return
		match eff["op"]:
			"damage", "damage_glitch":
				var amount := int(eff.get("amount", 0))
				if eff["op"] == "damage_glitch":
					amount = int(eff.get("base", 0)) + int(glitch / float(eff.get("div", 3)))
				amount += int(eff.get("per_played", 0)) * int(turn_stats.get("played", 0))
				var hits := int(eff.get("hits", 1))
				var mode := _default_mode(def, eff, "enemy")
				for h in hits:
					for t in _targets(mode, target):
						var dmg := preview_attack(def, amount, t)
						if eff.has("execute_below") and t["hp"] <= t["max_hp"] * float(eff["execute_below"]):
							dmg *= int(eff.get("execute_mult", 2))
							_emit({"t": "execute", "uid": t["uid"]})
						if not def.get("raw", false):
							turn_stats["max_hit"] = maxi(int(turn_stats.get("max_hit", 0)), dmg)
							stats["max_hit"] = maxi(int(stats.get("max_hit", 0)), dmg)
						deal_damage(t, dmg, "card")
					if is_over():
						return
			"block":
				var amt := int(eff["amount"])
				if not def.get("raw", false):
					amt += status(player, "dexterity")
				gain_block(player, amt, null if def.get("raw", false) else def)
			"draw":
				draw_cards(int(eff["amount"]))
			"energy":
				gain_energy(int(eff["amount"]))
			"glitch":
				add_glitch(int(eff["amount"]))
			"status":
				var mode := _default_mode(def, eff, "self")
				for t in _targets(mode, target):
					apply_status(t, eff["status"], int(eff["amount"]))
			"double_status":
				for t in _targets(_default_mode(def, eff, "enemy"), target):
					var cur := status(t, eff["status"])
					if cur > 0:
						apply_status(t, eff["status"], cur)
			"strip_block":
				for t in _targets(_default_mode(def, eff, "all"), target):
					if t["block"] > 0:
						t["block"] = 0
						_emit({"t": "strip", "uid": t["uid"]})
			"device":
				summon_device(eff["id"], bool(eff.get("up", false)))
			"trigger_devices":
				_trigger_devices("", true)
			"glitch_to_block":
				gain_block(player, int(glitch / float(eff.get("div", 3))), def)
			"heal":
				heal(player, int(eff["amount"]))
			"add_card":
				for i in int(eff.get("count", 1)):
					if hand.size() < hand_limit:
						hand.append(make_card(eff["id"], false, bool(eff.get("temp", false))))
			_:
				warnings.append("unknown_op:%s" % eff["op"])

## Damage a card would deal to target t (used by UI previews too).
func preview_attack(def: Dictionary, amount: int, t) -> int:
	var dmg := amount
	if not def.get("raw", false):
		dmg += status(player, "strength")
		for m in modifiers():
			dmg = m.outgoing_damage(self, def, dmg)
		if status(player, "weak") > 0:
			dmg = int(floor(dmg * 0.75))
	if t != null and not t.get("is_player", false) and status(t, "vulnerable") > 0:
		dmg = int(floor(dmg * 1.5))
	return maxi(dmg, 0)

func preview_block(amount: int) -> int:
	return maxi(amount + status(player, "dexterity"), 0)

# ------------------------------------------------------------------ primitives (also used by modifiers)

func deal_damage(t: Dictionary, amount: int, source: String) -> int:
	if not t.get("is_player", false) and not t["alive"]:
		return 0
	amount = maxi(amount, 0)
	var blocked := mini(int(t["block"]), amount)
	t["block"] -= blocked
	var lost := amount - blocked
	t["hp"] -= lost
	_emit({"t": "damage", "uid": t["uid"], "amount": amount, "blocked": blocked, "lost": lost, "source": source})
	if t.get("is_player", false):
		stats["damage_taken"] += lost
	else:
		stats["damage_dealt"] += lost
	if t["hp"] <= 0:
		t["hp"] = 0
		if not t.get("is_player", false):
			t["alive"] = false
			_emit({"t": "death", "uid": t["uid"]})
	return lost

func deal_damage_random(amount: int, source: String) -> void:
	var living := living_enemies()
	if living.is_empty():
		return
	var t: Dictionary = rng.pick(living)
	deal_damage(t, preview_attack({"raw": true}, amount, t), source)

func deal_damage_all(amount: int, source: String) -> void:
	for t in living_enemies():
		deal_damage(t, preview_attack({"raw": true}, amount, t), source)

func lose_hp(t: Dictionary, amount: int, source: String) -> void:
	if amount <= 0 or (not t.get("is_player", false) and not t["alive"]):
		return
	t["hp"] -= amount
	_emit({"t": "hp_loss", "uid": t["uid"], "amount": amount, "source": source})
	if t.get("is_player", false):
		stats["damage_taken"] += amount
	else:
		stats["damage_dealt"] += amount
	if t["hp"] <= 0:
		t["hp"] = 0
		if not t.get("is_player", false):
			t["alive"] = false
			_emit({"t": "death", "uid": t["uid"]})

func gain_block(t: Dictionary, amount: int, def) -> void:
	if amount <= 0:
		return
	t["block"] += amount
	_emit({"t": "block", "uid": t["uid"], "amount": amount})
	if t.get("is_player", false):
		for m in modifiers():
			m.on_block_gained(self, amount, def)

func heal(t: Dictionary, amount: int) -> void:
	var before: int = t["hp"]
	t["hp"] = mini(int(t["max_hp"]), int(t["hp"]) + amount)
	if t["hp"] > before:
		_emit({"t": "heal", "uid": t["uid"], "amount": t["hp"] - before})

func gain_energy(n: int) -> void:
	energy = maxi(energy + n, 0)
	_emit({"t": "energy", "amount": n})

func apply_status(t: Dictionary, s: String, amount: int) -> void:
	if amount == 0:
		return
	if not t.get("is_player", false) and not t["alive"]:
		return
	if s == "hold" and (status(t, "hold_resist") > 0 or status(t, "hold") > 0):
		_emit({"t": "immune", "uid": t["uid"], "status": s})
		return
	_change_status(t, s, amount)
	_emit({"t": "status", "uid": t["uid"], "status": s, "amount": amount})
	for m in modifiers():
		m.on_status_applied(self, t, s, amount)

func _change_status(t: Dictionary, s: String, delta: int) -> void:
	var v := status(t, s) + delta
	if v == 0 or (v < 0 and s != "strength"):
		t["statuses"].erase(s)
	else:
		t["statuses"][s] = v

func draw_cards(n: int) -> void:
	n = mini(n, MAX_DRAW_PER_CALL)
	for i in n:
		if hand.size() >= hand_limit:
			_emit({"t": "hand_full"})
			return
		if draw_pile.is_empty():
			if discard.is_empty():
				return
			draw_pile = discard
			discard = []
			rng.shuffle(draw_pile)
			_emit({"t": "shuffle"})
			for m in modifiers():
				m.on_shuffle(self)
			if is_over():
				return
		var c: Dictionary = draw_pile.pop_back()
		hand.append(c)
		_emit({"t": "draw", "card": c})

func add_glitch(amount: int) -> void:
	if amount == 0:
		return
	var old := glitch
	var old_tier := glitch_tier()
	var cap := GLITCH_MAX if rewrite_count < REWRITE_CAP else GLITCH_MAX - 1
	glitch = clampi(glitch + amount, 0, cap)
	var delta := glitch - old
	if delta == 0:
		return
	stats["max_glitch"] = maxi(int(stats["max_glitch"]), glitch)
	_emit({"t": "glitch", "value": glitch, "delta": delta, "old_tier": old_tier, "tier": glitch_tier()})
	if delta > 0:
		for m in modifiers():
			m.on_glitch_gained(self, delta)
	if glitch >= GLITCH_MAX:
		rewrite_pending = true
	_check_complaints("glitch")

# ------------------------------------------------------------------ reality rewrite

func _begin_rewrite() -> void:
	rewrite_pending = false
	var active := []
	for m in rewrites:
		active.append(m.id)
	var pool := []
	for rid in Rewrites.all_ids():
		if not rid in active:
			pool.append(rid)
	var n := 3
	for m in modifiers():
		n += m.rewrite_choice_bonus()
	rewrite_choices = rng.sample(pool, n)
	if rewrite_choices.is_empty():
		glitch = REWRITE_RESET
		return
	phase = "rewrite"
	_emit({"t": "rewrite_offer", "choices": rewrite_choices.duplicate()})

func choose_rewrite(i: int) -> bool:
	if phase != "rewrite" or i < 0 or i >= rewrite_choices.size():
		return false
	var rid: String = rewrite_choices[i]
	rewrites.append(Rewrites.make(rid))
	rewrite_count += 1
	stats["rewrites"] += 1
	rewrite_choices = []
	phase = "player"
	_emit({"t": "rewrite", "id": rid})
	var old := glitch
	glitch = REWRITE_RESET
	_emit({"t": "glitch", "value": glitch, "delta": glitch - old, "old_tier": 3, "tier": glitch_tier()})
	for m in modifiers():
		m.on_rewrite(self)
	for e in living_enemies():
		var reactions: Dictionary = e["def"].get("reactions", {})
		if reactions.has("on_rewrite"):
			_emit({"t": "enemy_react", "uid": e["uid"]})
			_resolve_enemy(e, reactions["on_rewrite"])
	_check_end()
	return true

# ------------------------------------------------------------------ devices

func summon_device(id: String, up: bool) -> void:
	if not Cards.DEVICES.has(id):
		return
	if devices.size() >= MAX_DEVICES:
		var old: Dictionary = devices.pop_front()
		_emit({"t": "device_removed", "uid": old["uid"]})
	_uid += 1
	devices.append({"uid": _uid, "id": id, "up": up, "timer": 0})
	_emit({"t": "device_added", "id": id})

func _trigger_devices(trigger: String, forced: bool = false) -> void:
	var mult := 1
	for m in modifiers():
		mult = maxi(mult, m.device_multiplier(self))
	for d in devices.duplicate():
		var dd: Dictionary = Cards.DEVICES[d["id"]]
		if not forced:
			if dd["trigger"] != trigger:
				continue
			d["timer"] += 1
			if d["timer"] < int(dd["every"]):
				continue
			d["timer"] = 0
		var effects: Array = dd["up_effects"] if d["up"] else dd["effects"]
		var pseudo := {"type": "device", "target": "none", "id": d["id"], "raw": true}
		for i in mult:
			_emit({"t": "device", "uid": d["uid"], "id": d["id"]})
			_resolutions = 0
			_resolve(effects, pseudo, null)
			if is_over():
				return

# ------------------------------------------------------------------ enemies

func _plan_intent(e: Dictionary) -> void:
	var def: Dictionary = e["def"]
	var phases: Array = def.get("phases", [])
	for i in phases.size():
		if e["ai_phase"] <= i and e["hp"] <= e["max_hp"] * float(phases[i]["below"]):
			e["ai_phase"] = i + 1
			e["ai_index"] = 0
			_emit({"t": "enemy_phase", "uid": e["uid"], "line": phases[i].get("line", "")})
	var ai: Dictionary = def["ai"] if e["ai_phase"] == 0 else phases[e["ai_phase"] - 1]["ai"]
	var move_id := ""
	match ai["type"]:
		"cycle":
			var order: Array = ai["order"]
			move_id = order[int(e["ai_index"]) % order.size()]
			e["ai_index"] += 1
		"weighted":
			var weights: Dictionary = ai["weights"].duplicate()
			var max_rep := int(ai.get("max_repeat", 99))
			var last: Array = e["last_moves"]
			if last.size() >= max_rep:
				var tail := last.slice(last.size() - max_rep)
				var same := true
				for mv in tail:
					if mv != tail[0]:
						same = false
				if same and weights.size() > 1:
					weights.erase(tail[0])
			move_id = rng.weighted(weights)
	e["intent"] = move_id

func intent_info(e: Dictionary) -> Dictionary:
	var move: Dictionary = e["def"]["moves"].get(e["intent"], {})
	var info := {"move": e["intent"], "name": move.get("name", "?"), "intent": move.get("intent", "unknown"),
		"damage": 0, "hits": 0, "held": status(e, "hold") > 0, "block": 0, "glitch": 0, "debuffs": [], "buffs": []}
	for eff in move.get("effects", []):
		match eff["op"]:
			"attack":
				info["damage"] = calc_enemy_attack(e, int(eff["amount"]))
				info["hits"] = int(eff.get("hits", 1))
			"block":
				info["block"] += int(eff["amount"])
			"glitch":
				info["glitch"] += int(eff["amount"])
			"status_player":
				info["debuffs"].append(eff["status"])
			"status_self", "status_allies":
				info["buffs"].append(eff["status"])
			"add_card":
				info["debuffs"].append("add_card")
			"heal":
				info["buffs"].append("heal")
	return info

func calc_enemy_attack(e: Dictionary, base: int) -> int:
	var dmg := int(round((base + status(e, "strength")) * enemy_dmg_mult))
	if glitch_tier() >= 2:
		dmg += 1
	if status(e, "weak") > 0:
		dmg = int(floor(dmg * 0.75))
	for m in modifiers():
		dmg = m.incoming_damage(self, dmg)
	if status(player, "vulnerable") > 0:
		dmg = int(floor(dmg * 1.5))
	return maxi(dmg, 0)

func _execute_intent(e: Dictionary) -> void:
	var move_id: String = e["intent"]
	if status(e, "hold") > 0:
		_change_status(e, "hold", -1)
		e["statuses"]["hold_resist"] = 2
		_emit({"t": "enemy_skip", "uid": e["uid"], "move": move_id})
		e["last_moves"].append(move_id)
		return
	var move: Dictionary = e["def"]["moves"].get(move_id, {})
	_emit({"t": "enemy_action", "uid": e["uid"], "move": move_id, "intent": move.get("intent", "")})
	_resolutions = 0
	_resolve_enemy(e, move.get("effects", []))
	e["last_moves"].append(move_id)

func _resolve_enemy(e: Dictionary, effects: Array) -> void:
	for eff in effects:
		if not e["alive"] or is_over():
			return
		_resolutions += 1
		if _resolutions > MAX_RESOLUTIONS:
			warnings.append("max_resolutions_enemy")
			return
		match eff["op"]:
			"attack":
				for h in int(eff.get("hits", 1)):
					deal_damage(player, calc_enemy_attack(e, int(eff["amount"])), "enemy")
					if player["hp"] <= 0:
						return
					var ctr := status(player, "counter")
					if ctr > 0 and e["alive"]:
						_emit({"t": "counter", "uid": e["uid"]})
						deal_damage(e, ctr, "counter")
					if not e["alive"]:
						return
			"block":
				gain_block(e, int(eff["amount"]), null)
			"block_allies":
				for x in living_enemies():
					gain_block(x, int(eff["amount"]), null)
			"heal":
				heal(e, int(eff["amount"]))
			"status_self":
				apply_status(e, eff["status"], int(eff["amount"]))
			"status_player":
				apply_status(player, eff["status"], int(eff["amount"]))
			"status_allies":
				for x in living_enemies():
					apply_status(x, eff["status"], int(eff["amount"]))
			"glitch":
				add_glitch(int(eff["amount"]))
			"add_card":
				for i in int(eff.get("count", 1)):
					discard.append(make_card(eff["id"]))
				_emit({"t": "junk", "uid": e["uid"], "id": eff["id"], "count": int(eff.get("count", 1))})
			"self_damage":
				lose_hp(e, int(eff["amount"]), "reaction")
			"clear_status":
				if e["statuses"].has(eff["status"]):
					e["statuses"].erase(eff["status"])
					_emit({"t": "status_cleared", "uid": e["uid"], "status": eff["status"]})
			"strip_block":
				e["block"] = 0
			_:
				warnings.append("unknown_enemy_op:%s" % eff["op"])

# ------------------------------------------------------------------ complaints (案件訴求)

func _check_complaints(trigger: String) -> void:
	for e in living_enemies():
		if e["complaint_done"] or not e["def"].has("complaint"):
			continue
		var c: Dictionary = e["def"]["complaint"]
		var cond: Dictionary = c["cond"]
		var ok := false
		match cond["type"]:
			"type_count":
				ok = trigger == "play" and int(turn_stats.get(cond["card_type"], 0)) >= int(cond["n"])
			"distinct_types":
				ok = trigger == "play" and turn_stats.get("types", {}).size() >= int(cond["n"])
			"big_hit":
				ok = trigger == "play" and int(turn_stats.get("max_hit", 0)) >= int(cond["n"])
			"glitch_at_least":
				ok = glitch >= int(cond["n"])
			"glitch_at_most_end":
				ok = trigger == "turn_end" and glitch <= int(cond["n"])
			"spend_all_energy":
				ok = trigger == "turn_end" and energy == 0 and int(turn_stats.get("energy_spent", 0)) > 0
		if ok:
			e["complaint_done"] = true
			stats["complaints"] += 1
			complaint_gold += 15
			_emit({"t": "complaint", "uid": e["uid"], "line": c.get("line", "")})
			_resolve_enemy(e, c["reward"])

func _check_end() -> bool:
	if is_over():
		return true
	if player["hp"] <= 0:
		phase = "lost"
		_emit({"t": "lost"})
		return true
	if living_enemies().is_empty():
		phase = "won"
		_emit({"t": "won"})
		return true
	return false
