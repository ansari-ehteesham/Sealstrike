class_name SealArts
extends Node
## Starts every special move, whoever asks for it: keyboard, gamepad, hand seal or computer.
##
##   ask(fighter, slot)  slots 0..2 = the fighter's three seal arts, ULTIMATE = the big one
##     -> kept for a moment until the fighter is free (so a press during a punch still counts)
##     -> enough Spirit?  pay it, play the cast pose, and at the strike frame put the bolt,
##        strike or gust on the stage. A caster who is hit during the wind-up loses the art.

signal art_cast(fighter: Fighter, art: SealArt)
## Not enough Spirit for this slot.
signal refused(fighter: Fighter, slot: int)

enum Threat { NONE, BOLT, STRIKE }

const SpiritMeter := preload("res://drafts/realm_seal_v1/spirit_meter.gd")
const ULTIMATE := 3
const SLOTS := 4
## How long a press waits for the fighter to be free.
const PRESS_WAIT := 0.16
## Share of the standing body height where a bolt leaves the hand.
const HAND_SHARE := 0.76
const HAND_REACH := 130.0
const CHEST_HEIGHT := 250.0
## A bolt this many seconds away is worth guarding against.
const THREAT_TIME := 0.5

var _fighters: Array[Fighter] = []
var _stage: Stage
var _meters: Dictionary = {}
var _ultimates: Dictionary[StringName, Callable] = {}
## fighter -> [slot, seconds left]
var _asked: Dictionary = {}
## fighter -> [art, SealCharge]
var _casting: Dictionary = {}
var _sound: AudioStreamPlayer


func _ready() -> void:
	# After the fighters have moved in the same step.
	process_physics_priority = 1
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"SFX"
	_sound.max_polyphony = 4
	add_child(_sound)


## starters: ultimate id (Fighter.ultimate) -> func(caster: Fighter) -> bool.
func set_ultimates(starters: Dictionary[StringName, Callable]) -> void:
	_ultimates = starters


## Called for every new pair of fighters. meters: fighter -> SpiritMeter.
func watch(left: Fighter, right: Fighter, stage: Stage, meters: Dictionary) -> void:
	_asked.clear()
	_casting.clear()
	_fighters.clear()
	for fighter: Fighter in [left, right]:
		if fighter != null:
			_fighters.append(fighter)
	_stage = stage
	_meters = meters


func ask(fighter: Fighter, slot: int, wait: float = PRESS_WAIT) -> void:
	if fighter == null or not fighter.controls_enabled:
		return
	if not can_afford(fighter, slot):
		refused.emit(fighter, slot)
		return
	_asked[fighter] = [slot, wait]


func cost_of(fighter: Fighter, slot: int) -> float:
	if slot == ULTIMATE:
		return _meter(fighter).settings.spirit_max if _meter(fighter) != null else INF
	return fighter.arts[slot].cost if slot < fighter.arts.size() else INF


func can_afford(fighter: Fighter, slot: int) -> bool:
	var meter := _meter(fighter)
	return meter != null and not meter.paused and meter.value >= cost_of(fighter, slot)


## True when this fighter has at least this much Spirit saved up.
func can_afford_share(fighter: Fighter, amount: float) -> bool:
	var meter := _meter(fighter)
	return meter != null and meter.value >= amount


## What is about to hit this fighter (for the computer's reactions).
func threat_to(fighter: Fighter) -> Threat:
	for node in get_tree().get_nodes_in_group(&"seal_bolts"):
		if (node as SealBolt).time_to(fighter) < THREAT_TIME:
			return Threat.BOLT
	for node in get_tree().get_nodes_in_group(&"seal_strikes"):
		var strike := node as SealStrike
		if strike.target == fighter and strike.is_warning() \
				and absf(strike.position.x - fighter.position.x) < strike.art.radius + 80.0:
			return Threat.STRIKE
	return Threat.NONE


