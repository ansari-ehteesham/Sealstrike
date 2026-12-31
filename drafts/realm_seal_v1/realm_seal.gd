extends Node
## Kairo's ultimate, "Inkbound Scroll". The fight screen creates this node and calls watch();
## SealArts starts it.
##
##   crossed-fingers seal (or the ultimate button) + full Spirit + caster free to act
##   -> OPENING: both fighters stand still; the caster glows, a brush circle closes round both,
##      ink floods the screen, a red seal stamps down, the ink washes away to show the scroll
##   -> COMBO: the move plays itself. The opponent is ink-grey and pinned; the caster ink-steps
##      around them (front, behind, front...) landing punches and kicks from a step list
##   -> FINISHER: the caster steps away, two giant brush strokes cross over the opponent, a red
##      stamp slams onto their chest and throws them to the floor
##   -> ENDING: the scroll burns away like paper on fire, the normal stage is back, both
##      fighters are free again
## A knock-out stops it (the finisher itself may be the knock-out). The round clock waits.

## The move has started: time for the cut-in with the caster's face.
signal opened(caster: Fighter, move_name: String)

const RealmSettings := preload("realm_settings.gd")
const ComboStep := preload("combo_step.gd")
const SpiritMeter := preload("spirit_meter.gd")
const SpiritBar := preload("spirit_bar.gd")
const BrushCircle := preload("brush_circle.gd")
const SealStamp := preload("seal_stamp.gd")
const InkBurst := preload("ink_burst.gd")
const BrushStreak := preload("brush_streak.gd")
const XSlash := preload("x_slash.gd")
const InkImpact := preload("ink_impact.gd")
const InkBind := preload("ink_bind.gd")
const EmberField := preload("ember_field.gd")
const SETTINGS: RealmSettings = preload("inkbound_scroll.tres")
const INK_SHADER := preload("ink_realm.gdshader")

const STAMP_SIZE := 360.0
const CHEST_STAMP_SIZE := 220.0
## Height above the feet of the opponent's chest, where the X strokes and the stamp land.
const CHEST_HEIGHT := 300.0
const CIRCLE_MARGIN := Vector2(300.0, 0.0)
const CIRCLE_MIN := Vector2(520.0, 360.0)
const CIRCLE_HEIGHT := 300.0
## Never step in closer than the two bodies allow.
const MIN_STEP_GAP := 150.0
## The caster holds this pose through the opening.
const CAST_ANIMATION := &"cast"
## Effects drawn over the fighters.
const EFFECT_Z := 10
## Ink-step splashes and streaks just over the fighters.
const STEP_FX_Z := 1
## Pause between the stamp hitting and the scroll starting to burn away.
const AFTER_FINISHER := 0.25
const FINISHER_SPLASH_SCALE := 1.8
## The invisible first drawing of the effects (see _warm_up).
const WARM_UP_ALPHA := 0.004
const WARM_UP_TIME := 0.25

enum Phase { NONE, OPENING, COMBO, FINISHER, ENDING }

var _left: Fighter
var _right: Fighter
var _stage: Stage
var _match: MatchDirector
var _meters: Dictionary = {}
var _phase: Phase = Phase.NONE
var _caster: Fighter
var _target: Fighter
var _layer: ColorRect
var _circle: BrushCircle
var _bind: InkBind
var _embers: EmberField
var _effects: Array = []
var _tween: Tween
var _target_grey: float = 0.0
## True while the opponent is greyed out, so only that change is undone.
var _greyed: bool = false
## Each fighter's controls before the move, given back at the end.
var _saved_controls: Dictionary = {}
## The side of the opponent the caster started on (-1 left, 1 right): "in front".
var _home_side: int = -1
var _step_index: int = 0
var _combo_time: float = 0.0
## Seconds before the next step may start.
var _wait_left: float = 0.0
## True while the caster's current attack has not reached its recovery yet.
var _attack_running: bool = false
## True while the caster is gone in an ink-step; it reappears at _arrive_x.
var _stepping: bool = false
var _arrive_x: float = 0.0
var _arrive_arc: bool = false
var _drum: AudioStreamPlayer
var _gong: AudioStreamPlayer
var _whoosh: AudioStreamPlayer


