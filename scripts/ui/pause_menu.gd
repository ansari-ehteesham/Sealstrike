class_name PauseMenu
extends Control
## Shown over a paused fight (Esc). Esc again resumes.

signal resume_pressed
signal restart_pressed
signal options_pressed
signal guide_pressed
signal main_menu_pressed
signal quit_pressed

var _resume: Button


func _ready() -> void:
	var page := MenuKit.page("Page")
	add_child(page)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := MenuKit.column(page)
	column.add_child(MenuKit.label("PAUSED", &"HeadingLabel"))
	column.add_child(MenuKit.spacer(40.0))
	_resume = _add(column, "Resume", resume_pressed.emit)
	_add(column, "Restart the fight", restart_pressed.emit)
	_add(column, "How to play", guide_pressed.emit)
	_add(column, "Options", options_pressed.emit)
	_add(column, "Main menu", main_menu_pressed.emit)
	_add(column, "Quit", quit_pressed.emit)
	column.add_child(MenuKit.filler())
	column.add_child(MenuKit.label("Esc: back to the fight", &"HintLabel"))


func focus_first() -> void:
	_resume.grab_focus()


func _add(column: VBoxContainer, text: String, action: Callable) -> Button:
	var b := MenuKit.button(text)
	b.pressed.connect(action)
	column.add_child(b)
	return b
