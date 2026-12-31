class_name CpuController
extends Node
## The computer opponent's brain, attached to the fighter it controls. It sets the same
## wants_* inputs the keyboard would, so it plays by exactly the same rules.
##
##   look   - every physics step: is the opponent attacking, in the air, recovering, down?
##   react  - an attack seen starting is answered after reaction_time (guard, duck, or not)
##   think  - every think_interval: pick a plan (walk in, attack, step back, wait, jump in)
##   act    - the current plan turns into button presses until it ends
## Plans last a while once chosen, so the fighter never flickers between two ideas.

enum Plan { WAIT, APPROACH, RETREAT, GUARD, JAB, KICK, JUMP_IN, DASH_IN, ART, DASH_OUT }

## A little margin inside the exact reach, so attacks are thrown when they will land.
const REACH_MARGIN := 15.0
## Plan lengths, in seconds.
const STEP_TIME := 0.25
const GUARD_TIME := 0.4
const WAIT_TIME := 0.15
## The hook is pressed this many steps after the jab when going for J J.
const COMBO_PRESS_DELAY := 5
## Never gets closer than this on purpose (it would just push the opponent).
const TOO_CLOSE := 150.0
## From kick range, how often to step in for jabs instead of kicking.
const STEP_IN_CHANCE := 0.45
## Against longer arms, walking in slowly only gets it hit: dash this many times as often.
const OUTREACHED_DASH := 2.5
## Seal arts by distance: a gust when crowded, a bolt or a strike from further away.
const GUST_GAP := 260.0
const BOLT_GAP := 340.0
const ULTIMATE_GAP := 1100.0
## With this much Spirit it sometimes holds back to save up for the ultimate.
const SAVE_FROM := 60.0
const SAVE_CHANCE := 0.4

@export var difficulty: CpuDifficulty

## Set by the fight screen; without it the computer never uses special moves.
var arts: SealArts

var _fighter: Fighter
var _art_slot: int = 0
var _saw_threat: bool = false
var _plan: Plan = Plan.WAIT
var _plan_left: float = 0.0
var _plan_steps: int = 0
var _crouch_guard: bool = false
var _think_left: float = 0.0
var _saw_attack: bool = false
var _saw_jump: bool = false
var _saw_recovery: bool = false
var _react_left: float = -1.0
var _react_plan: Plan = Plan.WAIT
var _react_crouch: bool = false
var _combo: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_fighter = get_parent() as Fighter
	# Decide before the fighter moves, like the keyboard controller.
	process_physics_priority = -1
	_rng.randomize()


## Makes the brain repeatable (used by tests).
func set_seed(value: int) -> void:
	_rng.seed = value


func _physics_process(delta: float) -> void:
	_fighter.wants_punch = false
	_fighter.wants_kick = false
	_fighter.wants_jump = false
	_fighter.wants_dash = 0
	_fighter.wants_art = 0
	_fighter.wants_ultimate = false
	var opponent := _fighter.opponent
	if opponent == null or difficulty == null or not _fighter.controls_enabled:
		_fighter.move_input = 0.0
		_fighter.wants_crouch = false
		return
	_look(opponent)
	_count_down_reaction(delta)
	_think_left -= delta
	_plan_left -= delta
	if _plan_left <= 0.0 and _think_left <= 0.0 and _react_left < 0.0:
		_think(opponent)
		_think_left = difficulty.think_interval
	_act()


## Notices the moment the opponent starts an attack or a jump, and schedules a reaction.
func _look(opponent: Fighter) -> void:
	var attacking := opponent.is_attacking() and not opponent.is_recovering()
	if attacking and not _saw_attack and _rng.randf() < difficulty.block_chance:
		_schedule_reaction(Plan.GUARD, _rng.randf() < difficulty.duck_chance)
	_saw_attack = attacking
	var threat := arts.threat_to(_fighter) if arts != null else SealArts.Threat.NONE
	if threat != SealArts.Threat.NONE and not _saw_threat and _rng.randf() < difficulty.art_defence:
		# A bolt is blocked; a mark on the floor is left with a hop back.
		_schedule_reaction(Plan.GUARD if threat == SealArts.Threat.BOLT else Plan.DASH_OUT, false)
	_saw_threat = threat != SealArts.Threat.NONE
	var jumping := opponent.is_airborne()
	if jumping and not _saw_jump and _gap() < 600.0 and _rng.randf() < difficulty.anti_air_chance:
		_schedule_reaction(Plan.GUARD, false)
	_saw_jump = jumping
	# An attack that is over but not finished, close by: hit back before it recovers.
	var recovering := opponent.is_recovering()
	if recovering and not _saw_recovery and _gap() <= _reach(_fighter.punch) + 40.0 \
			and _rng.randf() < difficulty.punish_chance:
		_schedule_reaction(Plan.JAB, false)
	_saw_recovery = recovering


func _schedule_reaction(plan: Plan, crouch: bool) -> void:
	if _react_left >= 0.0:
		return
	_react_left = difficulty.reaction_time
	_react_plan = plan
	_react_crouch = crouch


