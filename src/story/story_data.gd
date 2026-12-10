extends RefCounted
## Story mode: cast (both sides), playable heroes, chapters with their scripts and stage setup.
## Original setting. Theme: nobody is the villain — 眠城 and 夜岸 both only want to save their world.
##
## Script lines: [speaker_id, text]; speaker "" = narration; ["@bg", key] switches the backdrop
## (city | tower | dream | night | dawn).

const SAVE_PATH := "user://dream3d.cfg"

const CAST := {
	"xingyu": {"name": "星羽", "side": "眠城 · 守夜人", "col": Color(0.55, 0.9, 1.0),
		"hair": Color(0.2, 0.13, 0.1), "skin": Color(0.98, 0.84, 0.72), "outfit": Color(0.18, 0.36, 0.3), "style": "short",
		"bio": "眠城最年輕的守夜人，總想知道「為什麼」。\n心願：保護眠城的每一個人——後來，她想保護的變成了「每一個人」。"},
	"tieyan": {"name": "鐵岩", "side": "眠城 · 守夜人隊長", "col": Color(1.0, 0.72, 0.4),
		"hair": Color(0.62, 0.62, 0.66), "skin": Color(0.86, 0.67, 0.54), "outfit": Color(0.32, 0.22, 0.16), "style": "beard",
		"bio": "大家叫他岩叔，守夜三十年的老隊長。他知道燈塔的秘密，一直把愧疚藏在心裡。\n心願：讓年輕人不必揹起先人留下的重擔。"},
	"xiaoling": {"name": "小鈴", "side": "眠城 · 工匠", "col": Color(1.0, 0.85, 0.35),
		"hair": Color(0.92, 0.48, 0.2), "skin": Color(1.0, 0.87, 0.77), "outfit": Color(0.5, 0.3, 0.6), "style": "twin",
		"bio": "月光絲的發明者，能修好燈塔所有齒輪的天才。\n心願：做出一台讓誰都不必犧牲的機器。"},
	"xi": {"name": "汐", "side": "夜岸 · 夢行者", "col": Color(0.65, 0.7, 1.0),
		"hair": Color(0.85, 0.88, 0.98), "skin": Color(0.78, 0.8, 0.92), "outfit": Color(0.16, 0.18, 0.38), "style": "long",
		"bio": "來自夢海對岸的夜岸，能清醒地走進別人的夢。\n心願：讓夜岸的人醒來看見太陽——而且不想讓任何人受傷。"},
	"king": {"name": "永夜之王 · 暮川", "side": "夜岸 · 國王", "col": Color(0.75, 0.6, 1.0),
		"hair": Color(0.2, 0.18, 0.3), "skin": Color(0.62, 0.58, 0.78), "outfit": Color(0.24, 0.16, 0.4), "style": "crown",
		"bio": "夜岸之王，三個孩子的父親。為了帶領人民的夢走向光，他選擇讓自己永遠沉睡，化成最大的巨夢。\n他知道這會傷害別人，仍決定自己揹起這份罪。"},
	"sheep": {"name": "失眠羊", "side": "夜岸 · 巨夢", "col": Color(0.92, 0.88, 1.0),
		"hair": Color(0.95, 0.93, 0.98), "skin": Color(0.55, 0.5, 0.7), "outfit": Color(0.8, 0.78, 0.9), "style": "sheep",
		"bio": "夜岸孩子們的夢。在寒冷的長夜裡，哥哥姊姊一邊數羊一邊哄弟妹入睡，數著數著，羊就長大了。\n牠們不是來破壞的，只是想走向溫暖的地方。"},
	"clock": {"name": "遲到鬧鐘", "side": "夜岸 · 巨夢", "col": Color(1.0, 0.8, 0.5),
		"hair": Color(0.85, 0.62, 0.3), "skin": Color(0.95, 0.92, 0.82), "outfit": Color(0.6, 0.4, 0.2), "style": "clock",
		"bio": "夜岸鐘錶匠的夢。他們每天在日出的時刻上好發條，等一個永遠不來的早晨。\n指針全停在 4:12——三百年前最後一次日出的時間。"},
}

