extends Resource
## DRAFT. One step of the Void Realm's free hits, like one line of a film script.
##   WALK_IN   - walk calmly up to the frozen opponent
##   PUNCH / FOLLOW_UP / KICK - the caster's own punch, its follow-up (the hook) or kick
##   PALM      - the finisher: a slow, heavy palm strike that launches the opponent

enum Action { WALK_IN, PUNCH, FOLLOW_UP, KICK, PALM }

@export var action: Action = Action.PUNCH
## Damage of this hit (attacks and the palm only).
@export var damage: int = 3
