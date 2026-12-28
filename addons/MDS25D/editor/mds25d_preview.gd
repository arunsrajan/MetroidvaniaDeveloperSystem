@tool
class_name MDS25DPreview
extends VBoxContainer
## The 2.5D preview dock: the room open in the 2D editor, shown in 3D as the game will show it
## (its own 3D scene when the world names one, [constant MDS25DView.ROOM_SCENE_KEY], else its ground
## built from collision in the style its places name, [constant MDS25DView.ROOM_STYLE_KEY]; its props, depth path, objects and lights; curved where its area is a ring,
## [method MDSWorld.get_area_ring]), from the 2D
## editor's own view or framing the whole room. Perspective or orthographic with a tilt, as the
## world sets them; changing them here is only for looking (the world's settings: Project >
## World settings, or the mds25d_settings MCP tool). It rebuilds a moment after the room changes.
## Over a room's own 3D scene it draws the 2D collision on the play plane ([b]Collision[/b]): solid
## ground in cyan, one-way platforms in yellow, outlined and see-through, in front of the model, to
## line the model up with the ground the player walks on. [b]Make collision[/b] makes that ground
## from the 3D scene instead ([MDS25DMeshCollision]): what crosses the play plane, in the room's
## scene, undoable. The 3D scene's own animations play ([b]Animate[/b], [MDS25DSceneAnimations]), as the
## world says (the room value [constant MDS25DView.ROOM_ANIM_KEY]); [b]Animations[/b] lists its clips
## to set which play as the room loads, which loop, how fast, backwards or not, from when, and a story
## flag that plays one, and under each clip every object it moves (a gear, an hourglass) on its own.
## What is set is saved in the world file at once, so the game plays it so too.
## [br][br]
## Under the bar is the biome gallery ([MDS25DBiomePanel], [b]Biome[/b] folds it away): a look for the
## room shown, its area or the whole world with one click, and simple controls for it. Under those a click on
## a piece in the picture picks it, to move, hide or change it, and the room is baked
## ([MDS25DPiecePanel]).

## The colors of the collision drawn over a room's own 3D scene: solid ground, one-way platforms.
const SOLID_COLOR := Color(0.35, 0.95, 1.0)
const PLATFORM_COLOR := Color(1.0, 0.85, 0.3)

const REBUILD_DELAY := 0.4

## The biome gallery and its controls.
var biomes: MDS25DBiomePanel
## The style the room shown is built with (the one its places name, else [member style]).
var shown_style: MDS25DRoomStyle
## How many pieces the kit strewed about the room shown.
var shown_pieces := 0
## The pieces the kit made of the room shown ([member MDS25DPieceBook.pieces]), and the changes by hand that
## found none ([member MDS25DPieceBook.orphans]). None while a baked room is shown.
var pieces: Array = []
var orphans: Array = []
## Whether what is shown is the room's bake ([MDS25DBakedRoom]).
var shown_baked := false
var viewport: SubViewport
var camera: MDS25DCamera
var mapping := MDS25DMapping.new()
## How rooms are built where the world names no style of its own ([constant MDS25DView.ROOM_STYLE_KEY]).
var style := MDS25DRoomStyle.new()
var art_style: MDS25DArtStyle
## The world of the room shown (an [MDSWorld], or null): where its 3D scene is named.
var world: Object
## The room's own 3D scene shown now ("" when it is built from collision).
var room_scene_path := ""
var _world: Node3D
var _content: Node3D
var _projection: OptionButton
var _tilt: HSlider
var _angle: HSlider
var _follow: CheckBox
var _toon: CheckBox
var _own: CheckBox
var _ghost: CheckBox
var _make: Button
var _animate: CheckBox
var _clips_button: Button
var _clips_popup: PopupPanel
## The animations of the room's own 3D scene shown now (null when it has none).
var animations: MDS25DSceneAnimations
var _still := false
var _still_content: Node3D
var _info: Label
var _timer: Timer
var _room: Node
var _bounds := Rect2()

