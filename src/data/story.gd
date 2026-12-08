extends RefCounted
## Story scenes. Each line: [speaker, emotion, zh, en]
## World: 眠城 (Somnia), a city floating on a sea of clouds. The Dream Lighthouse at its centre keeps
## every sleeper's dreams safe. Tonight its lens cracked; nightmares are swelling into giants.
## Speaker ids are kept from earlier builds (sprites are keyed by them): player = 星羽, xiaoyin = 小燈,
## wang = 老月, meow = 墨墨, monday = 永夜之王, system = 燈塔之聲.

const SPEAKERS := {
	"player": ["星羽", "Wren"],
	"xiaoyin": ["小燈", "Lumi"],
	"wang": ["守塔人老月", "Keeper Old Moon"],
	"meow": ["夜貓商人墨墨", "Momo the Night Merchant"],
	"monday": ["永夜之王", "King of Endless Night"],
	"system": ["燈塔之聲", "Voice of the Lighthouse"],
	"vending": ["許願販賣機", "Wishing Machine"],
	"dog": ["夢遊柴犬", "Sleepwalking Shiba"],
	"copier": ["印夢機", "Dream Copier"],
	"letter": ["來自明天的信", "Letter From Tomorrow"],
}

const SCENES := {
	"intro": [
		["system", "neutral", "【燈塔之聲】鏡片……裂了。光，正在變弱。", "[LIGHTHOUSE] The lens... has cracked. The light is fading."],
		["xiaoyin", "happy", "你醒啦！我是燈靈小燈。這裡是眠城，一座漂在雲海上的城市。", "You're awake! I'm Lumi, a lantern spirit. This is Somnia, a city floating on a sea of clouds."],
		["wang", "shock", "……在燈塔台階上醒來，還披著星光斗篷？三百年沒見過新的守夢人了。", "...Waking on the lighthouse steps, wearing a starlight cloak? No new Warden in three hundred years."],
		["wang", "angry", "沒時間解釋。全城的惡夢從睡夢裡爬了出來，膨脹成巨人，正往燈塔走。燈一熄，眠城就再也醒不過來。", "No time to explain. Every nightmare in the city crawled out of its sleeper and swelled into a giant. They're marching on the Lighthouse. If the light dies, Somnia never wakes."],
		["xiaoyin", "happy", "斗篷讓你能飛！衝過巨夢身上發光的「夢核」就能淨化它們。我會一步一步教你！", "The cloak lets you fly! Slash through the glowing CORES on the giants to purify them. I'll show you step by step!"],
		["player", "neutral", "（我想不起自己是誰。只記得一個數字：第零號夢。）", "(I can't remember who I am. Only a number: Dream Zero.)"],
	],
	"boss_pre": [
		["monday", "smug", "小守夢人。你知道每個人為什麼都會醒來嗎？因為燈塔在叫他們。", "Little Warden. Do you know why everyone wakes? Because the Lighthouse calls them."],
		["monday", "angry", "我只是讓它安靜。沒有早晨，就沒有遲到、考試、煩惱。只有永遠的夜。", "I only want it quiet. No morning: no being late, no exams, no worries. Only endless night."],
		["player", "neutral", "可是夢裡也沒有明天。", "But dreams have no tomorrow."],
		["xiaoyin", "shock", "小心！它會把整座城拉回夜裡！不過……只要夢境崩壞到極限，你就能改寫它的法則！", "Careful! It drags the whole city back into night! But if the dream collapses far enough, you can rewrite its laws!"],
	],
	"boss_post": [
		["monday", "sad", "……光。原來早晨是這種顏色。", "...Light. So this is the colour of morning."],
		["wang", "neutral", "鏡片的裂痕止住了。第一夜，守住了。", "The crack in the lens has stopped. The first night is held."],
		["wang", "neutral", "……星羽。守夢人名冊上，第零號的名字一直是空白的。", "...Wren. In the Wardens' register, entry zero has always been blank."],
		["wang", "shock", "名冊比眠城還要古老。而墨水，是今晚才乾的。", "The register is older than Somnia. And the ink dried tonight."],
		["xiaoyin", "sad", "所以……你是燈塔夢見的人嗎？", "So... are you someone the Lighthouse dreamed?"],
		["meow", "smug", "喵。下一章是「雲海之下」。那裡的夢……比較深。", "Meow. Next chapter: Beneath the Cloud Sea. The dreams there... run deeper."],
		["system", "neutral", "【第一章完】「雲海之下」將在後續更新中開放。感謝你守住了這一夜。", "[CHAPTER 1 COMPLETE] Beneath the Cloud Sea opens in a future update. Thank you for holding the night."],
	],
	"defeat": [
		["wang", "sad", "燈……暗下去了。", "The light... has gone dark."],
		["xiaoyin", "neutral", "別怕。每個夜晚都會再來一次——你也會。", "Don't be afraid. Every night comes again, and so will you."],
	],
}

static func speaker_name(id: String, lang: String) -> String:
	var arr: Array = SPEAKERS.get(id, [id, id])
	return arr[1] if lang == "en" else arr[0]
