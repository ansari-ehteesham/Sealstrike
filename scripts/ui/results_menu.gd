class_name ResultsMenu
extends Control
## After a match: the winner, what both sides did, and what to do next.

signal next_pressed
signal rematch_pressed
signal select_pressed
signal main_menu_pressed

const COLUMN := 760.0

var backdrop: MenuBackdrop
var _title: Label
var _line: Label
var _table: GridContainer
var _next: Button
var _rematch: Button
var _select: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = MenuBackdrop.new()
	backdrop.inset = 0.06
	add_child(backdrop)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 10)
	add_child(column)
	column.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	column.offset_left = -COLUMN - 110.0
	column.offset_right = -110.0
	column.offset_top = 0.0
	column.offset_bottom = 0.0
	_title = MenuKit.label("", &"TitleLabel")
	_title.add_theme_font_size_override(&"font_size", 96)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size.x = COLUMN
	column.add_child(_title)
	_line = MenuKit.label("", &"SubtitleLabel")
	column.add_child(_line)
	column.add_child(MenuKit.spacer(24.0))
	_table = GridContainer.new()
	_table.columns = 3
	_table.add_theme_constant_override(&"h_separation", 40)
	_table.add_theme_constant_override(&"v_separation", 6)
	column.add_child(_table)
	column.add_child(MenuKit.spacer(24.0))
	_next = _add(column, "Next fight", next_pressed)
	_rematch = _add(column, "Rematch", rematch_pressed)
	_select = _add(column, "Choose fighters", select_pressed)
	_add(column, "Main menu", main_menu_pressed)


## winner_side: 0 left, 1 right, -1 draw. options: next, rematch text ("" = hidden).
func open(title: String, line: String, winner: FighterEntry, palette: FighterPalette, names: Array[String],
		stats: FightStats, has_next: bool, rematch_text: String, has_select: bool) -> void:
	backdrop.show_figure(1, null)
	backdrop.show_figure(0, winner, palette, 0.0, winner.victory if winner != null else null)
	backdrop.replay(0)
	var accent := winner.accent if winner != null else Color(0.5, 0.5, 0.6)
	backdrop.set_colors(accent.darkened(0.55), Color(0.05, 0.05, 0.09), 0.44)
	_title.text = title
	_title.add_theme_color_override(&"font_color", accent.lightened(0.25))
	_line.text = line
	for child in _table.get_children():
		child.queue_free()
	_row(["", names[0], names[1]], &"HintLabel")
	_row(["Hits landed", str(stats.hits[0]), str(stats.hits[1])])
	_row(["Damage done", str(stats.damage[0]), str(stats.damage[1])])
	_row(["Longest combo", str(stats.best_combo[0]), str(stats.best_combo[1])])
	_row(["Special moves", str(stats.arts[0]), str(stats.arts[1])])
	_next.visible = has_next
	_rematch.visible = rematch_text != ""
	_rematch.text = rematch_text
	_select.visible = has_select


func focus_first() -> void:
	(_next if _next.visible else (_rematch if _rematch.visible else _select)).grab_focus()


func _row(texts: Array, variation: StringName = &"") -> void:
	for i in 3:
		var cell := MenuKit.label(texts[i], variation)
		cell.custom_minimum_size.x = 260.0 if i == 0 else 190.0
		if i > 0:
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_table.add_child(cell)


func _add(column: VBoxContainer, text: String, action: Signal) -> Button:
	var b := MenuKit.button(text, 480.0)
	b.pressed.connect(action.emit)
	column.add_child(b)
	return b
