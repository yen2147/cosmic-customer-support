extends RefCounted
## LocalizationSystem: UI strings, status glossary, and card text generated from effect data
## (so a card's description can never disagree with what it does).

static var lang: String = "zh"

const TIER_NAMES := [["安穩", "Calm"], ["亂流", "Turbulent"], ["深夢", "Deep"], ["清醒夢", "Lucid"]]
const TIER_DESC := [
	["夢境安穩。被打中、巨夢撞上燈塔、時間流逝都會讓夢境崩壞上升。", "The dream is calm. Hits, Lighthouse impacts and time raise Collapse."],
	["亂流（30+）：城市上空颳起夢之亂流，會把你吹偏。", "Turbulent (30+): dream winds start pushing you around."],
	["深夢（60+）：星光 ×1.5，但巨夢走得更快。", "Deep (60+): starlight ×1.5, but giants walk faster."],
	["清醒夢（90+）：星光 ×2。達到 100 就能改寫一條夢境法則！", "Lucid (90+): starlight ×2. Hit 100 to Rewrite the Dream!"],
]

const UI := {
	"title": ["夢境守望者", "DREAM WARDEN"],
	"subtitle": ["巨夢來襲", "NIGHTMARES RISING"],
	"new_run": ["開始守夜", "Begin the Night"],
	"continue": ["繼續守夜", "Continue the Night"],
	"settings": ["設定", "Settings"],
	"how_to": ["守夢人手冊", "Warden's Handbook"],
	"quit": ["離開", "Leave"],
	"end_turn": ["結束回合", "End Turn"],
	"energy": ["能量", "Energy"],
	"draw_pile": ["抽牌堆", "Draw"],
	"discard_pile": ["棄牌堆", "Discard"],
	"exhaust_pile": ["歸檔", "Archived"],
	"deck": ["牌組", "Deck"],
	"glitch": ["夢境崩壞", "DREAM COLLAPSE"],
	"rewrite_title": ["改寫夢境", "REWRITE THE DREAM"],
	"rewrite_sub": ["夢境崩壞到了極限。選一條新的夢境法則：", "The dream has collapsed. Choose a new law of the dream:"],
	"victory": ["天亮了！", "DAWN!"],
	"defeat": ["燈塔熄滅了……", "THE LIGHT WENT OUT..."],
	"choose_card": ["選擇一張卡加入牌組", "Choose a card to add"],
	"skip": ["跳過", "Skip"],
	"gold": ["月幣", "Moon Coins"],
	"proceed": ["繼續", "Continue"],
	"back": ["返回", "Back"],
	"shop": ["墨墨的夜市攤", "Momo's Night Stall"],
	"rest": ["燈塔小憩", "Lighthouse Rest"],
	"rest_heal": ["休息（回復夢光）", "Rest (recover Dream Light)"],
	"rest_upgrade": ["保養裝備", "Tune gear"],
	"remove_card": ["移除", "Remove"],
	"sold_out": ["已售完", "Sold out"],
	"volume_master": ["主音量", "Master"],
	"volume_music": ["音樂", "Music"],
	"volume_sfx": ["音效", "SFX"],
	"mute": ["靜音", "Mute"],
	"haptics": ["震動回饋（Android）", "Vibration (Android)"],
	"fullscreen": ["全螢幕", "Fullscreen"],
	"ui_scale": ["介面縮放", "UI Scale"],
	"language": ["語言 / Language", "Language / 語言"],
	"abandon": ["放棄這次守夜", "Abandon Run"],
	"resume": ["繼續", "Resume"],
	"paused": ["暫停中", "Paused"],
	"map_title": ["眠城", "Somnia"],
	"floor": ["夜", "Night"],
	"complaint": ["夢核", "Core"],
	"satisfied": ["已淨化", "Purified"],
	"tap_target": ["點選目標", "Tap a target"],
	"no_energy": ["能量不足", "Not enough energy"],
	"unplayable": ["無法使用", "Unplayable"],
	"choose_upgrade": ["選擇要升級的裝備", "Choose gear to upgrade"],
	"choose_remove": ["選擇要移除的項目", "Choose one to remove"],
	"cancel": ["取消", "Cancel"],
	"relic_get": ["獲得夢之信物", "Trinket Acquired"],
	"run_won": ["燈塔守住了！", "The Lighthouse Holds!"],
	"seed": ["種子", "Seed"],
	"stats": ["守夜紀錄", "Night Report"],
	"main_menu": ["回到主選單", "Main Menu"],
	"retry": ["再守一夜", "Another Night"],
	"keyboard_hint": ["鍵盤：WASD 飛行 · 空白鍵 衝刺 · Shift 月光絲 · Esc 暫停", "Keyboard: WASD fly · Space dash · Shift moonthread · Esc pause"],
	"intent_held": ["保留中", "On Hold"],
	"overtime": ["長夜模式", "Long Night"],
	"tear": ["夢境撕裂！", "The dream tears!"],
	"bonus_tag": ["崩壞加成", "Collapse Bonus"],
	"exhaust_tag": ["歸檔", "Archive"],
	"device_tag": ["星偶", "Puppet"],
	"devices": ["星偶", "Puppets"],
	"rules": ["現行夢境法則", "Active Laws"],
	"special": ["夢中來客", "Visitor"],
	"elite": ["星座巨獸", "Constellation Beast"],
	"boss": ["永夜之王", "King of Endless Night"],
	"event": ["夢中奇遇", "Dream Encounter"],
	"battle": ["巨夢來襲", "Nightmare Raid"],
	"treasure": ["流星墜落處", "Fallen Star"],
	"view_deck": ["查看", "View"],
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
