@tool
class_name MDSRoomObjects
extends RefCounted
## The things in a room scene that are not its terrain or scenery: save points, shops,
## characters, enemies, props, mechanisms. The freeform tools keep rock and scenery clear of
## them, the room checks stand them on the ground, and the dressing tools fit and separate
## them. No editor dependencies.
##
## Designers can steer it with groups or metadata:
## - [code]mds_protected[/code] (group or metadata): an area nothing may grow into. A
##   [ReferenceRect] or [Control] protects its rectangle; any other node its visuals or its
##   collision shapes.
## - [code]mds_stands[/code] (group, or metadata true/false): the node stands on the floor (or,
##   with false, doesn't, though its group says so).
## - [code]mds_scenery[/code] (group or metadata): the node is scenery, not an object.

const STAND_GROUPS: PackedStringArray = ["save_point", "savepoint", "save", "checkpoint", "bench", "shop", "merchant", "vendor", "trader", "npc", "player_spawn", "mds_stands"]
const BIG_GROUPS: PackedStringArray = ["boss", "bosses", "mini_boss"]
## Item groups of the Room view (shapes, stamps, free tiles and pictures), and other containers
## of scenery.
const SCENERY_NAMES: PackedStringArray = ["FreeformBack", "StampsBack", "AnimatedBack", "Freeform", "StampsFront", "FreeformFront", "StampsForeground", "AnimatedForeground", "Tiles", "Pictures", "MapBounds", "Gates", "MDSItems"]
## Footprint of an object with nothing visible (a spawn marker, an empty Node2D): above its
## origin, as if it stood there.
const DEFAULT_SIZE := Vector2(64, 96)

## Whether [param node] is terrain or scenery (never an object): tile layers, freeform shapes
## and stamps, cameras, gates, parallax, audio...
static func is_scenery(node: Node) -> bool:
	if MDSLegacy.in_group(node, &"mds_scenery") or MDSLegacy.has_meta_key(node, &"mds_scenery") or MDSLegacy.has_meta_key(node, &"mds_blockout"):
		return true
	if node is TileMapLayer or node.is_class("TileMap") or node is MDSFreeform or MDSRoomPainter.is_stamp(node) or node is MDSDrawing or node is MDSGate:
		return true
	if node is Camera2D or node is CanvasLayer or node is Parallax2D or node is ParallaxBackground or node is CanvasModulate:
		return true
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is Timer or node is AnimationPlayer or node is Light2D or node is LightOccluder2D:
		return true
	var script := node.get_script() as Script
	if String(node.name) in SCENERY_NAMES or node.name == &"RoomInstance":
		return true
	if script and (script.get_global_name() in [&"MDSRoomCamera", &"MDSDepth25D", &"MDSBackdropView"] or script.resource_path.ends_with("RoomInstance.gd")):
		return true
	if node is StaticBody2D and not _has_visual(node):
		return true # an invisible wall or the terrain's body
	# Backdrops: named so, or big plain art drawn behind the room (props behind the player are
	# small).
	for word in ["background", "backdrop", "parallax", "sky"]:
		if String(node.name).to_lower().contains(word):
			return true
	if (node is Polygon2D or node is Sprite2D) and (node as CanvasItem).z_index < 0 and script == null \
			and node.scene_file_path.is_empty() and node.get_groups().filter(func(g: StringName) -> bool: return not String(g).begins_with("_")).is_empty():
		var size := visual_rect(node, node).size
		if size.x >= 512.0 and size.y >= 512.0:
			return true
	return false

static func _has_visual(node: Node) -> bool:
	for c in node.get_children():
		if c is Sprite2D or c is AnimatedSprite2D or c is Polygon2D or c is MeshInstance2D:
			return true
	return false

## The objects of a room: Node2Ds under [param root] that are not scenery and have something
## to show or collide with, or a group, script or metadata that makes them one. A node that
## counts is taken whole (its children belong to it).
static func objects(root: Node) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for c in root.get_children():
		_collect(c, out)
	return out

