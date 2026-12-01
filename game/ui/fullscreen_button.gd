extends Button
## A small corner button that enters and leaves full screen. Browsers also leave full screen on Esc.
## Safari on iPhone cannot show a web page full screen, so there the button explains how to
## open the game from the Home Screen instead. In that installed app the button is hidden.

signal support_changed

enum Support { TOGGLE, INSTALLED_APP, HOME_SCREEN_TIP }

const ICON := Color("e9e5d7")
const HOME_SCREEN_TIP := "This browser cannot show the game full screen. To play full screen, tap Share, then Add to Home Screen, and open Night Nine from its icon."
const TIP_SECONDS := 9.0
# "api": the page can use the Fullscreen API. "app": no API, but the game already runs as a
# Home Screen app. "browser": no API in a browser tab, as in Safari on iPhone.
const SUPPORT_PROBE := """(function () {
	if (document.fullscreenEnabled || document.webkitFullscreenEnabled) {
		return 'api';
	}
	const display = (mode) => Boolean(window.matchMedia && window.matchMedia('(display-mode: ' + mode + ')').matches);
	return navigator.standalone === true || display('standalone') || display('fullscreen') ? 'app' : 'browser';
}())"""

var support := Support.TOGGLE
var tip: PanelContainer
var tip_timer: Timer

func _init() -> void:
	name = "FullscreenButton"
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.02, 0.06, 0.07, .55) if state == "normal" else Color("31545b")
		box.border_color = Color(0.35, 0.47, 0.49, .8)
		box.set_border_width_all(1)
		box.set_corner_radius_all(5)
		box.set_content_margin_all(0)
		add_theme_stylebox_override(state, box)
	pressed.connect(toggle)

func _ready() -> void:
	get_viewport().size_changed.connect(refresh)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	if OS.has_feature("web"):
		set_support(support_from_probe(str(JavaScriptBridge.eval(SUPPORT_PROBE, true))))
	refresh()

static func support_from_probe(result: String) -> Support:
	match result:
		"app":
			return Support.INSTALLED_APP
		"browser":
			return Support.HOME_SCREEN_TIP
	return Support.TOGGLE

func set_support(value: Support) -> void:
	support = value
	visible = support != Support.INSTALLED_APP
	if support != Support.HOME_SCREEN_TIP:
		hide_tip()
	refresh()
	support_changed.emit()

static func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func toggle() -> void:
	if support == Support.HOME_SCREEN_TIP:
		show_tip()
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_fullscreen() else DisplayServer.WINDOW_MODE_FULLSCREEN)
	refresh()

## Shows the Home Screen instructions under the button for a few seconds. Tap it to close it.
func show_tip() -> void:
	if tip == null:
		_build_tip()
	tip.show()
	tip_timer.start()

func hide_tip() -> void:
	if tip != null:
		tip.hide()
		tip_timer.stop()

func _build_tip() -> void:
	tip = PanelContainer.new()
	tip.name = "FullscreenTip"
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.06, 0.07, .94)
	box.border_color = Color(0.35, 0.47, 0.49, .9)
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(16)
	tip.add_theme_stylebox_override("panel", box)
	var label := Label.new()
	label.name = "Text"
	label.text = HOME_SCREEN_TIP
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(560, 0)
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", ICON)
	tip.add_child(label)
	tip.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			hide_tip())
	# Same layer as the button, so the tip stays above menus and the story.
	get_parent().add_child(tip)
	tip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tip.offset_left = offset_right
	tip.offset_right = offset_right
	tip.offset_top = offset_bottom + 8
	tip.offset_bottom = offset_bottom + 8
	tip_timer = Timer.new()
	tip_timer.one_shot = true
	tip_timer.wait_time = TIP_SECONDS
	tip_timer.timeout.connect(hide_tip)
	add_child(tip_timer)

func refresh() -> void:
	tooltip_text = "Leave full screen (Esc)" if is_fullscreen() else "Full screen"
	queue_redraw()

func _draw() -> void:
	var color := ICON if is_hovered() else Color(ICON, .82)
	var middle := size * .5
	var arm := size.x * .17
	var reach := size.x * .26
	var leaving := is_fullscreen()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		# Entering: brackets in the outer corners. Leaving: brackets turned inward.
		var point := middle + corner * (reach if not leaving else reach * .42)
		var direction := -corner if not leaving else corner
		draw_line(point, point + Vector2(direction.x * arm, 0), color, 2.0, true)
		draw_line(point, point + Vector2(0, direction.y * arm), color, 2.0, true)
