class_name SealSettings
extends RefCounted
## The hand-seal settings, read from the one file the game shares with the gesture app.

const PATH := "res://gesture_service/settings.json"

var port: int = 0
var seals: Array[String] = []
## Move name -> its seals in order (Array[String]).
var moves: Dictionary[String, Array] = {}
var sequence_timeout: float = 0.0
var cast_wait: float = 0.0


## Null (with a warning) when the file is missing or broken: the game then has no hand seals.
static func load_file(path: String = PATH) -> SealSettings:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) \
			if FileAccess.file_exists(path) else null
	if not data is Dictionary or not (data as Dictionary).has_all(
			["port", "seals", "moves", "sequence_timeout_s", "cast_wait_s"]):
		push_warning("Hand seals are off: cannot read %s." % path)
		return null
	var settings := SealSettings.new()
	settings.port = int(data["port"])
	settings.seals.assign(data["seals"])
	settings.sequence_timeout = float(data["sequence_timeout_s"])
	settings.cast_wait = float(data["cast_wait_s"])
	for entry: Dictionary in data["moves"]:
		var needed: Array[String] = []
		needed.assign(entry["seals"])
		settings.moves[str(entry["move"])] = needed
	return settings
