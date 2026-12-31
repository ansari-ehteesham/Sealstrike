extends Node
## Seiran's ultimate, "Void Realm". The fight screen creates this node and calls watch();
## SealArts starts it. It uses the Spirit meters made by realm_seal.gd.
##
##   crossed-fingers seal (or the ultimate button) + full Spirit + caster free to act
##   -> OPENING: both fighters stand still in front of the opening film (the owner's Kling
##      video): the world turns white, black ink bursts out, a flight through streaks of light,
##      quiet stars, the black hole appears; then the sharp space picture takes over. From the
##      moment the black fills the screen there is no floor: both fighters float.
##      (Without the film, a similar opening is drawn in code.)
##   -> OVERLOAD: the opponent freezes; streams of light pour into their head
##   -> FIGHT: the caster walks up calmly and lands free hits; the frozen opponent cannot react
##   -> FINISHER: a heavy palm strike, a shockwave, the opponent is thrown away
##   -> ENDING: the whole void falls into the black hole; the normal stage is back
## A knock-out ends it early (the void closes). The round clock waits.

## The move has started: time for the cut-in with the caster's face.
signal opened(caster: Fighter, move_name: String)

const VoidSettings := preload("void_settings.gd")
const VoidStep := preload("void_step.gd")
const LightStreams := preload("light_streams.gd")
const LightRing := preload("light_ring.gd")
const SETTINGS: VoidSettings = preload("void_realm.tres")
## The Realm Seal draft owns the Spirit meters both ultimates share.
const RealmSeal := preload("res://drafts/realm_seal_v1/realm_seal.gd")
const SpiritMeter := preload("res://drafts/realm_seal_v1/spirit_meter.gd")
const SPACE_SHADER := preload("void_space.gdshader")

## Height above the feet of the chest (shockwave) and of the burst's centre behind the caster.
const CHEST_HEIGHT := 300.0
## Effects over the fighters, and the white flash over everything.
const EFFECT_Z := 10
const FLASH_Z := 30
const FINISHER_FLASH := 0.7
const MIN_STEP_GAP := 150.0
## The caster holds this pose through the opening.
const CAST_ANIMATION := &"cast"
## Each fighter bobs on its own beat.
const FLOAT_PHASES: Array[float] = [0.0, 2.1]
const FLOAT_IN_TIME := 0.5
## How far the frozen opponent trembles, in pixels.
const TREMBLE := 2.0
## How long the film runs, invisible, before it is paused (still inside its white start).
const FILM_PRIME_TIME := 0.08
## The invisible first drawing of the effects (the graphics card prepares them once).
const WARM_UP_ALPHA := 0.004
const WARM_UP_TIME := 0.25

enum Phase { NONE, OPENING, OVERLOAD, FIGHT, FINISHER, ENDING }

## The Realm Seal draft: owns the Spirit meters both ultimates use.
var realm_seal: RealmSeal
var _left: Fighter
var _right: Fighter
var _stage: Stage
var _match: MatchDirector
var _phase: Phase = Phase.NONE
var _caster: Fighter
var _target: Fighter
var _layer: ColorRect
var _flash: ColorRect
var _streams: LightStreams
var _tween: Tween
var _float_tween: Tween
var _saved_controls: Dictionary = {}
var _rng := RandomNumberGenerator.new()
## Floating: 0 = standing as normal, 1 = bobbing fully.
var _float: float = 0.0
var _float_time: float = 0.0
var _step_index: int = 0
var _fight_time: float = 0.0
var _wait_left: float = 0.0
var _attack_running: bool = false
var _walking: bool = false
var _walk_to: float = 0.0
var _walk_speed: float = 0.0
var _palm: AttackData
var _palm_damage: int = 0
var _palm_landed: bool = false
var _hum: AudioStreamPlayer
var _boom: AudioStreamPlayer
var _rush: AudioStreamPlayer
var _gong: AudioStreamPlayer
var _film_sound: AudioStreamPlayer
## The opening film, over the space layer and under the fighters.
var _video: VideoStreamPlayer


