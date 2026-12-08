extends RefCounted
## Story scenes. Each line: [speaker, emotion, zh, en]
## Speakers: player, xiaoyin, wang, meow, monday, system. Emotions: neutral, happy, angry, sad, shock, smug

const SPEAKERS := {
	"player": ["無名員工", "Nameless Employee"],
	"xiaoyin": ["小印", "Lil' Print"],
	"wang": ["王主任", "Director Wang"],
	"meow": ["喵律師", "Attorney Meow"],
	"monday": ["永恆星期一", "The Eternal Monday"],
	"system": ["宇宙服務管理局", "Universal Service Authority"],
	"vending": ["自動販賣機", "Vending Machine"],
	"dog": ["柴犬原告", "Shiba (Plaintiff)"],
	"copier": ["大型影印機", "Big Copier"],
	"letter": ["來自未來的信", "Letter From The Future"],
}

const SCENES := {
	"intro": [
		["system", "neutral", "【全宇宙公告】近期系統偶有異常，請同仁保持正常作業。造成不便，敬請見諒。", "[ALL-UNIVERSE NOTICE] The system is experiencing occasional anomalies. Please continue working normally. We apologize for any inconvenience."],
		["xiaoyin", "happy", "喀喀……啊！新同事！你好你好，我是小印，這層樓的印表機！雖然常常卡紙！", "Ka-chk... oh! A new coworker! Hi hi, I'm Lil' Print, this floor's printer! I jam a lot!"],
		["player", "neutral", "……你好。請問這裡是？", "...Hello. Where am I?"],
		["xiaoyin", "neutral", "宇宙服務管理局，時間管理部！太陽升起、星期一、遲到，全部歸我們管喔。", "Universal Service Authority, Department of Time Management! Sunrises, Mondays, being late — all ours."],
		["wang", "neutral", "你就是新來的？識別證拿出來。", "You're the new hire? Badge."],
		["wang", "shock", "……「員工資料不存在，但已完成到職程序」？", "...\"Employee record not found. Onboarding complete\"?"],
		["wang", "neutral", "算了。系統說你存在，你就存在。KPI 也是。", "Whatever. If the system says you exist, you exist. Same goes for KPIs."],
		["wang", "angry", "所有積壓了幾十億年的客訴剛剛同時重新開啟。星期一拒絕結束。去處理。", "Every complaint backlogged for billions of years just reopened at once. Monday refuses to end. Go handle it."],
		["xiaoyin", "happy", "小提示！用卡牌處理案件。注意上面的「現實崩壞指數」——崩壞越高，某些卡越強，但現實也越危險喔！", "Tip! Handle cases with cards. Watch the REALITY GLITCH meter — higher glitch powers up some cards, but reality gets dangerous!"],
		["xiaoyin", "neutral", "崩壞到 100 的話……現實會重寫。你可以選一條新的宇宙規則。很酷吧？好像不應該很酷。", "If it hits 100... reality rewrites. You get to pick a new law of the universe. Cool, right? It probably shouldn't be cool."],
		["xiaoyin", "neutral", "還有，每個客訴者都有「案件訴求」。滿足它，他們會暫時冷靜下來，還有獎金！", "Also, every complainant has a COMPLAINT. Satisfy it and they calm down for a bit — plus bonus pay!"],
		["player", "neutral", "（我的案件清單最上面，有一筆奇怪的紀錄：案件 000000。處理人員：無名員工。）", "(At the top of my case list is a strange entry: Case 000000. Handler: Nameless Employee.)"],
	],
	"boss_pre": [
		["monday", "angry", "又是你。上一個星期一也是你。下一個星期一，還是你。", "You again. Last Monday it was you. Next Monday, still you."],
		["player", "neutral", "我才到職三天。", "I've only worked here three days."],
		["monday", "smug", "三天？在我這裡，每一天都是同一天。", "Three days? Here, every day is the same day."],
		["xiaoyin", "shock", "小心！它會讓整週重來！不過……如果現實被重寫，它的「重複」就會被打斷！", "Careful! It resets the whole week! But... if reality gets rewritten, its loop breaks!"],
	],
	"boss_post": [
		["monday", "sad", "……星期二。原來，星期二是這種顏色。", "...Tuesday. So this is what Tuesday looks like."],
		["wang", "neutral", "時間管理部，異常排除率 100%。很好。KPI 達成。", "Dept. of Time Management: 100% anomalies resolved. Good. KPI met."],
		["wang", "neutral", "……對了。案件 000000 的處理期限，是你到職的那一天。", "...By the way. The deadline on Case 000000 is the day you were hired."],
		["wang", "shock", "而建立日期，是宇宙誕生之前。", "And its creation date is before the universe began."],
		["xiaoyin", "sad", "喀……喀……小印的資料庫裡，也找不到你耶。", "Ka... chk... I can't find you in my database either."],
		["meow", "smug", "喵。下一站是生物申訴部。那裡的客戶……比較會咬人。", "Meow. Next stop: Department of Biological Grievances. The clients there... bite."],
		["system", "neutral", "【第一部門通關】生物申訴部將在後續更新中開放。感謝您的耐心。", "[DEPARTMENT 1 CLEARED] The Dept. of Biological Grievances opens in a future update. Thank you for your patience."],
	],
	"defeat": [
		["wang", "angry", "績效考核：不及格。", "Performance review: FAILED."],
		["wang", "neutral", "……不過系統顯示你明天還會來上班。人事部也搞不懂為什麼。", "...But the system says you'll be back tomorrow. HR doesn't understand it either."],
	],
}

static func speaker_name(id: String, lang: String) -> String:
	var arr: Array = SPEAKERS.get(id, [id, id])
	return arr[1] if lang == "en" else arr[0]