static func _collect(node: Node, out: Array[Node2D]) -> void:
	if is_scenery(node):
		return
	if node is Node2D and _is_object(node):
		out.append(node)
		return
	for c in node.get_children():
		_collect(c, out)

static func _is_object(node: Node2D) -> bool:
	if not node.scene_file_path.is_empty() or node.get_script() != null:
		return true
	if is_protected(node) or stands(node):
		return true
	if not node.get_groups().filter(func(g: StringName) -> bool: return not String(g).begins_with("_")).is_empty():
		return true
	return node is Sprite2D or node is AnimatedSprite2D or node is Polygon2D or node is CollisionObject2D or node is Path2D or node is GPUParticles2D or node is CPUParticles2D

static func is_protected(node: Node) -> bool:
	return MDSLegacy.in_group(node, &"mds_protected") or bool(MDSLegacy.get_meta_key(node, &"mds_protected", false))

## Whether [param node] stands on the floor (save points, shops, NPCs, spawn points...).
static func stands(node: Node) -> bool:
	if MDSLegacy.has_meta_key(node, &"mds_stands"):
		return bool(MDSLegacy.get_meta_key(node, &"mds_stands"))
	for g in STAND_GROUPS:
		if MDSLegacy.in_group(node, g):
			return true
	var n := String(node.name).to_lower()
	return n.contains("savepoint") or n.contains("bench") or n.contains("checkpoint") or n.contains("shop")

static func is_big(node: Node) -> bool:
	for g in BIG_GROUPS:
		if node.is_in_group(g):
			return true
	return false

## [param node]'s transform relative to [param root] (scenes may be outside the tree).
static func local_transform(node: Node, root: Node) -> Transform2D:
	var xform := Transform2D.IDENTITY
	var n := node
	while n and n != root:
		if n is Node2D:
			xform = (n as Node2D).transform * xform
		elif n is Control:
			xform = Transform2D(0.0, (n as Control).position) * xform
		n = n.get_parent()
	return xform

## The area [param node] covers, relative to [param root]: its sprites, polygons, controls and
## (for non-static bodies and areas) collision shapes, with its children. Without any, a
## [constant DEFAULT_SIZE] box standing on its origin. With [param trim], sprites count only
## their visible pixels (not the transparent margin around the art).
static func visual_rect(node: Node, root: Node, trim := false) -> Rect2:
	var acc := [Rect2(), false, trim] # bounds, found anything, trim
	_visual(node, root, acc)
	if acc[1]:
		return acc[0]
	var p := local_transform(node, root).origin
	return Rect2(p - Vector2(DEFAULT_SIZE.x / 2.0, DEFAULT_SIZE.y), DEFAULT_SIZE)

static func _add(rect: Rect2, acc: Array) -> void:
	if not rect.has_area():
		return
	acc[0] = rect if not acc[1] else (acc[0] as Rect2).merge(rect)
	acc[1] = true

static func _visual(node: Node, root: Node, acc: Array) -> void:
	if node != root and node is CanvasItem and not (node as CanvasItem).visible and not node is CollisionObject2D:
		return
	var xform := local_transform(node, root)
	if node is Sprite2D:
		_add(xform * (_trimmed_rect(node) if acc[2] else (node as Sprite2D).get_rect()), acc)
	elif node is AnimatedSprite2D:
		var a := node as AnimatedSprite2D
		if a.sprite_frames and a.sprite_frames.has_animation(a.animation) and a.sprite_frames.get_frame_count(a.animation) > 0:
			var tex := a.sprite_frames.get_frame_texture(a.animation, clampi(a.frame, 0, a.sprite_frames.get_frame_count(a.animation) - 1))
			if tex:
				var size := tex.get_size()
				var pos := a.offset - (size / 2.0 if a.centered else Vector2.ZERO)
				_add(xform * Rect2(pos, size), acc)
	elif node is MDSAnimatedProp and (node as MDSAnimatedProp).is_usable():
		_add(xform * (node as MDSAnimatedProp).get_rect(), acc)
	elif node is Polygon2D and (node as Polygon2D).polygon.size() >= 3:
		_add(xform * MDSGeometry.bounds((node as Polygon2D).polygon), acc)
	elif node is Control and node != root:
		_add(Rect2(xform.origin, (node as Control).size), acc)
	elif node is CollisionShape2D and (node as CollisionShape2D).shape and not node.get_parent() is StaticBody2D:
		_add(xform * (node as CollisionShape2D).shape.get_rect(), acc)
	elif node is CollisionPolygon2D and not node.get_parent() is StaticBody2D and (node as CollisionPolygon2D).polygon.size() >= 3:
		_add(xform * MDSGeometry.bounds((node as CollisionPolygon2D).polygon), acc)
	for c in node.get_children():
		if not MDSRoomPainter.is_stamp(c):
			_visual(c, root, acc)

