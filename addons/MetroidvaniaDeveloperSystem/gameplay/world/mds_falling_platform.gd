@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_falling_platform.svg")
class_name MDSFallingPlatform
extends MDSPlatform
## A platform that drops: [member delay] seconds after the player lands on it, it falls (speeding
## up to [member max_fall_speed]) for [member fall_distance] px, carrying whoever stands on it, then
## vanishes, and is back in its place [member respawn_time] seconds later (0: not until the room
## loads again). Nothing is saved. [MDSRoomCheck] counts it as a floor where it is placed.

signal fell
signal restored

## Seconds between landing on it and its fall.
@export var delay := 0.4
## How fast it speeds up (px/s²).
@export var fall_acceleration := 1400.0
@export var max_fall_speed := 700.0
## How far it falls before it vanishes (px).
@export var fall_distance := 640.0
## Seconds until it is back (0: not until the room loads again).
@export var respawn_time := 3.0

enum State { WAITING, SHAKING, FALLING, GONE }
var state: State = State.WAITING
var _left := 0.0
var _speed := 0.0
var _origin := Vector2.ZERO

func _ready() -> void:
	super()
	_origin = position

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	match state:
		State.WAITING:
			if is_stood_on():
				state = State.SHAKING
				_left = delay
		State.SHAKING:
			_left -= delta
			shake = Vector2(randf_range(-1.5, 1.5), 0.0)
			if _left <= 0.0:
				shake = Vector2.ZERO
				state = State.FALLING
				_speed = 0.0
				fell.emit()
		State.FALLING:
			_speed = minf(_speed + fall_acceleration * delta, max_fall_speed)
			position.y += _speed * delta
			if position.y - _origin.y >= fall_distance:
				state = State.GONE
				_left = respawn_time
				set_solid(false)
				visible = false
		State.GONE:
			if respawn_time <= 0.0:
				return
			_left -= delta
			if _left <= 0.0:
				position = _origin
				if player_inside():
					return
				visible = true
				set_solid(true)
				state = State.WAITING
				restored.emit()

func platform_kind() -> String:
	return "falling"
