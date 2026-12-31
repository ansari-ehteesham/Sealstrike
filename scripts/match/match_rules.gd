class_name MatchRules
extends Resource
## How a match is played, as data. Times are in real seconds.

## Rounds needed to win the match (2 = best of 3).
@export var rounds_to_win: int = 2
## Length of a round. When it runs out, the fighter with more health (as a share) wins it.
@export var round_time: int = 60
## "ROUND 1" stays up this long, then "FIGHT!" this long while the fighters are let go.
@export var round_intro_time: float = 1.2
@export var fight_text_time: float = 0.7
## After a knock-out or time-up: how long until the screen fades to the next round.
@export var round_end_time: float = 3.0
## How long after the knock-out the winner strikes a pose (part of round_end_time).
@export var celebrate_after: float = 1.4
## Fade to black and back between rounds.
@export var fade_time: float = 0.3
## After the winner is shown, wait this long before "Press Enter to play again".
@export var match_end_time: float = 1.5
## Practice mode: after a knock-out, health refills after this long.
@export var practice_refill_time: float = 3.0
