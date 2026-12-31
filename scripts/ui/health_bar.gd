class_name HealthBar
extends Control
## One fighter's health bar, a slanted strip. The coloured part is the health left; right
## after a hit the lost part shows in a light colour for a moment, then shrinks away, so the
## player sees how much the hit took.

## Off: full end on the left (player one). On: full end on the right (player two).
@export var mirrored: bool = false

const BACK_COLOR := Color(0.04, 0.05, 0.09, 0.88)
const TRAIL_COLOR := Color(1.0, 0.92, 0.85)
const FILL_COLOR := Color(1.0, 0.66, 0.12)
const FILL_BRIGHT := Color(1.0, 0.88, 0.35)
## Below this share of health the bar turns red as a warning.
const LOW_SHARE := 0.3
const LOW_COLOR := Color(0.85, 0.12, 0.12)
const LOW_BRIGHT := Color(1.0, 0.42, 0.3)
const LOW_PULSE := 2.2
const BORDER_COLOR := Color(0.95, 0.86, 0.62)
const BORDER_WIDTH := 3.0
## How far the slanted ends lean, in pixels.
const SLANT := 18.0
## The lost part waits this long, then shrinks over TRAIL_TIME seconds.
const TRAIL_DELAY := 0.4
const TRAIL_TIME := 0.35

var _share: float = 1.0
var _trail: float = 1.0
var _trail_tween: Tween
var _time: float = 0.0


func set_health(health: int, max_health: int) -> void:
	var share := clampf(float(health) / float(maxi(max_health, 1)), 0.0, 1.0)
	if _trail_tween != null:
		_trail_tween.kill()
	if share < _share:
		# Keep the trail where it is (it may still be shrinking from the last hit).
		_trail = maxf(_trail, _share)
		_trail_tween = create_tween()
		_trail_tween.tween_interval(TRAIL_DELAY)
		_trail_tween.tween_method(_set_trail, _trail, share, TRAIL_TIME) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	else:
		_trail = share
	_share = share
	queue_redraw()


func _process(delta: float) -> void:
	if _share <= LOW_SHARE and _share > 0.0:
		_time += delta
		queue_redraw()


func _set_trail(value: float) -> void:
	_trail = value
	queue_redraw()


func _draw() -> void:
	draw_colored_polygon(_strip(1.0), BACK_COLOR)
	if _trail > 0.0:
		draw_colored_polygon(_strip(_trail), TRAIL_COLOR)
	if _share > 0.0:
		var low := _share <= LOW_SHARE
		var dark := LOW_COLOR if low else FILL_COLOR
		var bright := LOW_BRIGHT if low else FILL_BRIGHT
		if low:
			dark = dark.lerp(LOW_BRIGHT, 0.35 + 0.35 * sin(_time * TAU * LOW_PULSE))
		# Bright on top, darker below: reads as a polished strip.
		var strip := _strip(_share)
		draw_polygon(strip, PackedColorArray([bright, bright, dark, dark]))
	var edge := _strip(1.0)
	edge.append(edge[0])
	draw_polyline(edge, BORDER_COLOR, BORDER_WIDTH, true)


## The part of the bar for a share of health, attached to the bar's full end: top-left,
## top-right, bottom-right, bottom-left.
func _strip(share: float) -> PackedVector2Array:
	var width := (size.x - SLANT) * share
	if mirrored:
		var right := size.x - SLANT
		return PackedVector2Array([Vector2(right - width, 0), Vector2(right, 0),
				Vector2(right + SLANT, size.y), Vector2(right - width + SLANT, size.y)])
	return PackedVector2Array([Vector2(SLANT, 0), Vector2(SLANT + width, 0),
			Vector2(width, size.y), Vector2(0, size.y)])
