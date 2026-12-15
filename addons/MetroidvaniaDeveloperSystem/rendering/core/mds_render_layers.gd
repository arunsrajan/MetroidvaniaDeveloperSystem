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
## pickups): give them bits 1 + 4.
##
## [b]Depth bands[/b]: [b]Far[/b] (bit 5) is the distant background and [b]Near[/b] (bit 6) the
## foreground in front of the gameplay; an [MDSDepthCompositePass] blurs and fogs them apart from
## the world (depth of field, dark foreground silhouettes). A band [i]replaces[/i] bit 1 (see
## [method set_band]); a Look without band layers draws them in its world layer as before.
## [b]Light[/b] (bit 7) is light, not picture: shapes an [MDSLightPass] adds to the light falling
## on the world. [b]Occluder[/b] (bit 8) casts shadows from lights. [b]Actor[/b] (bit 9) marks the
## player, enemies and NPCs for rim light ([MDSRimLightPass]). [b]Dust[/b] (bit 10) is motes in
## the air an [MDSAtmospherePass] shows only where light falls (shafts, lamps). [b]Normal[/b]
## (bit 11) holds which way surfaces face, drawn by [MDSNormalMap]s, for an [MDSLightPass] with
## normal mapping; never seen itself. [b]UI[/b]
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
const FAR := 1 << 4
const NEAR := 1 << 5
const LIGHT := 1 << 6
const OCCLUDER := 1 << 7
const ACTOR := 1 << 8
const DUST := 1 << 9
const NORMAL := 1 << 10
const UI := 1 << 19
## The depth bands: each replaces the World bit of what is in it.
const BANDS := FAR | NEAR
## The bits that travel up to a node's parents.
const MASKS := EMISSIVE | DISTORTION | OUTLINE | FAR | NEAR | LIGHT | OCCLUDER | ACTOR | DUST | NORMAL

## Project Settings > Layer Names > 2D Render: index (1-based) -> name.
const NAMES := {1: "World", 2: "Emissive", 3: "Distortion", 4: "Outline", 5: "Far", 6: "Near", 7: "Light",
	8: "Occluder", 9: "Actor", 10: "Dust", 11: "Normal", 20: "UI"}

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

## Seen in the world and glowing (bits 1 + 2), or glowing only. Inside a depth band it is seen in
## that band. [param light]: it also lights what is around it (bit 7, for an [MDSLightPass]).
static func mark_emissive(item: CanvasItem, visible_too := true, light := false) -> void:
	item.visibility_layer = (seen_bit_for(item) if visible_too else 0) | EMISSIVE | (LIGHT if light else 0)
	carry_to_parents(item)

## Light, not picture (bit 7 alone): a soft shape an [MDSLightPass] adds to the light falling on
## the world. Never seen itself.
static func mark_light(item: CanvasItem) -> void:
	item.visibility_layer = LIGHT
	carry_to_parents(item)

## Casts shadows from lights with shadows on (bit 8), keeping its other bits (it is still seen).
static func mark_occluder(item: CanvasItem) -> void:
	item.visibility_layer |= OCCLUDER
	carry_to_parents(item)

## Dust in the air (bit 10 alone): not seen itself, but an [MDSAtmospherePass] shows it where
## light falls on it ([MDSDustMotes]).
static func mark_dust(item: CanvasItem) -> void:
	item.visibility_layer = DUST
	carry_to_parents(item)

## An actor (the player, an enemy, an NPC): it and every CanvasItem under it get bit 9, for rim
## light and outlines that read the actor layer.
static func mark_actor(item: CanvasItem) -> int:
	var n := _add_bit_below(item, ACTOR)
	carry_to_parents(item)
	return n

static func _add_bit_below(item: CanvasItem, bit: int) -> int:
	var n := 0
	if item.visibility_layer & bit == 0:
		item.visibility_layer |= bit
		n += 1
	for c in item.get_children():
		if c is CanvasItem:
			n += _add_bit_below(c, bit)
	return n

## Puts [param item] and every CanvasItem under it in depth band [param band] ([constant FAR],
## [constant NEAR], or [constant WORLD] to take them out of a band): the band bit replaces the
## World bit (or another band's) of those that are seen; glow-only and light-only items stay as
## they are. Returns how many items changed.
static func set_band(item: CanvasItem, band: int) -> int:
	var n := _band_below(item, band)
	carry_to_parents(item)
	return n

static func _band_below(item: CanvasItem, band: int) -> int:
	var n := 0
	var vl := item.visibility_layer
	if vl & (WORLD | BANDS):
		var nv := (vl & ~(WORLD | BANDS)) | band
		if nv != vl:
			item.visibility_layer = nv
			n += 1
	for c in item.get_children():
		if c is CanvasItem:
			n += _band_below(c, band)
	return n

## The band [param item] is in: [constant FAR] or [constant NEAR] when it (or a parent) is in one,
## else [constant WORLD].
static func band_of(item: CanvasItem) -> int:
	var n: Node = item
	while n is CanvasItem:
		var vl := (n as CanvasItem).visibility_layer
		if vl & WORLD:
			return WORLD
		if vl & FAR:
			return FAR
		if vl & NEAR:
			return NEAR
		n = n.get_parent()
	return WORLD

## The bit that makes [param item] seen where it is: its parent's band, else World.
static func seen_bit_for(item: CanvasItem) -> int:
	var p := item.get_parent()
	return band_of(p) if p is CanvasItem else WORLD

## A distortion direction map (bit 3 alone): bends what is behind it, never seen itself.
static func mark_distortion(item: CanvasItem) -> void:
	item.visibility_layer = DISTORTION
	carry_to_parents(item)

## Seen in the world with an outline around it (bits 1 + 4), drawn by an [MDSOutlinePass].
static func mark_outline(item: CanvasItem) -> void:
	item.visibility_layer = seen_bit_for(item) | OUTLINE | (item.visibility_layer & (EMISSIVE | ACTOR | OCCLUDER))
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
