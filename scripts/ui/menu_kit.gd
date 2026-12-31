class_name MenuKit
extends RefCounted
## Builds the pieces every menu screen shares, so all screens look alike. Colours and sizes
## of buttons and text come from data/ui/menu_theme.tres; this only lays things out.

## The dark shade covers this share of the screen width, solid for the first half of it.
const SHADE_WIDTH := 0.66
const SHADE_SOLID := 0.55
const SHADE := Color(0.02, 0.02, 0.05, 0.9)
const MARGIN_LEFT := 140
const MARGIN_TOP := 80
const MARGIN_BOTTOM := 60
const BUTTON_WIDTH := 560.0
const GAP := 10


## A full-screen page with the shade on the left (over a paused fight, or over a backdrop);
## add content to column(page).
static func page(page_name: String) -> Control:
	var root := Control.new()
	root.name = page_name
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var gradient := Gradient.new()
	gradient.set_color(0, SHADE)
	gradient.set_color(1, Color(SHADE, 0.35))
	gradient.set_offset(0, SHADE_SOLID)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 4
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", MARGIN_LEFT)
	margin.add_theme_constant_override(&"margin_right", MARGIN_LEFT)
	margin.add_theme_constant_override(&"margin_top", MARGIN_TOP)
	margin.add_theme_constant_override(&"margin_bottom", MARGIN_BOTTOM)
	root.add_child(margin)
	var column_ := VBoxContainer.new()
	column_.name = "Column"
	column_.add_theme_constant_override(&"separation", GAP)
	column_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column_)
	return root


static func column(page_root: Control) -> VBoxContainer:
	return page_root.get_node(^"Margin/Column") as VBoxContainer


static func button(text: String, width: float = BUTTON_WIDTH) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.x = width
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_entered.connect(b.grab_focus)
	return b


## A button that steps through choices: Enter goes forward, left and right go either way.
static func choice(step: Callable, width: float = BUTTON_WIDTH) -> Button:
	var b := button("", width)
	b.pressed.connect(func() -> void: step.call(1))
	b.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed(&"ui_left"):
			step.call(-1)
			b.accept_event()
		elif event.is_action_pressed(&"ui_right"):
			step.call(1)
			b.accept_event())
	return b


static func label(text: String, variation: StringName = &"") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func centred(text: String, variation: StringName = &"") -> Label:
	var l := label(text, variation)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func spacer(height: float) -> Control:
	var s := Control.new()
	s.custom_minimum_size.y = height
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## Pushes everything added after it to the bottom of the column.
static func filler() -> Control:
	var s := spacer(0.0)
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return s
