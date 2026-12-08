extends RefCounted
## One shift at the 宇宙客服櫃台 — pure, deterministic, real-time logic (no nodes).
## The UI calls tick(dt) every frame and use_tool()/select() on input, then reads `events`
## (a list of dicts it drains) to animate. Same seed + same inputs = same shift.
##
## Core loop: customers arrive at 3 windows with a bubble of needs. Select a customer, tap the
## tool for their need. Correct = progress; finishing a customer scores
##   10 × needs × customer bonus × COMBO × SPEED × GLITCH
## Combo grows per customer and breaks on a mistake, an angry customer or 5 s idle.
## Mistakes and time raise Reality Glitch: higher Glitch = higher score but chaos, and at 100
## you rewrite a rule of the universe for the rest of the shift.

const Desk = preload("res://src/data/desk.gd")
const Rng = preload("res://src/core/rng.gd")

const BASE_SCORE := 10.0
const COMBO_WINDOW := 5.0
const MAX_MULT := 4.0
const GLITCH_MISTAKE := 12.0
const GLITCH_ANGRY := 10.0
const GLITCH_AFTER_REWRITE := 20.0
const UTILITY := ["coffee", "apology", "transfer", "reboot"]

var rng: Rng
var kind := "battle"           # battle | elite | boss | training
var floor_n := 1
var duration := 60.0
var t := 0.0
var phase := "play"            # play | rewrite | done
var windows := 3
var slots: Array = []          # customer dict or null per window
var selected := -1             # uid of the selected customer
var tools := {}                # id -> level
var cooldown := {}             # id -> seconds left
var jammed := {}               # id -> seconds left
var tool_order: Array = []
var perks: Array = []
var hp := 50
var max_hp := 50
var score := 0
var pay := 0
var combo := 0
var combo_t := 0.0
var glitch := 0.0
var glitch_tier := 0
var rewrites_left := 1
var rewrite_choices: Array = []
var rules := {}                # rule id -> seconds left (-1 = rest of shift)
var served := 0
var quota_n := 6
var angry := 0
var stress := 0
var mistakes := 0
var max_combo := 0
var best_customer := 0
var boss_defeated := false
var manual_spawn := false
var drain_scale := 1.0           # training freezes patience
var events: Array = []
var result := {}

var _uid := 0
var _spawn_t := 0.8
var _schedule: Array = []      # [[time, customer_id], ...] fixed arrivals (VIPs, boss)
var _last_needs: Array = []
var _auto := {}                # helper id -> timer
var _quota_flag := false

## opts: kind, floor, tools{}, perks[], hp, max_hp, seed, manual_spawn, overtime(bool)
func _init(opts: Dictionary = {}) -> void:
	rng = Rng.new(int(opts.get("seed", 1)))
	kind = String(opts.get("kind", "battle"))
	floor_n = int(opts.get("floor", 1))
	perks = Array(opts.get("perks", [])).duplicate()
	hp = int(opts.get("hp", 50))
	max_hp = int(opts.get("max_hp", 50))
	manual_spawn = bool(opts.get("manual_spawn", false))
	var tl: Dictionary = opts.get("tools", {})
	for id in Desk.TOOL_ORDER:
		tools[id] = int(tl.get(id, 1))
		cooldown[id] = 0.0
		jammed[id] = 0.0
	tool_order = Desk.TOOL_ORDER.duplicate()
	windows = 4 if has("extra_window") else 3
	for i in windows:
		slots.append(null)
	match kind:
		"elite":
			duration = 75.0
			quota_n = 13 + (floor_n * 7) / 10
			_schedule = [[4.0, "courier"], [40.0, "courier"]]
		"boss":
			duration = 120.0
			quota_n = 0
			_schedule = [[1.5, "eternal_monday"]]
		"training":
			duration = 9999.0
			quota_n = 3
		_:
			duration = 60.0
			quota_n = 9 + (floor_n * 7) / 10
	if bool(opts.get("overtime", false)) and kind != "training":
		quota_n += 1
	if has("overtime_clock"):
		duration += 10.0
	rewrites_left = 2 if has("rewrite_manual") else 1
	if has("glitch_crystal"):
		glitch = 40.0
		glitch_tier = _tier_of(glitch)
	if has("energy_drink"):
		_hurt(4)
	if has("auto_stamper"):
		_auto["auto_stamper"] = 6.0
	if has("intern_helper"):
		_auto["intern_helper"] = 8.0

