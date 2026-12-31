class_name AttackData
extends Resource
## One attack, as data, so it can be tuned without touching code.
## Times are in game frames: one physics step, 60 per second.
##
##   startup (can't hit yet) -> active (hitbox on) -> recovery (open to a counter)

## Animation in the fighter's SpriteFrames that holds this attack's poses.
@export var animation: StringName = &"punch"
## The pose (counting from 0) where the strike lands. Poses before it play during startup,
## poses after it during recovery.
@export var strike_pose: int = 2
@export var startup_frames: int = 4
@export var active_frames: int = 3
@export var recovery_frames: int = 8
@export var damage: int = 5
## How long the fighter who gets hit cannot act (counted after the hit-stop).
@export var hit_stun_frames: int = 12
## Which flinch the target shows when hit standing: snapped back (face) or doubled over
## (stomach). A crouching target always shows its crouching flinch.
@export_enum("Face", "Stomach") var hurt_pose: int = 0
## Both fighters freeze this long when the hit lands, which makes it feel heavy.
@export var hit_stop_frames: int = 5
## How far the fighter who gets hit slides back, in pixels.
@export var knockback: float = 20.0
## When blocked: how long the defender stays stuck in the guard, how far they slide back,
## and how much damage still gets through (0 = none).
@export var block_stun_frames: int = 8
@export var block_pushback: float = 15.0
@export var chip_damage: int = 0
## Where the strike can land, in pixels from the feet, for a fighter facing right.
@export var hitbox: Rect2 = Rect2(90, -385, 70, 55)
## How far the fighter steps forward during startup, so short attacks still reach.
@export var step_forward: float = 0.0
## How hard the hit looks: camera shake (0 = none, 1 = the most) and the size of the spark.
@export_range(0.0, 1.0) var shake: float = 0.2
@export var spark_size: float = 1.0
## Leaves fading afterimages while it strikes (for the big swings).
@export var trail: bool = false

@export_group("Sound")
## Played when the attack starts (the swing through the air).
@export var swing_sound: AudioStream
## Played when it lands on the body.
@export var hit_sound: AudioStream
## Attack that follows when the same button is pressed again before this one ends (a combo).
## It starts as soon as this attack's active frames are over.
@export var follow_up: AttackData


func total_frames() -> int:
	return startup_frames + active_frames + recovery_frames


func is_active(frame: int) -> bool:
	return frame >= startup_frames and frame < startup_frames + active_frames


## Which pose to show on a given frame of the attack, spreading the startup and recovery
## poses evenly over their frames.
func pose_at(frame: int, pose_count: int) -> int:
	if frame < startup_frames:
		return frame * strike_pose / startup_frames
	if is_active(frame):
		return strike_pose
	var poses_after := pose_count - strike_pose - 1
	if poses_after <= 0:
		return strike_pose
	var into_recovery := frame - startup_frames - active_frames
	return strike_pose + 1 + mini(into_recovery * poses_after / recovery_frames, poses_after - 1)
