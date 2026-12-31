extends Node2D
## DRAFT 1. A red seal stamp (no writing on it): a square with rounded corners, a worn inner
## border and two crossed brush strokes, the shape of the hand sign. It slams down from big
## to its size, holds, then fades.

const SLAM_SCALE := 2.4
const SLAM_SHARE := 0.25
const FADE_SHARE := 0.35
## Paper shows through little gaps in the red, like a real stamp.
const WEAR_SPOTS := 26

## Sent at the moment of impact.
signal landed

var size: float = 300.0
var color: Color = Color(0.82, 0.13, 0.09)
var _rng := RandomNumberGenerator.new()


## Plays the stamp over `time` seconds, then removes it.
func play(time: float) -> void:
	scale = Vector2.ONE * SLAM_SCALE
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, time * SLAM_SHARE) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "modulate:a", 1.0, time * SLAM_SHARE)
	tween.tween_callback(landed.emit)
	tween.tween_interval(time * (1.0 - SLAM_SHARE - FADE_SHARE))
	tween.tween_property(self, "modulate:a", 0.0, time * FADE_SHARE)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var half := size * 0.5
	_rng.seed = 7
	_rounded_square(half, color)
	# Worn inner border.
	draw_rect(Rect2(Vector2.ONE * -half * 0.8, Vector2.ONE * half * 1.6), Color(1.0, 0.92, 0.85, 0.85), false, size * 0.035)
	# Two crossed strokes, like the crossed fingers.
	var stroke := Color(1.0, 0.92, 0.85, 0.9)
	draw_line(Vector2(-half * 0.42, half * 0.5), Vector2(half * 0.22, -half * 0.55), stroke, size * 0.11)
	draw_line(Vector2(half * 0.42, half * 0.5), Vector2(-half * 0.22, -half * 0.55), stroke, size * 0.09)
	for i in WEAR_SPOTS:
		var spot := Vector2(_rng.randf_range(-half, half), _rng.randf_range(-half, half)) * 0.95
		draw_circle(spot, _rng.randf_range(2.0, size * 0.025), Color(1.0, 0.92, 0.85, 0.5))


func _rounded_square(half: float, fill: Color) -> void:
	var corner := half * 0.18
	draw_rect(Rect2(-half + corner, -half, (half - corner) * 2.0, half * 2.0), fill)
	draw_rect(Rect2(-half, -half + corner, half * 2.0, (half - corner) * 2.0), fill)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		draw_circle(c * (half - corner), corner, fill)
