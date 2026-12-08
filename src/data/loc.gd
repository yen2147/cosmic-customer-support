extends RefCounted
## LocalizationSystem: UI strings, status glossary, and card text generated from effect data
## (so a card's description can never disagree with what it does).

static var lang: String = "zh"

const TIER_NAMES := [["正常", "Normal"], ["異常", "Anomalous"], ["扭曲", "Distorted"], ["臨界", "Critical"]]
const TIER_DESC := [
	["現實運作正常。被打中、巨人踩到客服中心、時間流逝都會讓崩壞上升。", "Reality is normal. Getting hit, stomps and time raise Glitch."],
	["異常（30+）：城市上空出現亂流，會把你吹偏。", "Anomalous (30+): turbulence starts pushing you around."],
	["扭曲（60+）：分數 ×1.5，但巨人走得更快。", "Distorted (60+): score ×1.5, but giants walk faster."],
	["臨界（90+）：分數 ×2。達到 100 觸發現實改寫，選一條新的物理法則！", "Critical (90+): score ×2. Hit 100 to Rewrite Reality!"],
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
	"victory": ["下班！", "SHIFT DONE!"],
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
	"haptics": ["震動回饋（Android）", "Vibration (Android)"],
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
	"keyboard_hint": ["鍵盤：WASD 飛行 · 空白鍵 衝刺 · Shift 鉤索 · Esc 暫停", "Keyboard: WASD fly · Space dash · Shift grapple · Esc pause"],
	"intent_held": ["保留中，跳過行動", "On Hold — skipping"],
	"overtime": ["加班時間！敵人越來越暴躁", "OVERTIME! Enemies grow furious"],
	"tear": ["現實撕裂！", "Reality tears!"],
	"bonus_tag": ["崩壞加成", "Glitch Bonus"],
	"exhaust_tag": ["歸檔", "Archive"],
	"device_tag": ["裝置", "Device"],
	"devices": ["辦公裝置", "Devices"],
	"rules": ["現行宇宙規則", "Active Rules"],
	"special": ["特殊來客", "Visitor"],
	"elite": ["VIP 加班", "VIP Shift"],
	"boss": ["部門魔王", "Dept. Boss"],
	"event": ["異常事件", "Incident"],
	"battle": ["一般值班", "Shift"],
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

static func tier_name(tier: int) -> String:
	return TIER_NAMES[tier][1] if lang == "en" else TIER_NAMES[tier][0]

static func tier_desc(tier: int) -> String:
	return TIER_DESC[tier][1] if lang == "en" else TIER_DESC[tier][0]
