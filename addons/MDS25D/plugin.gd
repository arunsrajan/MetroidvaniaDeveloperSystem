@tool
extends EditorPlugin
## MDS 2.5D: an add-on on top of the Metroidvania Developer System. Enabling it adds the MDS25D
## autoload, which gives a game an [MDS25DView] when its world has the 2.5D view turned on.

const AUTOLOAD := "MDS25D"
const AUTOLOAD_PATH := "res://addons/MDS25D/mds25d_runtime.gd"
const MDS_PLUGIN := "MetroidvaniaDeveloperSystem"

func _enable_plugin() -> void:
	if not ProjectSettings.has_setting("autoload/" + AUTOLOAD):
		add_autoload_singleton(AUTOLOAD, AUTOLOAD_PATH)

func _disable_plugin() -> void:
	if ProjectSettings.has_setting("autoload/" + AUTOLOAD):
		remove_autoload_singleton(AUTOLOAD)

func _enter_tree() -> void:
	if not EditorInterface.is_plugin_enabled(MDS_PLUGIN):
		push_warning("MDS 2.5D needs the Metroidvania Developer System add-on: enable it in Project Settings > Plugins.")
