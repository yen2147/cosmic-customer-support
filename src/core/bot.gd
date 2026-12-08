extends RefCounted
## Automated players used by tests and balance simulation.
## policy "random": any legal move. policy "greedy": simple heuristic player.

const Rng = preload("res://src/core/rng.gd")

var policy := "greedy"
var rng

func _init(p: String = "greedy", seed_value: int = 1) -> void:
	policy = p
	rng = Rng.new(seed_value)

## Plays one full turn (or resolves a pending rewrite). Returns number of actions taken.
func take_turn(b) -> int:
	var actions := 0
	var guard := 0
	while not b.is_over() and guard < 60:
		guard += 1
		if b.phase == "rewrite":
			b.choose_rewrite(_pick_rewrite(b))
			actions += 1
			continue
		if b.phase != "player":
			break
		var choice := _choose_card(b)
		if choice.is_empty():
			break
		if b.play_card(choice["idx"], choice["target"]):
			actions += 1
		else:
			break
	if b.phase == "player":
		b.end_turn()
		actions += 1
	return actions

func _pick_rewrite(b) -> int:
	if policy == "random":
		return rng.randi_range(0, b.rewrite_choices.size() - 1)
	var prefs := ["deja_vu", "free_lunch", "violence_legal", "infinite_coffee", "entropy_dividend", "overclock"]
	for p in prefs:
		var i: int = b.rewrite_choices.find(p)
		if i >= 0:
			return i
	return 0

func _incoming(b) -> int:
	var total := 0
	for e in b.living_enemies():
		var info: Dictionary = b.intent_info(e)
		if not info["held"]:
			total += int(info["damage"]) * int(info["hits"])
	return total

func _choose_card(b) -> Dictionary:
	var playable := []
	for i in b.hand.size():
		if b.play_block_reason(i) == "":
			playable.append(i)
	if playable.is_empty():
		return {}
	var living: Array = b.living_enemies()
	if living.is_empty():
		return {}
	if policy == "random":
		if rng.chance(0.15):
			return {}
		var idx: int = rng.pick(playable)
		return {"idx": idx, "target": rng.pick(living)["uid"]}
	# greedy
	var need_block: int = _incoming(b) - int(b.player["block"])
	var weakest = living[0]
	for e in living:
		if e["hp"] < weakest["hp"]:
			weakest = e
	var best := -1
	var best_score := -9999.0
	for i in playable:
		var def: Dictionary = b.card_def(b.hand[i])
		var cost: int = b.get_cost(b.hand[i])
		var score := 0.0
		for eff in def["effects"]:
			match eff["op"]:
				"damage":
					var tgt_count: int = living.size() if eff.get("target", def["target"]) == "all" else 1
					score += float(b.preview_attack(def, int(eff["amount"]), weakest)) * int(eff.get("hits", 1)) * tgt_count
				"damage_glitch":
					score += int(eff["base"]) + b.glitch / float(eff["div"])
				"block":
					score += float(eff["amount"]) * (1.6 if need_block > 0 else 0.25)
				"glitch":
					score += 4.0 if int(eff["amount"]) > 0 and b.rewrite_count < 3 else 1.0
				"status":
					score += 5.0 if eff["status"] == "hold" and need_block > 6 else 3.0
				"draw", "energy":
					score += 4.0 * int(eff["amount"])
				"device":
					score += 10.0 if b.turn < 5 else 3.0
				_:
					score += 3.0
		if def.get("type", "") == "junk":
			score = 0.5
		score = score / maxf(1.0, float(cost)) + (0.5 if cost == 0 else 0.0)
		if score > best_score:
			best_score = score
			best = i
	if best < 0:
		return {}
	return {"idx": best, "target": weakest["uid"]}

## Plays a battle to completion. Returns {result, turns, actions}.
func play_battle(b, max_turns: int = 200) -> Dictionary:
	var actions := 0
	var turns := 0
	while not b.is_over() and turns < max_turns:
		actions += take_turn(b)
		turns += 1
	return {"result": b.phase, "turns": b.turn, "actions": actions}
