class_name Fighter
extends Node2D
## One fighter on the stage. Something else (the player's keys, later the computer's brain)
## sets the wants_* inputs; the fighter moves, stays inside the stage, attacks, gets hit and
## picks its animation. One state at a time:
##   GROUND -> (jump) -> TAKEOFF -> AIR -> LANDING -> GROUND
##   GROUND -> (crouch held) -> CROUCH -> (released) -> STAND_UP -> GROUND
##   GROUND -> (punch / kick) -> ATTACK -> (same button again: follow-up attack) -> GROUND
##   any state on the ground -> (hit) -> HURT -> GROUND
##   GROUND / CROUCH -> (holding back while the opponent attacks) -> BLOCK -> GROUND / CROUCH
##   GROUND -> (double tap) -> DASH -> GROUND
##   any state -> (hit that empties health) -> KNOCKDOWN -> (health refilled) -> GET_UP -> GROUND
## Rule: fighters always face each other. They turn around whenever they are free to (standing,
## crouching or landing), never in the air or in the middle of an attack or a hit.

## Sent when one of this fighter's attacks touches another fighter's hurtbox (once per attack).
signal hit_landed(target: Fighter, attack: AttackData)
## Sent when this fighter is hit. combo = hits in a row without recovering in between.
signal got_hit(attack: AttackData, combo: int)
## Sent each game frame while frozen by hit-stop, and once with frozen = false when it ends.
signal freeze_changed(frozen: bool)
## Sent whenever health goes up or down.
signal health_changed(health: int, max_health: int)
## Sent once when health reaches zero.
signal knocked_out
## Sent when this fighter blocks an attack.
signal blocked(attack: AttackData)
## Sent when a knocked-out fighter's back slams into the floor.
signal hit_the_floor
## Sent when the feet touch the floor after a jump.
signal landed
## Sent when a dash starts; direction is -1 (left) or 1 (right) on screen.
signal dashed(direction: int)
## Sent when an attack (or its follow-up) starts.
signal attack_started(attack: AttackData)

enum State { GROUND, TAKEOFF, AIR, LANDING, CROUCH, STAND_UP, ATTACK, HURT, BLOCK, KNOCKDOWN, GET_UP, DASH, CELEBRATE }

## Physics layer of hurtboxes; hitboxes look only at this layer.
const HURTBOX_LAYER := 1 << 1

# Frames of the "jump" animation (0-based), in the order of the ChatGPT sheet.
const JUMP_CROUCH := 0
const JUMP_PUSH := 1
const JUMP_RISE := 2
const JUMP_TOP := 3
const JUMP_FALL := 4
const JUMP_LAND := 5
## While the up or down speed is below this share of the take-off speed, show the top pose.
const JUMP_TOP_SHARE := 0.35
## Share of the knock-back distance covered in the air; the rest is a slide on the floor.
const KNOCKDOWN_AIR_SHARE := 0.8
# Frames of the "hurt" animation. The first two follow AttackData.hurt_pose.
const HURT_CROUCHING := 2
# Full flinch animations, used instead of the "hurt" stills when the fighter has them.
# Indexed by AttackData.hurt_pose (0 face, 1 stomach).
const HURT_ANIMATIONS: Array[StringName] = [&"hurt_high", &"hurt_body"]
const HURT_LOW_ANIMATION := &"hurt_low"
const VICTORY_ANIMATION := &"victory"
const VICTORY_HOLD_ANIMATION := &"victory_hold"
## Don't turn while almost exactly level with the opponent, so it can't flicker back and forth.
const TURN_DEADZONE := 2.0
## A punch or kick pressed up to this many steps before the fighter is free still happens
## (counted in game time, so it survives hit-stop).
const INPUT_BUFFER_FRAMES := 8
## Counter hit: hitting a fighter in the middle of their own attack hurts more and stuns longer.
const COUNTER_DAMAGE := 1.25
const COUNTER_EXTRA_STUN := 6

## Name shown on the health bar.
@export var display_name: String = "Fighter"
@export var stats: FighterStats
@export var punch: AttackData
@export var kick: AttackData
## The three seal arts, in the order of the art_1, art_2, art_3 buttons.
@export var arts: Array[SealArt] = []
## Which ultimate this fighter owns (see SealArts.set_ultimates), and its name on screen.
@export var ultimate: StringName = &""
@export var ultimate_name: String = ""

