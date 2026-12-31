extends Node
## The game's one main screen: the menus over a live stage, then the fight on that stage.
## A FightPlan (filled in by the menus) says who fights whom, where and how.
##
##   menus --fight_chosen(plan)--> _prepare: builds stage and fighters behind the VS screen
##   VS screen ends --> _start: rounds begin
##   match_over --> results screen --> rematch, next arcade fight, or the title
## Test keys: Tab = next stage, F4 = stage effects. In practice: F1 = what the dummy does,
## F7 = fill Spirit. Test builds only: F3 = computer level.

const NEXT_STAGE_KEY := KEY_TAB
const DIFFICULTY_KEY := KEY_F3
const FILL_KEY := KEY_F7
## Real seconds to wait after stopping the sounds before quitting (see _quit_cleanly).
const QUIT_AUDIO_WAIT := 0.3
## The practice dummy: any fighter, greyed out and tinted cool so it never looks like a rival.
const DUMMY_GREY := 0.85
const DUMMY_TINT := Color(0.75, 0.8, 0.92, 1.0)
const DUMMY_NAME := "Practice Dummy"
## In practice an empty Spirit bar fills itself again after this long.
const PRACTICE_REFILL := 1.5
const DRAW_LINE := "Neither falls. Neither yields."
const MOVE_SLOTS := {"art_1": 0, "art_2": 1, "art_3": 2, "ultimate": SealArts.ULTIMATE}
const MOVE_ACTIONS: Array[String] = ["art_1", "art_2", "art_3", "ultimate"]
const RealmSeal := preload("res://drafts/realm_seal_v1/realm_seal.gd")
const VoidRealm := preload("res://drafts/void_realm_v1/void_realm.gd")
const SpiritMeter := preload("res://drafts/realm_seal_v1/spirit_meter.gd")

@export var stages: Array[PackedScene] = []
## The fighters to choose from on the select screen.
@export var roster: Array[FighterEntry] = []
## Computer difficulty levels, easiest first.
@export var cpu_levels: Array[CpuDifficulty] = []
@export var ladder: ArcadeLadder
@export var title_music: AudioStream
@export var results_music: AudioStream
@export var banner_sound: AudioStream
@export var ready_sound: AudioStream
@export var refused_sound: AudioStream

var _plan := FightPlan.new()
var _current: Stage
var _dummy_mode: DummyController.Mode = DummyController.Mode.STAND
var _left: Fighter
var _right: Fighter
var _realm_seal: RealmSeal
var _void_realm: VoidRealm
var _arts: SealArts
var _stats: FightStats
var _music: MusicPlayer
var _voice: UltimateVoice
var _caster: SealCaster
var _camera_app: SealCamera
var _refill_wait: float = 0.0
var _match_seconds: float = 0.0
var _stage_data: Array[StageData] = []

@onready var _hud: Hud = $Hud
@onready var _match: MatchDirector = $Match
@onready var _effects: FightEffects = $Effects
@onready var _sounds: FightSounds = $Sounds
@onready var _menus: Menus = $Menus


func _ready() -> void:
	# Closing the window goes through _quit_cleanly instead of quitting at once.
	get_tree().auto_accept_quit = false
	InputSetup.register()
	GameSettings.load_settings()
	GameSettings.stage = clampi(GameSettings.stage, 0, stages.size() - 1)
	GameSettings.difficulty = clampi(GameSettings.difficulty, 0, cpu_levels.size() - 1)
	GameSettings.player_fighter = clampi(GameSettings.player_fighter, 0, roster.size() - 1)
	GameSettings.opponent_fighter = clampi(GameSettings.opponent_fighter, 0, roster.size() - 1)
	GameSettings.apply_audio()
	GameSettings.apply_window()
	for scene in stages:
		var stage := scene.instantiate() as Stage
		_stage_data.append(stage.data)
		stage.free()
	_music = MusicPlayer.new()
	add_child(_music)
	_voice = UltimateVoice.new()
	add_child(_voice)
	_voice.subtitle_changed.connect(_hud.show_subtitle)
	_add_specials()
	_add_hand_seals()
	_connect_match()
	_connect_menus()
	if GameSettings.camera_on:
		_camera_app.start(GameSettings.camera_index)
	_show_title()


