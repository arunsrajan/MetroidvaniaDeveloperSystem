@tool
class_name MDSRenderingTools
extends RefCounted
## The editor's Rendering menu for MDS-SRP (Project > Tools > MDS Rendering, and the MetDevSys
## panel's Scenes > Rendering): layer names, putting the selection on the render layers, and adding
## a pipeline, a god-ray source, a distortion mask, lights, Look volumes, water and dust to the
## open scene; depth bands, actors and wind sway for the selection. Scene changes undo with
## Ctrl+Z.

enum Item { SETUP_LAYER_NAMES, MARK_WORLD, MARK_EMISSIVE, MARK_GLOW_ONLY, MARK_DISTORTION, ADD_PIPELINE, ADD_GOD_RAYS, ADD_DISTORTION_MASK, ADD_ZONE, MARK_OUTLINE, ADD_EFFECT_HOOKS,
	MARK_FAR, MARK_NEAR, MARK_BAND_WORLD, MARK_ACTOR, MARK_SWAY, ADD_LIGHT, ADD_LIGHT_SHAPE, ADD_VOLUME, ADD_WATER, ADD_DUST,
	MARK_GLOW, MAKE_GLOW_MASK, MARK_NORMAL }
## Items that change the selection, listed together after the first marks.
const SELECTION_ITEMS := [Item.MARK_FAR, Item.MARK_NEAR, Item.MARK_BAND_WORLD, Item.MARK_ACTOR, Item.MARK_SWAY, Item.MARK_GLOW, Item.MAKE_GLOW_MASK, Item.MARK_NORMAL]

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
	Item.MARK_FAR: "Selection: far band (depth of field)",
	Item.MARK_NEAR: "Selection: near band (foreground)",
	Item.MARK_BAND_WORLD: "Selection: back to the world band",
	Item.MARK_ACTOR: "Selection: actor (rim light)",
	Item.MARK_SWAY: "Selection: sways in wind",
	Item.ADD_LIGHT: "Add light",
	Item.ADD_LIGHT_SHAPE: "Add light shape",
	Item.ADD_VOLUME: "Add Look volume",
	Item.ADD_WATER: "Add water surface",
	Item.ADD_DUST: "Add dust motes",
	Item.MARK_GLOW: "Selection: glow (per object)",
	Item.MAKE_GLOW_MASK: "Selection: make glow masks",
	Item.MARK_NORMAL: "Selection: normal map (per object)",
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
	Item.ADD_EFFECT_HOOKS: "Adds an MDSScreenEffectsHooks to the game scene: a red pulse when the player is hurt, a heartbeat at low health, grey on death, an impact when a boss fight starts, a streak on a dash, a burst when an ability is gained",
	Item.MARK_FAR: "The selected nodes and everything under them are distant background (layer 5): a Look with a depth composite pass blurs and fogs them",
	Item.MARK_NEAR: "The selected nodes and everything under them are foreground in front of the gameplay (layer 6): blurred, darkened to silhouettes, blocking light shafts",
	Item.MARK_BAND_WORLD: "The selected nodes leave the far / near band and draw with the world again (layer 1)",
	Item.MARK_ACTOR: "The selected nodes and everything under them are actors (layer 9): rim light and actor outlines. The player, enemies and NPCs are tagged by the pipeline anyway",
	Item.MARK_SWAY: "Puts the wind sway shader on the selected sprites and shapes: their top sways in the Look's wind and bends away from the player",
	Item.ADD_LIGHT: "Adds an MDSLight: lights the world with a Look that has a light pass; a lantern, a glowing seed",
	Item.ADD_LIGHT_SHAPE: "Adds an MDSLightShape: a polygon of light (a window's glow, a beam)",
	Item.ADD_VOLUME: "Adds an MDSLookVolume: blends a Look override in as the camera comes near (a misty marsh, a withered grove)",
	Item.ADD_WATER: "Adds an MDSWaterSurface: reflection, refraction, ripples and caustics with a Look that has a water pass",
	Item.ADD_DUST: "Adds MDSDustMotes: dust that sparkles only where light falls on it (needs an atmosphere pass)",
	Item.MARK_GLOW: "Adds an MDSGlow under the selected sprites and tile layers: their glowing parts (a glow mask, else the brightest pixels) bloom, and the rest stays as painted. Without a pipeline it still glows, softer",
	Item.MAKE_GLOW_MASK: "Writes a glow mask beside the sheets of the selected sprites and tile layers (<sheet>_glow.png, keeping the brightest pixels) for you to paint over. Existing masks are kept",
	Item.MARK_NORMAL: "Adds an MDSNormalMap under the selected sprites and tile layers: lamps light the side facing them (a light pass with normal mapping). Uses <sheet>_n.png if there is one, else a sprite's shape is made from its art",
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
		if item in SELECTION_ITEMS:
			continue # listed after the outline
		if item == Item.ADD_LIGHT:
			menu.add_separator()
		menu.add_item(LABELS[item], item)
		if item == Item.MARK_DISTORTION:
			menu.add_item(LABELS[Item.MARK_OUTLINE], Item.MARK_OUTLINE)
			menu.set_item_tooltip(menu.get_item_index(Item.MARK_OUTLINE), TIPS[Item.MARK_OUTLINE])
			for extra: int in SELECTION_ITEMS:
				menu.add_item(LABELS[extra], extra)
				menu.set_item_tooltip(menu.get_item_index(extra), TIPS[extra])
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
		Item.MARK_FAR:
			said = _change_selection(func(ci: CanvasItem) -> void: MDSRenderLayers.set_band(ci, MDSRenderLayers.FAR), "in the far band")
		Item.MARK_NEAR:
			said = _change_selection(func(ci: CanvasItem) -> void: MDSRenderLayers.set_band(ci, MDSRenderLayers.NEAR), "in the near band")
		Item.MARK_BAND_WORLD:
			said = _change_selection(func(ci: CanvasItem) -> void: MDSRenderLayers.set_band(ci, MDSRenderLayers.WORLD), "back in the world")
		Item.MARK_ACTOR:
			said = _change_selection(func(ci: CanvasItem) -> void: MDSRenderLayers.mark_actor(ci), "actors")
		Item.MARK_SWAY:
			said = _sway_selection()
		Item.MARK_GLOW:
			said = _glow_selection()
		Item.MAKE_GLOW_MASK:
			said = _make_masks()
		Item.MARK_NORMAL:
			said = _normal_selection()
		Item.ADD_LIGHT:
			said = _add(MDSLight.new(), "an MDSLight", "Light")
		Item.ADD_LIGHT_SHAPE:
			var ls := MDSLightShape.new()
			ls.polygon = PackedVector2Array([Vector2(-40, -60), Vector2(40, -60), Vector2(80, 60), Vector2(-80, 60)])
			said = _add(ls, "an MDSLightShape", "LightShape")
		Item.ADD_VOLUME:
			var v := MDSLookVolume.new()
			v.override = MDSLooks.resolve_override("withered")
			said = _add(v, "an MDSLookVolume (withered)", "LookVolume")
		Item.ADD_WATER:
			said = _add(MDSWaterSurface.new(), "an MDSWaterSurface", "Water")
		Item.ADD_DUST:
			said = _add(MDSDustMotes.new(), "MDSDustMotes", "DustMotes")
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

