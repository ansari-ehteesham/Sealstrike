class_name CpuDifficulty
extends Resource
## How well the computer opponent plays. One file per level in data/cpu/.
## Chances are 0..1; times are seconds.

@export var display_name: String = "Normal"
## Time between seeing an attack start and reacting to it. Below about 0.1 s it can block
## a jab on reaction; above 0.25 s it only blocks what it guessed was coming.
@export var reaction_time: float = 0.18
## How often it makes a new plan (walk in, attack, step back...).
@export var think_interval: float = 0.2
## Chance to guard when it sees an attack coming in time.
@export_range(0.0, 1.0) var block_chance: float = 0.55
## When guarding against a jab, chance to crouch under it instead (a crouch dodges jabs).
@export_range(0.0, 1.0) var duck_chance: float = 0.2
## Chance to attack when the opponent is in reach.
@export_range(0.0, 1.0) var aggression: float = 0.6
## Chance to follow a jab with the hook (J J).
@export_range(0.0, 1.0) var combo_chance: float = 0.4
## Chance to hit back when the opponent misses or ends an attack nearby.
@export_range(0.0, 1.0) var punish_chance: float = 0.4
## Chance to jump in from far away instead of walking.
@export_range(0.0, 1.0) var jump_in_chance: float = 0.1
## Chance to dash in from far away (a double tap) instead of walking.
@export_range(0.0, 1.0) var dash_in_chance: float = 0.2
## Chance to step back for a moment when close (to make the opponent whiff).
@export_range(0.0, 1.0) var retreat_chance: float = 0.2
## Chance to guard when the opponent jumps at it.
@export_range(0.0, 1.0) var anti_air_chance: float = 0.35
## Each time it thinks: chance to use a seal art that fits the moment, and to fire a full ultimate.
@export_range(0.0, 1.0) var art_chance: float = 0.2
@export_range(0.0, 1.0) var ultimate_chance: float = 0.12
## Chance to guard a bolt or step off a mark on the floor in time.
@export_range(0.0, 1.0) var art_defence: float = 0.5
