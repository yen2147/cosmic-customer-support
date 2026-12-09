extends Control
## Root of the game. Hosts the current screen, an overlay layer, and the reality-glitch post effect.

const UI = preload("res://src/ui/ui.gd")
const SCREENS := {
	"title": "res://src/ui/screens/title_screen.gd",
	"map": "res://src/ui/screens/map_screen.gd",
	"desk": "res://src/ui/screens/swing_screen.gd",
	"reward": "res://src/ui/screens/reward_screen.gd",
	"shop": "res://src/ui/screens/shop_screen.gd",
	"rest": "res://src/ui/screens/rest_screen.gd",
	"event": "res://src/ui/screens/event_screen.gd",
	"result": "res://src/ui/screens/result_screen.gd",
	"draft": "res://src/ui/screens/draft_screen.gd",
	"proto3d": "res://src/proto3d/proto3d_screen.gd",
}

var screen_layer: Control
var overlay_layer: Control
var current: Control = null
var current_name := ""
var _glitch_mat: ShaderMaterial
var _settings_open: Control = null

func _ready() -> void:
	theme = UI.theme()
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.main = self
	var bg := ColorRect.new()
	bg.color = UI.C_BG
	UI.full_rect(bg)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	screen_layer = Control.new()
	UI.full_rect(screen_layer)
	screen_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen_layer)
	overlay_layer = Control.new()
	UI.full_rect(overlay_layer)
	overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay_layer)
	var cl := CanvasLayer.new()
	cl.layer = 20
	add_child(cl)
	var gr := ColorRect.new()
	UI.full_rect(gr)
	gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glitch_mat = ShaderMaterial.new()
	_glitch_mat.shader = load("res://src/ui/widgets/glitch_overlay.gdshader")
	gr.material = _glitch_mat
	gr.visible = false
	cl.add_child(gr)
	_glitch_mat.set_meta("rect", gr)
	Platform.layout_changed.connect(_on_layout)
	get_tree().auto_accept_quit = false
	show_screen("proto3d" if _wants_3d() else "title", {})

## Web: index.html?mode=3d opens the 3D prototype directly.
func _wants_3d() -> bool:
	if not OS.has_feature("web"):
		return OS.get_environment("DREAM_3D") == "1"
	var q = JavaScriptBridge.eval("window.location.search", true)
	return q is String and String(q).contains("3d")

func show_screen(screen_name: String, params: Dictionary) -> void:
	if current != null:
		current.queue_free()
		current = null
	for c in overlay_layer.get_children():
		c.queue_free()
	_settings_open = null
	set_glitch(0.0)
	var s: Control = load(SCREENS[screen_name]).new()
	s.set("params", params)
	UI.full_rect(s)
	screen_layer.add_child(s)
	current = s
	current_name = screen_name

func _on_layout(_landscape: bool) -> void:
	if current != null and current.has_method("rebuild"):
		current.call_deferred("rebuild")

## intensity 0..1 constant distortion; burst adds a short flash.
func set_glitch(intensity: float, burst: float = 0.0) -> void:
	var rect: ColorRect = _glitch_mat.get_meta("rect")
	rect.visible = intensity > 0.01 or burst > 0.01
	_glitch_mat.set_shader_parameter("intensity", intensity)
	_glitch_mat.set_shader_parameter("burst", burst)
	if burst > 0.0:
		var tw := create_tween()
		tw.tween_method(func(v): _glitch_mat.set_shader_parameter("burst", v), burst, 0.0, 0.6)
		tw.tween_callback(func(): rect.visible = intensity > 0.01)

func shake(amount: float = 10.0) -> void:
	if current == null:
		return
	var tw := create_tween()
	for i in 4:
		tw.tween_property(current, "position", Vector2(randf_range(-amount, amount), randf_range(-amount, amount)), 0.03)
	tw.tween_property(current, "position", Vector2.ZERO, 0.04)

func open_settings() -> void:
	if _settings_open != null and is_instance_valid(_settings_open):
		_settings_open.queue_free()
		_settings_open = null
		return
	_settings_open = load("res://src/ui/widgets/settings_panel.gd").new()
	overlay_layer.add_child(_settings_open)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
			Platform.toggle_fullscreen()
			Game.settings["fullscreen"] = Platform.is_fullscreen()
			Game.save_settings()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if overlay_layer.get_child_count() > 0:
				var top: Node = overlay_layer.get_child(overlay_layer.get_child_count() - 1)
				top.queue_free()
				if top == _settings_open:
					_settings_open = null
			elif current_name != "title":
				open_settings()
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Game.save_run()
		Game.save_meta()
		get_tree().quit()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android back button: close overlay, else open pause menu.
		if overlay_layer.get_child_count() > 0:
			overlay_layer.get_child(overlay_layer.get_child_count() - 1).queue_free()
			_settings_open = null
		elif current_name != "title":
			open_settings()
		else:
			Game.save_meta()
			get_tree().quit()  # Back on the title screen leaves the app (Android convention)