func _add_specials() -> void:
	_realm_seal = RealmSeal.new()
	add_child(_realm_seal)
	_void_realm = VoidRealm.new()
	_void_realm.realm_seal = _realm_seal
	add_child(_void_realm)
	_arts = SealArts.new()
	add_child(_arts)
	_arts.set_ultimates({&"inkbound_scroll": _realm_seal.cast_for, &"void_realm": _void_realm.cast_for})
	_realm_seal.opened.connect(_on_ultimate_opened)
	_void_realm.opened.connect(_on_ultimate_opened)
	_arts.refused.connect(_on_art_refused)
	_arts.art_cast.connect(_on_art_cast)


## Hand seals from the camera app play the left fighter's special moves.
func _add_hand_seals() -> void:
	_caster = SealCaster.new()
	add_child(_caster)
	_caster.setup(func() -> bool: return not _menus.is_open())
	_camera_app = SealCamera.new()
	add_child(_camera_app)
	_caster.move_made.connect(func(move: String, wait: float) -> void:
		if MOVE_SLOTS.has(move):
			_arts.ask(_left, MOVE_SLOTS[move], wait))


func _connect_match() -> void:
	_match.announced.connect(_hud.announce)
	_match.announcement_cleared.connect(_hud.clear_announcement)
	_match.clock_changed.connect(_hud.set_clock)
	_match.clock_shown.connect(_hud.show_clock)
	_match.wins_changed.connect(_hud.show_wins)
	_match.fade_requested.connect(_hud.fade)
	_match.fade_requested.connect(_on_fade_requested)
	_match.match_over.connect(_on_match_over)
	_effects.screen_flash_requested.connect(_hud.flash_screen)
	_sounds.watch_match(_match)
	_hud.spirit_ready.connect(func(side: int) -> void:
		var fighter := _left if side == 0 else _right
		if fighter != null and fighter.controls_enabled and not _menus.is_open():
			_sounds.play(ready_sound, -4.0, 1.0))


func _connect_menus() -> void:
	_menus.setup(roster, _stage_data, cpu_levels, _seals())
	_menus.fight_chosen.connect(_on_fight_chosen)
	_menus.versus_finished.connect(_start)
	_menus.settings_changed.connect(_apply_settings)
	_menus.restart_requested.connect(_restart)
	_menus.rematch_requested.connect(_rematch)
	_menus.next_requested.connect(_next_arcade_fight)
	_menus.main_menu_requested.connect(_show_title)
	_menus.quit_requested.connect(_quit_cleanly)
	_menus.camera_toggled.connect(_on_camera_toggled)
	_menus.camera_stepped.connect(_on_camera_stepped)
	_menus.camera_page.refresh(_camera_app)
	_camera_app.state_changed.connect(func(_state: SealCamera.State) -> void:
		_menus.camera_page.refresh(_camera_app)
		_show_hand_view())
	if _caster.listener != null:
		_caster.listener.status_received.connect(_camera_app.on_status)
		_menus.camera_page.hand.listen(_caster.listener)
		_hud.hand_view().listen(_caster.listener)
		_caster.seal_made.connect(_menus.camera_page.light)


## The hand seal of each slot, in slot order.
func _seals() -> Array[String]:
	var seals: Array[String] = []
	for move in MOVE_ACTIONS:
		seals.append(_caster.seal_for(move))
	return seals


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_cleanly()


## A sound that is still playing keeps its file in use until the audio engine next mixes;
## quitting at once prints "resources still in use at exit". Stop every sound, give the
## audio engine a moment (real time, so K.O. slow motion cannot stretch it), then quit.
func _quit_cleanly() -> void:
	GameSettings.save_settings()
	_camera_app.stop()
	for node in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		(node as AudioStreamPlayer).stop()
	await get_tree().create_timer(QUIT_AUDIO_WAIT, true, false, true).timeout
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _menus.is_open():
		return
	var practice := _plan.kind == FightPlan.Kind.PRACTICE
	if key.physical_keycode == NEXT_STAGE_KEY and (practice or OS.is_debug_build()):
		_plan.stage = (_plan.stage + 1) % stages.size()
		_restart()
	elif key.physical_keycode == DIFFICULTY_KEY and OS.is_debug_build():
		_plan.level = (_plan.level + 1) % cpu_levels.size()
		for child in _right.get_children():
			if child is CpuController:
				(child as CpuController).difficulty = cpu_levels[_plan.level]
	elif key.physical_keycode == FILL_KEY and (practice or OS.is_debug_build()):
		(_realm_seal.spirit_meters()[_left] as SpiritMeter).fill()


