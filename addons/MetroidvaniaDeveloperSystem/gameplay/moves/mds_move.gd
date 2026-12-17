@tool
class_name MDSMove
extends Resource
## One thing an enemy does in a fight: a lunge, a volley, a wait. Moves are resources, so they are
## set in the inspector and shared between enemies: what one enemy is doing with a move is kept in
## its [MDSMoveContext] ([method mem]), never here. [MDSMoveSequence], [MDSMovePick],
## [MDSMoveRepeat] and [MDSMoveParallel] hold other moves, so a whole fight is one tree of them, run
## by an [MDSMoveBoss], an [MDSMoveEnemy] or any enemy with an [MDSMoveState].
##
## To add your own, extend this and override [method _start], [method _update] and [method _stop].

enum Status { RUNNING, DONE, FAILED }
## A place in the fight, for what moves there or appears there ([method MDSMoveContext.point]).
enum Anchor { PLAYER, ABOVE_PLAYER, BEHIND_PLAYER, FRONT_OF_PLAYER, SELF, HOME, ARENA_CENTER, ARENA_LEFT, ARENA_RIGHT, ARENA_FAR_SIDE, ARENA_NEAR_SIDE, CEILING_ABOVE_PLAYER, CEILING_ABOVE_SELF, FLOOR_AT_PLAYER, FLOOR_AT_SELF, FLOOR_AT_CENTER }

## A name for the editor and the debug log.
@export var title := ""
## Off: the fight skips it, and everything it holds, as if it weren't there (to try a fight without
## it). A pick never picks it, a sequence goes on to the next move, and run on its own it ends at once.
@export var enabled := true
## It can only be picked while all of these hold.
@export var when: Array[MDSMoveCondition] = []
## It stops at once when any of these holds (a third swing cut short).
@export var cancel_when: Array[MDSMoveCondition] = []
## How likely [MDSMovePick] is to pick it, against the others.
@export_range(0.0, 100.0, 0.1, "or_greater") var weight := 1.0
## Seconds before it can be picked again.
@export_range(0.0, 60.0, 0.1, "or_greater") var cooldown := 0.0
## Played when it starts: one of the enemy's [member MDSEnemy.animations], or of its AnimationPlayer.
## Empty: the animation of its kind ([method animation_key]), if the enemy has animations.
@export var animation: StringName = &""
## Off: a reaction ([member MDSMovePhase.reactions]) waits for it to end.
@export var interruptible := true
## How it looks: what its zones and shots are made of, its effects and colors. Empty: the look of
## the move that holds it, else the fighter's [member MDSEnemy.fight_fx]. A container's look is
## the look of every move in it that has none of its own.
@export var look: MDSMoveLook
@export_group("Its hit")
## Damage of its hit, without an [member attack] (0: harmless).
@export var damage := 1
## Its hit in full, with its effects. Empty: a plain one of [member damage].
@export var attack: MDSAttackData

## Whether it can start now.
func can_start(ctx: MDSMoveContext) -> bool:
	if not enabled or ctx.cooling(self):
		return false
	for c in when:
		if c and not c.holds(ctx):
			return false
	return true

## Starts it. Called by what holds it, then [method tick] each frame, then [method end].
func begin(ctx: MDSMoveContext) -> void:
	var m := mem(ctx)
	m.clear()
	m[&"t"] = 0.0
	if not enabled:
		m[&"off"] = true
		return
	m[&"running"] = true
	if look:
		ctx.lend_look(self)
	if not interruptible:
		ctx.locks += 1
	ctx.play(animation)
	ctx.show_move(self)
	_start(ctx)

## One frame of it.
func tick(ctx: MDSMoveContext, delta: float) -> Status:
	if mem(ctx).get(&"off", false):
		return Status.DONE
	for c in cancel_when:
		if c and c.holds(ctx):
			return Status.FAILED
	var m := mem(ctx)
	m[&"t"] = float(m.get(&"t", 0.0)) + delta * ctx.speed()
	return _update(ctx, delta)

## Stops it, however it went.
func end(ctx: MDSMoveContext) -> void:
	var m := mem(ctx)
	if not m.get(&"running", false):
		return
	m[&"running"] = false
	if not interruptible:
		ctx.locks = maxi(0, ctx.locks - 1)
	_stop(ctx)
	ctx.hide_move(self)
	if cooldown > 0.0:
		ctx.cool(self, cooldown)

## The animation of its kind ("strike"), for enemies with [member MDSEnemy.animations]. Empty: it has
## none (it only holds other moves).
func animation_key() -> StringName:
	var script := get_script() as Script
	var kind := String(script.get_global_name()) if script else ""
	return StringName(kind.trim_prefix("MDSMove").to_snake_case())

## Seconds it lasts, for animations stretched to it (0: not known).
func animation_seconds() -> float:
	return 0.0

## Seconds from its start to its hit (its windup or telegraph), for animations timed so the blow
## lands then (0: it has no hit of its own, or it isn't known).
func hit_seconds() -> float:
	return 0.0

## The animation name it asks for: [member animation], else the one of its kind ([method animation_key]).
func animation_name() -> StringName:
	return animation if animation != &"" else animation_key()

## What this enemy keeps about this move, for this run of it.
func mem(ctx: MDSMoveContext) -> Dictionary:
	return ctx.memory(self)

## Seconds it has run, sped up by the phase.
func elapsed(ctx: MDSMoveContext) -> float:
	return float(mem(ctx).get(&"t", 0.0))

## Its hit, styled by its look ([method look_in]), then as the enemy's.
func get_attack(ctx: MDSMoveContext) -> MDSAttackData:
	var a := attack
	if not a:
		a = MDSAttackData.make(title if not title.is_empty() else "move", damage, [])
		a.knockback = Vector2(320, -260)
	var lk := look_in(ctx)
	if lk:
		a = lk.style(a)
	return ctx.enemy.style_attack(a)

## The look it has in this fight: its own [member look], else the one of the move holding it.
func look_in(ctx: MDSMoveContext) -> MDSMoveLook:
	return ctx.look_of(self)

## The moves it holds (for tools).
func get_children_moves() -> Array[MDSMove]:
	return []

func _start(_ctx: MDSMoveContext) -> void:
	pass

func _update(_ctx: MDSMoveContext, _delta: float) -> Status:
	return Status.DONE

func _stop(_ctx: MDSMoveContext) -> void:
	pass
