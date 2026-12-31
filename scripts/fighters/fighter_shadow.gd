class_name FighterShadow
extends Node2D
## A soft dark oval on the floor under the fighter. It stays on the floor during jumps and
## gets smaller and fainter the higher the fighter goes, which shows height at a glance.

## Half width and half height of the oval, in pixels.
const RADIUS := Vector2(95.0, 18.0)
## Three stacked ovals, from the widest and faintest to the smallest: a cheap soft edge.
const LAYERS: Array[Vector2] = [Vector2(1.0, 0.17), Vector2(0.78, 0.2), Vector2(0.52, 0.22)]
## At this height above the floor the shadow is at its smallest.
const FADE_HEIGHT := 400.0
const SMALLEST := 0.5
const POINTS := 24

var _outline := PackedVector2Array()


func _ready() -> void:
	for i in POINTS:
		_outline.append(Vector2.from_angle(TAU * i / POINTS) * RADIUS)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var fighter := get_parent() as Fighter
	var height := maxf(fighter.floor_y() - fighter.position.y, 0.0)
	var size := 1.0 - (1.0 - SMALLEST) * clampf(height / FADE_HEIGHT, 0.0, 1.0)
	draw_set_transform(Vector2(0.0, height), 0.0, Vector2.ONE * size)
	for layer in LAYERS:
		var points := PackedVector2Array()
		for p in _outline:
			points.append(p * layer.x)
		draw_colored_polygon(points, Color(0.0, 0.0, 0.0, layer.y * size))
