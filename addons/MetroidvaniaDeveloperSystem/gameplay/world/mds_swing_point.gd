@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_swing_point.svg")
class_name MDSSwingPoint
extends Node2D
## A pole, bar or rope the player swings on: with the [code]swing[/code] ability, hands coming
## within [member MDSMovementConfig.swing_catch] px of it in the air catch it, and the player
## swings below it like a pendulum (the Swing state). Left and right pump the swing, jump lets go
## with the swing's speed and a push up, down drops off. A [constant Kind.BAR] holds the player
## close (arms' length), a [constant Kind.ROPE] [member length] px below. A marker: nothing is
## saved.

enum Kind { BAR, ROPE }

@export var enabled := true:
	set(v):
		enabled = v
		queue_redraw()
@export var kind: Kind = Kind.BAR:
	set(v):
		kind = v
		queue_redraw()
## A rope's length, from the point to the hands, px. A bar has none: the hands are on it.
@export_range(0.0, 600.0, 1.0) var length := 140.0:
	set(v):
		length = v
		queue_redraw()
## A bar's width, as drawn, px.
@export var width := 56.0:
	set(v):
		width = v
		queue_redraw()
@export var color := Color(0.78, 0.66, 0.42)

func _init() -> void:
	add_to_group(&"mds_swing_point")

## The distance from the point to where the hands hold, px.
func hold_length() -> float:
	return length if kind == Kind.ROPE else 0.0

func _draw() -> void:
	var c := color if enabled else Color(color, 0.35)
	if kind == Kind.BAR:
		draw_line(Vector2(-width * 0.5, 0), Vector2(width * 0.5, 0), c, 5.0)
		draw_circle(Vector2(-width * 0.5, 0), 4.0, c.darkened(0.3))
		draw_circle(Vector2(width * 0.5, 0), 4.0, c.darkened(0.3))
		return
	draw_circle(Vector2.ZERO, 6.0, c.darkened(0.3))
	if Engine.is_editor_hint() or not _held:
		draw_line(Vector2.ZERO, Vector2(0, length), c, 3.0)
		draw_circle(Vector2(0, length), 4.0, c)

## Whether a player hangs on it now (a rope is then drawn by the Swing state).
var _held := false:
	set(v):
		_held = v
		queue_redraw()
