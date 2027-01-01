@tool
@icon("res://addons/MDS25D/icons/mds25d_object.svg")
class_name MDS25DObject
extends Node
## A 3D look for an MDS gameplay object, under it: pickups (a spinning gem, a coin, a heart, a
## glowing orb for an ability), benches, checkpoints, map boards, switches, doors, arena bars,
## barriers, breakable walls, NPCs, lore tablets, bars and ropes to swing on, run walls, rising ground, platforms that
## move, crumble or come and go, the thrown blade and the player's shadow. The 2D object still does everything (it is
## collected, sat on, opened, broken); this only follows it every frame, shows its state (a door
## opening, a switch thrown) and hides its 2D drawing. [MDS25DView] gives one to every object it
## knows ([method kind_of]) unless [member MDS25DView.auto_objects] is off; add your own to set a
## [member scene].
##
## In a room with a 3D scene of its own ([code]scene_3d[/code]) the object can be made there: give it
## an [MDS25DObject] whose [member part] names that part. It moves as the object moves (a platform),
## or stretches with it ([MDSRisingGround]: the part as made is the ground at its highest, its origin
## on its bottom; a raft, with a thickness, moves up and down). Kind [code]none[/code] gives an object
## no look at all: the room's scene shows it. Kind [code]current[/code] is running water ([MDSCurrent]) and [code]wind[/code] a stream of air (thin lines that run its way);
## on a raft it is the column of water that carries it, beside a [member part] for the raft. Under an [MDSPlane] the parts are what stands in that
## plane of the room: they are see-through while the player is behind them ([member away_alpha]).
## What goes out of the play plane ([MDSInDepth]: a pendulum that swings toward the camera) is drawn there,
## leaning as it swings, and what turns about its upright (a gate on its post) turned: it can cast a soft shadow on the floor that grows as it comes
## ([member floor_shadow]), and is see-through while it hangs in front of the player
## ([member covering_alpha]).
##
## A [member scene] with an AnimationPlayer (a .glb from Blender) shows the object's state with its own
## animations, found by name in any case, with or without "-loop": [code]Idle[/code] all the time,
## [code]Open[/code] once as a barrier, an arena door, a shortcut or a breakable wall opens (it stays at
## the end, and is there at once in a room come back to), [code]Shut[/code] as an arena door comes down,
## [code]Ring[/code] or [code]On[/code] as a switch is thrown, [code]Talk[/code] while an NPC talks. With an
## [code]Open[/code] of its own nothing slides it. An NPC's scene is a character facing +z, as an
## [MDS25DModel]'s: it turns to the side the NPC faces ([member toward_camera]).

## Kinds, and the classes that are each.
const KINDS := ["ability", "health", "coin", "gem", "bench", "checkpoint", "map_station", "switch",
	"door", "bars", "barrier", "breakable", "npc", "tablet", "swing", "run_wall", "blade", "shadow", "hazard", "rising_ground", "current", "wind", "platform", "none"]

## A 3D scene to show. Empty: the built-in shape of [member kind] (or [member MDS25DView.object_models]).
## A node named [code]Moving[/code] under its root is what opens: an arena door's goes up by the door's
## height; a door wider than it is tall slides aside, or with a node [code]Other[/code] too each half to
## its own side ([code]Moving[/code] the left one).
@export var scene: PackedScene:
	set(v):
		scene = v
		if is_inside_tree() and not Engine.is_editor_hint():
			rebuild()
## The built-in shape. auto: picked from the object's class ([method kind_of]).
@export_enum("auto", "ability", "health", "coin", "gem", "bench", "checkpoint", "map_station", "switch", "door", "bars", "barrier", "breakable", "npc", "tablet", "swing", "run_wall", "blade", "shadow", "hazard", "rising_ground", "current", "wind", "platform", "none") var kind := "auto"
## The part of the room's own 3D scene that is this object, by node name ([code]*[/code] for any
## ending, for several), instead of a shape of its own.
@export var part := ""
## How far in front of (+) or behind (-) the play plane it stands (m).
@export_range(-10.0, 10.0, 0.05) var depth := 0.0
## How much of an [MDSPlane]'s parts still shows while the player is in a plane behind it.
@export_range(0.0, 1.0, 0.01) var away_alpha := 0.18
## Turns an NPC's [member scene] this many degrees from straight sideways toward the camera.
@export_range(0.0, 90.0, 0.5) var toward_camera := 35.0
## Sizes its [member scene] (1: as made).
@export_range(0.05, 20.0, 0.01, "or_greater") var scene_scale := 1.0
## Hides the object's 2D drawing while the 3D shows.
@export var hide_2d := true
@export_group("In depth")
## How wide its shadow is on the floor under it (m; 0: none), when it moves out of the play plane. It is
## soft, and grows and darkens as the object comes, so the player sees where it will pass, and when.
@export_range(0.0, 20.0, 0.05, "or_greater") var floor_shadow := 0.0
## Where the floor under it ends, away from the camera (x, m) and toward it (y): the shadow stays on it.
@export var floor_edges := Vector2(-3.0, 1.4)
## How much of it shows while it is between the camera and the player (1: all of it).
@export_range(0.05, 1.0, 0.01) var covering_alpha := 0.38

## The 3D shown (top level in the 3D world).
var instance: Node3D
## The moving part (a door's panel, bars, a lever), or null.
var moving: Node3D
## The AnimationPlayer of its own [member scene], or null.
var player: AnimationPlayer
var _clips := {} ## state -> the scene's animation for it ("": none)
var _was_on := -1 ## a switch thrown or a way open when last looked at (-1: not looked at yet)
var _once := "" ## the clip playing once, before Idle
var _yaw := INF
var _object: Node2D
var _view: MDS25DView
var _kind := ""
var _time := 0.0
var _placed := Vector2.ZERO ## where the object was placed
var _placed_angle := 0.0
var _parts: Array = [] ## [Node3D, its position, rotation and scale as made]
var _hidden: Array = [] ## [CanvasItem, what it was, whole]
var _shown := -1.0 ## how much of an MDSPlane's parts shows
var _shadow: MeshInstance3D ## its shadow on the floor
var _floor_y := INF ## where that floor is (2D world px)
var _floor_at := -1 ## the physics frame it was looked for
var _box := AABB() ## its parts, round the first one of them
var _covers := 1.0 ## how much of them shows

