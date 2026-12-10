@tool
class_name MDSLayerDef
extends Resource
## One render layer of an [MDSPipelineAsset]: a SubViewport that shares the game's World2D and
## draws only the CanvasItems on its [member cull_mask] (see [MDSRenderLayers]). Passes read it
## by [member layer_name]: "world" is the picture, "emissive" feeds bloom and god rays,
## "distortion" bends the picture.

## The name passes look the layer up by.
@export var layer_name: StringName = &"world"
## Which visibility layers it draws.
@export_flags_2d_render var cull_mask: int = MDSRenderLayers.WORLD
## Transparent background: true for masks (emissive, distortion).
@export var transparent: bool = false
## 16-bit linear color (values above 1 kept for bloom). Off for data masks like distortion, so an
## authored 0.5 grey stays 0.5.
@export var hdr: bool = true

static func make(p_name: StringName, mask: int, p_transparent: bool, p_hdr: bool) -> MDSLayerDef:
	var d := MDSLayerDef.new()
	d.layer_name = p_name
	d.cull_mask = mask
	d.transparent = p_transparent
	d.hdr = p_hdr
	return d
