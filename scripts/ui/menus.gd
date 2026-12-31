class_name Menus
extends CanvasLayer
## Owns every menu screen and moves between them. It keeps running while the game is paused,
## and it pauses the game only for the pause menu.
##
##   title --mode--> select --> versus screen --> fight --> results --> rematch / next / title
##   title --page--> options, hand seals, how to play, credits --Esc--> title
##   fight --Esc--> pause --> options / how to play --Esc--> pause

signal fight_chosen(plan: FightPlan)
signal versus_finished
signal settings_changed
signal restart_requested
signal rematch_requested
signal next_requested
signal main_menu_requested
signal quit_requested
signal camera_toggled(on: bool)
signal camera_stepped(step: int)

const MENU_THEME := preload("res://data/ui/menu_theme.tres")
const FADE_TIME := 0.16

@export var move_sound: AudioStream
@export var select_sound: AudioStream
@export var back_sound: AudioStream

## True while a fight is on screen, so Esc may pause it.
var fight_running: bool = false
var camera_page: CameraMenu
var results: ResultsMenu

var _roster: Array[FighterEntry] = []
var _root: Control
var _curtain: ColorRect
var _title: TitleMenu
var _pause: PauseMenu
var _options: OptionsMenu
var _select: FighterSelectMenu
var _versus: VersusScreen
var _guide: GuideMenu
var _credits: CreditsMenu
var _screens: Array[Control] = []
## Where Esc goes from a page (title or pause).
var _return_to: Control
var _sound: AudioStreamPlayer
var _choose_sound: AudioStreamPlayer
## Silent while a screen opens and gives its first line the focus.
var _quiet: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.theme = MENU_THEME
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_title = TitleMenu.new()
	_pause = PauseMenu.new()
	_options = OptionsMenu.new()
	_select = FighterSelectMenu.new()
	_versus = VersusScreen.new()
	results = ResultsMenu.new()
	_guide = GuideMenu.new()
	camera_page = CameraMenu.new()
	_credits = CreditsMenu.new()
	_screens = [_title, _pause, _options, _select, _versus, results, _guide, camera_page, _credits]
	for screen in _screens:
		screen.visible = false
		_root.add_child(screen)
	_curtain = ColorRect.new()
	_curtain.color = Color(0, 0, 0, 0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_curtain)
	_connect_screens()
	_sound = _player(move_sound)
	_choose_sound = _player(select_sound)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Everything the screens need to know about the game, once at the start.
func setup(roster: Array[FighterEntry], stages: Array[StageData], levels: Array[CpuDifficulty], seals: Array[String]) -> void:
	_roster = roster
	_select.setup(roster, stages, levels)
	_guide.setup(roster, seals)
	var both: Array[String] = []
	for slot in seals.size():
		both.append(" / ".join(roster.map(func(entry: FighterEntry) -> String: return entry.move_name(slot))))
	camera_page.setup(seals, both)
	_guide.back_pressed.connect(_leave_page)
	camera_page.back_pressed.connect(_leave_page)
	camera_page.toggled.connect(camera_toggled.emit)
	camera_page.camera_stepped.connect(camera_stepped.emit)
	_listen_to_buttons(_root)


func is_open() -> bool:
	return _screens.any(func(screen: Control) -> bool: return screen.visible)


func show_title() -> void:
	get_tree().paused = false
	fight_running = false
	_show(_title)
	_title.open(_roster)
	_focus(_title.focus_first)


func show_versus(plan: FightPlan, palette: FighterPalette, opponent_name: String, place: String) -> void:
	_show(_versus)
	_versus.play(_roster[plan.player], _roster[plan.opponent], palette, opponent_name, plan.heading, place)


func show_results() -> void:
	fight_running = false
	_show(results)
	_focus(results.focus_first)


func show_pause() -> void:
	get_tree().paused = true
	_show(_pause)
	_focus(_pause.focus_first)


## Back to the fight.
func close() -> void:
	_show(null)
	get_tree().paused = false


## The stage under a full menu does not need drawing.
func covers_stage() -> bool:
	return is_open() and not _pause.visible and _return_to != _pause


