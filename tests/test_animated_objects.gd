extends "res://tests/test_case.gd"
## Animated objects (MDSAnimatedProp) and the Room view's Animated tool and layers:
## - the node: it loops its animation frame by frame; it stands on its position (anchor at the
##   bottom middle), mirrored with Flip; its data makes it again;
## - its modes: Always loops whatever passes; When passed through rests on its first frame and
##   animates while the player, an enemy or a boss is in it, ending the round when the last one
##   leaves; Mixed loops and plays its pass animation while something passes through; only the
##   groups it is given set it off, and it says who came in and went out; only a body moving
##   (faster than min_speed) or acting in it sets it off, not one standing still;
## - the animations dialog's document edits one: its rows are idle and pass, not a character's;
## - the painter keeps them in the AnimatedBack and AnimatedForeground groups: added, undone, saved
##   into the scene and read back from it;
## - the Room view: the Animated tool lists the project's *.animated.tres, New... makes one, a click
##   places the one picked in the layer picked, with the mode and the groups picked, Shift+click
##   removes it, the layer, Plays and Passed by pickers change the selected one, and the two layers
##   show and hide them.

const TILES := TMP + "/animated_tiles.tres"
const ROOM := TMP + "/animated_room.tscn"
const BUSH := TMP + "/bush.animated.tres"
const FRAME := Vector2i(16, 32)

var canvas: MDSRoomCanvas
var view: MDSRoomView

func _run() -> void:
	_node()
	_modes()
	_document()
	_painter()
	await _room_view()
	if FileAccess.file_exists(BUSH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BUSH))

## A sheet of four frames 16x32, each of its own color.
static func _sheet() -> MDSSpriteSheet:
	var img := Image.create(FRAME.x * 4, FRAME.y, false, Image.FORMAT_RGBA8)
	for i in 4:
		img.fill_rect(Rect2i(i * FRAME.x, 0, FRAME.x, FRAME.y), Color.from_hsv(i / 4.0, 0.8, 0.9))
	return MDSSpriteSheet.make(ImageTexture.create_from_image(img), FRAME)

## Animations of a bush: idle loops the four frames at 10 fps, pass (its rustle) the last two,
## over and over while something is in it ([param pass_loops]) or once.
static func _animations(pass_loops := true) -> MDSCharacterAnimations:
	var a := MDSCharacterAnimations.new()
	var sheet := _sheet()
	a.sheets = [sheet] as Array[MDSSpriteSheet]
	a.clips = [MDSAnimationClip.make(&"idle", sheet, PackedInt32Array([0, 1, 2, 3]), 10.0, true),
		MDSAnimationClip.make(&"pass", sheet, PackedInt32Array([3, 2]), 10.0, pass_loops)] as Array[MDSAnimationClip]
	return a