func _init() -> void:
	name = "2.5D"
	custom_minimum_size = Vector2(240, 240)
	var bar := HFlowContainer.new()
	add_child(bar)
	_projection = OptionButton.new()
	_projection.add_item("Perspective", 0)
	_projection.add_item("Orthographic", 1)
	_projection.tooltip_text = "How the camera sees the 3D (for this preview)."
	_projection.item_selected.connect(func(_i: int) -> void: _retune())
	bar.add_child(_projection)
	bar.add_child(_label("Tilt"))
	_tilt = _slider(0.0, 60.0, 0.0, "Orthographic: how far the camera looks down (degrees).")
	bar.add_child(_tilt)
	bar.add_child(_label("Angle"))
	_angle = _slider(5.0, 100.0, 30.0, "Perspective: the camera's view angle (degrees).")
	bar.add_child(_angle)
	_follow = CheckBox.new()
	_follow.text = "Follow 2D view"
	_follow.button_pressed = true
	_follow.tooltip_text = "On: shows what the 2D editor shows. Off: the whole room."
	bar.add_child(_follow)
	_toon = CheckBox.new()
	_toon.text = "Toon"
	_toon.tooltip_text = "Toon bands and an outline (MDS25DArtStyle)."
	_toon.toggled.connect(func(_on: bool) -> void: request_rebuild())
	bar.add_child(_toon)
	_own = CheckBox.new()
	_own.text = "Room's 3D scene"
	_own.button_pressed = true
	_own.tooltip_text = "On: the room's own 3D scene, when the world names one (scene_3d). Off: the room built from its collision."
	_own.toggled.connect(func(_on: bool) -> void: request_rebuild())
	bar.add_child(_own)
	_ghost = CheckBox.new()
	_ghost.text = "Collision"
	_ghost.button_pressed = true
	_ghost.tooltip_text = "Over the room's own 3D scene: its 2D collision as see-through blocks, to line the two up."
	_ghost.toggled.connect(func(_on: bool) -> void: request_rebuild())
	bar.add_child(_ghost)
	_make = Button.new()
	_make.text = "Make collision"
	_make.tooltip_text = "Make the room's 2D collision from its own 3D scene: what crosses the play plane becomes ground (its collision shapes, such as Blender's -col objects, else its meshes; a piece named for a platform is one-way). It replaces collision made this way before, and can be undone."
	_make.visible = false
	_make.pressed.connect(func() -> void: make_collision(EditorInterface.get_editor_undo_redo() if Engine.is_editor_hint() else null))
	bar.add_child(_make)
	_animate = CheckBox.new()
	_animate.text = "Animate"
	_animate.button_pressed = true
	_animate.tooltip_text = "Plays the animations made in the room's 3D scene and its props' scenes (a .glb's clips from Blender), as the game will."
	bar.add_child(_animate)
	_clips_button = Button.new()
	_clips_button.text = "Animations"
	_clips_button.tooltip_text = "The clips in the room's 3D scene, and every object each moves (a gear, an hourglass): which play as the room loads, which loop, how fast, backwards, from when, and a story flag that plays one (a gate opens when a lever sets it). Saved in the world file, for the game too."
	_clips_button.visible = false
	_clips_button.pressed.connect(_show_clips)
	bar.add_child(_clips_button)
	var refresh := Button.new()
	refresh.text = "Rebuild"
	refresh.pressed.connect(rebuild)
	bar.add_child(refresh)
	var split := VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	biomes = MDS25DBiomePanel.new(self)
	split.add_child(biomes)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.y = 120
	split.add_child(box)
	box.gui_input.connect(_on_picture_input)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(480, 270)
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(viewport)
	_world = Node3D.new()
	viewport.add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = MDS25DView.default_environment()
	_world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	_world.add_child(sun)
	camera = MDS25DCamera.new()
	camera.follow = false
	camera.mapping = mapping
	_world.add_child(camera)
	_info = Label.new()
	_info.add_theme_font_size_override(&"font_size", 11)
	_info.text = "Open a room to see it in 3D."
	add_child(_info)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = REBUILD_DELAY
	_timer.timeout.connect(rebuild)
	add_child(_timer)

static func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _slider(lo: float, hi: float, v: float, tip: String) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.5
	s.value = v
	s.custom_minimum_size = Vector2(70, 0)
	s.tooltip_text = tip
	s.value_changed.connect(func(_v: float) -> void: _retune())
	return s

## Sets the controls from the world's settings ([param world], an MDSWorld or null).
func read_world(p_world: Object) -> void:
	world = p_world
	if not world or not world.has_method(&"get_setting"):
		return
	var pr := str(world.call(&"get_setting", MDS25DView.SETTING_PROJECTION, "perspective"))
	_projection.select(1 if pr.to_lower().begins_with("orth") or pr == "1" else 0)
	_tilt.set_value_no_signal(float(world.call(&"get_setting", MDS25DView.SETTING_TILT, 0.0)))
	var a := float(world.call(&"get_setting", MDS25DView.SETTING_ANGLE, 30.0))
	_angle.set_value_no_signal(a if a > 0.0 else 30.0)
	var p := float(world.call(&"get_setting", MDS25DView.SETTING_PPM, MDS25DSpace.DEFAULT_PPM))
	mapping.ppm = p if p > 0.0 else MDS25DSpace.DEFAULT_PPM

func is_orthographic() -> bool:
	return _projection.get_selected_id() == 1

## Shows the room's own 3D scene (on) or the room built from its collision (off), and the collision
## over the scene ([param collision]).
func set_room_scene_shown(on: bool, collision := true) -> void:
	_own.set_pressed_no_signal(on)
	_ghost.set_pressed_no_signal(collision)
	rebuild()

## The 3D scene the world names for the room shown ("" when none, or the room is not the world's).
func scene_of_room() -> String:
	if not world or not _room or not is_instance_valid(_room) or _room.scene_file_path.is_empty():
		return ""
	if not world.has_method(&"find_room_by_scene") or not world.has_method(&"get_room_value"):
		return ""
	var id := str(world.call(&"find_room_by_scene", _room.scene_file_path))
	if id.is_empty():
		return ""
	return str(world.call(&"get_room_value", id, MDS25DView.ROOM_SCENE_KEY, ""))

## The world's id for the room shown ("" when none, or the room is not the world's).
func room_id() -> String:
	if not world or not _room or not is_instance_valid(_room) or _room.scene_file_path.is_empty() or not world.has_method(&"find_room_by_scene"):
		return ""
	return str(world.call(&"find_room_by_scene", _room.scene_file_path))

