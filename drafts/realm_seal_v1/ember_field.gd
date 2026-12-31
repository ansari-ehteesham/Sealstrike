extends Node2D
## DRAFT. Embers and burnt paper flakes thrown off the burning edge of the scroll while it
## burns away. The director feeds it how far the burn has got; stop() lets the last embers
## die out, then it removes itself. Uses Godot's own particle emitter, which draws them all
## at once (drawing each one from a script cost about 5 ms a frame).

## Roughly the same hole as ink_realm.gdshader (which also tears its edge with noise): an oval
## from the screen centre, 1.0 = touching the middle of each screen edge. Keep these two in
## step with the shader's BURN_START/BURN_END.
const BURN_START := -0.12
const BURN_END := 1.62
## Places along the burning edge the embers start from.
const EDGE_POINTS := 64
const EMBERS := 150
const FLAKES := 30
const LIFE := 1.1
const HOT := Color(1.0, 0.85, 0.45)
const COOL := Color(0.9, 0.3, 0.05)
const FLAKE := Color(0.12, 0.08, 0.06)
## The soft round glow every ember is drawn with, made here instead of a picture file.
const GLOW_SIZE := 24

## 0..1, the same value the shader's `clear` gets.
var clear: float = 0.0:
	set(value):
		clear = value
		_follow_edge()
var view_size: Vector2 = Vector2(1920.0, 1080.0)
var _embers: CPUParticles2D
var _flakes: CPUParticles2D
var _remove_in: float = -1.0


func _ready() -> void:
	_embers = _emitter(EMBERS)
	_embers.texture = _glow_texture()
	_embers.scale_amount_min = 0.25
	_embers.scale_amount_max = 0.7
	var ramp := Gradient.new()
	ramp.set_color(0, HOT)
	ramp.set_color(1, Color(COOL, 0.0))
	ramp.add_point(0.5, COOL)
	_embers.color_ramp = ramp
	_flakes = _emitter(FLAKES)
	# No texture: a plain square, scaled up and spinning like a curl of burnt paper.
	_flakes.scale_amount_min = 3.0
	_flakes.scale_amount_max = 7.0
	_flakes.angular_velocity_min = -360.0
	_flakes.angular_velocity_max = 360.0
	_flakes.angle_max = 360.0
	var dark := Gradient.new()
	dark.set_color(0, FLAKE)
	dark.set_color(1, Color(FLAKE, 0.0))
	_flakes.color_ramp = dark
	_follow_edge()


func stop() -> void:
	for emitter in [_embers, _flakes]:
		if is_instance_valid(emitter):
			emitter.emitting = false
	_remove_in = LIFE * 1.5


func _process(delta: float) -> void:
	if _remove_in >= 0.0:
		_remove_in -= delta
		if _remove_in < 0.0:
			queue_free()


func _emitter(amount: int) -> CPUParticles2D:
	var emitter := CPUParticles2D.new()
	emitter.amount = amount
	emitter.lifetime = LIFE
	emitter.lifetime_randomness = 0.5
	emitter.emission_shape = CPUParticles2D.EMISSION_SHAPE_DIRECTED_POINTS
	emitter.spread = 35.0
	emitter.initial_velocity_min = 20.0
	emitter.initial_velocity_max = 90.0
	# Rising on the heat.
	emitter.gravity = Vector2(0.0, -70.0)
	emitter.emitting = false
	add_child(emitter)
	return emitter


## The embers start along the edge of the burnt hole, flying outward.
func _follow_edge() -> void:
	if not is_instance_valid(_embers) or _remove_in >= 0.0:
		return
	var reach := lerpf(BURN_START, BURN_END, clear)
	var points := PackedVector2Array()
	var normals := PackedVector2Array()
	var screen := Rect2(Vector2.ZERO, view_size)
	for i in EDGE_POINTS:
		var out := Vector2.from_angle(TAU * i / EDGE_POINTS)
		var at := (Vector2(0.5, 0.5) + out * reach * 0.5) * view_size
		if reach > 0.0 and screen.has_point(at):
			points.append(at)
			normals.append(out)
	var burning := not points.is_empty() and clear < 1.0
	for emitter: CPUParticles2D in [_embers, _flakes]:
		if burning:
			emitter.emission_points = points
			emitter.emission_normals = normals
		emitter.emitting = burning


func _glow_texture() -> Texture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fade.add_point(0.25, Color(1.0, 1.0, 1.0, 0.9))
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = GLOW_SIZE
	texture.height = GLOW_SIZE
	return texture
