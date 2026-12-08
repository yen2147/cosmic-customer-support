extends RefCounted
## 巨型奧客來襲 — data for the swing-action loop.
## Complaints have swollen into building-sized GIANTS walking toward the Customer Center.
## You swing between lamps, signs and the giants themselves on your ID-lanyard rope, and fly
## THROUGH their glowing complaint tickets (weak points) fast enough to resolve them.

## Gear = what tool upgrades level up. Values per level [L1, L2, L3].
const TOOLS := {
	"blade": {"name": "印章刃", "name_en": "Stamp Blade", "icon": "stamp", "color": "d9434f",
		"slash": [520.0, 455.0, 390.0],
		"desc": "飛過弱點時，速度要超過門檻才砍得動。升級：速度門檻降低（520→455→390）。",
		"desc_en": "You must fly through a weak point faster than this to cut it. Upgrades lower it (520→455→390)."},
	"rope": {"name": "識別證繩", "name_en": "Lanyard Rope", "icon": "i_cord", "color": "3f8fd8",
		"range": [430.0, 510.0, 590.0], "pull": [2300.0, 2600.0, 2900.0],
		"desc": "鉤索射程與拉力。升級：勾得更遠、繞得更快。", "desc_en": "Grapple range and pull. Upgrades: longer reach, faster orbits."},
	"tank": {"name": "咖啡保溫瓶", "name_en": "Coffee Flask", "icon": "coffee", "color": "a9734a",
		"cap": [100.0, 135.0, 170.0], "regen": [24.0, 30.0, 37.0],
		"desc": "衝刺和鉤索會消耗咖啡。升級：容量更大、回復更快。", "desc_en": "Dashing and grappling burn coffee. Upgrades: bigger flask, faster refill."},
	"suit": {"name": "抗壓西裝", "name_en": "Stress Suit", "icon": "r_shield", "color": "5bd16b",
		"armor": [1.0, 0.8, 0.6],
		"desc": "被巨人打到時失去的理智。升級：受到的傷害 -20%／-40%。", "desc_en": "Sanity lost when a giant hits you. Upgrades: -20% / -40%."},
}
const TOOL_ORDER := ["blade", "rope", "tank", "suit"]

## Body spots for weak points, as (x, y) fractions of the giant's height: x from the centre line,
## y measured UP from the feet.
const SPOTS := [Vector2(0.0, 0.86), Vector2(-0.24, 0.7), Vector2(0.24, 0.7), Vector2(0.0, 0.58),
	Vector2(0.0, 0.42), Vector2(-0.36, 0.46), Vector2(0.36, 0.46), Vector2(-0.16, 0.2), Vector2(0.16, 0.2)]
## Rope anchors on every giant: head top and shoulders.
const GIANT_ANCHORS := [Vector2(0.0, 1.02), Vector2(-0.34, 0.8), Vector2(0.34, 0.8)]
## Ticket icons drawn on weak points (just flavour, cycled).
const TICKET_ICONS := ["stamp", "contract", "coffee", "palm", "phone", "power"]