func _ready() -> void:
	_drum = _sound(preload("res://assets/audio/sfx/fight_drum.wav"), 0.75)
	_gong = _sound(preload("res://assets/audio/sfx/round_gong.wav"), 0.6)
	_whoosh = _sound(preload("res://assets/audio/sfx/swing_light.wav"), 0.7)


## Called by the fight screen every time it places new fighters on a stage.
func watch(left: Fighter, right: Fighter, stage: Stage, match_director: MatchDirector, hud: Hud) -> void:
	_stop(false)
	_left = left
	_right = right
	_stage = stage
	_match = match_director
	if not _match.fade_requested.is_connected(_on_fade_requested):
		_match.fade_requested.connect(_on_fade_requested)
	_meters.clear()
	var side := 0
	for fighter: Fighter in [left, right]:
		if fighter == null:
			side += 1
			continue
		var meter := SpiritMeter.new()
		meter.settings = SETTINGS
		fighter.add_child(meter)
		_meters[fighter] = meter
		var bar := hud.spirit_bar(side)
		meter.changed.connect(bar.set_spirit)
		bar.set_spirit(0.0, SETTINGS.spirit_max)
		fighter.knocked_out.connect(_on_knocked_out)
		fighter.got_hit.connect(_on_got_hit.bind(fighter))
		side += 1
	_warm_up()


## The Spirit meter of each fighter: other ultimates share the same bar.
func spirit_meters() -> Dictionary:
	return _meters


## Starts the move for this fighter. False when it is not allowed right now.
func cast_for(caster: Fighter) -> bool:
	_try_cast(caster)
	return _phase == Phase.OPENING and _caster == caster


func is_playing() -> bool:
	return _phase != Phase.NONE


func _process(_delta: float) -> void:
	if _phase == Phase.OPENING:
		_sprite_of(_target).speed_scale = 0.0


## The combo runs on the physics step, the same clock the fighters move on.
func _physics_process(delta: float) -> void:
	if _phase != Phase.COMBO:
		return
	_combo_time += delta
	if _combo_time > SETTINGS.combo_time_limit:
		_stop(true)
		return
	if _attack_running:
		if not (_caster.is_free() or _caster.is_recovering()):
			return
		_attack_running = false
		_wait_left = SETTINGS.step_pause
	if _wait_left > 0.0:
		_wait_left -= delta
		return
	if _stepping:
		_arrive()
		_wait_left = SETTINGS.step_pause
		return
	if _step_index >= SETTINGS.steps.size():
		_stop(true)
		return
	var step := SETTINGS.steps[_step_index] as ComboStep
	_step_index += 1
	_do_step(step)


func _try_cast(caster: Fighter) -> void:
	if _phase != Phase.NONE or caster == null or caster.opponent == null:
		return
	var meter := _meters.get(caster) as SpiritMeter
	if meter == null or not meter.is_full():
		return
	if not caster.controls_enabled or not caster.is_free() or caster.opponent.is_down() \
			or caster.opponent.health <= 0:
		return
	_caster = caster
	_target = caster.opponent
	meter.empty()
	for m: SpiritMeter in _meters.values():
		m.paused = true
	_saved_controls = {_caster: _caster.controls_enabled, _target: _target.controls_enabled}
	_caster.controls_enabled = false
	_target.controls_enabled = false
	_match.clock_held = true
	_home_side = 1 if _caster.position.x > _target.position.x else -1
	_open()