func _ready() -> void:
	_rng.randomize()
	_hum = _sound(preload("res://assets/audio/sfx/fight_drum.wav"), 0.5)
	_boom = _sound(preload("res://assets/audio/sfx/swing_heavy.wav"), 0.5)
	_rush = _sound(preload("res://assets/audio/sfx/swing_light.wav"), 0.45)
	_gong = _sound(preload("res://assets/audio/sfx/round_gong.wav"), 0.45)
	_film_sound = _sound(null, 1.0)


## Called by the fight screen every time it places new fighters on a stage (after the
## Realm Seal draft's watch(), which makes the Spirit meters).
func watch(left: Fighter, right: Fighter, stage: Stage, match_director: MatchDirector) -> void:
	_stop(false)
	_left = left
	_right = right
	_stage = stage
	_match = match_director
	if not _match.fade_requested.is_connected(_on_fade_requested):
		_match.fade_requested.connect(_on_fade_requested)
	for fighter: Fighter in [left, right]:
		if fighter == null:
			continue
		fighter.knocked_out.connect(_on_knocked_out)
		fighter.got_hit.connect(_on_got_hit.bind(fighter))
		fighter.hit_landed.connect(_on_hit_landed.bind(fighter))
		fighter.hit_the_floor.connect(_on_hit_the_floor)
	_warm_up()
	_prepare_film.call_deferred()


## Starts the move for this fighter. False when it is not allowed right now.
func cast_for(caster: Fighter) -> bool:
	_try_cast(caster)
	return _phase == Phase.OPENING and _caster == caster


func is_playing() -> bool:
	return _phase != Phase.NONE


func _try_cast(caster: Fighter) -> void:
	if _phase != Phase.NONE or caster == null or caster.opponent == null or realm_seal == null:
		return
	var meters: Dictionary = realm_seal.spirit_meters()
	var meter := meters.get(caster) as SpiritMeter
	if meter == null or not meter.is_full():
		return
	# Controls are off while any ultimate plays, so the two drafts can never overlap.
	if not caster.controls_enabled or not caster.is_free() or caster.opponent.is_down() \
			or caster.opponent.health <= 0:
		return
	_caster = caster
	_target = caster.opponent
	meter.empty()
	for m: SpiritMeter in meters.values():
		m.paused = true
	_saved_controls = {_caster: _caster.controls_enabled, _target: _target.controls_enabled}
	_caster.controls_enabled = false
	_target.controls_enabled = false
	_match.clock_held = true
	_open()


func _open() -> void:
	_phase = Phase.OPENING
	opened.emit(_caster, SETTINGS.display_name)
	_caster.held = true
	_target.held = true
	_caster.strike_a_pose(CAST_ANIMATION)
	_hum.play()
	_set_rim(_caster, SETTINGS.caster_glow)
	_add_layer()
	_add_flash()
	if SETTINGS.opening_video != null:
		_open_with_film()
	else:
		_open_drawn()


## The owner's opening film plays behind the fighters; its moments drive the move.
func _open_with_film() -> void:
	var s := SETTINGS
	var speed := maxf(s.opening_video_speed, 0.1)
	# The sharp void waits under the film, fully open, for the cross-fade.
	_set_param(1.0, &"burst")
	_set_param(1.0, &"space")
	_layer.visible = false
	if not is_instance_valid(_video) or _video.get_parent() != _stage:
		_prepare_film()
	_video.speed_scale = speed
	_stage.move_child(_video, mini(_left.get_index(), _right.get_index()))
	_fit_to_view(_video)
	_film_sound.stream = s.opening_sound
	_film_sound.volume_db = s.opening_sound_db
	_film_sound.pitch_scale = speed
	_tween = create_tween()
	_tween.tween_interval(s.intro_hold_time)
	_tween.tween_callback(_start_film)
	_tween.tween_property(_video, "modulate:a", 1.0, s.video_fade_in)
	_tween.parallel().tween_method(_set_atmosphere_alpha, 1.0, 0.0, s.video_fade_in)
	_tween.tween_interval(maxf(s.video_fill_at / speed - s.video_fade_in, 0.0))
	_tween.tween_callback(_enter_space.bind(false))
	_tween.tween_interval((s.video_hole_at - s.video_fill_at) / speed)
	_tween.tween_callback(_gong.play)
	_tween.tween_interval((s.video_switch_at - s.video_hole_at) / speed)
	_tween.tween_callback(func() -> void: _layer.visible = true)
	_tween.tween_property(_video, "modulate:a", 0.0, s.video_crossfade)
	_tween.tween_callback(_end_film)
	_tween.tween_callback(_start_overload)
	_tween.tween_interval(s.overload_time)
	_tween.tween_callback(_start_fight)


