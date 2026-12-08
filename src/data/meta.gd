extends RefCounted
## Meta progression (職級): every shift earns XP, even a failed one. Ranks unlock new options,
## so each run moves something forward. Pure data + functions (used by Game, RunState and tests).

## Total XP needed to reach rank index+1 (rank 1 = start).
const RANK_XP := [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500]

## What each rank unlocks. key = rank reached.
const UNLOCKS := {
	2: {"id": "device_track", "name": "專長：自動化", "name_en": "Specialty: Automation",
		"desc": "入職面談可以選「自動化」流派。", "desc_en": "Pick the Automation specialty at the interview."},
	3: {"id": "rares", "name": "稀有小物解鎖", "name_en": "Rare Perks",
		"desc": "加速檔案夾、超頻晶片、加開窗口、提神飲料加入獎勵池。", "desc_en": "Speed Folder, Overclock Chip, Extra Window and Energy Drink join the reward pool."},
	4: {"id": "bonus_gold", "name": "年終獎金", "name_en": "Year-End Bonus",
		"desc": "每次值班開始多 40 薪資。", "desc_en": "Start every run with +40 Pay."},
	5: {"id": "four_choices", "name": "人事加開名額", "name_en": "Extra Headcount",
		"desc": "每班結束的獎勵多 1 個選項。", "desc_en": "Shift rewards offer 1 more choice."},
	6: {"id": "overtime", "name": "加班模式", "name_en": "Overtime Mode",
		"desc": "可選擇加班：每班業績目標 +1，獲得經驗 ×1.5。", "desc_en": "Optional: +1 quota every shift, XP ×1.5."},
	7: {"id": "mug_start", "name": "專屬咖啡機", "name_en": "Personal Coffee Machine",
		"desc": "每次值班開始就帶著咖啡機（咖啡回復 ×2）。", "desc_en": "Start every run with the Coffee Machine."},
}

## Interview specialties: a starting perk + a level-2 tool that define the run from the first customer.
const TRACKS := {
	"enforce": {"name": "快刀處理", "name_en": "Speed Cutter", "perk": "stamp_ink", "tool": "blade", "icon": "stamp", "rank": 1, "pressure": 1.48, "diff": 60,
		"pitch": "飛得越快砍得越重，衝高連段倍率。", "pitch_en": "Fly faster, cut harder. Chase huge combos."},
	"negotiate": {"name": "溫柔安撫", "name_en": "Gentle Soother", "perk": "zen_plant", "tool": "suit", "icon": "palm", "rank": 1, "pressure": 1.52, "diff": 20,
		"pitch": "巨人走得慢、你更耐打，穩穩拿滿星。", "pitch_en": "Giants walk slower and you take less damage."},
	"exploit": {"name": "系統漏洞", "name_en": "Exploit", "perk": "glitch_crystal", "tool": "rope", "icon": "e404", "rank": 1, "pressure": 1.75, "diff": 80,
		"pitch": "崩壞越高分數越高，改寫物理法則。", "pitch_en": "Higher Glitch, higher score. Rewrite physics."},
	"device": {"name": "自動化", "name_en": "Automation", "perk": "auto_stamper", "tool": "tank", "icon": "vending", "rank": 2, "pressure": 1.46, "diff": 40,
		"pitch": "讓機器幫你砍弱點，咖啡也更多。", "pitch_en": "Machines cut weak points for you; more coffee."},
}

## Giant pressure for a specialty ("" = no specialty, e.g. daily challenge).
static func pressure(track: String) -> float:
	return float(TRACKS[track].get("pressure", 1.0)) if TRACKS.has(track) else 1.0

## Specialties sorted easiest first.
static func tracks_by_difficulty() -> Array:
	var ids := TRACKS.keys()
	ids.sort_custom(func(a, b): return int(TRACKS[a]["diff"]) < int(TRACKS[b]["diff"]))
	return ids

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
		["服務客戶 ×1", "Customers ×1", int(s.get("served", 0))],
		["獲得星星 ×4", "Stars ×4", int(s.get("stars", 0)) * 4],
		["VIP 場 ×20", "Elite shifts ×20", int(s.get("elites", 0)) * 20],
		["現實改寫 ×8", "Rewrites ×8", int(s.get("rewrites", 0)) * 8],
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
