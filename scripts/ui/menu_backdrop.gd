class_name MenuBackdrop
extends Control
## The moving picture behind the menus: ink smoke in two colours, a big painted fighter on
## each side, and embers drifting up.

const SHADER := preload("res://shaders/menu_backdrop.gdshader")
const FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")
const SLIDE := 260.0
const SLIDE_TIME := 0.45
const SWAY := 7.0
## Portraits stand this tall, as a share of the screen height.
const FIGURE_SHARE := 1.02
## Darker towards the bottom so the feet melt into the smoke.
const SHADE := Color(0.02, 0.018, 0.035, 0.92)

var _smoke: ColorRect
var _figures: Array[TextureRect] = []
var _entries: Array = [null, null]
var _slide: Array[float] = [1.0, 1.0]
var _tweens: Array = [null, null]
var _time: float = 0.0
## How far in from the edge the figures stand (share of the width).
var inset: float = 0.02
## Where their heads start (share of the height).
var top: float = 0.06


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_smoke = ColorRect.new()
	_smoke.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_smoke.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = SHADER
	_smoke.material = look
	add_child(_smoke)
	for side in 2:
		var figure := TextureRect.new()
		figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figure.flip_h = side == 1
		var paint := ShaderMaterial.new()
		paint.shader = FLASH_SHADER
		figure.material = paint
		figure.hide()
		add_child(figure)
		_figures.append(figure)
	var embers := SealEffect.specks(Color(1.0, 0.62, 0.25, 0.8), 46, 6.0)
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(1100, 20)
	embers.position = Vector2(960, 1100)
	embers.direction = Vector2(0.15, -1)
	embers.gravity = Vector2.ZERO
	embers.initial_velocity_min = 90.0
	embers.initial_velocity_max = 240.0
	embers.scale_amount_min = 0.05
	embers.scale_amount_max = 0.17
	embers.preprocess = 5.0
	add_child(embers)
	var fade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(SHADE, 0.0))
	gradient.set_color(1, SHADE)
	gradient.set_offset(0, 0.45)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	fade.texture = texture
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	set_colors(Color(0.5, 0.09, 0.06), Color(0.05, 0.17, 0.33))


func set_colors(left: Color, right: Color, split: float = 0.5) -> void:
	var look := _smoke.material as ShaderMaterial
	look.set_shader_parameter(&"left_color", left)
	look.set_shader_parameter(&"right_color", right)
	look.set_shader_parameter(&"split", split)


## Puts a fighter on a side (0 left, 1 right); null takes it away. Slides in when it changes.
## picture: something else than the portrait, such as the winning pose.
func show_figure(side: int, entry: FighterEntry, palette: FighterPalette = null, grey: float = 0.0,
		picture: Texture2D = null) -> void:
	var figure := _figures[side]
	figure.visible = entry != null
	if entry == null:
		_entries[side] = null
		return
	figure.texture = picture if picture != null else entry.portrait
	var paint := figure.material as ShaderMaterial
	(palette if palette != null else FighterPalette.new()).apply_to(paint)
	paint.set_shader_parameter(&"grey", grey)
	if _entries[side] != entry:
		_entries[side] = entry
		replay(side)


func replay(side: int) -> void:
	if _tweens[side] != null:
		(_tweens[side] as Tween).kill()
	_slide[side] = 1.0
	var tween := create_tween()
	_tweens[side] = tween
	tween.tween_method(func(v: float) -> void: _slide[side] = v, 1.0, 0.0, SLIDE_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func dim(side: int, dark: bool) -> void:
	_figures[side].modulate = Color(0.32, 0.32, 0.4) if dark else Color.WHITE


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	(_smoke.material as ShaderMaterial).set_shader_parameter(&"aspect", size.x / maxf(size.y, 1.0))
	for side in 2:
		var figure := _figures[side]
		var height := size.y * FIGURE_SHARE
		var width := height * 0.66
		var way := -1.0 if side == 0 else 1.0
		var edge := size.x * inset if side == 0 else size.x * (1.0 - inset) - width
		figure.size = Vector2(width, height)
		figure.position = Vector2(edge + way * SLIDE * _slide[side], size.y * top + sin(_time * 1.3 + side * 2.0) * SWAY)
		figure.self_modulate.a = 1.0 - _slide[side]
