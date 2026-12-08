extends SceneTree
## Generates docs/DATA.md (tools, customers, perks, rewrite rules, events) straight from the game data,
## and exports every pixel-art sprite/icon to docs/art/*.png (4x, nearest).
## Usage: godot --headless --path . -s res://tools/gen_docs.gd

const Desk = preload("res://src/data/desk.gd")
const Events = preload("res://src/data/events.gd")
const Loc = preload("res://src/data/loc.gd")
const PixelArt = preload("res://src/art/pixel_art.gd")

func _initialize() -> void:
	Loc.lang = "zh"
	var md := PackedStringArray()
	md.append("# 遊戲資料表 · Game Data\n")
	md.append("> 本檔由 `tools/gen_docs.gd` 從 `src/data/*.gd` 自動產生，請勿手動編輯。\n> Generated from the game data — do not edit by hand.\n")
	_tools(md)
	_customers(md)
	_perks(md)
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

func _tools(md: PackedStringArray) -> void:
	md.append("## 工具 Tools（%d 個）\n" % Desk.TOOLS.size())
	md.append("| ID | 名稱 | English | 冷卻 Lv1/2/3（秒） | 說明 |")
	md.append("|---|---|---|---|---|")
	for id in Desk.TOOL_ORDER:
		var t: Dictionary = Desk.TOOLS[id]
		md.append("| `%s` | %s | %s | %s | %s |" % [id, t["name"], t["name_en"], "/".join(t["cd"].map(func(x): return str(x))), _cell(t["desc"])])
	md.append("")

func _customers(md: PackedStringArray) -> void:
	md.append("## 客戶 Customers（%d 種）\n" % Desk.CUSTOMERS.size())
	md.append("| ID | 名稱 | English | 耐心（秒） | 需求數 | 分數倍率 | 特性 |")
	md.append("|---|---|---|---|---|---|---|")
	for id in Desk.CUSTOMERS:
		var c: Dictionary = Desk.CUSTOMERS[id]
		md.append("| `%s` | %s | %s | %s | %d–%d | ×%s | %s |" % [id, c["name"], c["name_en"], str(c["patience"]), int(c["needs"][0]), int(c["needs"][1]), str(c["score"]), _cell(c["tip"])])
	md.append("")

func _perks(md: PackedStringArray) -> void:
	md.append("## 辦公小物 Perks（%d 個）\n" % Desk.PERKS.size())
	md.append("| ID | 名稱 | English | 稀有度 | 流派 | 效果 |")
	md.append("|---|---|---|---|---|---|")
	for r in ["starter", "common", "uncommon", "rare"]:
		for id in Desk.perk_pool(r):
			var p: Dictionary = Desk.PERKS[id]
			md.append("| `%s` | %s | %s | %s | %s | %s |" % [id, p["name"], p["name_en"], r, p.get("track", "—"), _cell(p["desc"])])
	md.append("")

func _rules(md: PackedStringArray) -> void:
	md.append("## 現實改寫 Reality Rewrites（%d 條）\n" % Desk.RULES.size())
	md.append("| ID | 名稱 | English | 效果 |")
	md.append("|---|---|---|---|")
	for id in Desk.RULES:
		var r: Dictionary = Desk.RULES[id]
		md.append("| `%s` | %s | %s | %s |" % [id, r["name"], r["name_en"], _cell(r["desc"])])
	md.append("")

func _events(md: PackedStringArray) -> void:
	md.append("## 事件 Events（%d 個）\n" % Events.EVENTS.size())
	for id in Events.EVENTS:
		var ev: Dictionary = Events.EVENTS[id]
		md.append("- **%s** `%s` — %s 個選項%s" % [ev.get("title", id), id, ev.get("options", []).size(),
			("；有跨局記憶變體" if ev.has("variants") else "")])
	md.append("")
