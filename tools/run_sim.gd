extends SceneTree
## Run-level balance probe: godot --headless --path . -s res://tools/run_sim.gd
## Profiles = [think s, tap error px, judgement] for novice / average / skilled players.

func _initialize() -> void:
	var T = load("res://tests/test_run.gd").new()
	T.runner = self
	var n := int(OS.get_environment("SIM_N")) if OS.get_environment("SIM_N") != "" else 16
	for prof in [[0.5, 100.0, 0.35], [0.38, 70.0, 0.55], [0.28, 45.0, 0.8]]:
		var wins := 0
		var fl := 0
		for s in n:
			var r: Dictionary = T.sim_run(3000 + s * 7, ["enforce", "negotiate", "exploit", "device"][s % 4], {"think": prof[0], "err": prof[1], "skill": prof[2]})
			if r["won"]: wins += 1
			fl += int(r["floor"])
		print("think %.2f err %3d skill %.2f: wins %d/%d avg floor %.1f" % [prof[0], prof[1], prof[2], wins, n, fl / float(n)])
	quit()

func check(_c, _m) -> void:
	pass
