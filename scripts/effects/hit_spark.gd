class_name HitSpark
extends Node2D
## A short burst drawn in code where a hit lands (no picture needed), then it removes itself.
##   HIT   - white-gold flash, a ring and streaks flying mostly the way the hit travels
##   BLOCK - pale-blue half ring like a shield facing the attacker, and a few small streaks
##   DUST  - soft grey-brown puffs rolling along the floor (a body slamming down)

enum Kind { HIT, BLOCK, DUST }

const LIFETIME := {Kind.HIT: 0.22, Kind.BLOCK: 0.2, Kind.DUST: 0.5}
const HIT_CORE := Color(1.0, 0.97, 0.85)
const HIT_GLOW := Color(1.0, 0.72, 0.25)
const BLOCK_COLOR := Color(0.6, 0.85, 1.0)
const DUST_COLOR := Color(0.62, 0.58, 0.55, 0.55)
## Sizes in stage pixels at spark_size 1.
const CORE_RADIUS := 26.0
const RING_RADIUS := 70.0
const STREAK_LENGTH := 95.0
const STREAK_WIDTH := 7.0
## Streaks: a few long ones in the hit direction (within this cone) and short ones all round.
const LONG_STREAKS := 4
const SHORT_STREAKS := 7
const FORWARD_CONE := 0.6
const DUST_PUFFS := 6
const DUST_RADIUS := 34.0
const DUST_SPREAD := 130.0

var kind: Kind = Kind.HIT
var size: float = 1.0
## 1 = the hit travels to the right, -1 = to the left.
var direction: int = 1

var _age: float = 0.0
var _rays: Array[Vector3] = []  # x = angle, y = length share, z = width share


## Creates a spark of this kind at a point on the stage.
static func spawn(parent: Node, at: Vector2, spark_kind: Kind, spark_size: float, dir: int) -> HitSpark:
	var spark := HitSpark.new()
	spark.kind = spark_kind
	spark.size = spark_size
	spark.direction = dir
	spark.global_position = at
	parent.add_child(spark)
	return spark


func _ready() -> void:
	# Drawn on top of the fighters. Light adds up instead of covering, like a real flash.
	z_index = 10
	if kind != Kind.DUST:
		var glow := CanvasItemMaterial.new()
		glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = glow
	var forward := 0.0 if direction > 0 else PI
	var long_count := LONG_STREAKS if kind == Kind.HIT else 0
	for i in long_count:
		_rays.append(Vector3(forward + randf_range(-FORWARD_CONE, FORWARD_CONE), randf_range(0.8, 1.2), 1.0))
	var short_count := SHORT_STREAKS if kind == Kind.HIT else SHORT_STREAKS / 2
	for i in short_count:
		_rays.append(Vector3(randf() * TAU, randf_range(0.3, 0.55), 0.6))


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME[kind]:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / LIFETIME[kind], 0.0, 1.0)
	var out := 1.0 - (1.0 - t) * (1.0 - t) * (1.0 - t)  # fast start, slow finish
	match kind:
		Kind.HIT:
			_draw_rays(HIT_GLOW, t, out)
			draw_arc(Vector2.ZERO, RING_RADIUS * size * (0.3 + 0.7 * out), 0.0, TAU, 32,
					Color(HIT_GLOW, 1.0 - t), 4.0 * size * (1.0 - t))
			draw_circle(Vector2.ZERO, CORE_RADIUS * size * (1.0 - t), Color(HIT_CORE, 1.0 - t * 0.5))
		Kind.BLOCK:
			_draw_rays(BLOCK_COLOR, t, out)
			# The open side of the half ring faces away from the attacker.
			var facing_attacker := PI if direction > 0 else 0.0
			draw_arc(Vector2.ZERO, RING_RADIUS * size * (0.5 + 0.5 * out), facing_attacker - PI * 0.5,
					facing_attacker + PI * 0.5, 24, Color(BLOCK_COLOR, 1.0 - t), 9.0 * size * (1.0 - t * 0.6))
			draw_circle(Vector2.ZERO, CORE_RADIUS * 0.6 * size * (1.0 - t), Color(BLOCK_COLOR, 1.0 - t))
		Kind.DUST:
			for i in DUST_PUFFS:
				var side := -1.0 if i % 2 == 0 else 1.0
				var reach := DUST_SPREAD * size * out * (0.4 + 0.6 * float(i / 2) / float(DUST_PUFFS / 2))
				var centre := Vector2(side * reach, -DUST_RADIUS * size * out * 0.5)
				draw_circle(centre, DUST_RADIUS * size * (0.5 + 0.7 * out), Color(DUST_COLOR, DUST_COLOR.a * (1.0 - t)))


func _draw_rays(color: Color, t: float, out: float) -> void:
	for ray in _rays:
		var dir := Vector2.from_angle(ray.x)
		var far := STREAK_LENGTH * size * ray.y * (0.35 + 0.65 * out)
		var near := far * (0.25 + 0.6 * t)
		draw_line(dir * near, dir * far, Color(color, 1.0 - t), STREAK_WIDTH * size * ray.z * (1.0 - t) + 1.0)