## Runs [param change] on each selected CanvasItem (it may change the visibility layers of the
## item, its children and its parents), as one undoable action.
static func _change_selection(change: Callable, what: String) -> String:
	var items: Array[CanvasItem] = []
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is CanvasItem:
			items.append(n)
	if items.is_empty():
		return "Select CanvasItems (sprites, shapes) first."
	var changes := layer_changes(items, change)
	if undo:
		undo.create_action("MDS Rendering: %s" % what)
		for ci: CanvasItem in changes:
			undo.add_do_property(ci, &"visibility_layer", changes[ci][1])
			undo.add_undo_property(ci, &"visibility_layer", changes[ci][0])
		undo.commit_action()
	return "%d node(s) %s (%d visibility layer(s) changed)." % [items.size(), what, changes.size()]

## Runs [param change] on [param items] and returns what changed: CanvasItem -> [before, after]
## for every CanvasItem under them and above them whose visibility layer moved.
static func layer_changes(items: Array[CanvasItem], change: Callable) -> Dictionary:
	var watched: Array[CanvasItem] = []
	for ci in items:
		for n in [ci] + ci.find_children("*", "CanvasItem", true, false):
			if not watched.has(n):
				watched.append(n)
		var p := ci.get_parent()
		while p is CanvasItem:
			if not watched.has(p):
				watched.append(p)
			p = p.get_parent()
	var before := {}
	for ci in watched:
		before[ci] = ci.visibility_layer
	for ci in items:
		change.call(ci)
	var out := {}
	for ci in watched:
		if ci.visibility_layer != before[ci]:
			out[ci] = [before[ci], ci.visibility_layer]
	return out