func _count_down_reaction(delta: float) -> void:
	if _react_left < 0.0:
		return
	_react_left -= delta
	if _react_left < 0.0:
		_start(_react_plan, GUARD_TIME if _react_plan == Plan.GUARD else STEP_TIME)
		_crouch_guard = _react_crouch
		_combo = _react_plan == Plan.JAB and _rng.randf() < difficulty.combo_chance


func _think(opponent: Fighter) -> void:
	_crouch_guard = false
	var gap := _gap()
	if opponent.is_down():
		_start(Plan.WAIT, STEP_TIME)
		return
	if _use_art(gap):
		return
	var jab_reach := _reach(_fighter.punch)
	var kick_reach := _reach(_fighter.kick)
	var roll := _rng.randf()
	var dash_in := difficulty.dash_in_chance
	if opponent.reach_of(opponent.punch) > _fighter.reach_of(_fighter.punch) + 40.0:
		dash_in *= OUTREACHED_DASH
	if gap > kick_reach + 40.0:
		if roll < difficulty.jump_in_chance and gap < kick_reach + 380.0:
			_start(Plan.JUMP_IN, 0.1)
		elif roll < difficulty.jump_in_chance + dash_in and gap > kick_reach + 60.0:
			_start(Plan.DASH_IN, _fighter.stats.dash_time)
		else:
			_start(Plan.APPROACH, STEP_TIME)
	elif gap <= jab_reach and roll < difficulty.aggression:
		_start(Plan.JAB, STEP_TIME)
		_combo = _rng.randf() < difficulty.combo_chance
	elif gap <= kick_reach and roll < difficulty.aggression:
		# From kick range: kick, or step in to get into jab and combo range instead.
		if _rng.randf() < STEP_IN_CHANCE:
			_start(Plan.APPROACH, STEP_TIME)
		else:
			_start(Plan.KICK, STEP_TIME)
	elif gap < TOO_CLOSE + 60.0 and _rng.randf() < difficulty.retreat_chance:
		_start(Plan.RETREAT, STEP_TIME)
	elif gap > jab_reach and _rng.randf() < 0.5:
		_start(Plan.APPROACH, STEP_TIME * 0.6)
	else:
		_start(Plan.WAIT, WAIT_TIME)


## Picks a special move that fits the distance, now and then. True = it will.
func _use_art(gap: float) -> bool:
	if arts == null or not _fighter.is_free():
		return false
	if gap < ULTIMATE_GAP and arts.can_afford(_fighter, SealArts.ULTIMATE):
		if _rng.randf() < difficulty.ultimate_chance:
			_art_slot = SealArts.ULTIMATE
			_start(Plan.ART, WAIT_TIME)
			return true
	if _rng.randf() >= difficulty.art_chance:
		return false
	if arts.can_afford_share(_fighter, SAVE_FROM) and _rng.randf() < SAVE_CHANCE:
		return false
	var slot := -1
	if gap < GUST_GAP:
		slot = 2
	elif gap > BOLT_GAP:
		slot = 0 if _rng.randf() < 0.6 else 1
	if slot < 0 or not arts.can_afford(_fighter, slot):
		return false
	_art_slot = slot
	_start(Plan.ART, WAIT_TIME)
	return true


func _start(plan: Plan, seconds: float) -> void:
	_plan = plan
	_plan_left = seconds
	_plan_steps = 0


## Turns the current plan into this step's button presses.
func _act() -> void:
	var forward := float(_fighter.facing)
	_fighter.move_input = 0.0
	_fighter.wants_crouch = false
	match _plan:
		Plan.APPROACH:
			if _gap() > TOO_CLOSE:
				_fighter.move_input = forward
		Plan.RETREAT:
			_fighter.move_input = -forward
		Plan.GUARD:
			_fighter.move_input = -forward
			_fighter.wants_crouch = _crouch_guard
		Plan.JAB:
			_fighter.wants_punch = _plan_steps == 0 or (_combo and _plan_steps == COMBO_PRESS_DELAY)
		Plan.KICK:
			_fighter.wants_kick = _plan_steps == 0
		Plan.JUMP_IN:
			_fighter.move_input = forward
			_fighter.wants_jump = _plan_steps == 0
		Plan.DASH_IN:
			_fighter.wants_dash = _fighter.facing if _plan_steps == 0 else 0
		Plan.DASH_OUT:
			_fighter.wants_dash = -_fighter.facing if _plan_steps == 0 else 0
		Plan.ART:
			if _plan_steps == 0:
				_fighter.wants_ultimate = _art_slot == SealArts.ULTIMATE
				_fighter.wants_art = 0 if _fighter.wants_ultimate else _art_slot + 1
	_plan_steps += 1


func _gap() -> float:
	return absf(_fighter.opponent.position.x - _fighter.position.x)


func _reach(attack: AttackData) -> float:
	return _fighter.reach_of(attack) - REACH_MARGIN if attack != null else 0.0