func _node() -> void:
	var p := MDSAnimatedProp.new()
	p.random_start = false
	p.animations = _animations()
	check(p.is_usable() and p.get_playing() == &"idle" and p.get_frame() == 0, "it plays its idle loop from the first frame")
	check(p.get_rect() == Rect2(-FRAME.x / 2.0, -FRAME.y, FRAME.x, FRAME.y), "it stands on its position: its box is above it, in the middle (%s)" % p.get_rect())
	check(p.has_point(Vector2(0, -10)) and not p.has_point(Vector2(0, 10)), "a point above its position is on it, one below isn't")
	p.advance(0.1)
	check(p.get_frame() == 1, "a tenth of a second at 10 fps: the next frame")
	p.advance(0.35)
	check(p.get_frame() == 0, "past the last frame it loops (frame %d)" % p.get_frame())
	check(p.get_texture() == p.animations.get_frames().get_frame_texture(&"idle", 0), "it shows the frame's picture")
	p.speed = 2.0
	p.advance(0.1)
	check(p.get_frame() == 2, "twice as fast, two frames in a tenth of a second")
	p.speed = 1.0
	check(p.play_once(&"pass") and p.get_playing() == &"pass" and p.is_passing(), "its pass animation plays")
	check(not p.play_once(&"wave"), "an animation it hasn't isn't played")
	p.advance(0.25)
	check(p.get_playing() == &"idle" and not p.is_passing(), "nothing in it: played once, it is back to its loop")
	# Mirrored, and moved off its middle: the box goes with it.
	p.anchor = Vector2(0.0, 1.0)
	check(p.get_rect() == Rect2(0, -FRAME.y, FRAME.x, FRAME.y), "anchored at the bottom left, it is to the right of its position")
	p.flip_h = true
	check(p.get_rect() == Rect2(-FRAME.x, -FRAME.y, FRAME.x, FRAME.y), "Flip mirrors it")
	# A row of them doesn't move in step: each starts on a frame of its place.
	var starts := {}
	for x in 8:
		var q := MDSAnimatedProp.new()
		q.position = Vector2(x * 37, 0)
		q.animations = p.animations
		starts[q.get_frame()] = true
		q.free()
	check(starts.size() > 1, "random start: a row of them starts on different frames (%d)" % starts.size())
	# Its data makes it again.
	p.position = Vector2(40, 80)
	p.pass_animation = &"shake"
	p.mode = MDSAnimatedProp.Mode.ON_PASS
	p.pass_groups = ["boss"]
	p.set_meta(&"mds_note", "x")
	var copy := MDSAnimatedProp.from_data(p.to_data())
	check(copy.animations == p.animations and copy.position == p.position and copy.flip_h and copy.anchor == p.anchor and copy.pass_animation == &"shake" and copy.get_meta(&"mds_note", "") == "x", "its data makes the same object")
	check(copy.mode == MDSAnimatedProp.Mode.ON_PASS and copy.pass_groups == PackedStringArray(["boss"]), "with its mode and who sets it off")
	var empty := MDSAnimatedProp.new()
	check(not empty.is_usable() and empty.get_rect() == MDSAnimatedProp.PLACEHOLDER, "with no animations it has a placeholder box, to be seen and picked")
	for n: Node in [p, copy, empty]:
		n.free()

## An object in the tree at (100, 100) in [param mode], with [param pass_loops] animations.
func _prop(mode: MDSAnimatedProp.Mode, pass_loops := true) -> MDSAnimatedProp:
	var p := MDSAnimatedProp.new()
	p.random_start = false
	p.animations = _animations(pass_loops)
	p.mode = mode
	p.position = Vector2(100, 100)
	add_child(p)
	return p

## A body of [param group] far from it.
func _body(group: StringName) -> Node2D:
	var b := Node2D.new()
	b.add_to_group(group)
	b.position = Vector2(400, 100)
	add_child(b)
	return b