func _process(delta: float) -> void:
	if _menus.is_open():
		return
	_match_seconds += delta
	if _plan.kind == FightPlan.Kind.PRACTICE and _menus.fight_running:
		_refill_spirit(delta)


## Practice: Spirit never runs dry for long, so every move can be tried again and again.
func _refill_spirit(delta: float) -> void:
	var meter := _realm_seal.spirit_meters().get(_left) as SpiritMeter
	if meter == null or meter.paused or meter.is_full():
		_refill_wait = 0.0
		return
	_refill_wait += delta
	if _refill_wait >= PRACTICE_REFILL:
		meter.fill()


# --------------------------------------------------------------------- the flow

func _show_title() -> void:
	_plan = FightPlan.new()
	_plan.stage = GameSettings.stage
	_build()
	_match.hold(_left, _right)
	_hud.visible = false
	_current.visible = false
	_music.play(title_music)
	_menus.show_title()


func _on_fight_chosen(plan: FightPlan) -> void:
	_plan = plan
	GameSettings.player_fighter = plan.player
	if plan.kind == FightPlan.Kind.ARCADE:
		ladder.prepare(plan, roster)
	else:
		GameSettings.opponent_fighter = plan.opponent
		GameSettings.stage = plan.stage
		GameSettings.difficulty = plan.level
		plan.heading = {FightPlan.Kind.VERSUS: cpu_levels[plan.level].display_name.to_upper(),
				FightPlan.Kind.TWO_PLAYERS: "TWO PLAYERS", FightPlan.Kind.PRACTICE: "PRACTICE"}[plan.kind]
	GameSettings.save_settings()
	_prepare()


## Builds the fight behind the VS screen (practice starts at once).
func _prepare() -> void:
	_build()
	_match.hold(_left, _right)
	_hud.visible = false
	_music.play(_current.data.music)
	if _plan.kind == FightPlan.Kind.PRACTICE:
		_start()
		return
	_menus.show_versus(_plan, _right_palette(), _right_name(), _current.data.display_name)
	_sounds.play(banner_sound, -3.0, 1.0)


func _start() -> void:
	_match_seconds = 0.0
	_stats = FightStats.new()
	_stats.watch(_left, _right)
	_menus.close()
	_menus.fight_running = true
	_hud.visible = true
	_show_hand_view()
	_match.mode = MatchDirector.Mode.MATCH if _plan.is_match() else MatchDirector.Mode.PRACTICE
	_match.begin(_left, _right, _current.data.left_start_x, _current.data.right_start_x)


## The same fight from the beginning, without the VS screen.
func _restart() -> void:
	_build()
	_music.play(_current.data.music)
	_start()


func _rematch() -> void:
	_prepare()


func _next_arcade_fight() -> void:
	_plan.arcade_step += 1
	ladder.prepare(_plan, roster)
	_prepare()


func _on_match_over(winner: MatchDirector.Winner) -> void:
	var left_won := winner == MatchDirector.Winner.LEFT
	var draw := winner == MatchDirector.Winner.DRAW
	var arcade := _plan.kind == FightPlan.Kind.ARCADE
	_plan.arcade_time += _match_seconds
	var entry := roster[_plan.player if left_won else _plan.opponent]
	var title := "%s WINS" % (_left.display_name if left_won else _right.display_name).to_upper()
	var line := "\"%s\"" % entry.win_line
	var cleared := arcade and left_won and ladder.is_last(_plan)
	if draw:
		title = "DRAW"
		line = DRAW_LINE
	elif cleared:
		title = "LADDER CLEARED"
		line = _record_arcade(entry)
	elif arcade and left_won:
		line = "Fight %d of %d won" % [_plan.arcade_step + 1, ladder.steps.size()]
	var names: Array[String] = [_left.display_name, _right.display_name]
	var rematch := "Rematch"
	if arcade:
		rematch = "" if left_won else "Try again"
	_menus.results.open(title, line, null if draw else entry, null if left_won else _right_palette(), names, _stats,
			arcade and left_won and not cleared, rematch, not arcade or cleared)
	_hud.visible = false
	_music.play(results_music)
	_menus.show_results()


