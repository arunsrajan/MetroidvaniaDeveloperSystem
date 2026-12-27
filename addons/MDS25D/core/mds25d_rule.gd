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
## [member MDS25DRoomKit.seed]. Two rules of the same kind pick alike until theirs differ. It counts
## only in a kit with [member MDS25DRoomKit.separate_seeds] on.
@export var seed_offset := 0

## Adds this rule's pieces for the room in [param ctx], under [member MDS25DBuildContext.root].
func apply(_ctx: MDS25DBuildContext) -> void:
	pass

## What this kind of rule is called, for its random generator ([method make_rng]): the built-in rules
## have the names in [constant MDS25DRoomKit.BUILT_IN_RULES], others their script's class_name, or
## its file without one. Renaming it changes what the rule picks at random.
func get_id() -> String:
	var script := get_script() as Script
	var name := String(script.get_global_name())
	return name if not name.is_empty() else script.resource_path

## A random generator of this rule's own, from the kit's seed [param kit_seed], [method get_id] and
## [member seed_offset]: where the rule stands among the others makes no difference.
func make_rng(kit_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	# Not hash(): it may change between Godot versions, and the rooms with it.
	rng.seed = ("%d|%s|%d" % [kit_seed, get_id(), seed_offset]).md5_text().left(15).hex_to_int()
	return rng
