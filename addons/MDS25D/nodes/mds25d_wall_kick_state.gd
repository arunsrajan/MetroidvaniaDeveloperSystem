@icon("res://addons/MDS25D/icons/mds25d_wall_kick_state.svg")
class_name MDS25DWallKickState
extends MDSPlayerState
## A wall jump that comes a moment late still counts: the player lets go of a wall (or steers away
## from it) and presses jump within [member grace] seconds. Without it that press does nothing, or
## opens the glider. Add it under the player's StateMachine; it hands over to WallJump at once.

## How long (s) after leaving a wall a press still kicks off it.
@export_range(0.0, 0.4, 0.01) var grace := 0.12

var _side := 0      ## the wall touched last
var _left := 0.0    ## of the grace, s

func _init() -> void:
	required_ability = "wall_jump"
	trigger = Trigger.AIR
	priority = 40 # before a wall slide, a glide and an air jump

func _physics_process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	if not player or not player.is_inside_tree():
		return
	if player.is_on_floor():
		_left = 0.0
	elif machine and machine.get_state() == &"WallJump":
		_left = 0.0
	elif machine and machine.get_state() in [&"WallSlide", &"WallCling"]:
		_side = player.wall_side() if player.wall_side() != 0 else _side
		_left = grace

func can_enter() -> bool:
	return super() and _left > 0.0 and _side != 0 and not player.is_on_floor() and player.pressed("jump", player.config.jump_buffer_time)

func enter(_previous: StringName, _data: Dictionary) -> void:
	_left = 0.0
	machine.force(&"WallJump", {"side": _side})