## The built-in kind for [param n] ("" when it isn't an object MDS 2.5D knows).
static func kind_of(n: Node) -> String:
	if n is MDSAbilityPickup:
		return "ability"
	if n is MDSHealthUpgrade:
		return "health"
	if n is MDSCurrencyPickup:
		return "coin"
	if n is MDSPickup:
		return "gem"
	if n is MDSBench:
		return "bench"
	if n is MDSCheckpoint:
		return "checkpoint"
	if n is MDSMapStation:
		return "map_station"
	if n is MDSSwitch:
		return "switch"
	if n is MDSArenaDoor:
		return "bars"
	if n is MDSGateBarrier:
		return "barrier"
	if n is MDSBreakable:
		return "breakable"
	if n is MDSNPC:
		return "npc"
	if n is MDSLoreTablet:
		return "tablet"
	if n is MDSGate and (n as MDSGate).mode == MDSGate.Mode.INTERACT:
		return "door"
	if n is MDSSwingPoint:
		return "swing"
	if n is MDSRunWall:
		return "run_wall"
	if n is MDSRisingGround:
		return "rising_ground"
	if n is MDSCurrent:
		return "current"
	if (n is MDSMovingPlatform or n is MDSCrumblingPlatform or n is MDSTimedPlatform) and not _moved_by_clip(n):
		return "platform"
	if n is MDSReturningWeapon:
		return "blade"
	if n is MDSPlayerShadow:
		return "shadow"
	if n is MDSHazard and (n as MDSHazard).look != MDSHazard.Look.NONE and not _moved_by_clip(n):
		return "hazard"
	return ""

## Whether [param n] is moved by an [MDS25DClipBodies] (its look is a part of the room's 3D scene).
static func _moved_by_clip(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if p is MDS25DClipBodies:
			return true
		p = p.get_parent()
	return false

func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.connect(_on_pre_draw)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)
	_show_2d()

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# Before the object's own _ready, which may move it on (this is its child).
	var o := get_parent() as Node2D
	if o:
		var at := _in_room(o)
		_placed = at.origin
		_placed_angle = at.get_rotation()
	rebuild()

## Where [param o] is in its room: with what moves it moving too (the wave under a basin that tips).
static func _in_room(o: Node2D) -> Transform2D:
	var at := o.transform
	var over := o.get_parent()
	while over is Node2D and over != o.owner:
		at = (over as Node2D).transform * at
		over = over.get_parent()
	return at

## The kind shown: [member kind], else the object's.
func get_kind() -> String:
	return kind if not kind.is_empty() and kind != "auto" else kind_of(get_parent())

## Makes the 3D again.
func rebuild() -> void:
	if instance:
		instance.queue_free()
	instance = null
	moving = null
	player = null
	_clips.clear()
	_was_on = -1
	_once = ""
	_yaw = INF
	_object = get_parent() as Node2D
	if not _object:
		return
	_kind = get_kind()
	if _kind == "none" or not part.is_empty():
		if hide_2d:
			_hide_2d()
		return
	var view := _get_view()
	var ppm := view.pixels_per_metre if view else MDS25DSpace.DEFAULT_PPM
	var shown := scene
	if not shown and view:
		shown = view.object_model_for(_object, _kind)
	var holder := Node3D.new()
	holder.name = "%s_3D" % _object.name
	var made: Node3D
	if shown:
		var inst := shown.instantiate()
		made = inst as Node3D
		if not made and inst:
			inst.free()
	if not made:
		made = make_shape(_kind, _object, ppm)
	holder.add_child(made)
	moving = made.get_node_or_null(^"Moving") as Node3D
	if shown:
		made.scale *= scene_scale
		for p in made.find_children("*", "AnimationPlayer", true, false):
			player = p as AnimationPlayer
			break
	if view and view.art_style:
		view.art_style.apply(holder)
	add_child(holder, false, Node.INTERNAL_MODE_FRONT)
	instance = holder
	if view and view.draw_distance > 0.0:
		MDS25DView.set_draw_distance(holder, view.draw_distance)
	if hide_2d:
		_hide_2d()
	sync(0.0)

func _get_view() -> MDS25DView:
	if not _view or not is_instance_valid(_view):
		_view = MDS25DView.find(get_tree()) if is_inside_tree() else null
	return _view

## The object's size (px): its own size, radius or a default.
static func size_of(n: Node) -> Vector2:
	var s: Variant = n.get(&"size")
	if s is Vector2:
		return s
	var r: Variant = n.get(&"radius")
	if r is float or r is int:
		return Vector2.ONE * float(r) * 2.0
	return Vector2(48, 48)

