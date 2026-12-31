class_name StageAtmosphere
extends Resource
## One cheap floating effect for a stage: embers, petals, mist or glowing motes.
## A stage lists the ones it wants in its StageData; each can be switched off on its own.

enum Kind {
	EMBERS,  ## glowing sparks that rise, wobble and flicker
	PETALS,  ## small petals that fall, sway and spin
	MIST,    ## big soft patches drifting slowly sideways
	MOTES,   ## soft glowing dots that float gently and pulse
}

@export var kind: Kind = Kind.EMBERS
@export var enabled: bool = true
@export_range(1, 200) var count: int = 30
@export var color: Color = Color(1.0, 0.6, 0.25, 0.9)
## Smallest and largest size, in stage pixels.
@export var size_range: Vector2 = Vector2(2.0, 5.0)
## Movement speed, pixels per second.
@export var speed: float = 60.0
## Where the effect lives, in stage pixels (things that drift out come back on the other side).
@export var area: Rect2 = Rect2(0.0, 0.0, 1920.0, 1080.0)
## Drawn in front of the fighters instead of behind them. Keep these few and faint.
@export var in_front: bool = false
## Glowing kinds add light instead of covering what is behind them.
@export var glow: bool = true
