class_name PlayerController
extends Node
## Lets the person at the keyboard (or gamepad) drive the fighter this node is attached to.

## Two taps of the same direction within this many steps (about a quarter second) = a dash.
const DOUBLE_TAP_STEPS := 14
const ART_ACTIONS: Array[StringName] = [&"art_1", &"art_2", &"art_3"]

## "" = one player (both WASD and the arrows); "p1_" or "p2_" = that player's own keys.
var prefix: String = ""

var _last_tap_direction: int = 0
var _last_tap_step: int = -1000
var _step: int = 0

@onready var _fighter: Fighter = get_parent() as Fighter


func _ready() -> void:
	# Read the keys before the fighter moves, so a press shows on the same frame.
	process_physics_priority = -1


func _physics_process(_delta: float) -> void:
	_step += 1
	_fighter.move_input = Input.get_axis(_name(&"move_left"), _name(&"move_right"))
	_fighter.wants_jump = Input.is_action_pressed(_name(&"jump"))
	_fighter.wants_crouch = Input.is_action_pressed(_name(&"crouch"))
	_fighter.wants_punch = Input.is_action_just_pressed(_name(&"punch"))
	_fighter.wants_kick = Input.is_action_just_pressed(_name(&"kick"))
	_fighter.wants_ultimate = Input.is_action_just_pressed(_name(&"ultimate"))
	_fighter.wants_art = 0
	for i in 3:
		if Input.is_action_just_pressed(_name(ART_ACTIONS[i])):
			_fighter.wants_art = i + 1
	_fighter.wants_dash = _double_tap()


func _name(action: StringName) -> StringName:
	return action if prefix == "" else StringName(prefix + action)


## -1 or 1 on the step the same direction is tapped twice quickly, else 0.
func _double_tap() -> int:
	for direction: int in [-1, 1]:
		if not Input.is_action_just_pressed(_name(&"move_left" if direction < 0 else &"move_right")):
			continue
		if direction == _last_tap_direction and _step - _last_tap_step <= DOUBLE_TAP_STEPS:
			_last_tap_direction = 0
			return direction
		_last_tap_direction = direction
		_last_tap_step = _step
	return 0
