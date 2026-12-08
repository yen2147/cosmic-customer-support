extends SceneTree
## Generates docs/DATA.md (cards, enemies, relics, rewrite rules, events) straight from the game data,
## and exports every pixel-art sprite/icon to docs/art/*.png (4x, nearest).
## Usage: godot --headless --path . -s res://tools/gen_docs.gd

const Cards = preload("res://src/data/cards.gd")
const Enemies = preload("res://src/data/enemies.gd")
const Relics = preload("res://src/data/relics.gd")
const Rewrites = preload("res://src/core/rewrites.gd")
const Events = preload("res://src/data/events.gd")
const Loc = preload("res://src/data/loc.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")

func _initialize() -> void:
	var md := PackedStringArray()
	md.append("# 遊戲資料表 · Game Data\n")
	md.append("> 本檔由 `tools/gen_docs.gd` 從 `src/data/*.gd` 自動產生，請勿手動編輯。\n> Generated from the game data — do not edit by hand.\n")
	_cards(md)
	_enemies(md)
	_relics(md)
	_rules(md)
	_events(md)
	var f := FileAccess.open("res://docs/DATA.md", FileAccess.WRITE)
	f.store_string("\n".join(md) + "\n")
	f.close()
	var n := PixelArt.export_all(ProjectSettings.globalize_path("res://docs/art"), 4)
	print("DATA.md written; exported %d art PNGs" % n)
	quit()

func _cell(s: String) -> String:
	return s.replace("\n", "<br>").replace("|", "\\|")

func _cards(md: PackedStringArray) -> void:
	Loc.lang = "zh"
	var ids: Array = Cards.CARDS.keys()
	var order := {"starter": 0, "common": 1, "uncommon": 2, "rare": 3, "junk": 4}
	var types := ["enforce", "negotiate", "exploit", "device", "junk"]
	var counts := {}
	for id in ids:
		var t: String = Cards.CARDS[id].get("type", "junk")
		counts[t] = int(counts.get(t, 0)) + 1
	md.append("## 卡牌 Cards（%d 張）\n" % ids.size())
	var summary := PackedStringArray()
	for t in types:
		summary.append("%s %d" % [Loc.type_name(t), int(counts.get(t, 0))])
	md.append("各類型數量：" + " · ".join(summary) + "\n")
	for t in types:
		var group: Array = ids.filter(func(i): return Cards.CARDS[i].get("type", "junk") == t)
		if group.is_empty():
			continue
		group.sort_custom(func(a, b): return int(order.get(Cards.CARDS[a].get("rarity", "junk"), 9)) < int(order.get(Cards.CARDS[b].get("rarity", "junk"), 9)))
		md.append("### %s\n" % Loc.type_name(t))
		md.append("| ID | 名稱 | English | 稀有度 | 費用 | 效果 | 升級後 |")
		md.append("|---|---|---|---|---|---|---|")
		for id in group:
			var d: Dictionary = Cards.get_def(id, false)
			var u: Dictionary = Cards.get_def(id, true)
			var cost := "X" if int(d.get("cost", 0)) < 0 else str(d.get("cost", 0))
			md.append("| `%s` | %s | %s | %s | %s | %s | %s |" % [id, d["name"], d.get("name_en", ""), d.get("rarity", ""), cost,
				_cell(Loc.card_text(d, null, null)), _cell(("[%s] " % u.get("cost", 0)) + Loc.card_text(u, null, null))])
		md.append("")

func _enemies(md: PackedStringArray) -> void:
	md.append("## 敵人 Enemies（%d 種）\n" % Enemies.ENEMIES.size())
	md.append("| ID | 名稱 | 案件 | HP | 行動 | 案件訴求（條件 → 滿足方式） |")
	md.append("|---|---|---|---|---|---|")
	for id in Enemies.ENEMIES:
		var e: Dictionary = Enemies.ENEMIES[id]
		var moves := PackedStringArray()
		for mid in e["moves"]:
			var m: Dictionary = e["moves"][mid]
			moves.append("%s（%s）" % [m.get("name", mid), m.get("intent", "")])
		var c: Dictionary = e.get("complaint", {})
		var hp: Array = e["hp"]
		md.append("| `%s` | %s<br>%s | %s | %d–%d | %s | 「%s」<br>→ %s |" % [id, e["name"], e.get("name_en", ""), e.get("case", ""), int(hp[0]), int(hp[1]),
			_cell("、".join(moves)), _cell(c.get("text", "")), _cell(c.get("hint", ""))])
	md.append("")
	md.append("### 遭遇組合 Encounters\n")
	for tier in Enemies.ENCOUNTERS:
		var groups := PackedStringArray()
		for g in Enemies.ENCOUNTERS[tier]:
			groups.append(" + ".join(PackedStringArray(g.map(func(x): return str(x)))))
		md.append("- **%s**：%s" % [tier, " ／ ".join(groups)])
	md.append("")

func _relics(md: PackedStringArray) -> void:
	md.append("## 遺物 Relics（%d 件）\n" % Relics.INFO.size())
	md.append("| ID | 名稱 | English | 稀有度 | 效果 |")
	md.append("|---|---|---|---|---|")
	for id in Relics.INFO:
		var r: Dictionary = Relics.INFO[id]
		md.append("| `%s` | %s | %s | %s | %s |" % [id, r["name"], r.get("name_en", ""), r.get("rarity", ""), _cell(r.get("desc", ""))])
	md.append("")

func _rules(md: PackedStringArray) -> void:
	md.append("## 現實重寫規則 Rewrite Rules（%d 條）\n" % Rewrites.INFO.size())
	md.append("| ID | 名稱 | English | 適合流派 | 效果 |")
	md.append("|---|---|---|---|---|")
	for id in Rewrites.INFO:
		var r: Dictionary = Rewrites.INFO[id]
		md.append("| `%s` | %s | %s | %s | %s |" % [id, r["name"], r.get("name_en", ""), r.get("arch", ""), _cell(r.get("desc", ""))])
	md.append("")

func _events(md: PackedStringArray) -> void:
	md.append("## 事件 Events（%d 個）\n" % Events.EVENTS.size())
	for id in Events.EVENTS:
		var ev: Dictionary = Events.EVENTS[id]
		md.append("- **%s** `%s` — %s 個選項%s" % [ev.get("title", id), id, ev.get("options", []).size(),
			("；有跨局記憶變體" if ev.has("variants") else "")])
	md.append("")
