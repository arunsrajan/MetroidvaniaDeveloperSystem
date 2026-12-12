@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_shortcut_door.svg")
class_name MDSShortcutDoor
extends Node2D
## A shortcut in one node: a barrier with a switch on one side of it. The switch sets the door's own
## [member flag], which opens the barrier for good (kept in the save), so the door opens only from
## the switch's side: from the other side the barrier is in the way of the switch. Place it in a
## doorway, standing on the floor (its origin is the middle of the barrier's bottom).
##
## It is an [MDSGateBarrier] and an [MDSSwitch], made when the game runs. With [member flag] empty,
## the editor names one for it ([code]shortcut_<scene>_<node>[/code]) the first time it is in a
## saved scene. It writes [code]mds_grants[/code] and [code]mds_requires[/code] metadata for that
## flag, so the analysis treats the way through as one-way until the switch's side is reached.

## Emitted when it opens (not when it starts open after a load).
signal opened

enum SwitchSide { LEFT, RIGHT }
enum Trigger { INTERACT, STEP }

## The story flag its switch sets and its barrier needs. Empty: named for it.
@export var flag := "":
	set(v):
		flag = v
		_update_meta()
## The side its switch is on, the only side it opens from.
@export var switch_side: SwitchSide = SwitchSide.LEFT:
	set(v):
		switch_side = v
		queue_redraw()
## How far the switch stands from the middle of the barrier (px).
@export var switch_distance := 72.0:
	set(v):
		switch_distance = v
		queue_redraw()
## INTERACT: the player presses interact at the switch. STEP: stepping on it opens the door.
@export var trigger: Trigger = Trigger.INTERACT
## Shown over the switch while the player can interact (INTERACT).
# l10n: game
@export var prompt := "Open"
## The barrier's size (px), standing on its bottom middle.
@export var size := Vector2(32, 128):
	set(v):
		size = v
		queue_redraw()
## Seconds the opening takes.
@export var open_time := 0.6
## The colour the barrier is drawn in.
@export var bar_color := Color(0.35, 0.3, 0.26):
	set(v):
		bar_color = v
		queue_redraw()

var barrier: MDSGateBarrier
var switch: MDSSwitch

func _enter_tree() -> void:
	if Engine.is_editor_hint() and flag.is_empty():
		_name_flag.call_deferred()

func _ready() -> void:
	_update_meta()
	if Engine.is_editor_hint():
		queue_redraw()
		return
	if flag.is_empty():
		var game := MDSWorldGame.instance
		flag = flag_for(game.object_id(self) if game else String(name))
	switch = MDSSwitch.new()
	switch.name = "Switch"
	switch.flag = flag
	switch.mode = MDSSwitch.Mode.ONE_SHOT
	switch.trigger = MDSSwitch.Trigger.STEP if trigger == Trigger.STEP else MDSSwitch.Trigger.INTERACT
	switch.prompt = prompt
	switch.position = Vector2(_side() * switch_distance, -switch.size.y * 0.5)
	add_child(switch)
	barrier = MDSGateBarrier.new()
	barrier.name = "Barrier"
	barrier.requires = PackedStringArray(["flag:" + MDSGameplay.normalize_id(flag)])
	barrier.open_time = open_time
	barrier.bar_color = bar_color
	barrier.collision_layer = MDSGameplaySetup.bit("world")
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.position = Vector2(0, -size.y * 0.5)
	barrier.add_child(cs)
	barrier.opened.connect(func() -> void:
		queue_redraw()
		opened.emit())
	add_child(barrier)

func _side() -> float:
	return -1.0 if switch_side == SwitchSide.LEFT else 1.0

## Whether it is open.
func is_open() -> bool:
	return barrier != null and barrier.is_open

## Opens it now, as its switch would.
func open() -> void:
	if switch:
		switch.activate()

func _name_flag() -> void:
	if not flag.is_empty() or not is_inside_tree():
		return
	var host := owner if owner else get_tree().edited_scene_root if get_tree() else null
	if not host or host.scene_file_path.is_empty():
		return
	flag = flag_for(host.scene_file_path.get_file().get_basename() + "_" + String(name))

## The flag named for a door from [param where] (a scene and node name, or an object id):
## [code]shortcut_[/code] and the letters and digits of it, the rest as underscores.
static func flag_for(where: String) -> String:
	var re := RegEx.create_from_string("[^a-z0-9]+")
	return "shortcut_" + re.sub(where.to_lower(), "_", true).strip_edges().trim_prefix("_").trim_suffix("_")

func _update_meta() -> void:
	if flag.strip_edges().is_empty():
		for key: StringName in [&"mds_grants", &"mds_requires"]:
			if has_meta(key):
				remove_meta(key)
		return
	var f := PackedStringArray(["flag:" + MDSGameplay.normalize_id(flag)])
	set_meta(&"mds_grants", f)
	set_meta(&"mds_requires", f.duplicate())

## Its rect in the room's axes, for the Room view's handles.
func get_effect_rect() -> Rect2:
	return Rect2(Vector2(-size.x * 0.5, -size.y), size)

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var r := get_effect_rect()
	draw_rect(r, bar_color)
	for i in range(1, 4):
		var x := lerpf(r.position.x, r.end.x, i / 4.0)
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), bar_color.darkened(0.4), 2.0)
	draw_rect(r, bar_color.darkened(0.6), false, 2.0)
	# The switch on its side, and an arrow: it opens from there.
	var s := _side()
	var at := Vector2(s * switch_distance, -24.0)
	draw_rect(Rect2(at + Vector2(-12, 12), Vector2(24, 12)), Color(0.3, 0.26, 0.22))
	draw_line(at + Vector2(0, 14), at + Vector2(-s * 10, -14), Color(0.6, 0.55, 0.5), 4.0)
	draw_circle(at + Vector2(-s * 10, -14), 6.0, Color(0.85, 0.5, 0.35))
	var y := -size.y - 14.0
	var tip := Vector2(-s * (size.x * 0.5 + 18), y)
	draw_line(Vector2(s * (size.x * 0.5 + 18), y), tip, Color(0.9, 0.85, 0.5), 3.0)
	draw_line(tip, tip + Vector2(s * 8, -6), Color(0.9, 0.85, 0.5), 3.0)
	draw_line(tip, tip + Vector2(s * 8, 6), Color(0.9, 0.85, 0.5), 3.0)
