class_name UltimateBanner
extends Control
## The cut-in when an ultimate starts: a slanted band shoots across the screen with the
## caster's face and the name of the move, holds for a moment, and is gone.

const BAND_HEIGHT := 330.0
const LEAN := 90.0
const IN_TIME := 0.16
const HOLD_TIME := 0.62
const OUT_TIME := 0.16
const LINES := 26
const TITLE_SIZE := 118
## The close-up is drawn this many band heights tall, so the eyes sit in the middle of the band.
const CLOSEUP_ZOOM := 1.75
## Where the eyes are in the close-up picture (share of its height).
const EYE_LINE := 0.45
const PUSH_SPEED := 34.0
const CLOSEUP_INSET := 60.0

const FLASH_SHADER := preload("res://shaders/hit_flash.gdshader")

var _picture: Texture2D
var _is_closeup: bool = false
## Draws the face with its own material, so it can wear the second colours.
var _face: Control
var _title: String = ""
var _accent: Color = Color.WHITE
var _from_left: bool = true
var _open: float = 0.0
var _time: float = 0.0
var _tween: Tween
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face = Control.new()
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.show_behind_parent = false
	var look := ShaderMaterial.new()
	look.shader = FLASH_SHADER
	_face.material = look
	_face.draw.connect(_draw_face)
	add_child(_face)
	hide()


func play(entry: FighterEntry, palette: FighterPalette, title: String, from_left: bool) -> void:
	(palette if palette != null else FighterPalette.new()).apply_to(_face.material as ShaderMaterial)
	_picture = entry.closeup if entry.closeup != null else entry.portrait
	_is_closeup = entry.closeup != null
	_title = title.to_upper()
	_accent = entry.accent
	_from_left = from_left
	_time = 0.0
	_open = 0.0
	show()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_open", 1.0, IN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD_TIME)
	_tween.tween_property(self, "_open", 0.0, OUT_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(hide)


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()
		_face.queue_redraw()


func _draw() -> void:
	var middle := size.y * 0.46
	var half := BAND_HEIGHT * 0.5 * _open
	var dark := _accent.darkened(0.82)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45 * _open))
	draw_colored_polygon(_band(middle, half + 10.0), _accent)
	draw_colored_polygon(_band(middle, half), Color(dark, 0.97))
	# Speed lines racing along the band.
	_rng.seed = 11
	for i in LINES:
		var y := middle + _rng.randf_range(-1.0, 1.0) * half * 0.94
		var speed := _rng.randf_range(2200.0, 4600.0)
		var length := _rng.randf_range(140.0, 560.0)
		var x := fposmod(_rng.randf() * size.x + _time * speed, size.x + length) - length
		if not _from_left:
			x = size.x - x - length
		draw_line(Vector2(x, y), Vector2(x + length, y), Color(_accent, _rng.randf_range(0.12, 0.5)), _rng.randf_range(2.0, 6.0))
	if _open < 0.35:
		return
	var font := get_theme_font(&"font", &"TitleLabel")
	var slide := (1.0 - _open) * 300.0 + _time * 26.0
	var box := size.x * 0.56
	# Long names get smaller letters instead of losing their last one.
	var wide := font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TITLE_SIZE).x
	var letters := int(TITLE_SIZE * minf(1.0, box * 0.94 / wide))
	var left := size.x * 0.4 - slide if _from_left else size.x * 0.04 + slide
	var at := Vector2(left, middle + 38.0)
	draw_string_outline(font, at, _title, HORIZONTAL_ALIGNMENT_CENTER, box, letters, 26, Color(0, 0, 0, _open))
	draw_string(font, at, _title, HORIZONTAL_ALIGNMENT_CENTER, box, letters, Color(1.0, 0.96, 0.86, _open))


## The upper body, cut off by the band's edges.
func _draw_face() -> void:
	if _picture == null or _open < 0.35:
		return
	var middle := size.y * 0.46
	var half := BAND_HEIGHT * 0.5 * _open
	var picture := _picture.get_size()
	if _is_closeup:
		_draw_closeup(middle, half, picture)
		return
	var zoom := 1.35
	var shown := Vector2(picture.x, half * 2.0 / zoom)
	var part := Rect2(Vector2(0.0, 20.0 + (1.0 - _open) * 60.0), shown)
	var width := picture.x * zoom
	var push := _time * PUSH_SPEED
	if _from_left:
		_face.draw_texture_rect_region(_picture, Rect2(-40.0 + push, middle - half, width, half * 2.0), part)
	else:
		# A negative width mirrors the picture.
		_face.draw_texture_rect_region(_picture, Rect2(size.x + 40.0 - push - width, middle - half, -width, half * 2.0), part)


## The big painted face: the part of the picture round the eyes, as high as the band is open.
func _draw_closeup(middle: float, half: float, picture: Vector2) -> void:
	var zoom := BAND_HEIGHT * CLOSEUP_ZOOM / picture.y
	var tall := half * 2.0 / zoom
	var part := Rect2(0.0, clampf(picture.y * EYE_LINE - tall * 0.5, 0.0, picture.y - tall), picture.x, tall)
	var width := picture.x * zoom
	# Starts a little outside the screen, so its cut left edge never shows.
	var push := _time * PUSH_SPEED - CLOSEUP_INSET
	if _from_left:
		_face.draw_texture_rect_region(_picture, Rect2(push, middle - half, width, half * 2.0), part)
	else:
		_face.draw_texture_rect_region(_picture, Rect2(size.x - push - width, middle - half, -width, half * 2.0), part)


func _band(middle: float, half: float) -> PackedVector2Array:
	var lean := LEAN * 0.5 * (1.0 if _from_left else -1.0)
	return PackedVector2Array([Vector2(0, middle - half + lean), Vector2(size.x, middle - half - lean),
			Vector2(size.x, middle + half - lean), Vector2(0, middle + half + lean)])