## How far (px) it is once round the area of the room shown, when that is a ring (else 0).
func ring_width() -> float:
	var id := room_id()
	if id.is_empty() or not world.has_method(&"get_area_ring"):
		return 0.0
	return (world.call(&"get_area_ring", str(world.call(&"get_room_area", id))) as Vector2).y

## The room shown in the world's own size, where it stands in the editor (px): what the game builds it
## by, so a kit's arches and ruins stand where they will. Empty when the world has none.
func _world_bounds() -> Rect2:
	var id := room_id()
	if id.is_empty() or not world.has_method(&"get_room_bounds"):
		return Rect2()
	var r: Rect2 = world.call(&"get_room_bounds", id)
	r.position += (_room as Node2D).global_position - (world.call(&"get_origin", id) as Vector2)
	return r

## How the room's 3D scene animates, from the world ([constant MDS25DView.ROOM_ANIM_KEY]; {} when unset).
func animation_settings() -> Dictionary:
	var id := room_id()
	if id.is_empty():
		return {}
	var v: Variant = world.call(&"get_room_value", id, MDS25DView.ROOM_ANIM_KEY, {})
	return (v as Dictionary).duplicate(true) if v is Dictionary else {}

## Sets [param key] (play, loop, speed, reverse, offset, flag) of clip [param clip] of the room's 3D
## scene in the world, and saves the world; null takes it out (the default).
func set_clip_value(clip: String, key: String, value: Variant) -> void:
	_set_value("clips", clip, key, value)

## Sets [param key] of object [param part] of the room's 3D scene (a gear, an hourglass: anything
## a clip moves) in the world, and saves the world: the object gets a clip of its own that plays as
## its settings say, in the game too ([code]parts[/code] of [constant MDS25DView.ROOM_ANIM_KEY]).
## null takes the setting out.
func set_part_value(part: String, key: String, value: Variant) -> void:
	_set_value("parts", part, key, value)

## Takes every setting of object [param part] out: it goes with its clip again.
func reset_part(part: String) -> void:
	_set_value("parts", part, "", null)

## Takes every setting of clip [param clip] out.
func reset_clip(clip: String) -> void:
	_set_value("clips", clip, "", null)

## Called with the world after the dock changed it (the editor plugin sets it when the World panel
## has that world open: the panel saves its own copy). Empty: the dock writes the world's file.
var save_world := Callable()

func _set_value(section: String, item: String, key: String, value: Variant) -> void:
	var id := room_id()
	if id.is_empty():
		return
	var cfg := animation_settings()
	var all: Dictionary = cfg.get(section, {}) if cfg.get(section) is Dictionary else {}
	var one: Dictionary = all.get(item, {}) if all.get(item) is Dictionary else {}
	if key.is_empty():
		one = {}
	elif value == null:
		one.erase(key)
	else:
		one[key] = value
	if one.is_empty():
		all.erase(item)
	else:
		all[item] = one
	if all.is_empty():
		cfg.erase(section)
	else:
		cfg[section] = all
	if world.has_method(&"checkpoint"):
		world.call(&"checkpoint")
	world.call(&"set_room_value", id, MDS25DView.ROOM_ANIM_KEY, cfg if not cfg.is_empty() else null)
	_save()
	request_rebuild()

## Writes the world (see [member save_world]).
func _save() -> void:
	if save_world.is_valid():
		save_world.call(world)
	elif world is MDSWorld and not (world as MDSWorld).path.is_empty():
		var err := MDSMcpHost.write_world_file(world as MDSWorld)
		if err != OK:
			push_warning("MDS 2.5D: could not save %s (%s)." % [(world as MDSWorld).path, error_string(err)])

func _show_clips() -> void:
	if _clips_popup:
		_clips_popup.queue_free()
	_clips_popup = PopupPanel.new()
	add_child(_clips_popup)
	var box := VBoxContainer.new()
	_clips_popup.add_child(box)
	box.add_child(clips_editor())
	_clips_popup.popup_centered(Vector2i(760, 0))

## The table again, after a reset (its rows read the world as it is now).
func _refresh_clips() -> void:
	rebuild()
	if _clips_popup and is_instance_valid(_clips_popup) and _clips_popup.visible:
		var box := _clips_popup.get_child(0)
		for c in box.get_children():
			c.queue_free()
		box.add_child(clips_editor())

## The headings of the [b]Animations[/b] table.
const TABLE_COLUMNS: PackedStringArray = ["Clip / object", "Plays", "Loops", "Speed", "Reverse", "Offset (s)", "Flag", "Steps", ""]
## Every setting a row can have.
const ROW_KEYS: PackedStringArray = ["play", "loop", "speed", "reverse", "offset", "flag", "steps"]

## Called with (node, property, value) to change a node of the room scene open in the editor (the
## editor plugin sets it: one undo step, and the scene is marked unsaved). Empty: set at once.
var edit_property := Callable()