func _open() -> void:
	_phase = Phase.OPENING
	opened.emit(_caster, SETTINGS.display_name)
	_caster.held = true
	_target.held = true
	_caster.strike_a_pose(CAST_ANIMATION)
	_drum.play()
	_set_rim(_caster, SETTINGS.caster_glow)
	_add_layer()
	_add_circle()
	var s := SETTINGS
	_tween = create_tween()
	_tween.tween_interval(s.intro_hold_time)
	_tween.tween_property(_circle, "progress", 1.0, s.ink_in_time * s.circle_share) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_method(_set_ink, 0.0, 1.0, s.ink_in_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_stamp_screen)
	_tween.tween_callback(_pause_stage_video.bind(true))
	_tween.tween_interval(s.stamp_time)
	# The opponent turns to ink while the black washes away.
	_tween.tween_callback(_ink_the_target)
	_tween.tween_method(_set_reveal, 0.0, 1.0, s.reveal_time).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_circle, "modulate:a", 0.0, s.reveal_time)
	_tween.tween_callback(_start_combo)


## Grey like an ink drawing, with a thin red outline.
func _ink_the_target() -> void:
	var material := _sprite_of(_target).material as ShaderMaterial
	if material != null:
		_target_grey = material.get_shader_parameter(&"grey")
		material.set_shader_parameter(&"grey", maxf(_target_grey, SETTINGS.opponent_grey))
		_greyed = true
	_set_rim(_target, SETTINGS.opponent_outline)


func _start_combo() -> void:
	_phase = Phase.COMBO
	_caster.held = false
	_target.held = false
	for fighter: Fighter in [_caster, _target]:
		_sprite_of(fighter).speed_scale = 1.0
	_set_rim(_caster, _stage.data.rim_light)
	# A jumping or attacking opponent is pulled down to stand on the floor.
	_target.appear_at(_target.position.x, _target.facing)
	if is_instance_valid(_circle):
		_circle.queue_free()
	_bind = InkBind.new()
	_bind.target = _target
	_bind.color = SETTINGS.ink_color
	_bind.position = _target.position
	_bind.z_index = STEP_FX_Z
	_stage.add_child(_bind)
	_add_effect(_bind)
	_step_index = 0
	_combo_time = 0.0
	_wait_left = 0.0
	_attack_running = false
	_stepping = false


func _do_step(step: ComboStep) -> void:
	match step.action:
		ComboStep.Action.STEP_FRONT:
			_ink_step(_home_side, _next_attack_gap(), false)
		ComboStep.Action.STEP_BEHIND:
			_ink_step(-_home_side, _next_attack_gap(), true)
		ComboStep.Action.STEP_AWAY:
			_ink_step(_home_side, SETTINGS.away_gap, false)
		ComboStep.Action.PUNCH:
			_attack(_caster.punch, step)
		ComboStep.Action.FOLLOW_UP:
			var base := _caster.punch.follow_up if _caster.punch.follow_up != null else _caster.punch
			_attack(base, step)
		ComboStep.Action.KICK:
			_attack(_caster.kick, step)
		ComboStep.Action.FINISHER:
			_start_finisher(step.damage)


## Vanish in ink here; reappear on that side of the opponent, gap away, after ink_step_time.
func _ink_step(side: int, gap: float, arc: bool) -> void:
	var x := _target.position.x + side * gap
	# No room on that side (a wall): use the other side.
	if not _fits(x):
		x = _target.position.x - side * gap
	_arrive_x = clampf(x, _lowest_x(), _highest_x())
	_arrive_arc = arc
	_add_effect(_ink_burst(_caster.position))
	_streak(_caster.position, Vector2(_arrive_x, _caster.position.y), arc)
	_caster.held = true
	_caster.visible = false
	_whoosh.play()
	_stepping = true
	_wait_left = SETTINGS.ink_step_time


func _arrive() -> void:
	_stepping = false
	var face := 1 if _target.position.x > _arrive_x else -1
	_caster.held = false
	_caster.visible = true
	_caster.appear_at(_arrive_x, face)
	_add_effect(_ink_burst(_caster.position))


