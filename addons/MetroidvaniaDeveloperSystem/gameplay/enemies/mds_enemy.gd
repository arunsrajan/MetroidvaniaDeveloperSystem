@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_enemy.svg")
class_name MDSEnemy
extends CharacterBody2D
## An enemy: a CharacterBody2D in the [code]enemy[/code] group (the scanner counts it, dark rooms
## light it, the camera director watches it) on the [code]enemy[/code] layer, running on the same
## state machine as the player. Its parts are made when it starts if missing: an [MDSHealth] (from
## [member data]'s stats), an [MDSHurtbox], a contact [MDSHitbox] (touching it hurts), an
## [MDSKnockback], an [MDSPlayerDetector] (sight with a line of sight through terrain) and an
## [MDSStateMachine] with the states of its kind ([method _make_states]).
##
## When it dies it drops its loot (currency and [member MDSEnemyData.drops], never persistent),
## counts for the bestiary and XP, and by [member respawn]: NEVER is recorded
## ([method MDSWorldGame.mark_defeated]: gone for good, like a boss), ON_REST comes back after the
## player rests on a bench, ON_ROOM_LOAD comes back whenever its room loads.
##
## The templates are [MDSWalker], [MDSFlyer], [MDSTurret], [MDSCharger] and [MDSAmbusher]; bosses
## are [MDSBoss].

signal died
signal hurt(info: MDSDamageInfo)
## A move of its fight ([MDSMove]) started: [param animation] is the animation it asks for
## ([method MDSMove.animation_name]), [param seconds] how long it lasts and [param hit_seconds] when
## its blow lands (both in real seconds, 0: not known). Another add-on can show it (MDS 2.5D plays
## it on the enemy's 3D model, timed to the hit); MDS itself only tells.
signal move_started(move: MDSMove, animation: StringName, seconds: float, hit_seconds: float)
## That move ended, however it went.
signal move_ended(move: MDSMove)
## It came after the player into plane [param plane] of the room ([member follows_planes]).
signal went_to_plane(plane: int)

enum Respawn { ON_ROOM_LOAD, ON_REST, NEVER }
enum Look { CRAWLER, BAT, TURRET, BEETLE, WORM, KNIGHT }

@export var data: MDSEnemyData
## Its art: an animation for each of its states and moves. Empty: the built-in drawing ([member look]).
@export var animations: MDSCharacterAnimations:
	set(v):
		if animations and animations.changed.is_connected(_on_animations_changed):
			animations.changed.disconnect(_on_animations_changed)
		animations = v
		if animations:
			animations.changed.connect(_on_animations_changed)
		_on_animations_changed()
@export var respawn: Respawn = Respawn.ON_REST
## It isn't there until these are met ([code]"dash"[/code] an ability, [code]"flag:bell_rung"[/code],
## [code]"boss:Moss Mother"[/code]...; empty: from the start): a room already solved that turns
## dangerous later.
@export var appears_when: PackedStringArray = []
## 1 facing right, -1 left.
@export var facing := -1:
	set(v):
		facing = 1 if v >= 0 else -1
		queue_redraw()
@export var body_size := Vector2(40, 36):
	set(v):
		body_size = v
		queue_redraw()
@export var gravity := 1400.0
@export var uses_gravity := true
@export var max_fall_speed := 900.0
## Damage of touching it (-1: its stats' contact_damage).
@export var contact_damage := -1
## Seconds it lingers after dying.
@export var dead_time := 0.6
@export var look: Look = Look.CRAWLER:
	set(v):
		look = v
		queue_redraw()
@export var body_color := Color(0.72, 0.36, 0.3):
	set(v):
		body_color = v
		queue_redraw()