static var _used_rects: Dictionary = {}

## The visible (not transparent) part of [param tex], cached per texture.
static func used_rect(tex: Texture2D) -> Rect2:
	var key: Variant = tex.resource_path if not tex.resource_path.is_empty() else tex.get_instance_id()
	if _used_rects.has(key):
		return _used_rects[key]
	var r := Rect2(Vector2.ZERO, tex.get_size())
	# Big art isn't worth decoding just for its margin (scans stay quick).
	if tex.get_width() * tex.get_height() > 2048 * 2048:
		_used_rects[key] = r
		return r
	var img := tex.get_image()
	if img:
		if img.is_compressed():
			img = img.duplicate()
			img.decompress()
		var used := img.get_used_rect()
		if used.has_area():
			r = Rect2(used)
	_used_rects[key] = r
	return r

static func _trimmed_rect(s: Sprite2D) -> Rect2:
	var r := s.get_rect()
	if not s.texture or s.region_enabled or s.hframes > 1 or s.vframes > 1:
		return r
	var used := used_rect(s.texture)
	if s.flip_h:
		used.position.x = s.texture.get_size().x - used.end.x
	if s.flip_v:
		used.position.y = s.texture.get_size().y - used.end.y
	return Rect2(r.position + used.position, used.size)

## Where [param node] stands: the bottom middle of its visual rect.
static func feet(node: Node, root: Node) -> Vector2:
	var r := visual_rect(node, root)
	return Vector2(r.get_center().x, r.end.y)

## Areas of a room that nothing may grow into or be placed over: every object's visual rect
## grown by [param margin] (more for objects that stand, which need room around them), and
## the areas designers marked [code]mds_protected[/code].
static func protected_rects(root: Node, margin := 40.0) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var objs := objects(root)
	for o in objs:
		var r := visual_rect(o, root)
		if stands(o):
			r = r.grow_individual(margin * 1.5, margin * 2.0, margin * 1.5, margin * 0.5)
		elif is_big(o):
			r = r.grow(margin * 3.0)
		else:
			r = r.grow(margin)
		out.append(r)
	for n in root.find_children("*", "", true, false):
		if is_protected(n) and not n in objs:
			out.append(visual_rect(n, root))
	return out

# --- Gameplay objects ----------------------------------------------------------------------------