func _start_film() -> void:
	if _video.is_playing():
		_video.paused = false
	else:
		_video.play()
	if _film_sound.stream != null:
		_film_sound.play()


func _end_film() -> void:
	if is_instance_valid(_video):
		_video.stop()
		_video.queue_free()
	_video = null


## Starting a film costs a few slow frames (the decoder starts up), so it is started early,
## invisible, and paused on its first frames (plain white): the cast only un-pauses it.
func _prepare_film() -> void:
	if SETTINGS.opening_video == null or not is_instance_valid(_stage) or _phase != Phase.NONE:
		return
	if is_instance_valid(_video):
		if _video.get_parent() == _stage:
			return
		_video.queue_free()
	_video = VideoStreamPlayer.new()
	_video.stream = SETTINGS.opening_video
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video.modulate.a = 0.0
	_video.size = Vector2.ONE
	_stage.add_child(_video)
	_video.play()
	# A child of the film, so it goes away with it when the stage is rebuilt.
	var primed := Timer.new()
	primed.one_shot = true
	primed.autostart = true
	primed.wait_time = FILM_PRIME_TIME
	primed.timeout.connect(_pause_prepared_film.bind(_video))
	_video.add_child(primed)


func _pause_prepared_film(video: VideoStreamPlayer) -> void:
	if is_instance_valid(video) and video == _video and _phase == Phase.NONE:
		video.paused = true


## The same opening drawn in code: a black burst full of light streaks, a flash, the void.
func _open_drawn() -> void:
	var s := SETTINGS
	_tween = create_tween()
	_tween.tween_interval(s.intro_hold_time)
	_tween.tween_callback(_boom.play)
	_tween.tween_method(_set_burst, 0.0, s.burst_pop_size, s.burst_pop_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_set_whiten, 0.0, 1.0, s.whiten_time)
	_tween.tween_method(_set_burst, s.burst_pop_size, s.burst_hold_size, s.expand_time)
	_tween.tween_method(_set_burst, s.burst_hold_size, 1.0, s.burst_fill_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_rush.play)
	_tween.tween_method(_set_param.bind(&"warp"), 0.0, 1.0, s.warp_time).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_enter_space.bind(true))
	_tween.tween_method(_set_param.bind(&"space"), 0.0, 1.0, s.space_time).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_start_overload)
	_tween.tween_interval(s.overload_time)
	_tween.tween_callback(_start_fight)


## The end of the flight: from here on there is no floor.
func _enter_space(flash: bool) -> void:
	if flash:
		_flash_screen(1.0, SETTINGS.flash_time)
		_gong.play()
	_pause_stage_video(true)
	_set_shadows(false)
	for fighter: Fighter in [_caster, _target]:
		_set_rim(fighter, SETTINGS.space_rim)
	_float_tween = create_tween()
	_float_tween.tween_property(self, "_float", 1.0, FLOAT_IN_TIME).set_ease(Tween.EASE_IN_OUT)


func _start_overload() -> void:
	_phase = Phase.OVERLOAD
	_sprite_of(_caster).speed_scale = 1.0
	_target.takes_hits_while_held = true
	_streams = LightStreams.new()
	_streams.target = _target
	_streams.position = _target.position + _streams.head_offset
	_streams.z_index = EFFECT_Z
	_stage.add_child(_streams)


func _start_fight() -> void:
	if _phase != Phase.OVERLOAD:
		return
	_phase = Phase.FIGHT
	_step_index = 0
	_fight_time = 0.0
	_wait_left = 0.0
	_attack_running = false
	_walking = false
	_palm = null
	_palm_landed = false


