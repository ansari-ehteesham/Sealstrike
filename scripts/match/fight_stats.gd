class_name FightStats
extends RefCounted
## Counts what each side did in a match, for the results screen. Index 0 = left, 1 = right.

var hits: Array[int] = [0, 0]
var damage: Array[int] = [0, 0]
var best_combo: Array[int] = [0, 0]
var arts: Array[int] = [0, 0]


func watch(left: Fighter, right: Fighter) -> void:
	# A hit on the right fighter is the left one's work.
	right.got_hit.connect(_on_hit.bind(right, 0))
	left.got_hit.connect(_on_hit.bind(left, 1))


func _on_hit(_attack: AttackData, combo: int, victim: Fighter, side: int) -> void:
	if victim.last_damage <= 0:
		return
	hits[side] += 1
	damage[side] += victim.last_damage
	best_combo[side] = maxi(best_combo[side], combo)