## -1 = wants to go left, 1 = right, 0 = stand still.
var move_input: float = 0.0
## True while the jump button is held. Holding it jumps again on landing, like most fighters.
var wants_jump: bool = false
## True while the crouch button is held. Crouching fighters stay in place.
var wants_crouch: bool = false
## True only on the step the punch button goes down, so holding it punches once.
var wants_punch: bool = false
## True only on the step the kick button goes down.
var wants_kick: bool = false
## -1 or 1 (screen direction) on the step a dash is asked for (a double tap); 0 otherwise.
var wants_dash: int = 0
## 1..3 on the step a seal art button goes down, else 0. SealArts reads it, not the fighter.
var wants_art: int = 0
## True only on the step the ultimate button goes down.
var wants_ultimate: bool = false
## 1 = faces right, -1 = faces left. Setting it mirrors the whole fighter (picture and boxes).
var facing: int = 1:
	set(value):
		facing = value
		scale.x = float(value)
## The other fighter on the stage; the two cannot walk through each other.
var opponent: Fighter
var health: int = 0
## Off while the match is between rounds: the fighter ignores its controller.
var controls_enabled: bool = true
## Where the last hit (or blocked hit) touched this fighter, in stage pixels.
var hit_point: Vector2 = Vector2.ZERO
## The last hit taken: the damage it really did, and whether it was a counter hit.
var last_damage: int = 0
var last_hit_counter: bool = false
## Hook for special moves made elsewhere (the Realm Seal draft in drafts/): true = stands
## completely still and cannot be hit (a cut-in moment).
var held: bool = false
## With held: hits still cost health and show (spark, number, flash) but the fighter does not
## react or move: a frozen, helpless opponent.
var takes_hits_while_held: bool = false

var _state: State = State.GROUND
var _state_time: float = 0.0
var _velocity: Vector2 = Vector2.ZERO
var _ground_y: float = 0.0
var _left_limit: float = -INF
var _right_limit: float = INF
var _attack: AttackData
## Which button started the current attack (&"punch" or &"kick"); its follow-up needs the same.
var _attack_button: StringName
var _attack_frame: int = 0
var _already_hit: Array[Fighter] = []
## The button was pressed again during this attack; play its follow-up when allowed.
var _follow_up_queued: bool = false
var _freeze_frames: int = 0
var _stun_frames: int = 0
var _stun_total: int = 1
# True while the hurt state plays a full flinch animation instead of one still picture.
var _hurt_animated: bool = false
var _knockback: float = 0.0
var _combo: int = 0
## Where the knock-down started and which way it throws the fighter.
var _fall_from_x: float = 0.0
var _fall_direction: int = 0
## A remembered early press (&"punch" or &"kick") and how many steps it stays remembered.
var _buffered: StringName = &""
var _buffer_left: int = 0
var _dash_from_x: float = 0.0
var _dash_direction: int = 0
var _dash_distance: float = 0.0
var _dash_time: float = 1.0
## Seconds to lie on the floor after throw_down() before getting up; below 0 = stay down.
var _get_up_after: float = -1.0
## Where this fighter can be hit; changes size when crouching.
var _hurt_shape: CollisionShape2D
## Where the current attack can land; switched on only during its active frames.
var _hit_shape: CollisionShape2D

@onready var _sprite: FighterSprite = $Sprite


func _ready() -> void:
	health = stats.max_health
	var shadow := FighterShadow.new()
	add_child(shadow)
	move_child(shadow, 0)
	_hurt_shape = _add_box(&"Hurtbox", HURTBOX_LAYER, 0)
	_hit_shape = _add_box(&"Hitbox", 0, HURTBOX_LAYER)
	_hit_shape.disabled = true
	(_hit_shape.get_parent() as Area2D).area_entered.connect(_on_hitbox_area_entered)
	_set_box(_hurt_shape, stats.stand_hurtbox)


## Where this fighter may stand: the floor height and the stage walls.
func set_stage(floor_y: float, left_limit: float, right_limit: float) -> void:
	_ground_y = floor_y
	_left_limit = left_limit + stats.body_half_width
	_right_limit = right_limit - stats.body_half_width
	position = Vector2(clampf(position.x, _left_limit, _right_limit), floor_y)


## Height of the floor this fighter stands on.
func floor_y() -> float:
	return _ground_y