## The [b]Animations[/b] table: a row for each clip of the room's 3D scene, and under it a row for
## each object it moves (a gear, an hourglass), each with its own settings. Saved in the world, so
## the game plays them so. A clip that an [MDS25DClipBodies] in the room plays (its platforms and
## hazards) lists the objects that have a 2D node under it; their settings go on that node
## ([member MDS25DClipBodies.parts]), so 2D and 3D move alike, and are saved with the room's scene.
func clips_editor() -> Control:
	var box := VBoxContainer.new()
	if not animations:
		box.add_child(_label("The room's 3D scene has no animations."))
		return box
	var bodies := _clip_bodies()
	var text := "%s: %d clips. Saved in the world, for the game too. An object set here plays on its own; ↺ puts it back with its clip." % [room_scene_path.get_file(), animations.made_clips().size()]
	if not bodies.is_empty():
		text += " Platforms and hazards go on their MDS25DClipBodies node, in the room's scene: save the scene to keep them."
	var head := _label(text)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size.x = 700
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 380)
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = TABLE_COLUMNS.size()
	scroll.add_child(grid)
	for t in TABLE_COLUMNS:
		grid.add_child(_label(t))
	var cfg := animation_settings()
	var own_clips: Dictionary = cfg.get("clips", {}) if cfg.get("clips") is Dictionary else {}
	for c in animations.made_clips():
		var by := bodies.get(c) as MDS25DClipBodies
		var title := "%s (%.1f s)" % [c, animations.length(c) if animations.has_clip(c) else 0.0]
		if by:
			_add_row(grid, title + ": played by %s (MDS25DClipBodies)" % by.name,
				{"play": true, "loop": true, "speed": by.speed, "reverse": false, "offset": 0.0, "flag": ""},
				not is_equal_approx(by.speed, 1.0),
				func(_key: String, v: Variant) -> void: _edit(by, "speed", 1.0 if v == null else float(v)),
				func() -> void:
					_edit(by, "speed", 1.0)
					_refresh_clips(), ["speed"])
			_add_body_rows(grid, by, c)
			continue
		_add_row(grid, title, animations.clip_settings(c), own_clips.has(c),
			func(key: String, v: Variant) -> void: set_clip_value(c, key, v),
			func() -> void:
				reset_clip(c)
				_refresh_clips(), ROW_KEYS)
		var parts := animations.made_parts(c)
		var under := {}
		for p: Dictionary in parts:
			under[p.name] = str(p.under)
		for p: Dictionary in parts:
			var part: String = p.name
			var depth := 1
			var held := ""
			var above: String = under[part]
			while not above.is_empty():
				depth += 1
				if held.is_empty() and animations.part_settings(above, c).own:
					held = above
				above = under.get(above, "")
			var s := animations.part_settings(part, c)
			_add_row(grid, "    ".repeat(depth) + part, s, bool(s.own),
				func(key: String, v: Variant) -> void: set_part_value(part, key, v),
				func() -> void:
					reset_part(part)
					_refresh_clips(), ROW_KEYS if held.is_empty() else PackedStringArray(), held)
	return box

## The rows of the platforms and hazards [param by] moves in clip [param c]: each object of the
## clip with a 2D node of that name under it, then (greyed) each 2D node under it the clip has no
## part for: it stays where it is.
func _add_body_rows(grid: GridContainer, by: MDS25DClipBodies, c: String) -> void:
	var moved := {}
	for p: Dictionary in animations.made_parts(c):
		moved[p.name] = true
	for n in by.get_children():
		if n is Node2D and not moved.has(String(n.name)):
			_add_row(grid, "    %s: no part %s in the clip, stays still" % [n.name, n.name],
				{"play": false, "loop": false, "speed": 1.0, "reverse": false, "offset": 0.0, "flag": "", "flag_inverted": false},
				false, func(_k: String, _v: Variant) -> void: pass, func() -> void: pass, PackedStringArray(), "-")
	for p: Dictionary in animations.made_parts(c):
		var part: String = p.name
		var body := by.get_node_or_null(NodePath(part))
		if not body:
			continue
		var s := by.part_settings(part)
		var kind := "hazard" if body is MDSHazard else "platform" if body is MDSPlatform else body.get_class()
		_add_row(grid, "    %s (%s)" % [part, kind],
			{"play": not bool(s.paused), "loop": true, "speed": float(s.speed), "reverse": bool(s.reverse),
				"offset": float(s.offset), "flag": str(s.flag), "flag_inverted": bool(s.flag_inverted)},
			MDS25DClipBodies._named(by.parts, part) is Dictionary,
			func(key: String, v: Variant) -> void:
				if key == "play":
					set_body_part(by, part, "paused", null if v == null else not bool(v))
				else:
					set_body_part(by, part, key, v),
			func() -> void:
				reset_body_part(by, part)
				_refresh_clips(), ["play", "speed", "reverse", "offset", "flag", "flag_inverted"])

## Sets [param key] (one of [constant MDS25DClipBodies.PART_KEYS]) of the platform or hazard
## [param part] that [param bodies] moves, on that node of the room's scene (one undo step in the
## editor); null, or the default, takes it out.
func set_body_part(bodies: MDS25DClipBodies, part: String, key: String, value: Variant) -> void:
	var all := bodies.parts.duplicate(true)
	var one: Dictionary = all.get(part, {}) if all.get(part) is Dictionary else {}
	if key.is_empty():
		one = {}
	elif value == null or (MDS25DClipBodies.PART_KEYS.has(key) and value == MDS25DClipBodies.PART_KEYS[key]):
		one.erase(key)
	else:
		one[key] = value
	if one.is_empty():
		all.erase(part)
	else:
		all[part] = one
	_edit(bodies, "parts", all)

