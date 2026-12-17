@tool
class_name MDS25DAttackTiming
extends RefCounted
## Keeps a 3D model's attack animation and the 2D attack's frames together, so the blade is
## seen to hit exactly while the hitbox is out. Two ways, both from the animation's markers
## (Godot 4.4 and later: right-click the animation's time line > Insert Marker):
## - [b]hit[/b] (or [b]hit_start[/b]): the moment the blow lands; [b]hit_end[/b]: when it stops
##   hurting.
## - At play time ([method speed_for]): the animation is sped up or slowed so that its hit marker
##   lands as the attack's startup frames end (without markers: so it lasts the whole attack).
##   [MDS25DModel] does this for every attack of an [MDSAttackController].
## - Once, from the animation ([method frames_from], [method match_attack]): the attack's
##   startup, active and recovery frames are set from the markers, so the 2D attack follows the
##   animator's timing instead. The MCP tool mds25d_match_attack does it to a saved attack.

const HIT := ["hit", "hit_start"]
const HIT_END := "hit_end"

## The time (s) of the animation's hit marker, or -1.
static func hit_time(anim: Animation) -> float:
	if not anim:
		return -1.0
	for m in HIT:
		if anim.has_marker(m):
			return anim.get_marker_time(m)
	return -1.0

## The time (s) of the animation's hit_end marker, or -1.
static func hit_end_time(anim: Animation) -> float:
	if anim and anim.has_marker(HIT_END):
		return anim.get_marker_time(HIT_END)
	return -1.0

## How fast to play [param anim] so it fits [param attack]'s frames (1: as it is).
static func speed_for(anim: Animation, attack: MDSAttackData) -> float:
	if not anim or not attack or anim.length <= 0.0:
		return 1.0
	var hit := hit_time(anim)
	if hit > 0.0 and attack.startup_time() > 0.0:
		return clampf(hit / attack.startup_time(), 0.1, 10.0)
	if attack.total_time() > 0.0:
		return clampf(anim.length / attack.total_time(), 0.1, 10.0)
	return 1.0

## How fast to play [param anim] for a fight move lasting [param seconds] whose blow lands at
## [param hit_seconds] (1: as it is): its hit marker on the blow, else the whole animation over the
## move, else as it is.
static func speed_for_move(anim: Animation, seconds: float, hit_seconds: float) -> float:
	if not anim or anim.length <= 0.0:
		return 1.0
	var hit := hit_time(anim)
	if hit > 0.0 and hit_seconds > 0.0:
		return clampf(hit / hit_seconds, 0.1, 10.0)
	if seconds > 0.0:
		return clampf(anim.length / seconds, 0.1, 10.0)
	return 1.0

## The frames (at [param fps]) an attack would have to match [param anim]:
## {startup, active, recovery}, from its markers; empty without a hit marker.
static func frames_from(anim: Animation, fps := 60.0) -> Dictionary:
	var hit := hit_time(anim)
	if hit < 0.0:
		return {}
	var end := hit_end_time(anim)
	if end <= hit:
		end = minf(hit + 5.0 / fps, anim.length)
	var startup := maxi(1, roundi(hit * fps))
	var active := maxi(1, roundi((end - hit) * fps))
	var recovery := maxi(0, roundi(anim.length * fps) - startup - active)
	return {"startup": startup, "active": active, "recovery": recovery}

## Sets [param attack]'s frames from [param anim]'s markers. Whether it could.
static func match_attack(attack: MDSAttackData, anim: Animation) -> bool:
	var f := frames_from(anim)
	if f.is_empty() or not attack:
		return false
	attack.startup_frames = f.startup
	attack.active_frames = f.active
	attack.recovery_frames = f.recovery
	attack.emit_changed()
	return true

## How far through [param attack] [param elapsed] seconds are (0 to 1).
static func progress(attack: MDSAttackData, elapsed: float) -> float:
	if not attack or attack.total_time() <= 0.0:
		return 1.0
	return clampf(elapsed / attack.total_time(), 0.0, 1.0)

## The share of [param attack] spent winding up (0 to 1).
static func windup(attack: MDSAttackData) -> float:
	if not attack or attack.total_time() <= 0.0:
		return 0.2
	return attack.startup_time() / attack.total_time()
