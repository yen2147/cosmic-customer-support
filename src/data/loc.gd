extends RefCounted
## LocalizationSystem: UI strings, status glossary, and card text generated from effect data
## (so a card's description can never disagree with what it does).

static var lang: String = "zh"

const STATUS := {
	"strength": {"name": "幹勁", "name_en": "Drive", "icon": "s_strength", "good": true,
		"desc": "攻擊每次命中 +N 傷害。", "desc_en": "Attacks deal +N damage per hit."},
	"dexterity": {"name": "效率", "name_en": "Efficiency", "icon": "s_dex", "good": true,
		"desc": "卡牌給予的格擋 +N。", "desc_en": "Cards grant +N Block."},
	"weak": {"name": "疲憊", "name_en": "Weary", "icon": "s_weak", "good": false,
		"desc": "造成的攻擊傷害 -25%。持續 N 回合。", "desc_en": "Deals 25% less attack damage. N turns."},
	"vulnerable": {"name": "破綻", "name_en": "Exposed", "icon": "s_vuln", "good": false,
		"desc": "受到的攻擊傷害 +50%。持續 N 回合。", "desc_en": "Takes 50% more attack damage. N turns."},
	"hold": {"name": "保留中", "name_en": "On Hold", "icon": "s_hold", "good": false,
		"desc": "跳過下一次行動。之後短暫免疫保留。", "desc_en": "Skips its next action, then briefly can't be put On Hold."},
	"hold_resist": {"name": "已受理", "name_en": "Processed", "icon": "s_resist", "good": true,
		"desc": "暫時無法再被保留。", "desc_en": "Can't be put On Hold right now."},
	"paperwork": {"name": "文書作業", "name_en": "Paperwork", "icon": "s_paper", "good": false,
		"desc": "回合結束時失去 N 生命，然後 N-1。", "desc_en": "Loses N HP at end of turn, then N decreases by 1."},
	"counter": {"name": "反訴", "name_en": "Counter", "icon": "s_counter", "good": true,
		"desc": "被攻擊時，對攻擊者造成 N 傷害。持續到你的下回合。", "desc_en": "When attacked, deal N damage back. Lasts until your next turn."},
}

const TYPE_NAMES := {
	"enforce": ["強制執行", "Enforce"], "negotiate": ["協商談判", "Negotiate"],
	"exploit": ["系統漏洞", "Exploit"], "device": ["辦公裝置", "Device"], "junk": ["雜務", "Junk"],
}

const TIER_NAMES := [["正常", "Normal"], ["異常", "Anomalous"], ["扭曲", "Distorted"], ["臨界", "Critical"]]
const TIER_DESC := [
	["現實運作正常。", "Reality is operating normally."],
	["異常：部分卡牌的【崩壞加成】啟動。", "Anomalous: some cards' [Glitch Bonus] activates."],
	["扭曲：每回合多抽 1 張；敵人攻擊 +1。", "Distorted: draw +1 card per turn; enemy attacks +1."],
	["臨界：系統漏洞卡費用 -1；回合結束時你受到 3 傷害。達到 100 觸發現實重寫！", "Critical: Exploit cards cost 1 less; take 3 damage at turn end. Hit 100 to Rewrite Reality!"],
]

