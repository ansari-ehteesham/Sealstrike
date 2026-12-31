class_name MatchDirector
extends Node
## Runs the fight between the left and right fighter. Two modes:
##   MATCH    - rounds with a clock, best of (2 x rounds_to_win - 1), then a winner
##   PRACTICE - no clock; after a knock-out both refill and the fallen fighter gets up
##
## One round:
##   fade in -> "ROUND n" -> "FIGHT!" (fighters let go) -> K.O. or clock at 0
##   -> "K.O." / "TIME" (fighters held) -> fade out -> next round, or the match winner
## Talks to the HUD only through signals.

signal announced(text: String, subtext: String)
signal announcement_cleared
signal clock_changed(seconds_left: int)
signal clock_shown(shown: bool)
## Round wins so far, and how many are needed to win.
signal wins_changed(left_wins: int, right_wins: int, needed: int)
## closed = true fades the screen to black.
signal fade_requested(closed: bool, time: float)
## Moments the sound (and anything else) can react to, without reading the on-screen text.
signal round_called(final: bool)
signal fight_called
signal time_up
signal match_won
## The winner has been shown long enough: time for the results screen.
signal match_over(winner: Winner)

enum Mode { MATCH, PRACTICE }
## Who won a round or the match. (Not "Side": Godot already has a built-in enum of that name.)
enum Winner { LEFT, RIGHT, DRAW }

const TIME_TEXT := "TIME"

@export var rules: MatchRules

var mode: Mode = Mode.MATCH

## Hook for special moves made elsewhere (the Realm Seal draft in drafts/): true = the round
## clock stands still while a cut-in plays.
var clock_held: bool = false
var _left: Fighter
var _right: Fighter
var _left_start := 0.0
var _right_start := 0.0
var _wins: Array[int] = [0, 0]
var _round: int = 0
var _clock: float = 0.0
var _shown_seconds: int = -1
var _fighting: bool = false
var _ko_pending: bool = false
## Bumped on every new start, so waits left over from an old match stop when they wake up.
var _run: int = 0


## Starts a new match (or practice) with these fighters, placed at these start points.
func begin(left: Fighter, right: Fighter, left_start_x: float, right_start_x: float) -> void:
	_run += 1
	_left = left
	_right = right
	_left_start = left_start_x
	_right_start = right_start_x
	_wins = [0, 0]
	_round = 0
	_fighting = false
	_ko_pending = false
	announcement_cleared.emit()
	_shown_seconds = -1
	for fighter: Fighter in [left, right]:
		if fighter != null and not fighter.knocked_out.is_connected(_on_knocked_out):
			fighter.knocked_out.connect(_on_knocked_out)
	if left == null or right == null:
		return
	if mode == Mode.PRACTICE:
		clock_shown.emit(false)
		wins_changed.emit(0, 0, 0)
		_left.reset_for_round(_left_start, 1)
		_right.reset_for_round(_right_start, -1)
		_set_controls(true)
		fade_requested.emit(false, 0.0)
		return
	clock_shown.emit(true)
	_next_round()


## Stops everything and holds both fighters still (the title screen shows behind the menu).
func hold(left: Fighter, right: Fighter) -> void:
	_run += 1
	_left = left
	_right = right
	_fighting = false
	_ko_pending = false
	announcement_cleared.emit()
	clock_shown.emit(false)
	wins_changed.emit(0, 0, 0)
	_set_controls(false)
	fade_requested.emit(false, 0.0)


func _physics_process(delta: float) -> void:
	if not _fighting or clock_held:
		return
	_clock = maxf(_clock - delta, 0.0)
	_show_clock()
	if _clock <= 0.0:
		_end_round(_leader(), TIME_TEXT)


func _next_round() -> void:
	var run := _run
	_round += 1
	_set_controls(false)
	_left.reset_for_round(_left_start, 1)
	_right.reset_for_round(_right_start, -1)
	_clock = rules.round_time
	_show_clock()
	wins_changed.emit(_wins[0], _wins[1], rules.rounds_to_win)
	fade_requested.emit(false, rules.fade_time)
	var final := _wins[0] == rules.rounds_to_win - 1 and _wins[1] == rules.rounds_to_win - 1
	announced.emit("FINAL ROUND" if final else "ROUND %d" % _round, "")
	round_called.emit(final)
	if not await _wait(rules.round_intro_time, run):
		return
	announced.emit("FIGHT!", "")
	fight_called.emit()
	_set_controls(true)
	_fighting = true
	if not await _wait(rules.fight_text_time, run):
		return
	announcement_cleared.emit()