## The built-in shape of [param p_kind] for [param n] (its size and colors), [param ppm] px a metre.
static func make_shape(p_kind: String, n: Node, ppm: float) -> Node3D:
	var S := MDS25DShapes
	var root := Node3D.new()
	root.name = p_kind.capitalize().replace(" ", "")
	var sz := size_of(n) / ppm
	var w := sz.x
	var h := sz.y
	var col: Variant = n.get(&"color")
	var c: Color = col if col is Color else Color(0.9, 0.8, 0.5)
	match p_kind:
		"hazard":
			if n is MDSHazard:
				return MDS25DHazards.make(n as MDSHazard, ppm)
			# Not a hazard: spikes of its size.
			var stand_in := MDSHazard.new()
			stand_in.size = size_of(n)
			var made := MDS25DHazards.make(stand_in, ppm)
			stand_in.free()
			root.free()
			return made
		"ability":
			var g: Variant = n.get(&"glow_color")
			var gc: Color = g if g is Color else Color(1.0, 0.85, 0.45)
			var spin := Node3D.new()
			spin.name = "Spin"
			root.add_child(spin)
			spin.add_child(S.mesh(S.sphere(w * 0.45, 14, 8), S.mat(gc, 0.2, gc, 2.5), Vector3.ZERO))
			var ring := TorusMesh.new()
			ring.inner_radius = w * 0.7
			ring.outer_radius = w * 0.8
			spin.add_child(S.mesh(ring, S.mat(gc.darkened(0.2), 0.3, gc, 1.0), Vector3.ZERO, Vector3(PI * 0.5, 0, 0)))
		"health":
			var red := Color(0.9, 0.2, 0.3)
			var spin := Node3D.new()
			spin.name = "Spin"
			root.add_child(spin)
			var m := S.mat(red, 0.3, red, 1.2)
			spin.add_child(S.mesh(S.sphere(w * 0.28), m, Vector3(-w * 0.2, w * 0.15, 0)))
			spin.add_child(S.mesh(S.sphere(w * 0.28), m, Vector3(w * 0.2, w * 0.15, 0)))
			spin.add_child(S.mesh(S.cylinder(0.0, w * 0.42, w * 0.6, 4), m, Vector3(0, -w * 0.12, 0), Vector3(PI, PI * 0.25, 0)))
		"coin":
			var spin := Node3D.new()
			spin.name = "Spin"
			root.add_child(spin)
			spin.add_child(S.mesh(S.cylinder(w * 0.45, w * 0.45, w * 0.12, 16), S.mat(Color(1.0, 0.8, 0.3), 0.25, Color(1.0, 0.75, 0.2), 0.8), Vector3.ZERO, Vector3(PI * 0.5, 0, 0)))
		"gem":
			var spin := Node3D.new()
			spin.name = "Spin"
			root.add_child(spin)
			spin.add_child(S.mesh(S.gem(w * 0.8, w * 1.2), S.mat(c, 0.15, c, 1.4), Vector3.ZERO))
		"bench":
			var wood := S.mat(Color(0.5, 0.36, 0.22))
			var dark := S.mat(Color(0.25, 0.2, 0.18))
			var bw := maxf(w, 1.2)
			root.add_child(S.mesh(S.box(Vector3(bw, 0.08, 0.45)), wood, Vector3(0, 0.45, 0)))
			root.add_child(S.mesh(S.box(Vector3(bw, 0.35, 0.06)), wood, Vector3(0, 0.75, -0.2)))
			for x in [-bw * 0.42, bw * 0.42]:
				root.add_child(S.mesh(S.box(Vector3(0.08, 0.45, 0.4)), dark, Vector3(x, 0.225, 0)))
		"checkpoint":
			root.add_child(S.mesh(S.cylinder(0.05, 0.07, h * 0.85), S.mat(Color(0.3, 0.28, 0.3)), Vector3(0, h * 0.425, 0)))
			var lit := Node3D.new()
			lit.name = "Moving"
			lit.position.y = h * 0.92
			root.add_child(lit)
			lit.add_child(S.mesh(S.gem(0.22, 0.35), S.mat(c, 0.2, c, 2.0), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "Light"))
		"map_station":
			var bc: Variant = n.get(&"board_color")
			var board: Color = bc if bc is Color else Color(0.72, 0.6, 0.4)
			root.add_child(S.mesh(S.box(Vector3(0.1, h * 0.6, 0.1)), S.mat(Color(0.35, 0.27, 0.2)), Vector3(0, h * 0.3, 0)))
			root.add_child(S.mesh(S.box(Vector3(w, h * 0.55, 0.08)), S.mat(board), Vector3(0, h * 0.72, 0), Vector3(-0.35, 0, 0)))
		"switch":
			root.add_child(S.mesh(S.box(Vector3(w * 0.8, h * 0.25, 0.4)), S.mat(Color(0.35, 0.33, 0.32)), Vector3(0, h * 0.125, 0)))
			var lever := Node3D.new()
			lever.name = "Moving"
			lever.position.y = h * 0.25
			root.add_child(lever)
			var oc: Variant = n.get(&"off_color")
			lever.add_child(S.mesh(S.cylinder(0.03, 0.03, h * 0.6), S.mat(Color(0.5, 0.45, 0.4)), Vector3(0, h * 0.3, 0)))
			lever.add_child(S.mesh(S.sphere(0.07), S.mat(oc if oc is Color else Color(0.85, 0.5, 0.35), 0.4), Vector3(0, h * 0.6, 0), Vector3.ZERO, Vector3.ONE, "Knob"))
		"platform":
			# One that travels, breaks or comes and goes: it can't be part of the room's own stone, which stays.
			var slab := Node3D.new()
			slab.name = "Moving"
			root.add_child(slab)
			var stone := S.mat(c, 0.85)
			stone.albedo_texture = MDS25DRoomKit.builtin_stone()
			stone.albedo_color = Color(c * 1.5, 1.0)
			stone.uv1_triplanar = true
			stone.uv1_scale = Vector3.ONE * 0.6
			var deep := 1.9
			if n is MDSCrumblingPlatform:
				var count := maxi(2, roundi(w / 0.7))             # broken through already, and lying side by side
				for i in count:
					var x := lerpf(-w * 0.5, w * 0.5, (i + 0.5) / count)
					var low := 0.07 * float((i * 7) % 3)
					slab.add_child(S.mesh(S.box(Vector3(w / count - 0.05, h + low, deep - 0.25 * float((i * 5) % 3))), stone, Vector3(x, -low * 0.5, 0), Vector3(0, 0.05 * float((i * 3) % 3 - 1), 0.0)))
			elif n is MDSTimedPlatform:
				var lit := S.mat(c, 0.3, c, 0.9)
				slab.add_child(S.mesh(S.box(Vector3(w, h, deep)), lit, Vector3.ZERO))
				for x in [-w * 0.5, w * 0.5]:                     # where it will be again
					root.add_child(S.mesh(S.box(Vector3(0.07, h * 1.5, deep)), S.mat(c.darkened(0.5), 0.5, c, 0.3), Vector3(x, 0, 0)))
			else:
				slab.add_child(S.mesh(S.box(Vector3(w, h, deep)), stone, Vector3.ZERO))
				slab.add_child(S.mesh(S.box(Vector3(w * 0.96, 0.1, deep * 0.9)), S.mat(Color(0.3, 0.24, 0.2), 0.5), Vector3(0, -h * 0.5 - 0.05, 0)))
				for x in [-w * 0.4, w * 0.4]:
					slab.add_child(S.mesh(S.cylinder(0.14, 0.14, deep + 0.1, 12), S.mat(Color(0.85, 0.65, 0.3), 0.35), Vector3(x, -h * 0.5 - 0.08, 0), Vector3(PI * 0.5, 0, 0)))
		"door":
			var frame := S.mat(Color(0.32, 0.3, 0.3))
			var dw := maxf(w, 0.8)
			var dh := maxf(h, 1.5)
			root.add_child(S.mesh(S.box(Vector3(0.15, dh, 0.4)), frame, Vector3(-dw * 0.5, dh * 0.5, -0.3)))
			root.add_child(S.mesh(S.box(Vector3(0.15, dh, 0.4)), frame, Vector3(dw * 0.5, dh * 0.5, -0.3)))
			root.add_child(S.mesh(S.box(Vector3(dw + 0.15, 0.15, 0.4)), frame, Vector3(0, dh, -0.3)))
			var panel := Node3D.new()
			panel.name = "Moving"
			panel.position = Vector3(-dw * 0.5, 0, -0.3)
			root.add_child(panel)
			panel.add_child(S.mesh(S.box(Vector3(dw, dh, 0.08)), S.mat(Color(0.42, 0.3, 0.2)), Vector3(dw * 0.5, dh * 0.5, 0)))
		"bars", "barrier":
			var bars := Node3D.new()
			bars.name = "Moving"
			root.add_child(bars)
			var mc: Variant = n.get(&"color") if p_kind == "bars" else n.get(&"bar_color")
			var metal := S.mat(mc if mc is Color else Color(0.35, 0.3, 0.32), 0.5)
			var count := maxi(2, int(w / 0.12))
			for i in count:
				var x := lerpf(-w * 0.5, w * 0.5, (i + 0.5) / count)
				bars.add_child(S.mesh(S.cylinder(0.035, 0.035, h, 6), metal, Vector3(x, 0, 0)))
			bars.add_child(S.mesh(S.box(Vector3(w, 0.1, 0.12)), metal, Vector3(0, h * 0.5 - 0.05, 0)))
			bars.add_child(S.mesh(S.box(Vector3(w, 0.1, 0.12)), metal, Vector3(0, -h * 0.5 + 0.05, 0)))
		"breakable":
			var stone := S.mat(c)
			var cracks := S.mat(c.darkened(0.45))
			root.add_child(S.mesh(S.box(Vector3(w, h, 1.0)), stone, Vector3(0, 0, 0)))
			for i in 3:
				root.add_child(S.mesh(S.box(Vector3(w * 0.06, h * 0.5, 0.02)), cracks, Vector3(lerpf(-w * 0.3, w * 0.3, i * 0.5), 0, 0.51), Vector3(0, 0, 0.5 - i * 0.5)))
		"npc":
			var f := MDS25DFigure.new()
			f.height = h
			var bcol: Variant = n.get(&"body_color")
			f.color = bcol if bcol is Color else Color(0.55, 0.62, 0.78)
			f.limb_color = f.color.darkened(0.4)
			f.name = "Moving"
			f._build()
			root.add_child(f)
		"tablet":
			root.add_child(S.mesh(S.box(Vector3(maxf(w, 0.6), maxf(h, 0.8), 0.18)), S.mat(Color(0.5, 0.5, 0.48), 0.95), Vector3(0, maxf(h, 0.8) * 0.5, 0), Vector3(-0.08, 0, 0)))
			root.add_child(S.mesh(S.box(Vector3(maxf(w, 0.6) * 0.7, 0.03, 0.02)), S.mat(Color(0.5, 0.8, 1.0), 0.3, Color(0.5, 0.8, 1.0), 1.5), Vector3(0, maxf(h, 0.8) * 0.6, 0.1)))
		"swing":
			var metal := S.mat(c, 0.45)
			var sk: Variant = n.get(&"kind")
			if not sk is int or sk == MDSSwingPoint.Kind.BAR:
				var bw := _num(n, &"width", 56.0) / ppm
				root.add_child(S.mesh(S.cylinder(0.035, 0.035, bw, 8), metal, Vector3.ZERO, Vector3(0, 0, PI * 0.5)))
				for x in [-bw * 0.5, bw * 0.5]:
					root.add_child(S.mesh(S.box(Vector3(0.08, 0.08, 0.5)), S.mat(c.darkened(0.4)), Vector3(x, 0, -0.25)))
			else:
				root.add_child(S.mesh(S.sphere(0.07), S.mat(c.darkened(0.4)), Vector3.ZERO))
				var rope := Node3D.new()
				rope.name = "Moving"
				root.add_child(rope)
				var rl := _num(n, &"length", 140.0) / ppm
				rope.add_child(S.mesh(S.cylinder(0.025, 0.025, rl, 6), S.mat(Color(0.6, 0.5, 0.35)), Vector3(0, -rl * 0.5, 0), Vector3.ZERO, Vector3.ONE, "Rope"))
		"run_wall":
			# A carved stone panel on the back wall, worn where feet have run.
			var stone := S.mat(c)
			root.add_child(S.mesh(S.box(Vector3(w, h, 0.12)), stone, Vector3(0, 0, -0.75)))
			var worn := S.mat(c.darkened(0.35))
			var x := -w * 0.5 + 0.3
			var k := 0
			while x < w * 0.5 - 0.15:
				root.add_child(S.mesh(S.box(Vector3(0.16, 0.08, 0.02)), worn, Vector3(x, 0.09 if k % 2 == 0 else -0.09, -0.68)))
				x += 0.55
				k += 1
		"current":
			# Running water, from where it comes in to where it goes out.
			var ground := n as MDSRisingGround
			var flow: Vector2 = n.get(&"flow") if n.get(&"flow") is Vector2 else Vector2(0, -300)
			var way := flow.normalized().abs()
			var full: Vector2 = ground.get_effect_rect().size * Vector2(0.72, 1.0) / ppm if ground else sz
			var length := full.dot(way)
			var run := Node3D.new()
			run.name = "Moving"
			run.add_child(MDS25DWater.stream(full.dot(Vector2(way.y, way.x)), length, flow.length() / ppm, Color(c, maxf(c.a, 0.4))))
			run.rotation.z = Vector2(flow.x, -flow.y).angle() - PI * 0.5
			if not ground:
				run.position = Vector3(-flow.x, flow.y, 0.0).normalized() * length * 0.5
			run.scale.y = 0.001
			root.add_child(run)
		"wind":
			root.add_child(_wind_stream(sz, n.get(&"flow") if n.get(&"flow") is Vector2 else Vector2(0, -300), ppm, c))
		"rising_ground" when _num(n, &"thickness", 0.0) > 0.0:
			var thick := _num(n, &"thickness", 16.0) / ppm
			var raft := Node3D.new()
			raft.name = "Moving"
			root.add_child(raft)
			raft.add_child(S.mesh(S.box(Vector3(_num(n, &"width", 256.0) / ppm, thick, 2.2)), S.mat(c, 0.8), Vector3(0, -thick * 0.5, 0)))
		"rising_ground":
			# A block one metre high, stretched to where the surface is.
			var bed := Node3D.new()
			bed.name = "Moving"
			root.add_child(bed)
			bed.add_child(S.mesh(S.box(Vector3(_num(n, &"width", 256.0) / ppm, 1.0, 2.4)), S.mat(c, 0.95), Vector3(0, 0.5, 0)))
		"blade":
			var spin := Node3D.new()
			spin.name = "Moving"
			root.add_child(spin)
			var gold := S.mat(c, 0.25, c, 1.2)
			var r := w * 0.5
			for k in 3:
				var a := TAU * k / 3.0
				spin.add_child(S.mesh(S.box(Vector3(r * 1.1, r * 0.28, 0.03)), gold, Vector3(cos(a), sin(a), 0) * r * 0.55, Vector3(0, 0, a + 0.4)))
			var ring := TorusMesh.new()
			ring.inner_radius = r * 0.25
			ring.outer_radius = r * 0.4
			spin.add_child(S.mesh(ring, S.mat(c.darkened(0.3), 0.3), Vector3.ZERO, Vector3(PI * 0.5, 0, 0)))
		"shadow":
			var f := MDS25DFigure.new()
			var sz2: Variant = n.get(&"size")
			f.height = (sz2 as Vector2).y / ppm if sz2 is Vector2 else h
			f.color = Color(0.4, 0.3, 0.75)
			f.limb_color = Color(0.25, 0.16, 0.5)
			f.name = "Moving"
			f._build()
			for mi in f.meshes():
				var m := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color.a = 0.55
				m.emission_enabled = true
				m.emission = Color(0.45, 0.3, 1.0)
				m.emission_energy_multiplier = 0.6
				mi.material_override = m
			root.add_child(f)
		_:
			root.add_child(S.mesh(S.box(Vector3(w, h, 0.5)), S.mat(c), Vector3(0, h * 0.5, 0)))
	return root

