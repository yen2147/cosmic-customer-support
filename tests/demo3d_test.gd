extends SceneTree
## The watch-me demo must show every key move and then hand the game to the player.
##   godot --headless --fixed-fps 60 --path . -s res://tests/demo3d_test.gd

const DreamWorld = preload("res://src/proto3d/world3d.gd")

var w
var frames := 0
var seen := {}
var started := false

func _initialize() -> void:
	seed(int(OS.get_environment("P3_SEED")) if OS.get_environment("P3_SEED") != "" else 1)
	w = DreamWorld.new()
	root.add_child(w)

func _process(_delta: float) -> bool:
	frames += 1
	if not started:
		started = true
		w.start_demo()
		return false
	if w.demo != null and OS.get_environment("P3_TRACE") != "" and frames % 60 == 0:
		print("S ", frames, " ", w.demo.stage, " st=", w.demo.stage_t, " d=", w.player.global_position.distance_to(w.demo.giant.chest()) if w.demo.giant else -1.0, " gst=", w.demo.giant.state if w.demo.giant else "")
	if w.demo != null:
		for e in w.demo._seen.keys():
			seen[e] = true
	var done: bool = w.demo == null
	if done or frames > 60 * 120:
		var need := ["hook", "warn", "perfect_dodge", "ankle", "strike", "kill"]
		var miss := []
		for n in need:
			if not seen.has(n):
				miss.append(n)
		print("DEMO ", JSON.stringify({"seen": seen.keys(), "frames": frames, "handed_over": done, "phase": w.phase, "giants": w.giants.size()}))
		if not done or not miss.is_empty() or w.phase != "intro":
			print("DEMO FAIL missing=", miss)
			quit(1)
		else:
			print("DEMO OK")
			quit(0)
		return true
	return false
