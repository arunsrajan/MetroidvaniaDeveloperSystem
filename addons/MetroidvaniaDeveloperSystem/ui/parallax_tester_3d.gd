@tool
class_name MDSParallaxTester3D
extends SubViewportContainer
## The Parallax tester's 3D view: each layer of a parallax background as a card standing at the
## depth its scroll stands for, so the layers can be seen apart. A layer that scrolls [i]f[/i]
## times the room's movement is as far away as [code]play / f[/code], the play plane (the room)
## at [code]play[/code]: [i]f[/i] = 1 is the room, below 1 behind it, above 1 in front, 0 (a sky)
## the farthest card. Seen from the front at the middle, the cards line up into the very picture
## the 2D preview shows. Drag to turn the view round (the wheel goes nearer or farther); while
## playing it swings slowly from side to side.
##
## Each card is the layer drawn alone (a copy of the background holding only it, with the camera
## in the middle of the room), so pictures, generated kinds, variety, haze and tint all show.

## How wide the camera sees, up and down (degrees).
const FOV := 50.0
## The cards are drawn at this share of the screen's size.
const CARD_RES := 0.5
## How far the swing goes from the front, either side (radians), and how fast (cycles a second).
const SWING := 0.6
const SWING_SPEED := 0.12

## Turned round the play plane's middle: [code]yaw[/code] left and right, [code]pitch[/code] up and
## down (radians, 0 0: from the front).
var yaw := 0.0
var pitch := 0.0
## How far the camera stands back, as a share of the play distance (1: where the 2D view is).
var distance := 1.0
## Swings from side to side (the tester's Play).
var swinging := false

var _world: SubViewport
var _cam: Camera3D
var _pivot: Node3D
var _cards: Array[MeshInstance3D] = []
var _shots: Array[SubViewport] = []
var _layers: Array[MDSParallaxLayer] = []
var _bg: MDSParallaxBackground
var _center := Vector2.ZERO
var _time := 0.0
var _dragging := false
var _dirty := false

func _init() -> void:
	stretch = true
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_text = "3D: each layer at the depth its scroll stands for. Drag to turn it round, the wheel goes nearer or farther; Play swings it"
	_world = SubViewport.new()
	_world.own_world_3d = true
	_world.size = Vector2i(480, 270)
	_world.transparent_bg = false
	add_child(_world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.06, 0.07, 0.09)
	_world.add_child(env)
	_pivot = Node3D.new()
	_world.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 1.0
	_cam.far = 1000000.0
	_world.add_child(_cam)
	_cam.current = true
	gui_input.connect(_on_input)

static var _card_shaders := {}