func _process(delta: float) -> void:
	if _phase == Phase.NONE:
		return
	_fit_layer_to_view()
	if _phase == Phase.OPENING:
		_sprite_of(_target).speed_scale = 0.0
	if _phase == Phase.OVERLOAD or _phase == Phase.FIGHT:
		# Frozen stiff, trembling, the outline flickering with the flood of light.
		var sprite := _sprite_of(_target)
		sprite.speed_scale = 0.0
		sprite.position.x = _rng.randf_range(-TREMBLE, TREMBLE)
		_set_rim(_target, SETTINGS.overload_rim_low.lerp(SETTINGS.overload_rim_high, _rng.randf()))
	_float_time += delta
	for i in 2:
		var fighter: Variant = [_caster, _target][i]
		if is_instance_valid(fighter):
			var bob := sin(_float_time * SETTINGS.float_speed * TAU * 0.5 + FLOAT_PHASES[i])
			_sprite_of(fighter as Fighter).position.y = -SETTINGS.float_height * (0.5 + 0.5 * bob) * _float


## The free hits run on the physics step, the same clock the fighters move on.
func _physics_process(delta: float) -> void:
	if _phase != Phase.FIGHT:
		return
	_fight_time += delta
	if _fight_time > SETTINGS.fight_time_limit:
		_finisher()
		return
	if _walking:
		_walk(delta)
		return
	if _attack_running:
		if not (_caster.is_free() or _caster.is_recovering()):
			return
		_attack_running = false
		_wait_left = SETTINGS.step_pause
		if _palm != null and not _palm_landed:
			# The palm missed somehow: the finisher still happens.
			_finisher()
			return
	if _wait_left > 0.0:
		_wait_left -= delta
		return
	if _step_index >= SETTINGS.steps.size():
		_finisher()
		return
	var step := SETTINGS.steps[_step_index] as VoidStep
	_step_index += 1
	match step.action:
		VoidStep.Action.WALK_IN:
			_start_walk()
		VoidStep.Action.PUNCH:
			_attack(_caster.punch, step.damage)
		VoidStep.Action.FOLLOW_UP:
			_attack(_follow_up(), step.damage)
		VoidStep.Action.KICK:
			_attack(_caster.kick, step.damage)
		VoidStep.Action.PALM:
			_strike_palm(step.damage)


## A calm walk up to the frozen opponent, stopping where the next attack just reaches.
func _start_walk() -> void:
	var side := 1 if _caster.position.x > _target.position.x else -1
	_walk_to = _target.position.x + side * _next_attack_gap()
	var distance := absf(_walk_to - _caster.position.x)
	if distance < 1.0:
		return
	_walk_speed = distance / maxf(SETTINGS.walk_time, 0.1)
	_walking = true
	# Held so the fighter's own logic leaves the walk to us.
	_caster.held = true
	var sprite := _sprite_of(_caster)
	sprite.speed_scale = _walk_speed / _caster.stats.walk_forward_speed
	sprite.play(&"walk")


func _walk(delta: float) -> void:
	var step := signf(_walk_to - _caster.position.x) * _walk_speed * delta
	if absf(_walk_to - _caster.position.x) <= absf(step):
		_walking = false
		_caster.held = false
		_sprite_of(_caster).speed_scale = 1.0
		_caster.appear_at(_walk_to, 1 if _target.position.x > _walk_to else -1)
		_wait_left = SETTINGS.step_pause
		return
	_caster.position.x += step


func _next_attack_gap() -> float:
	for i in range(_step_index, SETTINGS.steps.size()):
		var base := _base_attack((SETTINGS.steps[i] as VoidStep).action)
		if base != null:
			return maxf(_caster.reach_of(base) - SETTINGS.reach_margin, MIN_STEP_GAP)
	return MIN_STEP_GAP


func _base_attack(action: VoidStep.Action) -> AttackData:
	match action:
		VoidStep.Action.PUNCH, VoidStep.Action.PALM:
			return _caster.punch
		VoidStep.Action.FOLLOW_UP:
			return _follow_up()
		VoidStep.Action.KICK:
			return _caster.kick
	return null


func _follow_up() -> AttackData:
	return _caster.punch.follow_up if _caster.punch.follow_up != null else _caster.punch


## The caster's own move with the step's damage and no button follow-up.
func _attack(base: AttackData, damage: int) -> AttackData:
	if base == null:
		return null
	var attack := base.duplicate() as AttackData
	attack.damage = damage
	attack.follow_up = null
	_close_in(attack)
	_caster.perform(attack)
	_attack_running = true
	return attack