## What the Room view's Effects tool places from its Gameplay Objects list: id -> the class it is.
const GAMEPLAY_OBJECTS := {
	"ability_pickup": "MDSAbilityPickup", "item_pickup": "MDSPickup", "health_fragment": "MDSHealthUpgrade", "breakable_wall": "MDSBreakable", "cracked_floor": "MDSBreakable",
	"switch": "MDSSwitch", "hazard": "MDSHazard", "checkpoint": "MDSCheckpoint", "grapple_point": "MDSGrapplePoint", "swing_bar": "MDSSwingPoint", "swing_rope": "MDSSwingPoint", "run_wall": "MDSRunWall", "enemy_walker": "MDSWalker", "enemy_flyer": "MDSFlyer",
	"enemy_turret": "MDSTurret", "enemy_charger": "MDSCharger", "enemy_ambusher": "MDSAmbusher", "boss_arena": "MDSBossArena", "wave_arena": "MDSWaveArena", "npc": "MDSNPC", "dialogue_trigger": "MDSDialogueTrigger",
	"map_pickup": "MDSMapPickup", "map_station": "MDSMapStation",
	"moving_platform": "MDSMovingPlatform", "crumbling_platform": "MDSCrumblingPlatform", "timed_platform": "MDSTimedPlatform", "falling_platform": "MDSFallingPlatform",
	"elevator": "MDSElevator", "spring": "MDSSpring", "conveyor": "MDSConveyor", "shortcut_door": "MDSShortcutDoor", "secret_cover": "MDSSecretCover", "puzzle": "MDSPuzzle", "rising_ground": "MDSRisingGround", "current": "MDSCurrent", "pour": "MDSPour", "plane": "MDSPlane", "pendulum": "MDSPendulum", "toppling": "MDSToppling", "seesaw": "MDSSeesaw", "wheel": "MDSWheel", "tipping_basin": "MDSTippingBasin", "wave": "MDSWave", "swing_gate": "MDSSwingGate", "turntable": "MDSTurntable", "geyser": "MDSGeyser", "springboard": "MDSSpringboard", "bell_jar": "MDSBellJar", "roller": "MDSRoller", "float": "MDSRisingGround", "gong": "MDSGong", "sequence": "MDSSequence", "sequence_hint": "MDSSequenceHint", "time_loop": "MDSTimeLoop",
	"cutscene_trigger": "MDSCutsceneTrigger",
}

