@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_pour.svg")
class_name MDSPour
extends MDSSwitch
## Pours from one vessel into another, as much as fits: jars of water, scales with sand, a tank and its
## pump. How much is in a vessel is a story flag with a number, so several of these around the same
## vessels make a measuring puzzle: a jar of five, a jar of three, and exactly four are wanted
## ([MDSPuzzle] or a gate that requires [code]flag:<jar>=4[/code]).
##
## [member source] is the vessel it pours from; empty: a spring that never runs dry, so it fills
## [member flag] up. [member flag] is the vessel it pours into; empty: a drain, so it empties
## [member source]. The rest is an [MDSSwitch]'s: [member trigger], [member prompt], [member requires],
## and [signal turned] with what is in [member flag] (or, for a drain, in [member source]) afterwards.
## With nothing to pour, or no room for it, it is refused.
##
## A GLB room shows how full a vessel is with a dial clip: an animation with the flag and its size as steps.

## Poured this much.
signal poured(amount: int)

## The story flag of the vessel it pours from. Empty: a spring.
@export var source := "":
	set(v):
		source = v
		_update_meta()
## How much is in [member source] before anyone touches it.
@export_range(0, 100) var source_start := 0
## How much [member flag] holds.
@export_range(1, 100) var capacity := 5:
	set(v):
		capacity = maxi(1, v)
		_update_meta()
## How much is in [member flag] before anyone touches it.
@export_range(0, 100) var start := 0

func _init() -> void:
	mode = Mode.CYCLE
	trigger = Trigger.INTERACT
	prompt = "Pour"

func _validate_property(property: Dictionary) -> void:
	if property.name in ["mode", "time", "steps", "start_step", "value"]:
		property.usage = PROPERTY_USAGE_NO_EDITOR

func _ready() -> void:
	mode = Mode.CYCLE
	steps = capacity + 1
	start_step = start
	super()
	var kit := MDSGameplay.find_from(self) if not Engine.is_editor_hint() else null
	if kit and not source.is_empty() and not kit.flags.has(MDSGameplay.normalize_id(source)):
		kit.set_flag(source, source_start)

func _update_meta() -> void:
	if steps != capacity + 1:
		steps = capacity + 1 # which comes back here
	else:
		super()

## How much is in the vessel [param vessel] now.
func amount(vessel: String) -> int:
	var kit := MDSGameplay.find_from(self)
	var otherwise := source_start if vessel == source else start
	var v: Variant = kit.get_flag(vessel, otherwise) if kit else otherwise
	return int(v) if v is int or v is float else otherwise

## How much would be poured now.
func pours() -> int:
	var have := amount(source) if not source.is_empty() else capacity
	return have if flag.is_empty() else mini(have, capacity - amount(flag))

func activate() -> void:
	var kit := MDSGameplay.find_from(self)
	if not _is_allowed():
		refused.emit()
		return
	var n := pours()
	if n <= 0 or not kit:
		refused.emit()
		return
	if not source.is_empty():
		kit.set_flag(source, amount(source) - n)
	if not flag.is_empty():
		kit.set_flag(flag, amount(flag) + n)
	poured.emit(n)
	turned.emit(amount(flag if not flag.is_empty() else source))
	switched.emit(true)
	queue_redraw()
