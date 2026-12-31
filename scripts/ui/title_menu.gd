class_name TitleMenu
extends Control
## The first screen: the game's name between the two fighters, and where to go from here.

signal mode_pressed(kind: FightPlan.Kind)
signal page_pressed(page: StringName)
signal quit_pressed

const TITLE := "SEALSTRIKE"
const SUBTITLE := "FISTS  ·  SEALS  ·  SPIRIT"
const VERSION := "Version 1.0"
const NAVIGATION := "Arrows or mouse: choose     Enter: select"
const TITLE_SIZE := 168
const LIST_WIDTH := 470.0

var backdrop: MenuBackdrop
var _first: Button
var _last: Button
var _logo: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = MenuBackdrop.new()
	backdrop.top = 0.2
	backdrop.inset = 0.0
	add_child(backdrop)
	var center := MarginContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_theme_constant_override(&"margin_top", 34)
	center.add_theme_constant_override(&"margin_bottom", 24)
	add_child(center)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 5)
	center.add_child(column)
	_logo = _make_logo()
	column.add_child(_logo)
	column.add_child(MenuKit.centred(SUBTITLE, &"SubtitleLabel"))
	column.add_child(MenuKit.spacer(6.0))
	_first = _add(column, "Arcade", mode_pressed.emit.bind(FightPlan.Kind.ARCADE))
	_add(column, "Versus computer", mode_pressed.emit.bind(FightPlan.Kind.VERSUS))
	_add(column, "Two players", mode_pressed.emit.bind(FightPlan.Kind.TWO_PLAYERS))
	_add(column, "Practice", mode_pressed.emit.bind(FightPlan.Kind.PRACTICE))
	_add(column, "Hand seals", page_pressed.emit.bind(&"camera"))
	_add(column, "How to play", page_pressed.emit.bind(&"guide"))
	_add(column, "Options", page_pressed.emit.bind(&"options"))
	_add(column, "Credits", page_pressed.emit.bind(&"credits"))
	_add(column, "Quit", quit_pressed.emit)
	column.add_child(MenuKit.filler())
	column.add_child(MenuKit.centred("%s          %s" % [NAVIGATION, VERSION], &"HintLabel"))


func open(roster: Array[FighterEntry]) -> void:
	backdrop.show_figure(0, roster[0])
	backdrop.show_figure(1, roster[1])
	backdrop.replay(0)
	backdrop.replay(1)
	_logo.pivot_offset = _logo.size * 0.5
	_logo.scale = Vector2.ONE * 1.35
	_logo.modulate.a = 0.0
	var pop := create_tween().set_parallel(true)
	pop.tween_property(_logo, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_logo, "modulate:a", 1.0, 0.25)


func focus_first() -> void:
	(_last if _last != null else _first).grab_focus()


func _make_logo() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 26)
	var mark := SealMark.make(118.0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var name_label := MenuKit.label(TITLE, &"TitleLabel")
	name_label.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	name_label.add_theme_constant_override(&"line_spacing", 0)
	row.add_child(name_label)
	return row


func _add(column: VBoxContainer, text: String, action: Callable) -> Button:
	var b := MenuKit.button(text, LIST_WIDTH)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		# Coming back to the title lands on the same line.
		_last = b
		action.call())
	column.add_child(b)
	return b
