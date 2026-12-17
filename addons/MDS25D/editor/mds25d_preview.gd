@tool
class_name MDS25DPreview
extends VBoxContainer
## The 2.5D preview dock: the room open in the 2D editor, shown in 3D as the game will show it
## (its ground built from collision, its props, depth path, objects and lights), from the 2D
## editor's own view or framing the whole room. Perspective or orthographic with a tilt, as the
## world sets them; changing them here is only for looking (the world's settings: Project >
## World settings, or the mds25d_settings MCP tool). It rebuilds a moment after the room changes.

const REBUILD_DELAY := 0.4

var viewport: SubViewport
var camera: MDS25DCamera
var mapping := MDS25DMapping.new()
var style := MDS25DRoomStyle.new()
var art_style: MDS25DArtStyle
var _world: Node3D
var _content: Node3D
var _projection: OptionButton
var _tilt: HSlider
var _angle: HSlider
var _follow: CheckBox
var _toon: CheckBox
var _info: Label
var _timer: Timer
var _room: Node
var _bounds := Rect2()

func _init() -> void:
	name = "2.5D"
	custom_minimum_size = Vector2(240, 240)
	var bar := HFlowContainer.new()
	add_child(bar)
	_projection = OptionButton.new()
	_projection.add_item("Perspective", 0)
	_projection.add_item("Orthographic", 1)
	_projection.tooltip_text = "How the camera sees the 3D (for this preview)."
	_projection.item_selected.connect(func(_i: int) -> void: _retune())
	bar.add_child(_projection)
	bar.add_child(_label("Tilt"))
	_tilt = _slider(0.0, 60.0, 0.0, "Orthographic: how far the camera looks down (degrees).")
	bar.add_child(_tilt)
	bar.add_child(_label("Angle"))
	_angle = _slider(5.0, 100.0, 30.0, "Perspective: the camera's view angle (degrees).")
	bar.add_child(_angle)
	_follow = CheckBox.new()
	_follow.text = "Follow 2D view"
	_follow.button_pressed = true
	_follow.tooltip_text = "On: shows what the 2D editor shows. Off: the whole room."
	bar.add_child(_follow)
	_toon = CheckBox.new()
	_toon.text = "Toon"
	_toon.tooltip_text = "Toon bands and an outline (MDS25DArtStyle)."
	_toon.toggled.connect(func(_on: bool) -> void: request_rebuild())
	bar.add_child(_toon)
	var refresh := Button.new()
	refresh.text = "Rebuild"
	refresh.pressed.connect(rebuild)
	bar.add_child(refresh)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(box)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(480, 270)
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(viewport)
	_world = Node3D.new()
	viewport.add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = MDS25DView.default_environment()
	_world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	_world.add_child(sun)
	camera = MDS25DCamera.new()
	camera.follow = false
	camera.mapping = mapping
	_world.add_child(camera)
	_info = Label.new()
	_info.add_theme_font_size_override(&"font_size", 11)
	_info.text = "Open a room to see it in 3D."
	add_child(_info)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = REBUILD_DELAY
	_timer.timeout.connect(rebuild)
	add_child(_timer)

static func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _slider(lo: float, hi: float, v: float, tip: String) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.5
	s.value = v
	s.custom_minimum_size = Vector2(70, 0)
	s.tooltip_text = tip
	s.value_changed.connect(func(_v: float) -> void: _retune())
	return s

## Sets the controls from the world's settings ([param world], an MDSWorld or null).
func read_world(world: Object) -> void:
	if not world or not world.has_method(&"get_setting"):
		return
	var pr := str(world.call(&"get_setting", MDS25DView.SETTING_PROJECTION, "perspective"))
	_projection.select(1 if pr.to_lower().begins_with("orth") or pr == "1" else 0)
	_tilt.set_value_no_signal(float(world.call(&"get_setting", MDS25DView.SETTING_TILT, 0.0)))
	var a := float(world.call(&"get_setting", MDS25DView.SETTING_ANGLE, 30.0))
	_angle.set_value_no_signal(a if a > 0.0 else 30.0)
	var p := float(world.call(&"get_setting", MDS25DView.SETTING_PPM, MDS25DSpace.DEFAULT_PPM))
	mapping.ppm = p if p > 0.0 else MDS25DSpace.DEFAULT_PPM

func is_orthographic() -> bool:
	return _projection.get_selected_id() == 1

