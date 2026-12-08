extends "res://src/ui/screens/screen_base.gd"

const CardView = preload("res://src/ui/widgets/card_view.gd")
const Cards = preload("res://src/data/cards.gd")

func build() -> void:
	Audio.music("office")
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
	hv.add_child(UI.wrap_label("「歡迎光臨。本福利社接受薪資、靈魂與加班時數。目前僅限薪資。」" if Loc.lang != "en" else "\"Welcome. We accept pay, souls and overtime hours. Pay only, currently.\"", 17, UI.C_DIM))
	head.add_child(hv)
	vb.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 16)
	scroll.add_child(inner)
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	inner.add_child(grid)
	var gold := int(Game.run.data["gold"])
	var csize := Vector2(160, 228)
	for item in stock["cards"]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		var cv = CardView.new()
		cv.setup({"id": item["id"], "up": false}, csize)
		var price := int(item["price"])
		var affordable: bool = gold >= price and not item["sold"]
		cv.playable = affordable
		cv.refresh()
		if item["sold"]:
			cv.modulate.a = 0.25
		var it: Dictionary = item
		cv.tapped.connect(func(_v): _buy_card(it))
		box.add_child(cv)
		box.add_child(UI.label(Loc.t("sold_out") if item["sold"] else "$ %d" % price, 20, UI.C_GOLD if affordable else UI.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
		grid.add_child(box)
	var services := HFlowContainer.new()
	services.alignment = FlowContainer.ALIGNMENT_CENTER
	services.add_theme_constant_override("h_separation", 14)
	services.add_theme_constant_override("v_separation", 14)
	inner.add_child(services)
	for item in stock["relics"]:
		var info: Dictionary = Relics.INFO[item["id"]]
		var price2 := int(item["price"])
		var btn := Button.new()
		btn.icon = PixelArt.tex(info["icon"])
		btn.expand_icon = false
		btn.text = "%s\n%s" % [Loc.pick(info, "name"), Loc.t("sold_out") if item["sold"] else "$ %d" % price2]
		btn.add_theme_font_size_override("font_size", 18)
		btn.custom_minimum_size = Vector2(240, 80)
		btn.disabled = item["sold"] or gold < price2
		var it2: Dictionary = item
		btn.pressed.connect(func(): _buy_relic(it2))
		var info_btn := UI.button("?", func():
			Overlays.info(overlay_parent(), Loc.pick(info, "name"), Loc.pick(info, "desc"), info["icon"]), 18)
		var hb := HBoxContainer.new()
		hb.add_child(btn)
		hb.add_child(info_btn)
		services.add_child(hb)
	var rm := UI.button("%s  $%d" % [Loc.t("remove_card"), int(stock["remove_cost"])], func(): _remove(stock), 18)
	rm.disabled = stock["removed"] or gold < int(stock["remove_cost"])
	services.add_child(rm)
	var heal_txt := ("Coffee refill (+15 HP)  $%d" if Loc.lang == "en" else "咖啡續杯（+15 生命）  $%d") % int(stock["heal_cost"])
	var hl := UI.button(heal_txt, func(): _heal(stock), 18)
	hl.disabled = stock["healed"] or gold < int(stock["heal_cost"])
	services.add_child(hl)
	var leave := UI.button(Loc.t("leave"), func(): Game.node_done(), 24, Color("2f6f5a"))
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(leave)

func _buy_card(item: Dictionary) -> void:
	var price := int(item["price"])
	if item["sold"] or int(Game.run.data["gold"]) < price:
		Audio.sfx("error")
		return
	Game.run.data["gold"] = int(Game.run.data["gold"]) - price
	item["sold"] = true
	Game.run.add_card(item["id"])
	Audio.sfx("coin")
	Game.save_run()
	rebuild()

func _buy_relic(item: Dictionary) -> void:
	var price := int(item["price"])
	if item["sold"] or int(Game.run.data["gold"]) < price:
		return
	Game.run.data["gold"] = int(Game.run.data["gold"]) - price
	item["sold"] = true
	Game.run.data["relics"].append(item["id"])
	Audio.sfx("coin")
	Game.save_run()
	rebuild()

func _remove(stock: Dictionary) -> void:
	Overlays.deck_picker(overlay_parent(), Game.run.data["deck"], Loc.t("choose_remove"), func(idx):
		Game.run.remove_card(idx)
		Game.run.data["gold"] = int(Game.run.data["gold"]) - int(stock["remove_cost"])
		stock["removed"] = true
		Audio.sfx("printer_jam")
		Game.save_run()
		rebuild())

func _heal(stock: Dictionary) -> void:
	Game.run.data["gold"] = int(Game.run.data["gold"]) - int(stock["heal_cost"])
	stock["healed"] = true
	Game.run.heal(15)
	Audio.sfx("heal")
	Game.save_run()
	rebuild()
