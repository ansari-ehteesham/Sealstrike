extends Resource
## DRAFT. One step of the Realm Seal combo, like one line of a film script.
##   STEP_FRONT  - vanish in ink, reappear close in front of the opponent
##   STEP_BEHIND - vanish in ink, reappear close behind the opponent (they turn to face you)
##   STEP_AWAY   - vanish in ink, reappear far away (before the finisher)
##   PUNCH / FOLLOW_UP / KICK - the caster's own punch, its follow-up (the hook) or kick
##   FINISHER    - giant crossed brush strokes, the red stamp, and the opponent is thrown down

enum Action { STEP_FRONT, STEP_BEHIND, STEP_AWAY, PUNCH, FOLLOW_UP, KICK, FINISHER }

@export var action: Action = Action.PUNCH
## Damage of this hit (attacks and the finisher only).
@export var damage: int = 2
## Quick = the fast flurry version of the attack, with afterimages.
@export var quick: bool = false
