class_name VersusScreen
extends Control
## "Kairo VS Seiran" before the fight, while the stage loads behind it.

signal finished

const SHOW_TIME := 2.3
const SKIP_AFTER := 0.6

var backdrop: MenuBackdrop
var _names: Array[Label] = []
var _versus: Label
var _heading: Label
var _place: Label
var _age: float = 0.0
var _running: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = MenuBackdrop.new()
	backdrop.inset = 0.04
	add_child(backdrop)
	for side in 2:
		var name_label := MenuKit.label("", &"TitleLabel")
		name_label.add_theme_font_size_override(&"font_size", 110)
		add_child(name_label)
		name_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		name_label.offset_top = -210.0
		name_label.offset_bottom = -80.0
		name_label.offset_left = 90.0
		name_label.offset_right = -90.0
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		_names.append(name_label)
	_versus = MenuKit.centred("VS", &"TitleLabel")
	_versus.add_theme_font_size_override(&"font_size", 260)
	_versus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_versus)
	_versus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heading = MenuKit.centred("", &"HeadingLabel")
	add_child(_heading)
	_heading.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_heading.offset_top = 40.0
	_place = MenuKit.centred("", &"SubtitleLabel")
	add_child(_place)
	_place.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_place.offset_top = -64.0
	_place.offset_bottom = -24.0


func play(left: FighterEntry, right: FighterEntry, right_palette: FighterPalette, right_name: String,
		heading: String, place: String) -> void:
	backdrop.show_figure(0, left)
	backdrop.show_figure(1, right, right_palette)
	backdrop.replay(0)
	backdrop.replay(1)
	_names[0].text = left.display_name.to_upper()
	_names[1].text = right_name.to_upper()
	_names[0].add_theme_color_override(&"font_color", left.accent)
	_names[1].add_theme_color_override(&"font_color", right.accent)
	_heading.text = heading
	_place.text = place
	_age = 0.0
	_running = true
	_versus.pivot_offset_ratio = Vector2(0.5, 0.5)
	_versus.scale = Vector2.ONE * 3.0
	_versus.modulate.a = 0.0
	var slam := create_tween().set_parallel(true)
	slam.tween_property(_versus, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN).set_delay(0.25)
	slam.tween_property(_versus, "modulate:a", 1.0, 0.2).set_delay(0.25)


func _process(delta: float) -> void:
	if not _running:
		return
	_age += delta
	if _age >= SHOW_TIME:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _running and visible and _age > SKIP_AFTER and event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	_running = false
	finished.emit()
