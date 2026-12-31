@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_health.svg")
class_name MDSHealth
extends Node
## Health of the player, an enemy, a boss or a breakable: a child of it. Hits come through its
## [MDSHurtbox] ([method apply_damage]), from MDS's environment effects (lava, steam vents,
## rockfall call [method mds_environment_hurt] or [method take_damage] on the body, which forward
## here) and from scripts. A hit does
## [code]max(1, round(amount * resistance(type) * multiplier) - defense)[/code], then makes the
## owner invulnerable for [member iframe_time] seconds and flashes its look white.
##
## It also holds statuses ([MDSStatusEffect], [method apply_status]): poison and burn hurt a little
## every tick, slow and freeze change how its owner moves ([method get_speed_factor],
## [method is_frozen]), and the owner is tinted while one lasts. A hit carrying a status
## ([member MDSDamageInfo.status]) applies it. They end on death and [method revive].
##
## [b]Points and health.[/b] Damage and healing are given in points. A point is one health unless
## [member unit] says it is more: a player whose [member MDSGameplay.health_unit] is 20 has 100
## health where it had 5, and a hit of one point takes 20 of them. [member current] and
## [method get_max] count health.

signal damaged(info: MDSDamageInfo)
signal healed(amount: int)
signal died
signal health_changed(current: int, max: int)
## A status was put on it, or applied again ([method apply_status]).
signal status_applied(effect: MDSStatusEffect)
## A status ran out or was cleared.
signal status_ended(effect: MDSStatusEffect)
## Its statuses changed: one started, ended or stacked (the owner refreshes its speed).
signal statuses_changed

const FLASH_SHADER := "res://addons/MetroidvaniaDeveloperSystem/gameplay/shaders/hit_flash.gdshader"

## Its maximum health, defense and resistances. Empty: 5 health, no defense.
@export var stats: MDSCombatStats
## Seconds of invulnerability after a hit (0: none, enemies usually).
@export var iframe_time := 0.8
## Flash the look white on a hit ([member visual], with the hit-flash shader).
@export var flash_on_hit := true
## What flashes. Empty: the owner's "Visual" child, else the owner.
@export var visual: CanvasItem
## Takes no damage at all (debug, cutscenes).
@export var invulnerable := false
## Damage taken is multiplied by this (the options' assist mode sets it on the player).
@export var damage_taken_multiplier := 1.0

## 0 to 1: how bright hit flashes are, for everyone (the options' flash slider; 0: none).
static var flash_scale := 1.0

## How much health a point of damage or healing is ([member MDSGameplay.health_unit] on the player).
var unit := 1
var current := 5
var _max := 5
var _iframes := 0.0
var _flash := 0.0
var _dead := false
## Its statuses: {effect, left, next_tick, stacks, strength (the resistance, up to 1 for slow and
## freeze)}.
var statuses: Array[Dictionary] = []
var _status_fx: Dictionary = {} ## id -> particles node
var _tint_base := Color(1, 1, 1, 1)
var _tinted := false
## Random numbers for status chances (seeded by tests).
var rng := RandomNumberGenerator.new()

## The MDSHealth of [param node]: itself, a child, or what its get_health_component() returns.
static func of(node: Node) -> MDSHealth:
	if not is_instance_valid(node):
		return null
	if node is MDSHealth:
		return node
	if node.has_method(&"get_health_component"):
		var own: Variant = node.call(&"get_health_component")
		if own is MDSHealth:
			return own
	# A body not ready yet has no component to give: its child.
	for c in node.get_children():
		if c is MDSHealth:
			return c
	return null

## The damage a hit of [param amount] of [param damage_type] does against [param p_stats]
## (resistance, then [param multiplier], then defense; at least 1).
static func compute(amount: int, damage_type: String, p_stats: MDSCombatStats, multiplier := 1.0) -> int:
	var res := p_stats.resistance(damage_type) if p_stats else 1.0
	var defense := p_stats.defense if p_stats else 0
	return maxi(1, roundi(amount * res * multiplier) - defense)

