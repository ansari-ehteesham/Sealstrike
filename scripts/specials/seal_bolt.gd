class_name SealBolt
extends SealEffect
## A bolt of fire or water flying at chest height until it meets the opponent or a wall.

const SHADER := preload("res://shaders/seal_bolt.gdshader")
const LENGTH_SHARE := 3.4
const HEIGHT_SHARE := 2.3
const MAX_AGE := 3.0
const FADE_TIME := 0.18
const PAINT_SWAY := 0.035
const PAINT_FLOW := Vector2(9.0, 0.0)

var direction: int = 1
var _quad: Control
var _painted: TextureRect
var _trail: CPUParticles2D
var _left_wall: float = -INF
var _right_wall: float = INF
var _ending: bool = false


## walls: x = left, y = right edge of the stage picture.
func launch(at: Vector2, way: int, walls: Vector2) -> void:
	position = at
	direction = way
	_left_wall = walls.x
	_right_wall = walls.y


func _ready() -> void:
	add_to_group(&"seal_bolts")
	scale.x = direction
	_painted = painting(PAINT_SWAY, PAINT_FLOW)
	_quad = _painted if _painted != null else _drawn()
	add_child(_quad)
	_trail = specks(art.middle, 26, 0.5)
	_trail.local_coords = false
	_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = art.radius * 0.45
	_trail.direction = Vector2(-1, 0)
	_trail.initial_velocity_min = 40.0
	_trail.initial_velocity_max = 190.0
	_trail.gravity = Vector2(0, -130 if art.element == SealArt.Element.FIRE else 420)
	add_child(_trail)


## The bolt drawn by a shader, for arts without a painting.
func _drawn() -> ColorRect:
	var quad := ColorRect.new()
	quad.size = Vector2(art.radius * LENGTH_SHARE, art.radius * HEIGHT_SHARE)
	# The bright head sits on this node; the tail streams out behind.
	quad.position = Vector2(-quad.size.x * 0.72, -quad.size.y * 0.5)
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter(&"inner", art.inner)
	look.set_shader_parameter(&"middle", art.middle)
	look.set_shader_parameter(&"outer", art.outer)
	look.set_shader_parameter(&"wildness", 1.0 if art.element == SealArt.Element.FIRE else 0.45)
	quad.material = look
	return quad


func _process(_delta: float) -> void:
	if _painted != null:
		flip(_painted, _age)


func _physics_process(delta: float) -> void:
	if _ending:
		return
	_age += delta
	position.x += direction * art.speed * delta
	var half := art.radius * 0.6
	if strike_box(Rect2(position.x - half, position.y - half, half * 2.0, half * 2.0), direction):
		burst()
	elif position.x < _left_wall or position.x > _right_wall or _age > MAX_AGE:
		burst()


## Seconds until it reaches this fighter; INF when it flies the other way or belongs to them.
func time_to(fighter: Fighter) -> float:
	if _ending or fighter != target:
		return INF
	var gap := (fighter.position.x - position.x) * direction
	return gap / art.speed if gap > 0.0 else INF


## Ends in a splash of its element.
func burst() -> void:
	if _ending:
		return
	_ending = true
	_trail.emitting = false
	var splash := specks(art.middle, 34, 0.45)
	splash.one_shot = true
	splash.explosiveness = 0.95
	splash.spread = 180.0
	splash.initial_velocity_min = 120.0
	splash.initial_velocity_max = 520.0
	splash.gravity = Vector2(0, 600)
	add_child(splash)
	var fade := create_tween()
	fade.tween_property(_quad, "modulate:a", 0.0, FADE_TIME)
	fade.parallel().tween_property(_quad, "scale", Vector2(0.7, 1.7), FADE_TIME)
	fade.tween_interval(0.5)
	fade.tween_callback(queue_free)