const UI := {
	"title": ["宇宙客服中心", "COSMIC CUSTOMER SUPPORT"],
	"subtitle": ["現實故障中", "REALITY NOT RESPONDING"],
	"new_run": ["開始值班", "Start Shift"],
	"continue": ["繼續值班", "Continue Shift"],
	"settings": ["設定", "Settings"],
	"how_to": ["新人手冊", "Handbook"],
	"quit": ["下班", "Clock Out"],
	"end_turn": ["結束回合", "End Turn"],
	"energy": ["能量", "Energy"],
	"draw_pile": ["抽牌堆", "Draw"],
	"discard_pile": ["棄牌堆", "Discard"],
	"exhaust_pile": ["歸檔", "Archived"],
	"deck": ["牌組", "Deck"],
	"glitch": ["現實崩壞指數", "REALITY GLITCH"],
	"rewrite_title": ["現實重寫", "REALITY REWRITE"],
	"rewrite_sub": ["現實無法回應。請選擇一條新的宇宙規則：", "Reality is not responding. Choose a new law of the universe:"],
	"victory": ["案件結案！", "CASE CLOSED!"],
	"defeat": ["你被開除了……", "YOU'RE FIRED..."],
	"choose_card": ["選擇一張卡加入牌組", "Choose a card to add"],
	"skip": ["跳過", "Skip"],
	"gold": ["薪資", "Pay"],
	"proceed": ["繼續", "Continue"],
	"back": ["返回", "Back"],
	"shop": ["員工福利社", "Staff Store"],
	"rest": ["茶水間", "Break Room"],
	"rest_heal": ["喝杯茶（回復 30% 生命）", "Have tea (heal 30%)"],
	"rest_upgrade": ["進修（升級一張卡）", "Training (upgrade a card)"],
	"remove_card": ["碎紙服務（移除一張卡）", "Shred Service (remove a card)"],
	"sold_out": ["已售完", "Sold out"],
	"volume_master": ["主音量", "Master"],
	"volume_music": ["音樂", "Music"],
	"volume_sfx": ["音效", "SFX"],
	"mute": ["靜音", "Mute"],
	"fullscreen": ["全螢幕", "Fullscreen"],
	"ui_scale": ["介面縮放", "UI Scale"],
	"language": ["語言 / Language", "Language / 語言"],
	"abandon": ["放棄本次值班", "Abandon Run"],
	"resume": ["繼續", "Resume"],
	"paused": ["暫停中", "Paused"],
	"map_title": ["時間管理部", "Dept. of Time Management"],
	"floor": ["樓層", "Floor"],
	"complaint": ["案件訴求", "Complaint"],
	"satisfied": ["已受理", "Resolved"],
	"tap_target": ["點選目標敵人", "Tap a target"],
	"no_energy": ["能量不足", "Not enough energy"],
	"unplayable": ["無法打出", "Unplayable"],
	"choose_upgrade": ["選擇要升級的卡", "Choose a card to upgrade"],
	"choose_remove": ["選擇要碎掉的卡", "Choose a card to shred"],
	"cancel": ["取消", "Cancel"],
	"relic_get": ["獲得辦公小物", "Office Item Acquired"],
	"run_won": ["部門異常已排除！", "Department Restored!"],
	"seed": ["種子", "Seed"],
	"stats": ["值班紀錄", "Shift Report"],
	"main_menu": ["回到主選單", "Main Menu"],
	"retry": ["再值一次班", "Another Shift"],
	"keyboard_hint": ["鍵盤：1-0 選牌 · Tab 換目標 · Enter 打出 · E 結束回合 · Esc 暫停", "Keys: 1-0 card · Tab target · Enter play · E end turn · Esc pause"],
	"intent_held": ["保留中，跳過行動", "On Hold — skipping"],
	"overtime": ["加班時間！敵人越來越暴躁", "OVERTIME! Enemies grow furious"],
	"tear": ["現實撕裂！", "Reality tears!"],
	"bonus_tag": ["崩壞加成", "Glitch Bonus"],
	"exhaust_tag": ["歸檔", "Archive"],
	"device_tag": ["裝置", "Device"],
	"devices": ["辦公裝置", "Devices"],
	"rules": ["現行宇宙規則", "Active Rules"],
	"special": ["特殊來客", "Visitor"],
	"elite": ["精英案件", "Elite Case"],
	"boss": ["部門魔王", "Dept. Boss"],
	"event": ["異常事件", "Incident"],
	"battle": ["一般案件", "Case"],
	"treasure": ["失物招領", "Lost & Found"],
	"view_deck": ["查看牌組", "View Deck"],
	"close": ["關閉", "Close"],
	"buy": ["購買", "Buy"],
	"leave": ["離開", "Leave"],
}

static func t(key: String) -> String:
	if not UI.has(key):
		return key
	return UI[key][1] if lang == "en" else UI[key][0]

static func pick(d: Dictionary, key: String) -> String:
	if lang == "en" and d.has(key + "_en"):
		return str(d[key + "_en"])
	return str(d.get(key, ""))

static func type_name(type: String) -> String:
	var arr: Array = TYPE_NAMES.get(type, [type, type])
	return arr[1] if lang == "en" else arr[0]

static func status_name(s: String) -> String:
	return pick(STATUS.get(s, {"name": s}), "name")

static func tier_name(tier: int) -> String:
	return TIER_NAMES[tier][1] if lang == "en" else TIER_NAMES[tier][0]

static func tier_desc(tier: int) -> String:
	return TIER_DESC[tier][1] if lang == "en" else TIER_DESC[tier][0]

