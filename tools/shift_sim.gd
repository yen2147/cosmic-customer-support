extends SceneTree
## Quick balance probe: godot --headless --path . -s res://tools/shift_sim.gd
## Env SIM_KINDS=battle,elite  SIM_N=12
const Shift = preload("res://src/core/shift.gd")
const Bot = preload("res://src/core/swing_bot.gd")
const PROFILES := [[0.5, 100.0, 0.35], [0.38, 70.0, 0.55], [0.28, 45.0, 0.8]]

func _initialize() -> void:
	var kinds := (OS.get_environment("SIM_KINDS") if OS.get_environment("SIM_KINDS") != "" else "battle,elite,boss").split(",")
	var n := int(OS.get_environment("SIM_N")) if OS.get_environment("SIM_N") != "" else 12
	for kind in kinds:
		for fl in [1, 5, 9]:
			for prof in PROFILES:
				var tot := {"score": 0, "stars": 0, "met": 0, "stress": 0, "served": 0, "angry": 0, "combo": 0, "hits": 0}
				for s in n:
					var sh = Shift.new({"kind": kind, "floor": fl, "seed": s * 31 + fl, "hp": 999, "max_hp": 999})
					var res: Dictionary = Bot.play(sh, prof[0], prof[1], s, prof[2])
					tot["score"] += int(res["score"]); tot["stars"] += int(res["stars"]); tot["met"] += 1 if res["met"] else 0
					tot["stress"] += int(res["stress"]); tot["served"] += int(res["served"]); tot["angry"] += int(res["angry"]); tot["combo"] += int(res["max_combo"]); tot["hits"] += int(res["mistakes"])
				var sh2 = Shift.new({"kind": kind, "floor": fl})
				print("%-6s F%d think%.2f | score %5d stars %.1f met %3d%% served %4.1f/%d stomps %4.1f hits %4.1f stress %4.1f combo %4.1f  targets %s" % [kind, fl, prof[0],
					tot["score"] / n, tot["stars"] / float(n), tot["met"] * 100 / n, tot["served"] / float(n), sh2.quota_n, tot["angry"] / float(n), tot["hits"] / float(n), tot["stress"] / float(n), tot["combo"] / float(n), str(sh2.star_targets())])
	quit()