## Fills health back to full (used by the practice screen after a knock-out). A knocked-down
## fighter gets back up.
func restore_health() -> void:
	health = stats.max_health
	health_changed.emit(health, stats.max_health)
	if _state == State.KNOCKDOWN:
		_start_get_up()


## Puts the fighter back at a start point, standing and at full health, for a new round.
func reset_for_round(x: float, face: int) -> void:
	_freeze_frames = 0
	freeze_changed.emit(false)
	_stun_frames = 0
	_combo = 0
	_follow_up_queued = false
	_buffer_left = 0
	_get_up_after = -1.0
	_hit_shape.disabled = true
	_hurt_shape.set_deferred(&"disabled", false)
	_set_box(_hurt_shape, stats.stand_hurtbox)
	position = Vector2(clampf(x, _left_limit, _right_limit), _ground_y)
	facing = face
	_enter(State.GROUND)
	_sprite.play(&"idle")
	restore_health()


## True after an attack's strike is over and before it ends: the moment to punish it.
func is_recovering() -> bool:
	return _state == State.ATTACK and _attack_frame >= _attack.startup_frames + _attack.active_frames


## True when the fighter is free to start something (walking, standing or crouching).
func is_free() -> bool:
	return _state in [State.GROUND, State.CROUCH, State.STAND_UP]


## True while the fighter is stuck reacting to a hit or a blocked hit.
func is_stunned() -> bool:
	return _state == State.HURT or (_state == State.BLOCK and _stun_frames > 0)


## How far apart (feet to feet) the two fighters can be for this attack to still reach.
func reach_of(attack: AttackData) -> float:
	var target_half := opponent.stats.stand_hurtbox.size.x * 0.5 if opponent != null else 0.0
	return attack.hitbox.end.x + attack.step_forward + target_half


## True while lying on the floor or getting up: cannot be hit, pushed or turned.
func is_down() -> bool:
	return _state == State.KNOCKDOWN or _state == State.GET_UP


## True while this fighter is in an attack, so the other fighter can raise a guard.
func is_attacking() -> bool:
	return _state == State.ATTACK


## True while this exact attack is running; attack_frame() says how far it has got.
func is_performing(attack: AttackData) -> bool:
	return _state == State.ATTACK and _attack == attack


func attack_frame() -> int:
	return _attack_frame


## Where this fighter can be hit right now, in stage pixels.
func hurt_box() -> Rect2:
	return _global_box(_hurt_shape)


func is_hittable() -> bool:
	return not is_down() and not held and health > 0


## Hooks for special moves made elsewhere (the Realm Seal draft in drafts/), which move the
## fighters like a film director moves actors.
## Starts this attack now, whatever the buttons say.
func perform(attack: AttackData) -> void:
	# May start from a crouch: stand up in one step.
	_set_box(_hurt_shape, stats.stand_hurtbox)
	_start_attack(attack, &"scripted")


## Shows one of its animations while a special move holds it still (for example the casting pose).
func strike_a_pose(animation: StringName) -> void:
	if held and _sprite.sprite_frames.has_animation(animation):
		_sprite.play(animation)


## The winner's pose, held until the next round. False when it cannot stand and pose right now.
func celebrate() -> bool:
	if _state == State.CELEBRATE:
		return true
	if held or health <= 0 or not is_free() or not _sprite.sprite_frames.has_animation(VICTORY_ANIMATION):
		return false
	_set_box(_hurt_shape, stats.stand_hurtbox)
	_enter(State.CELEBRATE)
	_sprite.play(VICTORY_ANIMATION)
	return true


## Stands here at once, facing this way (-1 left, 1 right), ready to act: an instant step.
func appear_at(x: float, face: int) -> void:
	_freeze_frames = 0
	freeze_changed.emit(false)
	_stun_frames = 0
	# A press saved from before must not fire the moment it appears.
	_buffer_left = 0
	_follow_up_queued = false
	_hit_shape.disabled = true
	_set_box(_hurt_shape, stats.stand_hurtbox)
	position = Vector2(clampf(x, _left_limit, _right_limit), _ground_y)
	facing = face
	_enter(State.GROUND)
	_sprite.play(&"idle")