## Takes every setting of the platform or hazard [param part] out of [param bodies].
func reset_body_part(bodies: MDS25DClipBodies, part: String) -> void:
	set_body_part(bodies, part, "", null)

## Changes [param property] of [param node] (see [member edit_property]).
func _edit(node: Object, property: String, value: Variant) -> void:
	if edit_property.is_valid():
		edit_property.call(node, property, value)
	else:
		node.set(property, value)

## One row of the table: [param s] its settings, [param own] whether they are its own (↺ shown),
## [param set_value] called with (key, value), [param keys] the settings that can be changed
## (the others are shown greyed), [param held]: the object it moves with ("": none; "-": nothing
## moves it). With a
## [code]flag_inverted[/code] key, the Flag cell has a "not" box too.
func _add_row(grid: GridContainer, title: String, s: Dictionary, own: bool, set_value: Callable, reset: Callable, keys: PackedStringArray, held := "") -> void:
	var name_label := _label(title)
	if held == "-":
		name_label.tooltip_text = "The clip doesn't move it: give the 3D scene a part of this name in this clip, or take the node out."
		name_label.modulate = Color(1, 1, 1, 0.55)
	elif not held.is_empty():
		name_label.tooltip_text = "Moves with %s, which has settings of its own." % held
		name_label.modulate = Color(1, 1, 1, 0.55)
	grid.add_child(name_label)
	var body_row := s.has("flag_inverted")
	var plays := CheckBox.new()
	plays.button_pressed = s.play
	plays.disabled = not keys.has("play") or (not body_row and not str(s.flag).is_empty())
	plays.tooltip_text = "Moves. Off: paused where it is, in 2D and 3D." if body_row else "Plays as the room loads. Off: it waits for game code, or for its flag."
	plays.toggled.connect(func(on: bool) -> void: set_value.call("play", on))
	grid.add_child(plays)
	var loops := CheckBox.new()
	loops.button_pressed = s.loop
	loops.disabled = not keys.has("loop")
	loops.tooltip_text = "Platforms and hazards go round with their clip." if body_row else "Plays round and round. Off: once, then holds its last frame."
	loops.toggled.connect(func(on: bool) -> void: set_value.call("loop", on))
	grid.add_child(loops)
	var sp := SpinBox.new()
	sp.min_value = 0.0
	sp.max_value = 8.0
	sp.step = 0.05
	sp.value = s.speed
	sp.editable = keys.has("speed")
	sp.tooltip_text = "How fast it plays (1 as made)."
	sp.value_changed.connect(func(v: float) -> void: set_value.call("speed", v))
	grid.add_child(sp)
	var rev := CheckBox.new()
	rev.button_pressed = s.reverse
	rev.disabled = not keys.has("reverse")
	rev.tooltip_text = "Plays backwards: a gear turning the other way, a platform going the other way round its path."
	rev.toggled.connect(func(on: bool) -> void: set_value.call("reverse", on))
	grid.add_child(rev)
	var at := SpinBox.new()
	at.min_value = 0.0
	at.max_value = 600.0
	at.step = 0.05
	at.value = s.offset
	at.editable = keys.has("offset")
	at.tooltip_text = "Starts this many seconds in, so objects alike aren't in step."
	at.value_changed.connect(func(v: float) -> void: set_value.call("offset", v))
	grid.add_child(at)
	var flag_cell := HBoxContainer.new()
	var fl := LineEdit.new()
	fl.text = s.flag
	fl.placeholder_text = "none"
	fl.custom_minimum_size.x = 110
	fl.editable = keys.has("flag")
	fl.tooltip_text = "A story flag: it moves only while the flag is set (a lift a lever starts)." if body_row else "A story flag (an MDSSwitch's): set, it plays forward; cleared, it plays back (a looping one pauses). level>=2 compares it, !flag is not set, and commas ask for several."
	fl.text_submitted.connect(func(t: String) -> void: set_value.call("flag", null if t.strip_edges().is_empty() else t.strip_edges()))
	fl.focus_exited.connect(func() -> void:
		if fl.text.strip_edges() != str(s.flag):
			set_value.call("flag", null if fl.text.strip_edges().is_empty() else fl.text.strip_edges()))
	flag_cell.add_child(fl)
	if body_row:
		var inv := CheckBox.new()
		inv.text = "not"
		inv.button_pressed = s.flag_inverted
		inv.disabled = not keys.has("flag_inverted")
		inv.tooltip_text = "The other way: it moves only while the flag is not set."
		inv.toggled.connect(func(on: bool) -> void: set_value.call("flag_inverted", on))
		flag_cell.add_child(inv)
	grid.add_child(flag_cell)
	var dial := SpinBox.new()
	dial.min_value = 0
	dial.max_value = 360
	dial.step = 1
	dial.value = int(s.get("steps", 0))
	dial.editable = keys.has("steps")
	dial.tooltip_text = "A dial: it stands where its flag's number says, the whole clip being this many steps (12: a clock hand; looping, it goes round). 0: it plays."
	dial.value_changed.connect(func(v: float) -> void: set_value.call("steps", null if v < 1.0 else int(v)))
	grid.add_child(dial)
	var back := Button.new()
	back.text = "↺"
	back.flat = true
	back.disabled = not own
	back.tooltip_text = "Takes its own settings out."
	back.pressed.connect(reset)
	grid.add_child(back)