func _on_knocked_out() -> void:
	if mode == Mode.PRACTICE:
		_practice_knock_out()
		return
	# Wait until the end of this frame: the other fighter may be knocked out at the same moment.
	if _fighting and not _ko_pending:
		_ko_pending = true
		_resolve_knock_out.call_deferred()


func _resolve_knock_out() -> void:
	_ko_pending = false
	_end_round(_side_from(_right.health <= 0, _left.health <= 0), "K.O.")


func _end_round(winner: Winner, reason: String) -> void:
	var run := _run
	_fighting = false
	_set_controls(false)
	if winner == Winner.LEFT or winner == Winner.DRAW:
		_wins[0] += 1
	if winner == Winner.RIGHT or winner == Winner.DRAW:
		_wins[1] += 1
	announced.emit(reason, _round_result_text(winner))
	if reason == TIME_TEXT:
		time_up.emit()
	wins_changed.emit(_wins[0], _wins[1], rules.rounds_to_win)
	# First the fall, then the winner's pose.
	if not await _wait(rules.celebrate_after, run):
		return
	_celebrate(winner)
	if not await _wait(rules.round_end_time - rules.celebrate_after, run):
		return
	var left_won := _wins[0] >= rules.rounds_to_win
	var right_won := _wins[1] >= rules.rounds_to_win
	if not left_won and not right_won:
		fade_requested.emit(true, rules.fade_time)
		if not await _wait(rules.fade_time, run):
			return
		_next_round()
		return
	var match_winner := _side_from(left_won, right_won)
	announced.emit(_match_result_text(match_winner), "")
	match_won.emit()
	_celebrate(match_winner)
	if not await _wait(rules.match_end_time, run):
		return
	match_over.emit(match_winner)


func _celebrate(winner: Winner) -> void:
	if winner != Winner.DRAW:
		(_left if winner == Winner.LEFT else _right).celebrate()


## Practice: show K.O., refill both after a moment; the fallen fighter gets back up.
func _practice_knock_out() -> void:
	var run := _run
	announced.emit("K.O.", "")
	if not await _wait(rules.practice_refill_time, run):
		return
	announcement_cleared.emit()
	_left.restore_health()
	_right.restore_health()


## The fighter with more health left (as a share of their maximum) when time runs out.
func _leader() -> Winner:
	var left_share := float(_left.health) / _left.stats.max_health
	var right_share := float(_right.health) / _right.stats.max_health
	if is_equal_approx(left_share, right_share):
		return Winner.DRAW
	return _side_from(left_share > right_share, right_share > left_share)


## LEFT if only the left side made it, RIGHT if only the right, otherwise a DRAW.
func _side_from(left_made_it: bool, right_made_it: bool) -> Winner:
	if left_made_it and not right_made_it:
		return Winner.LEFT
	if right_made_it and not left_made_it:
		return Winner.RIGHT
	return Winner.DRAW


func _round_result_text(winner: Winner) -> String:
	if winner == Winner.DRAW:
		return "Draw"
	return "%s wins the round" % (_left if winner == Winner.LEFT else _right).display_name


func _match_result_text(winner: Winner) -> String:
	if winner == Winner.DRAW:
		return "DRAW GAME"
	return "%s WINS!" % (_left if winner == Winner.LEFT else _right).display_name.to_upper()


func _show_clock() -> void:
	var seconds := ceili(_clock)
	if seconds != _shown_seconds:
		_shown_seconds = seconds
		clock_changed.emit(seconds)


func _set_controls(enabled: bool) -> void:
	for fighter: Fighter in [_left, _right]:
		if fighter != null:
			fighter.controls_enabled = enabled


## Waits in real time (the knock-out slow motion must not stretch it); time spent paused does
## not count. Returns false when a new match was started meanwhile, so the old flow stops.
## Measured from the clock rather than with create_timer(..., ignore_time_scale = true):
## in Godot 4.8 those timers sometimes finished in half the time, cutting the round intro short.
func _wait(seconds: float, run: int) -> bool:
	var tree := get_tree()
	var left := seconds
	var last := Time.get_ticks_usec()
	while left > 0.0 and run == _run:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		if not tree.paused:
			left -= (now - last) / 1_000_000.0
		last = now
	return run == _run and is_inside_tree()