## Giants. h = height px, speed = walk px/s, points = [min, max] weak points, score = multiplier.
const CUSTOMERS := {
	"monday_clone": {"name": "星期一分身", "name_en": "Monday Clone", "sprite": "monday_clone", "h": 330.0, "speed": 34.0, "points": [2, 3], "score": 1.0,
		"line": "又是星期一……", "line_en": "Monday again...", "tip": "普通巨人，常常成群出現。", "tip_en": "Plain giant. Comes in groups."},
	"late_notice": {"name": "遲到通知", "name_en": "Late Notice", "sprite": "late_notice", "h": 280.0, "speed": 62.0, "points": [1, 2], "score": 2.0, "special": "hasty",
		"line": "快點！我已經遲到了！", "line_en": "Hurry! I'm already late!", "tip": "走得超快，但分數 ×2。", "tip_en": "Walks very fast, score ×2."},
	"intern": {"name": "倒退實習生", "name_en": "Regressing Intern", "sprite": "intern", "h": 320.0, "speed": 30.0, "points": [2, 2], "score": 1.2, "special": "grows",
		"line": "我還要……還要……", "line_en": "I also want... and...", "tip": "每 6 秒長出一個新弱點，快點解決。", "tip_en": "Grows a new weak point every 6 s."},
	"printer": {"name": "暴走印表機", "name_en": "Rampaging Printer", "sprite": "printer", "h": 300.0, "speed": 28.0, "points": [2, 3], "score": 1.4, "special": "shoot",
		"line": "卡紙！卡紙！", "line_en": "PAPER JAM!", "tip": "會朝你發射紙團：被打中會扣理智、斷鉤索。", "tip_en": "Fires paper wads at you: a hit hurts and cuts your grapple."},
	"yesterday": {"name": "昨天的你", "name_en": "Yesterday's You", "sprite": "yesterday", "h": 320.0, "speed": 32.0, "points": [2, 3], "score": 1.3, "special": "blink",
		"line": "跟昨天一樣就好。", "line_en": "Same as yesterday.", "tip": "弱點會忽隱忽現，看準時機。", "tip_en": "Weak points blink in and out."},
	"shredder": {"name": "碎紙機課長", "name_en": "Shredder Manager", "sprite": "shredder", "h": 360.0, "speed": 26.0, "points": [2, 3], "score": 1.6, "special": "armored",
		"line": "錯一個就全部重來。", "line_en": "One mistake and we start over.", "tip": "裝甲弱點要砍 2 下、速度要更快；打中你會修復一個弱點。", "tip_en": "Armored: 2 cuts each, faster speed needed; hitting you restores a weak point."},
	"courier": {"name": "跨次元快遞員", "name_en": "Interdimensional Courier", "sprite": "courier", "h": 380.0, "speed": 24.0, "points": [5, 5], "score": 3.0, "ordered": true, "vip": true,
		"line": "請依照順序簽收。", "line_en": "Sign in the correct order.", "tip": "VIP：5 個弱點要「依編號順序」砍，分數 ×3、算 2 個業績。", "tip_en": "VIP: cut 5 weak points IN ORDER. Score ×3, counts as 2."},
	"eternal_monday": {"name": "永恆星期一", "name_en": "The Eternal Monday", "sprite": "eternal_monday", "h": 560.0, "speed": 11.0, "points": [4, 5], "score": 4.0, "ordered": true, "vip": true, "boss": true, "stages": 3,
		"line": "這個星期一，永遠不會結束。", "line_en": "This Monday will never end.", "tip": "魔王：3 階段，每階段弱點都要依順序砍；每過一階段會叫來分身。", "tip_en": "Boss: 3 stages of ordered weak points; summons clones each stage."},
	"trainee": {"name": "訓練用氣球巨人", "name_en": "Training Balloon", "sprite": "monday_clone", "h": 330.0, "speed": 0.0, "points": [1, 1], "score": 1.0,
		"line": "請多指教！", "line_en": "Nice to meet you!", "tip": "", "tip_en": ""},
}