## Knocked to the floor by a big hit even with health left, then gets up after lie_time
## seconds. A hit that empties health is a normal knock-out.
func throw_down(attack: AttackData, direction: int, lie_time: float, point: Vector2 = Vector2.ZERO) -> void:
	if is_down():
		return
	hit_point = point if point != Vector2.ZERO else global_position
	last_hit_counter = false
	last_damage = attack.damage
	health = maxi(health - last_damage, 0)
	health_changed.emit(health, stats.max_health)
	_hit_shape.disabled = true
	position.y = _ground_y
	_knock_down(attack, direction)
	if health == 0:
		knocked_out.emit()
	else:
		_get_up_after = lie_time


## Called by the attacker when its hit lands. direction = the way the hit pushes (-1 or 1);
## point = where the hit touched, for the spark.
func take_hit(attack: AttackData, direction: int, point: Vector2 = Vector2.ZERO) -> void:
	# A second hit from the same moment can still arrive after the knock-out blow.
	if is_down():
		return
	if held:
		if takes_hits_while_held:
			_take_held_hit(attack, direction, point)
		return
	hit_point = point if point != Vector2.ZERO else global_position
	if _can_block():
		_block(attack, direction)
		return
	_combo = _combo + 1 if _state == State.HURT else 1
	last_hit_counter = _state == State.ATTACK
	last_damage = roundi(attack.damage * COUNTER_DAMAGE) if last_hit_counter else attack.damage
	var was_standing := health > 0
	health = maxi(health - last_damage, 0)
	health_changed.emit(health, stats.max_health)
	_hit_shape.disabled = true
	if was_standing and health == 0:
		_knock_down(attack, direction)
		knocked_out.emit()
		return
	if _state == State.AIR or _state == State.TAKEOFF:
		# No air-hit poses yet: drop straight to the floor so the reaction stays readable.
		position.y = _ground_y
	var crouching := _is_low()
	if not crouching:
		_set_box(_hurt_shape, stats.stand_hurtbox)
	_enter(State.HURT)
	# A fighter with a full flinch animation for this kind of hit plays it through the stun
	# (see _be_hurt); otherwise one still picture of the "hurt" animation is held.
	var flinch: StringName = HURT_LOW_ANIMATION if crouching else HURT_ANIMATIONS[attack.hurt_pose]
	_hurt_animated = _sprite.sprite_frames.has_animation(flinch)
	_sprite.animation = flinch if _hurt_animated else &"hurt"
	_sprite.pause()
	_sprite.frame = 0 if _hurt_animated else (HURT_CROUCHING if crouching else attack.hurt_pose)
	_stun_frames = attack.hit_stun_frames + (COUNTER_EXTRA_STUN if last_hit_counter else 0)
	_stun_total = maxi(_stun_frames, 1)
	_knockback = attack.knockback * direction
	_freeze(attack.hit_stop_frames)
	got_hit.emit(attack, _combo)