## The punch, slower and heavier: it lands the finisher (the damage comes in _finisher).
func _strike_palm(damage: int) -> void:
	var s := SETTINGS
	var palm := _caster.punch.duplicate() as AttackData
	palm.follow_up = null
	palm.damage = 0
	palm.startup_frames = roundi(palm.startup_frames * s.palm_slow)
	palm.recovery_frames = roundi(palm.recovery_frames * s.palm_slow)
	palm.hit_stop_frames = s.palm_hit_stop
	palm.trail = true
	_palm = palm
	_palm_damage = damage
	_close_in(palm)
	_caster.perform(palm)
	_attack_running = true
	_set_rim(_caster, s.caster_glow)


func _close_in(attack: AttackData) -> void:
	var gap := absf(_target.position.x - _caster.position.x)
	var reach := _caster.reach_of(attack)
	if gap <= reach - SETTINGS.reach_margin * 0.5:
		return
	var side := 1 if _caster.position.x > _target.position.x else -1
	var x := _target.position.x + side * maxf(reach - SETTINGS.reach_margin, MIN_STEP_GAP)
	_caster.appear_at(clampf(x, _stage.data.left_limit + _caster.stats.body_half_width,
			_stage.data.right_limit - _caster.stats.body_half_width), -side)


func _on_hit_landed(target: Fighter, attack: AttackData, attacker: Fighter) -> void:
	if attacker != _caster or target != _target or attack != _palm or _phase != Phase.FIGHT:
		return
	_palm_landed = true
	# The palm itself must not register as a 0-damage hit; the finisher does the damage.
	_target.takes_hits_while_held = false
	# Deferred: the opponent changes its own boxes, which is not allowed inside a hit callback.
	_finisher.call_deferred()


func _finisher() -> void:
	if _phase != Phase.FIGHT or not is_instance_valid(_target):
		return
	_phase = Phase.FINISHER
	_walking = false
	if is_instance_valid(_streams):
		_streams.release()
	_target.takes_hits_while_held = false
	_target.held = false
	var sprite := _sprite_of(_target)
	sprite.speed_scale = 1.0
	sprite.position.x = 0.0
	_set_rim(_target, SETTINGS.space_rim)
	_set_rim(_caster, SETTINGS.space_rim)
	var hit := (SETTINGS.finisher_attack as AttackData).duplicate() as AttackData
	hit.damage = _palm_damage if _palm_damage > 0 else hit.damage
	var direction := 1 if _target.position.x >= _caster.position.x else -1
	var chest := _target.position + Vector2(0.0, -CHEST_HEIGHT)
	var ring := LightRing.new()
	ring.big = true
	ring.position = chest
	ring.z_index = EFFECT_Z
	_stage.add_child(ring)
	_flash_screen(FINISHER_FLASH, 0.3)
	_target.throw_down(hit, direction, SETTINGS.lie_time, chest)
	_gong.play()
	var flare := create_tween()
	flare.tween_method(_set_param.bind(&"flare"), 1.0, 0.0, 0.8)
	if _phase == Phase.FINISHER:
		_tween = create_tween()
		_tween.tween_interval(SETTINGS.after_finisher)
		_tween.tween_callback(_collapse)


## Everything falls into the black hole; the normal stage is back.
func _collapse() -> void:
	for tween: Tween in [_tween, _float_tween]:
		if tween != null:
			tween.kill()
	_phase = Phase.ENDING
	if is_instance_valid(_streams):
		_streams.release()
	_pause_stage_video(false)
	_boom.pitch_scale = 0.35
	_boom.play()
	var s := SETTINGS
	_tween = create_tween()
	_tween.tween_property(self, "_float", 0.0, s.collapse_time * 0.5)
	_tween.parallel().tween_method(_set_collapse, 0.0, 1.0, s.collapse_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_stop.bind(false))


## No floor in space, so no dust where a fallen fighter lands (the fight effects add it in
## the same moment, so it is removed just after).
func _on_hit_the_floor() -> void:
	if _phase == Phase.NONE or _phase == Phase.OPENING:
		return
	_remove_floor_dust.call_deferred()


