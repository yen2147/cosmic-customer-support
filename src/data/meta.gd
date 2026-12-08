extends RefCounted
## Meta progression (守夢階級): every shift earns XP, even a failed one. Ranks unlock new options,
## so each run moves something forward. Pure data + functions (used by Game, RunState and tests).

## Total XP needed to reach rank index+1 (rank 1 = start).
const RANK_XP := [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500]

## What each rank unlocks. key = rank reached.
const UNLOCKS := {
	2: {"id": "device_track", "name": "流派：星偶師", "name_en": "Path: Star Puppeteer",
		"desc": "宣誓時可以選「星偶師」流派。", "desc_en": "Pick the Star Puppeteer path at the oath."},
	3: {"id": "rares", "name": "稀有信物解鎖", "name_en": "Rare Trinkets",
		"desc": "彗尾羽毛、失眠沙漏、長尾月絲、熬夜星茶加入獎勵池。", "desc_en": "Comet-Tail Feather, Sleepless Hourglass, Long Moonthread and Midnight Star Tea join the reward pool."},
	4: {"id": "bonus_gold", "name": "月光存款", "name_en": "Moonlight Savings",
		"desc": "每次守夜開始多 40 月幣。", "desc_en": "Start every run with +40 Moon Coins."},
	5: {"id": "four_choices", "name": "流星多一顆", "name_en": "One More Star",
		"desc": "每夜結束的獎勵多 1 個選項。", "desc_en": "Night rewards offer 1 more choice."},
	6: {"id": "overtime", "name": "長夜模式", "name_en": "Long Night Mode",
		"desc": "可選擇長夜：每夜淨化目標 +1，獲得經驗 ×1.5。", "desc_en": "Optional: +1 purify goal every night, XP ×1.5."},
	7: {"id": "mug_start", "name": "隨身星塵泉", "name_en": "Pocket Stardust Spring",
		"desc": "每次守夜開始就帶著星塵泉（星塵回復 ×2）。", "desc_en": "Start every run with the Stardust Spring."},
}

## Interview specialties: a starting perk + a level-2 tool that define the run from the first customer.
const TRACKS := {
	"enforce": {"name": "流星劍士", "name_en": "Meteor Blade", "perk": "stamp_ink", "tool": "blade", "icon": "t_blade", "rank": 1, "pressure": 1.27, "diff": 60,
		"pitch": "飛得越快斬得越重，衝高連斬倍率。", "pitch_en": "Fly faster, slash harder. Chase huge combos."},
	"negotiate": {"name": "搖籃歌者", "name_en": "Lullaby Singer", "perk": "zen_plant", "tool": "suit", "icon": "t_lullaby", "rank": 1, "pressure": 1.36, "diff": 20,
		"pitch": "搖籃曲讓巨夢走得慢，斗篷更耐打，穩穩拿滿星。", "pitch_en": "Lullabies slow the giants and your cloak takes less damage."},
	"exploit": {"name": "清醒夢者", "name_en": "Lucid Dreamer", "perk": "glitch_crystal", "tool": "rope", "icon": "t_lucid", "rank": 1, "pressure": 1.30, "diff": 80,
		"pitch": "夢境崩壞越深星光越多，親手改寫夢境法則。", "pitch_en": "Deeper Collapse, more starlight. Rewrite the dream yourself."},
	"device": {"name": "星偶師", "name_en": "Star Puppeteer", "perk": "auto_stamper", "tool": "tank", "icon": "t_puppet", "rank": 2, "pressure": 1.13, "diff": 40,
		"pitch": "小星偶會幫你斬夢核，星塵也更多。", "pitch_en": "Star puppets slash cores for you; more stardust."},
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
		["抵達第幾夜 ×8", "Nights ×8", int(run.get("floor", 0)) * 8],
		["淨化巨夢 ×1", "Giants purified ×1", int(s.get("served", 0))],
		["獲得星星 ×4", "Stars ×4", int(s.get("stars", 0)) * 4],
		["星座巨獸 ×20", "Constellation nights ×20", int(s.get("elites", 0)) * 20],
		["改寫夢境 ×8", "Rewrites ×8", int(s.get("rewrites", 0)) * 8],
	]
	if run.get("victory", false):
		rows.append(["守住燈塔", "Lighthouse held", 150])
	var total := 0
	for r in rows:
		total += int(r[2])
	if run.get("overtime", false):
		rows.append(["長夜加成 ×1.5", "Long Night ×1.5", total / 2])
	return rows

static func total(rows: Array) -> int:
	var t := 0
	for r in rows:
		t += int(r[2])
	return t
