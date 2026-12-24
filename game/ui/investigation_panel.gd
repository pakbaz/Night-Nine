extends VBoxContainer

const INK := Color("f1ead8")
const MUTED := Color("b7c3b9")
const GOLD := Color("e9c276")
const TEAL := Color("72bdb4")
const RIGHT := Color("8fd19e")
const WRONG := Color("ec8f7c")
const PAPER := Color("d9d2ba")
const PAPER_INK := Color("242b28")

func label_at(parent: Node, value: String, font_size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(item)
	return item

func column(parent: Node, width: int) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = width
	stack.add_theme_constant_override("separation", 8)
	parent.add_child(stack)
	return stack

func box(bg: Color, border: Color, width: int = 1, radius: int = 6, margin: int = -1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	if margin >= 0:
		style.set_content_margin_all(margin)
	else:
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 9
		style.content_margin_bottom = 9
	return style

func outline() -> StyleBoxFlat:
	var style := box(Color(0, 0, 0, 0), Color("fff0c8"), 2, 7)
	style.draw_center = false
	style.expand_margin_left = 3
	style.expand_margin_right = 3
	style.expand_margin_top = 3
	style.expand_margin_bottom = 3
	return style

func button_at(parent: Node, caption: String, id: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func primary_button(parent: Node, caption: String, id: String, action: Callable) -> Button:
	var button := button_at(parent, caption, id, action)
	button.add_theme_stylebox_override("normal", box(GOLD, Color("fff0c8"), 1, 5))
	button.add_theme_stylebox_override("hover", box(Color("f4d394"), Color("fff6dc"), 2, 5))
	button.add_theme_stylebox_override("pressed", box(Color("c9a55f"), Color("fff0c8"), 1, 5))
	button.add_theme_stylebox_override("focus", outline())
	button.add_theme_stylebox_override("disabled", box(Color("10252b"), Color("2f4446"), 1, 5))
	button.add_theme_color_override("font_disabled_color", Color("72807b"))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color("1c1a12"))
	return button

func paint(button: Button, bg: Color, border: Color, width: int, text: Color, margin: int = -1) -> void:
	var normal := box(bg, border, width, 6, margin)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("pressed", normal)
	button.add_theme_stylebox_override("hover", box(bg.lightened(.1), GOLD, 2, 6, margin))
	button.add_theme_stylebox_override("focus", outline())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, text)