func has(perk: String) -> bool:
	return perks.has(perk)

# ---------------------------------------------------------------- queries

func time_left() -> float:
	return maxf(0.0, duration - t)

func customers() -> Array:
	var out := []
	for c in slots:
		if c != null:
			out.append(c)
	return out

func find(uid: int):
	for c in slots:
		if c != null and int(c["uid"]) == uid:
			return c
	return null

func slot_of(uid: int) -> int:
	for i in slots.size():
		if slots[i] != null and int(slots[i]["uid"]) == uid:
			return i
	return -1

func combo_mult() -> float:
	var step := 0.4 if has("combo_badge") else 0.25
	return minf(MAX_MULT, 1.0 + step * combo)

func glitch_mult() -> float:
	var m := 1.0
	if glitch >= 90.0:
		m = 2.0
	elif glitch >= 60.0:
		m = 1.5
	if glitch >= 60.0 and has("glitch_crystal"):
		m += 0.25
	if rules.has("double_pay"):
		m *= 2.0
	return m

func cd_max(tool: String) -> float:
	var lv := clampi(int(tools.get(tool, 1)), 1, 3)
	var cd: float = float(Desk.TOOLS[tool]["cd"][lv - 1])
	if has("coffee_machine") and (tool == "coffee" or tool == "apology"):
		cd *= 0.5
	if has("energy_drink"):
		cd *= 0.6
	return cd

func tool_ready(tool: String) -> bool:
	return float(cooldown.get(tool, 0.0)) <= 0.0 and float(jammed.get(tool, 0.0)) <= 0.0

func quota_met() -> bool:
	if kind == "boss":
		return boss_defeated
	return served >= quota_n

func patience_frac(c: Dictionary) -> float:
	return clampf(float(c["patience"]) / maxf(1.0, float(c["max_patience"])), 0.0, 1.0)

## Tools the customer would accept right now (ordered customers: only the front need).
func accepts(c: Dictionary, tool: String) -> bool:
	var needs: Array = c["needs"]
	if needs.is_empty():
		return false
	if rules.has("wild_stamp") and tool == "stamp":
		return true
	if c.get("ordered", false):
		return needs[0] == tool
	return needs.has(tool)

## Score thresholds for 2 and 3 stars (1 star = quota met).
func star_targets() -> Array:
	var fs := 1.0 + 0.04 * (floor_n - 1)
	match kind:
		"boss":
			return [int(2600 * fs), int(4200 * fs)]
		"elite":
			return [int(1800 * fs), int(3000 * fs)]
	return [int(1100 * fs), int(1900 * fs)]

func stars() -> int:
	if not quota_met():
		return 0
	var tg := star_targets()
	if score >= int(tg[1]):
		return 3
	if score >= int(tg[0]):
		return 2
	return 1

# ---------------------------------------------------------------- input

func select(uid: int) -> void:
	if find(uid) != null:
		selected = uid
		events.append({"type": "select", "uid": uid})

## Use a tool on the selected customer (or `uid`). Returns true when it did something useful.
func use_tool(tool: String, uid: int = -1) -> bool:
	if phase != "play" or not tools.has(tool):
		return false
	if float(jammed.get(tool, 0.0)) > 0.0:
		events.append({"type": "jammed", "tool": tool})
		return false
	if float(cooldown.get(tool, 0.0)) > 0.0:
		events.append({"type": "cooling", "tool": tool})
		return false
	if uid < 0:
		uid = selected
	var c = find(uid)
	if c == null:
		c = _most_urgent()
		if c == null:
			events.append({"type": "no_target", "tool": tool})
			return false
		selected = int(c["uid"])
	cooldown[tool] = cd_max(tool)
	if accepts(c, tool):
		_answer(c, tool, false)
		return true
	# Not what they asked for: utility tools still do their side effect, others are mistakes.
	match tool:
		"coffee":
			_coffee(c)
			return true
		"apology":
			_apology(c)
			return true
		"reboot":
			_reboot()
			return true
		"transfer":
			if not c.get("vip", false):
				events.append({"type": "transfer", "uid": int(c["uid"])})
				_remove(c)
				return true
	_mistake(c, tool)
	return false

