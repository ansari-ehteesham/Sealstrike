class_name MusicPlayer
extends Node
## Plays one music track at a time and cross-fades to the next. duck() makes room for an
## ultimate's own sound.

const FADE_TIME := 0.8
const DUCK_DB := -16.0
const DUCK_TIME := 0.35
const SILENT_DB := -60.0

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _fade: Tween
var _duck: Tween
var _duck_db: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)


func play(track: AudioStream) -> void:
	var now := _players[_active]
	if track == now.stream and now.playing:
		return
	if track is AudioStreamOggVorbis:
		(track as AudioStreamOggVorbis).loop = true
	_active = 1 - _active
	var next := _players[_active]
	if _fade != null:
		_fade.kill()
	next.stream = track
	next.volume_db = SILENT_DB
	if track != null:
		next.play()
	_fade = create_tween().set_parallel(true).set_ignore_time_scale(true)
	_fade.tween_property(next, "volume_db", 0.0, FADE_TIME).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_fade.tween_property(now, "volume_db", SILENT_DB, FADE_TIME).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_fade.chain().tween_callback(now.stop)


func duck(on: bool) -> void:
	if _duck != null:
		_duck.kill()
	_duck = create_tween().set_ignore_time_scale(true)
	_duck.tween_method(_set_duck, _duck_db, DUCK_DB if on else 0.0, DUCK_TIME)


## On its own effect of the Music bus, so it never fights with the volume option.
func _set_duck(db: float) -> void:
	_duck_db = db
	var bus := AudioServer.get_bus_index(&"Music")
	if bus >= 0 and AudioServer.get_bus_effect_count(bus) > 0:
		(AudioServer.get_bus_effect(bus, 0) as AudioEffectAmplify).volume_db = db
