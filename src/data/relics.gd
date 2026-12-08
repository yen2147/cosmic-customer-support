extends RefCounted
## Relics (辦公小物). Battle hooks reuse the Modifier interface.
## Run-level effects (e.g. heal after battle) are read by the run layer via `run_effects`.

const INFO := {
	"lanyard": {"name": "無名識別證", "name_en": "Blank ID Lanyard", "icon": "i_lanyard", "rarity": "starter",
		"desc": "戰鬥結束後回復 5 生命。\n「員工資料不存在，但已完成到職程序。」", "desc_en": "Heal 5 HP after each battle.\n\"Employee record not found. Onboarding complete.\"",
		"run_effects": {"heal_after_battle": 5}},
	"coffee_mug": {"name": "員工馬克杯", "name_en": "Staff Mug", "icon": "i_mug", "rarity": "common",
		"desc": "每場戰鬥第一回合 +1 能量。", "desc_en": "+1 Energy on the first turn of each battle."},
	"stamp_pad": {"name": "印泥盒", "name_en": "Ink Pad", "icon": "i_ink", "rarity": "common",
		"desc": "每回合第一張強制執行卡 +4 傷害。", "desc_en": "Your first Enforce card each turn deals +4 damage."},
	"glitch_crystal": {"name": "故障水晶", "name_en": "Glitch Crystal", "icon": "i_crystal", "rarity": "uncommon",
		"desc": "戰鬥開始時崩壞值 +25。", "desc_en": "Start each battle with 25 Glitch."},
	"union_card": {"name": "工會會員卡", "name_en": "Union Card", "icon": "i_union", "rarity": "uncommon",
		"desc": "戰鬥開始時，免費設置一台人體工學椅。", "desc_en": "Start each battle with an Ergonomic Chair device."},
	"legal_pad": {"name": "法律便條紙", "name_en": "Legal Pad", "icon": "i_pad", "rarity": "common",
		"desc": "每當你讓敵人進入「保留中」，獲得 5 格擋。", "desc_en": "Whenever you put an enemy On Hold, gain 5 Block."},
	"overtime_form": {"name": "加班申請單", "name_en": "Overtime Form", "icon": "i_form", "rarity": "uncommon",
		"desc": "回合結束時，每剩餘 1 能量獲得 4 格擋。", "desc_en": "At turn end, gain 4 Block per unspent Energy."},
	"rewrite_manual": {"name": "現實改寫手冊", "name_en": "Rewrite Manual", "icon": "i_manual", "rarity": "rare",
		"desc": "現實重寫時多 1 個選項，並回復 6 生命。", "desc_en": "Reality Rewrite offers +1 choice and heals 6 HP."},
	"paper_plane": {"name": "紙飛機", "name_en": "Paper Plane", "icon": "i_plane", "rarity": "common",
		"desc": "每當牌庫洗牌，對所有敵人造成 5 傷害。", "desc_en": "Whenever your draw pile is reshuffled, deal 5 damage to ALL enemies."},
	"golden_stapler": {"name": "黃金釘書機", "name_en": "Golden Stapler", "icon": "i_stapler", "rarity": "rare",
		"desc": "每回合打出第 3 張卡時，獲得 1 能量。", "desc_en": "Gain 1 Energy when you play your 3rd card each turn."},
}

static func pool(rarity: String) -> Array:
	var out := []
	for id in INFO.keys():
		if INFO[id]["rarity"] == rarity:
			out.append(id)
	out.sort()
	return out

static func run_effect(relic_ids: Array, key: String) -> int:
	var total := 0
	for rid in relic_ids:
		if INFO.has(rid) and INFO[rid].has("run_effects"):
			total += int(INFO[rid]["run_effects"].get(key, 0))
	return total

static func make(relic_id: String):
	var m
	match relic_id:
		"coffee_mug": m = CoffeeMug.new()
		"stamp_pad": m = StampPad.new()
		"glitch_crystal": m = GlitchCrystal.new()
		"union_card": m = UnionCard.new()
		"legal_pad": m = LegalPad.new()
		"overtime_form": m = OvertimeForm.new()
		"rewrite_manual": m = RewriteManual.new()
		"paper_plane": m = PaperPlane.new()
		"golden_stapler": m = GoldenStapler.new()
		_:
			m = load("res://src/core/modifier.gd").new()  # passive / run-only relic
	m.id = relic_id
	m.kind = "relic"
	return m


class CoffeeMug extends "res://src/core/modifier.gd":
	func energy_bonus(b) -> int:
		return 1 if b.turn == 1 else 0

class StampPad extends "res://src/core/modifier.gd":
	func outgoing_damage(b, def: Dictionary, amount: int) -> int:
		if def.get("type", "") == "enforce" and int(b.turn_stats.get("enforce", 0)) == 0:
			return amount + 4
		return amount

class GlitchCrystal extends "res://src/core/modifier.gd":
	func on_battle_start(b) -> void:
		b.add_glitch(25)

class UnionCard extends "res://src/core/modifier.gd":
	func on_battle_start(b) -> void:
		b.summon_device("ergonomic_chair", false)

class LegalPad extends "res://src/core/modifier.gd":
	func on_status_applied(b, target: Dictionary, status: String, amount: int) -> void:
		if status == "hold" and amount > 0 and not target.get("is_player", false):
			b.gain_block(b.player, 5, null)

class OvertimeForm extends "res://src/core/modifier.gd":
	func on_turn_end(b) -> void:
		if b.energy > 0:
			b.gain_block(b.player, 4 * b.energy, null)

class RewriteManual extends "res://src/core/modifier.gd":
	func rewrite_choice_bonus() -> int:
		return 1
	func on_rewrite(b) -> void:
		b.heal(b.player, 6)

class PaperPlane extends "res://src/core/modifier.gd":
	func on_shuffle(b) -> void:
		b.deal_damage_all(5, "relic")

class GoldenStapler extends "res://src/core/modifier.gd":
	func on_card_played(b, _card: Dictionary, _def: Dictionary) -> void:
		if int(b.turn_stats.get("played", 0)) == 3:
			b.gain_energy(1)