## A stream of air [param sz] m across: lines running its way on cards one behind the other.
static func _wind_stream(sz: Vector2, flow: Vector2, ppm: float, c: Color) -> Node3D:
	var run := Node3D.new()
	run.name = "Moving"
	var way := flow.normalized().abs()
	var length := sz.dot(way)
	var across := sz.dot(Vector2(way.y, way.x))
	for i in 3:
		var q := QuadMesh.new()
		q.size = Vector2(length * 1.08, across)
		var m := ShaderMaterial.new()
		m.shader = MDS25DAir.LINES
		m.set_shader_parameter(&"tint", c.lightened(0.55))
		m.set_shader_parameter(&"lines", clampf(across * 3.4, 4.0, 14.0))
		m.set_shader_parameter(&"speed", clampf(flow.length() / ppm / maxf(length, 1.0), 0.15, 2.0))
		m.set_shader_parameter(&"power", [1.0, 0.6, 0.45][i])
		m.set_shader_parameter(&"seed", length + i * 5.3)
		m.set_shader_parameter(&"by_wind", 0.0)
		var card := _card(q, m)
		card.position.z = [0.5, -0.7, -1.6][i]
		run.add_child(card)
	run.rotation.z = Vector2(flow.x, -flow.y).angle()
	return run

static func _card(q: Mesh, m: Material) -> MeshInstance3D:
	var card := MeshInstance3D.new()
	card.mesh = q
	card.material_override = m
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return card

