extends RefCounted
## 夢境守望者 · 巨夢來襲 — data for the flight-action loop.
## Nightmares have crawled out of the sleeping city of 眠城 and swollen into GIANTS marching on the
## Dream Lighthouse. You fly over the city in any direction and slash through their glowing
## nightmare cores (weak points) fast enough to purify them.

## Gear = what tool upgrades level up. Values per level [L1, L2, L3].
const TOOLS := {
	"blade": {"name": "星光刃", "name_en": "Starlight Blade", "icon": "stamp", "color": "d9434f",
		"slash": [520.0, 455.0, 390.0],
		"desc": "飛過夢核時，速度要超過門檻才斬得開。升級：速度門檻降低（520→455→390）。",
		"desc_en": "Fly through a nightmare core faster than this to slash it. Upgrades lower it (520→455→390)."},
	"rope": {"name": "月光絲", "name_en": "Moonthread", "icon": "i_cord", "color": "3f8fd8",
		"range": [430.0, 510.0, 590.0], "pull": [2300.0, 2600.0, 2900.0],
		"desc": "月光絲（鉤索）的射程與拉力。升級：勾得更遠、繞得更快。", "desc_en": "Moonthread (grapple) range and pull. Upgrades: longer reach, faster orbits."},
	"tank": {"name": "星塵瓶", "name_en": "Stardust Vial", "icon": "coffee", "color": "a9734a",
		"cap": [100.0, 135.0, 170.0], "regen": [24.0, 30.0, 37.0],
		"desc": "衝刺和月光絲會消耗星塵。升級：容量更大、回復更快。", "desc_en": "Dashing and the Moonthread burn stardust. Upgrades: bigger vial, faster refill."},
	"suit": {"name": "夢織斗篷", "name_en": "Dreamweave Cloak", "icon": "r_shield", "color": "5bd16b",
		"armor": [1.0, 0.8, 0.6],
		"desc": "被巨夢打中時失去的夢光。升級：受到的傷害 -20%／-40%。", "desc_en": "Dream Light lost when a giant hits you. Upgrades: -20% / -40%."},
}
const TOOL_ORDER := ["blade", "rope", "tank", "suit"]

## Body spots for weak points, as (x, y) fractions of the giant's height: x from the centre line,
## y measured UP from the feet.
const SPOTS := [Vector2(0.0, 0.86), Vector2(-0.24, 0.7), Vector2(0.24, 0.7), Vector2(0.0, 0.58),
	Vector2(0.0, 0.42), Vector2(-0.36, 0.46), Vector2(0.36, 0.46), Vector2(-0.16, 0.2), Vector2(0.16, 0.2)]
## (legacy) Grapple anchors on every giant.
const GIANT_ANCHORS := [Vector2(0.0, 1.02), Vector2(-0.34, 0.8), Vector2(0.34, 0.8)]
## (legacy) icon ids stored on weak points; cores are drawn as stars now.
const TICKET_ICONS := ["stamp", "contract", "coffee", "palm", "phone", "power"]