func choose_rewrite(rule: String) -> void:
	if phase != "rewrite" or not rewrite_choices.has(rule):
		return
	rewrite_choices = []
	rewrites_left -= 1
	glitch = GLITCH_AFTER_REWRITE
	glitch_tier = _tier_of(glitch)
	phase = "play"
	events.append({"type": "rule", "id": rule})
	match rule:
		"freeze":
			rules["freeze"] = 8.0
		"wild_stamp":
			rules["wild_stamp"] = 12.0
		"double_pay":
			rules["double_pay"] = -1.0
		"calm":
			rules["calm"] = -1.0
			for c in customers():
				c["patience"] = c["max_patience"]
		"auto_reply":
			rules["auto_reply"] = 15.0
			_auto["auto_reply"] = 0.5
		"mass_resolve":
			for c in customers():
				if c.get("boss", false):
					for i in 2:
						if not c["needs"].is_empty():
							_answer(c, String(c["needs"][0]), true)
				else:
					_complete(c)

## Training/scripts: open the rewrite choice right now.
func force_rewrite(choices: Array) -> void:
	glitch = 100.0
	rewrites_left = maxi(1, rewrites_left)
	rewrite_choices = choices.duplicate()
	phase = "rewrite"
	events.append({"type": "rewrite", "choices": rewrite_choices.duplicate()})

## Training/scripts: put a specific customer at the counter.
func spawn_customer(id: String, needs: Array = [], slot: int = -1) -> Dictionary:
	if slot < 0:
		slot = _free_slot()
	if slot < 0:
		return {}
	var c := _make(id)
	if not needs.is_empty():
		c["needs"] = needs.duplicate()
		c["orig"] = needs.duplicate()
		c["total"] = needs.size()
	slots[slot] = c
	events.append({"type": "spawn", "uid": int(c["uid"]), "slot": slot})
	if selected < 0 or find(selected) == null:
		selected = int(c["uid"])
	return c

# ---------------------------------------------------------------- time

func tick(dt: float) -> void:
	if phase != "play":
		return
	t += dt
	for k in cooldown.keys():
		cooldown[k] = maxf(0.0, float(cooldown[k]) - dt)
	for k in jammed.keys():
		if float(jammed[k]) > 0.0:
			jammed[k] = maxf(0.0, float(jammed[k]) - dt)
			if float(jammed[k]) <= 0.0:
				events.append({"type": "unjam", "tool": k})
	for r in rules.keys():
		if float(rules[r]) > 0.0:
			rules[r] = float(rules[r]) - dt
			if float(rules[r]) <= 0.0:
				rules.erase(r)
				events.append({"type": "rule_end", "id": r})
	if combo > 0:
		combo_t -= dt
		if combo_t <= 0.0:
			_break_combo("idle")
	# Passive glitch.
	if kind != "training":
		var rate := 2.0 if has("overclock_chip") else 1.0
		_add_glitch(rate * dt)
	_tick_customers(dt)
	_tick_helpers(dt)
	if not manual_spawn:
		_tick_spawns(dt)
	if not _quota_flag and quota_met() and kind != "boss":
		_quota_flag = true
		events.append({"type": "quota"})
	if hp <= 0:
		_finish("fired")
	elif boss_defeated:
		_finish("boss")
	elif t >= duration:
		_finish("time")
	elif phase == "play" and glitch >= 100.0 and rewrites_left > 0 and kind != "training":
		var n := 4 if has("rewrite_manual") else 3
		rewrite_choices = rng.sample(Desk.RULES.keys(), n)
		phase = "rewrite"
		events.append({"type": "rewrite", "choices": rewrite_choices.duplicate()})

func _tick_customers(dt: float) -> void:
	var drain := (1.0 + 0.07 * (floor_n - 1)) * drain_scale
	if glitch >= 60.0:
		drain *= 1.2
	if has("zen_plant"):
		drain *= 0.8
	if rules.has("calm"):
		drain *= 0.7
	if rules.has("freeze"):
		drain = 0.0
	for c in customers():
		c["patience"] = float(c["patience"]) - dt * drain
		c["age"] = float(c["age"]) + dt
		if c.get("special", "") == "grows":
			c["grow_t"] = float(c["grow_t"]) - dt
			if float(c["grow_t"]) <= 0.0 and c["needs"].size() < 5:
				c["grow_t"] = 5.0
				var n: String = rng.pick(_need_pool())
				c["needs"].append(n)
				c["orig"].append(n)
				c["total"] = int(c["total"]) + 1
				events.append({"type": "grow", "uid": int(c["uid"]), "need": n})
		if float(c["patience"]) <= 0.0:
			_angry(c)

