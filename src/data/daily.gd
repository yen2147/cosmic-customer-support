extends RefCounted
## Daily missions (每日任務) and the Daily Challenge (每日挑戰). Pure functions over a meta dict,
## so they are deterministic per calendar date and easy to test.

const MISSIONS := {
	"served": {"name": "淨化 %d 隻巨夢", "name_en": "Purify %d giants", "goal": 40, "xp": 40, "stat": "served"},
	"stars": {"name": "累積 %d 顆星", "name_en": "Earn %d stars", "goal": 8, "xp": 50, "stat": "stars"},
	"three_star": {"name": "拿到 %d 次三星", "name_en": "Get 3 stars %d times", "goal": 2, "xp": 50, "stat": "three_stars"},
	"rewrites": {"name": "改寫夢境 %d 次", "name_en": "Rewrite the dream %d times", "goal": 2, "xp": 50, "stat": "rewrites"},
	"combo": {"name": "連斬達到 %d", "name_en": "Reach a %d combo", "goal": 15, "xp": 50, "stat": "max_combo", "max": true},
	"big_serve": {"name": "單一巨夢拿到 %d 星光", "name_en": "Score %d on one giant", "goal": 300, "xp": 50, "stat": "best_customer", "max": true},
	"elite": {"name": "完成 %d 場星座巨獸", "name_en": "Clear %d constellation night", "goal": 1, "xp": 60, "stat": "elites"},
	"score": {"name": "累積 %d 星光", "name_en": "Earn %d total starlight", "goal": 10000, "xp": 40, "stat": "score"},
	"floor": {"name": "單次守夜撐到第 %d 夜", "name_en": "Reach night %d in one run", "goal": 8, "xp": 60, "stat": "floor", "max": true},
}

## Daily-challenge rule twists: one per day.
const TWISTS := {
	"glitchy": {"name": "清醒之夜", "name_en": "Lucid Night", "desc": "開局帶著清醒水晶（每夜崩壞從 40 開始）。", "desc_en": "Start with the Lucid Crystal.", "perk": "glitch_crystal"},
	"rich": {"name": "月光雨", "name_en": "Moon Rain", "desc": "開局多 150 月幣，夜市盡情買。", "desc_en": "Start with +150 Moon Coins.", "gold": 150},
	"drink": {"name": "不眠夜", "name_en": "Sleepless Night", "desc": "開局帶著熬夜星茶（星塵消耗更少，每夜 -4 夢光）。", "desc_en": "Start with Midnight Star Tea.", "perk": "energy_drink"},
	"combo": {"name": "連星之夜", "name_en": "Binary Night", "desc": "開局帶著連星徽章（連斬倍率成長更快）。", "desc_en": "Start with the Binary Star Badge.", "perk": "combo_badge"},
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
	var stale := false
	for m in d.get("missions", []):
		if not MISSIONS.has(m.get("id", "")):
			stale = true   # saved by an older version with different missions
	if d.get("date", "") != date or stale:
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
