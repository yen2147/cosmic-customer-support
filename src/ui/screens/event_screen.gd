extends "res://src/ui/screens/screen_base.gd"

const Events = preload("res://src/data/events.gd")
const Story = preload("res://src/data/story.gd")
const Cards = preload("res://src/data/cards.gd")

var _ev: Dictionary = {}
var _result_text := ""
var _pending: Array = []
var _gained: Dictionary = {}

func build() -> void:
	Audio.music("office")
	var key: String = params.get("key", "")
	if _ev.is_empty():
		var eid: String = Game.run.event_for(key, params.get("type", "event"))
		_ev = Events.resolved(eid, Game.meta["flags"])
		# Resuming after a choice was already applied: show the outcome, never re-offer options.
		var done: Dictionary = Game.run.data.get("event_result", {})
		if _result_text == "" and str(done.get("key", "")) == key:
			_result_text = str(done.get("text", ""))
			_pending = Array(done.get("pending", []))
			if _result_text == "":
				_result_text = "…"
		Game.save_run()
	var vb := content_root(12)
	vb.add_child(top_bar())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 14)
	scroll.add_child(inner)
	var head: Container = HBoxContainer.new() if Platform.landscape else VBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	inner.add_child(head)
	var spk: String = _ev.get("speaker", "system")
	var portrait := UI.icon(spk if PixelArt.has_sprite(spk) else "system", 6.0)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.add_child(portrait)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 10)
	head.add_child(tv)
	tv.add_child(UI.label(Loc.t("special") if params.get("type", "") == "special" else Loc.t("event"), 16, UI.C_GLITCH))
	var title := UI.label(_ev.get("title", ""), 30, UI.C_ACCENT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(title)
	var panel := UI.panel(Color(0.08, 0.06, 0.14, 0.9))
	var text := UI.wrap_label(_ev.get("text", "") if _result_text == "" else _result_text, 20)
	panel.add_child(text)
	tv.add_child(panel)
	if Loc.lang == "en":
		tv.add_child(UI.wrap_label("(Event text is currently Traditional Chinese only — English coming soon.)", 14, UI.C_DIM))
	var opts := VBoxContainer.new()
	opts.add_theme_constant_override("separation", 10)
	inner.add_child(opts)
	if _result_text == "":
		for opt in _ev.get("options", []):
			var ok: bool = Game.run.option_available(opt, Game.meta)
			var label: String = opt["text"]
			if not ok:
				label += "  " + _cond_reason(opt.get("cond", {}))
			var btn := UI.button(label, func(): _choose(opt), 20)
			btn.disabled = not ok
			btn.custom_minimum_size = Vector2(0, 64)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			opts.add_child(btn)
	else:
		if not _gained.is_empty():
			for cid in _gained.get("cards", []):
				opts.add_child(UI.label(("+ Card: %s" if Loc.lang == "en" else "獲得卡牌：%s") % Loc.pick(Cards.CARDS[cid], "name"), 18, UI.C_GOOD))
			for rid in _gained.get("relics", []):
				opts.add_child(UI.label(("+ Item: %s" if Loc.lang == "en" else "獲得辦公小物：%s") % Loc.pick(Relics.INFO[rid], "name"), 18, UI.C_GOOD))
		var cont := UI.button(Loc.t("proceed"), _continue, 24, Color("2f6f5a"))
		cont.custom_minimum_size = Vector2(0, 64)
		opts.add_child(cont)

func _cond_reason(cond: Dictionary) -> String:
	if cond.has("gold"):
		return ("(need $%d)" if Loc.lang == "en" else "（需要 $%d）") % int(cond["gold"])
	if cond.has("negotiate_cards"):
		return ("(need %d Negotiate cards)" if Loc.lang == "en" else "（需要 %d 張協商談判卡）") % int(cond["negotiate_cards"])
	if cond.has("clues"):
		return "(??? )" if Loc.lang == "en" else "（？？？）"
	return ""

func _choose(opt: Dictionary) -> void:
	Audio.sfx("stamp")
	var res: Dictionary = Game.run.apply_effects(opt["effects"], Game.meta, params.get("key", "") + ":" + str(opt["text"].hash()))
	Game.save_meta()
	Game.save_run()
	_pending = res["pending"]
	_gained = res["gained"]
	_result_text = opt.get("result", "")
	_store_result()
	rebuild()

func _store_result() -> void:
	Game.run.data["event_result"] = {"key": params.get("key", ""), "text": _result_text, "pending": _pending.duplicate()}
	Game.save_run()

func _continue() -> void:
	if _pending.is_empty():
		Game.node_done()
		return
	_store_result()  # saved before popping, so quitting inside the picker re-offers it
	var p: String = _pending.pop_front()
	match p:
		"remove_choice":
			Overlays.deck_picker(overlay_parent(), Game.run.data["deck"], Loc.t("choose_remove"), func(idx):
				Game.run.remove_card(idx)
				Game.save_run()
				_continue())
		"upgrade_choice":
			Overlays.deck_picker(overlay_parent(), Game.run.data["deck"], Loc.t("choose_upgrade"), func(idx):
				Game.run.upgrade_card(idx)
				Game.save_run()
				_continue(), func(idx): return Game.run.can_upgrade(idx), true)
		"duplicate_choice":
			Overlays.deck_picker(overlay_parent(), Game.run.data["deck"], ("Choose a card to copy" if Loc.lang == "en" else "選擇要影印的卡"), func(idx):
				var c: Dictionary = Game.run.data["deck"][idx]
				Game.run.add_card(c["id"], c["up"])
				Game.save_run()
				_continue())
