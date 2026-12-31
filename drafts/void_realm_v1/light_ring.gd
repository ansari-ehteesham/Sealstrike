extends Node2D
## DRAFT. Rings of white light rippling out through empty space from a hit (there is no floor
## in the void, so the ripple is a full circle). big = the finisher's shockwave, with a burst
## of light lines. Removes itself.

const RINGS := 2
## The second ring follows the first this much later (share of the life).
const RING_DELAY := 0.18
const POINTS := 64
const LINES := 24

var big: bool = false
var _life: float = 0.45
var _radius: float = 260.0
var _width: float = 7.0
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _lines: Array[Vector3] = []


func _ready() -> void:
	if big:
		_life = 0.7
		_radius = 1100.0
		_width = 26.0
		_rng.randomize()
		for i in LINES:
			# angle, length, width
			_lines.append(Vector3(_rng.randf() * TAU, _rng.randf_range(200.0, 600.0), _rng.randf_range(2.0, 6.0)))


func _process(delta: float) -> void:
	_time += delta
	if _time >= _life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for k in RINGS:
		var p := clampf((_time / _life - k * RING_DELAY) / (1.0 - RING_DELAY), 0.0, 1.0)
		if p <= 0.0 or p >= 1.0:
			continue
		var grow := 1.0 - (1.0 - p) * (1.0 - p)
		var alpha := (1.0 - p) * (1.0 if k == 0 else 0.6)
		var radius := _radius * grow * (1.0 if k == 0 else 0.8)
		var width := _width * (1.0 - 0.7 * p)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, POINTS, Color(0.7, 0.85, 1.0, alpha * 0.35), width * 2.5)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, POINTS, Color(1.0, 1.0, 1.0, alpha), width)
	if big:
		var p := _time / _life
		var fly := 1.0 - (1.0 - p) * (1.0 - p)
		for line in _lines:
			var dir := Vector2.from_angle(line.x)
			var near := dir * fly * _radius * 0.6
			draw_line(near, near + dir * line.y * (1.0 - p), Color(1.0, 1.0, 1.0, 1.0 - p), line.z)
		draw_circle(Vector2.ZERO, 140.0 * (1.0 - p), Color(1.0, 1.0, 1.0, 0.8 * (1.0 - p)))
