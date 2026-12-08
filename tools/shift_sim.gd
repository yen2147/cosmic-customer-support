extends SceneTree
## Quick balance probe: godot --headless --path . -s res://tools/shift_sim.gd
const Shift = preload("res://src/core/shift.gd")
const Bot = preload("res://src/core/desk_bot.gd")

func _initialize() -> void:
	for kind in ["battle", "elite", "boss"]:
		for fl in [1, 5, 9]:
			for prof in [[0.6, 0.1], [0.45, 0.06], [0.35, 0.03]]:
				var tot := {"score": 0, "stars": 0, "met": 0, "stress": 0, "served": 0, "angry": 0, "combo": 0}
				var n := 20
				for s in n:
					var sh = Shift.new({"kind": kind, "floor": fl, "seed": s * 31 + fl, "hp": 999, "max_hp": 999})
					var res: Dictionary = Bot.play(sh, prof[0], prof[1], s)
					tot["score"] += int(res["score"]); tot["stars"] += int(res["stars"]); tot["met"] += 1 if res["met"] else 0
					tot["stress"] += int(res["stress"]); tot["served"] += int(res["served"]); tot["angry"] += int(res["angry"]); tot["combo"] += int(res["max_combo"])
				var sh2 = Shift.new({"kind": kind, "floor": fl})
				print("%-6s F%d think%.2f | score %5d stars %.1f met %3d%% served %4.1f/%d angry %4.1f stress %4.1f combo %4.1f  targets %s" % [kind, fl, prof[0],
					tot["score"] / n, tot["stars"] / float(n), tot["met"] * 100 / n, tot["served"] / float(n), sh2.quota_n, tot["angry"] / float(n), tot["stress"] / float(n), tot["combo"] / float(n), str(sh2.star_targets())])
	quit()
