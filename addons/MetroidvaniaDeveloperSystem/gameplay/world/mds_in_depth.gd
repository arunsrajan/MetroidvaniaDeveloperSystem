@tool
class_name MDSInDepth
extends RefCounted
## Moves a 2D object out of the play plane, toward the camera or away from it, and back: a bell that
## swings out over the player's head and in again ([MDSPendulum] with its swing in DEPTH). Make one for
## the object and call [method put] every physics frame; it can be used by any object of your own that
## moves in depth.
##
## The 2D world has no depth, so the object carries it as metadata and what cares goes by it:
## - an [MDSPlatform] (the object, or one under it) is solid only near the play plane, or while it
##   carries somebody out there ([member MDSPlatform.riders]);
## - an [MDSHazard] hurts only near the play plane ([member MDSHazard.depth_reach]);
## - an [MDSHitbox] doesn't hit what is at another depth ([method apart]);
## - an [MDSAnchorable] can't be held out there, unless the player is on it;
## - MDS 2.5D draws it there: the parts of the room's 3D scene that are the object
##   ([code]MDS25DObject[/code]), and who rides on it ([code]MDS25DModel[/code]).

## How far out of the play plane it is (px; + toward the camera).
const DEPTH := &"mds_depth"
## How it leans about the left-right axis (rad; +: its top toward the camera).
const LEAN := &"mds_lean"
## How it is turned about its upright (rad; +: its front to the right): a gate on its post.
const TURN := &"mds_turn"
## Whether it is too far out of the play plane to be touched there.
const OUT := &"mds_out"
## The platform that carries a body out of the play plane (its instance id).
const BY := &"mds_carried_by"
## Two things further apart than this in depth don't touch (px), when one is out of the play plane.
const TOUCH := 96.0

## The object it moves.
var node: Node2D
## Whether it is out of reach of the play plane now.
var out := false
var _platforms: Array[MDSPlatform] = []
var _hazards: Array[MDSHazard] = []

func _init(p_node: Node2D) -> void:
	node = p_node
	for n: Node in [node] + node.find_children("*", "Node2D", true, false):
		if n is MDSPlatform:
			_platforms.append(n as MDSPlatform)
		elif n is MDSHazard:
			_hazards.append(n as MDSHazard)

## Puts the object [param depth] px out of the play plane (+: toward the camera), leaning by
## [param lean] rad. Further than [param reach] px nothing in the play plane touches it. [param harmless]:
## what hurts under it doesn't now, however near it is. [param here]: how deep the plane of the room is
## that the player is in (px, [MDSPlane]); near is near to that.
func put(depth: float, lean := 0.0, reach := TOUCH, harmless := false, here := 0.0) -> void:
	if not is_instance_valid(node):
		return
	var near := depth - here
	out = absf(near) > reach
	node.set_meta(DEPTH, depth)
	node.set_meta(LEAN, lean)
	node.set_meta(OUT, out)
	for p in _platforms:
		if is_instance_valid(p):
			p.set_depth(near, out)
	for h in _hazards:
		if is_instance_valid(h):
			h.set_away(harmless or absf(near) > (h.depth_reach if h.depth_reach > 0.0 else reach))

## Whether a player rides on it.
func carries_player() -> bool:
	for p in _platforms:
		if is_instance_valid(p):
			for b in p.riders:
				if is_instance_valid(b) and b.is_in_group(&"player"):
					return true
	return false

## How far out of the play plane [param n] is (px; + toward the camera): its own depth, else that of
## the nearest one over it that has any.
static func depth_of(n: Node) -> float:
	var at := _with(n, DEPTH)
	return float(at.get_meta(DEPTH)) if at else 0.0

## Whether [param n], or something over it, moves in depth.
static func moves(n: Node) -> bool:
	return _with(n, DEPTH) != null

## How [param n] leans ([constant LEAN]).
static func lean_of(n: Node) -> float:
	var at := _with(n, LEAN)
	return float(at.get_meta(LEAN)) if at else 0.0

## How [param n] is turned about its upright ([constant TURN]).
static func turn_of(n: Node) -> float:
	var at := _with(n, TURN)
	return float(at.get_meta(TURN)) if at else 0.0

## Whether [param n] is too far out of the play plane to be touched there.
static func is_out(n: Node) -> bool:
	var at := _with(n, OUT)
	return bool(at.get_meta(OUT)) if at else false

## Whether [param a] and [param b] are at different depths, where neither can touch the other.
static func apart(a: Node, b: Node) -> bool:
	return (is_out(a) or is_out(b)) and absf(depth_of(a) - depth_of(b)) > TOUCH

## The whole that [param n] moves in depth with: all of a bell and what it hangs from. Null if it doesn't.
static func whole_of(n: Node) -> Node:
	var whole := _with(n, OUT)
	while whole and whole.get_parent() and whole.get_parent().has_meta(OUT):
		whole = whole.get_parent()
	return whole

## Whether [param body] is carried by the whole that [param n] is a part of.
static func rides_on(body: Node, n: Node) -> bool:
	var id := carrier_of(body)
	var by := instance_from_id(id) as Node if id != 0 else null
	return by != null and whole_of(by) == whole_of(n)

static func _with(n: Node, what: StringName) -> Node:
	while n and not n.has_meta(what):
		n = n.get_parent()
	return n

## [param body] is where [param platform] is, and goes with it, leaning as it does.
static func carry(body: Node2D, platform: MDSPlatform) -> void:
	body.set_meta(DEPTH, platform.depth)
	body.set_meta(LEAN, lean_of(platform))
	body.set_meta(OUT, platform.is_away())
	body.set_meta(BY, platform.get_instance_id())

## [param body] has left [param platform]: back in the play plane (unless another one has it by now).
static func let_go(body: Node2D, platform: MDSPlatform) -> void:
	if carrier_of(body) != platform.get_instance_id():
		return
	for what: StringName in [DEPTH, LEAN, OUT, BY]:
		body.remove_meta(what)

## The instance id of the platform that carries [param body] in depth (0: none).
static func carrier_of(body: Node) -> int:
	return int(body.get_meta(BY)) if body and body.has_meta(BY) else 0
