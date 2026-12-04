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