## A new gameplay object of a kind in [constant GAMEPLAY_OBJECTS], placed for a floor at
## [param floor_y] under [param at]. Null for another kind.
static func gameplay_object(kind: String, at: Vector2, floor_y: float) -> Node2D:
	var node: Node2D = null
	match kind:
		"ability_pickup":
			node = MDSAbilityPickup.new()
			node.name = "AbilityPickup"
			node.position = Vector2(at.x, floor_y - 24)
		"item_pickup":
			node = MDSPickup.new()
			node.name = "ItemPickup"
			node.position = Vector2(at.x, floor_y - 20)
		"health_fragment":
			node = MDSHealthUpgrade.new()
			node.name = "HealthFragment"
			node.position = Vector2(at.x, floor_y - 20)
		"breakable_wall":
			var wall := MDSBreakable.new()
			wall.kind = "wall"
			wall.size = Vector2(64, 128)
			wall.name = "BreakableWall"
			wall.position = Vector2(at.x, floor_y - 64)
			node = wall
		"cracked_floor":
			var ground := MDSBreakable.new()
			ground.kind = "cracked_floor"
			ground.size = Vector2(128, 32)
			ground.name = "CrackedFloor"
			ground.position = Vector2(at.x, floor_y - 16)
			node = ground
		"switch":
			node = MDSSwitch.new()
			node.name = "Switch"
			node.position = Vector2(at.x, floor_y - 24)
		"hazard":
			var hazard := MDSHazard.new()
			hazard.size = Vector2(128, 32)
			hazard.name = "Hazard"
			hazard.position = Vector2(at.x, floor_y - 16)
			node = hazard
		"checkpoint":
			node = MDSCheckpoint.new()
			node.name = "Checkpoint"
			node.position = Vector2(at.x, floor_y)
		"grapple_point":
			node = MDSGrapplePoint.new()
			node.name = "GrapplePoint"
			node.position = Vector2(at.x, floor_y - 120)
		"swing_bar", "swing_rope":
			var swing := MDSSwingPoint.new()
			swing.kind = MDSSwingPoint.Kind.BAR if kind == "swing_bar" else MDSSwingPoint.Kind.ROPE
			swing.name = "SwingBar" if kind == "swing_bar" else "SwingRope"
			# A bar hangs high enough to swing under; a rope's top is higher still.
			swing.position = Vector2(at.x, floor_y - (150.0 if kind == "swing_bar" else 300.0))
			node = swing
		"run_wall":
			var run := MDSRunWall.new()
			run.name = "RunWall"
			run.position = Vector2(at.x, floor_y - 90.0 - run.size.y * 0.5)
			node = run
		"enemy_walker", "enemy_flyer", "enemy_turret", "enemy_charger", "enemy_ambusher":
			# The template scene, standing on the floor (its origin is its middle); flyers hover.
			var type := kind.trim_prefix("enemy_")
			node = enemy_template(type)
			var half: float = (node as MDSEnemy).body_size.y * 0.5 if node is MDSEnemy else 24.0
			node.position = Vector2(at.x, floor_y - half - (100.0 if type == "flyer" else 0.0))
		"boss_arena":
			node = MDSBossArena.new()
			node.name = "BossArena"
			node.position = Vector2(at.x, floor_y)
		"npc":
			node = MDSNPC.new()
			node.name = "NPC"
			node.position = Vector2(at.x, floor_y)
		"dialogue_trigger":
			node = MDSDialogueTrigger.new()
			node.name = "DialogueTrigger"
			node.position = Vector2(at.x, floor_y)
		"map_pickup":
			node = MDSMapPickup.new()
			node.name = "MapPickup"
			node.position = Vector2(at.x, floor_y - 20)
		"map_station":
			node = MDSMapStation.new()
			node.name = "MapStation"
			node.position = Vector2(at.x, floor_y)
		"moving_platform", "crumbling_platform", "timed_platform", "falling_platform":
			var cls: Dictionary = {"moving_platform": MDSMovingPlatform, "crumbling_platform": MDSCrumblingPlatform, "timed_platform": MDSTimedPlatform, "falling_platform": MDSFallingPlatform}
			node = (cls[kind] as GDScript).new()
			node.name = kind.to_pascal_case()
			node.position = Vector2(at.x, floor_y - 120)
		"elevator":
			node = MDSElevator.new()
			node.name = "Elevator"
			node.position = Vector2(at.x, floor_y - 8)
		"spring":
			node = MDSSpring.new()
			node.name = "Spring"
			node.position = Vector2(at.x, floor_y)
		"conveyor":
			node = MDSConveyor.new()
			node.name = "Conveyor"
			node.position = Vector2(at.x, floor_y - 12)
		"shortcut_door":
			node = MDSShortcutDoor.new()
			node.name = "ShortcutDoor"
			node.position = Vector2(at.x, floor_y)
		"secret_cover":
			node = MDSSecretCover.new()
			node.name = "SecretCover"
			node.position = Vector2(at.x, floor_y - 64)
		"puzzle":
			node = MDSPuzzle.new()
			node.name = "Puzzle"
			node.position = Vector2(at.x, floor_y)
		"rising_ground":
			node = MDSRisingGround.new()
			node.name = "RisingGround"
			node.position = Vector2(at.x, floor_y)
		"current":
			node = MDSCurrent.new()
			node.name = "Current"
			node.position = Vector2(at.x, floor_y - 256)
		"pour":
			node = MDSPour.new()
			node.name = "Pour"
			node.position = Vector2(at.x, floor_y - 24)
		"plane":
			node = MDSPlane.new()
			node.name = "BackPlane"
			node.position = Vector2.ZERO
		"pendulum":
			node = MDSPendulum.new()
			node.name = "Pendulum"
			node.position = Vector2(at.x, floor_y - 320)
			var blade := MDSHazard.new()
			blade.name = "Weight"
			blade.position = Vector2(0, 224)
			blade.size = Vector2(64, 64)
			node.add_child(blade)
		"toppling":
			node = MDSToppling.new()
			node.name = "Column"
			(node as MDSToppling).size = Vector2(64, 64)
			node.position = Vector2(at.x, floor_y - 32)
		"seesaw":
			var saw := MDSSeesaw.new()
			node = saw
			node.name = "Seesaw"
			node.position = Vector2(at.x, floor_y + saw.size.y * 0.5 + 2 - saw.size.x * 0.5 * sin(deg_to_rad(saw.tilt)))
		"wheel":
			node = MDSWheel.new()
			node.name = "Wheel"
			node.position = Vector2(at.x, floor_y - 272)
			for i in 8:
				var bucket := MDSPlatform.new()
				bucket.name = "Bucket%d" % (i + 1)
				bucket.size = Vector2(80, 14)
				bucket.position = Vector2(0, -208).rotated(TAU * i / 8.0).round()
				node.add_child(bucket)
		"tipping_basin":
			var basin := MDSTippingBasin.new()
			node = basin
			node.name = "Basin"
			node.position = Vector2(at.x, floor_y - 184)
			var wave := MDSWave.new()
			wave.name = "Wave"
			wave.position = Vector2(0, 184)
			node.add_child(wave)
		"wave":
			node = MDSWave.new()
			node.name = "Wave"
			node.position = Vector2(at.x, floor_y)
		"swing_gate":
			node = MDSSwingGate.new()
			node.name = "SwingGate"
			node.position = Vector2(at.x, floor_y)
		"turntable":
			node = MDSTurntable.new()
			node.name = "Turntable"
			node.position = Vector2(at.x, floor_y - 96)
			var deck := MDSPlatform.new()
			deck.name = "Deck"
			deck.position = Vector2(-256, 0)
			node.add_child(deck)
		"geyser":
			var jet := MDSGeyser.new()
			node = jet
			node.name = "Geyser"
			node.position = Vector2(at.x, floor_y - jet.size.y * 0.5)
		"springboard":
			node = MDSSpringboard.new()
			node.name = "Springboard"
			node.position = Vector2(at.x, floor_y - 96)
		"bell_jar":
			node = MDSBellJar.new()
			node.name = "BellJar"
			node.position = Vector2(at.x, floor_y - 160)
		"roller":
			var roller := MDSRoller.new()
			node = roller
			node.name = "Roller"
			node.position = Vector2(at.x, floor_y - roller.size.y * 0.5)
		"float":
			var raft := MDSRisingGround.new()
			node = raft
			node.name = "Float"
			raft.heights = PackedFloat32Array([24.0, 256.0])
			raft.counts = PackedStringArray(["flag:water_runs"])
			raft.thickness = 20.0
			raft.width = 128.0
			raft.drops = true
			node.position = Vector2(at.x, floor_y)
		"gong":
			node = MDSGong.new()
			node.name = "Gong"
			node.position = Vector2(at.x, floor_y - 48)
		"wave_arena":
			node = MDSWaveArena.new()
			node.name = "WaveArena"
			node.position = Vector2(at.x, floor_y - 240)
			var first := Node2D.new()
			first.name = "Wave1"
			node.add_child(first)
		"sequence":
			node = MDSSequence.new()
			node.name = "Sequence"
			node.position = Vector2(at.x, floor_y)
		"sequence_hint":
			node = MDSSequenceHint.new()
			node.name = "SequenceHint"
			node.position = Vector2(at.x, floor_y - 24)
		"time_loop":
			node = MDSTimeLoop.new()
			node.name = "TimeLoop"
			node.position = Vector2(at.x, floor_y - 48)
		"cutscene_trigger":
			node = MDSCutsceneTrigger.new()
			node.name = "CutsceneTrigger"
			node.position = Vector2(at.x, floor_y)
	if node:
		node.add_to_group(&"mds_gameplay_placed")
	return node

## A new enemy of a kind: its template scene (gameplay/enemies/templates/mds_<kind>.tscn).
static func enemy_template(kind: String) -> Node2D:
	var path := "res://addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_%s.tscn" % kind
	var node: Node2D = null
	if ResourceLoader.exists(path):
		node = (load(path) as PackedScene).instantiate() as Node2D
	if not node:
		node = MDSEnemy.new()
	node.name = kind.capitalize()
	return node
