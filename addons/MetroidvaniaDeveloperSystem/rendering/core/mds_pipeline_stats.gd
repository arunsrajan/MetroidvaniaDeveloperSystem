class_name MDSPipelineStats
extends CanvasLayer
## A small overlay with what each pass of the running [MDSPipeline] costs on the GPU (from
## [method MDSPipeline.get_stats]) and its debug view. Toggle it with the pipeline's
## [member MDSPipeline.stats_key] (F9) in debug builds, or add one yourself.

## The pipeline shown. Empty: the running one.
var pipeline: MDSPipeline
var _label: Label
var _t := 0.0

func _ready() -> void:
	layer = 128
	_label = Label.new()
	_label.position = Vector2(8, 8)
	_label.add_theme_font_size_override(&"font_size", 13)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visibility_layer = MDSRenderLayers.UI | MDSRenderLayers.WORLD
	add_child(_label)

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	if not is_instance_valid(pipeline):
		pipeline = MDSPipeline.get_active(get_tree())
	_label.text = text_of(pipeline)

## The overlay's text for [param p].
static func text_of(p: MDSPipeline) -> String:
	if p == null or not p.is_running():
		return "MDS-SRP: off"
	var look := p.get_active_asset()
	var q: String = MDSGpuTier.QUALITY_NAMES[clampi(p.get_quality(), 0, MDSGpuTier.QUALITY_NAMES.size() - 1)]
	var lines := PackedStringArray(["MDS-SRP  %s  quality %s%s" % [look.resource_name if look.resource_name else "Look",
		q, " (auto)" if p.quality == MDSPipeline.QUALITY_AUTO else ""], MDSGpuTier.describe(p.get_gpu())])
	var stats := p.get_stats()
	if stats.is_empty():
		lines.append("(measuring...)" if p.profiling else "(profiling off)")
	for k: String in stats:
		if k != "frame" and k != "total":
			lines.append("%6.3f ms  %s" % [stats[k], k])
	if stats.has("total"):
		lines.append("%6.3f ms  total" % stats["total"])
	if not p.debug_view.is_empty():
		lines.append("view: %s" % p.debug_view)
	return "\n".join(lines)
