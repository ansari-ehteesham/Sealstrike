@tool
class_name FighterSprite
extends AnimatedSprite2D
## Plays a fighter's painted frames so that, in every move, the feet sit on this node's origin.

## For each move: where the point between the feet is inside its frames.
## Copied from the move's frames.json, written by tools/make_fighter_frames.py.
@export var feet_points: Dictionary[StringName, Vector2] = {}:
	set(value):
		feet_points = value
		_align()


func _ready() -> void:
	centered = false
	animation_changed.connect(_align)
	_align()


func _align() -> void:
	offset = -feet_points.get(animation, Vector2.ZERO)
