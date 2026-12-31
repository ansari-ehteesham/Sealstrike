class_name StageCamera
extends Camera2D
## Fills the window with the stage, follows the fight and shakes on big hits, without ever
## showing anything outside the picture.
##
## Follow: the view centres on the point between the two fighters and zooms in a little as
## they get close, so close fights feel tight and the whole stage shows when they are apart.
##   fighters far apart  -> whole picture, no zoom
##   fighters close      -> up to FOLLOW_ZOOM closer, centred between them
## Shake uses "trauma": each hit adds some (0..1), it drains away over time, and the shake
## strength is trauma squared, so small hits barely move the view and big ones really jolt it.

## How fast trauma drains, per second of real time (slow motion does not slow it).
const TRAUMA_DECAY := 1.6
## Largest shake, in stage pixels, at full trauma.
const MAX_SHAKE := Vector2(24.0, 16.0)
## While shaking, zoom in this much (at full trauma) so the moving view never shows past the
## edges of the picture. 4 % leaves about 37 px spare at the sides and 21 px at the top and
## bottom, more than MAX_SHAKE.
const SHAKE_ZOOM := 0.04
## Summed sine waves of these speeds give a smooth, non-repeating wobble instead of static.
const WOBBLE_SPEED := 30.0
## Extra zoom when the fighters are as close as CLOSE_GAP; none at FAR_GAP or more.
## Kept small: the picture is exactly view-sized, so zooming in enlarges its pixels.
const FOLLOW_ZOOM := 0.08
const CLOSE_GAP := 250.0
const FAR_GAP := 900.0
## How quickly the view catches up (per second); higher is snappier. Real time, so the
## K.O. slow motion still gets a smooth camera.
const FOLLOW_RATE := 4.0
const ZOOM_RATE := 2.5
## A short push in on the knocked-out fighter during the K.O. slow motion.
const KO_ZOOM := 0.07

## 0 = no shake at all (for players who get motion sick), 1 = full shake.
@export_range(0.0, 1.0) var shake_strength: float = 1.0
## Off = the camera never moves or zooms to follow the fight.
@export var follow_enabled: bool = true

var _trauma: float = 0.0
var _wobble_time: float = 0.0
var _last_usec: int = 0
var _base_zoom: Vector2 = Vector2.ONE
var _fighters: Array[Fighter] = []
var _focus_x: float = Stage.VIEW_SIZE.x * 0.5
var _follow_zoom: float = 0.0
var _ko_target: Fighter
var _ko_zoom: float = 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_last_usec = Time.get_ticks_usec()
	_fit()


## The fighters to keep in view.
func track(fighters: Array[Fighter]) -> void:
	_fighters = fighters.filter(func(f: Fighter) -> bool: return f != null)
	snap()


## Jumps straight to where the camera wants to be (a new round: no slow glide).
func snap() -> void:
	_ko_target = null
	_ko_zoom = 0.0
	_focus_x = _wanted_focus_x()
	_follow_zoom = _wanted_follow_zoom()
	_apply()


## Pushes in on this fighter for a moment (the K.O.); call release_focus() to stop.
func focus_on(fighter: Fighter) -> void:
	_ko_target = fighter


func release_focus() -> void:
	_ko_target = null


func add_trauma(amount: float) -> void:
	_trauma = minf(_trauma + maxf(amount, 0.0), 1.0)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real_delta := minf((now - _last_usec) / 1_000_000.0, 0.1)
	_last_usec = now
	if _trauma > 0.0:
		_trauma = maxf(_trauma - TRAUMA_DECAY * real_delta, 0.0)
		_wobble_time += real_delta * WOBBLE_SPEED
	var follow := 1.0 - exp(-FOLLOW_RATE * real_delta)
	var zooming := 1.0 - exp(-ZOOM_RATE * real_delta)
	_focus_x = lerpf(_focus_x, _wanted_focus_x(), follow)
	_follow_zoom = lerpf(_follow_zoom, _wanted_follow_zoom(), zooming)
	_ko_zoom = lerpf(_ko_zoom, KO_ZOOM if _ko_target != null else 0.0, zooming * 2.0)
	_apply()


func _exit_tree() -> void:
	_trauma = 0.0
	offset = Vector2.ZERO
	zoom = _base_zoom


func _wanted_focus_x() -> float:
	if _ko_target != null and is_instance_valid(_ko_target):
		return _ko_target.position.x
	if not follow_enabled or _fighters.is_empty():
		return Stage.VIEW_SIZE.x * 0.5
	var sum := 0.0
	for fighter in _fighters:
		sum += fighter.position.x
	return sum / _fighters.size()


func _wanted_follow_zoom() -> float:
	if not follow_enabled or _fighters.size() < 2:
		return 0.0
	var gap := absf(_fighters[1].position.x - _fighters[0].position.x)
	return FOLLOW_ZOOM * (1.0 - clampf((gap - CLOSE_GAP) / (FAR_GAP - CLOSE_GAP), 0.0, 1.0))


## Places the view: zoom first, then the centre, clamped so the view stays inside the
## picture. The bottom edge stays on the floor side, so on very wide windows the sky is cut,
## never the floor. Shake goes on last, inside the spare room its own zoom makes.
func _apply() -> void:
	var shake := _trauma * _trauma * shake_strength
	var steady_zoom := _base_zoom * (1.0 + _follow_zoom + _ko_zoom)
	var half_view := get_viewport_rect().size / steady_zoom * 0.5
	position = Vector2(
			clampf(_focus_x, half_view.x, Stage.VIEW_SIZE.x - half_view.x),
			Stage.VIEW_SIZE.y - half_view.y)
	zoom = steady_zoom * (1.0 + SHAKE_ZOOM * shake)
	offset = MAX_SHAKE * Vector2(sin(_wobble_time * 1.7), sin(_wobble_time * 2.3)) * shake


func _fit() -> void:
	var view: Vector2 = get_viewport_rect().size
	var scale_to_fill: float = maxf(view.x / Stage.VIEW_SIZE.x, view.y / Stage.VIEW_SIZE.y)
	_base_zoom = Vector2(scale_to_fill, scale_to_fill)
	_apply()
