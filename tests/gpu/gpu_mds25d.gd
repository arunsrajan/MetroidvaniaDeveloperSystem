extends RefCounted
## The GPU case mds25d_pipeline (see gpu_cases.gd): the MDS 2.5D add-on under MDS-SRP.

## A 2.5D view on the fixture (no game): a ground block on the play plane and a glowing ball.
static func setup(fixture: Node, _pipeline: MDSPipeline) -> void:
	# The sky and far hills go, so the 3D behind the 2D ground and trees shows.
	fixture.get_node(^"Sky").visible = false
	fixture.far.visible = false
	var view := MDS25DView.new()
	view.name = "View25D"
	view.auto_models = PackedStringArray()
	fixture.add_child(view)
	var block := MeshInstance3D.new()
	block.mesh = MDS25DRoomBuilder.prism(MDSGeometry.rect_polygon(Rect2(110, 120, 100, 40)), view.pixels_per_metre, -1.5, 0.5, Color(0.5, 0.4, 0.3), Color(0.6, 0.8, 0.4))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	block.material_override = m
	view.root3d.add_child(block)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	ball.mesh = sphere
	ball.position = MDS25DSpace.to_3d(Vector2(250, 60), view.pixels_per_metre)
	view.root3d.add_child(ball)
	MDS25DGlow.mark(ball, Color(0.4, 0.9, 1.0), 1.5)

static func check(fixture: Node, pipeline: MDSPipeline) -> String:
	var view := fixture.get_node(^"View25D") as MDS25DView
	if not pipeline.draws_3d(&"world") or not pipeline.draws_3d(&"emissive"):
		return "the view didn't give the pipeline its 3D layers"
	var world := view.get_pipeline_camera(&"world")
	var glow := view.get_pipeline_camera(&"emissive")
	if not world or not glow or world.get_viewport() != pipeline.get_layer_viewport(&"world"):
		return "no 3D camera in the pipeline's world and emissive layers"
	if glow.cull_mask != MDS25DGlow.LAYER:
		return "the emissive layer's camera sees more than the glowing meshes"
	if not fixture.get_viewport().disable_3d:
		return "the screen still draws 3D under a pipeline"
	return ""
