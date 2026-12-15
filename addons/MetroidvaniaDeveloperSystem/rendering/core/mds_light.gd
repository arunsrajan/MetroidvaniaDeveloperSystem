@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSLight
extends Node2D
## A soft round light for MDS-SRP's 2D lighting ([MDSLightPass]): it brightens what is around it
## in the Look's ambient light, the glow of a lantern, a glowing mushroom, the player's own light
## in a dark cave. Cheap (computed on the GPU from a list, not drawn): use hundreds. It can
## flicker (a torch), pulse (a heartbeat of light) and cast shadows from occluders (render layer
## 8, Scenes > Rendering > Selection: casts shadows).
##
## [method MDSLights.light_at] tells gameplay how lit a point is ([MDSLightSensitive]).

const GROUP := &"mds_light"

## How far it reaches, in pixels.
@export_range(1.0, 4096.0, 1.0) var radius := 160.0:
	set(v):
		radius = maxf(v, 1.0)
		queue_redraw()
@export var color := Color(1.0, 0.85, 0.6):
	set(v):
		color = v
		queue_redraw()
## Brightness at its middle (1: as bright as full daylight).
@export_range(0.0, 8.0, 0.01) var energy := 1.0
## How it fades toward its edge: 1 a straight fade, 2 soft (most light near the middle), 0.5 a
## broad disc.
@export_range(0.25, 4.0, 0.05) var falloff := 2.0
@export_group("Movement")
## Random flicker, like a flame (0 steady, 1 wild).
@export_range(0.0, 1.0, 0.01) var flicker := 0.0
## Flickers a second (about).
@export_range(0.1, 30.0, 0.1) var flicker_speed := 8.0
## A smooth pulse (0 none, 1 down to nothing).
@export_range(0.0, 1.0, 0.01) var pulse := 0.0
## Pulses a second.
@export_range(0.01, 10.0, 0.01) var pulse_speed := 0.5
## Makes two lights with the same settings flicker differently.
@export var seed := 0
@export_group("Shadows")
## Occluders (render layer 8) block it. Costs more: a Look shadows a few lights at most.
@export var shadows := false
@export_group("Gameplay")
## [method MDSLights.light_at] counts it (how lit a point is for gameplay). Off for light that is
## only for show, like the light around a glowing player, so the player isn't always "in the light".
@export var counts_for_gameplay := true

func _ready() -> void:
	add_to_group(GROUP)

## Its energy at [param time] seconds, with flicker and pulse.
func energy_at(time: float) -> float:
	var e := energy
	if flicker > 0.0:
		var t := time * flicker_speed + float(seed) * 17.31
		var n := 0.5 * sin(t * 1.0) + 0.3 * sin(t * 2.37 + 1.3) + 0.2 * sin(t * 5.13 + 4.1)
		e *= 1.0 - flicker * 0.5 * (n * 0.5 + 0.5)
	if pulse > 0.0:
		e *= 1.0 - pulse * (0.5 - 0.5 * cos(TAU * time * pulse_speed + float(seed)))
	return maxf(e, 0.0)

## How much of its light reaches [param world_point] at [param time] (0 outside).
func light_at(world_point: Vector2, time: float) -> float:
	var s := global_transform.get_scale().abs()
	var r := radius * maxf(s.x, s.y)
	var d := global_position.distance_to(world_point)
	if d >= r:
		return 0.0
	return pow(1.0 - d / r, falloff) * energy_at(time)

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_circle(Vector2.ZERO, radius, Color(color, 0.06))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.6), 1.5)
	draw_circle(Vector2.ZERO, 6.0, Color(color, 0.9))