## Describe a list of effects. `b` (battle) optional for live damage/block previews.
static func describe_effects(effects: Array, def: Dictionary, b = null, target = null) -> String:
	var parts := []
	var en := lang == "en"
	for eff in effects:
		var mode: String = eff.get("target", def.get("target", "enemy"))
		match eff["op"]:
			"damage":
				var amt := int(eff["amount"])
				var shown := str(amt)
				if b != null:
					var live := amt + int(eff.get("per_played", 0)) * int(b.turn_stats.get("played", 0))
					shown = str(b.preview_attack(def, live, target))
				var hits := int(eff.get("hits", 1))
				var s := ""
				if mode == "all":
					s = ("Deal %s damage to ALL enemies" % shown) if en else ("對所有敵人造成 %s 傷害" % shown)
				elif mode == "random":
					s = ("Deal %s damage to a random enemy" % shown) if en else ("對隨機敵人造成 %s 傷害" % shown)
				else:
					s = ("Deal %s damage" % shown) if en else ("造成 %s 傷害" % shown)
				if hits > 1:
					s += (" %d times" % hits) if en else (" %d 次" % hits)
				if eff.has("per_played"):
					s += (" (+%d per card played this turn)" % int(eff["per_played"])) if en else ("（本回合每打出 1 張卡 +%d）" % int(eff["per_played"]))
				if eff.has("execute_below"):
					var pct := int(float(eff["execute_below"]) * 100)
					s += (". x%d if target is below %d%% HP" % [int(eff["execute_mult"]), pct]) if en else ("。目標生命低於 %d%% 時傷害 x%d" % [pct, int(eff["execute_mult"])])
				parts.append(s)
			"damage_glitch":
				var extra := ""
				if b != null:
					extra = (" (now %d)" % b.preview_attack(def, int(eff["base"]) + int(b.glitch / float(eff["div"])), target)) if en else ("（目前 %d）" % b.preview_attack(def, int(eff["base"]) + int(b.glitch / float(eff["div"])), target))
				parts.append(("Deal %d + Glitch/%d damage%s" % [int(eff["base"]), int(eff["div"]), extra]) if en else ("造成 %d + 崩壞值/%d 傷害%s" % [int(eff["base"]), int(eff["div"]), extra]))
			"block":
				var amt := int(eff["amount"])
				if b != null:
					amt = b.preview_block(amt)
				parts.append(("Gain %d Block" % amt) if en else ("獲得 %d 格擋" % amt))
			"draw":
				parts.append(("Draw %d" % int(eff["amount"])) if en else ("抽 %d 張卡" % int(eff["amount"])))
			"energy":
				parts.append(("Gain %d Energy" % int(eff["amount"])) if en else ("獲得 %d 能量" % int(eff["amount"])))
			"glitch":
				var g := int(eff["amount"])
				if g >= 0:
					parts.append(("Glitch +%d" % g) if en else ("崩壞值 +%d" % g))
				else:
					parts.append(("Glitch %d" % g) if en else ("崩壞值 %d" % g))
			"status":
				var sname := status_name(eff["status"])
				var amt := int(eff["amount"])
				var smode: String = eff.get("target", "enemy" if def.get("target", "") == "enemy" else "self")
				if eff["status"] == "hold":
					parts.append(("Put enemy On Hold" if en else "使敵人進入【保留中】"))
				elif smode == "self":
					parts.append(("Gain %d %s" % [amt, sname]) if en else ("獲得 %d【%s】" % [amt, sname]))
				elif smode == "all":
					parts.append(("Apply %d %s to ALL enemies" % [amt, sname]) if en else ("所有敵人獲得 %d【%s】" % [amt, sname]))
				elif smode == "random":
					parts.append(("Apply %d %s to a random enemy" % [amt, sname]) if en else ("隨機敵人獲得 %d【%s】" % [amt, sname]))
				else:
					parts.append(("Apply %d %s" % [amt, sname]) if en else ("給予 %d【%s】" % [amt, sname]))
			"double_status":
				var sname2 := status_name(eff["status"])
				parts.append(("Double %s on ALL enemies" % sname2) if en else ("所有敵人的【%s】加倍" % sname2))
			"strip_block":
				parts.append("ALL enemies lose their Block" if en else "所有敵人失去格擋")
			"device":
				var dd: Dictionary = preload("res://src/data/cards.gd").DEVICES[eff["id"]]
				parts.append(device_text(dd, bool(eff.get("up", false))))
			"trigger_devices":
				parts.append("Trigger all your Devices" if en else "立即觸發所有辦公裝置")
			"glitch_to_block":
				var now := ""
				if b != null:
					now = (" (now %d)" % int(b.glitch / float(eff["div"]))) if en else ("（目前 %d）" % int(b.glitch / float(eff["div"])))
				parts.append(("Gain Block equal to Glitch/%d%s" % [int(eff["div"]), now]) if en else ("獲得 崩壞值/%d 的格擋%s" % [int(eff["div"]), now]))
			"heal":
				parts.append(("Heal %d" % int(eff["amount"])) if en else ("回復 %d 生命" % int(eff["amount"])))
	var sep := ". " if en else "。"
	return sep.join(parts) + (("." if en else "。") if not parts.is_empty() else "")

