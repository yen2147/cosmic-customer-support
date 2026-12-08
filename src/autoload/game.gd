extends Node
## Game: owns run/meta/settings, screen navigation, and saving. Thin layer over pure core logic.

const RunState = preload("res://src/core/run_state.gd")
const Save = preload("res://src/core/save_system.gd")
const Loc = preload("res://src/data/loc.gd")
const Meta = preload("res://src/data/meta.gd")
const Daily = preload("res://src/data/daily.gd")

const META_VERSION := 1
const VERSION := "0.9.0"

var run = null
var meta: Dictionary = {}
var settings: Dictionary = {}
var main: Node = null
var shift = null
var shift_key := ""
var pending_rewards: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Window / browser-tab title. (project config/name is kept from earlier builds so existing
	# save folders keep working.)
	DisplayServer.window_set_title("夢境守望者：巨夢來襲 · Dream Warden")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.title = '夢境守望者：巨夢來襲 · Dream Warden'", true)
	settings = {"master": 0.8, "music": 0.8, "sfx": 0.85, "mute": false, "lang": _default_lang(), "ui_scale": 1.0, "fullscreen": false, "fast": false, "settings_v": 2}
	var s := Save.read_json(Save.SETTINGS_PATH)
	for k in s.keys():
		settings[k] = s[k]
	if int(settings.get("settings_v", 1)) < 2:
		# v0.2: louder defaults and a new base resolution (old UI scale no longer meant the same).
		settings["music"] = maxf(float(settings["music"]), 0.8)
		settings["sfx"] = maxf(float(settings["sfx"]), 0.85)
		settings["ui_scale"] = 1.0
		settings["settings_v"] = 2
	meta = {"version": META_VERSION, "flags": {}, "clues": 0, "runs": 0, "wins": 0, "best_floor": 0, "intro_seen": false, "xp": 0}
	var m := Save.read_json(Save.META_PATH)
	if int(m.get("version", 0)) == META_VERSION:
		for k in m.keys():
			meta[k] = m[k]
	meta["clues"] = int(meta["clues"])
	meta["xp"] = int(meta.get("xp", 0))
	apply_settings()

func _default_lang() -> String:
	var l := OS.get_locale_language()
	return "zh" if l == "zh" else "en"

func apply_settings() -> void:
	Loc.lang = settings["lang"]
	Audio.apply_settings(settings)
	if absf(float(settings["ui_scale"]) - Platform.ui_scale) > 0.01:
		Platform.set_ui_scale(float(settings["ui_scale"]))
	if Platform.is_desktop and not Platform.is_web:
		var want: bool = settings.get("fullscreen", false)
		if want != Platform.is_fullscreen():
			Platform.toggle_fullscreen()

func save_settings() -> void:
	Save.write_json(Save.SETTINGS_PATH, settings)

func save_meta() -> void:
	if meta.is_empty():
		return  # not loaded yet (early focus/pause notification): never overwrite saved progress
	Save.write_json(Save.META_PATH, meta)

func save_run() -> void:
	if run != null and not run.data.get("finished", false):
		Save.write_json(Save.RUN_PATH, run.data)

func has_saved_run() -> bool:
	var d := Save.read_json(Save.RUN_PATH)
	return not d.is_empty() and int(d.get("version", 0)) == RunState.VERSION and not d.get("finished", false)

var last_xp: Dictionary = {}   # result screen: {rows, before, after}
var last_track := ""

func rank() -> int:
	return Meta.rank_for(int(meta.get("xp", 0)))

var mission_news: Array = []   # mission ids completed since the last reward screen

func new_run(seed_value: int = -1, track: String = "", overtime: bool = false, challenge := {}) -> void:
	if seed_value < 0:
		seed_value = absi(int(Time.get_unix_time_from_system() * 1000.0) ^ Time.get_ticks_usec()) % 1000000000
	run = RunState.new()
	if track != "" and challenge.is_empty():
		last_track = track
	run.new_run(seed_value, {"track": track, "rank": rank(), "overtime": overtime})
	if not challenge.is_empty():
		var tw: Dictionary = Daily.TWISTS[challenge["twist"]]
		run.data["challenge"] = challenge["date"]
		run.data["twist"] = challenge["twist"]
		if tw.has("perk"):
			run.add_perk(tw["perk"])
		run.data["gold"] = int(run.data["gold"]) + int(tw.get("gold", 0))

func start_daily_challenge() -> void:
	var c := Daily.challenge()
	new_run(int(c["seed"]), c["track"], false, c)
	resume_run()
	meta["runs"] = int(meta["runs"]) + 1
	save_meta()
	save_run()

func continue_run() -> bool:
	var d := Save.read_json(Save.RUN_PATH)
	run = RunState.new()
	if not run.load_data(d):
		run = null
		return false
	return true

func end_run(victory: bool) -> void:
	if run == null:
		return
	run.data["finished"] = true
	run.data["victory"] = victory
	meta["best_floor"] = maxi(int(meta["best_floor"]), int(run.data["floor"]))
	if victory:
		meta["wins"] = int(meta["wins"]) + 1
	if run.data.has("challenge"):
		var d := Daily.ensure(meta)
		if run.data["challenge"] == d["date"]:
			d["challenge_best"] = maxi(int(d["challenge_best"]), int(run.data["floor"]))
			if victory:
				d["challenge_won"] = true
	var rows := Meta.run_xp(run.data)
	var before := int(meta.get("xp", 0))
	meta["xp"] = before + Meta.total(rows)
	last_xp = {"rows": rows, "before": before, "after": int(meta["xp"])}
	save_meta()
	Save.delete(Save.RUN_PATH)

func abandon_run() -> void:
	if run != null:
		end_run(false)
	run = null
	shift = null

func goto(screen: String, params: Dictionary = {}) -> void:
	if main != null:
		main.show_screen(screen, params)

## Resume the run at the right screen (map, or the node in progress).
func resume_run() -> void:
	if run == null:
		goto("title")
		return
	if not run.data.get("intro_seen", false):
		run.data["intro_seen"] = true
		save_run()
		goto("map", {"story": "intro"})
		return
	if not run.data.get("pending_rewards", {}).is_empty():
		goto("reward", {"rewards": run.data["pending_rewards"], "boss": run.is_boss_node(run.data["pos"])})
		return
	if run.data.get("in_node", "") != "":
		enter_node(run.data["in_node"])
		return
	goto("map")

func enter_node(key: String) -> void:
	var n: Dictionary = run.enter_node(key)
	run.data["in_node"] = key
	save_run()
	match n["type"]:
		"battle", "elite", "boss":
			start_shift(key)
		"shop":
			goto("shop", {"key": key})
		"rest":
			goto("rest", {"key": key})
		"event", "special":
			goto("event", {"key": key, "type": n["type"]})

## 新人訓練: a scripted practice shift that teaches hook → swing → cut, dodging and glitch by doing.
var training := false

func training_done() -> bool:
	return bool(meta.get("training_done", false))

func start_training() -> void:
	var Shift = load("res://src/core/shift.gd")
	shift = Shift.new({"kind": "training", "floor": 1, "seed": 1, "hp": 60, "max_hp": 60, "manual_spawn": true})
	shift_key = "training"
	training = true
	goto("desk", {"training": true})

func finish_training(completed: bool) -> void:
	training = false
	shift = null
	meta["training_done"] = true
	meta["tutorial_done"] = true
	if completed:
		meta["xp"] = int(meta.get("xp", 0)) + 20
	save_meta()
	goto("draft", {"after_training": completed})

func start_shift(key: String) -> void:
	shift_key = key
	shift = run.make_shift(key)
	goto("desk")

func finish_shift() -> void:
	var elite_before := int(run.data["stats"]["elites"])
	var rew_before := int(run.data["stats"]["rewrites"])
	var rewards: Dictionary = run.finish_shift(shift, shift_key)
	var res: Dictionary = shift.result
	var won := not rewards.is_empty()
	mission_news += Daily.add_progress(meta, {"served": int(res.get("served", 0)), "stars": int(res.get("stars", 0)),
		"three_stars": 1 if int(res.get("stars", 0)) >= 3 else 0, "rewrites": int(run.data["stats"]["rewrites"]) - rew_before,
		"max_combo": int(res.get("max_combo", 0)), "best_customer": int(res.get("best_customer", 0)),
		"elites": int(run.data["stats"]["elites"]) - elite_before, "score": int(res.get("score", 0)), "floor": int(run.data["floor"])})
	save_meta()
	var was_boss: bool = run.is_boss_node(shift_key)
	shift = null
	if not won:
		end_run(false)
		goto("result", {"victory": false})
		return
	run.data["in_node"] = ""
	run.data["pending_rewards"] = rewards
	save_run()
	pending_rewards = rewards
	goto("reward", {"rewards": rewards, "boss": was_boss})

func node_done() -> void:
	run.data["in_node"] = ""
	run.data.erase("event_result")
	run.data["pending_rewards"] = {}
	save_run()
	goto("map")

func win_run() -> void:
	end_run(true)
	goto("result", {"victory": true})

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			save_run()
			save_meta()