## Sets the preview's projection and tilt (also for tests and the MCP tools).
func set_view(ortho: bool, tilt := 0.0, angle := 30.0) -> void:
	_projection.select(1 if ortho else 0)
	_tilt.set_value_no_signal(tilt)
	_angle.set_value_no_signal(angle)
	_retune()

func _retune() -> void:
	var old := mapping.stretch()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL if is_orthographic() else Camera3D.PROJECTION_PERSPECTIVE
	camera.tilt = _tilt.value
	camera.view_angle = _angle.value
	camera.pixels_per_metre = mapping.ppm
	mapping.tilt = _tilt.value if is_orthographic() else 0.0
	if not is_equal_approx(old, mapping.stretch()):
		rebuild()
	else:
		_place_camera()

## Shows [param room] (the edited scene's root, or null), rebuilt a moment later.
func show_room(room: Node) -> void:
	_room = room
	request_rebuild()

func request_rebuild() -> void:
	if _timer.is_inside_tree():
		_timer.start()
	else:
		rebuild()

## Builds the 3D of the room shown now.
func rebuild() -> void:
	if _content:
		_content.queue_free()
		_content = null
	if not _room or not is_instance_valid(_room) or not _room is Node2D:
		_info.text = "Open a room (a 2D scene) to see it in 3D."
		return
	art_style = MDS25DArtStyle.new() if _toon.button_pressed else null
	mapping.set_path(MDS25DPath.find_in(_room))
	_content = Node3D.new()
	_content.name = "Preview"
	var built := MDS25DRoomBuilder.build(_room, style, mapping.ppm, Rect2(), mapping)
	_content.add_child(built)
	var props := MDS25DView.make_props(_room, mapping)
	if props:
		_content.add_child(props)
	var objects := 0
	var lights := 0
	for n in _room.find_children("*", "Node2D", true, false):
		var kind := MDS25DObject.kind_of(n)
		if not kind.is_empty():
			var shape := MDS25DObject.make_shape(kind, n, mapping.ppm)
			var at := MDS25DObject.anchor_of(kind, n as Node2D, mapping.ppm)
			shape.transform = Transform3D(mapping.basis_at(at.x), mapping.to_world(at))
			_content.add_child(shape)
			objects += 1
		elif n is MDSLight:
			var l := n as MDSLight
			var o := OmniLight3D.new()
			o.light_color = l.color
			o.light_energy = l.energy * 1.5
			o.omni_range = l.radius / mapping.ppm
			o.position = mapping.to_world(l.global_position, 1.2)
			_content.add_child(o)
			lights += 1
	if art_style:
		art_style.apply(_content, true)
	_world.add_child(_content)
	_bounds = _room_bounds(built)
	_info.text = "%d pieces of ground, %d props, %d objects, %d lights%s" % [int(built.get_meta(&"mds25d_pieces", 0)),
		props.get_child_count() if props else 0, objects, lights, ", a depth path" if mapping.has_bends() else ""]
	_retune()

func _room_bounds(built: Node3D) -> Rect2:
	var r := Rect2()
	var first := true
	for c in built.get_children():
		if c is MeshInstance3D and c.name != &"BackWall":
			var a := (c as MeshInstance3D).mesh.get_aabb()
			var px := Rect2(a.position.x * mapping.ppm, -a.end.y / mapping.stretch() * mapping.ppm, a.size.x * mapping.ppm, a.size.y / mapping.stretch() * mapping.ppm)
			r = px if first else r.merge(px)
			first = false
	return r

func _process(_delta: float) -> void:
	if is_visible_in_tree() and _follow.button_pressed:
		_place_camera()

## Places the camera: on the 2D editor's view, or framing the whole room.
func _place_camera() -> void:
	var screen := Vector2(viewport.size)
	if screen.x <= 0.0 or screen.y <= 0.0:
		return
	var xf := Transform2D.IDENTITY
	var vp2d: Viewport = EditorInterface.get_editor_viewport_2d() if Engine.is_editor_hint() and _follow.button_pressed else null
	if vp2d:
		var src := vp2d.get_visible_rect().size
		var k := screen.y / maxf(src.y, 1.0)
		xf = Transform2D.IDENTITY.scaled(Vector2(k, k)) * vp2d.global_canvas_transform
		xf.origin += (screen - src * k) * 0.5
	elif _bounds.has_area():
		var z := minf(screen.x / _bounds.size.x, screen.y / _bounds.size.y) * 0.9
		xf = Transform2D(0.0, Vector2(z, z), 0.0, screen * 0.5 - _bounds.get_center() * z)
	camera.sync_to(xf, screen)
