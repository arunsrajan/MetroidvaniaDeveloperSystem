@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSLookBlendByFlag
extends Node
## Blends an [MDSLookOverride] into the running Look by a Gameplay Kit flag: a region whose colors
## come back once you heal it ([member override] "restored" while the flag is on), a "withered"
## grade until a boss falls, night after an event. A flag holding a number from 0 to 1 blends by
## that much (a region healed bit by bit). Without a Gameplay Kit, set [member progress] from code.

## What blends in.
@export var override: MDSLookOverride
## The Gameplay Kit flag read. Empty: only [member progress] counts.
@export var flag := ""
## The weight while the flag is on (true or a non-zero number other than a 0..1 share).
@export_range(0.0, 1.0, 0.01) var weight_when_on := 1.0
## The weight while it is off.
@export_range(0.0, 1.0, 0.01) var weight_when_off := 0.0
## Seconds the change takes.
@export_range(0.0, 10.0, 0.1) var fade_time := 2.0
## Overrides of higher priority apply over lower ones.
@export var priority := 50
## The weight from code (0..1), when no flag is set or no Gameplay Kit runs.
@export_range(0.0, 1.0, 0.01) var progress := 0.0:
	set(v):
		progress = clampf(v, 0.0, 1.0)
		if is_inside_tree():
			_apply(progress, fade_time)

var _gameplay: MDSGameplay

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_connect.call_deferred()

func _connect() -> void:
	_gameplay = MDSGameplay.find_from(self) if not flag.is_empty() else null
	if _gameplay:
		_gameplay.flag_changed.connect(_on_flag)
		_apply(weight_for(_gameplay.get_flag(flag, false)), 0.0)
	else:
		_apply(progress, 0.0)

## The weight a flag's [param value] gives.
func weight_for(value: Variant) -> float:
	if value is float and value >= 0.0 and value <= 1.0:
		return lerpf(weight_when_off, weight_when_on, value)
	return weight_when_on if value else weight_when_off

func _on_flag(f: String, value: Variant) -> void:
	if f == flag:
		_apply(weight_for(value), fade_time)

func _id() -> StringName:
	return StringName("blend_by_flag_%d" % get_instance_id())

func _apply(w: float, time: float) -> void:
	var pipeline := MDSPipeline.get_active(get_tree())
	if pipeline and override:
		pipeline.set_override(_id(), override, w, time, priority)

func _exit_tree() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	var pipeline := MDSPipeline.get_active(get_tree())
	if pipeline:
		pipeline.clear_override(_id(), 0.0)
