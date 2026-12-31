class_name SealMark
extends Control
## The red stamp of the game's name: two crossed strokes, the shape of the ultimate's seal.

const RED := Color(0.82, 0.13, 0.09)
const PAPER := Color(1.0, 0.93, 0.85)
const WEAR := 22


static func make(side: float) -> SealMark:
	var mark := SealMark.new()
	mark.custom_minimum_size = Vector2(side, side)
	mark.size = mark.custom_minimum_size
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = RED
	box.set_corner_radius_all(int(size.x * 0.1))
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(size * 0.1, size * 0.8), PAPER, false, size.x * 0.035)
	var stroke := size.x * 0.115
	for pair: Array in [[Vector2(0.27, 0.77), Vector2(0.62, 0.22)], [Vector2(0.73, 0.77), Vector2(0.38, 0.22)]]:
		draw_line(pair[0] * size, pair[1] * size, PAPER, stroke, true)
		draw_circle(pair[0] * size, stroke * 0.5, PAPER, true, -1.0, true)
		draw_circle(pair[1] * size, stroke * 0.5, PAPER, true, -1.0, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in WEAR:
		draw_circle(Vector2(rng.randf(), rng.randf()) * size, rng.randf_range(0.6, size.x * 0.018), Color(RED.darkened(0.3), 0.8))