## Perks (辦公小物): passive upgrades that shape a build. Hooks are read by the shift engine.
const PERKS := {
	"stamp_ink": {"name": "印泥加量", "name_en": "Extra Ink", "icon": "i_ink", "rarity": "common", "track": "enforce",
		"desc": "速度超過門檻 1.6 倍的一刀＝暴擊，直接多砍 1 下並加分。", "desc_en": "Cuts at 1.6× the speed threshold crit: +1 damage and bonus score."},
	"combo_badge": {"name": "連段徽章", "name_en": "Combo Badge", "icon": "i_badge", "rarity": "uncommon", "track": "enforce",
		"desc": "連段倍率每刀 +0.25（原本 +0.15）。", "desc_en": "Combo multiplier grows +0.25 per cut (normally +0.15)."},
	"speed_folder": {"name": "加速檔案夾", "name_en": "Speed Folder", "icon": "i_folder", "rarity": "rare", "track": "enforce",
		"desc": "飛行速度越快，分數越高（最多再 ×1.5）。", "desc_en": "The faster you fly when cutting, the more score (up to ×1.5 more)."},
	"zen_plant": {"name": "療癒盆栽", "name_en": "Zen Plant", "icon": "i_cactus", "rarity": "common", "track": "negotiate",
		"desc": "所有巨人走路速度 -20%。", "desc_en": "Giants walk 20% slower."},
	"undo_sticker": {"name": "防錯便利貼", "name_en": "Undo Sticker", "icon": "i_pad", "rarity": "uncommon", "track": "negotiate",
		"desc": "每班第一次被打中不算。", "desc_en": "The first hit you take each shift is forgiven."},
	"headphones": {"name": "降噪耳機", "name_en": "Noise-Cancel Headphones", "icon": "i_mousepad", "rarity": "uncommon", "track": "negotiate",
		"desc": "巨人走到客服中心只扣一半理智。", "desc_en": "Giants reaching the Center cost half the Sanity."},
	"glitch_crystal": {"name": "故障水晶", "name_en": "Glitch Crystal", "icon": "i_crystal", "rarity": "common", "track": "exploit",
		"desc": "每班開始崩壞 +40；崩壞 60 以上分數再 +25%。", "desc_en": "Start shifts at 40 Glitch; +25% score while Glitch is 60+."},
	"rewrite_manual": {"name": "現實改寫手冊", "name_en": "Rewrite Manual", "icon": "i_manual", "rarity": "uncommon", "track": "exploit",
		"desc": "每班可以多改寫 1 次規則，改寫時多 1 個選項。", "desc_en": "+1 Rewrite per shift and +1 choice."},
	"overclock_chip": {"name": "超頻晶片", "name_en": "Overclock Chip", "icon": "i_chip", "rarity": "rare", "track": "exploit",
		"desc": "被打中不再增加崩壞，改成崩壞會自己上升兩倍快。", "desc_en": "Getting hit no longer adds Glitch; Glitch rises 2× faster on its own."},
	"auto_stamper": {"name": "自動蓋章機", "name_en": "Auto-Stamper", "icon": "vending", "rarity": "common", "track": "device",
		"desc": "每 8 秒自動砍掉最靠近客服中心的巨人一個弱點。", "desc_en": "Every 8 s, cuts a weak point on the giant closest to the Center."},
	"intern_helper": {"name": "實習生小幫手", "name_en": "Intern Helper", "icon": "robot", "rarity": "uncommon", "track": "device",
		"desc": "巨人攻擊的預警時間 +50%，紙團飛得更慢。", "desc_en": "Giant attack warnings last 50% longer; paper wads fly slower."},
	"coffee_machine": {"name": "咖啡機", "name_en": "Coffee Machine", "icon": "i_mug", "rarity": "uncommon", "track": "device",
		"desc": "咖啡回復速度 ×2。", "desc_en": "Coffee refills twice as fast."},
	"lucky_cat": {"name": "招財貓", "name_en": "Lucky Cat", "icon": "i_cat", "rarity": "common",
		"desc": "每解決一個巨人多得 3 薪資。", "desc_en": "+3 Pay per giant resolved."},
	"smile": {"name": "營業用微笑", "name_en": "Service Smile", "icon": "i_plane", "rarity": "common",
		"desc": "每解決一個巨人回復 1 理智。", "desc_en": "Recover 1 Sanity per giant resolved."},
	"long_rope": {"name": "伸縮識別證", "name_en": "Retractable Badge", "icon": "i_union", "rarity": "rare",
		"desc": "鉤索射程 +25%，拉力 +15%。", "desc_en": "Grapple range +25%, pull +15%."},
	"vip_card": {"name": "VIP 名片", "name_en": "VIP Card", "icon": "i_form", "rarity": "uncommon",
		"desc": "VIP 和魔王的分數 ×1.5，走路速度 -25%。", "desc_en": "VIPs and bosses: score ×1.5, walk 25% slower."},
	"overtime_clock": {"name": "加班打卡鐘", "name_en": "Overtime Clock", "icon": "timeclock", "rarity": "common",
		"desc": "每班時間 +10 秒。", "desc_en": "+10 s per shift."},
	"energy_drink": {"name": "提神飲料", "name_en": "Energy Drink", "icon": "i_drink", "rarity": "rare",
		"desc": "鉤索耗咖啡 -40%、衝刺 -30%，但每班開始失去 4 理智。", "desc_en": "Grappling burns 40% less coffee and dashing 30% less, but lose 4 Sanity at the start of each shift."},
	"lanyard": {"name": "無名識別證", "name_en": "Blank ID Lanyard", "icon": "i_lanyard", "rarity": "starter",
		"desc": "每班結束後回復 3 理智。", "desc_en": "Recover 3 Sanity after each shift."},
}

## Reality Rewrites: chosen when Glitch hits 100. Last for the rest of the shift unless timed.
const RULES := {
	"freeze": {"name": "時間暫停", "name_en": "Time Stop", "icon": "r_float", "desc": "所有巨人凍結 8 秒（不走、不攻擊）。", "desc_en": "All giants freeze for 8 s (no walking, no attacks)."},
	"low_gravity": {"name": "失重順風", "name_en": "Zero-G Tailwind", "icon": "r_spiral", "desc": "接下來 12 秒飛行速度 +40%，衝刺減速變慢，盡情飛！", "desc_en": "For 12 s you fly 40% faster and dashes keep their speed longer. Fly!"},
	"double_pay": {"name": "雙倍薪水", "name_en": "Double Pay", "icon": "r_sun", "desc": "本班剩下的時間分數 ×2。", "desc_en": "Score ×2 for the rest of the shift."},
	"free_coffee": {"name": "無限咖啡", "name_en": "Bottomless Coffee", "icon": "r_cup", "desc": "接下來 15 秒衝刺和鉤索不耗咖啡，而且門檻速度 -30%。", "desc_en": "For 15 s dashing and grappling are free and the cut speed threshold is -30%."},
	"auto_reply": {"name": "自動回覆", "name_en": "Auto-Reply", "icon": "r_gear", "desc": "接下來 15 秒，每 2.5 秒自動砍掉一個弱點。", "desc_en": "For 15 s, a weak point is cut every 2.5 s."},
	"mass_resolve": {"name": "集體結案", "name_en": "Mass Resolution", "icon": "r_gavel", "desc": "場上每個巨人立刻失去 2 個弱點。", "desc_en": "Every giant loses 2 weak points at once."},
}

## Specialty starting kits (入職面談).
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
