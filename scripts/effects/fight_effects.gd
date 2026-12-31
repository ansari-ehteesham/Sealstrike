class_name FightEffects
extends Node
## Watches the two fighters and adds the hit effects: sparks, camera shake, dust when a body
## hits the floor, and a flash with a moment of slow motion on the knock-out.
## Only looks; the fighting rules live in Fighter.

## Asks the HUD for a short white flash over the screen.
signal screen_flash_requested

## Blocked hits shake the camera this share of what the hit would have.
const BLOCK_SHAKE_SHARE := 0.4
const BLOCK_SPARK_SHARE := 0.8
const KO_SHAKE := 0.85
const FLOOR_SHAKE := 0.45
const FLOOR_DUST_SIZE := 1.2
## Smaller puffs when landing a jump or starting a dash.
const LANDING_DUST_SIZE := 0.55
const DASH_DUST_SIZE := 0.6
## Counter hits: a bigger spark and a little more shake than the same hit normally gives.
const COUNTER_SPARK_SCALE := 1.3
const COUNTER_EXTRA_SHAKE := 0.15
## Slow motion on the knock-out: game speed, and how long it lasts in real seconds.
const KO_SLOW_SPEED := 0.3
const KO_SLOW_TIME := 0.9

## Off = no white flash on the knock-out (for players sensitive to flashing light).
@export var screen_flash: bool = true

var _camera: StageCamera
var _slow_until_usec: int = 0


## Starts watching new fighters on a new stage.
func watch(fighters: Array[Fighter], stage: Stage) -> void:
	_end_slow_motion()
	_camera = stage.get_node_or_null(^"Camera") as StageCamera
	for fighter in fighters:
		if fighter == null:
			continue
		fighter.got_hit.connect(_on_got_hit.bind(fighter))
		fighter.blocked.connect(_on_blocked.bind(fighter))
		fighter.knocked_out.connect(_on_knocked_out.bind(fighter))
		fighter.hit_the_floor.connect(_on_hit_the_floor.bind(fighter))
		fighter.landed.connect(_on_landed.bind(fighter))
		fighter.dashed.connect(_on_dashed.bind(fighter))
		fighter.add_child(AfterimageTrail.new())


func _on_got_hit(attack: AttackData, _combo: int, fighter: Fighter) -> void:
	var counter := fighter.last_hit_counter
	HitSpark.spawn(fighter.get_parent(), fighter.hit_point, HitSpark.Kind.HIT,
			attack.spark_size * (COUNTER_SPARK_SCALE if counter else 1.0), -fighter.facing)
	_shake(attack.shake + (COUNTER_EXTRA_SHAKE if counter else 0.0))


func _on_landed(fighter: Fighter) -> void:
	HitSpark.spawn(fighter.get_parent(), fighter.global_position, HitSpark.Kind.DUST, LANDING_DUST_SIZE, fighter.facing)


func _on_dashed(_direction: int, fighter: Fighter) -> void:
	HitSpark.spawn(fighter.get_parent(), fighter.global_position, HitSpark.Kind.DUST, DASH_DUST_SIZE, fighter.facing)


func _on_blocked(attack: AttackData, fighter: Fighter) -> void:
	HitSpark.spawn(fighter.get_parent(), fighter.hit_point, HitSpark.Kind.BLOCK,
			attack.spark_size * BLOCK_SPARK_SHARE, -fighter.facing)
	_shake(attack.shake * BLOCK_SHAKE_SHARE)


func _on_knocked_out(fighter: Fighter) -> void:
	_shake(KO_SHAKE)
	# The camera pushes in on the falling fighter for the slow motion.
	if _camera != null:
		_camera.focus_on(fighter)
	if screen_flash:
		screen_flash_requested.emit()
	# Engine.time_scale is owned by this node alone, so nothing else can undo it half-way.
	Engine.time_scale = KO_SLOW_SPEED
	_slow_until_usec = Time.get_ticks_usec() + int(KO_SLOW_TIME * 1_000_000)


func _on_hit_the_floor(fighter: Fighter) -> void:
	HitSpark.spawn(fighter.get_parent(), fighter.global_position, HitSpark.Kind.DUST, FLOOR_DUST_SIZE, fighter.facing)
	_shake(FLOOR_SHAKE)


func _process(_delta: float) -> void:
	# Measured in real time: with the game slowed down, game timers would run slow too.
	if _slow_until_usec > 0 and Time.get_ticks_usec() >= _slow_until_usec:
		_end_slow_motion()


func _exit_tree() -> void:
	_end_slow_motion()


func _end_slow_motion() -> void:
	_slow_until_usec = 0
	Engine.time_scale = 1.0
	if _camera != null and is_instance_valid(_camera):
		_camera.release_focus()


func _shake(amount: float) -> void:
	if _camera != null and amount > 0.0:
		_camera.add_trauma(amount)