static func device_text(dd: Dictionary, up: bool) -> String:
	var en := lang == "en"
	var effs: Array = dd["up_effects"] if up else dd["effects"]
	var when := ""
	if dd["trigger"] == "turn_start":
		when = "At turn start" if en else "回合開始時"
	else:
		when = "At turn end" if en else "回合結束時"
	if int(dd["every"]) > 1:
		when = ("Every %d turns at turn start" % int(dd["every"])) if en else ("每 %d 回合開始時" % int(dd["every"]))
	var inner := describe_effects(effs, {"target": "none"}).trim_suffix("。").trim_suffix(".")
	return ("Install: %s, %s" % [when, inner.to_lower()]) if en else ("設置：%s，%s" % [when, inner])

static func card_text(def: Dictionary, b = null, target = null) -> String:
	var en := lang == "en"
	var lines := []
	if def.get("unplayable", false):
		lines.append("Unplayable." if en else "無法打出。")
	var body := describe_effects(def.get("effects", []), def, b, target)
	if body != "":
		lines.append(body)
	if def.has("bonus"):
		var bt := int(def["bonus"]["tier"])
		var bdesc := describe_effects(def["bonus"]["effects"], def, b, target)
		lines.append(("[%s %s+] %s" % [t("bonus_tag"), tier_name(bt), bdesc]) if en else ("【%s·%s】%s" % [t("bonus_tag"), tier_name(bt), bdesc]))
	if def.get("exhaust", false) or def.has("device"):
		lines.append("Archive." if en else "歸檔。")
	if def.get("ethereal", false):
		lines.append("Archived if still in hand at turn end." if en else "回合結束時若在手中則歸檔。")
	if def.get("type", "") == "junk" and def.get("effects", []).is_empty() and not def.get("unplayable", false):
		lines.append("Does nothing." if en else "沒有任何效果。")
	return "\n".join(lines)

## Short, big-print summary for small hand cards: one line per effect, e.g. "傷害 6" / "格擋 5".
## The full sentence (card_text) is shown when the card is selected.
static func card_summary(def: Dictionary, b = null, target = null) -> String:
	var en := lang == "en"
	if def.get("unplayable", false):
		return "Unplayable" if en else "無法打出"
	var out := []
	for eff in def.get("effects", []):
		var mode: String = eff.get("target", def.get("target", "enemy"))
		var s := ""
		match eff["op"]:
			"damage":
				var amt := int(eff["amount"])
				if b != null:
					amt = b.preview_attack(def, amt + int(eff.get("per_played", 0)) * int(b.turn_stats.get("played", 0)), target)
				s = ("DMG %d" if en else "傷害 %d") % amt
				if int(eff.get("hits", 1)) > 1:
					s += "×%d" % int(eff["hits"])
				if mode == "all":
					s = ("ALL " if en else "全體") + s
			"damage_glitch":
				var amt2 := int(eff["base"])
				if b != null:
					amt2 = b.preview_attack(def, int(eff["base"]) + int(b.glitch / float(eff["div"])), target)
				s = ("DMG %d+" if en else "傷害 %d+") % amt2
			"block":
				var bl := int(eff["amount"])
				if b != null:
					bl = b.preview_block(bl)
				s = ("Block %d" if en else "格擋 %d") % bl
			"glitch_to_block":
				s = "Block ?" if en else "格擋 ?"
			"draw":
				s = ("Draw %d" if en else "抽 %d 張") % int(eff["amount"])
			"energy":
				s = ("Energy +%d" if en else "能量 +%d") % int(eff["amount"])
			"glitch":
				s = ("Glitch %+d" if en else "崩壞 %+d") % int(eff["amount"])
			"status":
				if eff["status"] == "hold":
					s = "On Hold" if en else "保留對手"
				else:
					s = "%s %d" % [status_name(eff["status"]), int(eff["amount"])]
			"double_status":
				s = "%s ×2" % status_name(eff["status"])
			"strip_block":
				s = "Break Block" if en else "破除格擋"
			"device":
				s = "Install" if en else "設置裝置"
			"trigger_devices":
				s = "Run Devices" if en else "觸發裝置"
			"heal":
				s = ("Heal %d" if en else "回復 %d") % int(eff["amount"])
		if s != "" and not s in out:
			out.append(s)
	if def.has("bonus"):
		out.append("★" + t("bonus_tag"))
	return "\n".join(out.slice(0, 3))