func _modes() -> void:
	check(MDSAnimatedProp.new().mode == MDSAnimatedProp.Mode.MIXED and MDSAnimatedProp.PASS_GROUPS == PackedStringArray(["player", "enemy", "boss"]), "by default it is Mixed, set off by the player, the enemies and the bosses")
	var player := _body(&"player")
	var enemy := _body(&"enemy")
	var boss := _body(&"boss")
	var bat := _body(&"bat")
	# Always: it loops whatever passes.
	var always := _prop(MDSAnimatedProp.Mode.ALWAYS)
	player.position = Vector2(100, 90)
	always._physics_process(0.016)
	check(always.get_playing() == &"idle" and not always.is_passing() and not always.is_resting(), "Always: the player in it, it goes on looping")
	always.advance(0.1)
	check(always.get_frame() == 1, "and it animates")
	always.free()
	player.position = Vector2(400, 100)
	# When passed through: still until something comes in.
	var still := _prop(MDSAnimatedProp.Mode.ON_PASS)
	var ins: Array = []
	var outs: Array = []
	still.body_passed_in.connect(func(b: Node2D) -> void: ins.append(b))
	still.body_passed_out.connect(func(b: Node2D) -> void: outs.append(b))
	still.update_bodies()
	still.advance(0.5)
	check(still.is_resting() and still.get_frame() == 0 and still.get_playing() == &"idle", "When passed through: nothing in it, it rests on its first frame")
	enemy.position = Vector2(100, 90)
	still.update_bodies()
	check(ins == [enemy] and still.is_passing() and still.get_playing() == &"pass", "an enemy walks in: it plays its pass animation")
	still.advance(0.25)
	check(still.get_playing() == &"pass" and still.is_passing(), "a looping pass animation plays over and over while the enemy is in it")
	enemy.position = Vector2(400, 100)
	still.update_bodies()
	check(outs == [enemy] and still.is_passing(), "the enemy leaves: it ends the round it is on")
	still.advance(0.25)
	check(still.is_resting() and still.get_frame() == 0, "then rests again")
	bat.position = Vector2(100, 90)
	still.update_bodies()
	check(still.is_resting() and ins.size() == 1, "a body of no group of its doesn't set it off")
	bat.position = Vector2(400, 100)
	still.pass_groups = ["player"]
	boss.position = Vector2(100, 90)
	still.update_bodies()
	check(still.is_resting(), "set off by the player only, a boss passing leaves it still")
	boss.position = Vector2(400, 100)
	still.free()
	# When passed through with no pass animation: it plays its idle animation then.
	var plain := _prop(MDSAnimatedProp.Mode.ON_PASS)
	plain.pass_animation = &"none"
	boss.position = Vector2(100, 90)
	plain.update_bodies()
	check(plain.get_playing() == &"idle" and plain.is_passing(), "with no pass animation, its idle animation plays while a boss passes")
	plain.free()
	boss.position = Vector2(400, 100)
	# Mixed: loops, the pass animation while something passes.
	var mixed := _prop(MDSAnimatedProp.Mode.MIXED, false)
	mixed.update_bodies()
	mixed.advance(0.1)
	check(mixed.get_playing() == &"idle" and mixed.get_frame() == 1 and not mixed.is_resting(), "Mixed: nothing in it, it loops")
	player.position = Vector2(100, 90)
	mixed.update_bodies()
	check(mixed.get_playing() == &"pass", "the player passes: its pass animation")
	mixed.advance(0.25)
	check(mixed.get_playing() == &"idle", "a pass animation that doesn't loop plays once, the player still in it, then the loop")
	mixed.update_bodies()
	check(mixed.get_playing() == &"idle", "staying in it doesn't set it off again")
	player.position = Vector2(400, 100)
	mixed.update_bodies()
	player.position = Vector2(100, 90)
	mixed.update_bodies()
	check(mixed.get_playing() == &"pass", "coming back does")
	enemy.position = Vector2(100, 95)
	mixed.update_bodies()
	check(mixed.get_bodies_inside().size() == 2, "it knows who is in it (%d)" % mixed.get_bodies_inside().size())
	mixed.free()
	for b: Node in [player, enemy, boss, bat]:
		b.free()
	_moving()

## Only a body moving or acting in it sets it off; standing still in it doesn't.
func _moving() -> void:
	var p := _prop(MDSAnimatedProp.Mode.ON_PASS, false)
	var script := GDScript.new()
	script.source_code = "extends Node2D
var acting := false
func mds_is_acting() -> bool:
	return acting
"
	script.reload()
	var body := Node2D.new()
	body.set_script(script)
	body.add_to_group(&"player")
	body.position = Vector2(100, 90)
	add_child(body)
	p.update_bodies(0.1)
	check(p.is_active() and p.is_passing(), "the player comes in: it moved in, it sets it off")
	p.advance(0.25)
	check(p.is_resting(), "a pass animation that doesn't loop plays once")
	for i in 3:
		p.update_bodies(0.1)
		p.advance(0.1)
	check(not p.is_active() and p.is_resting(), "standing still in it: nothing plays")
	body.position = Vector2(101, 90)
	p.update_bodies(0.1)
	check(p.is_resting(), "creeping slower than min_speed (10 px/s): nothing either")
	body.position = Vector2(105, 90)
	p.update_bodies(0.1)
	check(p.is_active() and p.is_passing(), "walking in it (40 px/s): it plays")
	p.advance(0.25)
	p.update_bodies(0.1)
	check(p.is_resting(), "stopped again, it rests once its round is over")
	body.set(&"acting", true)
	p.update_bodies(0.1)
	check(p.is_active() and p.is_passing(), "attacking (or doing a move) standing still in it: it plays")
	body.set(&"acting", false)
	p.advance(0.25)
	# A character's velocity says it moves.
	var runner := CharacterBody2D.new()
	runner.add_to_group(&"enemy")
	runner.position = Vector2(100, 95)
	add_child(runner)
	p.update_bodies(0.1)
	p.advance(0.25)
	p.update_bodies(0.1)
	check(p.is_resting(), "an enemy standing in it, its velocity nil: still")
	runner.velocity = Vector2(120, 0)
	p.update_bodies(0.1)
	check(p.is_passing(), "the enemy runs (velocity 120 px/s): it plays")
	runner.velocity = Vector2.ZERO
	p.advance(0.25)
	# min_speed 0: being in it is enough.
	p.min_speed = 0.0
	var looping := _prop(MDSAnimatedProp.Mode.ON_PASS)
	looping.min_speed = 0.0
	looping.update_bodies(0.1)
	looping.advance(0.25)
	check(looping.is_passing(), "min_speed 0: a body standing in it keeps a looping pass animation going")
	looping.min_speed = 20.0
	looping.update_bodies(0.1)
	looping.advance(0.25)
	check(looping.is_resting(), "min_speed back on: still bodies let it end its round and rest")
	for n: Node in [p, looping, body, runner]:
		n.free()