func _tick_helpers(dt: float) -> void:
	for h in _auto.keys():
		if h == "auto_reply" and not rules.has("auto_reply"):
			continue
		_auto[h] = float(_auto[h]) - dt
		if float(_auto[h]) > 0.0:
			continue
		match h:
			"auto_stamper":
				_auto[h] = 6.0
				_auto_answer("stamp", h)
			"intern_helper":
				_auto[h] = 8.0
				_auto_answer("", h)
			"auto_reply":
				_auto[h] = 2.5
				_auto_answer("", h)

func _auto_answer(tool: String, src: String) -> void:
	var best = null
	for c in customers():
		var ok: bool = (tool == "" and not c["needs"].is_empty()) or (tool != "" and accepts(c, tool))
		if ok and (best == null or patience_frac(c) < patience_frac(best)):
			best = c
	if best == null:
		return
	var use := tool
	if use == "":
		use = String(best["needs"][0])
	events.append({"type": "auto", "uid": int(best["uid"]), "tool": use, "src": src})
	_answer(best, use, true)

func _tick_spawns(dt: float) -> void:
	# Fixed arrivals (VIPs/boss) jump the line.
	while not _schedule.is_empty() and t >= float(_schedule[0][0]):
		var slot := _free_slot()
		if slot < 0:
			break
		var e: Array = _schedule.pop_front()
		_spawn(String(e[1]), slot)
	_spawn_t -= dt
	if _spawn_t > 0.0:
		return
	var slot2 := _free_slot()
	if slot2 < 0:
		_spawn_t = 0.5
		return
	if t > duration - 3.0:
		return
	_spawn(_roll_customer(), slot2)
	_spawn_t = _spawn_interval()

func _spawn_interval() -> float:
	var base := 2.6 - 0.1 * (floor_n - 1)
	if kind == "boss":
		base += 1.6
	if windows > 3:
		base -= 0.4
	return maxf(1.3, base) * (0.8 + 0.4 * rng.randf())

func _roll_customer() -> String:
	var w := {"monday_clone": 10, "late_notice": 3}
	if floor_n >= 2:
		w["intern"] = 3
		w["yesterday"] = 2
	if floor_n >= 3:
		w["printer"] = 3
	if floor_n >= 4:
		w["shredder"] = 2
	if kind == "boss":
		w = {"monday_clone": 10, "late_notice": 3, "printer": 2, "shredder": 2}
	return String(rng.weighted(w))

# ---------------------------------------------------------------- internals

func _free_slot() -> int:
	var free := []
	for i in slots.size():
		if slots[i] == null:
			free.append(i)
	if free.is_empty():
		return -1
	return int(rng.pick(free))

func _need_pool() -> Array:
	var p := Desk.BASIC_NEEDS.duplicate()
	if floor_n >= 3:
		p.append("transfer")
		p.append("reboot")
	return p

func _roll_needs(n: int) -> Array:
	var pool := _need_pool()
	var out := []
	for i in n:
		# Basic tools are more common than the cooldown-heavy ones.
		var w := {}
		for id in pool:
			w[id] = 4 if (id == "stamp" or id == "form") else (2 if (id == "coffee" or id == "apology") else 1)
		out.append(String(rng.weighted(w)))
	return out

func _make(id: String) -> Dictionary:
	_uid += 1
	var d: Dictionary = Desk.CUSTOMERS[id]
	var nr: Array = d["needs"]
	var n := rng.randi_range(int(nr[0]), int(nr[1]))
	if not d.get("vip", false) and floor_n >= 4 and rng.chance(0.15 + 0.06 * (floor_n - 4)):
		n = mini(4, n + 1)
	var needs := _roll_needs(n)
	if d.get("special", "") == "copy" and not _last_needs.is_empty():
		needs = _last_needs.duplicate()
	var pat := float(d["patience"]) + 0.8 * float(needs.size() - 1)
	if d.get("vip", false) and has("vip_card"):
		pat += 5.0
	var c := {"uid": _uid, "id": id, "needs": needs, "orig": needs.duplicate(), "total": needs.size(),
		"patience": pat, "max_patience": pat, "age": 0.0, "ordered": d.get("ordered", false),
		"vip": d.get("vip", false), "boss": d.get("boss", false), "special": d.get("special", ""),
		"score": float(d["score"]), "stage": 1, "stages": int(d.get("stages", 1)), "forgiven": false,
		"grow_t": 5.0}
	if not c["vip"]:
		_last_needs = needs.duplicate()
	return c

