@tool
class_name StageGuides
extends Node2D
## Shows the invisible rules of a stage: floor line, side limits and start points.

const FLOOR_COLOR := Color(0.2, 1.0, 0.5)
const LIMIT_COLOR := Color(1.0, 0.25, 0.25)
const START_COLOR := Color(1.0, 0.85, 0.2)
const LINE_WIDTH := 4.0
const LIMIT_HEIGHT := 450.0
const START_RADIUS := 18.0


func _draw() -> void:
	var stage := get_parent() as Stage
	if stage == null or stage.data == null:
		return
	var data: StageData = stage.data
	var floor_y: float = data.floor_y

	draw_line(Vector2(0.0, floor_y), Vector2(Stage.VIEW_SIZE.x, floor_y), FLOOR_COLOR, LINE_WIDTH)
	for limit_x: float in [data.left_limit, data.right_limit]:
		draw_line(Vector2(limit_x, floor_y - LIMIT_HEIGHT), Vector2(limit_x, floor_y),
				LIMIT_COLOR, LINE_WIDTH)
	for start_x: float in [data.left_start_x, data.right_start_x]:
		draw_circle(Vector2(start_x, floor_y), START_RADIUS, START_COLOR)
