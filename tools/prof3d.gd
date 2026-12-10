extends "res://tools/shots3d.gd"
## Frame-spike profiler: plays like shots3d, logs every frame slower than 30 ms (real time).
##   godot --path . -s res://tools/prof3d.gd
var _last := 0
var _spikes := 0
var _frames := 0
var _start_us := 0
var _evt := ""

func _initialize() -> void:
	var t0 := Time.get_ticks_usec()
	super._initialize()
	if OS.get_environment("PROF_NOHUD") != "":
		for ch in root.get_children():
			if ch is CanvasLayer:
				ch.visible = false
	if OS.get_environment("PROF_NOSHADOW") != "":
		for ch in w.get_children():
			if ch is DirectionalLight3D:
				ch.shadow_enabled = false
	print("PROF init_ms=", (Time.get_ticks_usec() - t0) / 1000.0)
	_start_us = Time.get_ticks_usec()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)

func _process(delta: float) -> bool:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0 if _last > 0 else 0.0
	_last = now
	_frames += 1
	if ms > 30.0:
		_spikes += 1
		print("SPIKE t=%.2f ms=%.0f giants=%d nodes=%d kills=%d ankles=%d pstr=%d hits=%d state=%s banner=%s toast=%s proc=%.1f phys=%.1f objs=%d rcpu=%.1f rgpu=%.1f" % [t, ms, w.giants.size(), w.get_tree().get_node_count(), w.kills, w.ankle_cuts, w.perfect_strikes, w.dmg_log.size() if "dmg_log" in w else -1, _evt, w.big_text, w.toast, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.OBJECT_COUNT), RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())])
	_evt = "focus" if w._focus_s > 0.1 else ""
	t += delta / maxf(Engine.time_scale, 0.04)
	if t > 0.8:
		_bot()
	if t > float(OS.get_environment("PROF_T") if OS.get_environment("PROF_T") != "" else "40") or w.phase in ["won", "lost"]:
		print("PROF frames=", _frames, " spikes=", _spikes, " secs=", (now - _start_us) / 1e6)
		Engine.time_scale = 1.0
		quit(0)
		return true
	return false
