class_name SealCharge
extends Node2D
## The glow that gathers round the caster's hands while a seal art winds up.

const SIZE := 62.0

var art: SealArt
## 0..1 through the wind-up.
var progress: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	material = SealEffect.additive()
	position = art.hands


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var size := SIZE * (0.35 + 0.65 * progress)
	draw_circle(Vector2.ZERO, size * 1.5, Color(art.outer, 0.22))
	draw_circle(Vector2.ZERO, size * 0.8, Color(art.middle, 0.4))
	draw_circle(Vector2.ZERO, size * 0.36, Color(art.inner, 0.9))
	# Rings that close in on the hands.
	for i in 3:
		var t := fmod(_time * 2.6 + i / 3.0, 1.0)
		draw_arc(Vector2.ZERO, SIZE * 2.4 * (1.0 - t), i * 2.0, i * 2.0 + 4.4, 26, Color(art.middle, 0.7 * t), 4.0)