## The state it goes back to after being hurt (empty: the first state).
@export var resume_state: StringName = &""
## Steer along the room's navigation ([MDSRoomNavigation]) where it has one, to reach the player
## around walls; off, or with none, it heads straight for them.
@export var use_navigation := true
## In a room with planes ([MDSPlane]): seconds after the player steps to another plane that it comes
## there too, where nothing solid is in its way (0: it doesn't). Under an MDSPlane it stands still with
## its plane until then. Under none it has a plane of its own and never stops: what it does goes past a
## player who has stepped out of its plane, until it comes too.
@export_range(0.0, 20.0, 0.1, "or_greater") var follows_planes := 0.0
## Whether the player's time anchor can hold it ([MDSAnchorable]; not a boss, unless it is turned on).
@export var can_be_held := true
@export_group("Hits and hurts")
## The damage type of its attacks (touching it, its shots): "fire" burns, "ice" freezes, "shock"
## electrocutes... (see [MDSAttackFX] and [MDSHitParticles]). Empty: its attacks' own.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, MDSDamageInfo.TYPES) var damage_type := ""
## The color of its attacks' effects (transparent: an enemy's, from the Project Settings)...
@export var attack_color := Color(0, 0, 0, 0)
## ...and the light round them.
@export var attack_glow := Color(0, 0, 0, 0)
## The shader effects of its moves: what a swing, a slam, a shot, a zone, a vanish... play, in which
## colors (see [MDSFightFX]). A combat style sets one. Empty: only its hits' own.
@export var fight_fx: MDSFightFX
## The particles flying off it when hurt ([constant MDSHitParticles.PARTICLES]; empty: its
## hurtbox's, else picked by the damage type).
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, MDSHitParticles.KINDS) var hurt_particles := ""
## Their colors: each particle one of them (one: all of it; empty: as they would be).
@export var particle_palette := PackedColorArray()
## How strongly they glow: 0 not at all, 1 glowing, more brighter; less than 0, as they would.
@export_range(-1.0, 3.0, 0.05) var particle_glow := -1.0
## How big each of them is: 1 as they are, 2 twice as big (0: its hurtbox's).
@export_range(0.0, 4.0, 0.05, "or_greater") var particle_size := 0.0

var machine: MDSStateMachine
## Shows its [member animations] (null: it draws itself).
var sprite: MDSCharacterSprite
var health: MDSHealth
var hurtbox: MDSHurtbox
var contact: MDSHitbox
var knockback: MDSKnockback
var detector: MDSPlayerDetector
var game: MDSWorldGame
var gameplay: MDSGameplay
## Where it started (flyers come back to it).
var home := Vector2.ZERO
## The plane it is in, when it follows the player through them and is under no [MDSPlane] (-1: none
## of its own).
var own_plane := -1
var _following := false
var stunned_left := 0.0
var dying := false
var _held := false
var _touch_was := true
var _rng := RandomNumberGenerator.new()
var _agent: NavigationAgent2D

func _init() -> void:
	add_to_group(&"enemy")

func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	_build_missing()
	_apply_hits_and_hurts()
	collision_layer = MDSGameplaySetup.bit("enemy")
	collision_mask = MDSGameplaySetup.bit("world")
	game = MDSWorldGame.instance if MDSWorldGame.instance and MDSWorldGame.instance.is_ancestor_of(self) else null
	gameplay = MDSGameplay.find(game) if game else null
	if game and gameplay and gameplay.rest_defeated.has(game.object_id(self)):
		queue_free()
		return
	home = global_position
	_rng.seed = hash(name) ^ int(global_position.x * 13.0)
	health.died.connect(_on_died)
	health.damaged.connect(_on_damaged)
	_on_animations_changed()
	if not appears_when.is_empty() and gameplay and not gameplay.are_met(appears_when):
		_wait_to_appear()
	if follows_planes > 0.0 and gameplay:
		if not MDSPlane.of(self) and MDSPlane.in_room(_room()).size() > 0:
			own_plane = MDSPlane.current(gameplay)
		gameplay.flag_changed.connect(func(f: String, _v: Variant) -> void:
			if f == MDSPlane.FLAG:
				_follow_player())

## The player is in another plane: it counts [member follows_planes] seconds (its own plane stands
## still meanwhile, so not in its states), then goes there.
func _follow_player() -> void:
	if _following:
		return
	_following = true
	var waited := 0.0
	while is_inside_tree() and not dying:
		var to := MDSPlane.current(gameplay)
		var at := MDSPlane.index_of(self)
		if at < 0 or at == to:
			break
		if waited >= follows_planes and go_to_plane(to):
			break
		await get_tree().create_timer(0.1, false, true).timeout
		if can_follow_planes():
			waited += 0.1
	_following = false

## The room it is in.
func _room() -> Node:
	if game and is_instance_valid(game.room_node) and game.room_node.is_ancestor_of(self):
		return game.room_node
	var own := MDSPlane.of(self)
	return own.get_parent() if own else get_parent()

