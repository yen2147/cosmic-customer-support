extends RefCounted
## Meta progression (職級): every shift earns XP, even a failed one. Ranks unlock new options,
## so each run moves something forward. Pure data + functions (used by Game, RunState and tests).

## Total XP needed to reach rank index+1 (rank 1 = start).
const RANK_XP := [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500]

## What each rank unlocks. key = rank reached.
const UNLOCKS := {
	2: {"id": "device_track", "name": "專長：辦公裝置", "name_en": "Specialty: Devices",
		"desc": "入職面談可以選「辦公裝置」流派。", "desc_en": "Pick the Devices specialty at the interview."},
	3: {"id": "rares", "name": "稀有卡解鎖", "name_en": "Rare Cards",
		"desc": "KPI 重擊、集體訴訟、藍色畫面、巨集腳本加入獎勵卡池。", "desc_en": "KPI Slam, Class Action, Blue Screen and Macro Script join the reward pool."},
	4: {"id": "bonus_gold", "name": "年終獎金", "name_en": "Year-End Bonus",
		"desc": "每次值班開始多 40 薪資。", "desc_en": "Start every shift with +40 Pay."},
	5: {"id": "four_choices", "name": "人事加開名額", "name_en": "Extra Headcount",
		"desc": "戰鬥後的選卡變成 4 選 1。", "desc_en": "Card rewards offer 4 choices."},
	6: {"id": "overtime", "name": "加班模式", "name_en": "Overtime Mode",
		"desc": "可選擇加班：敵人生命 +20%，獲得經驗 ×1.5。", "desc_en": "Optional: enemies +20% HP, XP ×1.5."},
	7: {"id": "mug_start", "name": "專屬馬克杯", "name_en": "Personal Mug",
		"desc": "每次值班開始就帶著員工馬克杯（第一回合 +1 能量）。", "desc_en": "Start every shift with the Staff Mug."},
}

const LOCKED_RARES := ["kpi_slam", "class_action", "blue_screen", "macro_script"]

## Interview specialties: signature card + relic that define the run from turn one.
const TRACKS := {
	"enforce": {"name": "強制執行", "name_en": "Enforce", "card": "red_warning", "relic": "stamp_pad", "icon": "stamp", "rank": 1,
		"pitch": "高傷害爆發，一回合打爆客戶。", "pitch_en": "Big burst damage. End cases fast."},
	"negotiate": {"name": "協商談判", "name_en": "Negotiate", "card": "not_in_contract", "relic": "legal_pad", "icon": "contract", "rank": 1,
		"pitch": "格擋、反訴、讓客戶暫停，慢慢磨。", "pitch_en": "Block, countersue, put them On Hold."},
	"exploit": {"name": "系統漏洞", "name_en": "Exploit", "card": "error_404", "relic": "glitch_crystal", "icon": "e404", "rank": 1,
		"pitch": "把現實搞壞，崩壞越高越強，改寫宇宙規則。", "pitch_en": "Break reality. Stronger as Glitch rises."},
	"device": {"name": "辦公裝置", "name_en": "Devices", "card": "projector", "relic": "union_card", "icon": "projector", "rank": 2,
		"pitch": "擺放自動運作的裝置，越拖越強。", "pitch_en": "Install devices that work for you."},
}

static func rank_for(xp: int) -> int:
	var r := 1
	for i in RANK_XP.size():
		if xp >= int(RANK_XP[i]):
			r = i + 1
	return r

static func has(rank: int, unlock_id: String) -> bool:
	for k in UNLOCKS.keys():
		if UNLOCKS[k]["id"] == unlock_id:
			return rank >= int(k)
	return false

static func next_unlock(rank: int) -> Dictionary:
	var keys := UNLOCKS.keys()
	keys.sort()
	for k in keys:
		if int(k) > rank:
			var u: Dictionary = UNLOCKS[k].duplicate()
			u["rank"] = int(k)
			return u
	return {}

static func xp_to_next(xp: int) -> Array:
	## [xp into current rank, xp span of current rank] (span 0 = max rank)
	var r := rank_for(xp)
	if r >= RANK_XP.size():
		return [0, 0]
	var lo := int(RANK_XP[r - 1])
	var hi := int(RANK_XP[r])
	return [xp - lo, hi - lo]

## XP breakdown for a finished run: [[label_zh, label_en, xp], ...]
static func run_xp(run: Dictionary) -> Array:
	var s: Dictionary = run.get("stats", {})
	var rows := [
		["抵達樓層 ×8", "Floors ×8", int(run.get("floor", 0)) * 8],
		["結案 ×5", "Cases ×5", int(s.get("battles", 0)) * 5],
		["精英案件 ×25", "Elites ×25", int(s.get("elites", 0)) * 25],
		["受理訴求 ×6", "Complaints ×6", int(s.get("complaints", 0)) * 6],
		["現實重寫 ×10", "Rewrites ×10", int(s.get("rewrites", 0)) * 10],
	]
	if run.get("victory", false):
		rows.append(["部門通關", "Department cleared", 150])
	var total := 0
	for r in rows:
		total += int(r[2])
	if run.get("overtime", false):
		rows.append(["加班加給 ×1.5", "Overtime ×1.5", total / 2])
	return rows

static func total(rows: Array) -> int:
	var t := 0
	for r in rows:
		t += int(r[2])
	return t
