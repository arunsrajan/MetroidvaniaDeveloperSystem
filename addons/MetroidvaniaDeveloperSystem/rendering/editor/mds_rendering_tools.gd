@tool
class_name MDSRenderingTools
extends RefCounted
## The editor's Rendering menu for MDS-SRP (Project > Tools > MDS Rendering, and the MetDevSys
## panel's Scenes > Rendering): layer names, putting the selection on the render layers, and adding
## a pipeline, a god-ray source or a distortion mask to the open scene. Scene changes undo with
## Ctrl+Z.

enum Item { SETUP_LAYER_NAMES, MARK_WORLD, MARK_EMISSIVE, MARK_GLOW_ONLY, MARK_DISTORTION, ADD_PIPELINE, ADD_GOD_RAYS, ADD_DISTORTION_MASK, ADD_ZONE, MARK_OUTLINE, ADD_EFFECT_HOOKS }

# l10n: text
const LABELS := {
	Item.SETUP_LAYER_NAMES: "Set up render layer names",
	Item.MARK_WORLD: "Selection: world only",
	Item.MARK_EMISSIVE: "Selection: glowing (world + emissive)",
	Item.MARK_GLOW_ONLY: "Selection: glow only (emissive)",
	Item.MARK_DISTORTION: "Selection: distortion mask",
	Item.MARK_OUTLINE: "Selection: outlined (world + outline)",
	Item.ADD_PIPELINE: "Add pipeline to scene",
	Item.ADD_GOD_RAYS: "Add god-ray source",
	Item.ADD_DISTORTION_MASK: "Add distortion mask",
	Item.ADD_ZONE: "Add Look zone",
	Item.ADD_EFFECT_HOOKS: "Add screen-effect hooks",
}
# l10n: text
const TIPS := {
	Item.SETUP_LAYER_NAMES: "Names the 2D render layers in Project Settings: 1 World, 2 Emissive, 3 Distortion, 4 Outline, 20 UI",
	Item.MARK_WORLD: "The selected nodes draw in the world only (visibility layer 1)",
	Item.MARK_EMISSIVE: "The selected nodes are seen and glow: bloom and light shafts pick them up (layers 1 + 2). Their parents get layer 2 too",
	Item.MARK_GLOW_ONLY: "The selected nodes only glow, unseen themselves (layer 2): a soft light shape",
	Item.MARK_DISTORTION: "The selected nodes are direction maps that bend the picture (layer 3), never seen themselves",
	Item.MARK_OUTLINE: "The selected nodes get a line around them where the Look has an outline pass (storybook): the player, enemies, pickups (layers 1 + 4). Their parents get layer 4 too",
	Item.ADD_PIPELINE: "Adds an MDSPipeline running the default Look to the open scene",
	Item.ADD_GOD_RAYS: "Adds an MDSGodRaySource: light shafts stream from it",
	Item.ADD_DISTORTION_MASK: "Adds an MDSDistortionMask: heat haze, water ripple or a shockwave",
	Item.ADD_ZONE: "Adds an MDSPipelineZone: another Look while the player is inside",
	Item.ADD_EFFECT_HOOKS: "Adds an MDSScreenEffectsHooks to the game scene: a red pulse when the player is hurt, a heartbeat at low health, grey on death, an impact when a boss fight starts",
}

## Set by the plugin.
static var undo: EditorUndoRedoManager

## A menu of the tools, its items' ids in [enum Item]. [param on_done] gets what a tool did.
static func make_menu(on_done := Callable()) -> PopupMenu:
	var menu := PopupMenu.new()
	menu.name = "MDSRendering"
	for item: int in LABELS:
		if item == Item.MARK_OUTLINE:
			continue # listed after the distortion mask
		if item == Item.MARK_WORLD or item == Item.ADD_PIPELINE:
			menu.add_separator()
		menu.add_item(LABELS[item], item)
		if item == Item.MARK_DISTORTION:
			menu.add_item(LABELS[Item.MARK_OUTLINE], Item.MARK_OUTLINE)
			menu.set_item_tooltip(menu.get_item_index(Item.MARK_OUTLINE), TIPS[Item.MARK_OUTLINE])
		menu.set_item_tooltip(menu.get_item_index(item), TIPS[item])
	menu.id_pressed.connect(func(id: int) -> void:
		var said := run(id)
		if on_done.is_valid():
			on_done.call(said))
	return menu