## Giants (巨夢). h = height px, speed = walk px/s, points = [min, max] cores, score = multiplier.
const CUSTOMERS := {
	"monday_clone": {"name": "失眠羊", "name_en": "Sleepless Sheep", "sprite": "monday_clone", "h": 330.0, "speed": 34.0, "points": [2, 3], "score": 1.0,
		"line": "一百隻……一百零一隻……", "line_en": "A hundred... a hundred and one...", "tip": "數不完的羊。最常見的巨夢，常成群出現。", "tip_en": "Counted sheep that never ended. Common, comes in flocks."},
	"late_notice": {"name": "遲到鬧鐘", "name_en": "Late Alarm", "sprite": "late_notice", "h": 280.0, "speed": 62.0, "points": [1, 2], "score": 2.0, "special": "hasty",
		"line": "鈴鈴鈴！要遲到了！", "line_en": "RIIING! You're late!", "tip": "跑得超快，但星光 ×2。", "tip_en": "Runs very fast, starlight ×2."},
	"intern": {"name": "煩惱泡泡", "name_en": "Worry Bubble", "sprite": "intern", "h": 320.0, "speed": 30.0, "points": [2, 2], "score": 1.2, "special": "grows",
		"line": "萬一……萬一……", "line_en": "What if... what if...", "tip": "每 6 秒多長出一個夢核，越拖越麻煩。", "tip_en": "Grows a new core every 6 s. Don't let it linger."},
	"printer": {"name": "考卷魔像", "name_en": "Exam Golem", "sprite": "printer", "h": 300.0, "speed": 28.0, "points": [2, 3], "score": 1.4, "special": "shoot",
		"line": "交卷時間到！", "line_en": "Pencils down!", "tip": "會朝你丟紙團：被打中會失去夢光、斷開月光絲。", "tip_en": "Throws paper wads: a hit costs Dream Light and cuts your Moonthread."},
	"yesterday": {"name": "昨日殘影", "name_en": "Yesterday's Echo", "sprite": "yesterday", "h": 320.0, "speed": 32.0, "points": [2, 3], "score": 1.3, "special": "blink",
		"line": "要是那天……", "line_en": "If only that day...", "tip": "夢核會忽隱忽現，看準時機。", "tip_en": "Its cores fade in and out. Time your dash."},
	"shredder": {"name": "鏽甲騎士", "name_en": "Rusted Knight", "sprite": "shredder", "h": 360.0, "speed": 26.0, "points": [2, 3], "score": 1.6, "special": "armored",
		"line": "我守著你不想打開的門。", "line_en": "I guard the door you won't open.", "tip": "裝甲夢核要斬 2 下、速度要更快；打中你會修好一個夢核。", "tip_en": "Armored cores: 2 slashes, more speed; hitting you repairs a core."},
	"courier": {"name": "星座巨鯨", "name_en": "Constellation Whale", "sprite": "courier", "h": 380.0, "speed": 24.0, "points": [5, 5], "score": 3.0, "ordered": true, "vip": true,
		"line": "把星星連起來，我就會安靜。", "line_en": "Connect my stars and I will rest.", "tip": "星座巨獸：5 顆星核要「依編號順序」斬，星光 ×3、算 2 隻。", "tip_en": "Constellation beast: slash 5 star cores IN ORDER. Starlight ×3, counts as 2."},
	"eternal_monday": {"name": "永夜之王", "name_en": "King of Endless Night", "sprite": "eternal_monday", "h": 560.0, "speed": 11.0, "points": [4, 5], "score": 4.0, "ordered": true, "vip": true, "boss": true, "stages": 3,
		"line": "睡吧。這座城，不需要早晨。", "line_en": "Sleep. This city needs no morning.", "tip": "魔王：3 階段，每階段的星核都要依順序斬；每過一階段會召喚失眠羊。", "tip_en": "Boss: 3 stages of ordered cores; summons Sleepless Sheep each stage."},
	"trainee": {"name": "練習用夢氣球", "name_en": "Practice Dream Balloon", "sprite": "monday_clone", "h": 330.0, "speed": 0.0, "points": [1, 1], "score": 1.0,
		"line": "請多指教！", "line_en": "Nice to meet you!", "tip": "", "tip_en": ""},
}

