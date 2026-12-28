@tool
extends EditorPlugin
## MDS 2.5D: an add-on on top of the Metroidvania Developer System. Enabling it adds the MDS25D
## autoload, which gives a game an [MDS25DView] when its world has the 2.5D view turned on, the 2.5D
## preview dock (the open room in 3D, [MDS25DPreview]) and MDS 2.5D's tools on MDS's MCP server
## ([MDS25DMcpTools]).

const AUTOLOAD := "MDS25D"
const AUTOLOAD_PATH := "res://addons/MDS25D/mds25d_runtime.gd"
const MDS_PLUGIN := "MetroidvaniaDeveloperSystem"
const MCP_TOOLS := preload("res://addons/MDS25D/mcp/mds25d_mcp_tools.gd")

var preview: MDS25DPreview
var importer: MDS25DSceneImport

func _enable_plugin() -> void:
	if MDS25DWind.add_project_globals():
		ProjectSettings.save()
	if not ProjectSettings.has_setting("autoload/" + AUTOLOAD):
		add_autoload_singleton(AUTOLOAD, AUTOLOAD_PATH)

func _disable_plugin() -> void:
	if ProjectSettings.has_setting("autoload/" + AUTOLOAD):
		remove_autoload_singleton(AUTOLOAD)

func _enter_tree() -> void:
	if not EditorInterface.is_plugin_enabled(MDS_PLUGIN):
		push_warning("MDS 2.5D needs the Metroidvania Developer System add-on: enable it in Project Settings > Plugins.")
	MDSMcpProtocol.register_group(MCP_TOOLS)
	importer = MDS25DSceneImport.new()
	add_scene_post_import_plugin(importer)
	preview = MDS25DPreview.new()
	add_control_to_dock(DOCK_SLOT_RIGHT_BL, preview)
	preview.biomes.undo = get_undo_redo()
	preview.biomes.panel_world = _world_in_panel
	# A room added to a world since its scene was opened is found when the dock is looked at.
	preview.visibility_changed.connect(func() -> void:
		if preview and preview.is_visible_in_tree():
			_on_scene_changed(EditorInterface.get_edited_scene_root()))
	scene_changed.connect(_on_scene_changed)
	get_undo_redo().version_changed.connect(_on_edited)
	_on_scene_changed(EditorInterface.get_edited_scene_root())

func _exit_tree() -> void:
	MDSMcpProtocol.unregister_group(MCP_TOOLS)
	if importer:
		remove_scene_post_import_plugin(importer)
		importer = null
	if get_undo_redo().version_changed.is_connected(_on_edited):
		get_undo_redo().version_changed.disconnect(_on_edited)
	if preview:
		remove_control_from_docks(preview)
		preview.queue_free()
		preview = null

func _on_scene_changed(root: Node) -> void:
	if not preview:
		return
	var world := _world_of(root)
	# The World panel's own copy when it has this world open: the dock's changes are the panel's
	# (its map and its undo see them) and it saves them, so neither writes over the other.
	var panel := _panel()
	preview.save_world = Callable()
	# A platform's or hazard's settings from the dock: one undo step, and the scene is marked unsaved.
	preview.edit_property = func(node: Object, property: String, value: Variant) -> void:
		var ur := get_undo_redo()
		ur.create_action("MDS 2.5D: %s of %s" % [property, node.get(&"name")], UndoRedo.MERGE_ENDS, node)
		ur.add_do_property(node, property, value)
		ur.add_undo_property(node, property, node.get(property))
		ur.commit_action()
	if world and panel and panel.world and panel.world_path == world.path:
		world = panel.world
		preview.save_world = func(_w: Object) -> void: panel.mcp_save_world()
	preview.read_world(world)
	preview.show_room(root)

func _on_edited() -> void:
	if preview and preview.is_visible_in_tree():
		if not preview.world:
			_on_scene_changed(EditorInterface.get_edited_scene_root())
			return
		preview.show_room(EditorInterface.get_edited_scene_root())

## The World panel's copy of the world at [param path] and how to save it: {world, save}; {} when it
## has another one open.
static func _world_in_panel(path: String) -> Dictionary:
	var panel := _panel()
	if panel and panel.world and panel.world_path == path:
		return {"world": panel.world, "save": panel.mcp_save_world}
	return {}

static var _panel_found: MDSWorldPanel

## MDS's World panel, or null.
static func _panel() -> MDSWorldPanel:
	if is_instance_valid(_panel_found):
		return _panel_found
	_panel_found = null
	for n in EditorInterface.get_base_control().find_children("*", "Control", true, false):
		if n is MDSWorldPanel:
			_panel_found = n
			break
	return _panel_found

## The world whose room [param root] is, or null.
static func _world_of(root: Node) -> MDSWorld:
	if not root or root.scene_file_path.is_empty():
		return null
	# The World panel's first: it may hold a room its file doesn't have yet.
	var panel := _panel()
	if panel and panel.world and not panel.world.find_room_by_scene(root.scene_file_path).is_empty():
		return panel.world
	for path in MDSMcpContext.find_worlds():
		var w := MDSWorld.load_world(path)
		if not w.find_room_by_scene(root.scene_file_path).is_empty():
			return w
	return null