## The shader of a card: its picture as drawn alone over nothing (so its colour already carries its
## alpha), laid over the cards behind it, or added to them ([param add]: an additive layer).
static func card_shader(add: bool) -> Shader:
	if not _card_shaders.has(add):
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, %s;
uniform sampler2D picture : source_color, filter_linear;
void fragment() {
	vec4 c = texture(picture, UV);
	ALBEDO = c.rgb;
	ALPHA = %s;
}
""" % (["blend_premul_alpha", "c.a"] if not add else ["blend_add", "1.0"])
		_card_shaders[add] = sh
	return _card_shaders[add]

## How far away (3D units, pixels at the play plane) the room is: there, the camera sees exactly
## the screen's height.
static func play_distance() -> float:
	return MDSEnvironmentEffect.screen_height() * 0.5 / tan(deg_to_rad(FOV * 0.5))

## How far away a layer that scrolls [param f] is ([param farthest]: where a still layer, like a
## sky, goes).
static func depth_of(f: float, farthest: float) -> float:
	return play_distance() / f if f > 0.0001 else farthest

## Makes the cards for [param bg]'s layers, its camera in the middle at [param center].
func build(bg: MDSParallaxBackground, center: Vector2) -> void:
	_bg = bg
	_center = center
	for c in _cards:
		c.queue_free()
	for s in _shots:
		s.queue_free()
	_cards.clear()
	_shots.clear()
	_layers = bg.all_layers() if bg else []
	if not bg:
		return
	var screen := Vector2(MDSParallaxTester.screen_width(), MDSEnvironmentEffect.screen_height())
	var res := Vector2i((screen * CARD_RES).round())
	var play := play_distance()
	var least := INF
	for l in _layers:
		if l and l.scroll_scale.x > 0.0001:
			least = minf(least, l.scroll_scale.x)
	var farthest := play / least * 1.4 if least < INF else play * 4.0
	var data := bg.to_data()
	for i in _layers.size():
		var l := _layers[i]
		var shot := SubViewport.new()
		shot.size = res
		shot.transparent_bg = true
		shot.disable_3d = true
		shot.render_target_update_mode = SubViewport.UPDATE_ONCE
		# Not under the container: a stretching container would resize it to its own shape.
		_world.add_child(shot)
		var one := MDSEnvironmentEffect.from_data(data) as MDSParallaxBackground
		one.transform = Transform2D.IDENTITY
		one.size = bg.size
		one.fit_room = false
		one.follow_camera = true
		one.cover_view = true
		var only: Array[MDSParallaxLayer] = [l]
		var none: Array[MDSParallaxLayer] = []
		one.preset = MDSParallaxBackground.Preset.CUSTOM
		one.foreground = MDSParallaxBackground.Foreground.CUSTOM
		if bg.is_foreground_index(i):
			# Still a foreground layer: its horizon on the room.
			one.layers = none
			one.foreground_layers = only
		else:
			one.layers = only
			one.foreground_layers = none
		shot.add_child(one)
		var k := float(res.y) / screen.y
		shot.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2(res) * 0.5 - center * k)
		_shots.append(shot)
		var d := depth_of(l.scroll_scale.x if l else 0.0, farthest)
		var card := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = screen * d / play
		card.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = card_shader(l != null and l.blend_add)
		mat.set_shader_parameter("picture", shot.get_texture())
		# Drawn far to near, as in 2D.
		mat.render_priority = clampi(i - 64, -128, 127)
		card.material_override = mat
		card.position = Vector3(0.0, 0.0, -d)
		card.name = "Layer%d" % i
		_pivot.add_child(card)
		_cards.append(card)
	_dirty = false
	_place_camera()

## The card of layer [param i] (in [method MDSParallaxBackground.all_layers]).
func card(i: int) -> MeshInstance3D:
	return _cards[i] if i >= 0 and i < _cards.size() else null

func card_count() -> int:
	return _cards.size()

func get_camera() -> Camera3D:
	return _cam

## Draws the cards again (the layers changed) on the next frame it is shown.
func mark_dirty() -> void:
	_dirty = true

## Hides the cards of the layers in [param hidden] (index -> true).
func set_hidden(hidden: Dictionary) -> void:
	for i in _cards.size():
		_cards[i].visible = not hidden.has(i)

## Turns the view to [param p_yaw], [param p_pitch] (radians).
func set_orbit(p_yaw: float, p_pitch: float) -> void:
	yaw = clampf(p_yaw, -1.5, 1.5)
	pitch = clampf(p_pitch, -1.2, 1.2)
	_place_camera()

## Back to the front, where the cards line up as the 2D view.
func reset_view() -> void:
	_time = 0.0
	distance = 1.0
	set_orbit(0.0, 0.0)

func _place_camera() -> void:
	var play := play_distance()
	# Turned round the play plane's middle; standing back a little more the more it is turned, so
	# the whole stack shows.
	var turn := clampf((absf(yaw) + absf(pitch)) / 1.2, 0.0, 1.0)
	var back := play * distance * (1.0 + 1.5 * turn)
	var pivot := Vector3(0.0, 0.0, -play)
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	_cam.transform = Transform3D(b, pivot + b * Vector3(0.0, 0.0, back))

## Moves on by [param delta] seconds: swings while [member swinging], draws the cards again when
## the layers changed.
func step(delta: float) -> void:
	if _dirty and is_instance_valid(_bg):
		if _bg.all_layers().size() != _cards.size():
			build(_bg, _center)
		else:
			_redraw()
	if swinging and not _dragging:
		_time += delta
		set_orbit(sin(_time * TAU * SWING_SPEED) * SWING, sin(_time * TAU * SWING_SPEED * 0.5) * SWING * 0.25)

func _redraw() -> void:
	_dirty = false
	if not is_instance_valid(_bg):
		return
	var all := _bg.all_layers()
	for i in _shots.size():
		var one := _shots[i].get_child(0) as MDSParallaxBackground
		var l: MDSParallaxLayer = all[i].duplicate() if all[i] else null
		var only: Array[MDSParallaxLayer] = [l]
		var none: Array[MDSParallaxLayer] = []
		one.horizon_from_view = _bg.horizon_from_view
		one.size = _bg.size
		if _bg.is_foreground_index(i):
			one.foreground_layers = only
		else:
			one.layers = only
		var play := play_distance()
		(_cards[i].material_override as ShaderMaterial).shader = card_shader(l != null and l.blend_add)
		var least := INF
		for x in all:
			if x and x.scroll_scale.x > 0.0001:
				least = minf(least, x.scroll_scale.x)
		var farthest := play / least * 1.4 if least < INF else play * 4.0
		var d := depth_of(l.scroll_scale.x if l else 0.0, farthest)
		_cards[i].position.z = -d
		(_cards[i].mesh as QuadMesh).size = Vector2(MDSParallaxTester.screen_width(), MDSEnvironmentEffect.screen_height()) * d / play
		_shots[i].render_target_update_mode = SubViewport.UPDATE_ONCE

func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			distance = clampf(distance * (1.0 / 1.1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.3, 6.0)
			_place_camera()
	elif event is InputEventMouseMotion and _dragging:
		var rel := (event as InputEventMouseMotion).relative
		set_orbit(yaw - rel.x * 0.006, pitch - rel.y * 0.006)
