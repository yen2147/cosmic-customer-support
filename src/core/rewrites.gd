extends RefCounted
## Reality Rewrite rules (現實重寫). Triggered when Reality Glitch hits 100.
## Each rule is a Modifier subclass. To add a rule: add INFO entry + class + case in make().

const INFO := {
	"violence_legal": {"name": "暴力合法化", "name_en": "Violence Legalized", "icon": "r_fist", "arch": "enforce",
		"desc": "強制執行卡每次命中 +4 傷害。", "desc_en": "Enforce cards deal +4 damage per hit."},
	"defense_offense": {"name": "防禦即攻擊", "name_en": "Defense Is Offense", "icon": "r_shield", "arch": "negotiate",
		"desc": "卡牌每給予格擋，對隨機敵人造成其一半的傷害。", "desc_en": "When a card grants Block, deal half that much to a random enemy."},
	"free_lunch": {"name": "免費午餐", "name_en": "Free Lunch", "icon": "r_lunch", "arch": "any",
		"desc": "每回合打出的第一張卡費用為 0。", "desc_en": "The first card you play each turn costs 0."},
	"deja_vu": {"name": "既視感", "name_en": "Déjà Vu", "icon": "r_loop", "arch": "any",
		"desc": "每回合打出的第一張卡，效果再結算一次。", "desc_en": "The first card you play each turn resolves twice."},
	"paperwork_storm": {"name": "文書風暴", "name_en": "Paperwork Storm", "icon": "r_paper", "arch": "negotiate",
		"desc": "每打出一張協商談判卡，所有敵人獲得 2 文書作業。", "desc_en": "Whenever you play a Negotiate card, apply 2 Paperwork to ALL enemies."},
	"overclock": {"name": "現實超頻", "name_en": "Overclocked Reality", "icon": "r_bolt", "arch": "any",
		"desc": "每回合 +1 能量，但回合開始時失去 2 生命。", "desc_en": "+1 Energy each turn, but lose 2 HP at turn start."},
	"gravity_optional": {"name": "重力改為選配", "name_en": "Gravity Now Optional", "icon": "r_float", "arch": "negotiate",
		"desc": "回合開始時，保留一半的格擋。", "desc_en": "At turn start, keep half of your Block."},
	"infinite_coffee": {"name": "無限續杯", "name_en": "Bottomless Coffee", "icon": "r_cup", "arch": "any",
		"desc": "每回合多抽 1 張卡。", "desc_en": "Draw 1 extra card each turn."},
	"automation_union": {"name": "自動化工會", "name_en": "Automation Union", "icon": "r_gear", "arch": "device",
		"desc": "辦公裝置的效果觸發兩次。", "desc_en": "Devices trigger twice."},
	"counter_policy": {"name": "反訴自動化", "name_en": "Auto-Countersuit", "icon": "r_gavel", "arch": "negotiate",
		"desc": "每回合開始時獲得 4 反訴。", "desc_en": "Gain 4 Counter at the start of each turn."},
	"entropy_dividend": {"name": "熵增紅利", "name_en": "Entropy Dividend", "icon": "r_spiral", "arch": "exploit",
		"desc": "崩壞值每次上升時，對隨機敵人造成等量傷害。", "desc_en": "Whenever Glitch rises, deal that much damage to a random enemy."},
	"weekend_mode": {"name": "週末模式", "name_en": "Weekend Mode", "icon": "r_sun", "arch": "any",
		"desc": "敵人對你造成的傷害 -25%。", "desc_en": "Enemies deal 25% less damage to you."},
}

static func all_ids() -> Array:
	var ids := INFO.keys()
	ids.sort()
	return ids

static func make(rule_id: String):
	var m
	match rule_id:
		"violence_legal": m = ViolenceLegal.new()
		"defense_offense": m = DefenseOffense.new()
		"free_lunch": m = FreeLunch.new()
		"deja_vu": m = DejaVu.new()
		"paperwork_storm": m = PaperworkStorm.new()
		"overclock": m = Overclock.new()
		"gravity_optional": m = GravityOptional.new()
		"infinite_coffee": m = InfiniteCoffee.new()
		"automation_union": m = AutomationUnion.new()
		"counter_policy": m = CounterPolicy.new()
		"entropy_dividend": m = EntropyDividend.new()
		"weekend_mode": m = WeekendMode.new()
		_:
			push_error("Unknown rewrite rule %s" % rule_id)
			return null
	m.id = rule_id
	m.kind = "rewrite"
	return m


class ViolenceLegal extends "res://src/core/modifier.gd":
	func outgoing_damage(_b, def: Dictionary, amount: int) -> int:
		if def.get("type", "") == "enforce":
			return amount + 4
		return amount

class DefenseOffense extends "res://src/core/modifier.gd":
	func on_block_gained(b, amount: int, def) -> void:
		if def == null or amount < 2:
			return
		b.deal_damage_random(int(amount / 2.0), "rule")

class FreeLunch extends "res://src/core/modifier.gd":
	func card_cost(b, _card: Dictionary, _def: Dictionary, cost: int) -> int:
		if b.turn_stats.get("played", 0) == 0:
			return 0
		return cost

class DejaVu extends "res://src/core/modifier.gd":
	func replay_first_card(b) -> bool:
		return b.turn_stats.get("played", 0) == 0

class PaperworkStorm extends "res://src/core/modifier.gd":
	func on_card_played(b, _card: Dictionary, def: Dictionary) -> void:
		if def.get("type", "") == "negotiate":
			for e in b.living_enemies():
				b.apply_status(e, "paperwork", 2)

class Overclock extends "res://src/core/modifier.gd":
	func energy_bonus(_b) -> int:
		return 1
	func on_turn_start(b) -> void:
		b.lose_hp(b.player, 2, "rule")

class GravityOptional extends "res://src/core/modifier.gd":
	func block_retain(_b) -> float:
		return 0.5

class InfiniteCoffee extends "res://src/core/modifier.gd":
	func draw_bonus(_b) -> int:
		return 1

class AutomationUnion extends "res://src/core/modifier.gd":
	func device_multiplier(_b) -> int:
		return 2

class CounterPolicy extends "res://src/core/modifier.gd":
	func on_turn_start(b) -> void:
		b.apply_status(b.player, "counter", 4)

class EntropyDividend extends "res://src/core/modifier.gd":
	func on_glitch_gained(b, amount: int) -> void:
		if amount > 0:
			b.deal_damage_random(amount, "rule")

class WeekendMode extends "res://src/core/modifier.gd":
	func incoming_damage(_b, amount: int) -> int:
		return int(floor(amount * 0.75))
