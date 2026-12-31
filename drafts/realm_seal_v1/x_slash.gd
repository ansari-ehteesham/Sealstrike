extends Node2D
## DRAFT. The finisher: two giant brush strokes slash across the opponent in an X, one after
## the other. Each lands heavy and lifts away into a dry, broken tail, with a red flick beside
## it and sharp splatters flung off. play() draws them, holds, then fades.

const InkBrush := preload("ink_brush.gd")

const LENGTH := 680.0
const THICK := 80.0
const POINTS := 32
## How much each stroke bows.
const BOW := 40.0
## The second stroke starts when the first is this far along.
const SECOND_DELAY := 0.35
const DROPS := 14
const RED_OFFSET := 50.0
const HOLD_SHARE := 0.4

## Sent when the second stroke is complete (the moment for the stamp).
signal crossed

var color: Color = Color(0.05, 0.05, 0.07)
var accent: Color = Color(0.82, 0.13, 0.09)
var progress: float = 0.0:
	set(value):
		progress = value
		queue_redraw()
var _strokes: Array[PackedVector2Array] = []
var _reds: Array[PackedVector2Array] = []
## Per stroke: drops as [where along 0..1, side offset, radius, tail].
var _drops: Array[Array] = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for top_dir: Vector2 in [Vector2(-1.0, -1.15), Vector2(1.0, -1.15)]:
		var top := top_dir.normalized() * LENGTH * 0.5
		var side := Vector2(-top.y, top.x).normalized()
		# Listed from the dry bottom end to the heavy top, where the slash lands first.
		var points := PackedVector2Array()
		var red := PackedVector2Array()
		for i in POINTS:
			var t := float(i) / (POINTS - 1)
			var point := (-top).lerp(top, t) + side * BOW * 4.0 * t * (1.0 - t)
			points.append(point)
			red.append(point + side * RED_OFFSET)
		_strokes.append(points)
		_reds.append(red)
		var drops := []
		for d in DROPS:
			drops.append(Vector4(rng.randf(), rng.randf_range(-1.6, 1.6) * THICK, rng.randf_range(4.0, 11.0), rng.randf_range(25.0, 70.0)))
		_drops.append(drops)


func play(time: float) -> void:
	var tween := create_tween()
	tween.tween_property(self, "progress", 1.0, time).set_ease(Tween.EASE_OUT)
	tween.tween_callback(crossed.emit)
	tween.tween_interval(time * HOLD_SHARE)
	tween.tween_property(self, "modulate:a", 0.0, time)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var amounts := [clampf(progress / (1.0 - SECOND_DELAY), 0.0, 1.0),
			clampf((progress - SECOND_DELAY) / (1.0 - SECOND_DELAY), 0.0, 1.0)]
	for k in 2:
		var amount: float = amounts[k]
		if amount <= 0.0:
			continue
		InkBrush.stroke(self, _strokes[k], THICK, color, amount, 0.3, 21 + k, true)
		InkBrush.stroke(self, _reds[k], THICK * 0.18, accent, amount * 0.8, 0.5, 31 + k, true)
		var points := _strokes[k]
		for drop: Vector4 in _drops[k]:
			# Drops appear where the stroke has passed (it runs from the top end down).
			if 1.0 - drop.x > amount:
				continue
			var at := points[int(drop.x * (POINTS - 1))]
			var out := Vector2(signf(drop.y) * 0.8, -0.6).normalized()
			InkBrush.drop(self, at + Vector2(drop.y, 0.0) + out * 20.0 * amount, out, drop.w, drop.z, color)
