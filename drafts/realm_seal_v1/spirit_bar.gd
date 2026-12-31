extends Control
## The thin Spirit bar under a health bar: teal while filling, burning red-gold when the
## ultimate is ready. Small notches show what the seal arts cost.

signal became_ready

const BACK_COLOR := Color(0.04, 0.05, 0.09, 0.88)
const FILL_COLOR := Color(0.12, 0.6, 0.75)
const FILL_BRIGHT := Color(0.5, 0.95, 1.0)
const READY_COLOR := Color(0.95, 0.22, 0.12)
const READY_LIGHT := Color(1.0, 0.8, 0.35)
const BORDER_COLOR := Color(0.95, 0.86, 0.62, 0.85)
const BORDER_WIDTH := 2.0
const NOTCH_COLOR := Color(0.0, 0.0, 0.0, 0.55)
const SLANT := 9.0
const READY_TEXT := "ULTIMATE READY"
## Pulses per second when full.
const PULSE_SPEED := 1.8

## Full end on the right (player two's side).
var mirrored: bool = false
## Shares of the bar where notches are drawn.
var notches: Array[float] = []
var _share: float = 0.0
var _is_ready: bool = false
var _time: float = 0.0


func set_spirit(value: float, maximum: float) -> void:
	var was_ready := _is_ready
	_share = clampf(value / maxf(maximum, 1.0), 0.0, 1.0)
	_is_ready = _share >= 1.0
	if _is_ready and not was_ready:
		became_ready.emit()
	queue_redraw()


func _process(delta: float) -> void:
	if _is_ready:
		_time += delta
		queue_redraw()


func _draw() -> void:
	draw_colored_polygon(_strip(0.0, 1.0), BACK_COLOR)
	var pulse := 0.5 + 0.5 * sin(_time * TAU * PULSE_SPEED)
	if _share > 0.0:
		var bright := READY_LIGHT if _is_ready else FILL_BRIGHT
		var dark := READY_COLOR.lerp(READY_LIGHT, pulse * 0.6) if _is_ready else FILL_COLOR
		draw_polygon(_strip(0.0, _share), PackedColorArray([bright, bright, dark, dark]))
	for notch in notches:
		var strip := _strip(notch, notch)
		draw_line(strip[0], strip[3], NOTCH_COLOR, 3.0)
	var edge := _strip(0.0, 1.0)
	edge.append(edge[0])
	draw_polyline(edge, BORDER_COLOR, BORDER_WIDTH, true)
	if _is_ready:
		var font := get_theme_font(&"font", &"TitleLabel")
		var side := HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
		var at := Vector2(0.0, size.y + 27.0)
		draw_string_outline(font, at, READY_TEXT, side, size.x, 24, 8, Color(0.12, 0.0, 0.0))
		draw_string(font, at, READY_TEXT, side, size.x, 24, READY_LIGHT.lerp(Color.WHITE, pulse * 0.6))


func _strip(from: float, to: float) -> PackedVector2Array:
	var length := size.x - SLANT
	if mirrored:
		return PackedVector2Array([Vector2(length * (1.0 - to), 0), Vector2(length * (1.0 - from), 0),
				Vector2(length * (1.0 - from) + SLANT, size.y), Vector2(length * (1.0 - to) + SLANT, size.y)])
	return PackedVector2Array([Vector2(SLANT + length * from, 0), Vector2(SLANT + length * to, 0),
			Vector2(length * to, size.y), Vector2(length * from, size.y)])