## Playable wardens. dmg/speed/gas/focus are multipliers; hp is added to the 100 base.
const HEROES := {
	"xingyu": {"dmg": 1.0, "speed": 1.0, "gas": 1.0, "focus": 1.0, "hp": 0,
		"cape": Color(0.18, 0.4, 0.32), "scarf": Color(0.8, 0.14, 0.18), "jacket": Color(0.16, 0.2, 0.38), "tag": "均衡：什麼都會一點"},
	"tieyan": {"dmg": 1.3, "speed": 0.92, "gas": 1.15, "focus": 1.0, "hp": 30,
		"cape": Color(0.3, 0.19, 0.11), "scarf": Color(0.88, 0.55, 0.16), "jacket": Color(0.4, 0.26, 0.16), "tag": "重擊：傷害高、夢光多，但慢又耗星塵"},
	"xiaoling": {"dmg": 0.85, "speed": 1.1, "gas": 0.85, "focus": 1.5, "hp": -10,
		"cape": Color(0.38, 0.22, 0.5), "scarf": Color(1.0, 0.8, 0.25), "jacket": Color(0.5, 0.3, 0.64), "tag": "靈巧：飛得快、子彈時間長，傷害低"},
}

## hero "" = the player picks. waves: same format as DreamWorld.WAVES.
## tower_k scales damage to the lighthouse; fast shortens every giant's wind-up.
## radio: wave index -> lines heard over the comms during that wave.
const CHAPTERS := [
	{
		"title": "第一章　守夜人", "sub": "星羽的第一次守夜", "hero": "xingyu",
		"waves": [[["sheep", 2]], [["sheep", 3]], [["sheep", 2], ["clock", 1]]],
		"tower_k": 0.8, "fast": 0.0, "unlock": ["sheep"],
		"pre": [
			["@bg", "city"],
			["", "夢海上漂著最後一座城——眠城。"],
			["", "城中央的夢燈塔日夜發光，擋住吞噬一切的「永夜」。"],
			["", "可是每到夜裡，海的那一頭，總會走來巨大的夢。"],
			["@bg", "tower"],
			["tieyan", "星羽，今晚是妳第一次正式守夜。"],
			["xingyu", "是，岩叔！月光絲和星塵罐都檢查過三遍了。"],
			["xiaoling", "我又幫妳把月光絲調緊了一點，勾得更穩喔。"],
			["tieyan", "記住規矩：巨夢的弱點在後頸的夢核。斬下去，它就會散成光。"],
			["xingyu", "散成光……它們會痛嗎？"],
			["tieyan", "……那不是守夜人該想的事。燈塔熄了，全城的人都會沉進永夜。"],
			["xiaoling", "來了！海面上有影子——是失眠羊！"],
			["xingyu", "星羽，出發！"],
		],
		"radio": {
			0: [["xiaoling", "失眠羊走得慢，繞到牠背後再斬！"]],
			1: [["tieyan", "別貪刀。被抓住就連按掙脫。"]],
			2: [["xiaoling", "那個圓圓的是遲到鬧鐘，動作很快，小心！"]],
		},
		"post": [
			["@bg", "tower"],
			["xiaoling", "天亮了！妳做到了，星羽！"],
			["tieyan", "嗯。比我第一次守夜好多了。"],
			["xingyu", "……岩叔，最後那隻失眠羊散掉的時候，我好像聽到歌聲。"],
			["xingyu", "很輕的搖籃曲，像有人在哄弟弟妹妹睡覺。"],
			["tieyan", "是風聲。累了就去睡吧。"],
			["", "星羽沒有說出口——那首歌，一直在她耳邊響到天亮。"],
		],
	},
	{
		"title": "第二章　遲到的鐘聲", "sub": "鐵岩親自出擊", "hero": "tieyan",
		"waves": [[["clock", 2]], [["clock", 3], ["sheep", 1]], [["clock", 3], ["sheep", 2]], [["clock", 4], ["sheep", 2]]],
		"tower_k": 1.0, "fast": 0.0, "unlock": ["clock"],
		"pre": [
			["@bg", "city"],
			["", "守夜的第七天。巨夢一夜比一夜多。"],
			["xiaoling", "岩叔，這週的紀錄我整理好了。遲到鬧鐘全部停在同一個時刻。"],
			["tieyan", "停住？"],
			["xiaoling", "四點十二分。每一隻的指針，都卡在四點十二分。"],
			["xingyu", "那是什麼時間？"],
			["xiaoling", "我查了燈塔的舊日誌……那是很久很久以前，「日出」的時間。"],
			["tieyan", "……今晚我親自上。星羽，妳在塔頂看著。"],
			["xingyu", "岩叔？"],
			["tieyan", "這種事，讓老骨頭來就好。"],
		],
		"radio": {
			0: [["tieyan", "鬧鐘們，排好隊，一個一個來。"]],
			1: [["xiaoling", "岩叔力氣大，一刀就夠，但星塵用得快喔！"]],
			3: [["xingyu", "岩叔，左邊又來了兩隻！"]],
		},
		"post": [
			["tieyan", "呼……結束了。"],
			["xingyu", "岩叔，你斬最後一隻的時候，停了一下。"],
			["tieyan", "牠的鐘響了。在散掉之前，響了一聲。"],
			["tieyan", "好像在說：「對不起，我又遲到了。」"],
			["xiaoling", "巨夢……會說話？"],
			["tieyan", "……把今晚的事忘了。誰都別寫進日誌。"],
		],
	},
	{
		"title": "第三章　夜岸的夢行者", "sub": "小鈴上場，陌生的聲音", "hero": "xiaoling",
		"waves": [[["sheep", 2], ["clock", 2]], [["sheep", 3], ["clock", 2]], [["clock", 4], ["sheep", 1]], [["sheep", 3], ["clock", 3]]],
		"tower_k": 1.0, "fast": 0.05, "unlock": ["xi"],
		"pre": [
			["@bg", "dream"],
			["", "那天夜裡，星羽在值班前打了個盹。"],
			["xi", "妳就是那個會飛的守夜人吧？"],
			["xingyu", "妳是誰？這裡是……我的夢？"],
			["xi", "我叫汐，從海的另一邊來——夜岸。那裡已經三百年沒有太陽了。"],
			["xi", "夜岸的人冷得醒不過來，只能一直睡。睡得太久，夢就會長大，自己走出去。"],
			["xingyu", "所以巨夢是……你們的夢？"],
			["xi", "它們在找光。整片夢海上，只剩你們的燈塔還亮著。"],
			["@bg", "tower"],
			["xiaoling", "星羽？星羽！醒醒，巨夢來了！今天換我上場！"],
			["xingyu", "……小鈴，斬的時候，小心一點。"],
			["xiaoling", "小心？我一直都很小心呀！"],
		],
		"radio": {
			0: [["xiaoling", "我飛得最快！子彈時間也撐得比較久！"]],
			2: [["xi", "（遠方傳來）拜託……讓它們過去就好……"]],
			3: [["xiaoling", "咦？剛剛那是誰在說話？"]],
		},
		"post": [
			["@bg", "dream"],
			["xi", "你們每淨化一個巨夢，夜岸就有一個人在黑暗裡醒來。"],
			["xi", "醒在冰冷的黑暗裡，哭著，然後再睡著，再作一次走向光的夢。"],
			["xingyu", "我不知道……我們只是想保護眠城。"],
			["xi", "我知道。所以我才來找妳。"],
			["xi", "去問問你們的燈塔，它的光是從哪裡來的。"],
		],
	},
	{
		"title": "第四章　借來的光", "sub": "燈塔的秘密", "hero": "",
		"waves": [[["sheep", 3], ["clock", 2]], [["clock", 4], ["sheep", 2]], [["sheep", 4], ["clock", 2]], [["clock", 5], ["sheep", 2]], [["sheep", 3], ["clock", 4]]],
		"tower_k": 1.25, "fast": 0.08, "unlock": [],
		"pre": [
			["@bg", "tower"],
			["xingyu", "岩叔。燈塔的光，是從哪裡來的？"],
			["tieyan", "……誰告訴妳的？"],
			["xingyu", "夜岸的人。"],
			["tieyan", "（沉默了很久）三百年前，眠城正在沉沒。"],
			["tieyan", "先人們造了這座燈塔，從夢海對岸「借」來了太陽的光。"],
			["tieyan", "他們說，等城穩了就還回去。可是城一旦離不開光，就再也沒人敢關燈。"],
			["xiaoling", "所以夜岸的永夜……是我們造成的？"],
			["tieyan", "守夜人隊長代代都知道。我也一樣，什麼都沒做。"],
			["tieyan", "關掉燈，眠城今晚就會沉。不關，夜岸永遠不會天亮。"],
			["xingyu", "那就找第三條路。"],
			["tieyan", "……今晚的巨夢特別多。先守住，再說。"],
		],
		"radio": {
			0: [["tieyan", "它們也知道了。今晚是拚上全部的夢。"]],
			2: [["xi", "星羽，對不起。我攔不住大家了。"]],
			4: [["xiaoling", "燈塔撐不了太久，要快！"]],
		},
		"post": [
			["@bg", "dream"],
			["xi", "王……他睡得更深了。"],
			["xi", "我們的王選擇永遠沉睡，讓他的夢變成最大的巨夢，帶大家走到燈塔。"],
			["xi", "他不是壞人。他只是想讓孩子們看一次日出。"],
			["xingyu", "我們也不是壞人。我們只是不想讓家沉進海裡。"],
			["xi", "……那下一個夜晚，在燈塔見吧。"],
			["xingyu", "嗯。我會想出辦法的。"],
		],
	},
	{
		"title": "終章　永夜之王", "sub": "最後一次守夜", "hero": "",
		"waves": [[["sheep", 2], ["clock", 2]], [["clock", 3], ["sheep", 3]], [["king", 1], ["sheep", 2], ["clock", 2]]],
		"tower_k": 1.1, "fast": 0.05, "unlock": ["king"],
		"pre": [
			["@bg", "night"],
			["king", "守夜的孩子們。"],
			["king", "我是夜岸之王，暮川。我的人民在黑暗裡睡了三百年。"],
			["king", "我不恨你們。你們的先人做了選擇，就像我今晚也做了選擇。"],
			["king", "我會拿回那道光。即使你們的城因此沉沒——我也會揹著這份罪活下去。"],
			["@bg", "tower"],
			["tieyan", "這是最後一夜了。"],
			["xiaoling", "燈塔的齒輪我改好了。只要讓它轉起來……"],
			["xingyu", "光就能同時照到兩邊。眠城和夜岸，輪流有白天、也有黑夜。"],
			["tieyan", "但要先讓那位王停下來，不然他會把燈塔整座拆掉。"],
			["xingyu", "我會讓他看見的。走吧——最後一次守夜！"],
		],
		"radio": {
			0: [["xi", "我會盡量讓大家走慢一點！"]],
			1: [["tieyan", "撐住，就快了！"]],
			2: [["king", "退下吧，孩子。這是我的人民最後的夢。"], ["xiaoling", "先斬兩肩的夢核！手臂停下來，後頸才會露出來！"]],
		},
		"post": [
			["@bg", "tower"],
			["", "永夜之王的身影，在光裡慢慢散開。"],
			["king", "……這道光，在轉動？"],
			["xingyu", "燈塔不會再只照眠城了。它會轉——一半的時間照這裡，一半照夜岸。"],
			["xiaoling", "兩邊都會有夜晚，也都會有早晨。"],
			["tieyan", "光是借來的，就該一起用。這是我們欠你們的。"],
			["king", "三百年……我的孩子們，終於能醒來了嗎。"],
			["xi", "王，回家吧。早上見。"],
			["@bg", "dawn"],
			["", "那一天，夢海兩岸同時看見了日出。"],
			["", "失眠羊不必再數羊，遲到鬧鐘終於準時響了。"],
			["", "而守夜人們，第一次在天亮之後，安心地睡著了。"],
			["", "——《夢境守望者：巨夢來襲》　完——"],
		],
	},
]

static func _cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return cfg

## Number of chapters cleared (chapter i is playable when i <= cleared()).
static func cleared() -> int:
	return int(_cfg().get_value("story", "cleared", 0))

static func mark_cleared(i: int) -> void:
	var cfg := _cfg()
	if i + 1 > int(cfg.get_value("story", "cleared", 0)):
		cfg.set_value("story", "cleared", i + 1)
		cfg.save(SAVE_PATH)

## Archive entries open: our three, plus whoever the cleared chapters introduced.
static func unlocked_cast() -> Array:
	var out := ["xingyu", "tieyan", "xiaoling"]
	for i in mini(cleared(), CHAPTERS.size()):
		for id in CHAPTERS[i]["unlock"]:
			out.append(id)
	return out

## Heroes you may pick on free-choice chapters / free mode: the three who have led a chapter.
static func unlocked_heroes() -> Array:
	var out := ["xingyu"]
	if cleared() >= 1:
		out.append("tieyan")
	if cleared() >= 2:
		out.append("xiaoling")
	return out
