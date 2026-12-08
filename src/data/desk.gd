extends RefCounted
## 宇宙客服櫃台 — data for the real-time service-desk loop.
## Customers line up at the counter with a bubble of NEEDS. Each need is answered by one TOOL.
## Serve fast and without mistakes to build a combo multiplier; mistakes raise Reality Glitch,
## and at 100 Glitch you rewrite a rule of the universe for the rest of the shift.

## Tools = the six buttons. cd = cooldown seconds per level [L1, L2, L3]; "power" = what levels add.
const TOOLS := {
	"stamp": {"name": "蓋章", "name_en": "Stamp", "icon": "stamp", "color": "d9434f", "cd": [0.0, 0.0, 0.0],
		"desc": "處理「蓋章」需求。升級：一次處理 2／3 個蓋章。", "desc_en": "Answers STAMP needs. Upgrades: handles 2 / 3 stamps at once."},
	"form": {"name": "表格", "name_en": "Form", "icon": "contract", "color": "3f8fd8", "cd": [0.0, 0.0, 0.0],
		"desc": "處理「表格」需求。升級：一次處理 2／3 張表格。", "desc_en": "Answers FORM needs. Upgrades: handles 2 / 3 forms at once."},
	"coffee": {"name": "咖啡", "name_en": "Coffee", "icon": "coffee", "color": "a9734a", "cd": [4.0, 3.0, 2.0],
		"desc": "處理「咖啡」需求，並回復該客戶 25% 耐心。有冷卻時間。", "desc_en": "Answers COFFEE and restores 25% patience. Has a cooldown."},
	"apology": {"name": "道歉", "name_en": "Apology", "icon": "palm", "color": "5bd16b", "cd": [5.0, 4.0, 3.0],
		"desc": "處理「道歉」需求，並讓其他客戶回復 15% 耐心。", "desc_en": "Answers APOLOGY; every other customer regains 15% patience."},
	"transfer": {"name": "轉接", "name_en": "Transfer", "icon": "phone", "color": "e8a23a", "cd": [9.0, 7.0, 5.0],
		"desc": "處理「轉接」需求。對不需要轉接的客戶使用＝直接把他轉走（不扣理智、也不得分）。VIP 和魔王不能轉。", "desc_en": "Answers TRANSFER. On anyone else: send them away (no stress, no score). Not VIPs or bosses."},
	"reboot": {"name": "重開機", "name_en": "Reboot", "icon": "power", "color": "b04fe0", "cd": [7.0, 5.5, 4.0],
		"desc": "處理「重開機」需求，修好卡住的工具，崩壞 -10。", "desc_en": "Answers REBOOT, unjams tools, Glitch -10."},
}
const TOOL_ORDER := ["stamp", "form", "coffee", "apology", "transfer", "reboot"]
const BASIC_NEEDS := ["stamp", "form", "coffee", "apology"]

## Customers. patience = seconds. needs = [min, max]. score = multiplier. special = behaviour tag.
const CUSTOMERS := {
	"monday_clone": {"name": "星期一分身", "name_en": "Monday Clone", "sprite": "monday_clone", "patience": 11.0, "needs": [2, 3], "score": 1.0,
		"line": "又是星期一……", "line_en": "Monday again...", "tip": "普通客戶，常常成群出現。", "tip_en": "Plain customer. Comes in groups."},
	"late_notice": {"name": "遲到通知", "name_en": "Late Notice", "sprite": "late_notice", "patience": 6.0, "needs": [1, 2], "score": 2.0, "special": "hasty",
		"line": "快點！我已經遲到了！", "line_en": "Hurry! I'm already late!", "tip": "耐心超短，但分數 ×2。", "tip_en": "Very short patience, score ×2."},
	"intern": {"name": "倒退實習生", "name_en": "Regressing Intern", "sprite": "intern", "patience": 13.0, "needs": [2, 2], "score": 1.2, "special": "grows",
		"line": "我還要……還要……", "line_en": "I also want... and...", "tip": "等越久，需求越多（每 5 秒 +1）。", "tip_en": "Adds a need every 5 s while waiting."},
	"printer": {"name": "暴走印表機", "name_en": "Rampaging Printer", "sprite": "printer", "patience": 12.0, "needs": [2, 3], "score": 1.4, "special": "jam",
		"line": "卡紙！卡紙！", "line_en": "PAPER JAM!", "tip": "到櫃台時會讓一個工具卡住 4 秒（重開機可修）。", "tip_en": "Jams one tool for 4 s on arrival (Reboot fixes)."},
	"yesterday": {"name": "昨天的你", "name_en": "Yesterday's You", "sprite": "yesterday", "patience": 10.0, "needs": [2, 3], "score": 1.3, "special": "copy",
		"line": "跟昨天一樣就好。", "line_en": "Same as yesterday.", "tip": "需求和上一位客戶一模一樣。", "tip_en": "Wants exactly what the previous customer wanted."},
	"shredder": {"name": "碎紙機課長", "name_en": "Shredder Manager", "sprite": "shredder", "patience": 13.0, "needs": [3, 4], "score": 1.6, "special": "shred",
		"line": "錯一個就全部重來。", "line_en": "One mistake and we start over.", "tip": "用錯工具，已完成的需求會被碎掉重來。", "tip_en": "A wrong tool shreds all progress."},
	"courier": {"name": "跨次元快遞員", "name_en": "Interdimensional Courier", "sprite": "courier", "patience": 22.0, "needs": [5, 5], "score": 3.0, "ordered": true, "vip": true,
		"line": "請依照順序簽收。", "line_en": "Sign in the correct order.", "tip": "VIP：5 個需求要「依順序」處理，分數 ×3。", "tip_en": "VIP: 5 needs IN ORDER, score ×3."},
	"eternal_monday": {"name": "永恆星期一", "name_en": "The Eternal Monday", "sprite": "eternal_monday", "patience": 20.0, "needs": [4, 5], "score": 4.0, "ordered": true, "vip": true, "boss": true, "stages": 3,
		"line": "這個星期一，永遠不會結束。", "line_en": "This Monday will never end.", "tip": "魔王：3 階段，每階段都要依順序處理；每過一階段會叫來分身。", "tip_en": "Boss: 3 stages of ordered needs; summons clones each stage."},
	"trainee": {"name": "受訓用假客戶", "name_en": "Training Customer", "sprite": "monday_clone", "patience": 999.0, "needs": [1, 1], "score": 1.0,
		"line": "請多指教！", "line_en": "Nice to meet you!", "tip": "", "tip_en": ""},
}

