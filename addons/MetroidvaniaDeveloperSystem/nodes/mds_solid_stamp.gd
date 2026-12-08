@tool
class_name MDSSolidStamp
extends Sprite2D
## A stamp that collides: solid ground or a one-way platform, its shape traced from the opaque
## part of its region (see [MDSStampCollision]). The Room view and [code]mds_room_place[/code]
## make these; set the mode with [method MDSStampCollision.set_mode].

func _enter_tree() -> void:
	MDSStampCollision.apply(self)

## "solid", "platform" or "none".
func get_collision_mode() -> String:
	return MDSStampCollision.mode_of(self)
