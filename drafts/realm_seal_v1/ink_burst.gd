extends Node2D
## DRAFT. Ink splashing off the caster when it vanishes or reappears in an ink-step: sharp
## splatters flung out from the body, two quick brush swooshes wrapping round it, a splash
## up from the feet and a few red flecks. Removes itself.

const InkBrush := preload("ink_brush.gd")

const LIFE := 0.5
const BODY_SPLATTERS := 14
const FOOT_SPLATTERS := 6
const RED_SHARE := 0.15
## Middle of the body, above the feet.
const BODY_CENTRE := Vector2(0.0, -230.0)
const BODY_RADIUS := Vector2(60.0, 150.0)
## The swooshes curl round the body on this oval.
const SWOOSH_RADIUS := Vector2(120.0, 210.0)
const SWOOSH_WIDTH := 30.0
const SWOOSH_POINTS := 18

var color: Color = Color(0.05, 0.05, 0.07)
var accent: Color = Color(0.82, 0.13, 0.09)
var _time: float = 0.0
var _seed: int = 0
## Each splatter: start, direction, flight distance, radius, tail length, red or not.
var _splatters: Array[Dictionary] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_seed = rng.randi()
	for i in BODY_SPLATTERS:
		var dir := Vector2.from_angle(rng.randf() * TAU)
		_add_splatter(rng, BODY_CENTRE + dir * BODY_RADIUS * rng.randf_range(0.3, 1.0), dir)
	for i in FOOT_SPLATTERS:
		# Up and out from the floor, like a splash.
		var dir := Vector2.from_angle(rng.randf_range(-PI * 0.9, -PI * 0.1))
		_add_splatter(rng, Vector2(rng.randf_range(-40.0, 40.0), -6.0), dir)


func _add_splatter(rng: RandomNumberGenerator, start: Vector2, dir: Vector2) -> void:
	_splatters.append({
		"start": start, "dir": dir, "distance": rng.randf_range(50.0, 170.0),
		"radius": rng.randf_range(4.0, 12.0), "tail": rng.randf_range(20.0, 70.0),
		"red": rng.randf() < RED_SHARE})


func _process(delta: float) -> void:
	_time += delta
	if _time >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p := _time / LIFE
	var fly := 1.0 - (1.0 - p) * (1.0 - p)
	var alpha := 1.0 - p * p
	for s: Dictionary in _splatters:
		var dir: Vector2 = s.dir
		var head: Vector2 = s.start + dir * s.distance * fly
		var tint := accent if s.red else color
		InkBrush.drop(self, head, dir, s.tail * (0.4 + fly), s.radius * (1.0 - 0.5 * p), Color(tint, alpha))
	# Two swooshes wrapping round the body in opposite directions, drawn in fast.
	var drawn := minf(p * 4.0, 1.0)
	for k in 2:
		var points := PackedVector2Array()
		var start_angle := -0.4 + PI * k
		for i in SWOOSH_POINTS:
			var a := start_angle + (1.0 if k == 0 else -1.0) * 2.2 * float(i) / (SWOOSH_POINTS - 1)
			points.append(BODY_CENTRE + Vector2(cos(a), sin(a)) * SWOOSH_RADIUS * (0.85 + 0.15 * k))
		InkBrush.stroke(self, points, SWOOSH_WIDTH, Color(color, alpha * 0.9), drawn, 0.35, _seed + k)
	# A thin red flick alongside the first swoosh.
	var flick := PackedVector2Array()
	for i in SWOOSH_POINTS:
		var a := 0.1 + 1.6 * float(i) / (SWOOSH_POINTS - 1)
		flick.append(BODY_CENTRE + Vector2(cos(a), sin(a)) * SWOOSH_RADIUS * 1.12)
	InkBrush.stroke(self, flick, SWOOSH_WIDTH * 0.3, Color(accent, alpha * 0.85), drawn, 0.5, _seed + 7)