## Whether it can come after the player into another plane now.
func can_follow_planes() -> bool:
	return visible and health and not health.is_dead()

## Steps to plane [param index] of its room, where it stands, unless something solid is there.
## Returns whether it did.
func go_to_plane(index: int) -> bool:
	var room := _room()
	if MDSPlane.index_of(self) == index or MDSPlane.is_blocked(room, index, self):
		return false
	if own_plane >= 0:
		own_plane = index
		went_to_plane.emit(index)
		return true
	var to: MDSPlane = null
	for p in MDSPlane.in_room(room):
		if p.plane == index:
			to = p
			break
	if not to:
		to = MDSPlane.new()
		to.name = "Plane%d" % index
		to.plane = index
		room.add_child(to)
	reparent(to)
	went_to_plane.emit(index)
	return true

## Out of the world (not seen, hit or running) until [member appears_when] is met.
func _wait_to_appear() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	gameplay.flag_changed.connect(_check_appears.unbind(2))
	gameplay.item_changed.connect(_check_appears.unbind(2))
	game.ability_gained.connect(_check_appears.unbind(1))
	game.defeated.connect(_check_appears.unbind(2))

func _check_appears() -> void:
	if process_mode == Node.PROCESS_MODE_DISABLED and gameplay.are_met(appears_when):
		visible = true
		process_mode = Node.PROCESS_MODE_INHERIT

## Gives its hurtbox and its touch what [member hurt_particles], [member particle_palette],
## [member particle_glow], [member particle_size], [member damage_type], [member attack_color] and
## [member attack_glow] ask.
func _apply_hits_and_hurts() -> void:
	if hurtbox:
		if not hurt_particles.is_empty():
			hurtbox.hurt_particles = hurt_particles
		if not particle_palette.is_empty():
			hurtbox.particle_palette = particle_palette
		if particle_glow >= 0.0:
			hurtbox.particle_glow = particle_glow
		if particle_size > 0.0:
			hurtbox.particle_size = particle_size
	if contact and contact.attack:
		contact.attack = style_attack(contact.attack)

## [param attack] as this enemy's: with its [member fight_fx]'s effects, of its
## [member damage_type], in its [member attack_color] and [member attack_glow] (a copy when it
## changes anything).
func style_attack(attack: MDSAttackData) -> MDSAttackData:
	if fight_fx and attack:
		attack = fight_fx.style(attack)
	if damage_type.is_empty() and attack_color.a <= 0.0 and attack_glow.a <= 0.0:
		return attack
	var a := attack.duplicate() as MDSAttackData
	if not damage_type.is_empty():
		a.damage_type = damage_type
	if attack_color.a > 0.0:
		a.fx_color = attack_color
	if attack_glow.a > 0.0:
		a.fx_glow = attack_glow
	return a

## Builds the parts it lacks (see the class description). With [param with_states] off, its state
## machine is left empty (the states are made when it starts).
func _build_missing(with_states := true) -> void:
	var shape := get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if not shape:
		shape = CollisionShape2D.new()
		shape.name = "CollisionShape2D"
		var r := RectangleShape2D.new()
		r.size = body_size
		shape.shape = r
		add_child(shape)
	var stats := get_stats()
	health = get_node_or_null(^"Health") as MDSHealth
	if not health:
		health = MDSHealth.new()
		health.name = "Health"
		health.iframe_time = 0.12
		health.stats = stats
		add_child(health)
	elif not health.stats:
		health.stats = stats
	hurtbox = get_node_or_null(^"Hurtbox") as MDSHurtbox
	if not hurtbox:
		hurtbox = MDSHurtbox.make(MDSHurtbox.Team.ENEMY, body_size + Vector2(6, 6))
		hurtbox.name = "Hurtbox"
		add_child(hurtbox)
	contact = get_node_or_null(^"Contact") as MDSHitbox
	if not contact:
		var touch := MDSAttackData.make("touch", contact_damage if contact_damage >= 0 else stats.contact_damage, [])
		touch.knockback = Vector2(280, -260)
		touch.hitstop_ms = 40
		contact = MDSHitbox.make(MDSHitbox.Team.ENEMY, body_size * 0.85, touch)
		contact.name = "Contact"
		contact.one_hit_per_target = false
		add_child(contact)
	knockback = get_node_or_null(^"Knockback") as MDSKnockback
	if not knockback:
		knockback = MDSKnockback.new()
		knockback.name = "Knockback"
		knockback.hitstun_time = 0.25
		add_child(knockback)
	detector = get_node_or_null(^"PlayerDetector") as MDSPlayerDetector
	if not detector:
		detector = MDSPlayerDetector.new()
		detector.name = "PlayerDetector"
		add_child(detector)
	machine = get_node_or_null(^"StateMachine") as MDSStateMachine
	if not machine:
		machine = MDSStateMachine.new()
		machine.name = "StateMachine"
		add_child(machine)
	if with_states and machine.get_child_count() == 0:
		var states := _make_states()
		for n in ["Hurt", "Dead"]:
			if not states.any(func(s: Node) -> bool: return String(s.name) == n):
				var s: Node = Hurt.new() if n == "Hurt" else Dead.new()
				s.name = n
				states.append(s)
		for s in states:
			machine.add_child(s)
		if machine.initial_state == &"" and not states.is_empty():
			machine.initial_state = StringName(states[0].name)
		if resume_state == &"":
			resume_state = machine.initial_state
		# Added after the machine was ready: it learns them now.
		if machine.is_node_ready():
			for s in states:
				machine.register(s)
			if not machine.current:
				machine.force(machine.initial_state)