func _document() -> void:
	var p := MDSAnimatedProp.new()
	var doc := MDSCharacterAnimationDocument.new()
	check(MDSCharacterAnimationDocument.handles(p), "the animations dialog takes animated objects")
	doc.open(p)
	check(doc.is_prop(), "as an object, not a character")
	var keys := doc.row_keys()
	check(keys.size() >= 2 and keys[0] == &"idle" and keys[1] == &"pass" and not &"run" in keys, "its rows are idle and pass, not a character's states (%s)" % [keys])
	check(doc.body_size() == MDSAnimatedProp.PLACEHOLDER.size, "with no art yet its box is a placeholder's")
	var sheet := doc.add_sheet(_sheet().texture, FRAME)
	check(sheet != null and p.animations != null, "a spritesheet added gives it animations")
	check(doc.set_frames(&"idle", sheet, PackedInt32Array([0, 1, 2])) and p.is_usable(), "the frames of idle picked from the sheet: it shows them")
	doc.set_frames(&"pass", sheet, PackedInt32Array([3]))
	check(p.animations.get_clip(&"pass").loop, "pass loops: it plays over and over while something is in it")
	check(doc.body_size() == Vector2(FRAME), "its box is its art's (%s)" % doc.body_size())
	# Its history holds the edits (and the art): let go of it.
	(doc.undo as UndoRedo).free()
	p.free()

func _painter() -> void:
	var ts := MDSTilesetFactory.get_or_create(TILES)
	var root := Node2D.new()
	root.name = "AnimatedRoom"
	var terrain := TileMapLayer.new()
	terrain.name = "Terrain"
	terrain.tile_set = ts
	root.add_child(terrain)
	save_scene(root, ROOM)
	root.free()
	var a := _animations()
	check(ResourceSaver.save(a, BUSH) == OK, "the bush's animations saved as a file")
	a.take_over_path(BUSH)
	var painter := MDSRoomPainter.open(ROOM)
	var back := painter.add_animated(a, Vector2(200, 300))
	check(back.get_parent().name == &"AnimatedBack" and back.name == &"Bush1", "added to the background layer, named after its file (%s)" % back.name)
	check(painter.items_root.get_node("AnimatedBack").z_index < painter.layers["Terrain"].z_index, "the background layer is behind the terrain")
	painter.checkpoint()
	var fore := painter.add_animated(a, Vector2(500, 300), Vector2(2, 2), "AnimatedForeground")
	fore.flip_h = true
	check(painter.items_root.get_node("AnimatedForeground").z_index > painter.items_root.get_node("StampsForeground").z_index, "the foreground layer is in front of everything")
	check(painter.animated_at(Vector2(500, 290)) == [fore], "it is found at a point on it")
	check(MDSRoomLayers.of_item(back) == "animated_back" and MDSRoomLayers.of_item(fore) == "animated_fore", "each is of its layer")
	check(painter.item_at(Vector2(200, 290)) == back, "Select picks it")
	painter.undo()
	check(painter.items("AnimatedForeground").is_empty() and painter.items("AnimatedBack").size() == 1, "undo takes the new one out")
	painter.redo()
	var again: Array = painter.items("AnimatedForeground")
	check(again.size() == 1 and (again[0] as MDSAnimatedProp).flip_h and (again[0] as MDSAnimatedProp).scale == Vector2(2, 2), "redo brings it back as it was")
	check(painter.save() == OK, "saved")
	var scene := (load_fresh(ROOM) as PackedScene).instantiate()
	var saved := scene.get_node_or_null("AnimatedForeground/Bush1") as MDSAnimatedProp
	check(saved != null and saved.animations and saved.animations.resource_path == BUSH and saved.flip_h, "the scene has it, with its animations file")
	check(scene.get_node_or_null("AnimatedBack/Bush1") is MDSAnimatedProp, "and the one behind the terrain")
	check(MDSRoomObjects.objects(scene).filter(func(n: Node) -> bool: return n is MDSAnimatedProp).is_empty(), "they are scenery, not objects the dressing tools move")
	scene.free()
	var reopened := MDSRoomPainter.open(ROOM)
	check(reopened.items("AnimatedBack").size() == 1 and reopened.items("AnimatedForeground").size() == 1, "opened again, the Room view has them back")
	check(not reopened.dirty and reopened.save() == OK, "unchanged, it saves the same")
	for pt: MDSRoomPainter in [painter, reopened]:
		for l: Node in pt.layers.values() + pt.blockout.values():
			l.free()
		pt.items_root.free()
		pt.root.free()

