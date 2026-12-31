class_name GameSettings
extends RefCounted
## The player's options and last choices, kept between runs in user://settings.cfg
## (on Windows: %APPDATA%\Godot\app_userdata\Sealstrike\settings.cfg).
## Static, so any script can read them without an autoload.

const PATH := "user://settings.cfg"
const SECTION := "options"
## Bump when a stored value changes meaning, and convert old files in load_settings().
const VERSION := 1
const MAX_CAMERA := 3

## Volumes are 0..1 (0 = silent).
static var master_volume: float = 0.8
static var sfx_volume: float = 1.0
static var ambience_volume: float = 0.6
static var music_volume: float = 0.7
static var voice_volume: float = 1.0
static var fullscreen: bool = true
## Draw every pixel of a very sharp screen (needs a strong graphics card).
static var full_resolution: bool = false
## 0 = the camera never shakes, 1 = full shake.
static var shake: float = 1.0
static var flash: bool = true
static var atmosphere: bool = true
static var camera_follow: bool = true
## Last chosen computer level (index into the stage screen's list) and stage.
static var difficulty: int = 1
static var stage: int = 0
## Last picked fighters (indexes into the fight screen's roster): yours and the opponent's.
static var player_fighter: int = 0
static var opponent_fighter: int = 1
## Hand seals: camera on at start, and which camera (0 = the first).
static var camera_on: bool = false
static var camera_index: int = 0
## Best arcade time in seconds per fighter name; missing = never finished.
static var arcade_best: Dictionary = {}


static func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return  # First run, or no file yet: keep the defaults.
	master_volume = clampf(file.get_value(SECTION, "master_volume", master_volume), 0.0, 1.0)
	sfx_volume = clampf(file.get_value(SECTION, "sfx_volume", sfx_volume), 0.0, 1.0)
	ambience_volume = clampf(file.get_value(SECTION, "ambience_volume", ambience_volume), 0.0, 1.0)
	music_volume = clampf(file.get_value(SECTION, "music_volume", music_volume), 0.0, 1.0)
	voice_volume = clampf(file.get_value(SECTION, "voice_volume", voice_volume), 0.0, 1.0)
	fullscreen = file.get_value(SECTION, "fullscreen", fullscreen)
	full_resolution = file.get_value(SECTION, "full_resolution", full_resolution)
	camera_on = file.get_value(SECTION, "camera_on", camera_on)
	camera_index = clampi(file.get_value(SECTION, "camera_index", camera_index), 0, MAX_CAMERA)
	arcade_best = file.get_value(SECTION, "arcade_best", arcade_best)
	shake = clampf(file.get_value(SECTION, "shake", shake), 0.0, 1.0)
	flash = file.get_value(SECTION, "flash", flash)
	atmosphere = file.get_value(SECTION, "atmosphere", atmosphere)
	camera_follow = file.get_value(SECTION, "camera_follow", camera_follow)
	difficulty = file.get_value(SECTION, "difficulty", difficulty)
	stage = file.get_value(SECTION, "stage", stage)
	player_fighter = file.get_value(SECTION, "player_fighter", player_fighter)
	opponent_fighter = file.get_value(SECTION, "opponent_fighter", opponent_fighter)


## Writes to a temporary file first and then swaps it in, so a crash mid-save can never
## leave a half-written settings file.
static func save_settings() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "version", VERSION)
	file.set_value(SECTION, "master_volume", master_volume)
	file.set_value(SECTION, "sfx_volume", sfx_volume)
	file.set_value(SECTION, "ambience_volume", ambience_volume)
	file.set_value(SECTION, "music_volume", music_volume)
	file.set_value(SECTION, "voice_volume", voice_volume)
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "full_resolution", full_resolution)
	file.set_value(SECTION, "camera_on", camera_on)
	file.set_value(SECTION, "camera_index", camera_index)
	file.set_value(SECTION, "arcade_best", arcade_best)
	file.set_value(SECTION, "shake", shake)
	file.set_value(SECTION, "flash", flash)
	file.set_value(SECTION, "atmosphere", atmosphere)
	file.set_value(SECTION, "camera_follow", camera_follow)
	file.set_value(SECTION, "difficulty", difficulty)
	file.set_value(SECTION, "stage", stage)
	file.set_value(SECTION, "player_fighter", player_fighter)
	file.set_value(SECTION, "opponent_fighter", opponent_fighter)
	var temp := PATH + ".tmp"
	if file.save(temp) != OK:
		push_error("Could not save settings to %s" % temp)
		return
	var error := DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(PATH))
	if error != OK:
		push_error("Could not replace %s (error %d)" % [PATH, error])


static func apply_audio() -> void:
	_set_bus_volume(&"Master", master_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	_set_bus_volume(&"Ambience", ambience_volume)
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"Voice", voice_volume)


## Full screen or window. In the editor the game always stays in its window.
static func apply_window() -> void:
	if OS.has_feature("editor") or DisplayServer.get_name() == "headless":
		return
	var wanted := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != wanted:
		DisplayServer.window_set_mode(wanted)


## Mutes at 0 instead of setting -infinity decibels.
static func _set_bus_volume(bus_name: StringName, value: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		push_error("No audio bus named %s" % bus_name)
		return
	AudioServer.set_bus_mute(bus, value <= 0.0)
	if value > 0.0:
		AudioServer.set_bus_volume_linear(bus, value)