## Perks (辦公小物): passive upgrades that shape a build. Hooks are read by the shift engine.
const PERKS := {
	"stamp_ink": {"name": "印泥加量", "name_en": "Extra Ink", "icon": "i_ink", "rarity": "common", "track": "enforce",
		"desc": "蓋章一次處理該客戶「所有」蓋章需求。", "desc_en": "Stamp answers ALL stamp needs of a customer at once."},
	"combo_badge": {"name": "連段徽章", "name_en": "Combo Badge", "icon": "i_badge", "rarity": "uncommon", "track": "enforce",
		"desc": "連續處理倍率每次 +0.4（原本 +0.25）。", "desc_en": "Combo multiplier grows +0.4 per customer (normally +0.25)."},
	"speed_folder": {"name": "加速檔案夾", "name_en": "Speed Folder", "icon": "i_folder", "rarity": "rare", "track": "enforce",
		"desc": "在客戶耐心還剩一半以上時完成，分數再 ×1.5。", "desc_en": "Finish a customer above 50% patience: score ×1.5."},
	"zen_plant": {"name": "療癒盆栽", "name_en": "Zen Plant", "icon": "i_cactus", "rarity": "common", "track": "negotiate",
		"desc": "所有客戶耐心下降速度 -20%。", "desc_en": "Customers lose patience 20% slower."},
	"undo_sticker": {"name": "防錯便利貼", "name_en": "Undo Sticker", "icon": "i_pad", "rarity": "uncommon", "track": "negotiate",
		"desc": "每位客戶第一次用錯工具不算錯。", "desc_en": "The first wrong tool on each customer is forgiven."},
	"headphones": {"name": "降噪耳機", "name_en": "Noise-Cancel Headphones", "icon": "i_mousepad", "rarity": "uncommon", "track": "negotiate",
		"desc": "生氣離開的客戶只扣一半理智。", "desc_en": "Angry customers cost half the Sanity."},
	"glitch_crystal": {"name": "故障水晶", "name_en": "Glitch Crystal", "icon": "i_crystal", "rarity": "common", "track": "exploit",
		"desc": "每班開始崩壞 +40；崩壞 60 以上分數再 +25%。", "desc_en": "Start shifts at 40 Glitch; +25% score while Glitch is 60+."},
	"rewrite_manual": {"name": "現實改寫手冊", "name_en": "Rewrite Manual", "icon": "i_manual", "rarity": "uncommon", "track": "exploit",
		"desc": "每班可以多改寫 1 次規則，改寫時多 1 個選項。", "desc_en": "+1 Rewrite per shift and +1 choice."},
	"overclock_chip": {"name": "超頻晶片", "name_en": "Overclock Chip", "icon": "i_chip", "rarity": "rare", "track": "exploit",
		"desc": "用錯工具不再增加崩壞，改成崩壞會自己上升兩倍快。", "desc_en": "Mistakes no longer add Glitch; Glitch rises 2× faster on its own."},
	"auto_stamper": {"name": "自動蓋章機", "name_en": "Auto-Stamper", "icon": "vending", "rarity": "common", "track": "device",
		"desc": "每 6 秒自動幫一位客戶蓋一個章。", "desc_en": "Every 6 s, automatically answers one STAMP need."},
	"intern_helper": {"name": "實習生小幫手", "name_en": "Intern Helper", "icon": "robot", "rarity": "uncommon", "track": "device",
		"desc": "每 8 秒自動處理一個隨機需求。", "desc_en": "Every 8 s, automatically answers a random need."},
	"coffee_machine": {"name": "咖啡機", "name_en": "Coffee Machine", "icon": "i_mug", "rarity": "uncommon", "track": "device",
		"desc": "咖啡和道歉的冷卻時間減半。", "desc_en": "Coffee and Apology cooldowns are halved."},
	"lucky_cat": {"name": "招財貓", "name_en": "Lucky Cat", "icon": "i_cat", "rarity": "common",
		"desc": "每完成一位客戶多得 2 薪資。", "desc_en": "+2 Pay per customer served."},
	"smile": {"name": "營業用微笑", "name_en": "Service Smile", "icon": "i_plane", "rarity": "common",
		"desc": "每完成一位客戶回復 1 理智。", "desc_en": "Recover 1 Sanity per customer served."},
	"extra_window": {"name": "加開窗口", "name_en": "Extra Window", "icon": "i_union", "rarity": "rare",
		"desc": "櫃台多 1 個窗口：同時接待更多客戶，賺更多也更忙。", "desc_en": "+1 counter window: more customers at once."},
	"vip_card": {"name": "VIP 名片", "name_en": "VIP Card", "icon": "i_form", "rarity": "uncommon",
		"desc": "VIP 和魔王的分數 ×1.5，耐心 +5 秒。", "desc_en": "VIPs and bosses: score ×1.5, +5 s patience."},
	"overtime_clock": {"name": "加班打卡鐘", "name_en": "Overtime Clock", "icon": "timeclock", "rarity": "common",
		"desc": "每班時間 +10 秒。", "desc_en": "+10 s per shift."},
	"energy_drink": {"name": "提神飲料", "name_en": "Energy Drink", "icon": "i_drink", "rarity": "rare",
		"desc": "所有工具冷卻 -40%，但每班開始失去 4 理智。", "desc_en": "All cooldowns -40%, but lose 4 Sanity at the start of each shift."},
	"lanyard": {"name": "無名識別證", "name_en": "Blank ID Lanyard", "icon": "i_lanyard", "rarity": "starter",
		"desc": "每班結束後回復 3 理智。", "desc_en": "Recover 3 Sanity after each shift."},
}

