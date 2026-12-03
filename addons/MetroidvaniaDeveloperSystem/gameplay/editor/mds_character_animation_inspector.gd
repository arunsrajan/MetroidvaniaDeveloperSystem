@tool
class_name MDSCharacterAnimationInspectorPlugin
extends EditorInspectorPlugin
## Inspector plugin for [MDSPlayer] and [MDSEnemy] (bosses too): "Set up animations..." opens the
## [MDSCharacterAnimationDialog]. The Fight editor opens the same dialog ([method open_for]).

static var _dialog: MDSCharacterAnimationDialog

func _can_handle(object: Object) -> bool:
	return MDSCharacterAnimationDocument.handles(object)

func _parse_property(object: Object, _type: Variant.Type, name: String, _hint: PropertyHint, _hint_text: String, _usage: int, _wide: bool) -> bool:
	if name == "animations":
		var button := MDSUi.button("Set up animations...", "Import spritesheets and give each state, move and attack an animation")
		MDSL10n.apply(button)
		button.pressed.connect(func() -> void: open_for(object as Node))
		add_custom_control(button)
	return false

static func open_for(node: Node) -> void:
	if not Engine.is_editor_hint() or not is_instance_valid(node):
		return
	if not is_instance_valid(_dialog):
		_dialog = MDSCharacterAnimationDialog.new()
		EditorInterface.get_base_control().add_child(_dialog)
	_dialog.open(node, EditorInterface.get_editor_undo_redo())

static func free_dialog() -> void:
	if is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null