func _ready() -> void:
	if not stats:
		stats = MDSCombatStats.make(5)
	_max = stats.max_health
	current = _max

## The owner (what the health belongs to).
func get_owner_body() -> Node:
	return get_parent()

func get_max() -> int:
	return _max

## Sets the maximum (filling up to it with [param fill]).
func set_max(value: int, fill := false) -> void:
	_max = maxi(1, value)
	current = _max if fill else mini(current, _max)
	health_changed.emit(current, _max)

func set_current(value: int) -> void:
	current = clampi(value, 0, _max)
	_dead = current <= 0
	health_changed.emit(current, _max)

func is_dead() -> bool:
	return _dead

## Whether a hit lands now (alive, not invulnerable, no invulnerability frames left).
func can_be_hurt(info: MDSDamageInfo = null) -> bool:
	if _dead or invulnerable:
		return false
	return _iframes <= 0.0 or (info != null and info.ignores_iframes)

func is_invincible() -> bool:
	return _iframes > 0.0

## Takes the hit [param info] ([param multiplier]: the hurtbox's). Returns the damage done (0:
## it didn't land).
func apply_damage(info: MDSDamageInfo, multiplier := 1.0) -> int:
	if not info or not can_be_hurt(info):
		return 0
	var dmg := compute(info.amount, info.damage_type, stats, multiplier * damage_taken_multiplier)
	if info.status_tick:
		dmg = roundi(info.amount * damage_taken_multiplier)
	if unit > 1:
		# The same whole points as ever, then what assist mode leaves of them: half a point counts too.
		var points := info.amount if info.status_tick else compute(info.amount, info.damage_type, stats, multiplier)
		dmg = maxi(1, roundi(points * unit * damage_taken_multiplier))
	if damage_taken_multiplier <= 0.0:
		dmg = 0
	current = maxi(0, current - dmg)
	if not info.status_tick:
		_iframes = iframe_time
	if not info.status_tick and flash_on_hit and flash_scale > 0.0 and bool(MDSGameplaySetup.setting("feel/hit_flash")):
		_start_flash()
	if dmg > 0 and bool(MDSGameplaySetup.setting("feel/damage_numbers")):
		var body := get_parent() as Node2D
		if body and body.is_inside_tree():
			MDSDamageNumber.spawn(body, dmg, body.is_in_group(&"player"))
	damaged.emit(info)
	health_changed.emit(current, _max)
	if current <= 0 and not _dead:
		_dead = true
		clear_statuses()
		died.emit()
	elif info.status and not info.status_tick and rng.randf() < info.status_chance:
		apply_status(info.status, info.source)
	return dmg

## Physical damage from a script (and from environment effects that call it).
func take_damage(amount: float) -> int:
	return apply_damage(MDSDamageInfo.make(maxi(1, roundi(amount)), "physical"))

## Damage from an MDS environment effect ([param effect]: the lava, the steam vent...). Lava sends
## the player back to safe ground ([member MDSDamageInfo.respawn]).
func mds_environment_hurt(amount: float, effect: Node) -> int:
	var info := MDSDamageInfo.make(maxi(1, roundi(amount)), "environment", effect)
	info.respawn = effect is MDSLava or effect is MDSLavaFall
	return apply_damage(info)

## Gives back [param amount] points of health.
func heal(amount: int) -> void:
	if _dead or amount <= 0 or current >= _max:
		return
	var before := current
	current = mini(_max, current + amount * unit)
	healed.emit(current - before)
	health_changed.emit(current, _max)

func heal_full() -> void:
	_dead = false
	var before := current
	current = _max
	if current > before:
		healed.emit(current - before)
	health_changed.emit(current, _max)

## Back to life with full health (a respawn).
func revive() -> void:
	_dead = false
	_iframes = 0.0
	clear_statuses()
	heal_full()

## Invulnerable for [param seconds] (dashing through, after a respawn).
func grant_iframes(seconds: float) -> void:
	_iframes = maxf(_iframes, seconds)

