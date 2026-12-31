class_name SealEffect
extends Node2D
## Base of everything a seal art leaves on the stage. It knows who cast it and who it is for.

const GLOW_Z := 9
const PAINT_SHADER := preload("res://shaders/seal_paint.gdshader")

var art: SealArt
var caster: Fighter
var target: Fighter
var _age: float = 0.0


func setup(new_art: SealArt, from: Fighter) -> void:
	art = new_art
	caster = from
	target = from.opponent
	z_index = GLOW_Z


## Hits the target if this box touches it. True when it did (also when it was blocked).
func strike_box(box: Rect2, direction: int) -> bool:
	if not is_instance_valid(target) or not target.is_hittable():
		return false
	var body := target.hurt_box()
	if not body.intersects(box):
		return false
	target.take_hit(art.hit, direction, body.intersection(box).get_center())
	return true


## The painted picture of this art, ready to be placed; null when it has none.
func painting(sway: float, flow: Vector2) -> TextureRect:
	if art.paintings.is_empty():
		return null
	var picture := TextureRect.new()
	picture.texture = art.paintings[0]
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = art.paintings[0].get_size() * (art.painting_height / art.paintings[0].get_height())
	picture.position = -picture.size * art.painting_anchor
	picture.pivot_offset = picture.size * art.painting_anchor
	var look := ShaderMaterial.new()
	look.shader = PAINT_SHADER
	look.set_shader_parameter(&"still_point", art.painting_anchor)
	look.set_shader_parameter(&"sway", sway)
	look.set_shader_parameter(&"flow", flow)
	picture.material = look
	return picture


## Shows the painting that belongs to this moment.
func flip(picture: TextureRect, seconds: float) -> void:
	picture.texture = art.paintings[int(seconds * art.paintings_per_second) % art.paintings.size()]


static func additive() -> CanvasItemMaterial:
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return glow


## A small cloud of glowing specks. Processed on the CPU: cheap on every graphics card.
static func specks(color: Color, amount: int, life: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = life
	p.material = additive()
	p.texture = _dot()
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.4
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	p.color_ramp = fade
	return p


static var _dot_texture: GradientTexture2D


static func _dot() -> Texture2D:
	if _dot_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color.WHITE)
		gradient.set_color(1, Color(1, 1, 1, 0))
		_dot_texture = GradientTexture2D.new()
		_dot_texture.gradient = gradient
		_dot_texture.fill = GradientTexture2D.FILL_RADIAL
		_dot_texture.fill_from = Vector2(0.5, 0.5)
		_dot_texture.fill_to = Vector2(1.0, 0.5)
		_dot_texture.width = 64
		_dot_texture.height = 64
	return _dot_texture