## The names of its states: its state machine's, or, before it has one (in the editor), those it
## will make ([method _make_states], with Hurt and Dead). For tools such as an MDS25DModel's
## Animation map; nothing of the enemy changes.
func state_names() -> PackedStringArray:
	var out := PackedStringArray()
	var m: Node = machine if machine else get_node_or_null(^"StateMachine")
	if m and m.get_child_count() > 0:
		for c in m.get_children():
			out.append(String(c.name))
		return out
	var keep := resume_state
	var made := _make_states()
	resume_state = keep
	for s in made:
		out.append(String(s.name))
		s.free()
	for n in ["Hurt", "Dead"]:
		if not n in out:
			out.append(n)
	return out

## The animation names its fight moves ask for ([method MDSMove.animation_name]: a move's
## animation, else its kind, "strike"), each once, in the order of its fight. Empty: it fights
## without moves. For tools such as an MDS25DModel's Animation map.
func fight_animation_names() -> PackedStringArray:
	var out := PackedStringArray()
	for root: Object in _fight_roots():
		for e: Dictionary in MDSMoveTree.walk(root):
			var mv := e["res"] as MDSMove
			if mv:
				var n := String(mv.animation_name())
				if not n.is_empty() and not n in out:
					out.append(n)
	return out

## What holds its fight's moves, for [method fight_animation_names] (none: it has no moves).
func _fight_roots() -> Array:
	return []

## The states of its kind, the first one the starting state (templates override it).
func _make_states() -> Array[Node]:
	var s := Idle.new()
	s.name = "Idle"
	return [s]

## Its stats: [member data]'s, else 3 health.
func get_stats() -> MDSCombatStats:
	if data and data.stats:
		return data.stats
	return MDSCombatStats.make(3)

func get_health_component() -> MDSHealth:
	return health

# --- Shared moves ----------------------------------------------------------------------------------

func fall(delta: float) -> void:
	if uses_gravity:
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

## Walks toward its facing at [param speed].
func walk(speed: float, delta: float, accel := 1400.0) -> void:
	velocity.x = move_toward(velocity.x, facing * speed, accel * delta)

## Slows to a stop.
func halt(delta: float, decel := 1800.0) -> void:
	velocity.x = move_toward(velocity.x, 0.0, decel * delta)

func move() -> void:
	# Statuses: a slow scales the move, a freeze holds it still (the velocity the state set is kept).
	var f := health.get_speed_factor() if health else 1.0
	if f >= 1.0:
		move_and_slide()
		return
	var wanted := velocity
	velocity.x *= f
	if not uses_gravity or velocity.y < 0.0:
		velocity.y *= f
	move_and_slide()
	if f > 0.0:
		velocity = Vector2(velocity.x / f, velocity.y / f if not uses_gravity or wanted.y < 0.0 else velocity.y)
	else:
		velocity = wanted

func turn() -> void:
	facing = -facing