## Where the shape stands in the 2D world: the object's feet for things on the ground, its middle
## for things that float or are centred (pickups, bars, barriers, breakables).
static func anchor_of(p_kind: String, n: Node2D, ppm: float) -> Vector2:
	if p_kind in ["ability", "health", "coin", "gem", "bars", "breakable", "swing", "run_wall", "blade", "hazard"]:
		return n.global_position
	if p_kind == "shadow":
		# Its feet.
		var sz2: Variant = n.get(&"size")
		return n.global_position + Vector2(0, (sz2 as Vector2).y * 0.5 if sz2 is Vector2 else 30.0)
	if p_kind == "barrier":
		for c in n.get_children():
			if c is CollisionShape2D and c.shape:
				return (c as Node2D).global_position + (c.shape as Shape2D).get_rect().get_center()
		return n.global_position
	if p_kind in ["bench", "checkpoint", "map_station", "switch", "npc", "tablet"]:
		# Most stand with their origin at the middle of their size: put the shape on their feet.
		var sz := size_of(n)
		if p_kind in ["bench"]:
			return n.global_position
		return n.global_position + Vector2(0, sz.y * 0.5)
	return n.global_position

func _on_pre_draw() -> void:
	if not Engine.is_editor_hint():
		sync()

## Puts the 3D on the object now, in its state.
func sync(delta := -1.0) -> void:
	if not part.is_empty():
		_sync_parts()
		return
	if not instance or not _object or not is_instance_valid(_object):
		return
	var dt := delta if delta >= 0.0 else get_process_delta_time()
	_time += dt
	var view := _get_view()
	var ppm := view.pixels_per_metre if view else MDS25DSpace.DEFAULT_PPM
	var at := anchor_of(_kind, _object, ppm)
	var plane := MDSPlane.of(_object)
	var deep := depth + (plane.depth if plane else 0.0) + MDSInDepth.depth_of(_object) / ppm
	var where := view.to_world(at, deep) if view else MDS25DSpace.to_3d(at, ppm, deep)
	var b := view.basis_at(at.x) if view else Basis.IDENTITY
	instance.transform = Transform3D(b * Basis(Vector3.RIGHT, MDSInDepth.lean_of(_object)) * Basis(Vector3.UP, MDSInDepth.turn_of(_object)), where)
	instance.visible = _object.is_visible_in_tree()
	_go_deep(view, dt)
	var spin := instance.get_child(0).get_node_or_null(^"Spin") as Node3D if instance.get_child_count() > 0 else null
	if spin:
		spin.rotation.y = _time * 2.0
		spin.position.y = sin(_time * 2.5) * 0.06
	if player:
		_show_clip()
	if player and _kind == "npc":
		_turn(dt)
	if _kind == "platform" and moving and _object is MDSPlatform:
		var q := _object as MDSPlatform
		moving.visible = q.is_there() and _object.modulate.a > 0.9
		moving.position = Vector3(q.shake.x, -q.shake.y, 0.0) / ppm
	elif moving and (not player or clip_for("Open").is_empty()):
		_show_state(ppm, dt)

