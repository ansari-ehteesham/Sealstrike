class_name FighterStats
extends Resource
## Numbers that make one fighter feel different from another.
## Distances are pixels in the 1920x1080 game view, times are seconds.

@export var max_health: int = 100
@export var walk_forward_speed: float = 260.0
## Fighters usually step back a little slower than they step in.
@export var walk_back_speed: float = 200.0
## Half the fighter's body width; stops the body poking past the stage walls.
@export var body_half_width: float = 70.0

@export_group("Jump")
## How high the feet rise at the top of the jump.
@export var jump_height: float = 260.0
## Time from leaving the ground to landing.
@export var jump_air_time: float = 0.75
@export var jump_forward_speed: float = 320.0
@export var jump_back_speed: float = 260.0
## Crouch before leaving the ground (the jump can't be seen coming if this is too short).
@export var takeoff_time: float = 0.1
## Knees bent after landing before the fighter can act again.
@export var landing_time: float = 0.1

@export_group("Crouch")
## How long the half-way pose shows when going down or standing up.
@export var crouch_change_time: float = 0.06

@export_group("Dash")
## Double-tap toward the opponent: a quick burst forward. Away: a short hop back.
@export var dash_distance: float = 230.0
@export var dash_time: float = 0.22
@export var back_dash_distance: float = 170.0
@export var back_dash_time: float = 0.24
## The walk cycle plays this many times faster during a dash.
@export var dash_animation_speed: float = 2.6

@export_group("Block")
## Holding back only raises the guard while the opponent attacks within this distance;
## further away it is just a walk backwards.
@export var guard_range: float = 450.0

@export_group("Knockdown")
## The knock-out blow throws the fighter back this far, in a low arc this high, then he
## lies on the floor until the practice refill lets him get up.
@export var knockdown_distance: float = 220.0
@export var knockdown_height: float = 90.0
## Time in the air before the back hits the floor, then time on the "slam" pose.
@export var knockdown_air_time: float = 0.4
@export var knockdown_slam_time: float = 0.2
## The "knockdown" animation is three parts in a row: poses shown while flying, poses shown
## while the back slams and slides, then the poses of settling onto the floor (the rest).
## One fly and one slam pose suits a three-picture knockdown.
@export var knockdown_fly_poses: int = 1
@export var knockdown_slam_poses: int = 1
## Time to step through the settling poses after the slide; the last one then stays.
@export var knockdown_settle_time: float = 0.0
## Extra-long hit-stop on the knock-out blow, so it reads as the final hit.
@export var knockdown_hit_stop_frames: int = 14
## How long each of the get-up poses shows.
@export var get_up_pose_time: float = 0.2

@export_group("Hurtbox")
## Where the fighter can be hit, in pixels from the feet, facing right.
@export var stand_hurtbox: Rect2 = Rect2(-60, -440, 120, 440)
## Lower box while crouching, so high attacks pass over.
@export var crouch_hurtbox: Rect2 = Rect2(-60, -300, 120, 300)


## Upward speed at take-off that reaches jump_height in half of jump_air_time.
func jump_launch_speed() -> float:
	return 4.0 * jump_height / jump_air_time


func jump_gravity() -> float:
	return 8.0 * jump_height / (jump_air_time * jump_air_time)
