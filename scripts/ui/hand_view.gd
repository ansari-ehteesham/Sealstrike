class_name HandView
extends Control
## The player's own hand as a glowing drawing, live from the camera app. Only finger points
## arrive here, never a picture. The bar at the bottom fills while a seal is held steady.

const BONES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(0, 5), Vector2i(5, 6),
	Vector2i(6, 7), Vector2i(7, 8), Vector2i(5, 9), Vector2i(9, 10), Vector2i(10, 11), Vector2i(11, 12),
	Vector2i(9, 13), Vector2i(13, 14), Vector2i(14, 15), Vector2i(15, 16), Vector2i(13, 17), Vector2i(0, 17),
	Vector2i(17, 18), Vector2i(18, 19), Vector2i(19, 20)]
const TIPS: Array[int] = [4, 8, 12, 16, 20]
const BACK := Color(0.03, 0.04, 0.08, 0.72)
const EDGE := Color(1.0, 0.82, 0.25, 0.55)
const IDLE_COLOR := Color(0.45, 0.8, 1.0)
const SEAL_COLOR := Color(1.0, 0.8, 0.25)
const MADE_COLOR := Color(0.45, 1.0, 0.55)
const TEXT_COLOR := Color(1.0, 0.95, 0.85)
const MADE_TIME := 0.9
const NO_SEAL := "no_seal"
## Forget the hand when the app has been silent this long.
const STALE_TIME := 0.6
const WAITING_TEXT := "Show your hand"

var _points := PackedVector2Array()
var _aspect: float = 4.0 / 3.0
var _seal: String = NO_SEAL
var _steady: float = 0.0
var _made: String = ""
var _made_left: float = 0.0
var _silent: float = 0.0


static func nice(seal_name: String) -> String:
	return seal_name.replace("_", " ").capitalize()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func listen(listener: SealListener) -> void:
	listener.hand_seen.connect(_on_hand)
	listener.seal_received.connect(func(seal_name: String, _c: float) -> void:
		_made = seal_name
		_made_left = MADE_TIME)


func _on_hand(points: PackedVector2Array, aspect: float, seal_name: String, steady: float) -> void:
	_points = points
	_aspect = aspect
	_seal = seal_name
	_steady = steady
	_silent = 0.0


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_made_left -= delta
	_silent += delta
	if _silent > STALE_TIME:
		_points = PackedVector2Array()
		_seal = NO_SEAL
		_steady = 0.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var font := get_theme_font(&"font", &"Label")
	var text_size := maxi(int(size.y * 0.085), 15)
	var made := _made_left > 0.0
	var color := MADE_COLOR if made else (SEAL_COLOR if _seal != NO_SEAL else IDLE_COLOR)
	if _points.is_empty():
		draw_string(font, Vector2(0, size.y * 0.52), WAITING_TEXT, HORIZONTAL_ALIGNMENT_CENTER, size.x, text_size, Color(TEXT_COLOR, 0.7))
	else:
		_draw_hand(color)
	var words := nice(_made) if made else (nice(_seal) if _seal != NO_SEAL else "")
	draw_string(font, Vector2(0, size.y - text_size * 0.9), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, text_size, color)
	draw_rect(Rect2(0, size.y - 6.0, size.x * (1.0 if made else _steady), 6.0), color)
	draw_rect(Rect2(Vector2.ZERO, size), Color(MADE_COLOR, 0.9) if made else EDGE, false, 3.0)


func _draw_hand(color: Color) -> void:
	# Fit the camera picture into the box, mirrored like a mirror.
	var room := Vector2(size.x, size.y * 0.86)
	var shown := Vector2(room.y * _aspect, room.y)
	if shown.x > room.x:
		shown = Vector2(room.x, room.x / _aspect)
	var corner := (room - shown) * 0.5
	var at := PackedVector2Array()
	for p in _points:
		at.append(corner + Vector2(1.0 - p.x, p.y) * shown)
	var hand_size := maxf(at[0].distance_to(at[9]), 12.0)
	for bone in BONES:
		draw_line(at[bone.x], at[bone.y], Color(color, 0.22), hand_size * 0.2)
	for bone in BONES:
		draw_line(at[bone.x], at[bone.y], color, maxf(hand_size * 0.055, 2.0), true)
	for i in at.size():
		draw_circle(at[i], hand_size * (0.085 if i in TIPS else 0.05), Color.WHITE if i in TIPS else color, true, -1.0, true)
