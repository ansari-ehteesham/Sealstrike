class_name SealArt
extends Resource
## One seal art (a small special move), as data. A fighter has three; each costs Spirit.
##   BOLT   - flies along the floor to the opponent; block it, jump it, or meet it with a gust
##   STRIKE - marks the floor under the opponent, then hits there a moment later; step away
##   GUST   - a burst of wind round the caster that shoves the opponent off and blows bolts away

enum Shape { BOLT, STRIKE, GUST }
enum Element { FIRE, WATER, LIGHTNING, WIND }

@export var display_name: String = ""
@export var shape: Shape = Shape.BOLT
@export var element: Element = Element.FIRE
## Spirit it costs (the full bar is 100).
@export var cost: float = 25.0
## The caster's own movement: pose, wind-up and recovery. It never touches anybody itself.
@export var cast: AttackData
## Where the hands are in that pose (from the feet, facing right): the glow gathers there.
@export var hands: Vector2 = Vector2(85.0, -330.0)
## What it does to whoever it reaches.
@export var hit: AttackData
@export var cast_sound: AudioStream

@export_group("Shape")
## BOLT: pixels per second. STRIKE: seconds between the mark and the hit is in delay.
@export var speed: float = 950.0
@export var delay: float = 0.5
## BOLT: half its size. STRIKE and GUST: how far to each side it reaches.
@export var radius: float = 70.0

@export_group("Painting")
## Hand-painted pictures of the effect, shown one after another. Empty = it is drawn in code.
@export var paintings: Array[Texture2D] = []
@export var paintings_per_second: float = 14.0
## The point of the painting that sits on the effect's position (0..1): the head of a bolt,
## the foot of a pillar, the inner edge of a gust.
@export var painting_anchor: Vector2 = Vector2(0.5, 1.0)
## Height of the painting on screen, in pixels.
@export var painting_height: float = 300.0

@export_group("Colours")
@export var inner: Color = Color(1.0, 0.95, 0.75)
@export var middle: Color = Color(1.0, 0.55, 0.12)
@export var outer: Color = Color(0.85, 0.12, 0.05)
