extends RefCounted
## SaveSystem: atomic JSON saves under user:// (IndexedDB on Web, app sandbox on iOS/Android,
## user data dir on desktop) + an error log. Each platform keeps its own progress.

const RUN_PATH := "user://run.json"
const META_PATH := "user://meta.json"
const SETTINGS_PATH := "user://settings.json"
const LOG_PATH := "user://error_log.txt"

static func write_json(path: String, data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		log_error("save open failed %s: %d" % [path, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		return false
	if dir.file_exists(path.get_file()):
		dir.remove(path.get_file())
	var err := dir.rename(tmp.get_file(), path.get_file())
	if err != OK:
		log_error("save rename failed %s: %d" % [path, err])
		return false
	return true

static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		log_error("corrupt save %s" % path)
		return {}
	return parsed

static func delete(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

static func log_error(msg: String) -> void:
	push_warning(msg)
	var f := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE if FileAccess.file_exists(LOG_PATH) else FileAccess.WRITE)
	if f == null:
		return
	if f.get_length() > 200000:
		f.close()
		f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
	f.seek_end()
	f.store_line("[%s] %s" % [Time.get_datetime_string_from_system(), msg])
	f.close()
