extends RefCounted
## Enemy database — Department of Time Management (時間管理部).
## Each enemy: hp [min,max], moves {id: {name, intent, effects}}, ai, optional phases,
## complaint (案件訴求: condition + reward), glitch reactions.
##
## Enemy effect ops (self-centric):
##   attack{amount,hits} block{amount} heal{amount} status_self{status,amount}
##   status_player{status,amount} status_allies{status,amount} block_allies{amount}
##   glitch{amount} add_card{id,count} self_damage{amount} clear_status{status}
## Complaint conditions:
##   type_count{card_type,n}  distinct_types{n}  big_hit{n}  glitch_at_least{n}
##   glitch_at_most_end{n}  spend_all_energy{}

const ENEMIES := {
	"trainee": {
		"name": "受訓用假客戶", "name_en": "Training Customer", "sprite": "monday_clone", "case": "#0000",
		"hp": [20, 20], "training": true,
		"moves": {
			"jab": {"name": "練習客訴", "intent": "attack", "effects": [{"op": "attack", "amount": 6}]},
			"jab2": {"name": "再練一次", "intent": "attack", "effects": [{"op": "attack", "amount": 7}]},
		},
		"ai": {"type": "cycle", "order": ["jab", "jab2"]},
	},
	"late_notice": {
		"name": "遲到通知", "name_en": "Late Notice", "sprite": "late_notice", "case": "#0117",
		"hp": [22, 26],
		"moves": {
			"remind": {"name": "溫馨提醒", "intent": "attack", "effects": [{"op": "attack", "amount": 6}, {"op": "glitch", "amount": 4}]},
			"overdue": {"name": "已逾期", "intent": "debuff", "effects": [{"op": "status_player", "status": "weak", "amount": 2}, {"op": "block", "amount": 4}]},
			"stamp_late": {"name": "蓋上遲到章", "intent": "attack", "effects": [{"op": "attack", "amount": 9}]},
		},
		"ai": {"type": "weighted", "weights": {"remind": 2, "overdue": 1, "stamp_late": 1}, "max_repeat": 1},
		"complaint": {"text": "這封信寄出時你還沒出生！請「準時」簽收！", "text_en": "I was sent before you were born! Sign for me ON TIME!",
			"hint": "一回合內用光所有能量", "hint_en": "Spend all your energy in one turn",
			"cond": {"type": "spend_all_energy"},
			"reward": [{"op": "status_self", "status": "hold", "amount": 1}, {"op": "status_self", "status": "vulnerable", "amount": 2}],
			"line": "……簽收完成。我、我終於準時了。", "line_en": "...Signed. I'm... finally on time."},
	},
	"monday_clone": {
		"name": "星期一分身", "name_en": "Monday Clone", "sprite": "monday_clone", "case": "#0001-B",
		"hp": [14, 18],
		"moves": {
			"groan": {"name": "唉聲嘆氣", "intent": "attack", "effects": [{"op": "attack", "amount": 5}]},
			"repeat": {"name": "又是星期一", "intent": "buff", "effects": [{"op": "status_allies", "status": "strength", "amount": 1}, {"op": "block", "amount": 3}]},
		},
		"ai": {"type": "cycle", "order": ["groan", "groan", "repeat"], "random_start": true},
		"complaint": {"text": "能不能讓今天快點過去……", "text_en": "Can today just... end already?",
			"hint": "單次造成 10 點以上傷害", "hint_en": "Deal 10+ damage in a single hit",
			"cond": {"type": "big_hit", "n": 10},
			"reward": [{"op": "status_self", "status": "hold", "amount": 1}],
			"line": "啊……這一下讓我感覺像星期五。", "line_en": "Ah... that felt like a Friday."},
	},
	"intern": {
		"name": "倒退實習生", "name_en": "Regressing Intern", "sprite": "intern", "case": "#0233",
		"hp": [26, 30],
		"moves": {
			"tantrum": {"name": "鬧脾氣", "intent": "attack", "effects": [{"op": "attack", "amount": 4, "hits": 2}]},
			"cry": {"name": "哭鬧", "intent": "debuff", "effects": [{"op": "status_player", "status": "weak", "amount": 1}, {"op": "glitch", "amount": 5}]},
			"nap": {"name": "午睡", "intent": "defend", "effects": [{"op": "block", "amount": 9}]},
		},
		"ai": {"type": "cycle", "order": ["tantrum", "cry", "nap"]},
		"complaint": {"text": "我需要有大人……不對，有「設備」監督我！", "text_en": "I need adult... no, EQUIPMENT supervision!",
			"hint": "打出一張辦公裝置卡", "hint_en": "Play a Device card",
			"cond": {"type": "type_count", "card_type": "device", "n": 1},
			"reward": [{"op": "status_self", "status": "hold", "amount": 1}, {"op": "status_self", "status": "weak", "amount": 2}],
			"line": "哇，人體工學！我要乖乖坐好。", "line_en": "Whoa, ergonomics! I'll sit nicely."},
	},
	"printer": {
		"name": "暴走印表機", "name_en": "Rampaging Printer", "sprite": "printer", "case": "#0001",
		"hp": [38, 42],
		"moves": {
			"barrage": {"name": "連續列印", "intent": "attack", "effects": [{"op": "attack", "amount": 3, "hits": 3}]},
			"jam": {"name": "卡紙", "intent": "defend", "effects": [{"op": "block", "amount": 10}, {"op": "add_card", "id": "shredded_doc", "count": 2}]},
			"overheat": {"name": "過熱", "intent": "attack", "effects": [{"op": "attack", "amount": 11}]},
		},
		"ai": {"type": "weighted", "weights": {"barrage": 2, "jam": 1, "overheat": 2}, "max_repeat": 1},
		"complaint": {"text": "我已經印了三千份文件，為什麼沒有人來拿？！", "text_en": "I printed THREE THOUSAND pages. Why does nobody pick them up?!",
			"hint": "一回合內打出 2 張協商談判卡", "hint_en": "Play 2 Negotiate cards in one turn",
			"cond": {"type": "type_count", "card_type": "negotiate", "n": 2},
			"reward": [{"op": "status_self", "status": "hold", "amount": 1}, {"op": "status_self", "status": "vulnerable", "amount": 2}],
			"line": "有、有人在聽我說話……嗚嗚，碳粉都哭出來了。", "line_en": "Someone... listened. I'm leaking toner tears."},
	},
	"yesterday": {
		"name": "昨日殘影", "name_en": "Lingering Yesterday", "sprite": "yesterday", "case": "#0024",
		"hp": [32, 36],
		"moves": {
			"nostalgia": {"name": "懷舊", "intent": "defend", "effects": [{"op": "heal", "amount": 6}, {"op": "block", "amount": 6}]},
			"regret": {"name": "後悔", "intent": "attack", "effects": [{"op": "attack", "amount": 8}, {"op": "status_player", "status": "paperwork", "amount": 3}]},
			"replay": {"name": "重播", "intent": "attack", "effects": [{"op": "attack", "amount": 4, "hits": 2}]},
		},
		"ai": {"type": "weighted", "weights": {"nostalgia": 1, "regret": 2, "replay": 2}, "max_repeat": 1},
		"complaint": {"text": "讓昨天結束吧……只要現實再鬆動一點點。", "text_en": "Let yesterday end... if only reality were a little looser.",
			"hint": "現實崩壞指數達到 40", "hint_en": "Raise Reality Glitch to 40",
			"cond": {"type": "glitch_at_least", "n": 40},
			"reward": [{"op": "status_self", "status": "hold", "amount": 1}, {"op": "strip_block"}, {"op": "status_self", "status": "vulnerable", "amount": 2}],
			"line": "原來……今天也可以是新的一天。", "line_en": "So... today can be a new day too."},
	},
	"shredder": {
		"name": "時間碎紙機", "name_en": "Time Shredder", "sprite": "shredder", "case": "#0091",
		"hp": [34, 38],
		"moves": {
			"shred": {"name": "碎碎念", "intent": "attack", "effects": [{"op": "attack", "amount": 7}, {"op": "add_card", "id": "spam_mail", "count": 1}]},
			"warmup": {"name": "暖機", "intent": "buff", "effects": [{"op": "block", "amount": 6}, {"op": "status_self", "status": "strength", "amount": 2}]},
			"grind": {"name": "全力粉碎", "intent": "attack", "effects": [{"op": "attack", "amount": 12}]},
		},
		"ai": {"type": "cycle", "order": ["shred", "warmup", "grind"]},
		"complaint": {"text": "餵我一份文件！什麼都好！最好是有 bug 的！", "text_en": "Feed me a document! Anything! Buggy ones preferred!",
			"hint": "打出一張系統漏洞卡", "hint_en": "Play an Exploit card",
			"cond": {"type": "type_count", "card_type": "exploit", "n": 1},
			"reward": [{"op": "status_self", "status": "hold", "amount": 1}, {"op": "clear_status", "status": "strength"}],
			"line": "嗯～～這份有 404 的味道。好吃。", "line_en": "Mmm, tastes like a 404. Delicious."},
	},

	# ---------------- ELITE ----------------
	"courier": {
		"name": "未來公文特派員", "name_en": "Courier From Next Week", "sprite": "courier", "case": "#0000-F", "elite": true,
		"hp": [72, 76],
		"moves": {
			"spoiler": {"name": "劇透", "intent": "debuff", "effects": [{"op": "status_player", "status": "vulnerable", "amount": 2}, {"op": "glitch", "amount": 12}]},
			"advance": {"name": "提前送達", "intent": "attack", "effects": [{"op": "attack", "amount": 12}]},
			"rush": {"name": "限時專送", "intent": "attack", "effects": [{"op": "attack", "amount": 5, "hits": 3}]},
		},
		"ai": {"type": "cycle", "order": ["spoiler", "advance", "rush"]},
		"reactions": {"tier_turn_start": {"2": [{"op": "status_self", "status": "strength", "amount": 2}]}},
		"reaction_note": "崩壞值 ≥60 時，每回合獲得 2 幹勁。", "reaction_note_en": "Gains 2 Drive each turn while Glitch ≥ 60.",
		"complaint": {"text": "現實太不穩定了！我的文件會被送到錯誤的時空！", "text_en": "Reality is too unstable! My parcels will reach the wrong timeline!",
			"hint": "回合結束時崩壞值 ≤ 29", "hint_en": "End your turn with Glitch ≤ 29",
			"cond": {"type": "glitch_at_most_end", "n": 29},
			"reward": [{"op": "status_self", "status": "hold", "amount": 1}, {"op": "status_self", "status": "vulnerable", "amount": 3}],
			"line": "時空座標穩定。……謝謝，下週見。字面意義上的。", "line_en": "Coordinates stable. ...Thanks. See you next week. Literally."},
	},

	# ---------------- BOSS ----------------
	"eternal_monday": {
		"name": "永恆星期一", "name_en": "The Eternal Monday", "sprite": "eternal_monday", "case": "#0001-A", "boss": true,
		"hp": [170, 170],
		"moves": {
			"alarm": {"name": "鬧鐘轟炸", "intent": "attack", "effects": [{"op": "attack", "amount": 9}, {"op": "add_card", "id": "spam_mail", "count": 1}]},
			"meeting": {"name": "九點晨會", "intent": "buff", "effects": [{"op": "block", "amount": 14}, {"op": "status_self", "status": "strength", "amount": 2}]},
			"blues": {"name": "星期一憂鬱", "intent": "debuff", "effects": [{"op": "attack", "amount": 4}, {"op": "status_player", "status": "weak", "amount": 2}, {"op": "status_player", "status": "vulnerable", "amount": 2}]},
			"repeat_week": {"name": "本週重來", "intent": "buff", "effects": [{"op": "heal", "amount": 12}, {"op": "glitch", "amount": -20}]},
			"still_monday": {"name": "還是星期一", "intent": "attack", "effects": [{"op": "attack", "amount": 6, "hits": 3}]},
			"overtime": {"name": "無限加班", "intent": "attack", "effects": [{"op": "attack", "amount": 22}]},
			"crack": {"name": "時間龜裂", "intent": "buff", "effects": [{"op": "block", "amount": 10}, {"op": "status_self", "status": "strength", "amount": 3}, {"op": "glitch", "amount": 10}]},
		},
		"ai": {"type": "cycle", "order": ["alarm", "meeting", "blues", "repeat_week"]},
		"phases": [{"below": 0.5, "ai": {"type": "cycle", "order": ["still_monday", "crack", "overtime"]}, "line": "不……不可能……今天明明還是星期一！"}],
		"reactions": {"on_rewrite": [{"op": "self_damage", "amount": 20}, {"op": "clear_status", "status": "strength"}]},
		"reaction_note": "每次「現實重寫」都會撕裂星期一：受到 20 傷害並失去所有幹勁。", "reaction_note_en": "Each Reality Rewrite tears Monday apart: takes 20 damage and loses all Drive.",
		"complaint": {"text": "我只是……想要一個週末。", "text_en": "All I ever wanted... was a weekend.",
			"hint": "一回合內打出 3 種不同類型的卡", "hint_en": "Play 3 different card types in one turn",
			"cond": {"type": "distinct_types", "n": 3},
			"reward": [{"op": "status_self", "status": "hold", "amount": 1}, {"op": "status_self", "status": "weak", "amount": 2}],
			"line": "這……這就是星期六的感覺嗎？", "line_en": "Is this... what Saturday feels like?"},
	},
}

## Encounter pools by tier (Department 1).
const ENCOUNTERS := {
	"easy": [["late_notice"], ["monday_clone", "monday_clone"], ["intern"]],
	"normal": [["printer"], ["yesterday"], ["shredder"], ["late_notice", "monday_clone"], ["intern", "late_notice"], ["monday_clone", "monday_clone", "monday_clone"]],
	"elite": [["courier"]],
	"boss": [["eternal_monday"]],
}

static func get_def(id: String) -> Dictionary:
	if not ENEMIES.has(id):
		push_error("Unknown enemy id: %s" % id)
		return {}
	var d: Dictionary = ENEMIES[id].duplicate(true)
	d["id"] = id
	return d
