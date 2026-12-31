class_name GameScreen
extends SubViewportContainer
## Draws the whole game into its own picture and shows that on the screen. On a very sharp
## screen (3200x2000, 4K) the picture is smaller and smoothly enlarged: a laptop graphics chip
## cannot fill that many pixels every frame, and the art is painted for 1920x1080 anyway.
## Options > Full resolution turns that off.

## The most pixels per game unit that are drawn (a 1920 unit wide view becomes 2400 pixels).
const LIGHT_SCALE := 1.25

@onready var _view: SubViewport = $View


func _ready() -> void:
	# Keys and clicks must also reach a paused game (its menus); the game itself still pauses.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view.get_child(0).process_mode = Node.PROCESS_MODE_PAUSABLE
	get_viewport().size_changed.connect(_fit)
	_fit()


func _process(_delta: float) -> void:
	# The option can change at any moment; _fit does nothing when all is as it should be.
	_fit()


func _fit() -> void:
	var window := get_window()
	var units := window.get_visible_rect().size
	if units.x <= 0.0 or units.y <= 0.0:
		return
	var pixels_per_unit := window.size.x / units.x
	if not GameSettings.full_resolution:
		pixels_per_unit = minf(pixels_per_unit, LIGHT_SCALE)
	var pixels := Vector2i((units * pixels_per_unit).round())
	if _view.size == pixels and _view.size_2d_override == Vector2i(units):
		return
	_view.size = pixels
	_view.size_2d_override = Vector2i(units)
	size = Vector2(pixels)
	scale = units / Vector2(pixels)
