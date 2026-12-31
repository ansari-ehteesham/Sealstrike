class_name CreditsMenu
extends Control
## Who and what made the game, and the licences that go with it.

signal back_pressed

const INTRO := "A fighting game you can play with your hands: real hand seals start the special moves."
const ROWS := [["Game engine", "Godot Engine (MIT licence)"],
	["Hand tracking", "MediaPipe by Google (Apache 2.0), OpenCV (Apache 2.0), NumPy (BSD)"],
	["Fonts", "Reggae One and RocknRoll One by Fontworks (SIL Open Font Licence)"],
	["Voices", "Made with Kokoro-82M text-to-speech (Apache 2.0); lines written for this game"],
	["Music and sound", "Composed and made in code for this game"],
	["Pictures", "Made with AI picture and video tools, then cut, cleaned and animated for the game"]]
const OUTRO := "The full licence texts are in THIRD_PARTY_NOTICES.txt next to the game."

var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackdrop.new())
	var page := MenuKit.page("Page")
	add_child(page)
	var column := MenuKit.column(page)
	column.add_child(MenuKit.label("CREDITS", &"HeadingLabel"))
	column.add_child(MenuKit.spacer(30.0))
	column.add_child(MenuKit.label(INTRO))
	column.add_child(MenuKit.spacer(30.0))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 50)
	grid.add_theme_constant_override(&"v_separation", 16)
	column.add_child(grid)
	for row: Array in ROWS:
		grid.add_child(MenuKit.label(row[0], &"SelectedRowLabel"))
		grid.add_child(MenuKit.label(row[1]))
	column.add_child(MenuKit.spacer(30.0))
	column.add_child(MenuKit.label(OUTRO, &"HintLabel"))
	column.add_child(MenuKit.filler())
	_back = MenuKit.button("Back", 300.0)
	_back.pressed.connect(back_pressed.emit)
	column.add_child(_back)


func focus_first() -> void:
	_back.grab_focus()
