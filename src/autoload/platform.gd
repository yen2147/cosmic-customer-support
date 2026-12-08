extends Node
## PlatformInputSystem + UIAdaptationSystem.
## Picks portrait (720x1280 logical) or landscape (1280x720 logical) layout from the window shape,
## applies UI scale, and exposes safe-area margins in logical pixels.

signal layout_changed(landscape: bool)

var landscape := false
var ui_scale := 1.0
var is_mobile := false
var is_web := false
var is_touch := false
var is_desktop := false
var safe := {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
var _initialized := false

func _ready() -> void:
	is_web = OS.has_feature("web")
	is_mobile = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	is_desktop = not is_mobile and not is_web or (is_web and not is_mobile)
	is_touch = is_mobile or DisplayServer.is_touchscreen_available()
	get_tree().root.size_changed.connect(_on_resize)
	_on_resize()

func set_ui_scale(s: float) -> void:
	ui_scale = clampf(s, 0.75, 1.5)
	_on_resize(true)

func _on_resize(force: bool = false) -> void:
	var win := get_tree().root.size
	if win.x <= 0 or win.y <= 0:
		return
	var ls := float(win.x) > float(win.y) * 1.05
	# Logical resolution. Smaller = everything bigger on screen. Portrait 540 wide keeps text
	# readable on a 375pt phone (~0.7x); landscape 1120 wide reads well on laptops.
	var base := Vector2(1120, 630) if ls else Vector2(540, 960)
	base /= ui_scale
	get_tree().root.content_scale_size = Vector2i(int(base.x), int(base.y))
	_update_safe_area(win, base)
	if ls != landscape or not _initialized or force:
		landscape = ls
		_initialized = true
		layout_changed.emit(landscape)

func _update_safe_area(win: Vector2i, base: Vector2) -> void:
	safe = {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	if not OS.has_feature("mobile"):
		return
	var sa := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	if sa.size.x <= 0 or screen.x <= 0:
		return
	var scale := minf(win.x / base.x, win.y / base.y)
	safe["top"] = sa.position.y / scale
	safe["left"] = sa.position.x / scale
	safe["bottom"] = maxf(0.0, screen.y - sa.end.y) / scale
	safe["right"] = maxf(0.0, screen.x - sa.end.x) / scale

func logical_size() -> Vector2:
	return get_viewport().get_visible_rect().size

func toggle_fullscreen() -> void:
	if is_mobile:
		return
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