func _physics_process(delta: float) -> void:
	if not statuses.is_empty():
		_tick_statuses(delta)
	if _iframes > 0.0:
		_iframes = maxf(0.0, _iframes - delta)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 6.0)
		_set_flash(_flash)

func _start_flash() -> void:
	_flash = clampf(flash_scale, 0.0, 1.0)
	_set_flash(_flash)

## The look that flashes.
func get_visual() -> CanvasItem:
	if is_instance_valid(visual):
		return visual
	var o := get_parent()
	if o:
		var v := o.get_node_or_null(^"Visual")
		if v is CanvasItem:
			return v
		if o is CanvasItem:
			return o
	return null

static var _flash_shader: Shader

func _set_flash(amount: float) -> void:
	var v := get_visual()
	if not v:
		return
	if not _flash_shader and ResourceLoader.exists(FLASH_SHADER):
		_flash_shader = load(FLASH_SHADER)
	if _flash_shader and (not v.material or v.material is ShaderMaterial and (v.material as ShaderMaterial).shader == _flash_shader):
		if not v.material:
			var m := ShaderMaterial.new()
			m.shader = _flash_shader
			v.material = m
		(v.material as ShaderMaterial).set_shader_parameter(&"flash", amount)
	else:
		v.self_modulate = Color(1, 1, 1).lerp(Color(4, 4, 4), amount)

# --- Statuses -------------------------------------------------------------------------------------

## How strongly [param effect] takes hold on it: its resistance to the effect's damage type (0:
## immune, 1: fully, more: weak to it).
func status_strength(effect: MDSStatusEffect) -> float:
	return maxf(0.0, stats.resistance(effect.damage_type) if stats else 1.0)

## Puts [param effect] on it, scaled by its resistance (immune at 0): its ticks hurt
## [code]damage_per_tick * resistance[/code] (at least 1), a slow is [code]resistance[/code] as
## strong and a freeze lasts [code]resistance[/code] as long (both at most fully). Applied again,
## its [member MDSStatusEffect.stacking] decides. Returns whether it took hold (not when immune,
## dead, invulnerable or ignored).
func apply_status(effect: MDSStatusEffect, _source: Node = null) -> bool:
	if effect == null or _dead or invulnerable or effect.duration <= 0.0:
		return false
	var strength := status_strength(effect)
	if strength <= 0.0:
		return false
	var duration := effect.duration * (minf(strength, 1.0) if effect.freeze else 1.0)
	var e := _status_entry(effect.id)
	if e.is_empty():
		e = {"effect": effect, "left": duration, "next_tick": effect.tick_interval, "stacks": 1, "strength": strength}
		statuses.append(e)
		_start_status_fx(effect)
	else:
		match effect.stacking:
			MDSStatusEffect.Stacking.IGNORE:
				return false
			MDSStatusEffect.Stacking.EXTEND:
				e.left = float(e.left) + duration
			MDSStatusEffect.Stacking.STACK:
				e.stacks = mini(int(e.stacks) + 1, maxi(1, effect.max_stacks))
				e.left = maxf(float(e.left), duration)
			_:
				e.left = maxf(float(e.left), duration)
		e.effect = effect
		e.strength = strength
	_update_tint()
	status_applied.emit(effect)
	statuses_changed.emit()
	return true

## Whether status [param id] lasts on it now.
func has_status(id: String) -> bool:
	return not _status_entry(id).is_empty()

## Seconds status [param id] has left (0: none).
func status_time_left(id: String) -> float:
	var e := _status_entry(id)
	return float(e.left) if not e.is_empty() else 0.0

## How many times status [param id] is stacked (0: none).
func status_stacks(id: String) -> int:
	var e := _status_entry(id)
	return int(e.stacks) if not e.is_empty() else 0

