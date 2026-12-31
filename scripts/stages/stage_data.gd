@tool
class_name StageData
extends Resource
## Everything that makes one stage different from another.
## All positions are pixels in the 1920x1080 stage picture.

# Setters call emit_changed() so the editor redraws while a value is being tuned.
@export var display_name: String = "":
	set(value):
		display_name = value
		emit_changed()
@export var background: Texture2D:
	set(value):
		background = value
		emit_changed()
## White leaves the picture as painted. A darker colour helps fighters and fire stand out.
@export var background_tint: Color = Color.WHITE:
	set(value):
		background_tint = value
		emit_changed()

@export_group("Moving background")
## Optional looping video of the same picture (made by tools/make_stage_loop.py). It is drawn
## over the painting only where background_loop_mask is white, so only the parts that really
## move (lanterns, a bridge...) come from the softer video. Off with the other stage effects (F4).
@export var background_loop: VideoStream:
	set(value):
		background_loop = value
		emit_changed()
@export var background_loop_mask: Texture2D:
	set(value):
		background_loop_mask = value
		emit_changed()
## Optional: white where the picture shows falling water (made by tools/make_water_mask.py).
## The painted water then flows down by itself, without a video. Off with F4 too.
@export var water_mask: Texture2D:
	set(value):
		water_mask = value
		emit_changed()

@export_group("Fighting floor")
## Height of the line the fighters' feet stand on.
@export var floor_y: float = 950.0:
	set(value):
		floor_y = value
		emit_changed()
@export var left_limit: float = 150.0:
	set(value):
		left_limit = value
		emit_changed()
@export var right_limit: float = 1770.0:
	set(value):
		right_limit = value
		emit_changed()

@export_group("Start points")
@export var left_start_x: float = 640.0:
	set(value):
		left_start_x = value
		emit_changed()
@export var right_start_x: float = 1280.0:
	set(value):
		right_start_x = value
		emit_changed()

@export_group("Mood")
## Floating effects (embers, petals, mist...), drawn in order.
@export var atmosphere: Array[StageAtmosphere] = []:
	set(value):
		atmosphere = value
		emit_changed()
## Multiplies the fighters' colours so they sit in the stage's light. White = as painted.
@export var fighter_tint: Color = Color.WHITE:
	set(value):
		fighter_tint = value
		emit_changed()
## Light caught on the fighters' outlines (top and sides). Alpha = strength; 0 = none.
@export var rim_light: Color = Color(1.0, 1.0, 1.0, 0.0):
	set(value):
		rim_light = value
		emit_changed()

@export_group("Sound")
## A looping background sound (wind, rumble...). Empty = silence.
@export var ambience: AudioStream
@export_range(-40.0, 6.0) var ambience_volume_db: float = -6.0
## The fight music.
@export var music: AudioStream