## The clips that [MDS25DClipBodies] in the room shown play: clip name -> the node.
func _clip_bodies() -> Dictionary:
	var out := {}
	if _room and is_instance_valid(_room):
		for n in _room.find_children("*", "", true, false):
			if n is MDS25DClipBodies:
				out[(n as MDS25DClipBodies).clip] = n
	return out

## Sets the preview's projection and tilt (also for tests and the MCP tools).
func set_view(ortho: bool, tilt := 0.0, angle := 30.0) -> void:
	_projection.select(1 if ortho else 0)
	_tilt.set_value_no_signal(tilt)
	_angle.set_value_no_signal(angle)
	_retune()

func _retune() -> void:
	var old := mapping.stretch()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if is_orthographic() else Camera3D.PROJECTION_PERSPECTIVE
	camera.tilt = _tilt.value
	camera.view_angle = _angle.value
	camera.pixels_per_metre = mapping.ppm
	mapping.tilt = _tilt.value if is_orthographic() else 0.0
	if not is_equal_approx(old, mapping.stretch()):
		rebuild()
	else:
		_place_camera()

## The room shown (null: none).
func room() -> Node:
	return _room if _room and is_instance_valid(_room) else null

## Shows [param room] (the edited scene's root, or null), rebuilt a moment later.
func show_room(room: Node) -> void:
	_room = room
	request_rebuild()

func request_rebuild() -> void:
	if _timer.is_inside_tree():
		_timer.start()
	else:
		rebuild()

## Builds the 3D of the room shown now.
func rebuild() -> void:
	if _content:
		_content.queue_free()
		_content = null
	if not _room or not is_instance_valid(_room) or not _room is Node2D:
		_info.text = "Open a room (a 2D scene) to see it in 3D."
		biomes.refresh()
		return
	art_style = MDS25DArtStyle.new() if _toon.button_pressed else null
	var path := MDS25DPath.find_in(_room)
	var ring := 0.0 if path else ring_width()
	if ring > 0.0:
		mapping.set_ring(0.0, ring)
	else:
		mapping.set_path(path)
	_content = Node3D.new()
	_content.name = "Preview"
	room_scene_path = ""
	shown_style = style
	shown_pieces = 0
	shown_baked = false
	pieces = []
	orphans = []
	var wanted := scene_of_room() if _own.button_pressed else ""
	var built: Node3D
	var note := ""
	if not wanted.is_empty():
		built = MDS25DView.room_scene(wanted, _room as Node2D, mapping)
		if built is MDS25DBakedRoom:
			if MDS25DRoomBake.fits(built, mapping, (_room as Node2D).global_position):
				shown_baked = true
				note = ", baked"
				var own := MDS25DView.place_style(world, room_id())
				shown_style = own if own else style
				var kit := built.get_node_or_null(^"Kit")
				shown_pieces = int((kit.get_meta(&"mds25d_kit", {}) as Dictionary).get("scatter", 0)) if kit else 0
			else:
				built.free()
				built = null
				note = ", its bake doesn't fit any more"
		elif built:
			room_scene_path = wanted
			built.name = "RoomScene"
		else:
			note = ", built from collision: its 3D scene %s %s" % [wanted.get_file(), "is not a 3D scene" if ResourceLoader.exists(wanted) else "is missing"]
	var overlay: MeshInstance3D
	animations = null
	if shown_baked:
		_content.add_child(built)
	elif built:
		_content.add_child(built)
		animations = MDS25DSceneAnimations.attach(built, animation_settings())
		if _ghost.button_pressed:
			overlay = collision_overlay(_room, mapping)
			if overlay:
				_content.add_child(overlay)
	else:
		var bad: Array = []
		var own := MDS25DView.place_style(world, room_id(), bad) if not room_id().is_empty() else null
		shown_style = own if own else style
		var bad_edits: Array = []
		var book := MDS25DPieceBook.new(MDS25DView.edits_in(world, room_id(), bad_edits))
		book.listing = true
		built = MDS25DRoomBuilder.build(_room, shown_style, mapping.ppm, _world_bounds() if own else Rect2(), mapping, book)
		pieces = book.pieces
		orphans = book.orphans
		var kit := built.get_node_or_null(^"Kit")
		shown_pieces = int((kit.get_meta(&"mds25d_kit", {}) as Dictionary).get("scatter", 0)) if kit else 0
		if own:
			note += ", style %s" % (own.resource_path.get_file() if not own.resource_path.is_empty() else "of its own")
		for file: String in bad:
			note += ", %s is not a room style" % file.get_file()
		for file: String in bad_edits:
			note += ", %s has no changes to pieces" % file.get_file()
		_content.add_child(built)
	var props := MDS25DView.make_props(_room, mapping)
	if props:
		_content.add_child(props)
	var objects := 0
	var lights := 0
	for n in _room.find_children("*", "Node2D", true, false):
		var kind := MDS25DObject.kind_of(n)
		if not kind.is_empty():
			var shape := MDS25DObject.make_shape(kind, n, mapping.ppm)
			var at := MDS25DObject.anchor_of(kind, n as Node2D, mapping.ppm)
			shape.transform = Transform3D(mapping.basis_at(at.x), mapping.to_world(at))
			_content.add_child(shape)
			objects += 1
		elif n is MDSLight:
			var l := n as MDSLight
			var o := OmniLight3D.new()
			o.light_color = l.color
			o.light_energy = l.energy * 1.5
			o.omni_range = l.radius / mapping.ppm
			o.position = mapping.to_world(l.global_position, 1.2)
			_content.add_child(o)
			lights += 1
	if art_style:
		art_style.apply(_content, true)
		if overlay:
			overlay.material_override = _overlay_material()
	_world.add_child(_content)
	_bounds = _room_bounds(built)
	if room_scene_path or shown_baked:
		_bounds = _collision_bounds(_room)
		if _bounds.size == Vector2.ZERO:
			_bounds = _scene_bounds(built)
	# It cuts the scene along a straight play plane.
	_make.visible = not room_scene_path.is_empty() and not mapping.has_bends()
	_clips_button.visible = animations != null and not animations.clips().is_empty()
	var what := "%s's own 3D scene" % room_scene_path.get_file() if room_scene_path else "%d pieces of ground" % int(built.get_meta(&"mds25d_pieces", 0))
	var clip_count := animations.clips().size() if animations else 0
	_info.text = "%s, %d props, %d objects, %d lights%s%s%s" % [what,
		props.get_child_count() if props else 0, objects, lights, ", on a ring" if ring > 0.0 else ", a depth path" if mapping.has_bends() else "",
		", %d animations" % clip_count if clip_count > 0 else "", note]
	biomes.refresh()
	_retune()

