extends Node2D
## DRAFT. Pins the opponent in the scroll: an ink pool splashed up round each foot and ink
## tendrils coiling up the ankles, slowly writhing. Follows the opponent; release() lets go.

const InkBrush := preload("ink_brush.gd")

const GROW_TIME := 0.3
const FADE_TIME := 0.25
## Where the ankles are, either side of the feet point.
const ANKLE_X := 42.0
## Each coil: width, height, turns, thickness at the bottom and the top.
const COIL_RADIUS := 30.0
const COIL_HEIGHT := 110.0
const COIL_TURNS := 2.2
const COIL_SEGMENTS := 40
const COIL_WIDTH := Vector2(7.0, 2.0)
const WRITHE_SPEED := 2.5
const POOL_SIZE := Vector2(60.0, 9.0)
const POOL_POINTS := 16
const SPIKES := 5

var target: Node2D
var color: Color = Color(0.05, 0.05, 0.07)
var _time: float = 0.0
var _fade: float = -1.0
var _spikes: Array[Vector3] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for side in [-1.0, 1.0]:
		for i in SPIKES:
			# x offset, height, lean.
			_spikes.append(Vector3(side * ANKLE_X + rng.randf_range(-45.0, 45.0),
					rng.randf_range(14.0, 46.0), rng.randf_range(-0.6, 0.6)))


## Lets go: fades out and removes itself.
func release() -> void:
	if _fade < 0.0:
		_fade = 0.0


func _process(delta: float) -> void:
	_time += delta
	if _fade >= 0.0:
		_fade += delta
		if _fade >= FADE_TIME:
			queue_free()
			return
	if is_instance_valid(target):
		position = target.position
	queue_redraw()


func _draw() -> void:
	var grow := smoothstep(0.0, GROW_TIME, _time)
	var alpha := 1.0 - (clampf(_fade / FADE_TIME, 0.0, 1.0) if _fade >= 0.0 else 0.0)
	var ink := Color(color, alpha)
	for side in [-1.0, 1.0]:
		_pool(Vector2(side * ANKLE_X, 0.0), grow, ink)
		_coil(side * ANKLE_X, side, grow, ink)
	for spike in _spikes:
		var dir := Vector2(spike.z, -1.0).normalized()
		InkBrush.drop(self, Vector2(spike.x, 0.0) + dir * spike.y * grow, dir, spike.y * grow, 4.0, ink)


func _pool(at: Vector2, grow: float, ink: Color) -> void:
	var points := PackedVector2Array()
	for i in POOL_POINTS:
		var a := TAU * i / POOL_POINTS
		var wobble := 1.0 + 0.18 * sin(a * 5.0 + at.x)
		points.append(at + Vector2(cos(a), sin(a)) * POOL_SIZE * wobble * grow)
	draw_colored_polygon(points, ink)


## A spiral up the ankle, seen from the side: only the part in front of the leg is drawn,
## so it looks wrapped round it.
func _coil(x: float, side: float, grow: float, ink: Color) -> void:
	var phase := _time * WRITHE_SPEED * side
	for i in COIL_SEGMENTS:
		var t0 := float(i) / COIL_SEGMENTS
		var t1 := float(i + 1) / COIL_SEGMENTS
		if t1 > grow:
			break
		var a0 := phase + t0 * COIL_TURNS * TAU
		var a1 := phase + t1 * COIL_TURNS * TAU
		if sin((a0 + a1) * 0.5) < -0.1:
			continue
		var p0 := Vector2(x + cos(a0) * COIL_RADIUS * (1.0 - 0.3 * t0), -t0 * COIL_HEIGHT)
		var p1 := Vector2(x + cos(a1) * COIL_RADIUS * (1.0 - 0.3 * t1), -t1 * COIL_HEIGHT)
		draw_line(p0, p1, ink, lerpf(COIL_WIDTH.x, COIL_WIDTH.y, t0))