## Reality Rewrites: chosen when Glitch hits 100. Last for the rest of the shift unless timed.
const RULES := {
	"freeze": {"name": "時間暫停", "name_en": "Time Stop", "icon": "r_float", "desc": "所有客戶耐心凍結 8 秒。", "desc_en": "All patience frozen for 8 s."},
	"wild_stamp": {"name": "萬用印章", "name_en": "Wild Stamp", "icon": "r_fist", "desc": "接下來 12 秒，蓋章可以處理任何需求。", "desc_en": "For 12 s, Stamp answers ANY need."},
	"double_pay": {"name": "雙倍薪水", "name_en": "Double Pay", "icon": "r_sun", "desc": "本班剩下的時間分數 ×2。", "desc_en": "Score ×2 for the rest of the shift."},
	"calm": {"name": "全員冷靜", "name_en": "Everyone Calm", "icon": "r_cup", "desc": "所有客戶耐心回滿，本班耐心下降 -30%。", "desc_en": "Refill all patience; -30% patience loss this shift."},
	"auto_reply": {"name": "自動回覆", "name_en": "Auto-Reply", "icon": "r_gear", "desc": "接下來 15 秒，每 2.5 秒自動處理一個需求。", "desc_en": "For 15 s, a need is answered every 2.5 s."},
	"mass_resolve": {"name": "集體結案", "name_en": "Mass Resolution", "icon": "r_gavel", "desc": "櫃台前的一般客戶全部立刻滿意離開（魔王：完成 2 個需求）。", "desc_en": "Everyone at the counter is satisfied at once (boss: 2 needs)."},
}

## Specialty starting kits (入職面談).
const TRACK_KITS := {
	"enforce": {"perks": ["stamp_ink"], "tools": {"stamp": 2}},
	"negotiate": {"perks": ["zen_plant"], "tools": {"apology": 2}},
	"exploit": {"perks": ["glitch_crystal"], "tools": {"reboot": 2}},
	"device": {"perks": ["auto_stamper"], "tools": {"coffee": 2}},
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
