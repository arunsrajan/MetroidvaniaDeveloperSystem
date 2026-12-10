@tool
class_name MDSPipelineAsset
extends Resource
## A "Look": which render layers exist and which passes run on them, in order (the URP asset of
## MDS-SRP). [MDSPipeline] runs one; a world, an area or a room picks one in the MetDevSys panel
## (its Look field) and [MDSWorldGame] swaps it as the player walks between them. An
## [MDSPipelineZone] swaps it inside a room.
##
## Recommended pass order: Distortion, Bloom, God rays, Grade (grade always last).

enum Quality { LOW, MEDIUM, HIGH }

## The layers drawn each frame. One must be named "world".
@export var layers: Array[MDSLayerDef] = []
## The passes, run in order on the "world" picture.
@export var passes: Array[MDSRenderPass] = []
## Visibility layers the screen still draws over the picture (the HUD). World layers must NOT be
## in here, or the world is drawn twice.
@export_flags_2d_render var ui_cull_mask: int = MDSRenderLayers.UI
## Low: bloom blurs once, god rays take 16 samples, distortion is off. Medium: 32 samples and the
## passes' own settings. High: everything as set, 48 samples.
@export var quality: Quality = Quality.HIGH
@export_group("Depth fog")
## The haze far layers fade into ([MDSDepthLayer] reads it from the running pipeline).
@export var fog_color: Color = Color(0.55, 0.70, 0.85)
## How grey far layers turn, at full depth.
@export_range(0.0, 1.0) var fog_desaturate: float = 0.3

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
	for i in passes.size():
		if passes[i] == null:
			out.append("pass %d is empty" % i)
		elif passes[i].get_script() and (passes[i].get_script() as Script).get_global_name() == &"MDSGradePass":
			grade = i
	if grade >= 0 and grade != passes.size() - 1:
		out.append("the grade pass should be last")
	return out
