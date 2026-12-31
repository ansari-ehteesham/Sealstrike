class_name Hud
extends CanvasLayer
## The on-screen display over the fight: health bars with names, the round clock, round
## markers, big announcements ("ROUND 1", "FIGHT!", "K.O."), the fade between rounds and the
## knock-out flash. It only shows what it is told.

## Announcements pop in from this size, over this many seconds.
const POP_SCALE := 1.6
const POP_TIME := 0.22
## The clock turns red for the last seconds of a round.
const CLOCK_WARNING_SECONDS := 10
const CLOCK_COLOR := Color(1.0, 0.95, 0.85)
const CLOCK_WARNING_COLOR := Color(1.0, 0.35, 0.25)
const FLASH_ALPHA := 0.7
const FLASH_TIME := 0.35

const MENU_THEME := preload("res://data/ui/menu_theme.tres")
const SpiritBar := preload("res://drafts/realm_seal_v1/spirit_bar.gd")
const EDGE := 40.0
const FACE_SIZE := Vector2(132.0, 132.0)
const FACE_TOP := 30.0
const SPIRIT_TOP := 124.0
const SPIRIT_SIZE := Vector2(440.0, 18.0)
const SLOTS_BOTTOM := 22.0
## The live hand drawing, under the clock.
const SUBTITLE_TOP := -122.0
const HAND_TOP := 132.0
const HAND_SIZE := Vector2(236.0, 200.0)

## A fighter's Spirit bar has just filled up (side 0 = left, 1 = right).
signal spirit_ready(side: int)

@onready var _root: Control = $Root
@onready var _left_bar: HealthBar = %LeftBar
@onready var _right_bar: HealthBar = %RightBar
@onready var _left_name: Label = %LeftName
@onready var _right_name: Label = %RightName
@onready var _left_marks: RoundMarks = %LeftMarks
@onready var _right_marks: RoundMarks = %RightMarks
@onready var _clock: Label = %Clock
@onready var _announce: Label = %Announce
@onready var _subtext: Label = %Subtext
@onready var _help: Label = %HelpLabel
@onready var _fade: ColorRect = %Fade
@onready var _flash: ColorRect = %Flash

var _announce_tween: Tween
var _fade_tween: Tween
var _flash_tween: Tween
var _faces: Array[FaceFrame] = []
var _spirit_bars: Array[SpiritBar] = []
var _slots: Array[ArtSlots] = []
var _banner: UltimateBanner
var _hand: HandView
var _subtitle: Label


func _ready() -> void:
	_root.theme = MENU_THEME
	for label: Label in [_clock, _announce]:
		label.theme_type_variation = &"TitleLabel"
	for side in 2:
		_add_side(side)
	_hand = HandView.new()
	_root.add_child(_hand)
	_hand.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hand.offset_left = -HAND_SIZE.x * 0.5
	_hand.offset_right = HAND_SIZE.x * 0.5
	_hand.offset_top = HAND_TOP
	_hand.offset_bottom = HAND_TOP + HAND_SIZE.y
	_hand.hide()
	_subtitle = MenuKit.centred("", &"SubtitleLabel")
	_root.add_child(_subtitle)
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle.offset_top = SUBTITLE_TOP
	_subtitle.offset_bottom = SUBTITLE_TOP + 50.0
	_banner = UltimateBanner.new()
	_root.add_child(_banner)
	# Announcements, the fade and the flash stay on top of everything else.
	for node: Control in [_flash, _announce, _subtext, _fade]:
		node.move_to_front()
	clear_announcement()
	_flash.color.a = 0.0
	_fade.color.a = 0.0


## Shows these two fighters. Called again whenever new fighters are placed.
func watch(left: Fighter, right: Fighter) -> void:
	_watch_one(left, _left_bar, _left_name)
	_watch_one(right, _right_bar, _right_name)


## The face by the health bar.
func show_face(side: int, entry: FighterEntry, palette: FighterPalette, grey: float) -> void:
	_faces[side].visible = entry != null
	if entry != null:
		_faces[side].show_fighter(entry, palette, side == 1, grey)


func spirit_bar(side: int) -> SpiritBar:
	return _spirit_bars[side]


## The special-move boxes for a human player; hidden for the computer.
func slots(side: int) -> ArtSlots:
	return _slots[side]


func play_banner(entry: FighterEntry, palette: FighterPalette, title: String, side: int) -> void:
	clear_announcement()  # "FIGHT!" may still be up
	_banner.play(entry, palette, title, side == 0)