func _take_held_hit(attack: AttackData, direction: int, point: Vector2) -> void:
	hit_point = point if point != Vector2.ZERO else global_position
	_combo += 1
	last_hit_counter = false
	last_damage = attack.damage
	health = maxi(health - last_damage, 0)
	health_changed.emit(health, stats.max_health)
	if health == 0:
		# The knock-out blow frees the fighter so the fall can play.
		held = false
		takes_hits_while_held = false
		_knock_down(attack, direction)
		knocked_out.emit()
		return
	got_hit.emit(attack, _combo)


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		move_input = 0.0
		wants_jump = false
		wants_crouch = false
		wants_punch = false
		wants_kick = false
		wants_dash = 0
		wants_art = 0
		wants_ultimate = false
	if held:
		return
	_remember_presses()
	if _freeze_frames > 0:
		_freeze_frames -= 1
		# A press during the freeze still counts toward a combo.
		_queue_follow_up()
		freeze_changed.emit(_freeze_frames > 0)
		return
	_state_time += delta
	if _buffer_left > 0:
		_buffer_left -= 1
	_face_opponent()
	match _state:
		State.GROUND:
			if _guarding():
				_start_guard()
			elif wants_dash != 0:
				_start_dash(wants_dash)
			elif wants_jump:
				_enter(State.TAKEOFF)
			elif punch != null and _take_press(&"punch"):
				_start_attack(punch, &"punch")
			elif kick != null and _take_press(&"kick"):
				_start_attack(kick, &"kick")
			elif wants_crouch:
				_enter(State.CROUCH)
				_set_box(_hurt_shape, stats.crouch_hurtbox)
				_sprite.play(&"crouch_down")
			else:
				_walk(delta)
		State.CROUCH:
			if _guarding():
				_start_guard()
			elif wants_jump:
				_enter(State.TAKEOFF)
			elif not wants_crouch:
				_enter(State.STAND_UP)
				_set_box(_hurt_shape, stats.stand_hurtbox)
				_sprite.play_backwards(&"crouch_down")
			elif _state_time >= stats.crouch_change_time:
				_sprite.play(&"crouch")
		State.STAND_UP:
			# Standing up is the going-down poses played backwards.
			if _state_time >= stats.crouch_change_time:
				_enter(State.GROUND)
				_walk(delta)
		State.ATTACK:
			_attack_frame += 1
			_queue_follow_up()
			if _follow_up_queued and _attack_frame >= _attack.startup_frames + _attack.active_frames:
				_start_attack(_attack.follow_up, _attack_button)
			elif _attack_frame >= _attack.total_frames():
				_hit_shape.disabled = true
				_enter(State.GROUND)
				_walk(delta)
			else:
				_show_attack_frame()
		State.HURT:
			_be_hurt()
		State.BLOCK:
			_hold_guard()
		State.KNOCKDOWN:
			_fall()
		State.GET_UP:
			_get_up()
		State.DASH:
			_dash()
		State.CELEBRATE:
			# Into the pose, then a small loop (cloth in the wind) until reset_for_round ends it.
			if not _sprite.is_playing() and _sprite.sprite_frames.has_animation(VICTORY_HOLD_ANIMATION):
				_sprite.play(VICTORY_HOLD_ANIMATION)
		State.TAKEOFF:
			_show_jump_frame(JUMP_CROUCH if _state_time < stats.takeoff_time * 0.5 else JUMP_PUSH)
			if _state_time >= stats.takeoff_time:
				_leave_ground()
		State.AIR:
			_fly(delta)
		State.LANDING:
			_show_jump_frame(JUMP_LAND)
			if _state_time >= stats.landing_time:
				_enter(State.GROUND)
	_keep_apart()


func _face_opponent() -> void:
	if opponent == null:
		return
	if _state not in [State.GROUND, State.CROUCH, State.STAND_UP, State.LANDING, State.BLOCK]:
		return
	var gap := opponent.position.x - position.x
	if absf(gap) > TURN_DEADZONE:
		facing = 1 if gap > 0.0 else -1


func _enter(state: State) -> void:
	_state = state
	_state_time = 0.0
	if state == State.TAKEOFF or state == State.STAND_UP:
		_set_box(_hurt_shape, stats.stand_hurtbox)


func _freeze(frames: int) -> void:
	_freeze_frames = maxi(_freeze_frames, frames)
	if _freeze_frames > 0:
		freeze_changed.emit(true)


func _pressed(button: StringName) -> bool:
	return (button == &"punch" and wants_punch) or (button == &"kick" and wants_kick)


func _queue_follow_up() -> void:
	if _state == State.ATTACK and _attack.follow_up != null and _pressed(_attack_button):
		_follow_up_queued = true


func _start_attack(attack: AttackData, button: StringName) -> void:
	_enter(State.ATTACK)
	_attack = attack
	_attack_button = button
	_attack_frame = 0
	_follow_up_queued = false
	_already_hit.clear()
	_buffer_left = 0
	attack_started.emit(attack)
	_set_box(_hit_shape, attack.hitbox)
	_sprite.animation = attack.animation
	_sprite.pause()
	_show_attack_frame()


func _show_attack_frame() -> void:
	if _attack_frame < _attack.startup_frames:
		var step := _attack.step_forward / _attack.startup_frames
		position.x = clampf(position.x + facing * step, _left_limit, _right_limit)
	_sprite.frame = _attack.pose_at(_attack_frame, _sprite.sprite_frames.get_frame_count(_attack.animation))
	_hit_shape.disabled = not _attack.is_active(_attack_frame)


func _on_hitbox_area_entered(area: Area2D) -> void:
	var target := area.get_parent() as Fighter
	if target == null or target == self or target in _already_hit:
		return
	_already_hit.append(target)
	_freeze(_attack.hit_stop_frames)
	var point := _overlap_centre(_hit_shape, area.get_child(0) as CollisionShape2D)
	# Deferred: the target switches its own boxes, which is not allowed inside this callback.
	target.take_hit.call_deferred(_attack, facing, point)
	hit_landed.emit(target, _attack)