## Takes everything off the stage (an ultimate starts, or a new round).
func clear() -> void:
	_asked.clear()
	for fighter: Variant in _casting:
		_drop_charge(_casting[fighter])
	_casting.clear()
	if is_instance_valid(_stage):
		for child in _stage.get_children():
			if child is SealEffect:
				child.queue_free()


func _physics_process(delta: float) -> void:
	for fighter in _fighters:
		if not is_instance_valid(fighter):
			continue
		if fighter.wants_ultimate:
			ask(fighter, ULTIMATE)
		elif fighter.wants_art > 0:
			ask(fighter, fighter.wants_art - 1)
		_follow_cast(fighter)
		_try_asked(fighter, delta)


func _try_asked(fighter: Fighter, delta: float) -> void:
	if not _asked.has(fighter):
		return
	var request: Array = _asked[fighter]
	var slot: int = request[0]
	if _start(fighter, slot):
		_asked.erase(fighter)
		return
	request[1] -= delta
	if request[1] <= 0.0:
		_asked.erase(fighter)


func _start(fighter: Fighter, slot: int) -> bool:
	if not fighter.controls_enabled or fighter.held or not fighter.is_free() or not can_afford(fighter, slot) \
			or fighter.opponent == null or fighter.opponent.health <= 0 or fighter.health <= 0:
		return false
	if slot == ULTIMATE:
		return _ultimates.has(fighter.ultimate) and _ultimates[fighter.ultimate].call(fighter)
	var art := fighter.arts[slot]
	_meter(fighter).spend(art.cost)
	fighter.perform(art.cast)
	var charge := SealCharge.new()
	charge.art = art
	fighter.add_child(charge)
	_casting[fighter] = [art, charge]
	art_cast.emit(fighter, art)
	return true


func _follow_cast(fighter: Fighter) -> void:
	if not _casting.has(fighter):
		return
	var cast: Array = _casting[fighter]
	var art: SealArt = cast[0]
	if not fighter.is_performing(art.cast):
		_drop_charge(cast)
		_casting.erase(fighter)
		return
	var charge: SealCharge = cast[1]
	charge.progress = clampf(float(fighter.attack_frame()) / art.cast.startup_frames, 0.0, 1.0)
	if fighter.attack_frame() >= art.cast.startup_frames:
		_drop_charge(cast)
		_casting.erase(fighter)
		_release(fighter, art)


func _drop_charge(cast: Array) -> void:
	if is_instance_valid(cast[1]):
		(cast[1] as Node).queue_free()


func _release(fighter: Fighter, art: SealArt) -> void:
	_sound.stream = art.cast_sound
	_sound.pitch_scale = randf_range(0.95, 1.05)
	_sound.play()
	match art.shape:
		SealArt.Shape.BOLT:
			var bolt := SealBolt.new()
			bolt.setup(art, fighter)
			bolt.launch(fighter.position + Vector2(fighter.facing * HAND_REACH, -fighter.hurt_box().size.y * HAND_SHARE), fighter.facing,
					Vector2(0.0, Stage.VIEW_SIZE.x))
			_stage.add_child(bolt)
		SealArt.Shape.STRIKE:
			var strike := SealStrike.new()
			strike.setup(art, fighter)
			strike.position = Vector2(fighter.opponent.position.x, fighter.floor_y())
			strike.add_to_group(&"seal_strikes")
			strike.struck.connect(_shake.bind(0.5))
			_stage.add_child(strike)
		SealArt.Shape.GUST:
			var gust := SealGust.new()
			gust.setup(art, fighter)
			gust.position = fighter.position + Vector2(0.0, -CHEST_HEIGHT)
			_stage.add_child(gust)
			_shake(0.3)


func _shake(amount: float) -> void:
	var camera := _stage.get_node_or_null(^"Camera") as StageCamera
	if camera != null:
		camera.add_trauma(amount)


func _meter(fighter: Fighter) -> SpiritMeter:
	return _meters.get(fighter) as SpiritMeter