## What a fighter is saying ("" = nothing).
func show_subtitle(text: String) -> void:
	_subtitle.text = text


## The live drawing of the player's hand (from the camera app).
func hand_view() -> HandView:
	return _hand


func announce(text: String, subtext: String) -> void:
	var same := _announce.visible and _announce.text == text
	_announce.text = text
	_subtext.text = subtext
	_announce.show()
	_subtext.visible = subtext != ""
	if same:
		return
	if _announce_tween != null:
		_announce_tween.kill()
	_announce.pivot_offset_ratio = Vector2(0.5, 0.5)
	_announce.scale = Vector2.ONE * POP_SCALE
	_announce.modulate.a = 0.0
	# Real time: announcements must not crawl during the knock-out slow motion.
	_announce_tween = create_tween().set_parallel(true).set_ignore_time_scale(true)
	_announce_tween.tween_property(_announce, "scale", Vector2.ONE, POP_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_announce_tween.tween_property(_announce, "modulate:a", 1.0, POP_TIME)


func clear_announcement() -> void:
	if _announce_tween != null:
		_announce_tween.kill()
	_announce.hide()
	_subtext.hide()


func set_clock(seconds_left: int) -> void:
	_clock.text = str(seconds_left)
	_clock.add_theme_color_override(&"font_color",
			CLOCK_WARNING_COLOR if seconds_left <= CLOCK_WARNING_SECONDS else CLOCK_COLOR)


func show_clock(shown: bool) -> void:
	_clock.visible = shown


func show_wins(left_wins: int, right_wins: int, needed: int) -> void:
	_left_marks.show_wins(left_wins, needed)
	_right_marks.show_wins(right_wins, needed)


## Fades the whole picture to black (closed) or back.
func fade(closed: bool, time: float) -> void:
	if _fade_tween != null:
		_fade_tween.kill()
	var target := 1.0 if closed else 0.0
	if time <= 0.0:
		_fade.color.a = target
		return
	_fade_tween = create_tween().set_ignore_time_scale(true)
	_fade_tween.tween_property(_fade, "color:a", target, time)


func flash_screen() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	_flash.color.a = FLASH_ALPHA
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash, "color:a", 0.0, FLASH_TIME).set_ease(Tween.EASE_OUT)


## Bottom-left note with the debug keys and what they are set to.
func show_help(text: String) -> void:
	_help.text = text
	_help.visible = text != ""


## A see-through sheet over the whole screen still costs the graphics chip a full screen of
## painting (about 3 ms each on a 3200x2000 laptop), so they are only shown while they show.
func _process(_delta: float) -> void:
	_flash.visible = _flash.color.a * _flash.modulate.a > 0.001
	_fade.visible = _fade.color.a * _fade.modulate.a > 0.001


func _add_side(side: int) -> void:
	var right := side == 1
	var preset := Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT
	var face := FaceFrame.new()
	_root.add_child(face)
	_put(face, preset, EDGE, FACE_TOP, FACE_SIZE)
	_faces.append(face)
	var bar := SpiritBar.new()
	bar.mirrored = right
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bar)
	_put(bar, preset, EDGE + FACE_SIZE.x + 14.0, SPIRIT_TOP, SPIRIT_SIZE)
	bar.became_ready.connect(func() -> void: spirit_ready.emit(side))
	_spirit_bars.append(bar)
	var boxes := ArtSlots.new()
	_root.add_child(boxes)
	var low := Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT
	_put(boxes, low, EDGE, -SLOTS_BOTTOM - ArtSlots.SLOT.y, boxes.custom_minimum_size)
	_slots.append(boxes)


## Places a control this far from the left or right edge, whatever the window's shape.
func _put(control: Control, preset: Control.LayoutPreset, from_edge: float, top: float, box: Vector2) -> void:
	control.set_anchors_preset(preset)
	var right := preset == Control.PRESET_TOP_RIGHT or preset == Control.PRESET_BOTTOM_RIGHT
	control.offset_left = -from_edge - box.x if right else from_edge
	control.offset_right = -from_edge if right else from_edge + box.x
	control.offset_top = top
	control.offset_bottom = top + box.y


func _watch_one(fighter: Fighter, bar: HealthBar, name_label: Label) -> void:
	bar.visible = fighter != null
	name_label.visible = fighter != null
	if fighter == null:
		return
	name_label.text = fighter.display_name
	bar.set_health(fighter.health, fighter.stats.max_health)
	fighter.health_changed.connect(bar.set_health)
