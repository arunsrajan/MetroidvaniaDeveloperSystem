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

func _enable_plugin() -> void:
	if not ProjectSettings.has_setting("autoload/" + AUTOLOAD):
		add_autoload_singleton(AUTOLOAD, AUTOLOAD_PATH)

func _disable_plugin() -> void:
	if ProjectSettings.has_setting("autoload/" + AUTOLOAD):
		remove_autoload_singleton(AUTOLOAD)

func _enter_tree() -> void:
	if not EditorInterface.is_plugin_enabled(MDS_PLUGIN):
		push_warning("MDS 2.5D needs the Metroidvania Developer System add-on: enable it in Project Settings > Plugins.")
	MDSMcpProtocol.register_group(MCP_TOOLS)
	preview = MDS25DPreview.new()
	add_control_to_dock(DOCK_SLOT_RIGHT_BL, preview)
	scene_changed.connect(_on_scene_changed)
	get_undo_redo().version_changed.connect(_on_edited)
	_on_scene_changed(EditorInterface.get_edited_scene_root())

func _exit_tree() -> void:
	MDSMcpProtocol.unregister_group(MCP_TOOLS)
	if get_undo_redo().version_changed.is_connected(_on_edited):
		get_undo_redo().version_changed.disconnect(_on_edited)
	if preview:
		remove_control_from_docks(preview)
		preview.queue_free()
		preview = null

func _on_scene_changed(root: Node) -> void:
	if not preview:
		return
	preview.read_world(_world_of(root))
	preview.show_room(root)

func _on_edited() -> void:
	if preview and preview.is_visible_in_tree():
		preview.show_room(EditorInterface.get_edited_scene_root())

## The world whose room [param root] is, or null.
static func _world_of(root: Node) -> MDSWorld:
	if not root or root.scene_file_path.is_empty():
		return null
	for path in MDSMcpContext.find_worlds():
		var w := MDSWorld.load_world(path)
		if not w.find_room_by_scene(root.scene_file_path).is_empty():
			return w
	return null
