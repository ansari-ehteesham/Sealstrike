class_name AtmosphereLayer
extends Node2D
## Draws one StageAtmosphere effect: a few dozen shapes moved by simple maths every frame.
## No particle nodes and no textures, so it costs next to nothing on Intel graphics.

const MIST_POINTS := 20
const PETAL_SPIN := 2.5

var effect: StageAtmosphere

var _rng := RandomNumberGenerator.new()
var _pos := PackedVector2Array()
var _size := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _speed := PackedFloat32Array()
var _time: float = 0.0
var _unit_circle := PackedVector2Array()


func _ready() -> void:
	if effect.glow:
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = additive
	# Behind layers rely on order: the stage adds them before the fighters, so they are drawn
	# after the picture and before the fighters. In-front layers sit above the fighters but
	# below hit sparks (z 10).
	z_index = 5 if effect.in_front else 0
	_rng.seed = hash(effect.resource_path) + effect.kind
	for i in MIST_POINTS:
		_unit_circle.append(Vector2.from_angle(TAU * i / MIST_POINTS))
	for i in effect.count:
		_pos.append(Vector2(_rng.randf_range(effect.area.position.x, effect.area.end.x),
				_rng.randf_range(effect.area.position.y, effect.area.end.y)))
		_size.append(_rng.randf_range(effect.size_range.x, effect.size_range.y))
		_phase.append(_rng.randf() * TAU)
		_speed.append(effect.speed * _rng.randf_range(0.6, 1.4))


func _process(delta: float) -> void:
	visible = GameSettings.atmosphere and effect.enabled
	if not visible:
		return
	_time += delta
	var area := effect.area
	for i in _pos.size():
		var p := _pos[i]
		match effect.kind:
			StageAtmosphere.Kind.EMBERS:
				p += Vector2(sin(_time * 1.3 + _phase[i]) * 25.0, -_speed[i]) * delta
			StageAtmosphere.Kind.PETALS:
				p += Vector2(_speed[i] * 0.6 + sin(_time * 1.1 + _phase[i]) * 40.0, _speed[i]) * delta
			StageAtmosphere.Kind.MIST:
				p.x += _speed[i] * delta
			StageAtmosphere.Kind.MOTES:
				p += Vector2(sin(_time * 0.4 + _phase[i]), cos(_time * 0.5 + _phase[i] * 1.7)) * _speed[i] * delta
		# Wrap round the area so the number of shapes never changes.
		p.x = area.position.x + fposmod(p.x - area.position.x, area.size.x)
		p.y = area.position.y + fposmod(p.y - area.position.y, area.size.y)
		_pos[i] = p
	queue_redraw()


func _draw() -> void:
	for i in _pos.size():
		match effect.kind:
			StageAtmosphere.Kind.EMBERS:
				_draw_glow(_pos[i], _size[i], 0.55 + 0.45 * sin(_time * 9.0 + _phase[i] * 5.0))
			StageAtmosphere.Kind.MOTES:
				_draw_glow(_pos[i], _size[i], 0.5 + 0.5 * sin(_time * 1.5 + _phase[i]))
			StageAtmosphere.Kind.PETALS:
				_draw_petal(i)
			StageAtmosphere.Kind.MIST:
				_draw_mist(i)


## A bright core with a faint halo; with additive blending it reads as light.
func _draw_glow(at: Vector2, radius: float, brightness: float) -> void:
	var c := effect.color
	draw_circle(at, radius * 2.6, Color(c.r, c.g, c.b, c.a * 0.15 * brightness))
	draw_circle(at, radius, Color(c.r, c.g, c.b, c.a * brightness))


## A small ellipse that turns, so it looks like a petal tumbling.
func _draw_petal(i: int) -> void:
	var turn := _time * PETAL_SPIN + _phase[i]
	var flat := 0.35 + 0.65 * absf(sin(turn * 0.7))
	draw_set_transform(_pos[i], turn, Vector2(1.0, flat))
	draw_circle(Vector2.ZERO, _size[i], effect.color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A wide, flat, very faint patch, in three stacked layers for a soft edge.
func _draw_mist(i: int) -> void:
	var c := effect.color
	var breathe := 0.75 + 0.25 * sin(_time * 0.3 + _phase[i])
	for layer: Vector2 in [Vector2(1.0, 0.35), Vector2(0.7, 0.35), Vector2(0.4, 0.3)]:
		var points := PackedVector2Array()
		for p in _unit_circle:
			points.append(_pos[i] + p * Vector2(_size[i], _size[i] * 0.22) * layer.x)
		draw_colored_polygon(points, Color(c.r, c.g, c.b, c.a * layer.y * breathe))
