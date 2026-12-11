@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSLightSensitive
extends Node2D
## Light as a game mechanic: tells when [MDSLight]s light its spot, and can show or hide a node
## with it. Platforms that exist only in light, thorny growth that pulls back from it, a door that
## opens when a lantern is brought near, enemies that flee it. Worked out on the CPU from the
## lights ([method MDSLights.light_at]), so it works with any renderer, pipeline or not.

## Emitted when its spot becomes lit.
signal lit
## Emitted when its spot goes dark again.
signal unlit

enum Mode {
	SIGNAL_ONLY, ## just the signals
	SHOW_WHEN_LIT, ## the target is there (seen and solid) only while lit
	HIDE_WHEN_LIT, ## the target goes away while lit
}

## How much light counts as lit (1: about a light's full brightness at its middle).
@export_range(0.0, 4.0, 0.01) var threshold := 0.3
## What it shows or hides.
@export var mode: Mode = Mode.SIGNAL_ONLY
## The node shown or hidden (its collision shapes turn on and off with it). Empty: the parent.
@export var target: NodePath
## Also counts the running Look's ambient light (a bright room lights everything).
@export var count_ambient := false
## Seconds the target takes to fade in or out.
@export_range(0.0, 3.0, 0.05) var fade_time := 0.25

var _lit := false
var _level := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_set_target(false, true)

## How much light reaches it now.
func get_light() -> float:
	return _level

func is_lit() -> bool:
	return _lit

## The light level at its spot this frame.
func measure() -> float:
	var v := MDSLights.light_at(get_tree(), global_position)
	if count_ambient:
		var p := MDSPipeline.get_active(get_tree())
		var look := p.get_active_asset() if p else null
		if look:
			v += look.ambient_level
	return v

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_level = measure()
	# A little hysteresis, so a flickering light doesn't toggle it every frame.
	var now := _level >= threshold if not _lit else _level >= threshold * 0.8
	if now != _lit:
		_lit = now
		_set_target(now, false)
		if now:
			lit.emit()
		else:
			unlit.emit()

func _target() -> Node:
	return get_node_or_null(target) if not target.is_empty() else get_parent()

func _set_target(is_lit_now: bool, instant: bool) -> void:
	if mode == Mode.SIGNAL_ONLY:
		return
	var t := _target()
	if t == null or t == self:
		return
	var on := is_lit_now if mode == Mode.SHOW_WHEN_LIT else not is_lit_now
	_set_solid(t, on)
	if t is CanvasItem:
		var ci := t as CanvasItem
		if instant or fade_time <= 0.0:
			ci.modulate.a = 1.0 if on else 0.0
			ci.visible = on
		else:
			ci.visible = true
			var tw := ci.create_tween()
			tw.tween_property(ci, "modulate:a", 1.0 if on else 0.0, fade_time)
			if not on:
				tw.tween_callback(func() -> void: ci.visible = false)

static func _set_solid(n: Node, on: bool) -> void:
	if n is CollisionShape2D or n is CollisionPolygon2D:
		n.set_deferred(&"disabled", not on)
	for c in n.get_children():
		_set_solid(c, on)
