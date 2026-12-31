class_name SealSequence
extends RefCounted
## Remembers the last seals and says which special move they complete.

var _settings: SealSettings
var _recent: Array[String] = []
var _idle: float = 0.0


func _init(settings: SealSettings) -> void:
	_settings = settings


## Forgets the seals after a short time without a new one.
func advance(delta: float) -> void:
	_idle += delta
	if _idle > _settings.sequence_timeout:
		_recent.clear()


## Returns the move the newest seals complete, or "". The longest fitting sequence wins, so
## a move may end with a seal that is also a move by itself.
func add(seal_name: String) -> String:
	_recent.append(seal_name)
	_idle = 0.0
	var best := ""
	var best_size := 0
	for move: String in _settings.moves:
		var needed := _settings.moves[move]
		if needed.size() > best_size and needed.size() <= _recent.size() \
				and _recent.slice(-needed.size()) == needed:
			best = move
			best_size = needed.size()
	if best != "":
		_recent.clear()
	return best


func shown() -> String:
	return " > ".join(_recent).replace("_", " ")
