extends RefCounted
## Card database. Every card is pure data: the battle engine interprets `effects`.
## Adding a card never requires touching battle code — only new effect ops do.
##
## Fields:
##   name / name_en, type (enforce|negotiate|exploit|device|junk), rarity
##   cost, target (enemy|all|self|none), effects: [ {op:...} ]
##   bonus: {tier:int, effects:[...]}  -> extra effects when Reality Glitch tier >= tier at play time
##   exhaust: bool, unplayable: bool, device: id (for device cards)
##   up: { field overrides when upgraded }
##   icon: pixel-art icon id, flavor / flavor_en

const TYPES := ["enforce", "negotiate", "exploit", "device"]

const CARDS := {
	# ---------------- STARTER ----------------
	"coffee_splash": {
		"name": "咖啡潑灑", "name_en": "Coffee Splash", "type": "enforce", "rarity": "starter",
		"cost": 1, "target": "enemy", "icon": "coffee",
		"effects": [{"op": "damage", "amount": 6}],
		"up": {"effects": [{"op": "damage", "amount": 9}]},
		"flavor": "本店咖啡溫度約為攝氏 92 度。", "flavor_en": "Served at a customer-unfriendly 92°C.",
	},
	"please_calm": {
		"name": "請冷靜", "name_en": "Please Calm Down", "type": "negotiate", "rarity": "starter",
		"cost": 1, "target": "self", "icon": "palm",
		"effects": [{"op": "block", "amount": 5}],
		"up": {"effects": [{"op": "block", "amount": 8}]},
		"flavor": "說出這句話的人，從來沒有讓任何人冷靜過。", "flavor_en": "Has never once calmed anyone down.",
	},
	"system_error": {
		"name": "系統錯誤", "name_en": "System Error", "type": "exploit", "rarity": "starter",
		"cost": 1, "target": "enemy", "icon": "error",
		"effects": [{"op": "damage", "amount": 4}, {"op": "glitch", "amount": 15}],
		"up": {"effects": [{"op": "damage", "amount": 6}, {"op": "glitch", "amount": 20}]},
		"flavor": "這不是 bug，這是現實的隱藏功能。", "flavor_en": "Not a bug. An undocumented feature of reality.",
	},
	"call_back": {
		"name": "我們會再通知您", "name_en": "We'll Get Back To You", "type": "negotiate", "rarity": "starter",
		"cost": 1, "target": "enemy", "icon": "phone",
		"effects": [{"op": "block", "amount": 4}, {"op": "status", "status": "weak", "amount": 1}],
		"up": {"effects": [{"op": "block", "amount": 6}, {"op": "status", "status": "weak", "amount": 2}]},
		"flavor": "預計回覆時間：宇宙熱寂之前。", "flavor_en": "Estimated reply: before the heat death of the universe.",
	},

	# ---------------- ENFORCE (強制結案流) ----------------
	"red_warning": {
		"name": "紅色警告", "name_en": "Red Warning", "type": "enforce", "rarity": "common",
		"cost": 1, "target": "enemy", "icon": "warning",
		"effects": [{"op": "damage", "amount": 7}, {"op": "status", "status": "vulnerable", "amount": 2}],
		"up": {"effects": [{"op": "damage", "amount": 9}, {"op": "status", "status": "vulnerable", "amount": 3}]},
		"flavor": "紅色代表緊急。也代表墨水快用完了。", "flavor_en": "Red means urgent. Also low ink.",
	},
	"approval_stamp": {
		"name": "主管核准章", "name_en": "Supervisor's Stamp", "type": "enforce", "rarity": "common",
		"cost": 2, "target": "enemy", "icon": "stamp",
		"effects": [{"op": "damage", "amount": 14}],
		"bonus": {"tier": 1, "effects": [{"op": "damage", "amount": 6}]},
		"up": {"effects": [{"op": "damage", "amount": 18}]},
		"flavor": "蓋下去的瞬間，一切都合法了。", "flavor_en": "Once stamped, it is legal. Probably.",
	},
	"force_close": {
		"name": "強制結案", "name_en": "Force Close", "type": "enforce", "rarity": "uncommon",
		"cost": 2, "target": "enemy", "icon": "folder",
		"effects": [{"op": "damage", "amount": 10, "execute_below": 0.4, "execute_mult": 3}],
		"up": {"effects": [{"op": "damage", "amount": 13, "execute_below": 0.4, "execute_mult": 3}]},
		"flavor": "本案已結。不接受申訴。", "flavor_en": "Case closed. Appeals not accepted.",
	},
	"overtime_rage": {
		"name": "加班怒氣", "name_en": "Overtime Fury", "type": "enforce", "rarity": "uncommon",
		"cost": 1, "target": "self", "icon": "fire", "exhaust": true,
		"effects": [{"op": "status", "status": "strength", "amount": 2, "target": "self"}],
		"up": {"effects": [{"op": "status", "status": "strength", "amount": 3, "target": "self"}]},
		"flavor": "第 14 個小時，你終於理解了暴力。", "flavor_en": "Hour fourteen. You finally understand violence.",
	},
	"stapler_barrage": {
		"name": "釘書機連射", "name_en": "Stapler Barrage", "type": "enforce", "rarity": "common",
		"cost": 1, "target": "enemy", "icon": "stapler",
		"effects": [{"op": "damage", "amount": 3, "hits": 3}],
		"up": {"effects": [{"op": "damage", "amount": 3, "hits": 4}]},
		"flavor": "喀。喀。喀。", "flavor_en": "Ka-chunk. Ka-chunk. Ka-chunk.",
	},
	"kpi_slam": {
		"name": "KPI 重擊", "name_en": "KPI Slam", "type": "enforce", "rarity": "rare",
		"cost": 3, "target": "all", "icon": "chart",
		"effects": [{"op": "damage", "amount": 12, "target": "all", "per_played": 3}],
		"up": {"effects": [{"op": "damage", "amount": 16, "target": "all", "per_played": 3}]},
		"flavor": "王主任：「數字會說話。現在它在尖叫。」", "flavor_en": "Director Wang: \"The numbers speak. Now they scream.\"",
	},

	# ---------------- NEGOTIATE (法律漏洞流) ----------------
	"transfer_supervisor": {
		"name": "轉接主管", "name_en": "Transferring You", "type": "negotiate", "rarity": "common",
		"cost": 1, "target": "enemy", "icon": "transfer", "exhaust": true,
		"effects": [{"op": "status", "status": "hold", "amount": 1}],
		"up": {"cost": 0},
		"flavor": "請稍候，您的來電對我們非常重要。", "flavor_en": "Your call is very important to us.",
	},
	"not_in_contract": {
		"name": "這不在合約內", "name_en": "Not In The Contract", "type": "negotiate", "rarity": "common",
		"cost": 1, "target": "self", "icon": "contract",
		"effects": [{"op": "block", "amount": 6}, {"op": "status", "status": "counter", "amount": 5, "target": "self"}],
		"up": {"effects": [{"op": "block", "amount": 8}, {"op": "status", "status": "counter", "amount": 7, "target": "self"}]},
		"flavor": "第 47 條第 3 項，字體大小 2pt。", "flavor_en": "Clause 47(3), printed in 2pt font.",
	},
	"fine_print": {
		"name": "附加條款", "name_en": "Fine Print", "type": "negotiate", "rarity": "common",
		"cost": 0, "target": "enemy", "icon": "scroll",
		"effects": [{"op": "status", "status": "weak", "amount": 1}, {"op": "status", "status": "paperwork", "amount": 4}],
		"up": {"effects": [{"op": "status", "status": "weak", "amount": 2}, {"op": "status", "status": "paperwork", "amount": 6}]},
		"flavor": "閱讀本條款即代表您同意閱讀本條款。", "flavor_en": "By reading this, you agree to have read this.",
	},
	"lawyer_consult": {
		"name": "喵律師諮詢", "name_en": "Ask Attorney Meow", "type": "negotiate", "rarity": "uncommon",
		"cost": 2, "target": "all", "icon": "cat",
		"effects": [{"op": "status", "status": "weak", "amount": 2, "target": "all"}, {"op": "block", "amount": 11}],
		"up": {"effects": [{"op": "status", "status": "weak", "amount": 3, "target": "all"}, {"op": "block", "amount": 14}]},
		"flavor": "諮詢費：三條小魚乾。不接受刷卡。", "flavor_en": "Fee: three dried sardines. No cards.",
	},
	"class_action": {
		"name": "集體訴訟", "name_en": "Class Action", "type": "negotiate", "rarity": "rare",
		"cost": 2, "target": "all", "icon": "gavel", "exhaust": true,
		"effects": [{"op": "status", "status": "paperwork", "amount": 4, "target": "all"}, {"op": "double_status", "status": "paperwork", "target": "all"}],
		"up": {"effects": [{"op": "status", "status": "paperwork", "amount": 7, "target": "all"}, {"op": "double_status", "status": "paperwork", "target": "all"}]},
		"flavor": "原告：所有人。被告：也是所有人。", "flavor_en": "Plaintiff: everyone. Defendant: also everyone.",
	},
	"please_hold": {
		"name": "請稍候", "name_en": "Please Hold", "type": "negotiate", "rarity": "uncommon",
		"cost": 1, "target": "self", "icon": "clock",
		"effects": [{"op": "block", "amount": 8}, {"op": "draw", "amount": 1}],
		"up": {"effects": [{"op": "block", "amount": 11}, {"op": "draw", "amount": 1}]},
		"flavor": "等候音樂：一首永不結束的爵士樂。", "flavor_en": "Hold music: a jazz loop with no ending.",
	},

	# ---------------- EXPLOIT (現實崩壞流) ----------------
	"permission_denied": {
		"name": "權限不足", "name_en": "Permission Denied", "type": "exploit", "rarity": "common",
		"cost": 1, "target": "enemy", "icon": "lock",
		"effects": [{"op": "damage", "amount": 6}, {"op": "glitch", "amount": 10}],
		"bonus": {"tier": 1, "effects": [{"op": "damage", "amount": 6}]},
		"up": {"effects": [{"op": "damage", "amount": 8}, {"op": "glitch", "amount": 10}]},
		"flavor": "連現實都沒有權限讀取這個檔案。", "flavor_en": "Even reality lacks read access to this file.",
	},
	"reboot": {
		"name": "重新開機", "name_en": "Reboot", "type": "exploit", "rarity": "uncommon",
		"cost": 1, "target": "self", "icon": "power",
		"effects": [{"op": "glitch", "amount": -30}, {"op": "draw", "amount": 2}, {"op": "energy", "amount": 1}],
		"up": {"effects": [{"op": "glitch", "amount": -30}, {"op": "draw", "amount": 3}, {"op": "energy", "amount": 1}]},
		"flavor": "您有試過關機再開機嗎？", "flavor_en": "Have you tried turning reality off and on again?",
	},
	"error_404": {
		"name": "未知錯誤 404", "name_en": "Error 404", "type": "exploit", "rarity": "uncommon",
		"cost": 1, "target": "enemy", "icon": "e404",
		"effects": [{"op": "damage_glitch", "base": 5, "div": 3}],
		"up": {"effects": [{"op": "damage_glitch", "base": 6, "div": 2}]},
		"flavor": "找不到您要的現實。", "flavor_en": "The reality you requested could not be found.",
	},
	"memory_leak": {
		"name": "記憶體洩漏", "name_en": "Memory Leak", "type": "exploit", "rarity": "common",
		"cost": 0, "target": "self", "icon": "drip", "exhaust": true,
		"effects": [{"op": "glitch", "amount": 10}, {"op": "draw", "amount": 1}],
		"up": {"effects": [{"op": "glitch", "amount": 15}, {"op": "draw", "amount": 2}]},
		"flavor": "宇宙的記憶體正在一滴一滴流失。", "flavor_en": "The universe is leaking, one byte at a time.",
	},
	"blue_screen": {
		"name": "藍色畫面", "name_en": "Blue Screen", "type": "exploit", "rarity": "rare",
		"cost": 2, "target": "all", "icon": "bsod", "exhaust": true,
		"effects": [{"op": "glitch", "amount": 30}, {"op": "strip_block", "target": "all"}, {"op": "status", "status": "vulnerable", "amount": 2, "target": "all"}],
		"up": {"cost": 1},
		"flavor": "現實遇到問題，需要重新啟動。:(", "flavor_en": "Reality ran into a problem and needs to restart. :(",
	},
	"glitch_harvest": {
		"name": "漏洞回收", "name_en": "Bug Bounty", "type": "exploit", "rarity": "uncommon",
		"cost": 0, "target": "self", "icon": "coin",
		"effects": [{"op": "glitch_to_block", "div": 2}],
		"bonus": {"tier": 3, "effects": [{"op": "energy", "amount": 2}]},
		"up": {"effects": [{"op": "glitch_to_block", "div": 2}, {"op": "draw", "amount": 1}]},
		"flavor": "回報漏洞，領取獎金。獎金也是漏洞。", "flavor_en": "Report a bug, earn a bounty. The bounty is also a bug.",
	},

	# ---------------- DEVICE (自動化摸魚流) ----------------
	"vending_machine": {
		"name": "自動販賣機", "name_en": "Vending Machine", "type": "device", "rarity": "common",
		"cost": 1, "target": "self", "icon": "vending", "device": "vending_machine",
		"effects": [{"op": "device", "id": "vending_machine"}],
		"up": {"cost": 0},
		"flavor": "投幣後，它會考慮是否給你東西。", "flavor_en": "Insert coin. It will consider your request.",
	},
	"copier": {
		"name": "影印機", "name_en": "Photocopier", "type": "device", "rarity": "uncommon",
		"cost": 2, "target": "self", "icon": "copier", "device": "copier",
		"effects": [{"op": "device", "id": "copier"}],
		"up": {"cost": 1},
		"flavor": "小印的遠房表親。不太會說話。", "flavor_en": "Lil' Print's distant cousin. Not a talker.",
	},
	"ergonomic_chair": {
		"name": "人體工學椅", "name_en": "Ergonomic Chair", "type": "device", "rarity": "common",
		"cost": 1, "target": "self", "icon": "chair", "device": "ergonomic_chair",
		"effects": [{"op": "device", "id": "ergonomic_chair"}, {"op": "block", "amount": 3}],
		"up": {"effects": [{"op": "device", "id": "ergonomic_chair", "up": true}, {"op": "block", "amount": 3}]},
		"flavor": "坐上去的瞬間，你的脊椎原諒了你。", "flavor_en": "Your spine forgives you. Briefly.",
	},
	"projector": {
		"name": "會議室投影機", "name_en": "Meeting Projector", "type": "device", "rarity": "uncommon",
		"cost": 2, "target": "self", "icon": "projector", "device": "projector",
		"effects": [{"op": "device", "id": "projector"}],
		"up": {"effects": [{"op": "device", "id": "projector", "up": true}]},
		"flavor": "投影片第 1 頁，共 9999 頁。", "flavor_en": "Slide 1 of 9,999.",
	},
	"reminder_bot": {
		"name": "提醒機器人", "name_en": "Reminder Bot", "type": "device", "rarity": "common",
		"cost": 1, "target": "self", "icon": "robot", "device": "reminder_bot",
		"effects": [{"op": "device", "id": "reminder_bot"}],
		"up": {"effects": [{"op": "device", "id": "reminder_bot", "up": true}]},
		"flavor": "「溫馨提醒：您有 3 份逾期公文。」每分鐘一次。", "flavor_en": "\"Friendly reminder: 3 overdue forms.\" Every minute.",
	},
	"macro_script": {
		"name": "巨集腳本", "name_en": "Macro Script", "type": "device", "rarity": "rare",
		"cost": 1, "target": "self", "icon": "macro",
		"effects": [{"op": "trigger_devices"}, {"op": "draw", "amount": 1}],
		"up": {"cost": 0},
		"flavor": "你寫了三週的腳本，省下了十秒。", "flavor_en": "Three weeks of scripting. Ten seconds saved.",
	},

	"deadline": {
		"name": "最後期限", "name_en": "Deadline", "type": "enforce", "rarity": "common",
		"cost": 0, "target": "enemy", "icon": "hourglass",
		"effects": [{"op": "damage", "amount": 4}],
		"bonus": {"tier": 1, "effects": [{"op": "damage", "amount": 4}]},
		"up": {"effects": [{"op": "damage", "amount": 6}]},
		"flavor": "期限是昨天。在時間管理部，這是字面意思。", "flavor_en": "It was due yesterday. Here, literally.",
	},
	"time_clock": {
		"name": "打卡鐘", "name_en": "Time Clock", "type": "device", "rarity": "common",
		"cost": 1, "target": "self", "icon": "timeclock", "device": "time_clock",
		"effects": [{"op": "device", "id": "time_clock"}, {"op": "glitch", "amount": 5}],
		"up": {"effects": [{"op": "device", "id": "time_clock", "up": true}, {"op": "glitch", "amount": 5}]},
		"flavor": "它打卡的時間，比你上班的時間還早。", "flavor_en": "It clocks in before time itself does.",
	},

	# ---------------- JUNK (enemy-generated) ----------------
	"spam_mail": {
		"name": "垃圾郵件", "name_en": "Spam Mail", "type": "junk", "rarity": "junk",
		"cost": 1, "target": "self", "icon": "mail", "exhaust": true,
		"effects": [],
		"flavor": "恭喜您獲得宇宙彩券頭獎！", "flavor_en": "Congratulations, you won the cosmic lottery!",
	},
	"shredded_doc": {
		"name": "碎紙片", "name_en": "Shredded Memo", "type": "junk", "rarity": "junk",
		"cost": 0, "target": "self", "icon": "shred", "unplayable": true, "ethereal": true,
		"effects": [],
		"flavor": "曾經是很重要的文件。", "flavor_en": "It used to be important.",
	},
}

