@tool
class_name MDSParallaxContextMenu
extends EditorContextMenuPlugin
## The FileSystem dock's right-click menu: "Import as parallax background..." on a folder (see
## [MDSParallaxImportDialog]) and "Test parallax..." on a scene holding an
## [MDSParallaxBackground] (see [MDSParallaxTester]).

## Gives the Room view when there is one (to show a new background in its Effects list), or null.
var room_view_getter: Callable

var _import: MDSParallaxImportDialog
var _tester: MDSParallaxTester

func _popup_menu(paths: PackedStringArray) -> void:
	if paths.size() != 1:
		return
	var p := paths[0]
	var icon := MDSEnvironment.icon("parallax")
	if DirAccess.dir_exists_absolute(p):
		add_context_menu_item(MDSL10n.t("Import as parallax background..."), func(_paths: Array) -> void: open_import(p), icon)
	elif p.get_extension().to_lower() in ["tscn", "scn"] and holds_parallax(p):
		add_context_menu_item(MDSL10n.t("Test parallax..."), func(_paths: Array) -> void: open_tester(p), icon)

## Whether scene [param path] looks like it holds a parallax background (read from its text, so
## the menu opens fast).
static func holds_parallax(path: String) -> bool:
	if path.get_extension().to_lower() != "tscn":
		return true
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return false
	var head := f.get_buffer(mini(f.get_length(), 4096)).get_string_from_utf8()
	return head.contains("mds_parallax_background.gd")

func _room_view() -> MDSRoomView:
	return room_view_getter.call() as MDSRoomView if room_view_getter.is_valid() else null

func open_import(folder: String) -> void:
	var view := _room_view()
	if not _import:
		_import = MDSParallaxImportDialog.new()
		EditorInterface.get_base_control().add_child(_import)
		_import.imported.connect(func(path: String, test: bool) -> void:
			var v := _room_view()
			if v:
				v.show_parallax_background(path)
			if test:
				open_tester(path))
	_import.open(folder, view.world if view else null, view.room_id if view and view.painter else "")

func open_tester(path: String) -> void:
	if not _tester:
		_tester = MDSParallaxTester.new()
		EditorInterface.get_base_control().add_child(_tester)
	_tester.open_scene(path)

func free_dialogs() -> void:
	for d in [_import, _tester]:
		if is_instance_valid(d):
			d.queue_free()
