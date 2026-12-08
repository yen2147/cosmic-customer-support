extends RefCounted
## Daily missions (每日任務) and the Daily Challenge (每日挑戰). Pure functions over a meta dict,
## so they are deterministic per calendar date and easy to test.

const MISSIONS := {
	"cases": {"name": "結案 %d 位客戶", "name_en": "Close %d cases", "goal": 5, "xp": 40, "stat": "battles"},
	"complaints": {"name": "受理 %d 個訴求", "name_en": "Resolve %d complaints", "goal": 3, "xp": 50, "stat": "complaints"},
	"rewrites": {"name": "改寫現實 %d 次", "name_en": "Rewrite reality %d times", "goal": 2, "xp": 50, "stat": "rewrites"},
	"combo": {"name": "單回合連續處理 %d 張", "name_en": "Play %d cards in one turn", "goal": 5, "xp": 50, "stat": "max_chain", "max": true},
	"big_hit": {"name": "一擊造成 %d 以上傷害", "name_en": "Deal %d+ damage in one hit", "goal": 20, "xp": 50, "stat": "max_hit", "max": true},
	"elite": {"name": "打倒 %d 個精英", "name_en": "Defeat %d elite", "goal": 1, "xp": 60, "stat": "elites"},
	"damage": {"name": "累積造成 %d 傷害", "name_en": "Deal %d total damage", "goal": 400, "xp": 40, "stat": "damage"},
	"floor": {"name": "單次值班抵達第 %d 層", "name_en": "Reach floor %d in one shift", "goal": 8, "xp": 60, "stat": "floor", "max": true},
}

## Daily-challenge rule twists: one per day.
const TWISTS := {
	"glitchy": {"name": "現實不穩", "name_en": "Unstable Reality", "desc": "每場戰鬥開始崩壞 +40。", "desc_en": "Every battle starts with 40 Glitch.", "relic": "glitch_crystal"},
	"rich": {"name": "年終發放日", "name_en": "Bonus Day", "desc": "開局多 150 薪資，商店盡情買。", "desc_en": "Start with +150 Pay.", "gold": 150},
	"drink": {"name": "通宵加班", "name_en": "All-Nighter", "desc": "開局帶著提神飲料（每回合 +1 能量、-2 生命）。", "desc_en": "Start with the Energy Drink.", "relic": "energy_drink"},
	"combo": {"name": "連段日", "name_en": "Combo Day", "desc": "開局帶著連段徽章（連續處理提早觸發）。", "desc_en": "Start with the Combo Badge.", "relic": "combo_badge"},
}

static func today() -> String:
	return Time.get_date_string_from_system()

static func _hash(s: String) -> int:
	return absi(s.hash())

## Three missions for a date, same for everyone.
static func missions_for(date: String) -> Array:
	var ids := MISSIONS.keys()
	ids.sort()
	var h := _hash("missions:" + date)
	var out := []
	while out.size() < 3:
		var id: String = ids[h % ids.size()]
		if not id in out:
			out.append(id)
		h = _hash(str(h) + id)
	return out

## Make sure meta["daily"] is for today (resets progress at midnight).
static func ensure(meta: Dictionary, date: String = "") -> Dictionary:
	if date == "":
		date = today()
	var d: Dictionary = meta.get("daily", {})
	if d.get("date", "") != date:
		var ms := []
		for id in missions_for(date):
			ms.append({"id": id, "prog": 0, "claimed": false})
		d = {"date": date, "missions": ms, "challenge_best": 0, "challenge_won": false, "challenge_claimed": false}
		meta["daily"] = d
	return d

## Feed a stats dict (battle or run). Counters add up; "max" missions keep the best value.
static func add_progress(meta: Dictionary, stats: Dictionary) -> Array:
	var d := ensure(meta)
	var newly := []
	for m in d["missions"]:
		var info: Dictionary = MISSIONS[m["id"]]
		var v := int(stats.get(info["stat"], 0))
		if v <= 0:
			continue
		var before := int(m["prog"])
		if info.get("max", false):
			m["prog"] = maxi(before, v)
		else:
			m["prog"] = before + v
		if before < int(info["goal"]) and int(m["prog"]) >= int(info["goal"]):
			newly.append(m["id"])
	return newly

static func is_done(m: Dictionary) -> bool:
	return int(m["prog"]) >= int(MISSIONS[m["id"]]["goal"])

static func claim(meta: Dictionary, idx: int) -> int:
	var d := ensure(meta)
	var m: Dictionary = d["missions"][idx]
	if m["claimed"] or not is_done(m):
		return 0
	m["claimed"] = true
	var xp := int(MISSIONS[m["id"]]["xp"])
	meta["xp"] = int(meta.get("xp", 0)) + xp
	return xp

static func label(m: Dictionary, en: bool) -> String:
	var info: Dictionary = MISSIONS[m["id"]]
	return (info["name_en"] if en else info["name"]) % int(info["goal"])

## Daily challenge setup for a date: seed, specialty, twist.
static func challenge(date: String = "") -> Dictionary:
	if date == "":
		date = today()
	var h := _hash("challenge:" + date)
	var tracks := ["enforce", "negotiate", "exploit", "device"]
	var tw := TWISTS.keys()
	tw.sort()
	return {"date": date, "seed": h % 1000000000, "track": tracks[h % tracks.size()], "twist": tw[(h / 7) % tw.size()]}

const CHALLENGE_XP := 150