## Whether a wall is just ahead.
func at_wall() -> bool:
	if is_on_wall() and signf(get_wall_normal().x) == -facing:
		return true
	return _ray(Vector2.ZERO, Vector2(facing * (body_size.x * 0.5 + 6.0), 0))

## Whether the floor ends just ahead (it would walk off a ledge).
func at_ledge() -> bool:
	if not is_on_floor():
		return false
	return not _ray(Vector2(facing * (body_size.x * 0.5 + 4.0), 0), Vector2(facing * (body_size.x * 0.5 + 4.0), body_size.y * 0.5 + 24.0))

func _ray(from: Vector2, to: Vector2) -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters2D.create(global_position + from, global_position + to, MDSGameplaySetup.bit("world"), [get_rid()])
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()

## The player (the game's), or null.
func get_player() -> Node2D:
	if game and is_instance_valid(game.player):
		return game.player
	return get_tree().get_first_node_in_group(&"player") as Node2D if is_inside_tree() else null

func sees_player() -> bool:
	return detector != null and detector.sees_player()

## -1 or 1: which side the player is on.
func player_side() -> int:
	var p := get_player()
	if not p:
		return facing
	return 1 if p.global_position.x >= global_position.x else -1

## The way to go to reach [param target] (a unit vector): along the room's navigation when it has
## one and [member use_navigation] is on, else straight at it.
func steer_toward(target: Vector2) -> Vector2:
	var straight := (target - global_position).normalized()
	var next := next_path_point(target)
	if next.distance_to(global_position) < 1.0:
		return straight
	return (next - global_position).normalized()

## The next corner of the way to [param target] along the room's navigation, or [param target]
## itself when there is no navigation (or [member use_navigation] is off, or no way is found).
func next_path_point(target: Vector2) -> Vector2:
	if not use_navigation or not MDSRoomNavigation.available(self):
		return target
	if not is_instance_valid(_agent):
		_agent = NavigationAgent2D.new()
		_agent.name = "NavigationAgent"
		_agent.path_desired_distance = maxf(8.0, body_size.x * 0.4)
		_agent.target_desired_distance = maxf(8.0, body_size.x * 0.4)
		_agent.radius = maxf(body_size.x, body_size.y) * 0.5
		add_child(_agent)
	_agent.target_position = target
	var next := _agent.get_next_path_position()
	return target if _agent.is_navigation_finished() else next

func face_player() -> void:
	facing = player_side()

func distance_to_player() -> float:
	var p := get_player()
	return p.global_position.distance_to(global_position) if p else INF

## Stunned for [param seconds] (a parry, a charger hitting a wall): no attacks, no moves.
func stun(seconds: float) -> void:
	stunned_left = maxf(stunned_left, seconds)
	if machine and machine.has_state(&"Stunned"):
		machine.force(&"Stunned")
	elif machine and machine.has_state(&"Hurt"):
		machine.force(&"Hurt")

## Held still in time, or let go ([MDSAnchorable]): held it does nothing, its touch hurts nobody, and it
## is solid ground. It can be hit as ever.
func set_held(on: bool) -> void:
	if on == _held or not contact:
		return
	_held = on
	var world := MDSGameplaySetup.bit("world")
	if on:
		_touch_was = contact.active
		contact.active = false
		collision_layer |= world
	else:
		contact.active = _touch_was and not dying
		collision_layer &= ~world
	if machine and not dying:
		machine.process_mode = Node.PROCESS_MODE_DISABLED if is_still() else Node.PROCESS_MODE_INHERIT

## Whether it is held still in time ([method set_held]).
func is_held() -> bool:
	return _held

## Whether it does nothing now: held still in time, or frozen ([MDSStatusEffect]).
func is_still() -> bool:
	return not dying and (_held or health != null and health.is_frozen())

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not _held:
		stunned_left = maxf(0.0, stunned_left - delta)
	# A freeze stops its state machine (its moves, its attacks) until it thaws.
	if machine and health and not dying:
		var frozen := is_still()
		var mode := Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
		if machine.process_mode != mode:
			machine.process_mode = mode

# --- Hits and death -------------------------------------------------------------------------------

func _on_damaged(info: MDSDamageInfo) -> void:
	hurt.emit(info)
	if dying or health.is_dead() or info.status_tick:
		return
	if machine.has_state(&"Hurt") and knockback.is_stunned():
		machine.force(&"Hurt")

