@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSPipelineZone
extends Area2D
## Swaps the running [MDSPipeline]'s Look while the player is inside (like a Unity Volume): a
## glowing grotto inside a dark cave, a hot vent's haze. Give it a CollisionShape2D for its
## area. When the player leaves, the Look it replaced comes back ([member restore_on_exit]).

## The Look inside: a ready-made id (spirit_forest, ember_depths...) or an MDSPipelineAsset path.
@export var look := "spirit_forest"
## Or an asset directly (wins over [member look]).
@export var look_asset: MDSPipelineAsset
## Nodes of these groups trigger it.
@export var trigger_groups: PackedStringArray = ["player"]
## Put the previous Look back on exit.
@export var restore_on_exit := true
## Seconds the Looks take to fade into each other (negative: the pipeline's transition_time).
@export_range(-1.0, 5.0, 0.05) var transition_time := -1.0

var _previous: MDSPipelineAsset
var _applied: MDSPipelineAsset
var _inside := 0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_entered)
	body_exited.connect(_on_exited)
	area_entered.connect(_on_entered)
	area_exited.connect(_on_exited)

## The Look this zone applies.
func get_look() -> MDSPipelineAsset:
	return look_asset if look_asset else MDSLooks.resolve(look)

func _triggers(n: Node) -> bool:
	for g in trigger_groups:
		if n.is_in_group(g):
			return true
	return false

func _on_entered(n: Node) -> void:
	if not _triggers(n):
		return
	_inside += 1
	if _inside == 1:
		enter()

func _on_exited(n: Node) -> void:
	if not _triggers(n):
		return
	_inside = maxi(_inside - 1, 0)
	if _inside == 0:
		exit()

## Applies the zone's Look (called when the player comes in).
func enter() -> void:
	var pipeline := MDSPipeline.get_active(get_tree())
	if not pipeline:
		return
	_previous = pipeline.asset
	_applied = get_look()
	pipeline.switch_look(_applied, transition_time)

## Puts the previous Look back (called when the player leaves), unless something else changed it
## meanwhile.
func exit() -> void:
	var pipeline := MDSPipeline.get_active(get_tree())
	if pipeline and restore_on_exit and pipeline.asset == _applied:
		pipeline.switch_look(_previous, transition_time)
	_previous = null
	_applied = null