## Device definitions (summoned by cards). trigger: turn_start | turn_end. every: N turns.
const DEVICES := {
	"vending_machine": {"name": "自動販賣機", "name_en": "Vending Machine", "icon": "vending", "trigger": "turn_start", "every": 2,
		"effects": [{"op": "energy", "amount": 1}], "up_effects": [{"op": "energy", "amount": 1}]},
	"copier": {"name": "影印機", "name_en": "Photocopier", "icon": "copier", "trigger": "turn_start", "every": 1,
		"effects": [{"op": "draw", "amount": 1}], "up_effects": [{"op": "draw", "amount": 1}]},
	"ergonomic_chair": {"name": "人體工學椅", "name_en": "Ergonomic Chair", "icon": "chair", "trigger": "turn_end", "every": 1,
		"effects": [{"op": "block", "amount": 5}], "up_effects": [{"op": "block", "amount": 7}]},
	"projector": {"name": "會議室投影機", "name_en": "Meeting Projector", "icon": "projector", "trigger": "turn_end", "every": 1,
		"effects": [{"op": "damage", "amount": 5, "target": "all"}], "up_effects": [{"op": "damage", "amount": 7, "target": "all"}]},
	"reminder_bot": {"name": "提醒機器人", "name_en": "Reminder Bot", "icon": "robot", "trigger": "turn_start", "every": 1,
		"effects": [{"op": "status", "status": "paperwork", "amount": 2, "target": "random"}],
		"up_effects": [{"op": "status", "status": "paperwork", "amount": 3, "target": "random"}]},
	"time_clock": {"name": "打卡鐘", "name_en": "Time Clock", "icon": "timeclock", "trigger": "turn_end", "every": 1,
		"effects": [{"op": "glitch", "amount": 6}], "up_effects": [{"op": "glitch", "amount": 9}]},
}