## Middle of the area where two boxes overlap: where a hit visibly lands.
func _overlap_centre(a: CollisionShape2D, b: CollisionShape2D) -> Vector2:
	var box_a := _global_box(a)
	var meet := box_a.intersection(_global_box(b))
	return meet.get_center() if meet.has_area() else box_a.get_center()


func _global_box(shape: CollisionShape2D) -> Rect2:
	var size := (shape.shape as RectangleShape2D).size
	return Rect2(shape.global_position - size * 0.5, size)


## Stunned: slide back (fast at first, then slowing) and wait until the stun is over.
func _be_hurt() -> void:
	if _stun_frames <= 0:
		_combo = 0
		if wants_crouch:
			_enter(State.CROUCH)
			_set_box(_hurt_shape, stats.crouch_hurtbox)
			_sprite.play(&"crouch")
		else:
			_enter(State.GROUND)
			_set_box(_hurt_shape, stats.stand_hurtbox)
		return
	if _hurt_animated:
		var count := _sprite.sprite_frames.get_frame_count(_sprite.animation)
		var done := 1.0 - float(_stun_frames) / _stun_total
		_sprite.frame = mini(int(done * count), count - 1)
	_slide_back()


func _holding_back() -> bool:
	return move_input != 0.0 and signf(move_input) == -float(facing)


func _knock_down(attack: AttackData, direction: int) -> void:
	_enter(State.KNOCKDOWN)
	_fall_from_x = position.x
	_fall_direction = direction
	_hurt_shape.disabled = true
	_sprite.animation = &"knockdown"
	_sprite.pause()
	_sprite.frame = 0
	_freeze(stats.knockdown_hit_stop_frames)
	got_hit.emit(attack, _combo)


## Thrown back in a low arc, the back slams the floor and slides a little, then lies still.
func _fall() -> void:
	var air := stats.knockdown_air_time
	var share := 1.0
	if _state_time < air:
		var p := _state_time / air
		share = KNOCKDOWN_AIR_SHARE * p
		position.y = _ground_y - 4.0 * stats.knockdown_height * p * (1.0 - p)
		_sprite.frame = mini(int(p * stats.knockdown_fly_poses), stats.knockdown_fly_poses - 1)
	else:
		position.y = _ground_y
		var on_floor := _state_time - air
		var slide := minf(on_floor / stats.knockdown_slam_time, 1.0)
		# The slide slows to a stop: ease out.
		share = KNOCKDOWN_AIR_SHARE + (1.0 - KNOCKDOWN_AIR_SHARE) * (1.0 - (1.0 - slide) * (1.0 - slide))
		if _sprite.frame < stats.knockdown_fly_poses:
			hit_the_floor.emit()
		_sprite.frame = _knockdown_floor_pose(on_floor, slide)
	var x := _fall_from_x + _fall_direction * stats.knockdown_distance * share
	position.x = clampf(x, _left_limit, _right_limit)
	var settled_at := air + stats.knockdown_slam_time + stats.knockdown_settle_time
	if _get_up_after >= 0.0 and _state_time >= settled_at + _get_up_after:
		_get_up_after = -1.0
		_start_get_up()


func _start_get_up() -> void:
	_enter(State.GET_UP)
	_sprite.animation = &"get_up"
	_sprite.pause()
	_sprite.frame = 0


## Which knockdown picture shows once the back is on the floor: the slam poses during the slide,
## then the settling poses one after another, then the last one stays.
func _knockdown_floor_pose(on_floor: float, slide: float) -> int:
	var first_slam := stats.knockdown_fly_poses
	var first_settle := first_slam + stats.knockdown_slam_poses
	var last := _sprite.sprite_frames.get_frame_count(&"knockdown") - 1
	if slide < 1.0:
		return mini(first_slam + int(slide * stats.knockdown_slam_poses), first_settle - 1)
	var settle_poses := last - first_settle + 1
	if settle_poses <= 1 or stats.knockdown_settle_time <= 0.0:
		return last
	var settled := (on_floor - stats.knockdown_slam_time) / stats.knockdown_settle_time
	return mini(first_settle + int(settled * settle_poses), last)


