@tool
class_name MDSCutsceneInspectorPlugin
extends EditorInspectorPlugin
## Inspector plugin for [MDSCutscenePlayer] and [MDSCutsceneTrigger]: a "Preview cutscene" button
## at the top that plays the room from here (as "Play from here" does) and runs the cutscene as
## soon as the room is in, so it can be watched without walking to it. The room must be saved.

const SETTING_WORLD_FILE := "metroidvania_developer_system/world_file"

func _can_handle(object: Object) -> bool:
	return object is MDSCutscenePlayer or object is MDSCutsceneTrigger

func _parse_begin(object: Object) -> void:
	var node := object as Node
	var button := MDSUi.button("Preview cutscene", "Play the room from here and run this cutscene as soon as the room is in")
	MDSL10n.apply(button)
	button.pressed.connect(func() -> void:
		var msg := preview(node)
		if Engine.is_editor_hint() and not msg.is_empty():
			EditorInterface.get_editor_toaster().push_toast(msg))
	add_custom_control(button)
	var c: MDSCutscene = node.get(&"cutscene")
	var root := node.owner if node.owner else node
	if c:
		for p in c.problems(root):
			var l := Label.new()
			l.text = p
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_color_override(&"font_color", Color(1.0, 0.7, 0.4))
			add_custom_control(l)

## What Preview would ask for: {scene_path, uid, layer, position, world, cutscene}, or {"error": why}.
static func request_for(node: Node, world_path := "") -> Dictionary:
	if node == null or node.get(&"cutscene") == null:
		return {"error": "Give it a cutscene first."}
	var root := node.owner if node.owner else null
	if root == null or root.scene_file_path.is_empty():
		return {"error": "Save the room first."}
	var scene_path := root.scene_file_path
	var uid := ""
	var id := ResourceLoader.get_resource_uid(scene_path)
	if id != ResourceUID.INVALID_ID:
		uid = ResourceUID.id_to_text(id)
	var layer := 0
	if not world_path.is_empty() and FileAccess.file_exists(world_path):
		var world := MDSWorld.get_cached(world_path)
		var room := world.find_room_by_scene(scene_path)
		if not room.is_empty():
			layer = world.get_room_layer(room)
	return {
		"scene_path": scene_path,
		"uid": uid,
		"layer": layer,
		"position": start_position(node),
		"world": world_path,
		"cutscene": str(root.get_path_to(node)),
	}

## Where the player starts for a Preview (room pixels): beside a trigger, so walking in doesn't
## start it twice; at the cutscene player's parent otherwise.
static func start_position(node: Node) -> Vector2:
	var root := node.owner as Node2D
	var at: Node2D = node as Node2D if node is Node2D else node.get_parent() as Node2D
	if at == null or root == null:
		return Vector2.ZERO
	var pos := root.to_local(at.global_position)
	if node is MDSCutsceneTrigger:
		pos.x -= (node as MDSCutsceneTrigger).size.x * 0.5 + 48.0
	return pos

## Plays the room with [param node]'s cutscene. Returns a status message.
static func preview(node: Node) -> String:
	var world_path := str(ProjectSettings.get_setting(SETTING_WORLD_FILE, ""))
	var r := request_for(node, world_path)
	if r.has("error"):
		return r.error
	return MDSPlayHere.play(r.scene_path, r.uid, r.layer, r.position, "", r.world, r.cutscene)
