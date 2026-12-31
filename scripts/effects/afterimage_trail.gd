class_name AfterimageTrail
extends Node
## Leaves fading, tinted copies of the fighter's picture behind it during a dash and during
## big swings (attacks with trail = true). Added to a fighter by FightEffects.

## A new copy every this many steps, each fading out over FADE_TIME seconds.
const EVERY_STEPS := 2
const FADE_TIME := 0.2
const TINT := Color(0.55, 0.75, 1.0, 0.45)

var _fighter: Fighter
var _sprite: AnimatedSprite2D
var _steps_left: int = 0
var _step: int = 0


func _ready() -> void:
	_fighter = get_parent() as Fighter
	_sprite = _fighter.get_node("Sprite") as AnimatedSprite2D
	_fighter.dashed.connect(_on_dashed)
	_fighter.attack_started.connect(_on_attack_started)


func _on_dashed(_direction: int) -> void:
	_steps_left = ceili(maxf(_fighter.stats.dash_time, _fighter.stats.back_dash_time) * Engine.physics_ticks_per_second)


func _on_attack_started(attack: AttackData) -> void:
	_steps_left = attack.startup_frames + attack.active_frames if attack.trail else 0


func _physics_process(_delta: float) -> void:
	if _steps_left <= 0:
		return
	_steps_left -= 1
	_step += 1
	if _step % EVERY_STEPS == 0:
		_leave_copy()


func _leave_copy() -> void:
	var stage := _fighter.get_parent()
	var copy := Sprite2D.new()
	copy.texture = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	copy.centered = false
	copy.offset = _sprite.offset
	copy.material = _sprite.material
	copy.modulate = TINT
	stage.add_child(copy)
	# Just under the fighter in drawing order: behind both fighters, in front of the picture.
	stage.move_child(copy, mini(_fighter.get_index(), stage.get_child_count() - 1))
	copy.global_position = _sprite.global_position
	copy.scale = Vector2(float(_fighter.facing), 1.0)
	var fade := copy.create_tween()
	fade.tween_property(copy, "modulate:a", 0.0, FADE_TIME)
	fade.tween_callback(copy.queue_free)