func _remove_floor_dust() -> void:
	if not is_instance_valid(_stage):
		return
	for child in _stage.get_children():
		var spark := child as HitSpark
		if spark != null and spark.kind == HitSpark.Kind.DUST:
			spark.queue_free()


## Every hit on the frozen opponent sends a ring of light out through space.
func _on_got_hit(_attack: AttackData, _combo: int, fighter: Fighter) -> void:
	if fighter != _target or _phase != Phase.FIGHT:
		return
	var ring := LightRing.new()
	ring.position = fighter.hit_point
	ring.z_index = EFFECT_Z
	_stage.add_child(ring)


## A knock-out during the free hits closes the void at once. In a match the director takes
## the controls itself, so they are not handed back.
func _on_knocked_out() -> void:
	if _phase == Phase.NONE:
		return
	if _match.mode == MatchDirector.Mode.MATCH:
		_saved_controls.clear()
	if _phase == Phase.OPENING:
		_stop(true)
	elif _phase == Phase.OVERLOAD or _phase == Phase.FIGHT:
		_release_fighters()
		_collapse()


func _on_fade_requested(closed: bool, _time: float) -> void:
	if closed:
		_stop(false)


## Puts everything back. gently = let the void fall into the hole instead of vanishing.
func _stop(gently: bool) -> void:
	if _phase == Phase.NONE and not is_instance_valid(_layer):
		return
	if gently and is_instance_valid(_layer) and _phase != Phase.ENDING:
		_release_fighters()
		_collapse()
		return
	for tween: Tween in [_tween, _float_tween]:
		if tween != null:
			tween.kill()
	if is_instance_valid(_match):
		_match.clock_held = false
	_release_fighters()
	for item: Variant in [_caster, _target]:
		if is_instance_valid(item):
			var fighter := item as Fighter
			if _saved_controls.has(fighter):
				fighter.controls_enabled = _saved_controls[fighter]
			_set_rim(fighter, _stage.data.rim_light if is_instance_valid(_stage) else Color(1, 1, 1, 0))
	_saved_controls.clear()
	_float = 0.0
	for item: Variant in [_caster, _target]:
		if is_instance_valid(item):
			_sprite_of(item as Fighter).position = Vector2.ZERO
	_set_shadows(true)
	_pause_stage_video(false)
	_set_atmosphere_alpha(1.0)
	if realm_seal != null and is_instance_valid(realm_seal):
		for m: Variant in realm_seal.spirit_meters().values():
			if is_instance_valid(m):
				(m as SpiritMeter).paused = false
	_end_film()
	_film_sound.stop()
	for item: Variant in [_streams, _layer, _flash]:
		if is_instance_valid(item):
			(item as Node).queue_free()
	_walking = false
	_attack_running = false
	_phase = Phase.NONE
	_prepare_film.call_deferred()


## Both fighters able to move and be hit normally again (controls come back in _stop).
func _release_fighters() -> void:
	for item: Variant in [_caster, _target]:
		if is_instance_valid(item):
			var fighter := item as Fighter
			fighter.held = false
			fighter.takes_hits_while_held = false
			fighter.visible = true
			var sprite := _sprite_of(fighter)
			sprite.speed_scale = 1.0
			sprite.position.x = 0.0


## The space layer goes over the stage picture but under the fighters.
func _add_layer() -> void:
	_layer = ColorRect.new()
	_layer.size = Stage.VIEW_SIZE
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.material = _space_material()
	_stage.add_child(_layer)
	_stage.move_child(_layer, mini(_left.get_index(), _right.get_index()))
	_fit_layer_to_view()


## The camera follows and zooms, but the void must fill exactly what is on screen, the way
## the space picture was painted: the layer is placed over the camera's view every frame.
func _fit_layer_to_view() -> void:
	if is_instance_valid(_video):
		_fit_to_view(_video)
	if not is_instance_valid(_layer):
		return
	_fit_to_view(_layer)
	var screen := _layer.get_viewport().get_visible_rect().size
	var to_screen := _stage.get_global_transform_with_canvas()
	if is_instance_valid(_caster):
		var chest := to_screen * (_caster.position + Vector2(0.0, -CHEST_HEIGHT))
		(_layer.material as ShaderMaterial).set_shader_parameter(&"burst_center", chest / screen)


