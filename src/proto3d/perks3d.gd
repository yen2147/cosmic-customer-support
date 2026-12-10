extends RefCounted
## Roguelite "dream sigils" for the 3D game: after each cleared wave pick 1 of 3.
## Each sigil changes how you play; most stack up to a few levels.

const LIST := {
	"blade": {"name": "鋒利夢刃", "desc": "斬擊傷害 +25%", "max": 3, "col": Color(1.0, 0.55, 0.45)},
	"perfect": {"name": "完美之眼", "desc": "完美斬擊的金圈加大 1.5 公尺", "max": 3, "col": Color(0.45, 1.0, 0.55)},
	"focus": {"name": "凝滯時光", "desc": "子彈時間延長 40%", "max": 2, "col": Color(0.55, 0.75, 1.0)},
	"near": {"name": "擦身之息", "desc": "擦身而過時回復 6 夢光", "max": 3, "col": Color(0.6, 1.0, 1.0)},
	"vamp": {"name": "淨化之恩", "desc": "每淨化一隻巨夢回復 12 夢光", "max": 3, "col": Color(1.0, 0.5, 0.7)},
	"gas": {"name": "星塵循環", "desc": "星塵消耗 -20%、回復 +40%", "max": 2, "col": Color(0.5, 0.9, 1.0)},
	"swift": {"name": "疾風", "desc": "最高飛行速度 +8%", "max": 2, "col": Color(0.8, 1.0, 0.6)},
	"ankle": {"name": "斷踝者", "desc": "砍腳踝的判定加大，巨夢多跪 1.2 秒", "max": 2, "col": Color(0.6, 0.9, 1.0)},
	"dash": {"name": "影步", "desc": "閃避冷卻 -30%", "max": 2, "col": Color(0.75, 0.65, 1.0)},
	"shock": {"name": "震魂斬", "desc": "完美斬擊讓 25 公尺內其他巨夢暈眩 1.5 秒", "max": 1, "col": Color(1.0, 0.85, 0.35)},
	"tower": {"name": "燈塔結界", "desc": "夢燈塔受到的傷害 -30%", "max": 2, "col": Color(1.0, 0.9, 0.55)},
	"combo": {"name": "連斬狂熱", "desc": "連斬 5 以上時，傷害 +40%", "max": 2, "col": Color(1.0, 0.6, 0.3)},
	"magnet": {"name": "夢核引力", "desc": "瞄準夢核的吸附範圍 +50%", "max": 2, "col": Color(1.0, 0.8, 0.4)},
	"tough": {"name": "夢光強化", "desc": "夢光上限 +25，並立刻回滿", "max": 2, "col": Color(1.0, 0.45, 0.55)},
}

## Up to n different sigils that are not maxed yet.
static func roll(owned: Dictionary, n: int, rng: RandomNumberGenerator) -> Array:
	var pool := []
	for id in LIST.keys():
		if int(owned.get(id, 0)) < int(LIST[id]["max"]):
			pool.append(id)
	var out := []
	while out.size() < n and not pool.is_empty():
		var i := rng.randi() % pool.size()
		out.append(pool[i])
		pool.remove_at(i)
	return out
