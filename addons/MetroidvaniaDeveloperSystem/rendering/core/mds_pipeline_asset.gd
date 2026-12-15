@tool
class_name MDSPipelineAsset
extends Resource
## A "Look": which render layers exist and which passes run on them, in order (the URP asset of
## MDS-SRP). [MDSPipeline] runs one; a world, an area or a room picks one in the MetDevSys panel
## (its Look field) and [MDSWorldGame] swaps it as the player walks between them. An
## [MDSPipelineZone] swaps it inside a room.
##
## Recommended pass order: Distortion, Bloom, God rays, Grade, then the display-space passes
## (Outline, Pixelate, Posterize, CRT) on the graded picture.

enum Quality { LOW, MEDIUM, HIGH, ULTRA }

## The layers drawn each frame. One must be named "world".
@export var layers: Array[MDSLayerDef] = []
## The passes, run in order on the "world" picture.
@export var passes: Array[MDSRenderPass] = []
## Visibility layers the screen still draws over the picture (the HUD). World layers must NOT be
## in here, or the world is drawn twice.
@export_flags_2d_render var ui_cull_mask: int = MDSRenderLayers.UI
## Low: bloom blurs once, god rays take 16 samples, distortion is off. Medium: 32 samples and the
## passes' own settings. High: everything as set, 48 samples. Ultra (for strong graphics cards):
## High plus soft shadows and steadier bloom.
@export var quality: Quality = Quality.HIGH
@export_group("Depth fog")
## The haze far layers fade into ([MDSDepthLayer] reads it from the running pipeline).
@export var fog_color: Color = Color(0.55, 0.70, 0.85)
## How grey far layers turn, at full depth.
@export_range(0.0, 1.0) var fog_desaturate: float = 0.3
@export_group("Light")
## The light everything gets without a lamp nearby, with an [MDSLightPass] (white at 1: the art as
## painted; lower in caves and at night). Lights add to it.
@export var ambient_color: Color = Color.WHITE
## How strong [member ambient_color] is (0: pitch dark except for lights and glowing things).
@export_range(0.0, 2.0) var ambient_level: float = 1.0
@export_group("Glow")
## Groups whose members glow while this Look runs, and how ([MDSGlow]): "player", "enemy",
## "boss", "pickup"... The pipeline adds a glow to each member's sprite (the member itself, or its
## first Sprite2D or AnimatedSprite2D) and takes it away when the Look changes. A member that has
## an MDSGlow of its own, or is in the group "mds_no_glow", is left alone.
@export var glow_by_group: Dictionary[StringName, MDSGlowProfile] = {}
## Groups whose members get a shape for the lights while this Look runs ([MDSNormalMap], for an
## [MDSLightPass] with normal mapping): "player", "enemy", "boss"... Added to each member's sprite
## like the glow; a member with an MDSNormalMap of its own, or in the group "mds_no_normal", is
## left alone.
@export var normal_groups: PackedStringArray = []
@export_group("Wind")
## Which way the wind blows foliage ([MDSWind]: sway shaders, swaying grass, hanging moss).
@export var wind_direction: Vector2 = Vector2(1, 0)
## How hard (0 still air; 1 a strong wind).
@export_range(0.0, 2.0) var wind_strength: float = 0.0
## How gusty (0 steady).
@export_range(0.0, 1.0) var gust: float = 0.3

## The layer named [param layer_name], or null.
func get_layer(layer_name: StringName) -> MDSLayerDef:
	for l in layers:
		if l and l.layer_name == layer_name:
			return l
	return null

## The first pass of [param type] (a script, like MDSBloomPass), or null.
func get_pass(type: Script) -> MDSRenderPass:
	for p in passes:
		if p and p.get_script() == type:
			return p
	return null

## What is wrong with it (empty: nothing).
func get_problems() -> PackedStringArray:
	var out: PackedStringArray = []
	if get_layer(&"world") == null:
		out.append("no layer named \"world\"")
	if ui_cull_mask & MDSRenderLayers.WORLD:
		out.append("ui_cull_mask has the World bit: the world would be drawn twice")
	var grade := -1
	var last_world := -1 ## the last pass working on the HDR picture
	for i in passes.size():
		if passes[i] == null:
			out.append("pass %d is empty" % i)
		elif passes[i].get_script() and (passes[i].get_script() as Script).get_global_name() == &"MDSGradePass":
			grade = i
		elif not passes[i].is_display_space():
			last_world = i
	if grade >= 0 and last_world > grade:
		out.append("the grade pass should come after the other effects (only display-space passes like pixelate, posterize, CRT and outline go after it)")
	if grade >= 0:
		for i in grade:
			if passes[i] and passes[i].is_display_space():
				out.append("pass %d (%s) works on the graded picture: put it after the grade pass" % [i, (passes[i].get_script() as Script).get_global_name()])
	# Composite passes build the picture from the layers: they come first.
	var seen_later := false
	for i in passes.size():
		var p := passes[i]
		if p == null:
			continue
		if p.stage() == MDSRenderPass.Stage.COMPOSITE:
			if seen_later:
				out.append("pass %d (%s) builds the picture from the layers: put it before the other effects" % [i, p.pass_name()])
		else:
			seen_later = true
	# What a pass reads from an earlier one must be made before it.
	for i in passes.size():
		if passes[i] == null:
			continue
		for want in passes[i].consumes():
			var before := false
			for j in i:
				if passes[j] and passes[j].publishes().has(want):
					before = true
			if before:
				continue
			for j in range(i + 1, passes.size()):
				if passes[j] and passes[j].publishes().has(want):
					out.append("pass %d (%s) uses %s from pass %d (%s): put that one first" % [i, passes[i].pass_name(), want, j, passes[j].pass_name()])
					break
	return out

## True when it draws a depth band apart (a layer of the Far or Near bit besides the world).
func has_bands() -> bool:
	for l in get_all_layers():
		if l.layer_name != &"world" and l.cull_mask & MDSRenderLayers.BANDS:
			return true
	return false

## The visibility layers [param def] really draws: the world layer also draws the depth bands no
## other layer of this Look draws (a Look without band layers shows Far and Near items as part of
## the world, as if there were no bands).
func effective_cull_mask(def: MDSLayerDef) -> int:
	if def.layer_name != &"world":
		return def.cull_mask
	var claimed := 0
	for l in get_all_layers():
		if l.layer_name != &"world":
			claimed |= l.cull_mask
	return def.cull_mask | (MDSRenderLayers.BANDS & ~claimed)

## The render layers the pipeline makes: [member layers] and those its passes need.
func get_all_layers() -> Array[MDSLayerDef]:
	var out: Array[MDSLayerDef] = []
	var seen := {}
	for l in layers:
		if l and not seen.has(l.layer_name):
			seen[l.layer_name] = true
			out.append(l)
	for p in passes:
		if p:
			for l in p.required_layers():
				if not seen.has(l.layer_name):
					seen[l.layer_name] = true
					out.append(l)
	return out
