class_name ArcadeLadder
extends Resource
## The arcade mode: a row of fights, each harder than the last.

@export var steps: Array[ArcadeStep] = []


## Fills in the plan for the fight it stands at.
func prepare(plan: FightPlan, roster: Array[FighterEntry]) -> void:
	var step := steps[plan.arcade_step]
	plan.opponent = plan.player if step.mirror else (plan.player + 1) % roster.size()
	plan.stage = step.stage
	plan.level = step.level
	plan.heading = step.heading
	var entry := roster[plan.opponent]
	plan.opponent_palette = step.palette
	plan.opponent_name = entry.display_name
	if step.opponent_name != "":
		plan.opponent_name = step.opponent_name % entry.display_name if step.opponent_name.contains("%s") \
				else step.opponent_name


func is_last(plan: FightPlan) -> bool:
	return plan.arcade_step >= steps.size() - 1