## How far from the opponent to land so the next attack in the list just reaches.
func _next_attack_gap() -> float:
	for i in range(_step_index, SETTINGS.steps.size()):
		var step := SETTINGS.steps[i] as ComboStep
		var base := _base_attack(step.action)
		if base != null:
			return maxf(_caster.reach_of(base) - SETTINGS.reach_margin, MIN_STEP_GAP)
		if step.action == ComboStep.Action.FINISHER:
			break
	return MIN_STEP_GAP


func _base_attack(action: ComboStep.Action) -> AttackData:
	match action:
		ComboStep.Action.PUNCH:
			return _caster.punch
		ComboStep.Action.FOLLOW_UP:
			return _caster.punch.follow_up if _caster.punch.follow_up != null else _caster.punch
		ComboStep.Action.KICK:
			return _caster.kick
	return null


## The caster's own move, changed for the combo: the step's damage, a long flinch so the
## opponent keeps reeling, hardly any push, no button follow-up. Quick = the flurry version.
func _attack(base: AttackData, step: ComboStep) -> void:
	if base == null:
		return
	var s := SETTINGS
	var attack := base.duplicate() as AttackData
	attack.damage = step.damage
	attack.hit_stun_frames = s.hit_stun_frames
	attack.knockback = s.hit_knockback
	attack.follow_up = null
	if step.quick:
		attack.startup_frames = maxi(roundi(base.startup_frames / s.quick_speed), 1)
		attack.recovery_frames = maxi(roundi(base.recovery_frames / s.quick_speed), 1)
		attack.step_forward = 0.0
		attack.trail = true
	_close_in(attack)
	_caster.perform(attack)
	_attack_running = true


## Each hit slides the opponent back a little: shuffle in so this attack still reaches.
func _close_in(attack: AttackData) -> void:
	var gap := absf(_target.position.x - _caster.position.x)
	var reach := _caster.reach_of(attack)
	if gap <= reach - SETTINGS.reach_margin * 0.5:
		return
	var side := 1 if _caster.position.x > _target.position.x else -1
	var x := _target.position.x + side * maxf(reach - SETTINGS.reach_margin, MIN_STEP_GAP)
	_caster.appear_at(clampf(x, _lowest_x(), _highest_x()), -side)


func _start_finisher(damage: int) -> void:
	_phase = Phase.FINISHER
	# Pinned in its flinch while the strokes land.
	_target.held = true
	_sprite_of(_target).speed_scale = 0.0
	_set_rim(_caster, SETTINGS.caster_glow)
	var slash := XSlash.new()
	slash.color = SETTINGS.ink_color
	slash.accent = SETTINGS.seal_red
	slash.position = _chest()
	slash.z_index = EFFECT_Z
	_stage.add_child(slash)
	_add_effect(slash)
	slash.crossed.connect(_stamp_chest.bind(damage))
	slash.play(SETTINGS.x_slash_time)
	_whoosh.play()


func _stamp_chest(damage: int) -> void:
	if _phase != Phase.FINISHER:
		return
	var stamp := _add_stamp(_chest(), CHEST_STAMP_SIZE)
	stamp.landed.connect(_finisher_hit.bind(damage))
	stamp.play(SETTINGS.finisher_stamp_time)


func _finisher_hit(damage: int) -> void:
	if _phase != Phase.FINISHER or not is_instance_valid(_target):
		return
	_phase = Phase.ENDING
	_target.held = false
	_sprite_of(_target).speed_scale = 1.0
	_unink_target()
	if is_instance_valid(_bind):
		_bind.release()
	_set_rim(_caster, _stage.data.rim_light)
	var hit := (SETTINGS.finisher_attack as AttackData).duplicate() as AttackData
	hit.damage = damage
	var direction := 1 if _target.position.x >= _caster.position.x else -1
	_target.throw_down(hit, direction, SETTINGS.lie_time, _chest())
	_gong.play()
	_tween = create_tween()
	_tween.tween_interval(AFTER_FINISHER)
	_burn_away(_tween)
	_tween.tween_callback(_stop.bind(false))