## Makes the shown room's 2D collision from its own 3D scene ([method MDS25DMeshCollision.polygons]),
## one body in place of the one made before. With [param undo] (the editor's
## EditorUndoRedoManager) it is one undoable action. Returns {solids, platforms, open, source},
## empty when the room has no 3D scene shown.
func make_collision(undo: Object = null) -> Dictionary:
	if room_scene_path.is_empty() or not _room or not is_instance_valid(_room) or not _room is Node2D:
		return {}
	var scene := load(room_scene_path) as PackedScene
	var got := MDS25DMeshCollision.polygons(scene, mapping.ppm)
	var old := MDS25DMeshCollision.body_of(_room)
	var body: StaticBody2D = null
	if not got.solids.is_empty() or not got.platforms.is_empty():
		body = MDS25DMeshCollision.make_body(got.solids, got.platforms)
	if undo:
		undo.create_action("Make collision from the room's 3D scene")
		undo.add_do_method(self, &"_swap_body", _room, body, old)
		undo.add_undo_method(self, &"_swap_body", _room, old, body)
		if body:
			undo.add_do_reference(body)
		if old:
			undo.add_undo_reference(old)
		undo.commit_action()
	else:
		_swap_body(_room, body, old)
		if old:
			old.queue_free()
	var out := {"solids": got.solids.size(), "platforms": got.platforms.size(), "open": got.open, "source": got.source}
	_info.text = ("Made collision from %s: %d solid, %d one-way%s." % [room_scene_path.get_file(), out.solids, out.platforms, ", %d pieces left out (not closed)" % out.open if out.open > 0 else ""]) if body else "Nothing in %s crosses the play plane: no collision made." % room_scene_path.get_file()
	request_rebuild()
	return out

## Puts [param show] (a body, or null) in [param room] in place of [param hide].
func _swap_body(room: Node, show: Node, hide: Node) -> void:
	if hide and hide.get_parent() == room:
		room.remove_child(hide)
	if show and not show.get_parent():
		room.add_child(show, true)
		_own_all(show, room)
	request_rebuild()

static func _own_all(n: Node, owner: Node) -> void:
	n.owner = owner
	for c in n.get_children():
		_own_all(c, owner)

## What collides in [param room], drawn on the play plane through [param map]: each shape filled
## see-through and outlined, solid ground in [constant SOLID_COLOR], one-way platforms in
## [constant PLATFORM_COLOR], in front of everything (null when nothing collides).
static func collision_overlay(room: Node, map: MDS25DMapping) -> MeshInstance3D:
	var shapes := MDS25DRoomBuilder.collect(room)
	if shapes.is_empty():
		return null
	var fill := SurfaceTool.new()
	fill.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	for s: Dictionary in shapes:
		var poly: PackedVector2Array = s.polygon
		if poly.size() < 3:
			continue
		var col := PLATFORM_COLOR if s.kind == MDS25DRoomBuilder.PLATFORM else SOLID_COLOR
		var tris := Geometry2D.triangulate_polygon(poly)
		for i in tris:
			fill.set_color(Color(col, 0.3))
			fill.add_vertex(map.to_world(poly[i], 0.05))
		for i in poly.size():
			lines.set_color(Color(col, 1.0))
			lines.add_vertex(map.to_world(poly[i], 0.05))
			lines.set_color(Color(col, 1.0))
			lines.add_vertex(map.to_world(poly[(i + 1) % poly.size()], 0.05))
	var mesh := fill.commit()
	lines.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "Collision"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _overlay_material()
	return mi

static func _overlay_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.render_priority = 10
	return m

