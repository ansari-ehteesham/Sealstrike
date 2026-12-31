extends Node
## DRAFT 1. A fighter's Spirit meter: fills over time and from the fight, and is spent on the
## Realm Seal. Attached to the fighter it belongs to; it only listens to that fighter's signals.

signal changed(value: float, maximum: float)

const RealmSettings := preload("realm_settings.gd")

var settings: RealmSettings
## Stops filling while the realm is running.
var paused: bool = false
var value: float = 0.0

var _fighter: Fighter


func _ready() -> void:
	_fighter = get_parent() as Fighter
	_fighter.hit_landed.connect(func(_target: Fighter, _attack: AttackData) -> void:
			add(settings.spirit_per_hit_landed))
	_fighter.got_hit.connect(func(_attack: AttackData, _combo: int) -> void:
			add(settings.spirit_per_hit_taken))
	_fighter.blocked.connect(func(_attack: AttackData) -> void:
			add(settings.spirit_per_block))


func _physics_process(delta: float) -> void:
	# Only fills while the fight is on (not during the round intro or the title screen).
	if _fighter.controls_enabled and _fighter.health > 0:
		add(settings.spirit_per_second * delta)


func add(amount: float) -> void:
	if paused or amount <= 0.0:
		return
	var before := value
	value = minf(value + amount, settings.spirit_max)
	if value != before:
		changed.emit(value, settings.spirit_max)


func is_full() -> bool:
	return value >= settings.spirit_max


func fill() -> void:
	value = settings.spirit_max
	changed.emit(value, settings.spirit_max)


func spend(amount: float) -> void:
	value = maxf(value - amount, 0.0)
	changed.emit(value, settings.spirit_max)


func empty() -> void:
	value = 0.0
	changed.emit(value, settings.spirit_max)