## The animation of its scene that shows [param state] ("Idle", "Open", "Ring", "Talk"...), "" when it has none.
func clip_for(state: String) -> String:
	if not player:
		return ""
	if not _clips.has(state):
		_clips[state] = ""
		for n in player.get_animation_list():
			if n.trim_suffix("-loop").trim_suffix("_loop").to_lower() == state.to_lower():
				_clips[state] = n
				break
	return _clips[state]

## Whether the way it bars is open, or the switch on (1), or not (0); -1: it is neither.
func _state_now() -> int:
	match _kind:
		"switch":
			return int(_object.get(&"is_on") == true)
		"bars":
			return int(_object.get(&"is_closed") != true)
		"barrier":
			return int(_object.get(&"is_open") == true)
	if _object is MDSShortcutDoor:
		return int((_object as MDSShortcutDoor).is_open())
	return -1

func _show_clip() -> void:
	var on := _state_now()
	if on >= 0 and on != _was_on:
		var first := _was_on < 0
		_was_on = on
		var open := clip_for("Open")
		if _kind == "switch":
			var ring := clip_for("Ring") if not clip_for("Ring").is_empty() else clip_for("On")
			if on == 1 and not first and not ring.is_empty():
				_once = ring
				player.play(ring)
		elif on == 1 and not open.is_empty():
			_once = open
			player.play(open)
			if first:
				player.seek(player.get_animation(open).length, true)
		elif on == 0:
			_once = clip_for("Shut") if not first else ""
			if not _once.is_empty():
				player.play(_once)
	if not _once.is_empty():
		# An open way stays as its clip left it.
		if on == 1 and _once == clip_for("Open") or player.is_playing() and player.current_animation == _once:
			return
		_once = ""
	var want := clip_for("Talk") if _object.get(&"talking") == true else ""
	if want.is_empty():
		want = clip_for("Idle")
	if not want.is_empty() and player.current_animation != want:
		if player.get_animation(want).loop_mode == Animation.LOOP_NONE:
			player.get_animation(want).loop_mode = Animation.LOOP_LINEAR
		player.play(want, 0.25)

## Turns a character of its own to the side its NPC faces.
func _turn(dt: float) -> void:
	var face: Variant = _object.get(&"facing")
	var to := deg_to_rad(90.0 - toward_camera) * (-1.0 if face is int and face < 0 else 1.0)
	_yaw = to if _yaw == INF else lerp_angle(_yaw, to, clampf(dt * 7.0, 0.0, 1.0))
	(instance.get_child(0) as Node3D).rotation.y = _yaw

## Puts the parts of the room's 3D scene named [member part] as the object is now.
func _sync_parts() -> void:
	if not is_instance_valid(_object):
		return
	var view := _get_view()
	if not view:
		return
	if _parts.is_empty() or not is_instance_valid(_parts[0][0]):
		_parts.clear()
		for id: String in view.rooms:
			var room: Variant = view._room_nodes.get(id)
			if is_instance_valid(room) and (room as Node).is_ancestor_of(_object):
				var built := view.rooms[id] as Node3D
				for n in built.find_children(part, "Node3D", true, false):
					var p := n as Node3D
					_parts.append([p, p.position, p.rotation, p.scale, built, built.global_transform.affine_inverse() * p.global_transform])
	if _object is MDSPlane:
		_fade_plane(_object as MDSPlane)
		return
	var deep := MDSInDepth.depth_of(_object) / view.pixels_per_metre
	var lean := MDSInDepth.lean_of(_object)
	var turned := MDSInDepth.turn_of(_object)
	if view.mapping.has_bends() and not _object is MDSRisingGround:
		_sync_bent(view.mapping, deep, lean)
		_go_deep(view, get_process_delta_time())
		return
	var ground := _object as MDSRisingGround
	if ground and ground.thickness > 0.0:
		for q: Array in _parts:
			(q[0] as Node3D).position = q[1] + Vector3(0.0, (ground.height - ground.get_effect_rect().size.y) / view.pixels_per_metre, 0.0)
		return
	var up := ground.height / maxf(ground.get_effect_rect().size.y, 1.0) if ground else 1.0
	var at := _in_room(_object)
	var off := (at.origin - _placed) / view.pixels_per_metre
	var angle := at.get_rotation()
	for q: Array in _parts:
		var p := q[0] as Node3D
		p.visible = _object.is_visible_in_tree() and up > 0.002
		if ground:
			p.scale = Vector3(q[3].x, q[3].y * maxf(up, 0.002), q[3].z)
		else:
			p.position = q[1] + Vector3(off.x, -off.y, deep)
			p.rotation = q[2] + Vector3(0, 0, _placed_angle - angle)
			if not is_zero_approx(lean):
				p.basis = Basis(Vector3.RIGHT, lean) * p.basis
			if not is_zero_approx(turned):
				p.basis = Basis(Vector3.UP, turned) * p.basis
	_go_deep(view, get_process_delta_time())

## Where the play plane bends, the parts go along the bend and turn with it.
func _sync_bent(map: MDS25DMapping, deep := 0.0, lean := 0.0) -> void:
	var at := _in_room(_object)
	var by := at.origin - _placed
	var from := map.place_at(_object.global_position - by)
	var go := map.place_at(_object.global_position, deep) * from.affine_inverse()
	var tip := Basis(map.basis_at(_object.global_position.x).x.normalized(), lean)
	for q: Array in _parts:
		var p := q[0] as Node3D
		p.visible = _object.is_visible_in_tree()
		p.global_transform = go * (q[4] as Node3D).global_transform * (q[5] as Transform3D)
		p.rotate_object_local(Vector3.BACK, _placed_angle - at.get_rotation())
		if not is_zero_approx(lean):
			p.global_basis = tip * p.global_basis
		if not is_zero_approx(MDSInDepth.turn_of(_object)):
			p.global_basis = Basis(Vector3.UP, MDSInDepth.turn_of(_object)) * p.global_basis

