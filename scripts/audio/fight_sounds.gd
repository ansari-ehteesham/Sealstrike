class_name FightSounds
extends Node
## Plays the fight's sound effects: swings, hits, blocks, landings, dashes, falls, the K.O.,
## and the round calls. Listens to the fighters and the match; nothing calls it directly.
##
## Sounds come from a small pool of players, so quick hits overlap instead of cutting each
## other off, and each play gets a slightly different pitch so repeats don't sound robotic.

const POOL_SIZE := 10
const BUS := &"SFX"
## Each play is pitched up or down by up to this much (0.06 = 6 %).
const PITCH_SPREAD := 0.06
## Blocked hits are quieter, and counter hits louder, than a plain hit.
const COUNTER_BOOST_DB := 3.0
const LAND_DB := -8.0
const DASH_DB := -6.0
## The match-winning gong rings lower than the round gong.
const MATCH_WON_PITCH := 0.8

@export var block_sound: AudioStream
@export var land_sound: AudioStream
@export var dash_sound: AudioStream
@export var body_fall_sound: AudioStream
@export var knock_out_sound: AudioStream
@export var round_sound: AudioStream
@export var fight_sound: AudioStream

var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = BUS
		add_child(player)
		_pool.append(player)


## Starts listening to these fighters (called for every new stage).
func watch(fighters: Array[Fighter]) -> void:
	for fighter in fighters:
		if fighter == null:
			continue
		fighter.attack_started.connect(_on_attack_started)
		fighter.got_hit.connect(_on_got_hit.bind(fighter))
		fighter.blocked.connect(_on_blocked)
		fighter.landed.connect(func() -> void: play(land_sound, LAND_DB))
		fighter.dashed.connect(func(_d: int) -> void: play(dash_sound, DASH_DB))
		fighter.hit_the_floor.connect(func() -> void: play(body_fall_sound))
		fighter.knocked_out.connect(func() -> void: play(knock_out_sound, 0.0, 1.0))


## Listens to the match's round calls.
func watch_match(director: MatchDirector) -> void:
	director.round_called.connect(func(_final: bool) -> void: play(round_sound, 0.0, 1.0))
	director.fight_called.connect(func() -> void: play(fight_sound, 0.0, 1.0))
	director.time_up.connect(func() -> void: play(round_sound, 0.0, 1.0))
	director.match_won.connect(func() -> void: play(round_sound, 0.0, MATCH_WON_PITCH))


## pitch 0 = a slightly random pitch around normal.
func play(stream: AudioStream, volume_db: float = 0.0, pitch: float = 0.0) -> void:
	if stream == null:
		return
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch if pitch > 0.0 else 1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD)
	player.play()


func _on_attack_started(attack: AttackData) -> void:
	play(attack.swing_sound)


func _on_got_hit(attack: AttackData, _combo: int, fighter: Fighter) -> void:
	play(attack.hit_sound, COUNTER_BOOST_DB if fighter.last_hit_counter else 0.0)


func _on_blocked(_attack: AttackData) -> void:
	play(block_sound)