## Ends status [param id]. Returns whether it had it.
func remove_status(id: String) -> bool:
	for i in statuses.size():
		if (statuses[i].effect as MDSStatusEffect).id == id:
			var e := statuses[i]
			statuses.remove_at(i)
			_end_status(e.effect)
			statuses_changed.emit()
			return true
	return false

## Ends every status (a bench, death, [MDSCureEffect]). Returns how many it had.
func clear_statuses() -> int:
	var n := statuses.size()
	var ended := statuses.duplicate()
	statuses.clear()
	for e in ended:
		_end_status(e.effect)
	if n > 0:
		statuses_changed.emit()
	return n

## Its speed with its statuses (1: unchanged): the slowest slow, 0 while frozen.
func get_speed_factor() -> float:
	var f := 1.0
	for e in statuses:
		var fx: MDSStatusEffect = e.effect
		if fx.freeze:
			return 0.0
		var strength := minf(float(e.strength), 1.0)
		f = minf(f, 1.0 - (1.0 - fx.speed_factor) * strength)
	return f

## Whether a freezing status holds it still now.
func is_frozen() -> bool:
	for e in statuses:
		if (e.effect as MDSStatusEffect).freeze:
			return true
	return false

func _status_entry(id: String) -> Dictionary:
	for e in statuses:
		if (e.effect as MDSStatusEffect).id == id:
			return e
	return {}

func _tick_statuses(delta: float) -> void:
	var ended: Array = []
	for e in statuses.duplicate():
		var fx: MDSStatusEffect = e.effect
		e.left = float(e.left) - delta
		if fx.damage_per_tick > 0 and fx.tick_interval > 0.0:
			e.next_tick = float(e.next_tick) - delta
			while float(e.next_tick) <= 0.0 and float(e.left) > -fx.tick_interval * 0.5 and not _dead:
				e.next_tick = float(e.next_tick) + fx.tick_interval
				var info := MDSDamageInfo.make(maxi(1, roundi(fx.damage_per_tick * int(e.stacks) * float(e.strength))), fx.damage_type)
				info.status_tick = true
				info.ignores_iframes = true
				info.attack_id = "status_" + fx.id
				apply_damage(info)
				if _dead:
					return
		if float(e.left) <= 0.0:
			ended.append(e)
	if ended.is_empty():
		return
	for e in ended:
		statuses.erase(e)
		_end_status(e.effect)
	statuses_changed.emit()

func _end_status(effect: MDSStatusEffect) -> void:
	var p: Node = _status_fx.get(effect.id)
	if is_instance_valid(p):
		p.queue_free()
	_status_fx.erase(effect.id)
	_update_tint()
	status_ended.emit(effect)

func _update_tint() -> void:
	var v := get_visual()
	if not v:
		return
	if statuses.is_empty():
		if _tinted:
			v.modulate = _tint_base
			_tinted = false
		return
	if not _tinted:
		_tint_base = v.modulate
		_tinted = true
	var t: Color = (statuses[-1].effect as MDSStatusEffect).tint
	var c := _tint_base.lerp(Color(t.r, t.g, t.b, _tint_base.a), clampf(t.a, 0.0, 1.0))
	c.a = _tint_base.a
	v.modulate = c

func _start_status_fx(effect: MDSStatusEffect) -> void:
	var body := get_parent() as Node2D
	if not body or not body.is_inside_tree() or not effect.show_particles and effect.particles == null:
		return
	var p: Node
	if effect.particles:
		p = effect.particles.instantiate()
	else:
		var c := CPUParticles2D.new()
		c.amount = 10
		c.lifetime = 0.8
		c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		c.emission_rect_extents = Vector2(14, 18)
		c.direction = Vector2(0, -1)
		c.spread = 20.0
		c.gravity = Vector2(0, -30)
		c.initial_velocity_min = 8.0
		c.initial_velocity_max = 22.0
		c.scale_amount_min = 2.0
		c.scale_amount_max = 3.5
		c.color = Color(effect.tint, 0.9)
		p = c
	p.name = "Status_" + effect.id
	body.add_child(p)
	_status_fx[effect.id] = p