## What goes with moving out of the play plane ([MDSInDepth]): its shadow on the floor under it, and that
## it is see-through while it hangs in front of the player.
func _go_deep(view: MDS25DView, dt: float) -> void:
	if not view or not _object.is_inside_tree() or not MDSInDepth.moves(_object):
		return
	var deep := MDSInDepth.depth_of(_object) / view.pixels_per_metre
	if floor_shadow > 0.0:
		_cast_shadow(view, deep)
	var shown: Array = [instance] if part.is_empty() else _parts.map(func(q: Array) -> Node3D: return q[0])
	if covering_alpha >= 1.0 or shown.is_empty() or not is_instance_valid(shown[0]):
		return
	var to := covering_alpha if _is_covering(view, shown[0] as Node3D, deep) else 1.0
	if is_equal_approx(_covers, to):
		return
	_covers = move_toward(_covers, to, dt * 5.0)
	for n: Node3D in shown:
		for g: GeometryInstance3D in _drawn(n):
			g.transparency = 1.0 - _covers

static func _drawn(n: Node3D) -> Array:
	var all: Array = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D:
		all.append(n)
	return all

## Whether [param shown], [param deep] m in front of the play plane, hides the player from the camera. What
## they ride on doesn't: they are on top of it.
func _is_covering(view: MDS25DView, shown: Node3D, deep: float) -> bool:
	var who := view.get_player()
	var cam := view.camera
	if not who or not cam or not cam.is_inside_tree() or deep - _player_deep(view, who) < 0.4:
		return false
	if MDSInDepth.rides_on(who, _object):
		return false
	if _box.size == Vector3.ZERO:
		_box = MDS25DModel._aabb(shown)
		if shown is VisualInstance3D:
			_box = (shown as VisualInstance3D).get_aabb() if _box.size == Vector3.ZERO else _box.merge((shown as VisualInstance3D).get_aabb())
	var its := Rect2()
	for i in 8:
		var at := shown.global_transform * _box.get_endpoint(i)
		if cam.is_position_behind(at):
			return true
		var on := cam.unproject_position(at)
		its = Rect2(on, Vector2.ZERO) if i == 0 else its.expand(on)
	var body := MDSRisingGround.body_rect(who)
	var there := _player_deep(view, who)
	var theirs := Rect2(cam.unproject_position(view.to_world(body.position, there)), Vector2.ZERO).expand(cam.unproject_position(view.to_world(body.end, there)))
	return its.intersects(theirs)

## How deep the player is (m): their plane of the room, and what carries them out of it.
static func _player_deep(view: MDS25DView, who: Node2D) -> float:
	var out := MDSInDepth.depth_of(who) / view.pixels_per_metre
	var p := who as MDSPlayer
	if p:
		var room: Node = p.game.room_node if p.game and is_instance_valid(p.game.room_node) else p.get_parent()
		out += MDSPlane.depth_of(room, MDSPlane.current(p.gameplay))
	return out

## A soft round shadow on the floor under it. Out past the floor's edge it waits there, small and faint.
func _cast_shadow(view: MDS25DView, deep: float) -> void:
	var now := Engine.get_physics_frames()
	if _floor_at < 0 or now - _floor_at >= 20:
		_floor_at = now
		var q := PhysicsRayQueryParameters2D.create(_object.global_position, _object.global_position + Vector2(0, 4000), MDSGameplaySetup.bit("world"))
		# Past itself, and all that moves with it.
		var whole := MDSInDepth.whole_of(_object)
		var skip: Array[RID] = []
		for n: Node in [whole] + whole.find_children("*", "CollisionObject2D", true, false):
			if n is CollisionObject2D:
				skip.append((n as CollisionObject2D).get_rid())
		q.exclude = skip
		var hit := _object.get_world_2d().direct_space_state.intersect_ray(q)
		_floor_y = (hit.position as Vector2).y if not hit.is_empty() else INF
	if not _shadow:
		_shadow = MeshInstance3D.new()
		_shadow.name = "FloorShadow"
		_shadow.mesh = QuadMesh.new()
		(_shadow.mesh as QuadMesh).orientation = PlaneMesh.FACE_Y
		_shadow.material_override = shadow_material()
		_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_shadow, false, Node.INTERNAL_MODE_FRONT)
	_shadow.visible = _floor_y != INF and _object.is_visible_in_tree()
	if not _shadow.visible:
		return
	var r := minf(floor_shadow * 0.5, (floor_edges.y - floor_edges.x) * 0.5)
	var on := clampf(deep, floor_edges.x + r, floor_edges.y - r)
	var near := clampf(1.0 - absf(deep - on) / maxf(floor_shadow * 1.5, 2.0), 0.0, 1.0)
	var at := Vector2(_object.global_position.x, _floor_y)
	var wide := floor_shadow * lerpf(0.45, 1.0, near)
	_shadow.global_transform = Transform3D(view.basis_at(at.x) * Basis.from_scale(Vector3(wide, 1.0, wide)), view.to_world(at, on) + Vector3(0.0, 0.05, 0.0))
	_shadow.transparency = 1.0 - lerpf(0.25, 1.0, near)

static var _shadow_mat: StandardMaterial3D

