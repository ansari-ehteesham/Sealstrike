class_name SealListener
extends Node
## Receives messages from the camera app (Python) over UDP, from this PC only.
##   seal   - a hand seal was held long enough: it counts
##   hand   - where the 21 finger points are right now, for the drawing on screen
##   status - starting, watching, no_camera, error
## Without the app nothing arrives and the game plays on with the keyboard.
## In test builds keys 5, 6, 7, 8 fake the seals, in the order of the settings file.

signal seal_received(seal_name: String, confidence: float)
## points: 21 places as shares of the camera picture, or empty when no hand is in view.
signal hand_seen(points: PackedVector2Array, aspect: float, seal_name: String, steady: float)
signal status_received(state: String)

const HOST := "127.0.0.1"
const FAKE_KEYS: Array[Key] = [KEY_5, KEY_6, KEY_7, KEY_8]
## A hand message is about 300 bytes.
const MAX_MESSAGE_BYTES := 1024
const HAND_NUMBERS := 42
const POINT_SCALE := 1000.0

var _socket := PacketPeerUDP.new()
var _settings: SealSettings


func start(settings: SealSettings) -> void:
	_settings = settings
	var error := _socket.bind(settings.port, HOST)
	if error != OK:
		push_warning("Hand seals are off: port %d is in use (%s)." % [settings.port, error_string(error)])


func _ready() -> void:
	# Keeps emptying the socket while paused, so old seals do not fire after the pause.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	_socket.close()


func _process(_delta: float) -> void:
	if not _socket.is_bound():
		return
	while _socket.get_available_packet_count() > 0:
		_read(_socket.get_packet())


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not OS.is_debug_build() or key == null or not key.pressed or key.echo or _settings == null:
		return
	var index := FAKE_KEYS.find(key.physical_keycode)
	if index >= 0 and index < _settings.seals.size():
		seal_received.emit(_settings.seals[index], 1.0)


## Anything that is not a well-formed message is ignored.
func _read(packet: PackedByteArray) -> void:
	if packet.size() > MAX_MESSAGE_BYTES:
		return
	var json := JSON.new()
	if json.parse(packet.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return
	var message: Dictionary = json.data
	match message.get("type"):
		"seal":
			var seal: Variant = message.get("name")
			var confidence: Variant = message.get("confidence")
			if seal is String and confidence is float and _settings.seals.has(seal):
				seal_received.emit(seal, confidence)
		"hand":
			_read_hand(message)
		"status":
			if message.get("state") is String:
				status_received.emit(message["state"])


func _read_hand(message: Dictionary) -> void:
	var numbers: Variant = message.get("points")
	if not numbers is Array or not message.get("name") is String or not message.get("steady") is float \
			or not message.get("aspect") is float:
		return
	var points := PackedVector2Array()
	if (numbers as Array).size() == HAND_NUMBERS:
		for i in range(0, HAND_NUMBERS, 2):
			if not numbers[i] is float or not numbers[i + 1] is float:
				return
			points.append(Vector2(numbers[i], numbers[i + 1]) / POINT_SCALE)
	hand_seen.emit(points, clampf(message["aspect"], 0.5, 3.0), message["name"], clampf(message["steady"], 0.0, 1.0))