## Trinkets (夢之信物): passive upgrades that shape a build. Hooks are read by the shift engine.
const PERKS := {
	"stamp_ink": {"name": "流星碎片", "name_en": "Meteor Shard", "icon": "i_ink", "rarity": "common", "track": "enforce",
		"desc": "速度超過門檻 1.6 倍的一斬＝暴擊，直接多斬 1 下並加分。", "desc_en": "Slashes at 1.6× the speed threshold crit: +1 damage and bonus starlight."},
	"combo_badge": {"name": "連星徽章", "name_en": "Binary Star Badge", "icon": "i_badge", "rarity": "uncommon", "track": "enforce",
		"desc": "連斬倍率每斬 +0.25（原本 +0.15）。", "desc_en": "Combo multiplier grows +0.25 per slash (normally +0.15)."},
	"speed_folder": {"name": "彗尾羽毛", "name_en": "Comet-Tail Feather", "icon": "i_folder", "rarity": "rare", "track": "enforce",
		"desc": "斬擊時飛得越快，星光越多（最多再 ×1.5）。", "desc_en": "The faster you fly when slashing, the more starlight (up to ×1.5 more)."},
	"zen_plant": {"name": "搖籃曲音盒", "name_en": "Lullaby Music Box", "icon": "i_cactus", "rarity": "common", "track": "negotiate",
		"desc": "所有巨夢走路速度 -20%。", "desc_en": "Giants walk 20% slower."},
	"undo_sticker": {"name": "幸運四葉草", "name_en": "Four-Leaf Clover", "icon": "i_pad", "rarity": "uncommon", "track": "negotiate",
		"desc": "每夜第一次被打中不算。", "desc_en": "The first hit you take each night is forgiven."},
	"headphones": {"name": "燈塔護罩", "name_en": "Lighthouse Ward", "icon": "i_mousepad", "rarity": "uncommon", "track": "negotiate",
		"desc": "巨夢撞上燈塔只扣一半夢光。", "desc_en": "Giants reaching the Lighthouse cost half the Dream Light."},
	"glitch_crystal": {"name": "清醒水晶", "name_en": "Lucid Crystal", "icon": "i_crystal", "rarity": "common", "track": "exploit",
		"desc": "每夜開始夢境崩壞 +40；崩壞 60 以上星光再 +25%。", "desc_en": "Start nights at 40 Collapse; +25% starlight while Collapse is 60+."},
	"rewrite_manual": {"name": "夢境改寫書", "name_en": "Book of Rewrites", "icon": "i_manual", "rarity": "uncommon", "track": "exploit",
		"desc": "每夜可以多改寫 1 次夢境法則，改寫時多 1 個選項。", "desc_en": "+1 Rewrite per night and +1 choice."},
	"overclock_chip": {"name": "失眠沙漏", "name_en": "Sleepless Hourglass", "icon": "i_chip", "rarity": "rare", "track": "exploit",
		"desc": "被打中不再增加崩壞，改成崩壞會自己上升兩倍快。", "desc_en": "Getting hit no longer adds Collapse; Collapse rises 2× faster on its own."},
	"auto_stamper": {"name": "小星偶", "name_en": "Little Star Puppet", "icon": "vending", "rarity": "common", "track": "device",
		"desc": "每 8 秒自動斬掉最靠近燈塔的巨夢一個夢核。", "desc_en": "Every 8 s, slashes a core on the giant closest to the Lighthouse."},
	"intern_helper": {"name": "預知夢貓頭鷹", "name_en": "Foresight Owl", "icon": "robot", "rarity": "uncommon", "track": "device",
		"desc": "巨夢攻擊的預警時間 +75%，紙團飛得更慢。", "desc_en": "Giant attack warnings last 75% longer; paper wads fly slower."},
	"coffee_machine": {"name": "星塵泉", "name_en": "Stardust Spring", "icon": "i_mug", "rarity": "uncommon", "track": "device",
		"desc": "星塵回復速度 ×2。", "desc_en": "Stardust refills twice as fast."},
	"lucky_cat": {"name": "招月貓", "name_en": "Moon-Beckoning Cat", "icon": "i_cat", "rarity": "common",
		"desc": "每淨化一隻巨夢多得 3 月幣。", "desc_en": "+3 Moon Coins per giant purified."},
	"smile": {"name": "晚安吻", "name_en": "Goodnight Kiss", "icon": "i_plane", "rarity": "common",
		"desc": "每淨化一隻巨夢回復 1 夢光。", "desc_en": "Recover 1 Dream Light per giant purified."},
	"long_rope": {"name": "長尾月絲", "name_en": "Long Moonthread", "icon": "i_union", "rarity": "rare",
		"desc": "月光絲射程 +25%，拉力 +15%。", "desc_en": "Moonthread range +25%, pull +15%."},
	"vip_card": {"name": "古老星圖", "name_en": "Ancient Star Chart", "icon": "i_form", "rarity": "uncommon",
		"desc": "星座巨獸和魔王的星光 ×1.5，走路速度 -25%。", "desc_en": "Constellation beasts and bosses: starlight ×1.5, walk 25% slower."},
	"overtime_clock": {"name": "延長的夜", "name_en": "Lengthened Night", "icon": "timeclock", "rarity": "common",
		"desc": "每夜時間 +10 秒。", "desc_en": "+10 s per night."},
	"energy_drink": {"name": "熬夜星茶", "name_en": "Midnight Star Tea", "icon": "i_drink", "rarity": "rare",
		"desc": "月光絲耗星塵 -40%、衝刺 -30%，但每夜開始失去 4 夢光。", "desc_en": "Moonthread burns 40% less stardust and dashing 30% less, but lose 4 Dream Light at the start of each night."},
	"lanyard": {"name": "守夢人徽章", "name_en": "Warden's Badge", "icon": "i_lanyard", "rarity": "starter",
		"desc": "每夜結束後回復 3 夢光。", "desc_en": "Recover 3 Dream Light after each night."},
}

