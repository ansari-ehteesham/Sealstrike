class_name ArcadeStep
extends Resource
## One fight of the arcade ladder.

@export var heading: String = "FIRST TRIAL"
## On = you fight your own fighter in other colours; off = the other one.
@export var mirror: bool = false
@export var stage: int = 0
@export var level: int = 0
## Empty = the fighter's own name. "%s" is replaced by it ("Shadow %s").
@export var opponent_name: String = ""
## Empty = the fighter's second colours in a mirror match, else its normal ones.
@export var palette: FighterPalette
