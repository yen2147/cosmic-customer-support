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
		["system", "neutral", "【全宇宙公告】宇宙的規則出了點小問題。請同仁保持正常作業。", "[ALL-UNIVERSE NOTICE] The rules of the universe have a minor issue. Please keep working normally."],
		["xiaoyin", "happy", "喀喀！新同事你好！我是印表機小印。這裡是宇宙客服中心，負責處理全宇宙的客訴！", "Ka-chk! Hi, new coworker! I'm Lil' Print, the printer. This is Cosmic Customer Support. We handle the whole universe's complaints!"],
		["wang", "shock", "你就是新人？……「員工資料不存在，但已完成到職」？算了，系統說你存在就存在。", "You're the new hire? ...\"Employee record not found, onboarding complete\"? Whatever. If the system says you exist, you exist."],
		["wang", "angry", "幾十億年的客訴剛剛全部重開，還膨脹成好幾層樓高的巨人，正往這裡走過來。你的識別證可以當繩索用，去處理。", "Billions of years of complaints just reopened and swelled into building-sized GIANTS heading our way. Your ID lanyard works as a grappling rope. Go handle it."],
		["xiaoyin", "happy", "別怕，第一場我會在旁邊一步一步教你！", "Don't worry, I'll walk you through the first one step by step!"],
		["player", "neutral", "（我的案件清單最上面，有一筆奇怪的紀錄：案件 000000。處理人員：我。）", "(At the top of my case list is a strange entry: Case 000000. Handler: me.)"],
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
