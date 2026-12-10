extends Node
## Game: settings (volume, scale, fullscreen) and the root screen reference.

const VERSION := "1.2.0"
const SETTINGS_PATH := "user://settings.json"

var settings: Dictionary = {}
var main: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_title("夢境守望者：巨夢來襲 · Dream Warden")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.title = '夢境守望者：巨夢來襲 · Dream Warden'", true)
	settings = {"master": 0.8, "music": 0.8, "sfx": 0.85, "mute": false, "ui_scale": 1.0, "fullscreen": false, "quality": "auto"}
	var s := _read_json(SETTINGS_PATH)
	for k in s.keys():
		settings[k] = s[k]
	apply_settings()

func apply_settings() -> void:
	Audio.apply_settings(settings)
	if absf(float(settings["ui_scale"]) - Platform.ui_scale) > 0.01:
		Platform.set_ui_scale(float(settings["ui_scale"]))
	if Platform.is_desktop and not Platform.is_web:
		var want: bool = settings.get("fullscreen", false)
		if want != Platform.is_fullscreen():
			Platform.toggle_fullscreen()

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))

static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}
