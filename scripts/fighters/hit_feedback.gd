class_name HitFeedback
extends Node
## Makes hits on the fighter it is attached to visible: a white flash, a shake and a pause
## of the animation during hit-stop, and a floating damage number (with the combo count).
## Only looks; the fighting rules live in Fighter.

const FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")
## Flash strength right at the hit; it fades out over FLASH_TIME seconds.
const FLASH_STRENGTH := 0.85
const FLASH_TIME := 0.15
## How far the sprite jitters sideways during hit-stop, in pixels.
const SHAKE_PIXELS := 6.0
## Damage number: start height above the feet, how far it rises, and how long it lasts.
const POPUP_HEIGHT := 480.0
const POPUP_RISE := 70.0
const POPUP_TIME := 0.7
const POPUP_FONT_SIZE := 44
const COMBO_FONT_SIZE := 30
const POPUP_COLOR := Color(1.0, 0.85, 0.35)
## Blocked hits show a cool-coloured "BLOCK" instead of a damage number.
const BLOCK_COLOR := Color(0.6, 0.85, 1.0)
const BLOCK_TEXT := "BLOCK"
## Counter hits (hitting someone in the middle of their own attack) get a hot-coloured label.
const COUNTER_COLOR := Color(1.0, 0.45, 0.25)
const COUNTER_TEXT := "COUNTER"
const OUTLINE_SIZE := 10

## 0 = normal colours, 1 = fully grey. The practice dummy uses this to look unlike a fighter.
@export_range(0.0, 1.0) var grey: float = 0.0
## Colour variant without new art: hue turns for the cloth and hair, and for the scarf.
@export_range(0.0, 1.0) var cloth_hue_shift: float = 0.0
@export_range(0.0, 1.0) var scarf_hue_shift: float = 0.0
@export_range(0.0, 3.0) var cloth_saturation: float = 1.0
@export_range(0.0, 3.0) var scarf_saturation: float = 1.0

## A full colour variant (replaces the four values above when set).
@export var palette: FighterPalette

var _fighter: Fighter
var _sprite: AnimatedSprite2D
var _material: ShaderMaterial
var _flash_tween: Tween
var _shake_side: float = 1.0
## The number still floating from the last hit; a new hit replaces it so they never overlap.
var _popup: Control


func _ready() -> void:
	_fighter = get_parent() as Fighter
	_sprite = _fighter.get_node("Sprite") as AnimatedSprite2D
	_material = ShaderMaterial.new()
	_material.shader = FLASH_SHADER
	_material.set_shader_parameter(&"grey", grey)
	_material.set_shader_parameter(&"cloth_hue_shift", cloth_hue_shift)
	_material.set_shader_parameter(&"scarf_hue_shift", scarf_hue_shift)
	_material.set_shader_parameter(&"cloth_saturation", cloth_saturation)
	_material.set_shader_parameter(&"scarf_saturation", scarf_saturation)
	_sprite.material = _material
	if palette != null:
		apply_palette(palette)
	_fighter.got_hit.connect(_on_got_hit)
	_fighter.freeze_changed.connect(_on_freeze_changed)
	_fighter.blocked.connect(_on_blocked)


## Another set of colours, e.g. for the second copy when both sides pick the same fighter.
func apply_palette(colours: FighterPalette) -> void:
	palette = colours
	if _material == null:
		return
	colours.apply_to(_material)


## Greys the fighter out (the practice dummy).
func set_grey(amount: float) -> void:
	grey = amount
	if _material != null:
		_material.set_shader_parameter(&"grey", amount)


## The stage's light on this fighter: a mood tint and a rim of light on the outline.
func set_light(tint: Color, rim: Color) -> void:
	_material.set_shader_parameter(&"light_tint", tint)
	_material.set_shader_parameter(&"rim_light", rim)


func _on_got_hit(attack: AttackData, combo: int) -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	_material.set_shader_parameter(&"flash", FLASH_STRENGTH)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, FLASH_STRENGTH, 0.0, FLASH_TIME)
	var lines: Array = []
	if _fighter.last_hit_counter:
		lines.append(_label(COUNTER_TEXT, COMBO_FONT_SIZE, COUNTER_COLOR))
	lines.append(_label(str(_fighter.last_damage), POPUP_FONT_SIZE, POPUP_COLOR))
	if combo > 1:
		lines.append(_label("%d HITS" % combo, COMBO_FONT_SIZE, POPUP_COLOR))
	_show_popup(lines)


func _on_blocked(_attack: AttackData) -> void:
	_show_popup([_label(BLOCK_TEXT, COMBO_FONT_SIZE, BLOCK_COLOR)])


func _set_flash(value: float) -> void:
	_material.set_shader_parameter(&"flash", value)


func _on_freeze_changed(frozen: bool) -> void:
	# The animation stops dead during hit-stop; the sprite jitters to sell the impact.
	_sprite.speed_scale = 0.0 if frozen else 1.0
	_shake_side = -_shake_side
	_sprite.position.x = SHAKE_PIXELS * _shake_side if frozen else 0.0


func _show_popup(lines: Array) -> void:
	if is_instance_valid(_popup):
		_popup.queue_free()
	var popup := VBoxContainer.new()
	_popup = popup
	popup.alignment = BoxContainer.ALIGNMENT_END
	for line: Label in lines:
		popup.add_child(line)
	# Added to the stage, not the fighter, so the text is never mirrored with a fighter
	# that faces left.
	_fighter.get_parent().add_child(popup)
	popup.size = popup.get_combined_minimum_size()
	popup.position = _fighter.position + Vector2(-popup.size.x * 0.5, -POPUP_HEIGHT - popup.size.y)
	var tween := popup.create_tween().set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - POPUP_RISE, POPUP_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 0.0, POPUP_TIME).set_delay(POPUP_TIME * 0.4)
	tween.chain().tween_callback(popup.queue_free)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_constant_override(&"outline_size", OUTLINE_SIZE)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	return label
