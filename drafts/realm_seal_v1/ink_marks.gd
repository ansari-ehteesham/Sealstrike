extends Node2D
## DRAFT 1. The ink marks collected on the opponent inside the realm: a row of red dots
## above their head, following them around.

const HEIGHT := 560.0
const DOT_RADIUS := 13.0
const GAP := 34.0
const EMPTY_COLOR := Color(0.05, 0.05, 0.07, 0.45)

var target: Fighter
var count: int = 0:
	set(value):
		count = value
		queue_redraw()
var maximum: int = 5
var color: Color = Color(0.82, 0.13, 0.09)


func _process(_delta: float) -> void:
	if is_instance_valid(target):
		position = target.position + Vector2(0.0, -HEIGHT)


func _draw() -> void:
	var left := -GAP * (maximum - 1) * 0.5
	for i in maximum:
		var at := Vector2(left + GAP * i, 0.0)
		draw_circle(at, DOT_RADIUS + 3.0, Color(1.0, 0.95, 0.88, 0.8))
		draw_circle(at, DOT_RADIUS, color if i < count else EMPTY_COLOR)
