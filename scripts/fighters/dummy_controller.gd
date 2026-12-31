class_name DummyController
extends Node
## Practice-dummy behaviour for the fighter this node is attached to. A debug key cycles
## through simple modes, so every move can be tried against it:
##   Stand -> Block -> Crouch -> Crouch block -> Attack -> Stand ...

signal mode_changed(mode_name: String)

enum Mode { STAND, BLOCK, CROUCH, CROUCH_BLOCK, ATTACK }

const NEXT_MODE_KEY := KEY_F1
const MODE_NAMES: Array[String] = ["Stand", "Block", "Crouch", "Crouch block", "Attack"]
## Attack mode: wait this long between attacks, and only attack when the opponent is this close.
const ATTACK_EVERY := 1.2
const ATTACK_RANGE := 320.0

var mode: Mode = Mode.STAND

var _fighter: Fighter
var _attack_timer: float = 0.0
var _next_is_kick: bool = false


func _ready() -> void:
	_fighter = get_parent() as Fighter
	# Set the inputs before the fighter moves, like the player's controller.
	process_physics_priority = -1


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == NEXT_MODE_KEY:
		set_mode(((mode + 1) % Mode.size()) as Mode)


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	_attack_timer = 0.0
	mode_changed.emit(MODE_NAMES[mode])


func _physics_process(delta: float) -> void:
	var opponent := _fighter.opponent
	var blocking := mode == Mode.BLOCK or mode == Mode.CROUCH_BLOCK
	# Hold back only while something is coming, so the dummy guards instead of walking away.
	var threatened := opponent != null and opponent.is_attacking()
	_fighter.move_input = -float(_fighter.facing) if blocking and threatened else 0.0
	_fighter.wants_crouch = mode == Mode.CROUCH or mode == Mode.CROUCH_BLOCK
	_fighter.wants_punch = false
	_fighter.wants_kick = false
	if mode != Mode.ATTACK or opponent == null:
		return
	_attack_timer += delta
	var close := absf(opponent.position.x - _fighter.position.x) <= ATTACK_RANGE
	if _attack_timer >= ATTACK_EVERY and close:
		_attack_timer = 0.0
		_fighter.wants_kick = _next_is_kick
		_fighter.wants_punch = not _next_is_kick
		_next_is_kick = not _next_is_kick
