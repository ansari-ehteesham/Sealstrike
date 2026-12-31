extends Node2D
## DRAFT. Ink bursting off the opponent where a combo hit lands: sharp splatters sprayed in
## the direction of the hit, a short brush slash across the spot and a red fleck. Removes itself.

const InkBrush := preload("ink_brush.gd")

const LIFE := 0.4
const SPLATTERS := 14
## Most splatters fly in the hit's direction, inside this half-angle; a few spray back.
const SPREAD := 0.9
const BACK_SHARE := 0.2
const SLASH_LENGTH := 170.0
const SLASH_WIDTH := 26.0
const SLASH_POINTS := 14

## -1 or 1: which way the hit pushes.
var direction: int = 1
## Bigger for the finisher.
var scale_factor: float = 1.0
var color: Color = Color(0.05, 0.05, 0.07)
var accent: Color = Color(0.82, 0.13, 0.09)
var _time: float = 0.0
var _seed: int = 0
var _splatters: Array[Dictionary] = []
var _slash := PackedVector2Array()


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_seed = rng.randi()
	var forward := Vector2(direction, 0.0)
	for i in SPLATTERS:
		var back := rng.randf() < BACK_SHARE
		var dir := forward.rotated(rng.randf_range(-SPREAD, SPREAD)) * (-1.0 if back else 1.0)
		_splatters.append({"dir": dir, "distance": rng.randf_range(40.0, 160.0) * scale_factor,
				"radius": rng.randf_range(3.0, 10.0) * scale_factor, "tail": rng.randf_range(25.0, 80.0),
				"red": i == 0 or i == 1})
	# A short curved slash through the spot, rising in the direction of the hit.
	var tilt := Vector2(direction, -0.55).normalized()
	for i in SLASH_POINTS:
		var t := float(i) / (SLASH_POINTS - 1) - 0.5
		_slash.append(tilt * t * SLASH_LENGTH * scale_factor + Vector2(0.0, 30.0 * (t * t - 0.25)))


func _process(delta: float) -> void:
	_time += delta
	if _time >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p := _time / LIFE
	var fly := 1.0 - (1.0 - p) * (1.0 - p)
	var alpha := 1.0 - p * p
	InkBrush.stroke(self, _slash, SLASH_WIDTH * scale_factor, Color(color, alpha * 0.9), minf(p * 5.0, 1.0), 0.3, _seed)
	for s: Dictionary in _splatters:
		var dir: Vector2 = s.dir
		var tint := accent if s.red else color
		InkBrush.drop(self, dir * s.distance * fly, dir, s.tail * (0.3 + fly), s.radius * (1.0 - 0.4 * p), Color(tint, alpha))
