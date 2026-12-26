@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_tipping_basin.svg")
class_name MDSTippingBasin
extends MDSPlatform
## A basin on an axle that fills, and tips over when it is full: what it held runs along the floor as a
## wave ([MDSWave], put one under it) that knocks enemies over and carries the player along. A blow tips it
## early, away from who struck it, once it holds enough ([member tips_from]): so the player says when, and
## to which side. Meanwhile its rim can be stood on; as it tips there is nothing to stand on.
##
## [member size] is its rim, seen from the side: the node is the axle and the middle of the rim.
##
## In MDS 2.5D an [code]MDS25DObject[/code] under it that names a [code]part[/code] of the room's 3D scene
## tips that part about its origin. [member water] is what rises in it, and [member pours] is seen while it
## runs out, each with a part of its own.

## It is as full as it gets, and about to tip.
signal filled
## It tips to [param side] (-1 left, 1 right).
signal tipped(side: int)
## It is upright again, and fills.
signal righted

enum State { FILLING, FULL, TIPPING, POURING, RIGHTING }
enum Tips { AWAY, LEFT, RIGHT }

## Seconds until it is full.
@export_range(0.5, 120.0, 0.1, "or_greater") var fill_time := 9.0
## How full it is at first (0 to 1).
@export_range(0.0, 1.0, 0.01) var starts_at := 0.5
## Conditions to fill (empty: always).
@export var fills_when: PackedStringArray = []
## Seconds it trembles, full, before it tips by itself.
@export_range(0.0, 60.0, 0.1) var full_time := 1.2
## Which side it tips to. AWAY: away from the blow; by itself to the side it tipped to last.
@export var tips: Tips = Tips.AWAY
## How far it tips (degrees).
@export_range(20.0, 160.0, 1.0) var tip_angle := 100.0
## Seconds it tips.
@export_range(0.1, 5.0, 0.05) var tip_time := 0.45
## A blow tips it from this full on (0 to 1).
@export_range(0.0, 1.0, 0.01) var tips_from := 0.3
## Seconds it stays over.
@export_range(0.0, 20.0, 0.1) var pour_time := 1.1
## How deep it is under its rim (px): there it can be struck.
@export var bowl := 64.0:
	set(v):
		bowl = maxf(8.0, v)
		queue_redraw()
@export_group("Water")
## What rises in it as it fills, placed where it is when it is full.
@export var water: NodePath
## How far that rises (px).
@export var water_rise := 40.0
## What is seen only while it runs out, over its right lip as made.
@export var pours: NodePath

var state: State = State.FILLING
## How full it is (0 to 1).
var full := 0.0
var _side := 1.0
var _left := 0.0
var _whole := 1.0
var _kit: MDSGameplay
var _wave: MDSWave
var _water: Node2D
var _pours: Node2D
var _water_at := Vector2.ZERO
var _pours_at := Vector2.ZERO
var _part := 0.0 ## how full it was as it tipped

func _init() -> void:
	size = Vector2(128, 16)

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	full = starts_at
	_side = -1.0 if tips == Tips.LEFT else 1.0
	_kit = MDSGameplay.find_from(self)
	for c in get_children():
		if c is MDSWave:
			_wave = c as MDSWave
	_water = get_node_or_null(water) as Node2D if not water.is_empty() else null
	_pours = get_node_or_null(pours) as Node2D if not pours.is_empty() else null
	if _water:
		_water_at = _water.position
	if _pours:
		_pours_at = _pours.position
	var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, Vector2(size.x, bowl + size.y))
	hb.name = "Struck"
	hb.position.y = bowl * 0.5
	add_child(hb)
	_show_water()

## A blow tips it, if it holds enough.
func mds_take_hit(info: MDSDamageInfo) -> int:
	if state != State.FILLING and state != State.FULL or full < tips_from:
		return 0
	if tips == Tips.AWAY and info and info.origin != Vector2.INF:
		_side = 1.0 if info.origin.x <= global_position.x else -1.0
	_tip()
	return 1

func _tip() -> void:
	_part = full
	_enter(State.TIPPING, tip_time)
	set_solid(false)
	tipped.emit(int(_side))

func _enter(to: State, seconds: float) -> void:
	state = to
	_whole = maxf(seconds, 0.01)
	_left = _whole

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_left -= delta
	var done := clampf(1.0 - _left / _whole, 0.0, 1.0)
	match state:
		State.FILLING:
			if fills_when.is_empty() or _kit and _kit.are_met(fills_when):
				full = minf(1.0, full + delta / fill_time)
			if full >= 1.0:
				_enter(State.FULL, full_time)
				filled.emit()
		State.FULL:
			rotation = deg_to_rad(1.6) * sin(done * _whole * 24.0) * done
			if _left <= 0.0:
				_tip()
		State.TIPPING:
			rotation = deg_to_rad(tip_angle) * _side * done * done
			if _left <= 0.0:
				full = 0.0
				if _wave:
					# From under its lip.
					_wave.send(global_position + Vector2(_side * size.x * 0.5, bowl), _side, lerpf(0.45, 1.0, _part))
				_enter(State.POURING, pour_time)
		State.POURING:
			if _left <= 0.0:
				_enter(State.RIGHTING, tip_time * 2.5)
		State.RIGHTING:
			rotation = deg_to_rad(tip_angle) * _side * (1.0 - smoothstep(0.0, 1.0, done))
			if _left <= 0.0:
				rotation = 0.0
				state = State.FILLING
				set_solid(true)
				righted.emit()
	_show_water()

func _show_water() -> void:
	if _water:
		_water.visible = (state == State.FILLING or state == State.FULL) and full > 0.02
		_water.position = _water_at + Vector2(0, water_rise * (1.0 - full))
	if _pours:
		_pours.visible = state == State.POURING and _left > _whole * 0.3
		# It falls straight down from the side it tipped to.
		_pours.rotation = -rotation
		_pours.position = Vector2(_pours_at.x * _side, _pours_at.y).rotated(-rotation)

func platform_kind() -> String:
	return "tipping basin"

func _draw() -> void:
	super()
	var w := size.x * 0.5
	var deep := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		deep.append(Vector2(w * cos(a), 1.0 + bowl * sin(a)))
	draw_colored_polygon(deep, Color(color, 0.8))
	draw_circle(Vector2.ZERO, 5.0, Color(0.95, 0.8, 0.45))
	if full > 0.02 and not Engine.is_editor_hint():
		draw_rect(Rect2(-w * 0.8, bowl * 0.7 * (1.0 - full), w * 1.6, 4.0), Color(0.55, 0.85, 0.95))
