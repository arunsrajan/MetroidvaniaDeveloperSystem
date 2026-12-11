@tool
class_name MDSRenderLayers
extends RefCounted
## The 2D render (visibility) layers MDS-SRP uses, and helpers that put nodes on them.
##
## [b]World[/b] is bit 1, the layer every CanvasItem is on by default, so a game draws through the
## pipeline without retagging anything. [b]Emissive[/b] (bit 2) is what glows: give a sprite bits
## 1 + 2 to see it and make it bloom, bit 2 alone for a glow-only shape. [b]Distortion[/b] (bit 3)
## holds direction maps that bend the image (heat haze, water); never seen themselves.
## [b]Outline[/b] (bit 4) is what an [MDSOutlinePass] draws a line around (the player, enemies,
## pickups): give them bits 1 + 4. [b]UI[/b]
## (bit 20) is what the screen still draws over the pipeline's picture: [MDSPipeline] puts every
## CanvasItem inside a [CanvasLayer] on it for you.
##
## Godot draws a CanvasItem in a viewport only if it [i]and all its parents[/i] share a bit with
## the viewport's cull mask, so a glowing sprite's parents need bit 2 too: [method mark_emissive]
## and [MDSPipeline] add it to them (their own drawing then glows as well: keep glowing things
## under plain Node2D containers).

const WORLD := 1 << 0
const EMISSIVE := 1 << 1
const DISTORTION := 1 << 2
const OUTLINE := 1 << 3
const UI := 1 << 19
## The bits that travel up to a node's parents.
const MASKS := EMISSIVE | DISTORTION | OUTLINE

## Project Settings > Layer Names > 2D Render: index (1-based) -> name.
const NAMES := {1: "World", 2: "Emissive", 3: "Distortion", 4: "Outline", 20: "UI"}

## Writes [constant NAMES] into the project's 2D render layer names (empty ones only, unless
## [param overwrite]). Returns how many were written.
static func setup_layer_names(overwrite := false) -> int:
	var n := 0
	for i: int in NAMES:
		var key := "layer_names/2d_render/layer_%d" % i
		if overwrite or str(ProjectSettings.get_setting(key, "")).is_empty():
			ProjectSettings.set_setting(key, NAMES[i])
			n += 1
	return n

## Seen in the world and glowing (bits 1 + 2), or glowing only.
static func mark_emissive(item: CanvasItem, visible_too := true) -> void:
	item.visibility_layer = (WORLD if visible_too else 0) | EMISSIVE
	carry_to_parents(item)

## A distortion direction map (bit 3 alone): bends what is behind it, never seen itself.
static func mark_distortion(item: CanvasItem) -> void:
	item.visibility_layer = DISTORTION
	carry_to_parents(item)

## Seen in the world with an outline around it (bits 1 + 4), drawn by an [MDSOutlinePass].
static func mark_outline(item: CanvasItem) -> void:
	item.visibility_layer = WORLD | OUTLINE | (item.visibility_layer & EMISSIVE)
	carry_to_parents(item)

## Back on the world layer only.
static func mark_world(item: CanvasItem) -> void:
	item.visibility_layer = WORLD

## Gives [param item]'s CanvasItem parents (up to its canvas) the mask bits it has, so the mask
## layers draw it. Returns how many parents changed.
static func carry_to_parents(item: CanvasItem) -> int:
	var bits := item.visibility_layer & MASKS
	if bits == 0:
		return 0
	var n := 0
	var p := item.get_parent()
	while p is CanvasItem:
		var ci := p as CanvasItem
		if ci.visibility_layer & bits != bits:
			ci.visibility_layer |= bits
			n += 1
		p = p.get_parent()
	return n

## True when [param item] draws on a [CanvasLayer] of its own (a HUD, a menu), not in the world.
static func is_on_canvas_layer(item: CanvasItem) -> bool:
	return item.is_inside_tree() and item.get_canvas_layer_node() != null

## Puts a HUD item on the UI layer (keeping its other bits).
static func mark_ui(item: CanvasItem) -> void:
	item.visibility_layer |= UI
