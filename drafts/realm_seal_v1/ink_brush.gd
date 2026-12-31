extends RefCounted
## DRAFT. Shared brush shapes for the Realm Seal ink effects, like ink flicked off a brush:
## sharp teardrop splatters and tapered strokes with a dry, broken tail.
## Strokes are built from plain triangles, so they can never fail to draw.

const DROP_ARC_POINTS := 8
## Hair-thin lines at the dry end of a stroke.
const STRANDS := 5
const STRAND_WIDTH := Vector2(1.5, 4.0)
const MIN_HALF_WIDTH := 1.0


## A teardrop: round head at `head`, its sharp tail `length` back along -dir.
static func drop(canvas: CanvasItem, head: Vector2, dir: Vector2, length: float, radius: float, color: Color) -> void:
	if radius < 0.5 or color.a <= 0.0 or dir.length_squared() < 0.000001:
		return
	var d := dir.normalized()
	var side := Vector2(-d.y, d.x)
	var points := PackedVector2Array()
	points.append(head - d * maxf(length, radius * 1.2))
	for i in DROP_ARC_POINTS + 1:
		var a := PI * float(i) / DROP_ARC_POINTS
		points.append(head + side * cos(a) * radius + d * sin(a) * radius)
	canvas.draw_colored_polygon(points, color)


## A brush stroke along `points` (from its dry tail to its heavy head), drawn up to `amount`
## (0..1) of its length. The first `dry_share` breaks up into thin strands with gaps.
## from_head = it appears from the heavy end first (a slash that lands, then lifts away).
static func stroke(canvas: CanvasItem, points: PackedVector2Array, width: float, color: Color,
		amount: float = 1.0, dry_share: float = 0.3, seed: int = 0, from_head: bool = false) -> void:
	var count := points.size()
	if count < 2 or color.a <= 0.0 or amount <= 0.0:
		return
	var shown := clampi(int(ceil((count - 1) * amount)), 1, count - 1)
	var lo := count - 1 - shown if from_head else 0
	var last := count - 1 if from_head else shown
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# Heavy body: one quad per segment, widest just before the head, ragged edges.
	var normals: Array[Vector2] = []
	var widths: Array[float] = []
	for i in count:
		var ahead := points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]
		normals.append(Vector2(-ahead.y, ahead.x).normalized())
		var t := float(i) / (count - 1)
		var body := pow(sin(PI * pow(t, 1.4)), 0.6)
		# Never quite zero: a quad squashed to a line cannot be drawn.
		widths.append(maxf(width * body * rng.randf_range(0.85, 1.15) * 0.5, MIN_HALF_WIDTH))
	var first_body := int((count - 1) * dry_share)
	var colors := PackedColorArray([color, color, color])
	for i in range(maxi(first_body, lo), last):
		if points[i].distance_squared_to(points[i + 1]) < 0.25:
			continue
		var a := points[i] + normals[i] * widths[i]
		var b := points[i + 1] + normals[i + 1] * widths[i + 1]
		var c := points[i + 1] - normals[i + 1] * widths[i + 1]
		var e := points[i] - normals[i] * widths[i]
		# Two plain triangles: unlike a polygon they never need splitting up, so a thin or
		# twisted piece still draws.
		canvas.draw_primitive(PackedVector2Array([a, b, c]), colors, PackedVector2Array())
		canvas.draw_primitive(PackedVector2Array([a, c, e]), colors, PackedVector2Array())
	# Dry tail: thin strands across the width, broken into dashes.
	var tail_end := mini(first_body + 2, last)
	for s in STRANDS:
		var offset := rng.randf_range(-0.45, 0.45) * width
		var strand_width := rng.randf_range(STRAND_WIDTH.x, STRAND_WIDTH.y)
		var start := rng.randi_range(0, maxi(first_body / 2, 0))
		for i in range(maxi(start, lo), tail_end):
			# Fixed gaps (not drawn from rng) so they don't flicker while the stroke grows.
			if fposmod(sin(i * 12.9898 + s * 78.233) * 43758.5453, 1.0) < 0.25:
				continue
			var share := minf(float(i) / maxf(first_body, 1.0), 1.0)
			var a := points[i] + normals[i] * offset * share
			var b := points[i + 1] + normals[i + 1] * offset * share
			canvas.draw_line(a, b, color, strand_width)
