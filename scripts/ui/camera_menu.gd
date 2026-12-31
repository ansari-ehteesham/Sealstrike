class_name CameraMenu
extends Control
## Hand seals: turn the camera on, see your own hand as a drawing, and try each seal. A seal
## lights up when it counted.

signal toggled(on: bool)
signal camera_stepped(step: int)
signal back_pressed

const PRIVACY := "Your camera picture never leaves this computer and is never saved.\nThe game only gets the places of 21 finger points."
const HOW := {
	"open_hand": "All five fingers spread",
	"index_pinky": "Index and little finger up",
	"thumb_pinky": "Thumb and little finger out",
	"crossed_fingers": "Hand sideways, middle finger over index",
}
const LIT := Color(0.45, 1.0, 0.55)
const PLAIN := Color(1.0, 0.95, 0.85)
const LIT_TIME := 1.4

var hand: HandView
var _toggle: Button
var _which: Button
var _state: Label
var _glyphs: Dictionary = {}
var _lit: Dictionary = {}


func setup(seals: Array[String], move_names: Array[String]) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackdrop.new())
	var page := MenuKit.page("Page")
	add_child(page)
	var column := MenuKit.column(page)
	column.add_child(MenuKit.label("HAND SEALS", &"HeadingLabel"))
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override(&"separation", 80)
	column.add_child(halves)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 10)
	halves.add_child(left)
	_toggle = MenuKit.button("")
	_toggle.pressed.connect(func() -> void: toggled.emit(not GameSettings.camera_on))
	left.add_child(_toggle)
	_which = MenuKit.choice(camera_stepped.emit)
	left.add_child(_which)
	_state = MenuKit.label("", &"SelectedRowLabel")
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state.custom_minimum_size = Vector2(620, 84)
	left.add_child(_state)
	hand = HandView.new()
	hand.custom_minimum_size = Vector2(620, 440)
	left.add_child(hand)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 34)
	grid.add_theme_constant_override(&"v_separation", 20)
	halves.add_child(grid)
	for i in seals.size():
		var glyph := SealGlyph.make(seals[i], Vector2(120, 142))
		_glyphs[seals[i]] = glyph
		grid.add_child(glyph)
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_child(MenuKit.label(HandView.nice(seals[i])))
		words.add_child(MenuKit.label(HOW.get(seals[i], ""), &"HintLabel"))
		words.add_child(MenuKit.label(move_names[i], &"SelectedRowLabel"))
		grid.add_child(words)
	column.add_child(MenuKit.filler())
	column.add_child(MenuKit.label(PRIVACY, &"HintLabel"))
	var back := MenuKit.button("Back", 300.0)
	back.pressed.connect(back_pressed.emit)
	column.add_child(back)


func refresh(camera: SealCamera) -> void:
	_toggle.text = "Camera   %s" % ("ON" if GameSettings.camera_on else "OFF")
	_which.text = "Which camera   <  %d  >" % (GameSettings.camera_index + 1)
	_state.text = camera.text()


func light(seal_name: String) -> void:
	_lit[seal_name] = LIT_TIME


func focus_first() -> void:
	_toggle.grab_focus()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	for seal: String in _glyphs:
		_lit[seal] = maxf(_lit.get(seal, 0.0) - delta, 0.0)
		(_glyphs[seal] as SealGlyph).color = PLAIN.lerp(LIT, clampf(_lit[seal] * 2.0, 0.0, 1.0))
