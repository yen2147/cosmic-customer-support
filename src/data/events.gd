extends RefCounted
## Dream encounters (夢中奇遇) and visitors. Data only; the run layer applies `effects`.
## Text variants: `variants` = [{if_flag: "...", text: ..., options: [...]}] — first matching variant replaces
## the base text/options. Flags live in META (persist across runs), so choices echo into future runs.
##
## Option fields: text, cond {gold, track, clues, flag}, effects [...], result (text after choosing)
## Run effect ops: gold{n} hp{n} heal{n} max_hp{n} perk{id} | perk{rarity} upgrade_random{n}
##   meta_flag{key} clue{} upgrade_choice{} (player picks a tool to upgrade)

const EVENTS := {
	"vending_raise": {
		"title": "許願販賣機在鬧脾氣", "speaker": "vending", "emotion": "angry",
		"text": "屋頂花園中央站著一台會發光的販賣機，按鈕上寫的不是飲料，是願望。\n跑馬燈閃個不停：「本機實現了 3,650 個願望，從來沒有人祝本機願望成真。即日起罷工。」\n它的投幣孔在咬牙切齒。",
		"options": [
			{"text": "投 30 月幣，替它許個願", "cond": {"gold": 30}, "effects": [{"op": "gold", "n": -30}, {"op": "perk", "id": "auto_stamper"}, {"op": "meta_flag", "key": "vending_paid"}],
				"result": "販賣機感動得「叮咚」一聲，吐出一個會自己揮劍的小星偶——它決定跟著你。"},
			{"text": "用力拍它一下", "effects": [{"op": "hp", "n": -5}, {"op": "gold", "n": 25}, {"op": "meta_flag", "key": "vending_hit"}],
				"result": "月幣嘩啦啦掉出來。販賣機發出受傷的嗶聲，你的手也很痛。"},
			{"text": "【搖籃歌者】唱一首搖籃曲給它聽", "cond": {"track": "negotiate"}, "effects": [{"op": "perk", "id": "coffee_machine"}],
				"result": "販賣機的燈慢慢變暗、變溫柔。它打了個呵欠，送你一座小小的星塵泉。"},
			{"text": "繞路走開", "effects": [], "result": "你繞了一圈。眠城的屋頂在夢裡總是比看起來更遠。"},
		],
		"variants": [
			{"if_flag": "vending_paid", "text": "那台許願販賣機認出了你，螢幕亮起愛心：\n「是上次替我許願的守夢人！我的願望成真了：有人記得我。」",
				"options": [
					{"text": "敘舊", "effects": [{"op": "heal", "n": 12}, {"op": "gold", "n": 15}], "result": "它請你喝了一罐「好夢汽水（葡萄口味）」。"},
					{"text": "再替它許一個願（-30 月幣）", "cond": {"gold": 30}, "effects": [{"op": "gold", "n": -30}, {"op": "perk", "rarity": "uncommon"}], "result": "它從底部吐出一件閃閃發光的夢之信物。"},
				]},
			{"if_flag": "vending_hit", "text": "許願販賣機一看到你就開始發抖，螢幕寫著：\n「請勿施暴。本機的願望是平安。」",
				"options": [
					{"text": "道歉（-15 月幣）", "cond": {"gold": 15}, "effects": [{"op": "gold", "n": -15}, {"op": "heal", "n": 15}], "result": "它原諒了你，但從此飲料都比較冰。"},
					{"text": "再拍一下", "effects": [{"op": "hp", "n": -8}, {"op": "gold", "n": 35}], "result": "這次它掉出更多硬幣，還有一顆螺絲。"},
				]},
		],
	},
	"endless_meeting": {
		"title": "永不散場的夢之茶會", "speaker": "wang", "emotion": "neutral",
		"text": "鐘塔下有一場茶會，桌上的蛋糕已經切到第 8,452 塊，賓客們睡得東倒西歪卻停不下來。\n老月坐在主位，臉色疲憊：「這是我的夢。來都來了，坐。」",
		"options": [
			{"text": "陪他喝到最後一杯", "effects": [{"op": "hp", "n": -8}, {"op": "upgrade_random", "n": 2}],
				"result": "你聽完老月三百年的守塔故事。夢光少了一些，但兩件裝備被他順手修好了。"},
			{"text": "趁大家打瞌睡溜走（-4 最大夢光）", "effects": [{"op": "max_hp", "n": -4}, {"op": "perk", "rarity": "common"}],
				"result": "你溜出去了，順手帶走桌上一件信物。但茶會的鐘聲永遠留在你耳裡。"},
			{"text": "敲敲茶杯：「天快亮了。」（-3 夢光）", "effects": [{"op": "hp", "n": -3}, {"op": "upgrade_choice"}],
				"result": "賓客們一個個醒來、道謝、消失。老月替你好好保養了一件裝備。"},
		],
	},
	"dog_lawsuit": {
		"title": "夢遊的柴犬", "speaker": "dog", "emotion": "angry",
		"text": "一隻柴犬閉著眼睛在屋頂上走直線，嘴裡叼著一張紙：\n「夢想清單：一、追到月亮。二、永遠不用洗澡。」\n牠的腳快要踩空了。",
		"options": [
			{"text": "買一顆月亮氣球給牠（-40 月幣）", "cond": {"gold": 40}, "effects": [{"op": "gold", "n": -40}, {"op": "max_hp", "n": 6}],
				"result": "柴犬咬住氣球，滿足地舔了你一下。你覺得夢光變得更強了。"},
			{"text": "陪牠一起追月亮", "effects": [{"op": "hp", "n": -10}, {"op": "perk", "id": "undo_sticker"}],
				"result": "你們在屋頂上跑了三圈，你摔了一跤。柴犬醒來時嘴裡多了一片四葉草，放到你手上。"},
			{"text": "摸摸頭", "effects": [{"op": "heal", "n": 10}, {"op": "meta_flag", "key": "dog_friend"}],
				"result": "柴犬在夢裡翻了個肚，睡得更安穩了。"},
		],
		"variants": [
			{"if_flag": "dog_friend", "text": "那隻柴犬又來了。這次牠醒著，搖著尾巴，嘴裡叼著一個小包裹。",
				"options": [
					{"text": "收下禮物", "effects": [{"op": "perk", "rarity": "common"}, {"op": "heal", "n": 6}], "result": "包裹上有口水。但它是一件很好的夢之信物。"},
					{"text": "摸摸頭（加碼版）", "effects": [{"op": "max_hp", "n": 4}, {"op": "heal", "n": 4}], "result": "柴犬滿意地翻肚。眠城的某個角落變得比較溫暖。"},
				]},
		],
	},
	"copier_vacation": {
		"title": "印夢機想休假", "speaker": "copier", "emotion": "sad",
		"text": "一台老舊的印夢機在巷口嘆氣，它負責把美夢印給睡不著的人。\n身上貼著：「本機申請休假 30 天。已連續印了 9 億個夢。」\n小燈小聲說：「……它是看著我長大的。」",
		"options": [
			{"text": "讓它去休假", "effects": [{"op": "perk", "id": "intern_helper"}, {"op": "meta_flag", "key": "copier_approved"}],
				"result": "印夢機留下一隻貓頭鷹給你：「我不在的時候，牠會替你看著前方。」"},
			{"text": "請它再加班一晚（+50 月幣）", "effects": [{"op": "gold", "n": 50}, {"op": "hp", "n": -4}, {"op": "meta_flag", "key": "copier_denied"}],
				"result": "它印出一疊月幣給你，然後夾了你的手一下以示抗議。"},
		],
		"variants": [
			{"if_flag": "copier_approved", "text": "印夢機度假回來了，曬得很黑，戴著墨鏡。\n「謝謝你讓我休假。我去了某個人小時候夢裡的海邊。」",
				"options": [
					{"text": "收下伴手禮", "effects": [{"op": "perk", "id": "smile"}], "result": "它給你一架用舊夢摺成的紙飛機，上面印著一個晚安吻。"},
					{"text": "請它印一本裝備手冊", "effects": [{"op": "upgrade_choice"}], "result": "「交給我。」它印得非常完美。"},
				]},
		],
	},
	"future_resignation": {
		"title": "來自明天的信", "speaker": "letter", "emotion": "neutral",
		"text": "一封發光的信從雲海飄上來。信封上寫著：「給今晚的我」。\n寄件日期：明天早上。\n字跡和你一模一樣——但你不記得自己會寫字。",
		"options": [
			{"text": "打開來讀（-5 最大夢光）", "effects": [{"op": "max_hp", "n": -5}, {"op": "perk", "rarity": "rare"}, {"op": "clue"}],
				"result": "信封裡夾著一件來自明天的信物。最後一行字跡潦草：\n「不要去找第零號夢。」"},
			{"text": "把它折成紙船放走（+25 月幣）", "effects": [{"op": "gold", "n": 25}],
				"result": "紙船漂走時掉下幾枚月幣。明天的你大概會很生氣。"},
			{"text": "回信：「我是誰？」", "effects": [{"op": "clue"}, {"op": "meta_flag", "key": "replied_future"}],
				"result": "信紙在你手中化成星光。光點排成一個數字：0。"},
		],
	},
	"ten_year_report": {
		"title": "老月要你背出守夢人誓詞", "speaker": "wang", "emotion": "angry",
		"text": "老月：「每個守夢人都要背得出三百年前的誓詞。背。」\n你今晚才醒來。\n老月：「我不聽藉口，我只聽誓詞。」",
		"options": [
			{"text": "熬夜背完（-12 夢光，+75 月幣）", "effects": [{"op": "hp", "n": -12}, {"op": "gold", "n": 75}],
				"result": "你用不存在的記憶背出了一字不差的誓詞。老月：「嗯。及格。」"},
			{"text": "在夢裡偷看答案（-4 夢光）", "effects": [{"op": "hp", "n": -4}, {"op": "perk", "id": "glitch_crystal"}],
				"result": "你過關了。但夢境裂開一道縫，掉出一顆發光的清醒水晶。"},
			{"text": "「三百年前……我還不存在。」", "cond": {"clues": 1}, "effects": [{"op": "perk", "id": "rewrite_manual"}],
				"result": "老月沉默了很久。\n「……名冊上第零號是空白的。你說得對。那誓詞也還沒寫。」\n他偷偷塞給你一本破舊的書。"},
			{"text": "隨便念一段", "effects": [{"op": "hp", "n": -5}],
				"result": "老月：「這是什麼？……算了，就當你背過了。」"},
		],
	},
}