## Black, and gone toward the edge.
static func shadow_material() -> StandardMaterial3D:
	if not _shadow_mat:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.78))
		g.add_point(0.45, Color(0, 0, 0, 0.6))
		g.set_color(g.get_point_count() - 1, Color(0, 0, 0, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 128
		t.height = 128
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_texture = t
		_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shadow_mat.disable_receive_shadows = true
	return _shadow_mat

## Shows the parts of [param plane] whole, or see-through while the player is behind them.
func _fade_plane(plane: MDSPlane) -> void:
	var kit := MDSGameplay.find_from(plane)
	var to := 1.0 if plane.plane >= MDSPlane.current(kit) else away_alpha
	if is_equal_approx(_shown, to):
		return
	_shown = move_toward(_shown, to, get_process_delta_time() * 4.0) if _shown >= 0.0 else to
	for q: Array in _parts:
		for g: GeometryInstance3D in _drawn(q[0] as Node3D):
			g.transparency = 1.0 - _shown
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _shown > 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _show_state(ppm: float, dt: float) -> void:
	match _kind:
		"hazard":
			MDS25DHazards.show_state(moving.get_parent() as Node3D, _object as MDSHazard, _time, dt, ppm)
		"bars":
			# Down (shut) to up (open): the arena door's own look, 0 open .. 1 shut.
			var d: Variant = _object.get(&"_down")
			var shut: float = float(d) if d is float else (1.0 if _object.get(&"is_closed") else 0.0)
			var sz := size_of(_object) / ppm
			if sz.x <= sz.y:
				moving.position.y = (1.0 - shut) * sz.y
			else:
				# Wider than tall, it lies in a floor or a ceiling: it slides aside, or each half to its
				# own side when the scene has an Other half.
				var other := moving.get_parent().get_node_or_null(^"Other") as Node3D
				moving.position.x = -(1.0 - shut) * sz.x * (0.5 if other else 1.0)
				if other:
					other.position.x = (1.0 - shut) * sz.x * 0.5
		"barrier":
			var open: bool = bool(_object.get(&"is_open"))
			var target := size_of_barrier(_object) / ppm if open else 0.0
			moving.position.y = lerpf(moving.position.y, target, clampf(dt * 4.0, 0.0, 1.0))
		"switch":
			var on := bool(_object.get(&"is_on"))
			moving.rotation.z = lerp_angle(moving.rotation.z, -0.6 if on else 0.6, clampf(dt * 10.0, 0.0, 1.0))
			var knob := moving.get_node_or_null(^"Knob") as MeshInstance3D
			var col: Variant = _object.get(&"on_color" if on else &"off_color")
			if knob and col is Color and knob.material_override is StandardMaterial3D:
				(knob.material_override as StandardMaterial3D).albedo_color = col
		"door":
			# Opens a little when the player is near (the gate's prompt shows then).
			var near := false
			var game := MDSWorldGame.instance
			if game and game.player:
				near = game.player.global_position.distance_to(_object.global_position) < 96.0
			moving.rotation.y = lerp_angle(moving.rotation.y, -1.1 if near else 0.0, clampf(dt * 6.0, 0.0, 1.0))
		"checkpoint":
			moving.rotation.y = _time
		"swing":
			# A held rope points at the hands.
			var held: bool = _object.get(&"_held") == true
			var target := 0.0
			var game := MDSWorldGame.instance
			if held and game and game.player is MDSPlayer:
				var sw := (game.player as MDSPlayer).machine.current as MDSPlayerSwingState
				if sw and sw.point == _object:
					target = sw.angle
			moving.rotation.z = target if held else lerp_angle(moving.rotation.z, 0.0, clampf(dt * 3.0, 0.0, 1.0))
			var rope := moving.get_node_or_null(^"Rope") as Node3D
			if rope and held and game and game.player is MDSPlayer:
				var sw2 := (game.player as MDSPlayer).machine.current as MDSPlayerSwingState
				if sw2 and sw2.point == _object:
					var rl := maxf((sw2.radius - (game.player as MDSPlayer).body_size.y * 0.5 - 2.0) / ppm, 0.05)
					rope.scale.y = rl / maxf(_num(_object, &"length", 140.0) / ppm, 0.05)
					rope.position.y = -rl * 0.5
			elif rope:
				rope.scale.y = 1.0
				rope.position.y = -_num(_object, &"length", 140.0) / ppm * 0.5
		"current":
			var ground := _object as MDSRisingGround
			if ground:
				moving.scale.y = clampf((ground.height - ground.thickness) / maxf(ground.get_effect_rect().size.y, 1.0), 0.001, 1.0)
			elif _object is MDSGeyser:
				moving.scale.y = maxf((_object as MDSGeyser).grown, 0.001)
			else:
				moving.scale.y = maxf(move_toward(moving.scale.y, 1.0 if bool(_object.get(&"running")) else 0.0, dt * 2.2), 0.001)
			moving.visible = moving.scale.y > 0.01
		"wind":
			var on := move_toward(float(moving.get_meta(&"shown", 0.0)), 1.0 if bool(_object.get(&"running")) else 0.0, dt * 1.2)
			moving.set_meta(&"shown", on)
			moving.visible = on > 0.0
			for card in moving.get_children():
				((card as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"shown", on)
		"rising_ground":
			var up := _num(_object, &"height", 0.0) / ppm
			moving.visible = up > 0.01
			if _num(_object, &"thickness", 0.0) > 0.0:
				moving.position.y = up
			else:
				moving.scale.y = maxf(up, 0.01)
		"blade":
			moving.rotation.z = _time * 22.0
		"shadow":
			var f := moving as MDS25DFigure
			if f:
				f.rotation.y = PI * 0.5 if _num(_object, &"facing", 1.0) > 0.0 else -PI * 0.5
				var st: Variant = _object.get(&"state")
				f.pose(StringName(st) if st is String or st is StringName else &"Idle", Vector2.ZERO, 0.0)
		"npc":
			var f := moving as MDS25DFigure
			var face: Variant = _object.get(&"facing")
			if f:
				f.rotation.y = PI * 0.5 if (face is int and face > 0) else -PI * 0.5
				f.pose(&"Idle", Vector2.ZERO, dt)

## A number property of the object, or [param fallback] where it has none.
static func _num(n: Object, prop: StringName, fallback: float) -> float:
	var v: Variant = n.get(prop) if n else null
	return float(v) if v is float or v is int else fallback

## The height a barrier lifts by (px).
static func size_of_barrier(n: Node) -> float:
	var lift: Variant = n.get(&"lift")
	if lift is float and lift > 0.0:
		return lift
	for c in n.get_children():
		if c is CollisionShape2D and c.shape:
			return (c.shape as Shape2D).get_rect().size.y
	return 96.0

func _hide_2d() -> void:
	_object.self_modulate.a = 0.0
	_hidden.append([_object, true])
	_hide_drawn()
	# A bench makes what it draws in its own _ready, after this one.
	if _object is MDSBench and not _object.is_node_ready():
		_object.ready.connect(_hide_drawn, CONNECT_ONE_SHOT)

func _hide_drawn() -> void:
	for c in _object.get_children(_object is MDSBench):
		if c is Sprite2D or c is AnimatedSprite2D or c is Polygon2D or c is MDSCharacterSprite:
			var ci := c as CanvasItem
			if ci.visible:
				ci.visible = false
				_hidden.append([ci, false])

func _show_2d() -> void:
	for h in _hidden:
		if is_instance_valid(h[0]):
			if h[1]:
				(h[0] as CanvasItem).self_modulate.a = 1.0
			else:
				(h[0] as CanvasItem).visible = true
	_hidden.clear()
