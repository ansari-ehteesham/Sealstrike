extends Resource
## DRAFT of the second crossed-fingers ultimate, "Void Realm". Every number of the move, so it
## can be tuned without touching code. Times are in seconds, distances in stage pixels.

@export var display_name: String = "Void Realm"

@export_group("Opening film (the Kling video; empty = the opening drawn in code below)")
## Made by tools/make_void_opening.py: starts white, ink bursts, flight through streaks of
## light, quiet stars, the black hole appears and ends on the space picture.
@export var opening_video: VideoStream
@export var opening_sound: AudioStream
@export var opening_sound_db: float = -2.0
## 1 = as filmed. Above 1 the whole opening is shorter.
@export var opening_video_speed: float = 1.0
## The stage fades to the film's white start this fast.
@export var video_fade_in: float = 0.12
## Moments in the film, in seconds at normal speed:
## the black has swallowed the screen (from here no floor: the fighters float)...
@export var video_fill_at: float = 0.85
## ...the black hole starts to appear...
@export var video_hole_at: float = 2.3
## ...and the film matches the sharp space picture: cross-fade to it.
@export var video_switch_at: float = 3.45
@export var video_crossfade: float = 0.35

@export_group("Opening drawn in code (used when there is no film)")
## The caster's glow before the burst.
@export var intro_hold_time: float = 0.95
## The black burst pops out from behind the caster while the world outside turns white...
@export var burst_pop_time: float = 0.2
@export var burst_pop_size: float = 0.3
## ...then grows slowly, streaks shooting out of it (the moment to read)...
@export var expand_time: float = 0.5
@export var burst_hold_size: float = 0.42
## ...then swallows the whole screen.
@export var burst_fill_time: float = 0.3
@export var whiten_time: float = 0.1
## The light streaks stretch and speed up, as if flying through space.
@export var warp_time: float = 0.35
## The white flash at the end of the flight.
@export var flash_time: float = 0.25
## The void opens from the middle while the streaks fade.
@export var space_time: float = 0.6
## The opponent freezes, overloaded, before the caster starts walking.
@export var overload_time: float = 0.6

@export_group("Free hits (the move plays by itself)")
## The steps, in order (see void_step.gd).
@export var steps: Array[Resource] = []
## The calm walk up to the frozen opponent takes about this long.
@export var walk_time: float = 1.0
## Gap kept from the opponent: this much inside the attack's reach.
@export var reach_margin: float = 30.0
## A short pause after every hit, so each one reads.
@export var step_pause: float = 0.12
## Safety limit for the whole fight part.
@export var fight_time_limit: float = 8.0

@export_group("Finisher")
## The palm strike: the caster's punch, slowed down and held longer.
@export var palm_slow: float = 1.6
@export var palm_hit_stop: int = 16
## Base for the finisher hit (its damage comes from the PALM step).
@export var finisher_attack: Resource
## How long the opponent lies on the floor before getting up.
@export var lie_time: float = 0.6
## Wait after the finisher before the void closes.
@export var after_finisher: float = 0.5

@export_group("Ending")
## The void shrinks into the black hole and the normal stage comes back.
@export var collapse_time: float = 0.9

@export_group("Look")
## The space picture (16:9). Empty = plain dark space painted by the shader.
@export var space_picture: Texture2D
## Where the black hole is in the picture (0..1 across and down) and its radius in pixels
## of the 1920x1080 picture: the swirl turns round it, the collapse falls into it.
@export var hole_center: Vector2 = Vector2(0.4967, 0.2206)
@export var hole_radius: float = 168.0
## How fast the gas disc swirls round the hole.
@export var swirl_speed: float = 0.25
## Light on the fighters' outlines while floating in space, so they stand out on the dark.
@export var space_rim: Color = Color(0.75, 0.8, 1.0, 0.75)
@export var caster_glow: Color = Color(0.85, 0.7, 1.0, 1.0)
## The overloaded opponent flickers between these outline lights.
@export var overload_rim_low: Color = Color(0.6, 0.85, 1.0, 0.4)
@export var overload_rim_high: Color = Color(0.95, 0.98, 1.0, 1.0)
@export var streak_violet: Color = Color(0.6, 0.35, 1.0)
@export var streak_red: Color = Color(1.0, 0.25, 0.45)
@export var streak_white: Color = Color(1.0, 1.0, 1.0)
## Floating: how far and how fast the fighters bob up and down.
@export var float_height: float = 12.0
@export var float_speed: float = 1.4