## Dream Rewrites: chosen when Collapse hits 100. Last for the rest of the night unless timed.
const RULES := {
	"freeze": {"name": "夢境凍結", "name_en": "Frozen Dream", "icon": "r_float", "desc": "所有巨夢凍結 8 秒（不走、不攻擊）。", "desc_en": "All giants freeze for 8 s (no walking, no attacks)."},
	"low_gravity": {"name": "順風之夢", "name_en": "Tailwind Dream", "icon": "r_spiral", "desc": "接下來 12 秒飛行速度 +40%，衝刺減速變慢，盡情飛！", "desc_en": "For 12 s you fly 40% faster and dashes keep their speed longer. Fly!"},
	"double_pay": {"name": "雙倍星光", "name_en": "Double Starlight", "icon": "r_sun", "desc": "這一夜剩下的時間星光 ×2。", "desc_en": "Starlight ×2 for the rest of the night."},
	"free_coffee": {"name": "星塵湧泉", "name_en": "Stardust Geyser", "icon": "r_cup", "desc": "接下來 15 秒衝刺和月光絲不耗星塵，而且門檻速度 -30%。", "desc_en": "For 15 s dashing and the Moonthread are free and the slash threshold is -30%."},
	"auto_reply": {"name": "守護星群", "name_en": "Guardian Stars", "icon": "r_gear", "desc": "接下來 15 秒，每 2.5 秒自動斬掉一個夢核。", "desc_en": "For 15 s, a core is slashed every 2.5 s."},
	"mass_resolve": {"name": "黎明一瞥", "name_en": "Glimpse of Dawn", "icon": "r_gavel", "desc": "場上每隻巨夢立刻失去 2 個夢核。", "desc_en": "Every giant loses 2 cores at once."},
}

## Specialty starting kits (守夢人宣誓).
const TRACK_KITS := {
	"enforce": {"perks": ["stamp_ink"], "tools": {"blade": 2}},
	"negotiate": {"perks": ["zen_plant"], "tools": {"suit": 2}},
	"exploit": {"perks": ["glitch_crystal"], "tools": {"rope": 2}},
	"device": {"perks": ["auto_stamper"], "tools": {"tank": 2}},
}

## Daily-challenge twists.
const TWIST_PERKS := {"glitchy": "glitch_crystal", "combo": "combo_badge", "drink": "energy_drink"}

static func perk_pool(rarity: String) -> Array:
	var out := []
	for id in PERKS.keys():
		if PERKS[id]["rarity"] == rarity:
			out.append(id)
	out.sort()
	return out

static func perks_for_track(track: String) -> Array:
	var out := []
	for id in PERKS.keys():
		if PERKS[id].get("track", "") == track:
			out.append(id)
	out.sort()
	return out

static func tool_val(tool: String, key: String, lv: int) -> float:
	return float(TOOLS[tool][key][clampi(lv, 1, 3) - 1])
