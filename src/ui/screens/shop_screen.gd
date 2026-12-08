extends "res://src/ui/screens/screen_base.gd"
## 墨墨的夜市攤: buy trinkets and gear upgrades with Moon Coins, or recover Dream Light.

func build() -> void:
	Audio.music("office")
	var en := Loc.lang == "en"
	var key: String = params.get("key", "")
	var stock: Dictionary = Game.run.shop_stock(key)
	var vb := content_root(10)
	vb.add_child(top_bar())
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(UI.icon("vending", 4.0))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UI.label(Loc.t("shop"), 30, UI.C_GOLD))
	hv.add_child(UI.wrap_label("墨墨：「喵。歡迎光臨。本攤收月幣、美夢和做到一半的願望。今晚只收月幣。」" if not en else "Momo: \"Meow. Welcome. I take moon coins, sweet dreams and half-made wishes. Coins only tonight.\"", 17, UI.C_DIM))
	head.add_child(hv)
	vb.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	scroll.add_child(inner)
	var gold := int(Game.run.data["gold"])
	for item in stock["perks"]:
		_add_item(inner, {"type": "perk", "id": item["id"]}, item, gold)
	for item in stock["upgrades"]:
		if int(Game.run.data["tools"].get(item["id"], 1)) >= 3:
			item["sold"] = true
		_add_item(inner, {"type": "tool", "id": item["id"]}, item, gold)
	var heal_txt := ("Warm milk (+15 Dream Light)  $%d" if en else "熱牛奶（+15 夢光）  $%d") % int(stock["heal_cost"])
	var hl := UI.button(heal_txt, func(): _heal(stock), 20)
	hl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hl.custom_minimum_size = Vector2(0, 60)
	hl.disabled = stock["healed"] or gold < int(stock["heal_cost"])
	inner.add_child(hl)
	var leave := UI.button(Loc.t("leave"), func(): Game.node_done(), 24, Color("2f6f5a"))
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(leave)

func _add_item(parent: Control, c: Dictionary, item: Dictionary, gold: int) -> void:
	var price := int(item["price"])
	var it := item
	var b := choice_button(c, func(): _buy(c, it), price if not item["sold"] else -1)
	b.disabled = item["sold"] or gold < price
	if item["sold"]:
		b.modulate.a = 0.3
	elif gold < price:
		b.modulate.a = 0.6
	parent.add_child(b)

func _buy(c: Dictionary, item: Dictionary) -> void:
	var price := int(item["price"])
	if item["sold"] or int(Game.run.data["gold"]) < price:
		Audio.sfx("error")
		return
	Game.run.data["gold"] = int(Game.run.data["gold"]) - price
	item["sold"] = true
	Game.run.take_choice(c)
	Audio.sfx("coin")
	Game.save_run()
	rebuild()

func _heal(stock: Dictionary) -> void:
	Game.run.data["gold"] = int(Game.run.data["gold"]) - int(stock["heal_cost"])
	stock["healed"] = true
	Game.run.heal(15)
	Audio.sfx("heal")
	Game.save_run()
	rebuild()
