@tool
class_name Stage
extends Node2D
## Draws the stage picture described by a StageData resource.

## The stage is always this big; the camera scales it to fit the window.
const VIEW_SIZE := Vector2(1920.0, 1080.0)
const GUIDES_KEY := KEY_G
const ATMOSPHERE_KEY := KEY_F4
const VIDEO_MASK_SHADER := preload("res://shaders/video_mask.gdshader")
const WATER_SHADER := preload("res://shaders/falling_water.gdshader")

@export var data: StageData:
	set(value):
		if data != null and data.changed.is_connected(_redraw_all):
			data.changed.disconnect(_redraw_all)
		data = value
		if data != null:
			data.changed.connect(_redraw_all)
		_redraw_all()

@onready var _guides: StageGuides = $Guides
var _loop: VideoStreamPlayer
var _water: TextureRect


func _ready() -> void:
	# Guide lines are always useful in the editor, but would spoil the view in the game.
	_guides.visible = Engine.is_editor_hint()
	if not Engine.is_editor_hint() and data != null:
		if data.ambience != null:
			var ambience := AudioStreamPlayer.new()
			ambience.stream = data.ambience
			ambience.volume_db = data.ambience_volume_db
			ambience.bus = &"Ambience"
			ambience.autoplay = true
			add_child(ambience)
		_add_background_loop()
		_add_falling_water()
		for effect in data.atmosphere:
			if effect != null:
				var layer := AtmosphereLayer.new()
				layer.effect = effect
				add_child(layer)


## The moving parts of the picture, drawn right over the painting and under everything else.
func _add_background_loop() -> void:
	if data.background_loop == null or data.background_loop_mask == null:
		return
	_loop = VideoStreamPlayer.new()
	_loop.stream = data.background_loop
	_loop.expand = true
	_loop.size = VIEW_SIZE
	_loop.loop = true
	_loop.autoplay = true
	_loop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loop.self_modulate = data.background_tint
	var material := ShaderMaterial.new()
	material.shader = VIDEO_MASK_SHADER
	material.set_shader_parameter(&"mask", data.background_loop_mask)
	_loop.material = material
	add_child(_loop)
	move_child(_loop, 0)


## The painting once more, but only its water, and flowing.
func _add_falling_water() -> void:
	if data.water_mask == null:
		return
	_water = TextureRect.new()
	_water.texture = data.background
	_water.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_water.size = VIEW_SIZE
	_water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water.self_modulate = data.background_tint
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.set_shader_parameter(&"mask", data.water_mask)
	_water.material = material
	add_child(_water)
	move_child(_water, 0)


func _process(_delta: float) -> void:
	if _water != null:
		_water.visible = GameSettings.atmosphere
	# Follows the stage-effects switch (F4 and the options); a hidden video is also paused so
	# it costs nothing.
	if _loop != null and _loop.visible != GameSettings.atmosphere:
		_loop.visible = GameSettings.atmosphere
		_loop.paused = not GameSettings.atmosphere


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == GUIDES_KEY:
		_guides.visible = not _guides.visible
	elif key.physical_keycode == ATMOSPHERE_KEY:
		GameSettings.atmosphere = not GameSettings.atmosphere


func _draw() -> void:
	if data == null or data.background == null:
		return
	draw_texture_rect(data.background, Rect2(Vector2.ZERO, VIEW_SIZE), false, data.background_tint)


func _redraw_all() -> void:
	queue_redraw()
	for child: Node in get_children():
		var item := child as CanvasItem
		if item != null:
			item.queue_redraw()