func _room_view() -> void:
	var world := MDSWorld.new()
	world.path = TMP + "/animated.mdsworld.json"
	world.add_room("Grove", Rect2(0, 0, 1152, 648))
	world.set_room_scene("Grove", ROOM)
	view = MDSRoomView.new()
	view.size = Vector2(1300, 800)
	add_child(view)
	await get_tree().process_frame
	check(view.open_room(world, "Grove").is_empty(), "the Room view opens the room")
	canvas = view.canvas
	canvas.zoom = 1.0
	canvas.pan = Vector2.ZERO
	canvas._apply_view()
	check(view.layer_checks.has("animated_back") and view.layer_checks.has("animated_fore"), "the Layers list has Animated (background) and Animated (foreground)")
	view.set_tool(MDSRoomCanvas.Tool.ANIMATED)
	check(view.tool_buttons[MDSRoomCanvas.Tool.ANIMATED].button_pressed and view.tool_buttons[MDSRoomCanvas.Tool.ANIMATED].text.contains("Animated"), "there is an Animated tool")
	check(view._animated_row.visible and view.animated_flip_check.visible and view.size_spin.visible and view.layer_opt.item_count == 2, "it has New... and Edit..., Flip, a size and the two layers")
	var listed := view._animated_list.map(func(a: MDSCharacterAnimations) -> String: return a.resource_path)
	check(BUSH in listed, "it lists the project's animated objects (%s)" % [listed])
	for i in view.fill_opt.item_count:
		if view._animated_list[view.fill_opt.get_item_id(i)].resource_path == BUSH:
			view.fill_opt.select(i)
			view.fill_opt.item_selected.emit(i)
	check(canvas.animated and canvas.animated.resource_path == BUSH, "picking one in the list picks what a click places")
	check(view.fill_opt.get_item_icon(view.fill_opt.selected) != null, "the list shows its first frame")
	# A click places it, standing there.
	var before := view.painter.items("AnimatedBack").size()
	_click(Vector2(600, 400))
	var placed: Array = view.painter.items("AnimatedBack")
	check(placed.size() == before + 1 and (placed[-1] as MDSAnimatedProp).position == Vector2(600, 400), "a click places it in the background layer, standing on the spot")
	check(canvas.selection == [placed[-1]], "and selects it (its handles resize it)")
	# The layer picker moves the selected one.
	view.layer_opt.select(1)
	view.layer_opt.item_selected.emit(1)
	check(canvas.animated_group == "AnimatedForeground" and view.painter.items("AnimatedForeground").has(placed[-1]), "the Foreground layer picked: the selected one moves there")
	view.painter.undo()
	check(view.painter.items("AnimatedBack").size() == before + 1, "undo puts it back")
	# Shift+click removes the one under the mouse.
	var count := view.painter.items("AnimatedBack").size() + view.painter.items("AnimatedForeground").size()
	_click(Vector2(600, 390), true)
	check(view.painter.items("AnimatedBack").size() + view.painter.items("AnimatedForeground").size() == count - 1, "Shift+click removes it")
	# Flip and size.
	view.animated_flip_check.button_pressed = true
	view.size_spin.value = 150
	view.layer_opt.select(0)
	view.layer_opt.item_selected.emit(0)
	_click(Vector2(300, 400))
	var last: MDSAnimatedProp = view.painter.items("AnimatedBack")[-1]
	check(last.flip_h and last.scale.is_equal_approx(Vector2(1.5, 1.5)), "Flip and Size: placed mirrored, half as big again")
	check(is_equal_approx(canvas.stamp_scale, 1.0), "the stamps' size is their own")
	# Plays and Passed by: for the next ones and the selected one.
	check(view._animated_mode_row.visible and view._animated_who_row.visible and last.mode == MDSAnimatedProp.Mode.MIXED and last.pass_groups == MDSAnimatedProp.PASS_GROUPS, "Plays (Mixed) and Passed by (player, enemies, bosses) are shown, and the one placed has them")
	view.animated_mode_opt.select(MDSAnimatedProp.Mode.ON_PASS)
	view.animated_mode_opt.item_selected.emit(MDSAnimatedProp.Mode.ON_PASS)
	check(last.mode == MDSAnimatedProp.Mode.ON_PASS and canvas.animated_mode == MDSAnimatedProp.Mode.ON_PASS, "When passed through picked: the selected one changes, and the next ones will be so")
	(view.animated_who_checks["boss"] as CheckBox).button_pressed = false
	check(last.pass_groups == PackedStringArray(["player", "enemy"]), "Bosses unticked: bosses no longer set it off (%s)" % [last.pass_groups])
	view.painter.undo()
	check(last.pass_groups == MDSAnimatedProp.PASS_GROUPS or (view.painter.items("AnimatedBack")[-1] as MDSAnimatedProp).pass_groups == MDSAnimatedProp.PASS_GROUPS, "undo takes it back")
	view.set_animated_mode(MDSAnimatedProp.Mode.ALWAYS)
	check(not view._animated_who_row.visible, "Always: nothing sets it off, Passed by is hidden")
	view.set_animated_mode(MDSAnimatedProp.Mode.MIXED)
	_click(Vector2(800, 400))
	var next: MDSAnimatedProp = view.painter.items("AnimatedBack")[-1]
	check(next.mode == MDSAnimatedProp.Mode.MIXED and next.pass_groups == PackedStringArray(["player", "enemy"]), "the next one placed plays as picked")
	# The layers show and hide them.
	view.set_layer_visible("animated_back", false)
	check(not (view.painter.items_root.get_node("AnimatedBack") as CanvasItem).visible, "Animated (background) unticked hides them")
	check(view.painter.animated_at(Vector2(300, 390)).is_empty(), "and a hidden one isn't picked")
	view.set_layer_visible("animated_back", true)
	# Clicking the layer's name points the tools at it.
	view.set_tool(MDSRoomCanvas.Tool.TERRAIN)
	view._point_tools_at("animated_fore")
	check(canvas.tool == MDSRoomCanvas.Tool.ANIMATED and canvas.animated_group == "AnimatedForeground", "a Solo on Animated (foreground) picks the Animated tool on that layer")
	# New... makes a file, lists it and picks it.
	var path := TMP + "/fern.animated.tres"
	var made := view.new_animated_object(TMP + "/fern")
	check(made != null and made.resource_path == path and FileAccess.file_exists(path), "New... writes a *.animated.tres (%s)" % (made.resource_path if made else ""))
	check(canvas.animated == made and made in view._animated_list, "and picks it")
	view.set_tool(MDSRoomCanvas.Tool.ANIMATED)
	check(view.fill_opt.get_item_text(view.fill_opt.selected) == "Fern", "the list names it after its file")
	check(view.save() == OK, "Save")
	view.close_room(false)
	view.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _click(p: Vector2, shift := false) -> void:
	for pressed: bool in [true, false]:
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = pressed
		mb.shift_pressed = shift
		mb.position = canvas.local_to_screen(p)
		canvas._gui_input(mb)
