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
		"desc": "每回合第一張強制執行卡 +3 傷害。", "desc_en": "Your first Enforce card each turn deals +3 damage."},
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
	"speed_folder": {"name": "加速檔案夾", "name_en": "Speed Folder", "icon": "i_folder", "rarity": "uncommon", "track": "enforce",
		"desc": "攻擊傷害 +本回合已打出的卡牌張數。連打越多下越痛！", "desc_en": "Attacks deal +1 damage per card already played this turn."},
	"mouse_pad": {"name": "防護滑鼠墊", "name_en": "Guard Mousepad", "icon": "i_mousepad", "rarity": "uncommon", "track": "negotiate",
		"desc": "回合開始時，格擋只會減半，不會歸零。", "desc_en": "Block is halved instead of removed at the start of your turn."},
	"cactus": {"name": "辦公室仙人掌", "name_en": "Office Cactus", "icon": "i_cactus", "rarity": "common", "track": "negotiate",
		"desc": "每次獲得格擋，對隨機敵人造成 3 傷害。", "desc_en": "Whenever you gain Block, deal 3 damage to a random enemy."},
	"overclock_chip": {"name": "超頻晶片", "name_en": "Overclock Chip", "icon": "i_chip", "rarity": "rare", "track": "exploit",
		"desc": "崩壞達【扭曲】（60）以上時，你的卡牌傷害 ×1.5。", "desc_en": "While Glitch is 60+, your card damage ×1.5."},
	"error_log": {"name": "錯誤日誌", "name_en": "Error Log", "icon": "i_log", "rarity": "common", "track": "exploit",
		"desc": "每回合開始時崩壞 +8。", "desc_en": "Gain 8 Glitch at the start of each turn."},
	"extension_cord": {"name": "延長線", "name_en": "Extension Cord", "icon": "i_cord", "rarity": "rare", "track": "device",
		"desc": "所有裝置效果觸發 2 次。", "desc_en": "Devices trigger twice."},
	"smart_plug": {"name": "智慧插座", "name_en": "Smart Plug", "icon": "i_plug", "rarity": "common", "track": "device",
		"desc": "每打出一張辦公裝置卡：抽 1 張並獲得 4 格擋。", "desc_en": "Whenever you play a Device card: draw 1 and gain 4 Block."},
	"lucky_cat": {"name": "招財貓", "name_en": "Lucky Cat", "icon": "i_cat", "rarity": "common",
		"desc": "每場戰鬥勝利後多得 12 薪資。", "desc_en": "Gain 12 extra Pay after each won battle.", "run_effects": {"gold_after_battle": 12}},
	"combo_badge": {"name": "連段徽章", "name_en": "Combo Badge", "icon": "i_badge", "rarity": "rare",
		"desc": "「連續處理」提早 1 張觸發（第 2／4／6 張就有獎勵）。", "desc_en": "Combo rewards trigger 1 card earlier (2nd / 4th / 6th card)."},
	"energy_drink": {"name": "提神飲料", "name_en": "Energy Drink", "icon": "i_drink", "rarity": "rare",
		"desc": "每回合 +1 能量；但每回合開始失去 2 生命。", "desc_en": "+1 Energy every turn, but lose 2 HP at the start of each turn."},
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

static func for_track(track: String) -> Array:
	var out := []
	for id in INFO.keys():
		if INFO[id].get("track", "") == track:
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
		"speed_folder": m = SpeedFolder.new()
		"mouse_pad": m = MousePad.new()
		"cactus": m = Cactus.new()
		"overclock_chip": m = OverclockChip.new()
		"error_log": m = ErrorLog.new()
		"extension_cord": m = ExtensionCord.new()
		"smart_plug": m = SmartPlug.new()
		"combo_badge": m = ComboBadge.new()
		"energy_drink": m = EnergyDrink.new()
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
			return amount + 3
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

class SpeedFolder extends "res://src/core/modifier.gd":
	func outgoing_damage(b, _def: Dictionary, amount: int) -> int:
		return amount + int(b.turn_stats.get("played", 0))

class MousePad extends "res://src/core/modifier.gd":
	func block_retain(_b) -> float:
		return 0.5

class Cactus extends "res://src/core/modifier.gd":
	func on_block_gained(b, _amount: int, _def) -> void:
		var living: Array = b.living_enemies()
		if not living.is_empty():
			b.deal_damage(b.rng.pick(living), 3, "relic")

class OverclockChip extends "res://src/core/modifier.gd":
	func outgoing_damage(b, _def: Dictionary, amount: int) -> int:
		return int(floor(amount * 1.5)) if b.glitch_tier() >= 2 else amount

class ErrorLog extends "res://src/core/modifier.gd":
	func on_turn_start(b) -> void:
		b.add_glitch(8)

class ExtensionCord extends "res://src/core/modifier.gd":
	func device_multiplier(_b) -> int:
		return 2

class SmartPlug extends "res://src/core/modifier.gd":
	func on_card_played(b, _card: Dictionary, def: Dictionary) -> void:
		if def.get("type", "") == "device":
			b.draw_cards(1)
			b.gain_block(b.player, 4, null)

class ComboBadge extends "res://src/core/modifier.gd":
	func combo_shift(_b) -> int:
		return 1

class EnergyDrink extends "res://src/core/modifier.gd":
	func energy_bonus(_b) -> int:
		return 1
	func on_turn_start(b) -> void:
		b.lose_hp(b.player, 2, "relic")