func _spawn(id: String, slot: int) -> void:
	var c := _make(id)
	slots[slot] = c
	events.append({"type": "spawn", "uid": int(c["uid"]), "slot": slot})
	if c["special"] == "jam":
		var tool: String = rng.pick(["stamp", "form", "coffee", "apology"])
		jammed[tool] = 4.0
		events.append({"type": "jam", "tool": tool, "uid": int(c["uid"])})
	if selected < 0 or find(selected) == null:
		selected = int(c["uid"])

func _answer(c: Dictionary, tool: String, auto: bool) -> void:
	var needs: Array = c["needs"]
	var n := 1
	if tool == "stamp" or tool == "form":
		n = int(tools.get(tool, 1))
		if tool == "stamp" and has("stamp_ink"):
			n = 99
	var done := 0
	var wild := rules.has("wild_stamp") and tool == "stamp"
	while done < n and not needs.is_empty():
		var idx := -1
		if c["ordered"]:
			if needs[0] == tool or wild:
				idx = 0
		else:
			idx = needs.find(tool)
			if idx < 0 and wild:
				idx = 0
		if idx < 0:
			break
		needs.remove_at(idx)
		done += 1
		if wild and done >= int(tools.get("stamp", 1)) and not has("stamp_ink"):
			break
	if done == 0:
		return
	if tool == "coffee":
		_coffee(c)
	elif tool == "apology":
		_apology(c)
	elif tool == "reboot":
		_reboot()
	combo_t = COMBO_WINDOW
	events.append({"type": "answer", "uid": int(c["uid"]), "tool": tool, "n": done, "auto": auto})
	if needs.is_empty():
		if c["boss"] and int(c["stage"]) < int(c["stages"]):
			_boss_stage(c)
		else:
			_complete(c)

func _coffee(c: Dictionary) -> void:
	c["patience"] = minf(float(c["max_patience"]), float(c["patience"]) + 0.25 * float(c["max_patience"]))
	events.append({"type": "calm", "uid": int(c["uid"]), "amount": 0.25})

func _apology(c: Dictionary) -> void:
	for o in customers():
		if o != c:
			o["patience"] = minf(float(o["max_patience"]), float(o["patience"]) + 0.15 * float(o["max_patience"]))
	events.append({"type": "calm_all", "uid": int(c["uid"])})

func _reboot() -> void:
	for k in jammed.keys():
		if float(jammed[k]) > 0.0:
			jammed[k] = 0.0
			events.append({"type": "unjam", "tool": k})
	_add_glitch(-10.0)

func _boss_stage(c: Dictionary) -> void:
	var gained := _score_for(c, int(c["total"]))
	score += gained
	c["stage"] = int(c["stage"]) + 1
	var needs := _roll_needs(3 + int(c["stage"]))
	c["needs"] = needs
	c["orig"] = needs.duplicate()
	c["total"] = needs.size()
	c["patience"] = c["max_patience"]
	combo += 1
	max_combo = maxi(max_combo, combo)
	events.append({"type": "stage", "uid": int(c["uid"]), "stage": int(c["stage"]), "score": gained})
	# The boss calls in reinforcements.
	for i in 2:
		_schedule.push_front([t, "monday_clone"])

func _score_for(c: Dictionary, needs_n: int) -> int:
	var speed := 1.0 + 0.5 * patience_frac(c)
	var s := BASE_SCORE * float(maxi(1, needs_n)) * float(c["score"]) * combo_mult() * speed * glitch_mult()
	if has("speed_folder") and patience_frac(c) >= 0.5:
		s *= 1.5
	if c["vip"] and has("vip_card"):
		s *= 1.5
	return int(round(s))

