@tool
class_name MDS25DRule
extends Resource
## One step of dressing a room in 3D, in [member MDS25DRoomKit.rules]. The kit runs its rules from
## first to last, each adding its pieces to the room. For a step of your own, extend this in a script
## that starts with [code]@tool[/code] (so the 2.5D dock can run it too) and override
## [method apply]. What a rule builds never collides: the 2D room does all the physics.

## Off: the kit skips this rule.
@export var enabled := true
## A number of this rule's own, to vary what it picks at random without touching the kit's
## [member MDS25DRoomKit.seed]. Saved with the rule, but the built-in rules don't use it yet: they
## all draw from one generator, made from the kit's seed.
@export var seed_offset := 0

## Adds this rule's pieces for the room in [param ctx], under [member MDS25DBuildContext.root].
func apply(_ctx: MDS25DBuildContext) -> void:
	pass
