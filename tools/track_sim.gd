extends SceneTree
## Per-specialty difficulty probe: godot --headless --path . -s res://tools/track_sim.gd
## Novice + average bots play N runs per track; prints win rate and average floor reached.

func _initialize() -> void:
	var T = load("res://tests/test_run.gd").new()
	T.runner = self
	var n := int(OS.get_environment("SIM_N")) if OS.get_environment("SIM_N") != "" else 8
	for tr in ["enforce", "negotiate", "exploit", "device"]:
		var wins := 0
		var fl := 0
		var runs := 0
		for prof in [[0.5, 100.0, 0.35], [0.38, 70.0, 0.55]]:
			for s in n:
				var r: Dictionary = T.sim_run(5000 + s * 11, tr, {"think": prof[0], "err": prof[1], "skill": prof[2]})
				runs += 1
				if r["won"]: wins += 1
				fl += int(r["floor"])
		print("%-10s wins %2d/%d  avg floor %.2f" % [tr, wins, runs, fl / float(runs)])
	quit()

func check(_c, _m) -> void:
	pass