const VISITORS := {
	"xiaoyin": {
		"title": "小燈的燈芯打結了", "speaker": "xiaoyin", "emotion": "sad",
		"text": "小燈從你的斗篷裡飄出來，光一閃一閃的。\n「嗚……燈、燈芯打結了……幫我解開……」",
		"options": [
			{"text": "小心地把燈芯解開（-3 夢光）", "effects": [{"op": "hp", "n": -3}, {"op": "upgrade_choice"}],
				"result": "小燈亮得像顆小太陽：「謝謝！我幫你把一件裝備照得更亮！要哪個都可以喔！」"},
			{"text": "拍拍它", "effects": [{"op": "heal", "n": 8}], "result": "小燈發出舒服的嗡嗡聲，暖暖的光讓你恢復了一些夢光。"},
		],
	},
	"meow_lawyer": {
		"title": "墨墨的深夜交易", "speaker": "meow", "emotion": "smug",
		"text": "夜貓商人墨墨坐在一疊打包好的夢上，尾巴輕輕晃動。\n「喵。要不要做筆交易？價格很公道——對我來說。」",
		"options": [
			{"text": "付 60 月幣", "cond": {"gold": 60}, "effects": [{"op": "gold", "n": -60}, {"op": "perk", "rarity": "uncommon"}],
				"result": "「成交。」墨墨從毛裡掏出一件夢之信物。你不想知道它之前放在哪。"},
			{"text": "幫墨墨送貨（-6 夢光，+40 月幣）", "effects": [{"op": "hp", "n": -6}, {"op": "gold", "n": 40}],
				"result": "你飛過 9 條街送一個包好的美夢。「喵。速度普通，但我付錢。」"},
			{"text": "「我再考慮看看。」", "effects": [], "result": "「喵。這筆交易，我等到天亮為止。」"},
		],
	},
}

static func get_event(id: String) -> Dictionary:
	if EVENTS.has(id):
		return EVENTS[id].duplicate(true)
	if VISITORS.has(id):
		return VISITORS[id].duplicate(true)
	return {}

## Resolve text/options against meta flags.
static func resolved(id: String, flags: Dictionary) -> Dictionary:
	var ev := get_event(id)
	for v in ev.get("variants", []):
		if flags.get(v["if_flag"], false):
			ev["text"] = v["text"]
			ev["options"] = v["options"]
			break
	ev.erase("variants")
	ev["id"] = id
	return ev
