@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_crumbling_platform.svg")
class_name MDSCrumblingPlatform
extends MDSPlatform
## A platform that crumbles: stood on, it shakes for [member shake_time] seconds, then breaks
## (it can't be stood on and only its outline shows) and comes back [member respawn_time] seconds
## later, once the player is clear of it (0: not until the room loads again). Nothing is saved.
## [MDSRoomCheck] counts it as a floor: it is whole when the room loads, so it can be used once.

signal crumbled
signal restored

## Seconds it shakes once stood on before it breaks.
@export var shake_time := 0.5
## Seconds until it comes back after breaking (0: not until the room loads again).
@export var respawn_time := 3.0

enum State { WHOLE, SHAKING, BROKEN }
var state: State = State.WHOLE
var _left := 0.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	match state:
		State.WHOLE:
			if is_stood_on():
				state = State.SHAKING
				_left = shake_time
		State.SHAKING:
			_left -= delta
			shake = Vector2(randf_range(-2.0, 2.0), randf_range(-1.0, 1.0))
			if _left <= 0.0:
				crumble()
		State.BROKEN:
			if respawn_time <= 0.0:
				return
			_left -= delta
			if _left <= 0.0 and not player_inside():
				restore()

## Breaks it now.
func crumble() -> void:
	state = State.BROKEN
	_left = respawn_time
	shake = Vector2.ZERO
	set_solid(false)
	crumbled.emit()

## Makes it whole again.
func restore() -> void:
	state = State.WHOLE
	set_solid(true)
	restored.emit()

func platform_kind() -> String:
	return "crumbling"
