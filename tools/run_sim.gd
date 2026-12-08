extends SceneTree
## Run-level balance probe: godot --headless --path . -s res://tools/run_sim.gd
const RunState = preload("res://src/core/run_state.gd")
const Bot = preload("res://src/core/desk_bot.gd")

func _initialize() -> void:
	var T = load("res://tests/test_run.gd").new()
	T.runner = self
	for prof in [[0.6, 0.10], [0.5, 0.07], [0.42, 0.05]]:
		var wins := 0
		var fl := 0
		var n := 24
		for s in n:
			var r: Dictionary = T.sim_run(3000 + s * 7, ["enforce", "negotiate", "exploit", "device"][s % 4], {"think": prof[0], "err": prof[1]})
			if r["won"]: wins += 1
			fl += int(r["floor"])
		print("think %.2f err %.2f: wins %d/%d avg floor %.1f" % [prof[0], prof[1], wins, n, fl / float(n)])
	quit()

func check(_c, _m) -> void:
	pass
