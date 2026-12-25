@icon("res://addons/MDS25D/icons/mds25d_air_jump_state.svg")
class_name MDS25DAirJumpState
extends MDSPlayerJumpState
## A jump in the air at any moment, also while the player still rises: MDS's own jump state can't
## follow itself, so its air jump waits until the player falls. Add it under the player's
## StateMachine, named AirJump: a 3D model's AirJump clip then shows it (a flip, a beat of wings).
## Needs the [code]double_jump[/code] ability and spends the same air jumps.

func _init() -> void:
	required_ability = "double_jump"
	trigger = Trigger.AIR
	priority = 26 # before Jump (25), which would play the jump from the ground
	animation = &"jump"

func can_enter() -> bool:
	return player != null and player.has_ability(required_ability) and player.air_jumps_left > 0 and not player.can_ground_jump() \
			and player.pressed("jump", player.config.jump_buffer_time) and (player.get_body_height() >= 1.0 or player.can_stand())
