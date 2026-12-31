extends Node2D
## DRAFT. The sweeping brush stroke left along the path of an ink-step at chest height: dry
## and broken where the caster left, heavy where it arrives, with a red flick beside it and
## drops flung off. It chases the caster in, holds, then fades. Removes itself.

const InkBrush := preload("ink_brush.gd")

const LIFE := 0.45
const DRAW_TIME := 0.09
const WIDTH := 38.0
const POINTS := 28
const HEIGHT := 250.0
## A step behind the opponent curves high over them; a step in front bows a little.
const ARC_HEIGHT := 170.0
const BOW_HEIGHT := 40.0
const RED_OFFSET := 26.0
const DROPS := 10

var from: Vector2
var to: Vector2
var arc: bool = false
var color: Color = Color(0.05, 0.05, 0.07)
var accent: Color = Color(0.82, 0.13, 0.09)
var _time: float = 0.0
var _seed: int = 0
var _path := PackedVector2Array()
var _red := PackedVector2Array()
var _drops: Array[Dictionary] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_seed = rng.randi()
	var lift := ARC_HEIGHT if arc else BOW_HEIGHT
	for i in POINTS:
		var t := float(i) / (POINTS - 1)
		_path.append(from.lerp(to, t) + Vector2(0.0, -HEIGHT - 4.0 * t * (1.0 - t) * lift))
	for i in POINTS:
		var ahead := _path[mini(i + 1, POINTS - 1)] - _path[maxi(i - 1, 0)]
		_red.append(_path[i] + Vector2(-ahead.y, ahead.x).normalized() * RED_OFFSET)
	for i in DROPS:
		var at := rng.randi_range(POINTS / 4, POINTS - 2)
		var ahead := _path[at + 1] - _path[at - 1]
		var out := Vector2(-ahead.y, ahead.x).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
		_drops.append({"at": at, "dir": (out + ahead.normalized() * 0.6).normalized(),
				"distance": rng.randf_range(20.0, 80.0), "radius": rng.randf_range(3.0, 8.0)})


func _process(delta: float) -> void:
	_time += delta
	if _time >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var drawn := minf(_time / DRAW_TIME, 1.0)
	var alpha := 1.0 - smoothstep(DRAW_TIME, LIFE, _time)
	InkBrush.stroke(self, _path, WIDTH, Color(color, alpha), drawn, 0.35, _seed)
	InkBrush.stroke(self, _red, WIDTH * 0.25, Color(accent, alpha * 0.9), drawn * 0.85, 0.6, _seed + 1)
	var fly := smoothstep(0.0, LIFE, _time)
	for d: Dictionary in _drops:
		var at: int = d.at
		if float(at) / POINTS > drawn:
			continue
		var dir: Vector2 = d.dir
		InkBrush.drop(self, _path[at] + dir * d.distance * fly, dir, 12.0 + 30.0 * fly, d.radius, Color(color, alpha))