## A knock-out during the combo ends it: the scroll burns away and the round result plays.
## In a match the director takes the controls itself, so they are not handed back.
func _on_knocked_out() -> void:
	if _phase == Phase.NONE:
		return
	if _match.mode == MatchDirector.Mode.MATCH:
		_saved_controls.clear()
	if _phase != Phase.ENDING:
		_stop(true)


func _on_fade_requested(closed: bool, _time: float) -> void:
	if closed:
		_stop(false)


## Puts everything back: fighters free and normal, the clock running, the stage as it was.
## gently = let the scroll burn away instead of vanishing.
func _stop(gently: bool) -> void:
	if _phase == Phase.NONE and not is_instance_valid(_layer):
		return
	if _tween != null:
		_tween.kill()
	if is_instance_valid(_match):
		_match.clock_held = false
	# Untyped: after a stage change these may already be freed.
	for item: Variant in [_caster, _target]:
		if is_instance_valid(item):
			var fighter := item as Fighter
			fighter.held = false
			fighter.visible = true
			_sprite_of(fighter).speed_scale = 1.0
			_set_rim(fighter, _stage.data.rim_light if is_instance_valid(_stage) else Color(1, 1, 1, 0))
			if _saved_controls.has(fighter):
				fighter.controls_enabled = _saved_controls[fighter]
	_saved_controls.clear()
	_stepping = false
	_attack_running = false
	_set_atmosphere_alpha(1.0)
	_pause_stage_video(false)
	_unink_target()
	for m: SpiritMeter in _meters.values():
		if is_instance_valid(m):
			m.paused = false
	for item: Variant in _effects + [_circle]:
		if is_instance_valid(item):
			(item as Node).queue_free()
	_effects.clear()
	if gently and is_instance_valid(_layer):
		_phase = Phase.ENDING
		var layer := _layer
		_tween = create_tween()
		_burn_away(_tween)
		_tween.tween_callback(layer.queue_free)
		_tween.tween_callback(_stop_embers)
		_tween.tween_callback(func() -> void: _phase = Phase.NONE)
		return
	if is_instance_valid(_layer):
		_layer.queue_free()
	_stop_embers()
	_phase = Phase.NONE


