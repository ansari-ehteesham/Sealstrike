class_name SealGlyph
extends Control
## A small drawing of a hand making one of our seals, so every screen shows the same sign.

## Per finger (thumb, index, middle, ring, little): is it out?
const POSES := {
	"open_hand": [true, true, true, true, true],
	"index_pinky": [false, true, false, false, true],
	"thumb_pinky": [true, false, false, false, true],
	"crossed_fingers": [false, true, true, false, false],
}
## Drawn in a box 100 wide and 120 high. Root and tip of each stretched finger, then width.
const ROOTS: Array[Vector2] = [Vector2(32, 92), Vector2(35, 66), Vector2(48, 62), Vector2(61, 65), Vector2(73, 72)]
const TIPS: Array[Vector2] = [Vector2(6, 68), Vector2(28, 20), Vector2(47, 10), Vector2(66, 17), Vector2(87, 34)]
const CROSSED_TIPS := {1: Vector2(60, 20), 2: Vector2(40, 12)}
const WIDTHS: Array[float] = [13.0, 12.5, 13.0, 12.5, 11.0]
const BOX := Vector2(100, 120)

var seal: String = "":
	set(value):
		if seal != value:
			seal = value
			queue_redraw()
var color: Color = Color(1.0, 0.95, 0.85):
	set(value):
		# Drawing a hand takes many circles: only when it really changes.
		if color != value:
			color = value
			queue_redraw()
var line_color: Color = Color(0.09, 0.07, 0.1)


static func make(seal_name: String, box: Vector2) -> SealGlyph:
	var glyph := SealGlyph.new()
	glyph.seal = seal_name
	glyph.custom_minimum_size = box
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return glyph


func _draw() -> void:
	if not POSES.has(seal):
		return
	var fit := minf(size.x / BOX.x, size.y / BOX.y)
	draw_set_transform((size - BOX * fit) * 0.5, 0.0, Vector2(fit, fit))
	# Everything twice: a dark, slightly fatter copy first gives a clean outline.
	_hand(line_color, 5.0, false)
	_hand(color, 0.0, true)


func _hand(paint: Color, fatter: float, details: bool) -> void:
	var out: Array = POSES[seal]
	draw_line(Vector2(54, 98), Vector2(54, 118), paint, 34.0 + fatter * 2.0)
	for i in 5:
		if out[i] and not (seal == "crossed_fingers" and i == 2):
			_finger(ROOTS[i], _tip(i), WIDTHS[i], paint, fatter)
	_rounded(Rect2(30, 60, 48, 46).grow(fatter), 13.0 + fatter, paint)
	if seal == "crossed_fingers":
		if details:
			_finger(ROOTS[2], _tip(2), WIDTHS[2], line_color, 3.5)
		_finger(ROOTS[2], _tip(2), WIDTHS[2], paint, fatter)
	if not details:
		return
	for i in range(1, 5):
		if not out[i]:
			# A folded finger: a short bump on the palm.
			var at := ROOTS[i] + Vector2(0, 9)
			_finger(at, at + Vector2(0, 11), WIDTHS[i] - 1.0, line_color, 2.0)
			_finger(at, at + Vector2(0, 11), WIDTHS[i] - 1.0, paint, 0.0)
	if not out[0]:
		_finger(Vector2(36, 98), Vector2(60, 92), 11.0, line_color, 2.0)
		_finger(Vector2(36, 98), Vector2(60, 92), 11.0, paint, 0.0)


func _tip(i: int) -> Vector2:
	return CROSSED_TIPS.get(i, TIPS[i]) if seal == "crossed_fingers" else TIPS[i]


func _finger(from: Vector2, to: Vector2, width: float, paint: Color, fatter: float) -> void:
	var w := width + fatter * 2.0
	draw_line(from, to, paint, w, true)
	draw_circle(from, w * 0.5, paint, true, -1.0, true)
	draw_circle(to, w * 0.5, paint, true, -1.0, true)


func _rounded(box: Rect2, corner: float, paint: Color) -> void:
	draw_rect(box.grow_individual(-corner, 0, -corner, 0), paint)
	draw_rect(box.grow_individual(0, -corner, 0, -corner), paint)
	for c: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
		draw_circle(box.position + Vector2(corner, corner) + c * (box.size - Vector2(corner, corner) * 2.0), corner, paint, true, -1.0, true)