## Keeps the best time per fighter and says how this run did.
func _record_arcade(entry: FighterEntry) -> String:
	var best: float = GameSettings.arcade_best.get(entry.display_name, INF)
	var is_best := _plan.arcade_time < best
	if is_best:
		GameSettings.arcade_best[entry.display_name] = _plan.arcade_time
		GameSettings.save_settings()
	return "Time %s%s" % [_clock_text(_plan.arcade_time), "   New best!" if is_best else "   Best %s" % _clock_text(best)]


func _clock_text(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


# --------------------------------------------------------------------- building a fight

func _build() -> void:
	_arts.clear()
	_voice.hush()
	if _current != null:
		# Removed at once so the old stage's camera cannot stay active for a frame.
		remove_child(_current)
		_current.queue_free()
	_current = stages[_plan.stage].instantiate() as Stage
	add_child(_current)
	var two := _plan.kind == FightPlan.Kind.TWO_PLAYERS
	_left = _place(roster[_plan.player].scene, _current.data.left_start_x, false)
	_right = _place(roster[_plan.opponent].scene, _current.data.right_start_x, true)
	_right.display_name = _right_name()
	_left.opponent = _right
	_right.opponent = _left
	var palette := _right_palette()
	if palette != null:
		_feedback(_right).apply_palette(palette)
	_add_player(_left, "p1_" if two else "")
	if two:
		_left.display_name += "  1P"
		InputSetup.share_gamepads()
		_add_player(_right, "p2_")
	elif _plan.kind == FightPlan.Kind.PRACTICE:
		_add_dummy()
	else:
		var cpu := CpuController.new()
		cpu.difficulty = cpu_levels[_plan.level]
		cpu.arts = _arts
		_right.add_child(cpu)
	_hud.watch(_left, _right)
	_hud.show_face(0, roster[_plan.player], null, 0.0)
	_hud.show_face(1, roster[_plan.opponent], palette, _dummy_grey())
	_effects.watch([_left, _right], _current)
	_sounds.watch([_left, _right])
	_realm_seal.watch(_left, _right, _current, _match, _hud)
	_void_realm.watch(_left, _right, _current, _match)
	_arts.watch(_left, _right, _current, _realm_seal.spirit_meters())
	_show_slots(two)
	var camera := _camera()
	if camera != null:
		camera.track([_left, _right])
	_apply_settings()
	_show_help()


func _add_player(fighter: Fighter, prefix: String) -> void:
	var controller := PlayerController.new()
	controller.prefix = prefix
	fighter.add_child(controller)


func _add_dummy() -> void:
	_right.modulate = DUMMY_TINT
	_feedback(_right).set_grey(DUMMY_GREY)
	var brain := DummyController.new()
	_right.add_child(brain)
	brain.mode_changed.connect(_on_dummy_mode_changed)
	brain.set_mode(_dummy_mode)


func _right_name() -> String:
	if _plan.opponent_name != "":
		return _plan.opponent_name
	var own := roster[_plan.opponent].display_name
	match _plan.kind:
		FightPlan.Kind.PRACTICE:
			return DUMMY_NAME
		FightPlan.Kind.TWO_PLAYERS:
			return own + "  2P"
	return own


## Other colours when both sides are the same fighter, or when the ladder says so.
func _right_palette() -> FighterPalette:
	if _plan.opponent_palette != null:
		return _plan.opponent_palette
	return roster[_plan.opponent].alt_palette if _plan.opponent == _plan.player and _plan.is_match() else null


func _dummy_grey() -> float:
	return DUMMY_GREY if _plan.kind == FightPlan.Kind.PRACTICE else 0.0


## The move boxes: one set for the player, two sets in a two-player match.
func _show_slots(two: bool) -> void:
	for side in 2:
		var boxes := _hud.slots(side)
		boxes.visible = side == 0 or two
		if boxes.visible:
			var keys: Array[String] = []
			for action in MOVE_ACTIONS:
				keys.append(InputSetup.key_name(StringName(("p%d_" % (side + 1) if two else "") + action)))
			boxes.show_for(_left if side == 0 else _right, _arts, keys, _seals())
	for side in 2:
		var fighter := _left if side == 0 else _right
		var notches: Array[float] = []
		for art in fighter.arts:
			notches.append(art.cost / 100.0)
		_hud.spirit_bar(side).notches = notches


## Puts the options into effect on the current stage (called after every change).
func _apply_settings() -> void:
	GameSettings.apply_audio()
	GameSettings.apply_window()
	_effects.screen_flash = GameSettings.flash
	var camera := _camera()
	if camera != null:
		camera.shake_strength = GameSettings.shake
		camera.follow_enabled = GameSettings.camera_follow


func _camera() -> StageCamera:
	return _current.get_node_or_null(^"Camera") as StageCamera if _current != null else null


## While the screen is black between rounds the fighters are moved back to their start
## points; the camera jumps with them instead of gliding across the stage.
func _on_fade_requested(closed: bool, _time: float) -> void:
	if closed:
		_arts.clear()
	var camera := _camera()
	if camera != null and not closed:
		camera.snap()


# --------------------------------------------------------------------- special moves on screen

func _side_of(fighter: Fighter) -> int:
	return 0 if fighter == _left else 1


func _on_ultimate_opened(caster: Fighter, move_name: String) -> void:
	var side := _side_of(caster)
	_arts.clear()
	if _stats != null:
		_stats.arts[side] += 1
	var entry := roster[_plan.player if side == 0 else _plan.opponent]
	_hud.play_banner(entry, null if side == 0 else _right_palette(), move_name, side)
	_voice.speak(entry)
	_hud.slots(side).used(SealArts.ULTIMATE)
	_sounds.play(banner_sound, 0.0, 1.0)
	_music.duck(true)
	_wait_for_ultimate_end()


func _wait_for_ultimate_end() -> void:
	while _realm_seal.is_playing() or _void_realm.is_playing():
		await get_tree().process_frame
	_music.duck(false)


func _on_art_refused(fighter: Fighter, slot: int) -> void:
	_hud.slots(_side_of(fighter)).refuse(slot)
	if fighter == _left or _plan.kind == FightPlan.Kind.TWO_PLAYERS:
		_sounds.play(refused_sound, -4.0, 1.0)


func _on_art_cast(fighter: Fighter, art: SealArt) -> void:
	var side := _side_of(fighter)
	_hud.slots(side).used(fighter.arts.find(art))
	if _stats != null:
		_stats.arts[side] += 1


# --------------------------------------------------------------------- hand-seal camera

func _on_camera_toggled(on: bool) -> void:
	GameSettings.camera_on = on
	if on:
		_camera_app.start(GameSettings.camera_index)
	else:
		_camera_app.stop()
	_menus.camera_page.refresh(_camera_app)


func _on_camera_stepped(step: int) -> void:
	GameSettings.camera_index = posmod(GameSettings.camera_index + step, GameSettings.MAX_CAMERA + 1)
	if GameSettings.camera_on:
		_camera_app.start(GameSettings.camera_index)
	_menus.camera_page.refresh(_camera_app)


func _show_hand_view() -> void:
	_hud.hand_view().visible = _camera_app.is_on()


# --------------------------------------------------------------------- small helpers

func _on_dummy_mode_changed(mode_name: String) -> void:
	_dummy_mode = DummyController.MODE_NAMES.find(mode_name) as DummyController.Mode
	_show_help()


func _show_help() -> void:
	_hud.show_help("Dummy: %s (F1)     Stage (Tab)     Pause (Esc)" % DummyController.MODE_NAMES[_dummy_mode]
			if _plan.kind == FightPlan.Kind.PRACTICE else "")


func _feedback(fighter: Fighter) -> HitFeedback:
	return fighter.get_node(^"HitFeedback") as HitFeedback


func _place(scene: PackedScene, x: float, face_left: bool) -> Fighter:
	var fighter := scene.instantiate() as Fighter
	fighter.position = Vector2(x, _current.data.floor_y)
	_current.add_child(fighter)
	_feedback(fighter).set_light(_current.data.fighter_tint, _current.data.rim_light)
	fighter.facing = -1 if face_left else 1
	fighter.set_stage(_current.data.floor_y, _current.data.left_limit, _current.data.right_limit)
	return fighter
