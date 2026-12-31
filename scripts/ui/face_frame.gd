class_name FaceFrame
extends Control
## A fighter's face in a cut-corner frame, wearing the same colours as in the fight.

const FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")
const BACK := Color(0.05, 0.06, 0.11, 0.92)
const EDGE_WIDTH := 4.0

var _picture: TextureRect
var _accent: Color = Color.WHITE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_picture()


func show_fighter(entry: FighterEntry, palette: FighterPalette, mirrored: bool, grey: float = 0.0) -> void:
	_make_picture()
	var atlas := AtlasTexture.new()
	atlas.atlas = entry.portrait
	atlas.region = entry.face
	_picture.texture = atlas
	_picture.flip_h = mirrored
	_accent = entry.accent
	var look := _picture.material as ShaderMaterial
	(palette if palette != null else FighterPalette.new()).apply_to(look)
	look.set_shader_parameter(&"grey", grey)
	queue_redraw()


func _make_picture() -> void:
	if _picture != null:
		return
	clip_contents = true
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.show_behind_parent = false
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(EDGE_WIDTH))
	var look := ShaderMaterial.new()
	look.shader = FLASH_SHADER
	_picture.material = look
	add_child(_picture)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	draw_rect(Rect2(Vector2.ZERO, size), Color(_accent, 0.25))
	draw_rect(Rect2(Vector2.ONE * EDGE_WIDTH * 0.5, size - Vector2.ONE * EDGE_WIDTH), _accent, false, EDGE_WIDTH)
