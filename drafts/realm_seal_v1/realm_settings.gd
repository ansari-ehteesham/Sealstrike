extends Resource
## DRAFT of the Realm Seal ultimate "Inkbound Scroll". Every number of the move, so it can be
## tuned without touching code. Times are in seconds, distances in stage pixels.

@export var display_name: String = "Inkbound Scroll"

@export_group("Spirit meter")
@export var spirit_max: float = 100.0
@export var spirit_per_second: float = 2.0
@export var spirit_per_hit_landed: float = 8.0
@export var spirit_per_hit_taken: float = 6.0
@export var spirit_per_block: float = 2.0

@export_group("Opening (both fighters stand still)")
## The caster's glow before the ink starts.
@export var intro_hold_time: float = 0.95
## Ink spreads in from the screen edges and from the caster's feet.
@export var ink_in_time: float = 1.0
## Share of ink_in_time the brush circle takes to close around both fighters.
@export var circle_share: float = 0.6
## The red seal stamp lands while the screen is all ink.
@export var stamp_time: float = 0.4
## The ink washes away from the middle, showing the scroll arena.
@export var reveal_time: float = 0.55

@export_group("The combo (plays by itself)")
## The steps, in order: ink-steps, attacks and the finisher (see combo_step.gd).
@export var steps: Array[Resource] = []
## How long the caster is gone during an ink-step.
@export var ink_step_time: float = 0.1
## Gap kept from the opponent when stepping in: this much inside the attack's reach.
@export var reach_margin: float = 30.0
## Where the caster lands for the finisher, measured from the opponent.
@export var away_gap: float = 520.0
## Combo hits keep the opponent reeling: long flinch, hardly any slide.
@export var hit_stun_frames: int = 40
@export var hit_knockback: float = 6.0
## Quick attacks (the flurry) play their wind-up and recovery this much faster.
@export var quick_speed: float = 2.5
## A short pause after every step, so each hit reads.
@export var step_pause: float = 0.06
## How long the opponent stays pinned if they never get hit (safety limit for the whole combo).
@export var combo_time_limit: float = 8.0

@export_group("Finisher")
## The two giant brush strokes crossing over the opponent.
@export var x_slash_time: float = 0.45
## The stamp on the opponent's chest.
@export var finisher_stamp_time: float = 0.5
## Base for the finisher hit (its damage comes from the finisher step).
@export var finisher_attack: Resource
## How long the opponent lies on the floor before getting up.
@export var lie_time: float = 0.5

@export_group("Ending")
## The scroll burns away from the middle like paper on fire, in three parts: the hole opens
## quickly, lingers while the burnt scroll frames the fighters, then the last edges burn off.
@export var burn_open_time: float = 0.6
@export var burn_linger_time: float = 0.9
@export var burn_finish_time: float = 0.6
## How far the burn has got (0..1) when lingering starts and ends.
@export_range(0.0, 1.0) var burn_linger_from: float = 0.5
@export_range(0.0, 1.0) var burn_linger_to: float = 0.6

@export_group("Look")
## The painted arena. Empty = a placeholder painted by the shader.
@export var arena_picture: Texture2D
## How the opponent looks while "made of ink": grey amount and a thin outline colour (alpha = strength).
@export_range(0.0, 1.0) var opponent_grey: float = 0.85
@export var opponent_outline: Color = Color(0.85, 0.12, 0.08, 0.9)
## Glow on the caster's outline during the opening and the finisher.
@export var caster_glow: Color = Color(0.95, 0.2, 0.1, 1.0)
@export var ink_color: Color = Color(0.05, 0.05, 0.07)
@export var paper_color: Color = Color(0.93, 0.89, 0.8)
@export var paper_shadow: Color = Color(0.78, 0.72, 0.6)
@export var seal_red: Color = Color(0.82, 0.13, 0.09)
## The edge of the scroll glows like a burning paper edge while it clears.
@export var burn_color: Color = Color(1.0, 0.55, 0.15)
