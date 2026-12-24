@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_walker.svg")
class_name MDSWalker
extends MDSEnemy
## An enemy that walks: Patrol (to and fro, turning at walls and ledges), Turn, Chase (toward the
## player it sees, stopping at ledges), Attack (a lunge when close), Hurt, Dead. Where the room has
## navigation ([MDSRoomNavigation]), Chase follows its path: it turns the way the path goes and steps
## off a ledge when the path leads down to the player.

@export var patrol_speed := 70.0
@export var chase_speed := 150.0
@export var attack_range := 70.0
@export var lunge_speed := 300.0
@export var windup_time := 0.3
## How far ahead of its body its blow reaches (px): a weapon it swings. 0: only its touch hurts.
@export var strike_reach := 0.0
## How far from where it started it patrols (px to each side), and comes back to after a chase
## (0: until a wall or a ledge).
@export var patrol_range := 0.0

## What its blow hits with, while it lands (null without [member strike_reach]).
var strike: MDSHitbox

func _init() -> void:
	super()
	look = Look.CRAWLER

static func build() -> MDSWalker:
	var e := MDSWalker.new()
	e.name = "Walker"
	e._build_missing(false)
	return e

func _make_states() -> Array[Node]:
	return _named([Patrol.new(), Turn.new(), Chase.new(), Attack.new()], ["Patrol", "Turn", "Chase", "Attack"])

## Turns its blow on, ahead of it, or off.
func set_striking(on: bool) -> void:
	if strike_reach <= 0.0 or not contact:
		return
	if not strike:
		strike = MDSHitbox.make(MDSHitbox.Team.ENEMY, Vector2(strike_reach, body_size.y * 0.85), contact.attack)
		strike.name = "Strike"
		strike.source = self
		strike.active = false
		add_child(strike)
	strike.position.x = facing * (body_size.x + strike_reach) * 0.5
	if on and not strike.active:
		strike.reset_hits()
	strike.active = on

static func _named(states: Array, names: Array) -> Array[Node]:
	var out: Array[Node] = []
	for i in states.size():
		states[i].name = names[i]
		out.append(states[i])
	return out

## Whether it is at the end of its beat ([member patrol_range]), walking away from its middle.
func at_range_end() -> bool:
	var off := global_position.x - home.x
	return patrol_range > 0.0 and absf(off) >= patrol_range and signf(off) == float(facing)

class Patrol extends MDSEnemyState:
	func physics_update(delta: float) -> void:
		var w := enemy as MDSWalker
		w.fall(delta)
		w.walk(w.patrol_speed, delta)
		w.move()
		if w.sees_player():
			go(&"Chase")
		elif w.at_wall() or w.at_ledge() or w.at_range_end():
			go(&"Turn")

class Turn extends MDSEnemyState:
	func physics_update(delta: float) -> void:
		enemy.fall(delta)
		enemy.halt(delta)
		enemy.move()
		if elapsed() >= 0.3:
			enemy.turn()
			go(&"Patrol")

class Chase extends MDSEnemyState:
	func physics_update(delta: float) -> void:
		var w := enemy as MDSWalker
		var p := w.get_player()
		var drop := false
		if p and w.use_navigation:
			# Along the room's navigation: which way the path goes, and down off a ledge where it
			# leads down to the player.
			var next := w.next_path_point(p.global_position)
			var way := next - w.global_position
			if absf(way.x) > 4.0:
				w.facing = 1 if way.x > 0.0 else -1
			else:
				w.face_player()
			# The path rounds the ledge's corner on its way down: off it goes, when the player is
			# below and the path doesn't climb.
			drop = p.global_position.y > w.global_position.y + w.body_size.y and way.y > -4.0 and signf(way.x) == float(w.facing)
		else:
			w.face_player()
		w.fall(delta)
		if (w.at_ledge() and not drop) or w.at_wall():
			w.halt(delta)
		else:
			w.walk(w.chase_speed, delta)
		w.move()
		if not w.sees_player() and elapsed() > 1.0:
			go(&"Patrol")
		elif w.distance_to_player() < w.attack_range:
			go(&"Attack")

class Attack extends MDSEnemyState:
	func exit(_next: StringName) -> void:
		(enemy as MDSWalker).set_striking(false)
	func physics_update(delta: float) -> void:
		var w := enemy as MDSWalker
		w.fall(delta)
		w.set_striking(elapsed() >= w.windup_time and elapsed() < w.windup_time + 0.25)
		if elapsed() < w.windup_time:
			w.halt(delta)
		elif elapsed() < w.windup_time + 0.25:
			if w.at_ledge():
				w.halt(delta)
			else:
				w.velocity.x = w.facing * w.lunge_speed
		else:
			go(&"Chase")
		w.move()
