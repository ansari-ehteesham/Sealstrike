extends Node2D
## DRAFT. The overload: endless streams of light and tiny fragments pour into the opponent's
## head from every direction, with a soft glow where they meet. Follows the opponent;
## release() lets the last streams finish, then it removes itself.

const STREAMS := 46
const FRAGMENTS := 18
## Where the streams start, measured from the head.
const START_RADIUS := Vector2(260.0, 900.0)
const SPEED := Vector2(900.0, 1700.0)
const LENGTH := Vector2(70.0, 220.0)
const WIDTH := Vector2(1.2, 3.0)
const FRAGMENT_SIZE := Vector2(3.0, 9.0)
const GLOW_RADIUS := 60.0
const GROW_TIME := 0.3
const FADE_TIME := 0.3
const COLORS: Array[Color] = [Color(1.0, 1.0, 1.0), Color(0.75, 0.85, 1.0), Color(0.8, 0.7, 1.0)]

var target: Node2D
## The head, above the opponent's feet.
var head_offset: Vector2 = Vector2(0.0, -400.0)
var _time: float = 0.0
var _fade: float = -1.0
var _rng := RandomNumberGenerator.new()
## Each: direction toward the head, distance left, speed, length, width, colour, fragment.
var _bits: Array[Dictionary] = []


func _ready() -> void:
	_rng.randomize()
	for i in STREAMS + FRAGMENTS:
		_bits.append(_new_bit(i >= STREAMS, true))


func release() -> void:
	if _fade < 0.0:
		_fade = 0.0


func _new_bit(fragment: bool, anywhere: bool) -> Dictionary:
	var start := _rng.randf_range(START_RADIUS.x, START_RADIUS.y)
	return {
		"dir": Vector2.from_angle(_rng.randf() * TAU),
		"distance": _rng.randf_range(0.0, start) if anywhere else start,
		"speed": _rng.randf_range(SPEED.x, SPEED.y) * (0.6 if fragment else 1.0),
		"length": _rng.randf_range(LENGTH.x, LENGTH.y),
		"width": _rng.randf_range(FRAGMENT_SIZE.x, FRAGMENT_SIZE.y) if fragment else _rng.randf_range(WIDTH.x, WIDTH.y),
		"color": COLORS[_rng.randi() % COLORS.size()],
		"spin": _rng.randf() * TAU,
		"fragment": fragment}


func _process(delta: float) -> void:
	_time += delta
	if _fade >= 0.0:
		_fade += delta
		if _fade >= FADE_TIME:
			queue_free()
			return
	if is_instance_valid(target):
		position = target.position + head_offset
	for i in _bits.size():
		var bit := _bits[i]
		bit.distance -= bit.speed * delta
		bit.spin += delta * 5.0
		if bit.distance <= 0.0:
			_bits[i] = _new_bit(bit.fragment, false)
	queue_redraw()


func _draw() -> void:
	var alpha := smoothstep(0.0, GROW_TIME, _time) * (1.0 - (clampf(_fade / FADE_TIME, 0.0, 1.0) if _fade >= 0.0 else 0.0))
	if alpha <= 0.0:
		return
	draw_circle(Vector2.ZERO, GLOW_RADIUS * 1.6, Color(0.8, 0.85, 1.0, 0.12 * alpha))
	draw_circle(Vector2.ZERO, GLOW_RADIUS * 0.7, Color(1.0, 1.0, 1.0, 0.22 * alpha))
	for bit: Dictionary in _bits:
		var dir: Vector2 = bit.dir
		var distance: float = bit.distance
		var near: Vector2 = dir * distance
		var tint: Color = bit.color
		# Brighter as it gets close to the head.
		var strength := alpha * (0.4 + 0.6 * (1.0 - clampf(distance / START_RADIUS.y, 0.0, 1.0)))
		if bit.fragment:
			var spin: float = bit.spin
			var size: float = bit.width
			var side: Vector2 = Vector2.from_angle(spin) * size
			draw_colored_polygon(PackedVector2Array([near + side, near + side.orthogonal() * 0.6, near - side, near - side.orthogonal() * 0.6]),
					Color(tint, strength * 0.8))
		else:
			var length: float = bit.length
			var width: float = bit.width
			draw_line(near, near + dir * length, Color(tint, strength * 0.35), width * 2.5)
			draw_line(near, near + dir * length, Color(tint, strength), width)