## Adds the burn to a tween: the hole opens fast, lingers while the burnt scroll frames the
## fighters, then the last of it burns off. Embers fly off the edge meanwhile.
func _burn_away(tween: Tween) -> void:
	var s := SETTINGS
	tween.tween_callback(_pause_stage_video.bind(false))
	tween.tween_callback(_start_embers)
	tween.tween_method(_set_clear, 0.0, s.burn_linger_from, s.burn_open_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_clear, s.burn_linger_from, s.burn_linger_to, s.burn_linger_time)
	tween.tween_method(_set_clear, s.burn_linger_to, 1.0, s.burn_finish_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## The stage's moving background is hidden behind the ink and the scroll: pause it there.
## Only touched while the realm covers it, so the stage's own effects switch still rules.
func _pause_stage_video(paused: bool) -> void:
	if not is_instance_valid(_stage):
		return
	for child in _stage.get_children():
		var video := child as VideoStreamPlayer
		if video != null and video.visible:
			video.paused = paused


func _start_embers() -> void:
	if is_instance_valid(_embers) or not is_instance_valid(_stage):
		return
	_embers = EmberField.new()
	_embers.view_size = Stage.VIEW_SIZE
	_embers.z_index = STEP_FX_Z
	_stage.add_child(_embers)


## The last embers die out on their own.
func _stop_embers() -> void:
	if is_instance_valid(_embers):
		_embers.stop()
	_embers = null


## The graphics card prepares a new effect the first time it is drawn, which froze the game
## for a moment on the first seal. Draw the ink layer and the embers once, invisibly, now.
func _warm_up() -> void:
	var ink := ColorRect.new()
	ink.size = Vector2.ONE
	ink.modulate.a = WARM_UP_ALPHA
	var material := ShaderMaterial.new()
	material.shader = INK_SHADER
	material.set_shader_parameter(&"has_arena", SETTINGS.arena_picture != null)
	material.set_shader_parameter(&"arena", SETTINGS.arena_picture)
	ink.material = material
	var embers := EmberField.new()
	embers.view_size = Stage.VIEW_SIZE
	embers.modulate.a = WARM_UP_ALPHA
	for node: CanvasItem in [ink, embers]:
		_stage.add_child(node)
	embers.clear = SETTINGS.burn_linger_from
	_later(WARM_UP_TIME, func() -> void:
		if is_instance_valid(ink):
			ink.queue_free()
		if is_instance_valid(embers):
			embers.stop())


## Runs an action a little later, unless the stage has been taken away by then.
func _later(seconds: float, action: Callable) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.autostart = true
	timer.wait_time = seconds
	timer.timeout.connect(action)
	timer.timeout.connect(timer.queue_free)
	_stage.add_child(timer)


## Every hit inside the scroll throws ink off the opponent.
func _on_got_hit(_attack: AttackData, _combo: int, fighter: Fighter) -> void:
	if fighter != _target or _phase not in [Phase.COMBO, Phase.FINISHER, Phase.ENDING]:
		return
	if _phase == Phase.ENDING and not fighter.is_down():
		return
	var splash := InkImpact.new()
	splash.direction = 1 if fighter.position.x >= _caster.position.x else -1
	splash.scale_factor = FINISHER_SPLASH_SCALE if fighter.is_down() else 1.0
	splash.color = SETTINGS.ink_color
	splash.accent = SETTINGS.seal_red
	splash.position = fighter.hit_point
	splash.z_index = STEP_FX_Z
	_stage.add_child(splash)


func _unink_target() -> void:
	if not is_instance_valid(_target):
		return
	var material := _sprite_of(_target).material as ShaderMaterial
	if material != null and _greyed:
		material.set_shader_parameter(&"grey", _target_grey)
	_greyed = false
	if is_instance_valid(_stage):
		_set_rim(_target, _stage.data.rim_light)


func _chest() -> Vector2:
	return _target.position + Vector2(0.0, -CHEST_HEIGHT)


## Where the caster may stand: inside the stage walls.
func _lowest_x() -> float:
	return _stage.data.left_limit + _caster.stats.body_half_width


func _highest_x() -> float:
	return _stage.data.right_limit - _caster.stats.body_half_width


func _fits(x: float) -> bool:
	return x >= _lowest_x() and x <= _highest_x()


func _ink_burst(at: Vector2) -> Node2D:
	var burst := InkBurst.new()
	burst.color = SETTINGS.ink_color
	burst.accent = SETTINGS.seal_red
	burst.position = at
	burst.z_index = STEP_FX_Z
	_stage.add_child(burst)
	return burst


func _streak(from: Vector2, to: Vector2, arc: bool) -> void:
	var streak := BrushStreak.new()
	streak.from = from
	streak.to = to
	streak.arc = arc
	streak.color = SETTINGS.ink_color
	streak.accent = SETTINGS.seal_red
	streak.z_index = STEP_FX_Z
	_stage.add_child(streak)
	_add_effect(streak)


## Effects remove themselves when done; the list is for cleaning up early.
func _add_effect(node: Node) -> void:
	_effects = _effects.filter(func(item: Variant) -> bool: return is_instance_valid(item))
	_effects.append(node)


## The realm layer goes over the stage picture (and its petals or embers) but under the
## fighters, so they stay in front of the new world.
func _add_layer() -> void:
	_layer = ColorRect.new()
	_layer.size = Stage.VIEW_SIZE
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = INK_SHADER
	var s := SETTINGS
	material.set_shader_parameter(&"center", _caster.position / Stage.VIEW_SIZE)
	material.set_shader_parameter(&"floor_v", _stage.data.floor_y / Stage.VIEW_SIZE.y)
	material.set_shader_parameter(&"has_arena", s.arena_picture != null)
	if s.arena_picture != null:
		material.set_shader_parameter(&"arena", s.arena_picture)
	material.set_shader_parameter(&"ink_color", s.ink_color)
	material.set_shader_parameter(&"paper_color", s.paper_color)
	material.set_shader_parameter(&"paper_shadow", s.paper_shadow)
	material.set_shader_parameter(&"seal_red", s.seal_red)
	material.set_shader_parameter(&"burn_color", s.burn_color)
	_layer.material = material
	_stage.add_child(_layer)
	_stage.move_child(_layer, mini(_left.get_index(), _right.get_index()))


func _add_circle() -> void:
	var circle := BrushCircle.new()
	var middle := (_left.position + _right.position) * 0.5
	circle.position = Vector2(middle.x, _stage.data.floor_y - CIRCLE_HEIGHT)
	var half_gap := absf(_left.position.x - _right.position.x) * 0.5
	circle.radius = Vector2(maxf(half_gap + CIRCLE_MARGIN.x, CIRCLE_MIN.x), CIRCLE_MIN.y)
	circle.color = SETTINGS.ink_color
	_stage.add_child(circle)
	_stage.move_child(circle, _layer.get_index() + 1)
	_circle = circle


func _stamp_screen() -> void:
	var camera := _stage.get_node_or_null(^"Camera") as Camera2D
	var at := camera.get_screen_center_position() if camera != null else Stage.VIEW_SIZE * 0.5
	_add_stamp(at, STAMP_SIZE).play(SETTINGS.stamp_time + SETTINGS.reveal_time * 0.6)
	_gong.play()


func _add_stamp(at: Vector2, stamp_size: float) -> SealStamp:
	var stamp := SealStamp.new()
	stamp.size = stamp_size
	stamp.color = SETTINGS.seal_red
	stamp.position = at
	stamp.z_index = EFFECT_Z
	_stage.add_child(stamp)
	_add_effect(stamp)
	return stamp


func _set_ink(value: float) -> void:
	_set_param(&"ink", value)
	_set_atmosphere_alpha(1.0 - value)


func _set_reveal(value: float) -> void:
	_set_param(&"reveal", value)


func _set_clear(value: float) -> void:
	_set_param(&"clear", value)
	_set_atmosphere_alpha(value)
	if is_instance_valid(_embers):
		_embers.clear = value


## The stage's petals, embers and mist belong to the normal stage: they fade out with the
## ink and come back as the scroll burns away. (Their own script sets `visible` every frame,
## so the fade uses the transparency instead.)
func _set_atmosphere_alpha(alpha: float) -> void:
	if not is_instance_valid(_stage):
		return
	for child in _stage.get_children():
		if child is AtmosphereLayer:
			(child as CanvasItem).modulate.a = alpha


func _set_param(param: StringName, value: float) -> void:
	if is_instance_valid(_layer):
		(_layer.material as ShaderMaterial).set_shader_parameter(param, value)


func _sprite_of(fighter: Fighter) -> AnimatedSprite2D:
	return fighter.get_node(^"Sprite") as AnimatedSprite2D


## Changes the light on a fighter's outline, keeping the stage's colour tint.
func _set_rim(fighter: Fighter, rim: Color) -> void:
	var feedback := fighter.get_node_or_null(^"HitFeedback") as HitFeedback
	if feedback != null and is_instance_valid(_stage):
		feedback.set_light(_stage.data.fighter_tint, rim)


func _sound(stream: AudioStream, pitch: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.pitch_scale = pitch
	player.bus = &"SFX"
	add_child(player)
	return player
