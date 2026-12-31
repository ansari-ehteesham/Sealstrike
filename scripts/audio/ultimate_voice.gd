class_name UltimateVoice
extends AudioStreamPlayer
## Speaks when an ultimate starts: first the name of the move (over the banner), then one of
## the fighter's lines (over the opening).

signal subtitle_changed(text: String)

const NAME_DELAY := 0.08
const LINE_GAP := 0.3
## The echo of the name may still ring when the line starts: speech length, not file length.
const SUBTITLE_EXTRA := 0.5

var _said: Dictionary = {}
var _run: int = 0


func _ready() -> void:
	bus = &"Voice"
	max_polyphony = 2


func speak(entry: FighterEntry) -> void:
	_run += 1
	var run := _run
	if entry.voice_name == null:
		return
	await get_tree().create_timer(NAME_DELAY, false).timeout
	if run != _run:
		return
	_say(entry.voice_name)
	if entry.voice_lines.is_empty():
		return
	await get_tree().create_timer(entry.voice_name_seconds + LINE_GAP, false).timeout
	if run != _run:
		return
	# Take turns, so the same line is not heard twice in a row.
	var turn: int = _said.get(entry, 0)
	_said[entry] = turn + 1
	var index := turn % entry.voice_lines.size()
	_say(entry.voice_lines[index])
	subtitle_changed.emit(entry.voice_texts[index] if index < entry.voice_texts.size() else "")
	await get_tree().create_timer(entry.voice_lines[index].get_length() - SUBTITLE_EXTRA, false).timeout
	if run == _run:
		subtitle_changed.emit("")


func hush() -> void:
	_run += 1
	stop()
	subtitle_changed.emit("")


func _say(what: AudioStream) -> void:
	stream = what
	play()
