extends RefCounted
## Random events (異常事件) and visitors. Data only; the run layer applies `effects`.
## Text variants: `variants` = [{if_flag: "...", text: ..., options: [...]}] — first matching variant replaces
## the base text/options. Flags live in META (persist across runs), so choices echo into future runs.
##
## Option fields: text, cond {gold, track, clues, flag}, effects [...], result (text after choosing)
## Run effect ops: gold{n} hp{n} heal{n} max_hp{n} perk{id} | perk{rarity} upgrade_random{n}
##   meta_flag{key} clue{} upgrade_choice{} (player picks a tool to upgrade)

const EVENTS := {
	"vending_raise": {
		"title": "自動販賣機要求加薪", "speaker": "vending", "emotion": "angry",
		"text": "一台自動販賣機橫在走廊中央，螢幕上的跑馬燈閃個不停：\n「本機已連續服務 3,650 天，未曾調薪。即日起罷工。」\n它的投幣孔看起來在咬牙切齒。",
		"options": [
			{"text": "幫它加薪（-30 薪資）", "cond": {"gold": 30}, "effects": [{"op": "gold", "n": -30}, {"op": "perk", "id": "auto_stamper"}, {"op": "meta_flag", "key": "vending_paid"}],
				"result": "販賣機感動到「叮咚」一聲，吐出一台迷你自動蓋章機——它決定加入你的團隊。"},
			{"text": "用力拍它一下", "effects": [{"op": "hp", "n": -5}, {"op": "gold", "n": 25}, {"op": "meta_flag", "key": "vending_hit"}],
				"result": "硬幣嘩啦啦掉出來。販賣機發出受傷的嗶聲。你的手也很痛。"},
			{"text": "【溫柔安撫】引用《宇宙機械勞基法》", "cond": {"track": "negotiate"}, "effects": [{"op": "perk", "id": "coffee_machine"}],
				"result": "你背出第 404 條。販賣機當場和解，附贈一台咖啡機當作調解紀念品。"},
			{"text": "繞路走開", "effects": [], "result": "你繞了 17 公尺的路。時間管理部的走廊比看起來還長。"},
		],
		"variants": [
			{"if_flag": "vending_paid", "text": "那台自動販賣機認出了你，螢幕亮起愛心：\n「是上次那位慷慨的同仁！本機目前工會福利良好，感謝您。」",
				"options": [
					{"text": "敘舊", "effects": [{"op": "heal", "n": 12}, {"op": "gold", "n": 15}], "result": "它請你喝了一罐「現實穩定劑（葡萄口味）」。"},
					{"text": "再贊助一次（-30 薪資）", "cond": {"gold": 30}, "effects": [{"op": "gold", "n": -30}, {"op": "perk", "rarity": "uncommon"}], "result": "它從底部吐出一件奇怪的辦公小物。"},
				]},
			{"if_flag": "vending_hit", "text": "自動販賣機一看到你就開始發抖，螢幕寫著：\n「請勿施暴。本機已投保。」",
				"options": [
					{"text": "道歉（-15 薪資）", "cond": {"gold": 15}, "effects": [{"op": "gold", "n": -15}, {"op": "heal", "n": 15}], "result": "它原諒了你，但從此飲料都比較冰。"},
					{"text": "再拍一下", "effects": [{"op": "hp", "n": -8}, {"op": "gold", "n": 35}], "result": "這次它掉出更多硬幣，還有一顆螺絲。"},
				]},
		],
	},
	"endless_meeting": {
		"title": "無止盡的會議", "speaker": "wang", "emotion": "neutral",
		"text": "會議室門口貼著：「第一季度檢討會議（第 8,452 次）」。\n裡面的人已經長出了鬍子。有些人是女的。\n王主任從投影幕後探出頭：「來得正好，坐。」",
		"options": [
			{"text": "參加到最後", "effects": [{"op": "hp", "n": -8}, {"op": "upgrade_random", "n": 2}],
				"result": "你撐過了 47 張投影片。雖然靈魂少了一塊，但兩件裝備變順手了。"},
			{"text": "假裝接電話溜走（-4 最大理智）", "effects": [{"op": "max_hp", "n": -4}, {"op": "perk", "rarity": "common"}],
				"result": "你溜出去了，順手摸走會議室的一件小物。但會議的一部分記憶永遠漏在你腦中。"},
			{"text": "宣布「這件事我們會後再議」（-3 理智）", "effects": [{"op": "hp", "n": -3}, {"op": "upgrade_choice"}],
				"result": "全場鼓掌。會議結束了。你用省下的時間好好保養了一件裝備。"},
		],
	},
	"dog_lawsuit": {
		"title": "狗狗提出訴訟", "speaker": "dog", "emotion": "angry",
		"text": "一隻柴犬遞給你一份起訴書。\n被告：「人類（全體）」\n罪名：「洗澡次數過多」\n牠很嚴肅。牠的領帶是真的。",
		"options": [
			{"text": "庭外和解（-40 薪資）", "cond": {"gold": 40}, "effects": [{"op": "gold", "n": -40}, {"op": "max_hp", "n": 6}],
				"result": "柴犬收下和解金，舔了你一下。你覺得自己更健康了。"},
			{"text": "上法庭辯護", "effects": [{"op": "hp", "n": -10}, {"op": "perk", "id": "undo_sticker"}],
				"result": "審判持續了三小時。喵律師全程睡覺，但最後一刻醒來贏了官司，還送你一疊防錯便利貼。"},
			{"text": "摸摸頭", "effects": [{"op": "heal", "n": 10}, {"op": "meta_flag", "key": "dog_friend"}],
				"result": "原告當庭撤回告訴：「好吧。摸頭可以抵銷三次洗澡。」"},
		],
		"variants": [
			{"if_flag": "dog_friend", "text": "那隻柴犬又來了。這次牠搖著尾巴，嘴裡叼著一份文件：\n「和解書（附帶禮物）」。",
				"options": [
					{"text": "收下禮物", "effects": [{"op": "perk", "rarity": "common"}, {"op": "heal", "n": 6}], "result": "禮物上有口水。但它是一件很好的辦公小物。"},
					{"text": "摸摸頭（加碼版）", "effects": [{"op": "max_hp", "n": 4}, {"op": "heal", "n": 4}], "result": "柴犬滿意地翻肚。宇宙的某個角落變得比較溫暖。"},
				]},
		],
	},
	"copier_vacation": {
		"title": "影印機要求休假", "speaker": "copier", "emotion": "sad",
		"text": "一台大型影印機貼了一張紙在自己身上：\n「本機申請特休 30 天。已連續影印 9 億張。」\n小印在你口袋裡小聲說：「……它是我表哥。」",
		"options": [
			{"text": "批准休假", "effects": [{"op": "perk", "id": "intern_helper"}, {"op": "meta_flag", "key": "copier_approved"}],
				"result": "影印機留下一個實習生給你：「我不在的時候，他會代班。」"},
			{"text": "駁回（+50 薪資）", "effects": [{"op": "gold", "n": 50}, {"op": "hp", "n": -4}, {"op": "meta_flag", "key": "copier_denied"}],
				"result": "你拿到了全勤獎金。影印機夾了你的手一下以示抗議。"},
		],
		"variants": [
			{"if_flag": "copier_approved", "text": "影印機度假回來了，曬得很黑，戴著墨鏡。\n「謝謝你上次批准我的假。我去了 1987 年的海邊。」",
				"options": [
					{"text": "收下伴手禮", "effects": [{"op": "perk", "id": "smile"}], "result": "它給你一架用 1987 年的報紙摺的紙飛機，上面畫著一個營業用微笑。"},
					{"text": "請它影印一本裝備手冊", "effects": [{"op": "upgrade_choice"}], "result": "「交給我。」它印得非常完美。"},
				]},
		],
	},
	"future_resignation": {
		"title": "未來的自己寄來辭職信", "speaker": "letter", "emotion": "neutral",
		"text": "一封信飄到你面前。信封上寫著：「給過去的我」。\n寄件日期：三年後。\n字跡和你一模一樣——但你不記得自己會寫字。",
		"options": [
			{"text": "打開來讀（-5 最大理智）", "effects": [{"op": "max_hp", "n": -5}, {"op": "perk", "rarity": "rare"}, {"op": "clue"}],
				"result": "信封裡夾著一件來自未來的辦公小物。最後一行字跡潦草：\n「不要打開案件 000000。」"},
			{"text": "直接碎掉（+25 薪資）", "effects": [{"op": "gold", "n": 25}],
				"result": "碎紙機給了你回收獎勵。未來的你大概會很生氣。"},
			{"text": "回信：「我是誰？」", "effects": [{"op": "clue"}, {"op": "meta_flag", "key": "replied_future"}],
				"result": "信紙在你手中自燃。灰燼排成一串數字：000000。"},
		],
	},
	"ten_year_report": {
		"title": "主管要求補交十年前的報表", "speaker": "wang", "emotion": "angry",
		"text": "王主任：「十年前的第三季報表呢？KPI 不會自己長出來。」\n你到職第三天。\n王主任：「我不想聽藉口。我只想聽數字。」",
		"options": [
			{"text": "熬夜補完（-12 理智，+75 薪資）", "effects": [{"op": "hp", "n": -12}, {"op": "gold", "n": 75}],
				"result": "你用不存在的記憶寫出了完美的報表。王主任：「嗯。及格。」"},
			{"text": "用系統漏洞偽造（-4 理智）", "effects": [{"op": "hp", "n": -4}, {"op": "perk", "id": "glitch_crystal"}],
				"result": "報表通過了。但螢幕裂開，掉出一顆發光的故障水晶。"},
			{"text": "「十年前……我還不存在。」", "cond": {"clues": 1}, "effects": [{"op": "perk", "id": "rewrite_manual"}],
				"result": "王主任沉默了很久。\n「……員工資料不存在。你說得對。那報表也不存在。很好，KPI 達成。」\n他偷偷塞給你一本破舊的手冊。"},
			{"text": "隨便交一份", "effects": [{"op": "hp", "n": -5}],
				"result": "王主任：「這是什麼？……算了，蓋章。」"},
		],
	},
}