func _get_up() -> void:
	var pose := int(_state_time / stats.get_up_pose_time)
	if pose < _sprite.sprite_frames.get_frame_count(&"get_up"):
		_sprite.frame = pose
		return
	_combo = 0
	_hurt_shape.set_deferred(&"disabled", false)
	_set_box(_hurt_shape, stats.stand_hurtbox)
	_enter(State.GROUND)
	_sprite.play(&"idle")


## True while the low (crouching) hurtbox is in use, so a hit shows the crouching flinch and
## the fighter stays low after it.
func _is_low() -> bool:
	return (_hurt_shape.shape as RectangleShape2D).size == stats.crouch_hurtbox.size


## Holding back raises the guard only when there is something to block.
func _guarding() -> bool:
	return _holding_back() and opponent != null and opponent.is_attacking() \
			and absf(opponent.position.x - position.x) <= stats.guard_range


func _can_block() -> bool:
	return _holding_back() and _state in [State.GROUND, State.CROUCH, State.STAND_UP, State.BLOCK]


func _start_guard() -> void:
	_enter(State.BLOCK)
	_stun_frames = 0
	_show_guard()


func _block(attack: AttackData, direction: int) -> void:
	_enter(State.BLOCK)
	_stun_frames = attack.block_stun_frames
	_stun_total = maxi(attack.block_stun_frames, 1)
	_knockback = attack.block_pushback * direction
	if attack.chip_damage > 0:
		health = maxi(health - attack.chip_damage, 1)
		health_changed.emit(health, stats.max_health)
	_show_guard()
	_freeze(attack.hit_stop_frames)
	blocked.emit(attack)


## In the guard: slide back while block-stunned, then keep guarding as long as the attack
## goes on and back is held.
func _hold_guard() -> void:
	if _stun_frames > 0:
		_slide_back()
		_show_guard()
		return
	if _guarding():
		_show_guard()
	elif wants_crouch:
		_enter(State.CROUCH)
		_set_box(_hurt_shape, stats.crouch_hurtbox)
		_sprite.play(&"crouch")
	else:
		_enter(State.GROUND)
		_set_box(_hurt_shape, stats.stand_hurtbox)


## Standing or crouching guard, following the crouch button.
func _show_guard() -> void:
	var animation := &"crouch_block" if wants_crouch else &"block"
	_set_box(_hurt_shape, stats.crouch_hurtbox if wants_crouch else stats.stand_hurtbox)
	if _sprite.animation != animation:
		_sprite.play(animation)


## Linear slow-down: the per-frame steps add up to exactly the push distance.
## Against a wall the push that cannot happen moves the attacker back instead, so a fighter
## can never be pinned in a corner for free.
func _slide_back() -> void:
	var step := 2.0 * _knockback * _stun_frames / (_stun_total * (_stun_total + 1))
	var wanted := position.x + step
	position.x = clampf(wanted, _left_limit, _right_limit)
	var stopped := wanted - position.x
	if absf(stopped) > 0.01 and opponent != null and not opponent.is_airborne():
		# The part of the push the wall stopped goes to the attacker, the other way.
		opponent.nudge(-stopped)
	_stun_frames -= 1


## Moved by the other fighter (corner pushback), staying inside the stage.
func nudge(distance: float) -> void:
	position.x = clampf(position.x + distance, _left_limit, _right_limit)


## Remembers a punch or kick pressed while busy, so it happens as soon as the fighter is free.
## Not during an attack that has a follow-up for that button: there the press is the combo.
func _remember_presses() -> void:
	if _state not in [State.ATTACK, State.HURT, State.BLOCK, State.LANDING, State.STAND_UP, State.DASH]:
		return
	for button: StringName in [&"punch", &"kick"]:
		if not _pressed(button):
			continue
		if _state == State.ATTACK and _attack_button == button and _attack.follow_up != null:
			continue
		_buffered = button
		_buffer_left = INPUT_BUFFER_FRAMES


## True if this button was pressed now, or remembered from a moment ago (then forgotten).
func _take_press(button: StringName) -> bool:
	if _pressed(button) or (_buffer_left > 0 and _buffered == button):
		_buffer_left = 0
		return true
	return false