func _fit_to_view(control: Control) -> void:
	var screen := control.get_viewport().get_visible_rect().size
	var to_stage := _stage.get_global_transform_with_canvas().affine_inverse()
	control.position = to_stage * Vector2.ZERO
	control.size = to_stage.basis_xform(screen)


func _space_material() -> ShaderMaterial:
	var s := SETTINGS
	var material := ShaderMaterial.new()
	material.shader = SPACE_SHADER
	material.set_shader_parameter(&"has_space", s.space_picture != null)
	material.set_shader_parameter(&"space_picture", s.space_picture)
	material.set_shader_parameter(&"hole_center", s.hole_center)
	material.set_shader_parameter(&"hole_radius", s.hole_radius)
	material.set_shader_parameter(&"swirl_speed", s.swirl_speed)
	material.set_shader_parameter(&"streak_violet", s.streak_violet)
	material.set_shader_parameter(&"streak_red", s.streak_red)
	material.set_shader_parameter(&"streak_white", s.streak_white)
	return material


func _add_flash() -> void:
	_flash = ColorRect.new()
	_flash.size = Stage.VIEW_SIZE
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.z_index = FLASH_Z
	_stage.add_child(_flash)


func _flash_screen(strength: float, time: float) -> void:
	if not is_instance_valid(_flash):
		return
	_flash.color.a = strength
	create_tween().tween_property(_flash, "color:a", 0.0, time).set_ease(Tween.EASE_OUT)


func _set_burst(value: float) -> void:
	_set_param(value, &"burst")


func _set_whiten(value: float) -> void:
	_set_param(value, &"whiten")
	_set_atmosphere_alpha(1.0 - value)


func _set_collapse(value: float) -> void:
	_set_param(value, &"collapse")
	_set_atmosphere_alpha(value)
	if value > 0.85:
		_set_shadows(true)


## (value first so tween_method can bind the name after it.)
func _set_param(value: float, param: StringName) -> void:
	if is_instance_valid(_layer):
		(_layer.material as ShaderMaterial).set_shader_parameter(param, value)


## The stage's petals and embers fade out with the white and come back with the stage.
func _set_atmosphere_alpha(alpha: float) -> void:
	if not is_instance_valid(_stage):
		return
	for child in _stage.get_children():
		if child is AtmosphereLayer:
			(child as CanvasItem).modulate.a = alpha


## The stage's moving background is hidden behind the void: pause it there.
func _pause_stage_video(paused: bool) -> void:
	if not is_instance_valid(_stage):
		return
	for child in _stage.get_children():
		var video := child as VideoStreamPlayer
		if video != null and video.visible and video != _video:
			video.paused = paused


## No floor in space, so no shadows.
func _set_shadows(shown: bool) -> void:
	for item: Variant in [_caster, _target]:
		if is_instance_valid(item):
			for child in (item as Node).get_children():
				if child is FighterShadow:
					(child as CanvasItem).visible = shown


func _warm_up() -> void:
	var probe := ColorRect.new()
	probe.size = Vector2.ONE
	probe.modulate.a = WARM_UP_ALPHA
	probe.material = _space_material()
	(probe.material as ShaderMaterial).set_shader_parameter(&"burst", 0.5)
	var streams := LightStreams.new()
	var ring := LightRing.new()
	ring.big = true
	var probes: Array[CanvasItem] = [probe, streams, ring]
	for item in probes:
		item.modulate.a = WARM_UP_ALPHA
		_stage.add_child(item)
	_later(WARM_UP_TIME, func() -> void:
		for item in probes:
			if is_instance_valid(item):
				item.queue_free())


## Runs an action a little later, unless the stage has been taken away by then.
func _later(seconds: float, action: Callable) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.autostart = true
	timer.wait_time = seconds
	timer.timeout.connect(action)
	timer.timeout.connect(timer.queue_free)
	_stage.add_child(timer)


func _sprite_of(fighter: Fighter) -> AnimatedSprite2D:
	return fighter.get_node(^"Sprite") as AnimatedSprite2D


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