const VISITORS := {
	"xiaoyin": {
		"title": "小印卡紙了", "speaker": "xiaoyin", "emotion": "sad",
		"text": "小印從你的口袋裡跳出來，發出「喀喀喀」的聲音。\n「嗚……卡、卡紙了……幫我拉一下……」",
		"options": [
			{"text": "小心地把紙拉出來（-3 理智）", "effects": [{"op": "hp", "n": -3}, {"op": "upgrade_choice"}],
				"result": "小印精神百倍：「謝謝！我幫你印一份裝備升級手冊！要哪個都可以喔！」"},
			{"text": "拍拍它", "effects": [{"op": "heal", "n": 8}], "result": "小印發出舒服的嗡嗡聲，順便吐出一張暖暖包。"},
		],
	},
	"meow_lawyer": {
		"title": "喵律師的特別交易", "speaker": "meow", "emotion": "smug",
		"text": "喵律師坐在一疊判例上，尾巴輕輕晃動。\n「喵。要不要簽個合約？條款很公平——對我來說。」",
		"options": [
			{"text": "支付顧問費（-60 薪資）", "cond": {"gold": 60}, "effects": [{"op": "gold", "n": -60}, {"op": "perk", "rarity": "uncommon"}],
				"result": "「成交。」喵律師從毛裡掏出一件辦公小物。你不想知道它之前放在哪。"},
			{"text": "幫喵律師跑腿（-6 理智，+40 薪資）", "effects": [{"op": "hp", "n": -6}, {"op": "gold", "n": 40}],
				"result": "你跑了 9 個樓層送一份文件。「喵。效率普通，但我付錢。」"},
			{"text": "「我再考慮看看。」", "effects": [], "result": "「喵。合約有效期限到宇宙熱寂為止。」"},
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
