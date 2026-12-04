@tool
class_name MDSMoveKit
extends RefCounted
## Small helpers for building fights in code: conditions, weights, lists of moves, and how a move
## grows with its power. Used by [MDSMoveRecipes], [MDSMoveLibrary] and [MDSCombatStyles].
##
## Power: 0 is a light version for an ordinary enemy (fewer shots, slower warnings, hits of 1),
## 1 is the normal one, 2 is an enraged one (more of everything, shorter warnings).

## The player is within [param pixels].
static func near(pixels: float) -> MDSMoveCondition:
	return MDSMoveCondition.make(MDSMoveCondition.Kind.PLAYER_NEAR, pixels)

## Its health is below [param share] (0 to 1).
static func health(share: float) -> MDSMoveCondition:
	return MDSMoveCondition.make(MDSMoveCondition.Kind.HEALTH_BELOW, share)

## [param flag] is not set yet (once only, with a cue that sets it).
static func not_flag(flag: StringName) -> MDSMoveCondition:
	return MDSMoveCondition.make(MDSMoveCondition.Kind.FLAG, 0.0, true, flag)

## Fewer than [param count] of what it summoned are alive.
static func summons_below(count: int) -> MDSMoveCondition:
	return MDSMoveCondition.make(MDSMoveCondition.Kind.SUMMONS_BELOW, float(count))

static func weighted(move: MDSMove, p_weight: float, p_cooldown := 0.0) -> MDSMove:
	move.weight = p_weight
	move.cooldown = p_cooldown
	return move

## [param move], named [param title] in the graph and the debug log.
static func titled(move: MDSMove, title: String) -> MDSMove:
	move.title = title
	return move

## A hit from the wall of a dash with these numbers, and a beat to punish it.
static func dive(speed: float, skid: float, damage: int) -> MDSMoveDash:
	var d := MDSMoveDash.of(MDSMoveDash.Aim.AT_PLAYER, speed, 0.7, 0.45, Vector2(70, 50), damage)
	d.keep_gravity = false
	d.skid = skid
	return d

static func moves(list: Array) -> Array[MDSMove]:
	var out: Array[MDSMove] = []
	for m: Variant in list:
		if m is MDSMove:
			out.append(m)
	return out

static func seq(list: Array, title := "") -> MDSMoveSequence:
	return MDSMoveSequence.of(moves(list), title)

static func pick(list: Array, mode := MDSMovePick.Mode.RANDOM) -> MDSMovePick:
	return MDSMovePick.of(moves(list), mode)

static func par(list: Array, until_first := false) -> MDSMoveParallel:
	return MDSMoveParallel.of(moves(list), until_first)

## [param base] things (shots, zones, hops) at [param power].
static func more(power: int, base: int) -> int:
	match power:
		0:
			return maxi(1, ceili(base * 0.6))
		2:
			return ceili(base * 1.4)
	return base

## A warning of [param seconds] at [param power]: longer for an enemy, shorter enraged.
static func warn(power: int, seconds: float) -> float:
	match power:
		0:
			return seconds * 1.3
		2:
			return seconds * 0.75
	return seconds

## The damage of a hit of [param base] at [param power] (an ordinary enemy hits for 1).
static func hit(power: int, base: int) -> int:
	return 1 if power <= 0 else base

## A speed of [param base] at [param power].
static func fast(power: int, base: float) -> float:
	match power:
		0:
			return base * 0.85
		2:
			return base * 1.15
	return base

## Colors of the elements, for shots, zones and beams.
const ACID := Color(0.62, 0.95, 0.22)
const FIRE := Color(1.0, 0.5, 0.15)
const ICE := Color(0.62, 0.9, 1.0)
const BOLT := Color(0.78, 0.72, 1.0)
const WIND := Color(0.78, 0.95, 0.9)
const EARTH := Color(0.72, 0.56, 0.36)
const SAND := Color(0.88, 0.76, 0.46)

## [param move] and every move in it that hits, hitting as [param damage_type] ("fire", "acid",
## "ice"...): its hits take that type's effects and particles. [param hitstop_ms] (0 or more) sets
## how long its hits freeze the game. Call it after setting their damage: it is read here.
static func typed(move: MDSMove, damage_type: String, hitstop_ms := -1) -> MDSMove:
	for m in _hitters(move, [], {}):
		var a := _attack_of(m)
		a.damage_type = damage_type
		if hitstop_ms >= 0:
			a.hitstop_ms = hitstop_ms
	return move

## [param move] and every move in it that hits, knocking the player [param knockback] (x away from
## it, y up when negative).
static func knock(move: MDSMove, knockback: Vector2) -> MDSMove:
	for m in _hitters(move, [], {}):
		_attack_of(m).knockback = knockback
	return move

## The moves under [param move] (itself too) whose hit is their own: not those that only hold
## others, wait, cue, vanish or blow.
static func _hitters(move: MDSMove, out: Array, seen: Dictionary) -> Array:
	if not move or seen.has(move):
		return out
	seen[move] = true
	for m in move.get_children_moves():
		_hitters(m, out, seen)
	if move.damage <= 0 or move is MDSMoveSequence or move is MDSMovePick or move is MDSMoveParallel or move is MDSMoveRepeat \
			or move is MDSMoveWait or move is MDSMoveCue or move is MDSMoveVanish or move is MDSMoveWind or move is MDSMoveGuard:
		return out
	out.append(move)
	return out

## The hit of [param move], made its own from its damage when it has none.
static func _attack_of(move: MDSMove) -> MDSAttackData:
	if not move.attack:
		move.attack = MDSAttackData.make(move.title if not move.title.is_empty() else "move", move.damage, [])
		move.attack.knockback = Vector2(320, -260)
	return move.attack
