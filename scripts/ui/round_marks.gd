class_name RoundMarks
extends Control
## A row of round markers under a health bar: filled ones for rounds won.

const MARK_RADIUS := 14.0
const MARK_GAP := 10.0
const EMPTY_COLOR := Color(0.0, 0.0, 0.0, 0.45)
const WON_COLOR := Color(1.0, 0.8, 0.25)
const EDGE_COLOR := Color(1.0, 0.95, 0.85)
const EDGE_WIDTH := 2.5

## Right-aligned and filling from the right (for the left fighter, whose marks sit near the
## middle of the screen); the right fighter's marks fill from the left.
@export var mirrored: bool = false

var _won: int = 0
var _needed: int = 0


func show_wins(won: int, needed: int) -> void:
	_won = won
	_needed = needed
	queue_redraw()


func _draw() -> void:
	var step := MARK_RADIUS * 2.0 + MARK_GAP
	for i in _needed:
		var from_middle := MARK_RADIUS + i * step
		var x := size.x - from_middle if mirrored else from_middle
		var centre := Vector2(x, size.y * 0.5)
		var diamond := PackedVector2Array([centre + Vector2(0, -MARK_RADIUS), centre + Vector2(MARK_RADIUS, 0),
				centre + Vector2(0, MARK_RADIUS), centre + Vector2(-MARK_RADIUS, 0)])
		draw_colored_polygon(diamond, WON_COLOR if i < _won else EMPTY_COLOR)
		diamond.append(diamond[0])
		draw_polyline(diamond, EDGE_COLOR, EDGE_WIDTH, true)
