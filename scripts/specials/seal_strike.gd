class_name SealStrike
extends SealEffect
## Marks the floor where the opponent stands, then a pillar of fire rises or lightning falls.
##   mark glows for art.delay seconds  ->  strike (hits once)  ->  fades

const PILLAR_SHADER := preload("res://shaders/seal_pillar.gdshader")
const PILLAR_HEIGHT := 760.0
## The strike can hit for this long, then takes this long to fade.
const STRIKE_TIME := 0.22
const FADE_TIME := 0.3
const FLOOR_SQUASH := 0.22
const BOLT_TOP := -1000.0
const BOLT_JOINTS := 11
const BOLT_REDRAW := 0.045
const PAINT_SWAY := {SealArt.Element.FIRE: 0.045, SealArt.Element.LIGHTNING: 0.0}
const PAINT_FLOW := Vector2(0.0, 7.0)
## A painted lightning bolt jumps to its mirror image this often (seconds).
const BOLT_FLIP := 0.07

signal struck

var _hit_done: bool = false
var _has_struck: bool = false
var _pillar: Control
var _painted: TextureRect
var _zigzags: Array[PackedVector2Array] = []
var _redraw_in: float = 0.0


func _ready() -> void:
	material = additive()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= art.delay and not _has_struck:
		_has_struck = true
		_begin_strike()
	if _has_struck and not _hit_done and _age < art.delay + STRIKE_TIME:
		var box := Rect2(position.x - art.radius, position.y - PILLAR_HEIGHT, art.radius * 2.0, PILLAR_HEIGHT)
		var way := 1 if target.position.x >= caster.position.x else -1
		_hit_done = strike_box(box, way)
	if _age > art.delay + STRIKE_TIME + FADE_TIME:
		queue_free()


## True while it is only a mark: the moment to step away.
func is_warning() -> bool:
	return not _has_struck


func _begin_strike() -> void:
	struck.emit()
	_painted = painting(PAINT_SWAY.get(art.element, 0.0), PAINT_FLOW)
	if _painted != null:
		add_child(_painted)
	if art.element == SealArt.Element.LIGHTNING:
		return
	_pillar = _painted if _painted != null else _drawn()
	if _painted == null:
		add_child(_pillar)
	var embers := specks(art.middle, 40, 0.7)
	embers.one_shot = true
	embers.explosiveness = 0.8
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(art.radius, 10)
	embers.direction = Vector2(0, -1)
	embers.spread = 25.0
	embers.initial_velocity_min = 300.0
	embers.initial_velocity_max = 900.0
	embers.gravity = Vector2(0, 500)
	add_child(embers)


## The pillar drawn by a shader, for arts without a painting.
func _drawn() -> ColorRect:
	var pillar := ColorRect.new()
	pillar.size = Vector2(art.radius * 3.2, PILLAR_HEIGHT)
	pillar.position = Vector2(-pillar.size.x * 0.5, -PILLAR_HEIGHT + 24.0)
	pillar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = PILLAR_SHADER
	look.set_shader_parameter(&"inner", art.inner)
	look.set_shader_parameter(&"middle", art.middle)
	look.set_shader_parameter(&"outer", art.outer)
	pillar.material = look
	return pillar


func _process(delta: float) -> void:
	var since := _age - art.delay
	if is_instance_valid(_pillar):
		var look := _pillar.material as ShaderMaterial
		look.set_shader_parameter(&"rise", clampf(since / 0.1, 0.0, 1.0))
		look.set_shader_parameter(&"fade", clampf((since - STRIKE_TIME) / FADE_TIME, 0.0, 1.0))
	if _painted != null:
		flip(_painted, maxf(since, 0.0))
	if _painted != null and art.element == SealArt.Element.LIGHTNING:
		_painted.flip_h = int(since / BOLT_FLIP) % 2 == 1
		_painted.modulate.a = 1.0 - clampf((since - STRIKE_TIME) / FADE_TIME, 0.0, 1.0)
	elif _has_struck and art.element == SealArt.Element.LIGHTNING:
		_redraw_in -= delta
		if _redraw_in <= 0.0:
			_redraw_in = BOLT_REDRAW
			_zigzags = [_zigzag(38.0), _zigzag(70.0), _zigzag(110.0)]
	queue_redraw()


func _draw() -> void:
	var charge := clampf(_age / art.delay, 0.0, 1.0)
	var left := 1.0 - clampf((_age - art.delay) / (STRIKE_TIME + FADE_TIME), 0.0, 1.0)
	# The mark: two rings lying on the floor, the inner one closing in like a countdown.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, FLOOR_SQUASH))
	draw_circle(Vector2.ZERO, art.radius, Color(art.outer, 0.35 * charge * left))
	draw_arc(Vector2.ZERO, art.radius, 0.0, TAU, 40, Color(art.middle, 0.9 * left), 9.0)
	draw_arc(Vector2.ZERO, art.radius * (2.0 - charge), 0.0, TAU, 40, Color(art.inner, charge * left), 5.0)
	draw_set_transform(Vector2.ZERO)
	if _has_struck and _painted == null and art.element == SealArt.Element.LIGHTNING:
		for i in _zigzags.size():
			var strength := left if i == 0 else left * 0.5
			var width := 1.0 if i == 0 else 0.4
			draw_polyline(_zigzags[i], Color(art.outer, 0.3 * strength), 58.0 * width)
			draw_polyline(_zigzags[i], Color(art.middle, 0.7 * strength), 24.0 * width)
			draw_polyline(_zigzags[i], Color(art.inner, strength), 9.0 * width)
		draw_circle(Vector2(0, -20), art.radius * 0.9 * left, Color(art.middle, 0.5 * left))


## A jagged path from the sky to the mark.
func _zigzag(spread: float) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in BOLT_JOINTS + 1:
		var share := float(i) / BOLT_JOINTS
		var sway := spread * (1.0 - share * 0.8)
		path.append(Vector2(randf_range(-sway, sway) if i < BOLT_JOINTS else 0.0, lerpf(BOLT_TOP, 0.0, share)))
	return path