func _connect_screens() -> void:
	_title.mode_pressed.connect(_open_select)
	_title.page_pressed.connect(_open_page)
	_title.quit_pressed.connect(quit_requested.emit)
	_select.chosen.connect(func(plan: FightPlan) -> void: fight_chosen.emit(plan))
	_select.closed.connect(_back_to_title)
	_versus.finished.connect(versus_finished.emit)
	results.next_pressed.connect(next_requested.emit)
	results.rematch_pressed.connect(rematch_requested.emit)
	results.select_pressed.connect(func() -> void: _open_select(_last_kind))
	results.main_menu_pressed.connect(main_menu_requested.emit)
	_pause.resume_pressed.connect(close)
	_pause.restart_pressed.connect(func() -> void:
		close()
		restart_requested.emit())
	_pause.guide_pressed.connect(_open_page.bind(&"guide"))
	_pause.options_pressed.connect(_open_page.bind(&"options"))
	_pause.main_menu_pressed.connect(func() -> void:
		close()
		main_menu_requested.emit())
	_pause.quit_pressed.connect(quit_requested.emit)
	_options.changed.connect(settings_changed.emit)
	_options.back_pressed.connect(_leave_page)
	_credits.back_pressed.connect(_leave_page)


func _unhandled_input(event: InputEvent) -> void:
	var back := event.is_action_pressed(&"ui_cancel")
	if not back and not event.is_action_pressed(&"pause"):
		return
	if _versus.visible or _title.visible:
		return
	if back and _select.visible:
		_play_back()
		_select.go_back()
	elif back and results.visible:
		_play_back()
		main_menu_requested.emit()
	elif _options.visible or _guide.visible or camera_page.visible or _credits.visible:
		_play_back()
		_leave_page()
	elif _pause.visible:
		_play_back()
		close()
	elif not is_open() and fight_running:
		show_pause()
	else:
		return
	get_viewport().set_input_as_handled()


var _last_kind: FightPlan.Kind = FightPlan.Kind.VERSUS


func _open_select(kind: FightPlan.Kind) -> void:
	_last_kind = kind
	var plan := FightPlan.new()
	plan.kind = kind
	plan.player = GameSettings.player_fighter
	plan.opponent = GameSettings.opponent_fighter
	plan.stage = GameSettings.stage
	plan.level = GameSettings.difficulty
	_show(_select)
	_focus(_select.begin.bind(plan))


func _back_to_title() -> void:
	_show(_title)
	_focus(_title.focus_first)


func _open_page(page: StringName) -> void:
	_return_to = _pause if _pause.visible else _title
	var screen: Control = {&"options": _options, &"guide": _guide, &"camera": camera_page, &"credits": _credits}[page]
	if screen == _options:
		_options.backdrop.visible = _return_to == _title
		_options.refresh()
	_show(screen)
	_focus(Callable(screen, &"focus_first"))


func _leave_page() -> void:
	GameSettings.save_settings()
	var target := _return_to
	_return_to = null
	_show(target)
	_focus(Callable(target, &"focus_first"))


## A quick dip to black hides the cut between two screens.
func _show(screen: Control) -> void:
	for each in _screens:
		each.visible = each == screen
	if screen == null or screen == _title or screen == _pause:
		if screen != null:
			_return_to = null
	_curtain.color.a = 0.85 if screen != _pause else 0.0
	_curtain.show()
	var lift := create_tween()
	lift.tween_property(_curtain, "color:a", 0.0, FADE_TIME)
	# Hidden afterwards: an invisible full-screen sheet still costs drawing time.
	lift.tween_callback(_curtain.hide)


func _focus(action: Callable) -> void:
	_quiet = true
	action.call()
	_quiet = false


func _listen_to_buttons(node: Node) -> void:
	for button in node.find_children("*", "Button", true, false):
		(button as Button).pressed.connect(_choose_sound.play)


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = &"SFX"
	add_child(player)
	return player


func _play_back() -> void:
	_choose_sound.stop()
	_sound.stream = back_sound
	_sound.play()


func _on_focus_changed(control: Control) -> void:
	if not _quiet and is_open() and control != null and control.is_visible_in_tree():
		_sound.stream = move_sound
		_sound.play()