func _complete(c: Dictionary) -> void:
	var gained := _score_for(c, int(c["total"]))
	var mult := combo_mult()
	score += gained
	best_customer = maxi(best_customer, gained)
	var coins := 10 if c["vip"] else 3
	if has("lucky_cat"):
		coins += 2
	pay += coins
	var worth := 3 if (c["vip"] and not c["boss"]) else 1
	served += worth
	combo += 1
	combo_t = COMBO_WINDOW
	max_combo = maxi(max_combo, combo)
	if has("smile"):
		hp = mini(max_hp, hp + 1)
	if c["boss"]:
		boss_defeated = true
	events.append({"type": "complete", "uid": int(c["uid"]), "score": gained, "pay": coins, "combo": combo, "mult": mult, "vip": c["vip"]})
	_remove(c)

func _remove(c: Dictionary) -> void:
	var i := slot_of(int(c["uid"]))
	if i >= 0:
		slots[i] = null
	if selected == int(c["uid"]):
		var nxt = _most_urgent()
		selected = int(nxt["uid"]) if nxt != null else -1
	if _spawn_t > 0.8:
		_spawn_t = 0.8

func _most_urgent():
	var best = null
	for c in customers():
		if best == null or patience_frac(c) < patience_frac(best):
			best = c
	return best

func _mistake(c: Dictionary, tool: String) -> void:
	if has("undo_sticker") and not c["forgiven"]:
		c["forgiven"] = true
		events.append({"type": "forgiven", "uid": int(c["uid"]), "tool": tool})
		return
	mistakes += 1
	c["patience"] = float(c["patience"]) - 0.25 * float(c["max_patience"])
	if not has("overclock_chip"):
		_add_glitch(GLITCH_MISTAKE)
	events.append({"type": "wrong", "uid": int(c["uid"]), "tool": tool})
	if c["special"] == "shred" and c["needs"].size() < c["orig"].size():
		c["needs"] = c["orig"].duplicate()
		events.append({"type": "shred", "uid": int(c["uid"])})
	_break_combo("mistake")
	if float(c["patience"]) <= 0.0:
		_angry(c)

func _angry(c: Dictionary) -> void:
	var dmg := 5 + floor_n / 2
	if c["vip"]:
		dmg += 5
	if has("headphones"):
		dmg = maxi(1, dmg / 2)
	_hurt(dmg)
	angry += 1
	_add_glitch(GLITCH_ANGRY)
	_break_combo("angry")
	if c["boss"]:
		c["patience"] = c["max_patience"]
		events.append({"type": "angry", "uid": int(c["uid"]), "stress": dmg, "stays": true})
		return
	events.append({"type": "angry", "uid": int(c["uid"]), "stress": dmg})
	_remove(c)

func _hurt(n: int) -> void:
	hp -= n
	stress += n

func _break_combo(why: String) -> void:
	if combo > 0:
		events.append({"type": "combo_break", "combo": combo, "why": why})
	combo = 0
	combo_t = 0.0

func _tier_of(g: float) -> int:
	if g >= 90.0:
		return 3
	if g >= 60.0:
		return 2
	if g >= 30.0:
		return 1
	return 0

func _add_glitch(v: float) -> void:
	var cap := 100.0
	glitch = clampf(glitch + v, 0.0, cap)
	var tier := _tier_of(glitch)
	if tier > glitch_tier:
		glitch_tier = tier
		events.append({"type": "glitch_tier", "tier": tier})
		# Reality hiccups: the tool buttons swap places.
		rng.shuffle(tool_order)
		events.append({"type": "shuffle"})
	elif tier < glitch_tier:
		glitch_tier = tier

func _finish(why: String) -> void:
	if phase == "done":
		return
	phase = "done"
	var met := quota_met()
	var missing := 0
	if not met and kind != "boss":
		missing = quota_n - served
		_hurt(4 * missing)
	elif not met and kind == "boss":
		_hurt(15)
	var bonus := 0
	if why == "boss":
		bonus = int(time_left() * 10.0)
		score += bonus
	result = {"why": why, "served": served, "quota": quota_n, "met": met, "stars": stars(), "score": score,
		"pay": pay, "stress": stress, "angry": angry, "mistakes": mistakes, "max_combo": max_combo,
		"best_customer": best_customer, "boss_defeated": boss_defeated, "time_bonus": bonus,
		"hp": hp, "missing": missing}
	events.append({"type": "end", "result": result})