static func _sway_selection() -> String:
	var items: Array[CanvasItem] = []
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is CanvasItem:
			items.append(n)
	if items.is_empty():
		return "Select sprites or shapes first."
	if undo:
		undo.create_action("MDS Rendering: sway in wind")
	for ci in items:
		var old := ci.material
		var m := MDSWind.make_sway(ci)
		ci.material = old
		if undo:
			undo.add_do_property(ci, &"material", m)
			undo.add_undo_property(ci, &"material", old)
		else:
			ci.material = m
	if undo:
		undo.commit_action()
	return "%d node(s) sway in the Look's wind (their own material was replaced)." % items.size()

static func _glow_targets() -> Array[CanvasItem]:
	var items: Array[CanvasItem] = []
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is Sprite2D or n is AnimatedSprite2D or n is TileMapLayer:
			items.append(n)
	return items

static func _glow_selection() -> String:
	var root := EditorInterface.get_edited_scene_root()
	var items: Array[CanvasItem] = []
	for ci in _glow_targets():
		if ci.find_children("*", "MDSGlow", false, false).is_empty():
			items.append(ci)
	if items.is_empty() or not root:
		return "Select sprites or tile layers without a glow first."
	if undo:
		undo.create_action("MDS Rendering: glow")
	for ci in items:
		var g := MDSGlow.new()
		g.name = "Glow"
		g.profile = MDSGlowProfile.preset("environment")
		if undo:
			undo.add_do_method(ci, &"add_child", g, true)
			undo.add_do_method(g, &"set_owner", root)
			undo.add_do_reference(g)
			undo.add_undo_method(ci, &"remove_child", g)
		else:
			ci.add_child(g, true)
			g.owner = root
	if undo:
		undo.commit_action()
	return "%d node(s) glow (Glow under each: pick its profile, or paint a glow mask)." % items.size()

static func _normal_selection() -> String:
	var root := EditorInterface.get_edited_scene_root()
	var items: Array[CanvasItem] = []
	for ci in _glow_targets():
		if ci.find_children("*", "MDSNormalMap", false, false).is_empty():
			items.append(ci)
	if items.is_empty() or not root:
		return "Select sprites or tile layers without a normal map first."
	if undo:
		undo.create_action("MDS Rendering: normal map")
	for ci in items:
		var nm := MDSNormalMap.new()
		nm.name = "NormalMap"
		if undo:
			undo.add_do_method(ci, &"add_child", nm, true)
			undo.add_do_method(nm, &"set_owner", root)
			undo.add_do_reference(nm)
			undo.add_undo_method(ci, &"remove_child", nm)
		else:
			ci.add_child(nm, true)
			nm.owner = root
	if undo:
		undo.commit_action()
	return "%d node(s) are shaded by lights (turn on normal mapping in the Look's light pass)." % items.size()

static func _make_masks() -> String:
	var sheets := {}
	for ci in _glow_targets():
		var threshold := 0.75
		for g in ci.find_children("*", "MDSGlow", false, false):
			threshold = (g as MDSGlow).get_profile().bright_threshold
		for sheet in MDSGlow.sheets_of(ci):
			sheets[sheet] = threshold
	if sheets.is_empty():
		return "Select sprites or tile layers first."
	var made: PackedStringArray = []
	for sheet: Texture2D in sheets:
		var path := MDSGlow.mask_path(sheet)
		if path.is_empty() or ResourceLoader.exists(path) or FileAccess.file_exists(path):
			continue
		var img := sheet.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		if MDSGlow.mask_image(img, sheets[sheet]).save_png(path) == OK:
			made.append(path.get_file())
	if made.is_empty():
		return "Every selected sheet has a glow mask already."
	EditorInterface.get_resource_filesystem().scan()
	return "Wrote %s: paint over them to choose what glows." % ", ".join(made)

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