func _on_died() -> void:
	if dying:
		return
	dying = true
	if machine.has_state(&"Dead"):
		machine.force(&"Dead")
	drop_loot()
	if gameplay:
		gameplay.record_defeat(self)
	if game:
		match respawn:
			Respawn.NEVER:
				game.mark_defeated(self)
			Respawn.ON_REST:
				if gameplay:
					gameplay.defeat_until_rest(game.object_id(self))
	died.emit()

## Drops its currency and loot where it is (never persistent).
func drop_loot() -> void:
	var parent := get_parent()
	if not parent:
		return
	if data:
		var coins := _rng.randi_range(mini(data.currency_drop.x, data.currency_drop.y), maxi(data.currency_drop.x, data.currency_drop.y))
		while coins > 0:
			var c := MDSCurrencyPickup.new()
			c.amount = mini(coins, 5)
			coins -= c.amount
			parent.add_child.call_deferred(c)
			c.position = position + Vector2(_rng.randf_range(-20, 20), _rng.randf_range(-24, -4))
		if data.drops:
			for d in data.drops.roll(_rng):
				var item: MDSItemData = d[0] if d[0] is MDSItemData else (gameplay.get_item_data(str(d[0])) if gameplay else null)
				if not item:
					continue
				var p := MDSPickup.new()
				p.item = item
				p.amount = int(d[1])
				p.persistent = false
				parent.add_child.call_deferred(p)
				p.position = position + Vector2(_rng.randf_range(-16, 16), -16)

# --- Look -----------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	queue_redraw()
	if sprite:
		sprite.set_facing(facing)
		_show_moving()

## Whether it shows its [member animations] rather than the built-in drawing.
func shows_animations() -> bool:
	return animations != null and animations.is_usable() and (Engine.is_editor_hint() or sprite != null)

## Makes, updates or removes its sprite as [member animations] asks.
func _on_animations_changed() -> void:
	queue_redraw()
	if Engine.is_editor_hint() or not machine or not is_inside_tree():
		return
	if not animations or not animations.is_usable():
		if sprite:
			remove_child(sprite)
			sprite.queue_free()
			sprite = null
		return
	if not sprite:
		# A "Visual" of its own stays.
		if has_node(^"Visual"):
			return
		sprite = MDSCharacterSprite.make(animations)
		add_child(sprite)
		move_child(sprite, 0)
		if not machine.state_changed.is_connected(_on_state_shown):
			machine.state_changed.connect(_on_state_shown)
		_on_state_shown(&"", machine.get_state())
	elif sprite.animations != animations:
		sprite.setup(animations)
	sprite.set_facing(facing)

func _on_state_shown(_from: StringName, to: StringName) -> void:
	if not sprite:
		return
	if to in [&"Hurt", &"Stagger", &"Dead", &"Stunned"]:
		sprite.clear_actions()
	var key := &"idle" if machine.states.get(to) is MDSMoveState else MDSAnimationKeys.of_state(to)
	sprite.set_base(key, dead_time if to == &"Dead" else 0.0, true)

## It walks rather than stands, when it has an animation for that.
func _show_moving() -> void:
	if not machine.current is MDSMoveState:
		return
	var moving := absf(velocity.x) > 10.0 and is_on_floor()
	sprite.set_base(&"walk" if moving and animations.has_key(&"walk") else &"idle")

