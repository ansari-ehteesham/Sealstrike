extends Node2D
## DRAFT 1. One sweeping brush stroke that closes in a ring around both fighters: thick where
## the brush lands, thinning to a dry, broken tail where it lifts. progress 0 -> 1 draws it.

const SEGMENTS := 96
## The stroke starts at the top and goes round clockwise, ending a little past where it began.
const START_ANGLE := -PI * 0.5
const SWEEP := TAU * 1.04
const THICK := 34.0
const THIN := 6.0

var progress: float = 0.0:
	set(value):
		progress = value
		queue_redraw()
var radius: Vector2 = Vector2(600.0, 380.0)
var color: Color = Color(0.05, 0.05, 0.07)


func _draw() -> void:
	var count := int(SEGMENTS * clampf(progress, 0.0, 1.0))
	if count < 2:
		return
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in count + 1:
		var along := float(i) / SEGMENTS
		var angle := START_ANGLE + SWEEP * along
		var dir := Vector2(cos(angle), sin(angle))
		# Thick at the start, thinning out, with a slight wobble like a real brush.
		var width := lerpf(THICK, THIN, along * along) * (1.0 + 0.18 * sin(along * 37.0))
		var point := dir * radius
		inner.append(point - dir * width * 0.5)
		outer.append(point + dir * width * 0.5)
	for i in count:
		# The dry tail breaks up: skip some pieces near the end.
		var along := float(i) / SEGMENTS
		if along > 0.85 and int(i * 7.3) % 3 == 0:
			continue
		draw_colored_polygon(PackedVector2Array([inner[i], outer[i], outer[i + 1], inner[i + 1]]), color)