var _mark: MeshInstance3D

## Draws a frame round the piece [param p] (one of [member pieces]; {}: none).
func mark_piece(p: Dictionary) -> void:
	if _mark and is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null
	if p.is_empty() or not _content:
		return
	var c := piece_corners(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	st.set_color(PLATFORM_COLOR)
	for i in 8:
		for bit: int in [1, 2, 4]:
			if i & bit == 0:
				st.add_vertex(c[i])
				st.add_vertex(c[i | bit])
	_mark = MeshInstance3D.new()
	_mark.name = "Chosen"
	_mark.mesh = st.commit()
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.material_override = _overlay_material()
	_content.add_child(_mark)

## The corners of the box round piece [param p] in 3D, where its change put it.
func piece_corners(p: Dictionary) -> PackedVector3Array:
	var r: Rect2 = p.rect
	var span: Vector2 = p.span
	var out := PackedVector3Array()
	for i in 8:
		var at := Vector2(r.end.x if i & 1 else r.position.x, r.end.y if i & 2 else r.position.y)
		out.append((p.delta as Transform3D) * mapping.to_world(at, span.y if i & 4 else span.x))
	return out

## The piece drawn at [param at] in the picture, the nearest one ({}: none).
func piece_at(at: Vector2) -> Dictionary:
	var best := {}
	var near := -INF
	var small := INF
	for p: Dictionary in pieces:
		if p.edit and (p.edit as MDS25DPieceEdit).hidden:
			continue
		var corners := piece_corners(p)
		var pts := PackedVector2Array()
		var front := -INF
		for c in corners:
			if camera.is_position_behind(c):
				pts.clear()
				break
			pts.append(camera.unproject_position(c))
			front = maxf(front, (camera.global_transform.affine_inverse() * c).z)
		if pts.is_empty() or not Geometry2D.is_point_in_polygon(at, Geometry2D.convex_hull(pts)):
			continue
		var area := MDS25DRoomBuilder._rect(pts).get_area()
		if front > near + 0.01 or (front > near - 0.01 and area < small):
			best = p
			near = maxf(front, near)
			small = area
	return best

func _on_picture_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if not mb or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if shown_baked:
		biomes._say("This room is baked: Unbake it, or untick Room's 3D scene, to change its pieces.")
		return
	var p := piece_at(mb.position)
	biomes.pieces.pick(str(p.get("id", "")))

## The room's place in 2D px from a 3D scene's bounds.
func _scene_bounds(n: Node3D) -> Rect2:
	var a := n.transform * MDS25DShapes.bounds_of(n)
	if not a.has_volume() and a.size.x <= 0.0:
		return Rect2()
	return Rect2(a.position.x * mapping.ppm, -a.end.y / mapping.stretch() * mapping.ppm, a.size.x * mapping.ppm, a.size.y / mapping.stretch() * mapping.ppm)

## The 2D extent of what collides in [param room], in pixels (empty when nothing collides).
static func _collision_bounds(room: Node) -> Rect2:
	var r := Rect2()
	var first := true
	for s: Dictionary in MDS25DRoomBuilder.collect(room):
		for p: Vector2 in s.polygon:
			if first:
				r = Rect2(p, Vector2.ZERO)
				first = false
			else:
				r = r.expand(p)
	return r

func _room_bounds(built: Node3D) -> Rect2:
	var r := Rect2()
	var first := true
	for c in built.get_children():
		if c is MeshInstance3D and c.name != &"BackWall":
			var a := (c as MeshInstance3D).mesh.get_aabb()
			var px := Rect2(a.position.x * mapping.ppm, -a.end.y / mapping.stretch() * mapping.ppm, a.size.x * mapping.ppm, a.size.y / mapping.stretch() * mapping.ppm)
			r = px if first else r.merge(px)
			first = false
	return r

func _process(_delta: float) -> void:
	var still := not is_visible_in_tree() or not _animate.button_pressed
	if _content and is_instance_valid(_content) and (still != _still or _content != _still_content):
		_still = still
		_still_content = _content
		for a in _content.find_children("*", "", true, false):
			if a is MDS25DSceneAnimations:
				(a as MDS25DSceneAnimations).paused = still
	if is_visible_in_tree() and _follow.button_pressed:
		_place_camera()

## Places the camera: on the 2D editor's view, or framing the whole room.
func _place_camera() -> void:
	var screen := Vector2(viewport.size)
	if screen.x <= 0.0 or screen.y <= 0.0:
		return
	var xf := Transform2D.IDENTITY
	var vp2d: Viewport = EditorInterface.get_editor_viewport_2d() if Engine.is_editor_hint() and _follow.button_pressed else null
	if vp2d:
		var src := vp2d.get_visible_rect().size
		var k := screen.y / maxf(src.y, 1.0)
		xf = Transform2D.IDENTITY.scaled(Vector2(k, k)) * vp2d.global_canvas_transform
		xf.origin += (screen - src * k) * 0.5
	elif _bounds.has_area():
		var z := minf(screen.x / _bounds.size.x, screen.y / _bounds.size.y) * 0.9
		xf = Transform2D(0.0, Vector2(z, z), 0.0, screen * 0.5 - _bounds.get_center() * z)
	camera.sync_to(xf, screen)
