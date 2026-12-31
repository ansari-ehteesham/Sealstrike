class_name SealGust
extends SealEffect
## A ring of wind that bursts from the caster: shoves the opponent away and blows bolts out.

const GROW_TIME := 0.2
const FADE_TIME := 0.25
const BODY_HEIGHT := 230.0
const BLADES := 11
const PAINT_SWAY := 0.03
const PAINT_FLOW := Vector2(8.0, 0.0)
## The painted blades fly on this much further than the push itself while they fade.
const PAINT_DRIFT := 0.35

var _hit_done: bool = false
## One painted blade of wind to each side.
var _wings: Array[TextureRect] = []
var _blades: Array[Vector4] = []  # angle, radius share, length, width


func _ready() -> void:
	material = additive()
	for side in ([] if art.paintings.is_empty() else [1.0, -1.0]):
		var holder := Node2D.new()
		holder.scale.x = side
		var wing := painting(PAINT_SWAY, PAINT_FLOW)
		holder.add_child(wing)
		add_child(holder)
		_wings.append(wing)
	for i in BLADES:
		_blades.append(Vector4(TAU * i / BLADES + randf_range(-0.2, 0.2), randf_range(0.55, 1.0),
				randf_range(0.5, 1.1), randf_range(5.0, 15.0)))


func _physics_process(delta: float) -> void:
	_age += delta
	if _age <= GROW_TIME:
		var reach := art.radius * _grown()
		if not _hit_done:
			var way := 1 if target.position.x >= caster.position.x else -1
			_hit_done = strike_box(Rect2(position.x - reach, position.y - 60.0, reach * 2.0, 120.0), way)
		for node in get_tree().get_nodes_in_group(&"seal_bolts"):
			var bolt := node as SealBolt
			if bolt != null and bolt.caster != caster and absf(bolt.position.x - position.x) < reach + bolt.art.radius:
				bolt.burst()
	if _age > GROW_TIME + FADE_TIME:
		queue_free()


func _process(_delta: float) -> void:
	queue_redraw()
	var gone := clampf((_age - GROW_TIME) / FADE_TIME, 0.0, 1.0)
	for wing in _wings:
		flip(wing, _age)
		wing.scale = Vector2.ONE * (0.45 + 0.55 * _grown())
		(wing.get_parent() as Node2D).position.x = (wing.get_parent() as Node2D).scale.x * art.radius * (_grown() + gone * PAINT_DRIFT)
		wing.modulate.a = 1.0 - gone


func _grown() -> float:
	var t := clampf(_age / GROW_TIME, 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)


func _draw() -> void:
	var left := 1.0 - clampf((_age - GROW_TIME) / FADE_TIME, 0.0, 1.0)
	var size := art.radius * _grown()
	draw_circle(Vector2.ZERO, size * 0.9, Color(art.outer, 0.16 * left))
	draw_arc(Vector2.ZERO, size, 0.0, TAU, 48, Color(art.middle, 0.55 * left), 12.0 * left + 1.0)
	for blade in _blades:
		var turn := blade.x + _age * 9.0
		draw_arc(Vector2.ZERO, size * blade.y, turn, turn + blade.z, 14, Color(art.inner, 0.8 * left), blade.w * left + 1.0)