const STARTER_DECK := [
	"coffee_splash", "coffee_splash", "coffee_splash", "coffee_splash",
	"please_calm", "please_calm", "please_calm", "please_calm",
	"system_error", "call_back",
]

static func has(id: String) -> bool:
	return CARDS.has(id)

## Returns the resolved definition (upgrade overrides merged). Always a fresh copy.
static func get_def(id: String, upgraded: bool = false) -> Dictionary:
	if not CARDS.has(id):
		push_error("Unknown card id: %s" % id)
		return {}
	var base: Dictionary = CARDS[id].duplicate(true)
	base["id"] = id
	base["upgraded"] = upgraded
	if upgraded and base.has("up"):
		var up: Dictionary = base["up"]
		for k in up.keys():
			base[k] = up[k]
	base.erase("up")
	return base

static func reward_pool(rarity: String) -> Array:
	var out := []
	for id in CARDS.keys():
		var r: String = CARDS[id]["rarity"]
		if r == rarity:
			out.append(id)
	out.sort()
	return out

static func all_collectible() -> Array:
	var out := []
	for id in CARDS.keys():
		var r: String = CARDS[id]["rarity"]
		if r in ["common", "uncommon", "rare"]:
			out.append(id)
	out.sort()
	return out

static func price(rarity: String) -> int:
	match rarity:
		"common": return 50
		"uncommon": return 75
		"rare": return 140
	return 40
