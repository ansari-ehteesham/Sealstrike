class_name FightPlan
extends RefCounted
## What the next fight is: who, where, against whom. The menus fill it in, the fight screen
## builds it.

enum Kind { VERSUS, ARCADE, TWO_PLAYERS, PRACTICE }

var kind: Kind = Kind.VERSUS
## Indexes into the roster, the stage list and the computer levels.
var player: int = 0
var opponent: int = 1
var stage: int = 0
var level: int = 1
## ARCADE: which fight of the ladder (0 = first), and the time used so far in seconds.
var arcade_step: int = 0
var arcade_time: float = 0.0
## Filled in by the ladder: another name and colours for the opponent.
var opponent_name: String = ""
var opponent_palette: FighterPalette
var heading: String = ""


func is_match() -> bool:
	return kind != Kind.PRACTICE


func has_computer() -> bool:
	return kind == Kind.VERSUS or kind == Kind.ARCADE