func _start_dash(direction: int) -> void:
	var forward := direction == facing
	_dash_from_x = position.x
	_dash_direction = direction
	_dash_distance = stats.dash_distance if forward else stats.back_dash_distance
	_dash_time = stats.dash_time if forward else stats.back_dash_time
	_enter(State.DASH)
	_set_box(_hurt_shape, stats.stand_hurtbox)
	_sprite.play(&"walk", stats.dash_animation_speed * (1.0 if forward else -1.0))
	dashed.emit(direction)


## Fast at first, easing into a stop, so it reads as a burst rather than a slide.
func _dash() -> void:
	var p := minf(_state_time / _dash_time, 1.0)
	var eased := 1.0 - (1.0 - p) * (1.0 - p)
	position.x = clampf(_dash_from_x + _dash_direction * _dash_distance * eased, _left_limit, _right_limit)
	if p >= 1.0:
		_enter(State.GROUND)
		_sprite.play(&"idle")


## Fighters on the ground cannot overlap. Each pushes itself out by half the overlap, so
## walking into the other fighter slowly pushes them back.
func _keep_apart() -> void:
	# A fighter lying on the floor is stepped over, not pushed.
	if opponent == null or is_airborne() or opponent.is_airborne() or is_down() or opponent.is_down():
		return
	var gap := position.x - opponent.position.x
	var overlap := 2.0 * stats.body_half_width - absf(gap)
	if overlap <= 0.0:
		return
	var side := signf(gap) if gap != 0.0 else -float(facing)
	position.x = clampf(position.x + side * overlap * 0.5, _left_limit, _right_limit)


func is_airborne() -> bool:
	return _state == State.AIR


func _add_box(box_name: StringName, layer: int, mask: int) -> CollisionShape2D:
	var area := Area2D.new()
	area.name = box_name
	area.collision_layer = layer
	area.collision_mask = mask
	area.monitoring = mask != 0
	area.monitorable = layer != 0
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	area.add_child(shape)
	add_child(area)
	return shape


## Boxes are given in pixels from the feet for a fighter facing right; the fighter's own
## mirroring flips them for the one facing left.
func _set_box(shape: CollisionShape2D, box: Rect2) -> void:
	(shape.shape as RectangleShape2D).size = box.size
	shape.position = box.get_center()


func _walk(delta: float) -> void:
	var direction := signf(move_input)
	var forward := direction == float(facing)
	var speed := stats.walk_forward_speed if forward else stats.walk_back_speed
	var old_x := position.x
	position.x = clampf(position.x + direction * speed * delta, _left_limit, _right_limit)
	# Pressing against a wall should not look like walking.
	var moved := not is_equal_approx(position.x, old_x)
	if not moved:
		_sprite.play(&"idle")
	elif forward:
		_sprite.play(&"walk")
	else:
		# Stepping back is the walk played in reverse, slowed to match the slower speed.
		_sprite.play(&"walk", -stats.walk_back_speed / stats.walk_forward_speed)


func _leave_ground() -> void:
	# The direction held at take-off decides the jump; it cannot be changed in the air.
	var direction := signf(move_input)
	var forward := direction == float(facing)
	var speed := stats.jump_forward_speed if forward else stats.jump_back_speed
	_velocity = Vector2(direction * speed, -stats.jump_launch_speed())
	_enter(State.AIR)


func _fly(delta: float) -> void:
	# Exact arc for constant gravity, so the jump reaches jump_height at any frame rate.
	var gravity := stats.jump_gravity()
	position.x = clampf(position.x + _velocity.x * delta, _left_limit, _right_limit)
	position.y += (_velocity.y + 0.5 * gravity * delta) * delta
	_velocity.y += gravity * delta
	if position.y >= _ground_y:
		position.y = _ground_y
		_enter(State.LANDING)
		_show_jump_frame(JUMP_LAND)
		landed.emit()
		return
	var top_speed := stats.jump_launch_speed() * JUMP_TOP_SHARE
	if _velocity.y < -top_speed:
		_show_jump_frame(JUMP_RISE)
	elif _velocity.y > top_speed:
		_show_jump_frame(JUMP_FALL)
	else:
		_show_jump_frame(JUMP_TOP)


## Jump poses are picked by the fighter's state, not played on a timer.
func _show_jump_frame(index: int) -> void:
	if _sprite.animation != &"jump":
		_sprite.animation = &"jump"
	_sprite.pause()
	_sprite.frame = index
