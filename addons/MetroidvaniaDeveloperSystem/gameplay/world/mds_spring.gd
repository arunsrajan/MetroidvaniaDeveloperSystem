@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_spring.svg")
class_name MDSSpring
extends Area2D
## A spring pad on the floor: the player who lands or walks on it is launched [member height] px
## up, with the gravity of its [MDSMovementConfig] ([method MDSMovementConfig.launch_velocity]),
## so the rise is the one the Inspector's jump preview shows for a jump that high. Holding jump at
## the top carries it a little higher, as for a jump. The launch gives back air jumps and air
## dashes. The node stands on the floor (its origin is the middle of its bottom).
##
## [MDSRoomCheck] counts it as an extra jump of [member height] from where it stands.

signal launched(body: Node2D)

## How high it launches the player (px above it).
@export var height := 320.0
@export var size := Vector2(48, 16):
	set(v):
		size = v.max(Vector2(8, 4))
		queue_redraw()
@export var color := Color(0.85, 0.45, 0.35):
	set(v):
		color = v
		queue_redraw()

var _squash := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	collision_layer = 0
	collision_mask = MDSGameplaySetup.bit("player")
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.position = Vector2(0, -size.y * 0.5)
	add_child(cs)
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if body is MDSPlayer and (body as MDSPlayer).velocity.y >= -1.0:
		launch(body)

## Launches [param player] up by [member height].
func launch(player: MDSPlayer) -> void:
	player.velocity.y = -player.config.launch_velocity(height)
	player.air_dashes_left = player.config.air_dashes
	player.air_jumps_left = player.config.max_air_jumps if player.has_ability("double_jump") else 0
	if player.machine and player.machine.has_state(&"Jump"):
		player.machine.force(&"Jump", {"keep_velocity": true})
	_squash = 0.15
	launched.emit(player)
	queue_redraw()

func _process(delta: float) -> void:
	if _squash > 0.0:
		_squash -= delta
		queue_redraw()

## Its area (node-local), for the Room view's handles.
func get_effect_rect() -> Rect2:
	return Rect2(-size.x * 0.5, -size.y, size.x, size.y)

## For [MDSRoomCheck]: where the launch starts (node-local) and how high it goes.
func room_check_launch() -> Dictionary:
	return {"feet": Vector2(0, -size.y), "height": height}

func platform_kind() -> String:
	return "spring"

func _draw() -> void:
	var h := size.y * (0.5 if _squash > 0.0 else 1.0)
	draw_rect(Rect2(-size.x * 0.5, -3.0, size.x, 3.0), color.darkened(0.4))
	var coils := 3
	for i in coils:
		var y0 := -3.0 - (h - 6.0) * i / coils
		var y1 := -3.0 - (h - 6.0) * (i + 1) / coils
		draw_line(Vector2(-size.x * 0.3, y0), Vector2(size.x * 0.3, y1), Color(0.8, 0.8, 0.82), 2.0)
	draw_rect(Rect2(-size.x * 0.5, -h, size.x, 3.0), color)
	if Engine.is_editor_hint():
		draw_line(Vector2(0, -h), Vector2(0, -h - height), Color(color, 0.35), 1.0)
		draw_line(Vector2(-8, -h - height), Vector2(8, -h - height), Color(color, 0.6), 2.0)