## Runs tool [param item]; returns what it did, for a status line.
static func run(item: int) -> String:
	var said := ""
	match item:
		Item.SETUP_LAYER_NAMES:
			var n := MDSRenderLayers.setup_layer_names(true)
			ProjectSettings.save()
			said = "Named %d 2D render layers: 1 World, 2 Emissive, 3 Distortion, 20 UI." % n
		Item.MARK_WORLD:
			said = _mark(MDSRenderLayers.WORLD, "world only")
		Item.MARK_EMISSIVE:
			said = _mark(MDSRenderLayers.WORLD | MDSRenderLayers.EMISSIVE, "glowing")
		Item.MARK_GLOW_ONLY:
			said = _mark(MDSRenderLayers.EMISSIVE, "glow only")
		Item.MARK_DISTORTION:
			said = _mark(MDSRenderLayers.DISTORTION, "distortion masks")
		Item.MARK_OUTLINE:
			said = _mark(MDSRenderLayers.WORLD | MDSRenderLayers.OUTLINE, "outlined")
		Item.ADD_EFFECT_HOOKS:
			var root := EditorInterface.get_edited_scene_root()
			if root and not root.find_children("*", "MDSScreenEffectsHooks", true, false).is_empty():
				said = "The scene has screen-effect hooks already."
			else:
				said = _add(MDSScreenEffectsHooks.new(), "an MDSScreenEffectsHooks", "ScreenEffectsHooks")
		Item.ADD_PIPELINE:
			var p := MDSPipeline.new()
			p.name = "Pipeline"
			p.asset = MDSLooks.resolve(MDSLooks.DEFAULT)
			said = _add(p, "an MDSPipeline (default Look)")
		Item.ADD_GOD_RAYS:
			said = _add(MDSGodRaySource.new(), "an MDSGodRaySource", "GodRays")
		Item.ADD_DISTORTION_MASK:
			said = _add(MDSDistortionMask.new(), "an MDSDistortionMask", "DistortionMask")
		Item.ADD_ZONE:
			var z := MDSPipelineZone.new()
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(320, 240)
			shape.shape = rect
			shape.name = "Shape"
			said = _add(z, "an MDSPipelineZone", "LookZone", [shape])
	if not said.is_empty():
		print("MDS Rendering: " + said)
	return said

## The layer bits [param bits] on the selected CanvasItems; mask bits also on their parents.
static func _mark(bits: int, what: String) -> String:
	var items: Array[CanvasItem] = []
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is CanvasItem:
			items.append(n)
	if items.is_empty():
		return "Select CanvasItems (sprites, shapes) first."
	var changes := mark_changes(items, bits)
	if undo:
		undo.create_action("MDS Rendering: mark %s" % what)
		for ci: CanvasItem in changes:
			undo.add_do_property(ci, &"visibility_layer", changes[ci])
			undo.add_undo_property(ci, &"visibility_layer", ci.visibility_layer)
		undo.commit_action()
	else:
		for ci: CanvasItem in changes:
			ci.visibility_layer = changes[ci]
	return "%d node(s) %s; %d parent(s) given the mask layers." % [items.size(), what, changes.size() - items.size()]

## What [method _mark] sets: CanvasItem -> visibility_layer, for [param items] and the parents
## that need the mask bits. Stops at the edited scene's root.
static func mark_changes(items: Array[CanvasItem], bits: int) -> Dictionary:
	var out := {}
	for ci in items:
		out[ci] = bits
	var mask_bits := bits & MDSRenderLayers.MASKS
	if mask_bits:
		for ci in items:
			var p := ci.get_parent()
			while p is CanvasItem and not out.has(p):
				var pc := p as CanvasItem
				if pc.visibility_layer & mask_bits != mask_bits:
					out[pc] = pc.visibility_layer | mask_bits
				p = p.get_parent()
	return out

## Adds [param node] (with [param children]) under the selected node, else the scene's root.
static func _add(node: Node, what: String, node_name := "", children: Array = []) -> String:
	var root := EditorInterface.get_edited_scene_root()
	if not root:
		node.free()
		for c: Node in children:
			c.free()
		return "Open a scene first."
	var parent := root
	var sel := EditorInterface.get_selection().get_selected_nodes()
	if sel.size() == 1:
		parent = sel[0]
	if not node_name.is_empty():
		node.name = node_name
	if node is Node2D and parent is CanvasItem:
		(node as Node2D).position = _view_centre(parent as CanvasItem)
	if undo:
		undo.create_action("MDS Rendering: add %s" % what)
		undo.add_do_method(parent, &"add_child", node, true)
		undo.add_do_method(node, &"set_owner", root)
		for c: Node in children:
			undo.add_do_method(node, &"add_child", c, true)
			undo.add_do_method(c, &"set_owner", root)
		undo.add_do_reference(node)
		undo.add_undo_method(parent, &"remove_child", node)
		undo.commit_action()
	else:
		parent.add_child(node, true)
		node.owner = root
		for c: Node in children:
			node.add_child(c, true)
			c.owner = root
	EditorInterface.edit_node(node)
	return "Added %s to %s." % [what, parent.name]

## The middle of the 2D editor's view, in [param parent]'s coordinates.
static func _view_centre(parent: CanvasItem) -> Vector2:
	var vp := EditorInterface.get_editor_viewport_2d()
	if not vp:
		return Vector2.ZERO
	var world := vp.get_canvas_transform().affine_inverse() * (vp.get_visible_rect().size * 0.5)
	return parent.get_global_transform().affine_inverse() * world
