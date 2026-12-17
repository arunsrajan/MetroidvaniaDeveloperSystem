@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_powers.svg")
class_name MDSPlayerShadow
extends Node2D
## The shadow the player leaves with the [code]shadow[/code] power ([MDSPlayerPowers]): a faded
## copy of how the player looked, where it stood. It does nothing itself; the player is taken back
## to it on the next press.

## The player's state, the way it faced and its height share when the shadow was left (for a look
## of the shadow drawn elsewhere, such as in 3D).
var state: StringName = &"Idle"
var facing := 1
var height_share := 1.0
## The player's body size (px).
var size := Vector2(28, 60)

## A shadow of [param p] as it is now, tinted [param tint].
static func of(p: MDSPlayer, tint: Color) -> MDSPlayerShadow:
	var s := MDSPlayerShadow.new()
	s.name = "PlayerShadow"
	s.top_level = true
	s.z_index = p.z_index - 1
	s.state = p.machine.get_state() if p.machine else &"Idle"
	s.facing = p.facing
	s.height_share = p.get_body_height()
	s.size = p.body_size
	var look: Node2D = null
	if p.visual is MDSPlayerVisual:
		var v := MDSPlayerVisual.new()
		v.size = p.body_size
		v.cloak_color = Color(0.1, 0.06, 0.2)
		v.body_color = Color(0.75, 0.65, 1.0)
		v.trim_color = Color(0.6, 0.4, 1.0)
		v.set_pose(s.state, s.facing, Vector2.ZERO, s.height_share)
		look = v
	elif p.visual is Node2D:
		look = (p.visual as Node2D).duplicate(0) as Node2D
		if look is AnimatedSprite2D:
			(look as AnimatedSprite2D).pause()
	if look:
		look.name = "Look"
		look.position = (p.visual as Node2D).position
		s.add_child(look)
	s.modulate = tint
	return s