## The look of it in the editor, where nothing plays.
func _draw_preview() -> void:
	var texture := animations.get_frames().get_frame_texture(animations.resolve(&"idle"), 0)
	if not texture:
		return
	var flip := (facing < 0) == animations.art_faces_right
	var at := Vector2(animations.offset.x * facing, animations.offset.y)
	draw_set_transform(at, 0.0, animations.scale * Vector2(-1.0 if flip else 1.0, 1.0))
	draw_texture(texture, -texture.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not shows_animations():
		_draw_look()
	elif Engine.is_editor_hint():
		_draw_preview()
	if stunned_left > 0.0:
		draw_arc(Vector2(0, -body_size.y * 0.7), 10.0, 0, TAU, 12, Color(1, 1, 0.5, 0.7), 2.0)

func _draw_look() -> void:
	var w := body_size.x
	var h := body_size.y
	var c := body_color
	var f := float(facing)
	var eye := Color(1.0, 0.95, 0.7)
	match look:
		Look.BAT:
			var flap := sin(Time.get_ticks_msec() * 0.02) * h * 0.3
			draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.9, -flap), Vector2(0, -h * 0.2), Vector2(w * 0.9, -flap), Vector2(0, h * 0.3)]), c.darkened(0.2))
			draw_circle(Vector2.ZERO, h * 0.35, c)
			draw_circle(Vector2(f * h * 0.15, -h * 0.05), 3.0, eye)
		Look.TURRET:
			draw_rect(Rect2(-w * 0.5, -h * 0.2, w, h * 0.7), c.darkened(0.3))
			draw_circle(Vector2(0, -h * 0.1), w * 0.38, c)
			draw_line(Vector2(0, -h * 0.1), Vector2(f * w * 0.6, -h * 0.1), c.darkened(0.5), 6.0)
			draw_circle(Vector2(0, -h * 0.1), w * 0.14, eye)
		Look.WORM:
			for i in 4:
				draw_circle(Vector2(-f * i * w * 0.18, h * 0.5 - i * h * 0.22), w * (0.32 - i * 0.04), c.darkened(i * 0.08))
			draw_circle(Vector2(f * w * 0.08, -h * 0.1), 3.0, eye)
		Look.KNIGHT:
			draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.45, h * 0.5), Vector2(w * 0.45, h * 0.5), Vector2(w * 0.35, -h * 0.2), Vector2(-w * 0.35, -h * 0.2)]), c)
			draw_circle(Vector2(0, -h * 0.32), w * 0.28, c.lightened(0.15))
			draw_line(Vector2(-w * 0.2, -h * 0.5), Vector2(-w * 0.32, -h * 0.75), c.lightened(0.3), 4.0)
			draw_line(Vector2(w * 0.2, -h * 0.5), Vector2(w * 0.32, -h * 0.75), c.lightened(0.3), 4.0)
			draw_circle(Vector2(f * w * 0.1, -h * 0.32), 4.0, eye)
			draw_line(Vector2(f * w * 0.4, 0), Vector2(f * w * 0.95, -h * 0.35), Color(0.8, 0.82, 0.86), 5.0)
		_:
			var shell := PackedVector2Array()
			for i in 13:
				var t := PI * i / 12.0
				shell.append(Vector2(cos(t) * w * 0.5, h * 0.5 - sin(t) * h * (0.95 if look == Look.BEETLE else 0.8)))
			draw_colored_polygon(shell, c)
			draw_line(Vector2(-w * 0.45, h * 0.5), Vector2(w * 0.45, h * 0.5), c.darkened(0.4), 3.0)
			if look == Look.BEETLE:
				draw_line(Vector2(f * w * 0.3, h * 0.1), Vector2(f * w * 0.75, -h * 0.25), c.lightened(0.25), 4.0)
			draw_circle(Vector2(f * w * 0.25, h * 0.1), 3.0, eye)

# --- Shared states ------------------------------------------------------------------------------

## Standing (the plain enemy's only state): falls, stops.
class Idle extends MDSEnemyState:
	func physics_update(delta: float) -> void:
		enemy.fall(delta)
		enemy.halt(delta)
		enemy.move()

## Knocked back by a hit: no control until the hit-stun ends, then back to its resume state.
class Hurt extends MDSEnemyState:
	func physics_update(delta: float) -> void:
		enemy.fall(delta)
		enemy.move()
		if elapsed() > 0.08 and not enemy.knockback.is_stunned() and enemy.stunned_left <= 0.0:
			machine.force(enemy.resume_state)

## Dying: harmless, it falls, fades and is gone.
class Dead extends MDSEnemyState:
	func enter(_previous: StringName, _data: Dictionary) -> void:
		enemy.contact.active = false
		enemy.contact.set_deferred(&"monitoring", false)
		enemy.hurtbox.enabled = false
		enemy.set_deferred(&"collision_layer", 0)
		var tw := enemy.create_tween()
		tw.tween_property(enemy, "modulate:a", 0.0, enemy.dead_time)
		tw.tween_callback(enemy.queue_free)

	func physics_update(delta: float) -> void:
		enemy.fall(delta)
		enemy.halt(delta, 600.0)
		enemy.move()
