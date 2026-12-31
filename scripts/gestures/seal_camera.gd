class_name SealCamera
extends Node
## Starts and stops the camera app and knows how it is doing. The app is a separate program,
## so the camera and the hand finder can never slow the game down.
##   packaged game: seal_camera/seal_camera.exe next to the game
##   in the editor: gesture_service/app.py with that folder's own Python

signal state_changed(state: State)

enum State { OFF, STARTING, WATCHING, NO_CAMERA, FAILED, NOT_INSTALLED }

const STATE_TEXT := {
	State.OFF: "Off",
	State.STARTING: "Starting the camera...",
	State.WATCHING: "Watching your hand",
	State.NO_CAMERA: "No camera found, or another program is using it",
	State.FAILED: "The camera helper stopped. Turn it off and on to try again",
	State.NOT_INSTALLED: "The camera helper is not in this build. The keyboard does every move",
}
const PACKAGED_PATHS: Array[String] = ["seal_camera/seal_camera.exe", "seal_camera/seal_camera"]
const SOURCE_PYTHONS: Array[String] = [
	"res://gesture_service/.venv/Scripts/python.exe", "res://gesture_service/.venv/bin/python"]
const SOURCE_APP := "res://gesture_service/app.py"
## No sign of life for this long = something is wrong. The first start loads a lot.
const START_PATIENCE := 40.0
const WATCH_PATIENCE := 6.0

var state: State = State.OFF
var _pid: int = -1
var _silent_for: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func start(camera_index: int) -> void:
	stop()
	var command := _command()
	if command.is_empty():
		_set_state(State.NOT_INSTALLED)
		return
	var arguments := PackedStringArray(command.slice(1))
	arguments.append_array(["run", "--no-preview", "--camera", str(camera_index), "--game-pid", str(OS.get_process_id())])
	_pid = OS.create_process(command[0], arguments)
	_silent_for = 0.0
	_set_state(State.STARTING if _pid > 0 else State.FAILED)


func stop() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	_set_state(State.OFF)


## News from the app itself (SealListener.status_received). An app started by hand counts too.
func on_status(word: String) -> void:
	_silent_for = 0.0
	match word:
		"starting":
			_set_state(State.STARTING)
		"watching":
			_set_state(State.WATCHING)
		"no_camera":
			_set_state(State.NO_CAMERA)
		"error":
			_set_state(State.FAILED)


func is_on() -> bool:
	return state == State.STARTING or state == State.WATCHING


func text() -> String:
	return STATE_TEXT[state]


func _process(delta: float) -> void:
	if not is_on():
		return
	_silent_for += delta
	var gone := _pid > 0 and not OS.is_process_running(_pid)
	if gone or _silent_for > (START_PATIENCE if state == State.STARTING else WATCH_PATIENCE):
		_set_state(State.FAILED if _pid > 0 else State.OFF)


func _exit_tree() -> void:
	stop()


func _set_state(new_state: State) -> void:
	if state != new_state:
		state = new_state
		state_changed.emit(state)


## Program and first arguments, or empty when it is not there.
func _command() -> Array[String]:
	var folder := OS.get_executable_path().get_base_dir()
	for path in PACKAGED_PATHS:
		if FileAccess.file_exists(folder.path_join(path)):
			return [folder.path_join(path)]
	if OS.has_feature("editor"):
		for python in SOURCE_PYTHONS:
			var real := ProjectSettings.globalize_path(python)
			if FileAccess.file_exists(real):
				return [real, ProjectSettings.globalize_path(SOURCE_APP)]
	return []
