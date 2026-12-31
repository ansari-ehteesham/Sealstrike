class_name OptionsMenu
extends Control
## Volume, screen shake, flash and other comfort options. Changes apply at once and are
## saved when leaving the screen.

## Something changed: whoever owns the camera, effects and sound applies GameSettings again.
signal changed
signal back_pressed

const ROW_LABEL_WIDTH := 380.0
const SLIDER_WIDTH := 420.0
const VALUE_WIDTH := 110.0
const SLIDER_STEP := 0.05
## Slider rows start where button text starts (the theme's button content margin).
const ROW_INDENT := 34.0
const ON_TEXT := "ON"
const OFF_TEXT := "OFF"

## Hidden when the options are opened over a paused fight.
var backdrop: MenuBackdrop
var _first: Control
var _refreshers: Array[Callable] = []


func _ready() -> void:
	backdrop = MenuBackdrop.new()
	add_child(backdrop)
	var page := MenuKit.page("Page")
	add_child(page)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := MenuKit.column(page)
	column.add_child(MenuKit.label("OPTIONS", &"HeadingLabel"))
	column.add_child(MenuKit.spacer(14.0))
	_first = _add_slider(column, "Master volume",
			func() -> float: return GameSettings.master_volume,
			func(v: float) -> void: GameSettings.master_volume = v)
	_add_slider(column, "Music volume",
			func() -> float: return GameSettings.music_volume,
			func(v: float) -> void: GameSettings.music_volume = v)
	_add_slider(column, "Voice volume",
			func() -> float: return GameSettings.voice_volume,
			func(v: float) -> void: GameSettings.voice_volume = v)
	_add_slider(column, "Effects volume",
			func() -> float: return GameSettings.sfx_volume,
			func(v: float) -> void: GameSettings.sfx_volume = v)
	_add_slider(column, "Background volume",
			func() -> float: return GameSettings.ambience_volume,
			func(v: float) -> void: GameSettings.ambience_volume = v)
	_add_slider(column, "Screen shake",
			func() -> float: return GameSettings.shake,
			func(v: float) -> void: GameSettings.shake = v)
	_add_toggle(column, "Full screen",
			func() -> bool: return GameSettings.fullscreen,
			func(on: bool) -> void: GameSettings.fullscreen = on)
	_add_toggle(column, "Full resolution (strong graphics card)",
			func() -> bool: return GameSettings.full_resolution,
			func(on: bool) -> void: GameSettings.full_resolution = on)
	_add_toggle(column, "Screen flash on knock-outs",
			func() -> bool: return GameSettings.flash,
			func(on: bool) -> void: GameSettings.flash = on)
	_add_toggle(column, "Stage effects (embers, petals, mist)",
			func() -> bool: return GameSettings.atmosphere,
			func(on: bool) -> void: GameSettings.atmosphere = on)
	_add_toggle(column, "Camera follows the fight",
			func() -> bool: return GameSettings.camera_follow,
			func(on: bool) -> void: GameSettings.camera_follow = on)
	column.add_child(MenuKit.spacer(20.0))
	var back := MenuKit.button("Back")
	back.pressed.connect(back_pressed.emit)
	column.add_child(back)
	column.add_child(MenuKit.filler())
	column.add_child(MenuKit.label("Up / Down: choose     Left / Right: change     Esc: back", &"HintLabel"))


## Shows the current values (they may have changed elsewhere, such as the F4 key).
func refresh() -> void:
	for refresher in _refreshers:
		refresher.call()


func focus_first() -> void:
	_first.grab_focus()


func _add_slider(column: VBoxContainer, title: String, read: Callable, write: Callable) -> HSlider:
	var row := HBoxContainer.new()
	var indent := MenuKit.spacer(0.0)
	indent.custom_minimum_size.x = ROW_INDENT
	row.add_child(indent)
	var name_label := MenuKit.label(title)
	name_label.custom_minimum_size.x = ROW_LABEL_WIDTH
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = SLIDER_STEP
	slider.custom_minimum_size.x = SLIDER_WIDTH
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_ALL
	var value_label := MenuKit.label("")
	value_label.custom_minimum_size.x = VALUE_WIDTH
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(name_label)
	row.add_child(slider)
	row.add_child(value_label)
	column.add_child(row)
	# The row's name lights up while its slider has focus, like a focused button.
	slider.focus_entered.connect(func() -> void: name_label.theme_type_variation = &"SelectedRowLabel")
	slider.focus_exited.connect(func() -> void: name_label.theme_type_variation = &"")
	_refreshers.append(func() -> void:
		slider.set_value_no_signal(read.call())
		value_label.text = "%d%%" % roundi(slider.value * 100.0))
	slider.value_changed.connect(func(v: float) -> void:
		write.call(v)
		value_label.text = "%d%%" % roundi(v * 100.0)
		changed.emit())
	return slider


## An on/off option as a full-width button whose text says ON or OFF (Enter flips it).
## Easier to read than a small switch picture, at any screen size.
func _add_toggle(column: VBoxContainer, title: String, read: Callable, write: Callable) -> Button:
	var toggle := MenuKit.button("")
	toggle.custom_minimum_size.x = ROW_INDENT + ROW_LABEL_WIDTH + SLIDER_WIDTH + VALUE_WIDTH
	column.add_child(toggle)
	var show := func() -> void:
		toggle.text = "%s   %s" % [title, ON_TEXT if read.call() else OFF_TEXT]
	_refreshers.append(show)
	toggle.pressed.connect(func() -> void:
		write.call(not read.call())
		show.call()
		changed.emit())
	return toggle
