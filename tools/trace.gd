extends SceneTree
const Shift = preload("res://src/core/shift.gd")
const Bot = preload("res://src/core/swing_bot.gd")
func _initialize() -> void:
	var sh = Shift.new({"kind": "battle", "floor": 1, "seed": 5, "hp": 999, "max_hp": 999})
	var b = Bot.new(0.18, 20.0, 3)
	var k := 0
	while sh.phase != "done" and k < 1800:
		k += 1
		if sh.phase == "rewrite":
			sh.choose_rewrite(b.pick_rule(sh))
		b.update(sh, 1.0 / 30.0)
		sh.tick(1.0 / 30.0)
		for e in sh.events:
			if e["type"] in ["cut", "slow", "order", "hurt", "stomp", "resolve", "miss"]:
				print("%5.2f %s pos(%d,%d) v%d coffee%d" % [sh.t, e["type"], sh.pos.x, sh.pos.y, sh.speed(), sh.coffee], " ", e.get("at", ""))
		sh.events.clear()
		if k % 30 == 0:
			var gs := ""
			for g in sh.giants:
				gs += "[%s x%d pts%d] " % [g["id"], g["x"], sh.alive_points(g)]
			print("  t%.1f pos(%d,%d) hook%d hold%s %s" % [sh.t, sh.pos.x, sh.pos.y, sh.hook, sh.holding, gs])
	quit()
