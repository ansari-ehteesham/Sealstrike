class_name SealCaster
extends Node
## Turns hand seals into moves. A move may need one seal or several in a row
## (gesture_service/settings.json).

## A finished move: "art_1", "art_2", "art_3" or "ultimate".
signal move_made(move: String, wait: float)
signal seal_made(seal_name: String)

var listener: SealListener
var settings: SealSettings
var _sequence: SealSequence
## False in the menus: seals are ignored there.
var _is_active: Callable


func setup(is_active: Callable) -> void:
	_is_active = is_active
	settings = SealSettings.load_file()
	if settings == null:
		return
	_sequence = SealSequence.new(settings)
	listener = SealListener.new()
	add_child(listener)
	listener.seal_received.connect(_on_seal)
	listener.start(settings)


## The seal that starts this move, for the pictures on screen ("" = none).
func seal_for(move: String) -> String:
	if settings == null or not settings.moves.has(move):
		return ""
	return settings.moves[move].back()


func _physics_process(delta: float) -> void:
	if _sequence != null:
		_sequence.advance(delta)


func _on_seal(seal_name: String, _confidence: float) -> void:
	seal_made.emit(seal_name)
	if get_tree().paused or not _is_active.call():
		return
	var move := _sequence.add(seal_name)
	if move != "":
		move_made.emit(move, settings.cast_wait)
