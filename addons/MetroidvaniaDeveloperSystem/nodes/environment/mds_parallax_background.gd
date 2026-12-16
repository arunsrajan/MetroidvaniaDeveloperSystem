@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/environment/parallax.svg")
class_name MDSParallaxBackground
extends MDSEnvironmentEffect
## A parallax background: layers behind the room, each moving at its own share of the camera's
## speed ([member MDSParallaxLayer.scroll_scale]), the far ones slowest, so the distance has
## depth. Layers are drawn by a shader, so no art is needed (a sky, mountains, hills, forest,
## city, ruins, cave rock, dunes, clouds, fog, stars); a layer can also be your own picture,
## repeated sideways. Pick a [member preset] to start from, then change its layers.
##
## In the game it covers the whole view and follows the camera. In the editor (and the Room
## view) it covers its rectangle, and scrolls as you pan the view; dragging its box in the Room
## view moves the whole background with it ([member drag_offset]). Give an area (or a room, or
## the world) one in the Areas tab's Parallax field: [MDSWorldGame] adds it to every room of the
## area as the room loads.
##
## [b]Foreground.[/b] [member foreground_layers] are drawn in front of the room and the player,
## moving faster than it ([member MDSParallaxLayer.scroll_scale] above 1): leaves, rocks or mist
## passing close to the camera. Pick a [member foreground] preset (foliage, cave rocks, ruins,
## mist) or set the layers yourself; a layer that [member MDSParallaxLayer.hang]s comes down from
## its line (foliage along the top edge). Their [member MDSParallaxLayer.horizon] is a share of the
## room's height (1: its bottom edge). In the editor they are see-through, so the room under them
## can still be painted. In a Parallax field: [code]parallax(preset=misty_forest,
## foreground=foliage)[/code], or [code]parallax(preset=none, foreground=mist)[/code] for a
## foreground alone (see [method with_foreground]).
##
## It draws at z_index -100: behind the room's background tiles (-10) and everything else; its
## foreground layers at [constant FOREGROUND_Z], over the room's foreground tiles and shapes.

## Starting points; CUSTOM keeps the layers as they are, NONE has none (a foreground alone).
enum Preset { CUSTOM, DUSK_MOUNTAINS, MISTY_FOREST, RUINED_CITY, DESERT_DUNES, DEEP_CAVERN, SNOWY_PEAKS, VOLCANIC, NIGHT_SKY, SUNKEN_GARDEN, DUSTY_WASTES, NONE }
## Ids of the presets (as the Parallax fields write them), in [enum Preset] order.
const PRESET_IDS: PackedStringArray = ["custom", "dusk_mountains", "misty_forest", "ruined_city", "desert_dunes", "deep_cavern", "snowy_peaks", "volcanic", "night_sky", "sunken_garden", "dusty_wastes", "none"]
# l10n: text
const PRESET_NAMES: PackedStringArray = ["Custom", "Dusk mountains", "Misty forest", "Ruined city at night", "Desert dunes", "Deep cavern", "Snowy peaks", "Volcanic", "Night sky", "Sunken garden", "Dusty wastes", "None"]
## Foreground starting points; CUSTOM keeps the foreground layers as they are.
enum Foreground { NONE, CUSTOM, FOLIAGE, CAVE_ROCKS, RUINS, MIST }
const FOREGROUND_IDS: PackedStringArray = ["none", "custom", "foliage", "cave_rocks", "ruins", "mist"]
# l10n: text
const FOREGROUND_NAMES: PackedStringArray = ["None", "Custom", "Foliage", "Cave rocks", "Ruins", "Mist"]
## The z the foreground layers draw at (not relative to the background's): over the room's
## foreground tiles (20), shapes (22) and stamps (24).
const FOREGROUND_Z := 60
## How see-through foreground layers are in the editor.
const EDITOR_FOREGROUND_ALPHA := 0.4

@export var preset: Preset = Preset.DUSK_MOUNTAINS:
	set(v):
		preset = v
		if v != Preset.CUSTOM:
			layers = layers_of(v)
## Farthest first.
@export var layers: Array[MDSParallaxLayer] = []:
	set(v):
		for l in layers:
			if l and l.changed.is_connected(_changed):
				l.changed.disconnect(_changed)
		layers = v
		for l in layers:
			if l and not l.changed.is_connected(_changed):
				l.changed.connect(_changed)
		_queue_rebuild()
## What passes in front of the room: a [enum Foreground] preset (CUSTOM keeps
## [member foreground_layers] as they are).
@export var foreground: Foreground = Foreground.NONE:
	set(v):
		foreground = v
		if v != Foreground.CUSTOM:
			foreground_layers = foreground_layers_of(v)
## Layers in front of the room, nearest last (see the class description).
@export var foreground_layers: Array[MDSParallaxLayer] = []:
	set(v):
		for l in foreground_layers:
			if l and l.changed.is_connected(_changed):
				l.changed.disconnect(_changed)
		foreground_layers = v
		for l in foreground_layers:
			if l and not l.changed.is_connected(_changed):
				l.changed.connect(_changed)
		_queue_rebuild()
## On: its layers scroll with the camera, each by its [member MDSParallaxLayer.scroll_scale],
## and in the game it covers the whole view. Off: it is a picture on its rectangle, fixed in
## the world: the camera moves nothing.
@export var follow_camera := true:
	set(v):
		follow_camera = v
		_changed()

## Fits rooms of any height: each layer's [member MDSParallaxLayer.horizon] is a share of the view
## with the camera as low as it goes in the room (on its floor), so with the player there every
## layer, behind the room or in front, stands where it was drawn to, however tall the room. In a
## room no taller than the screen it is the same as off. Off: a share of the rectangle (the room's,
## for the foreground). Backgrounds imported from a numbered folder have it on.
@export var horizon_from_view := false:
	set(v):
		horizon_from_view = v
		_changed()

## How far its box was dragged in the Room view from where it was placed (or fitted to its room):
## its layers, its sky and its collision moved with it, the same for any camera, in the editor as
## in the game. The camera sees the layers as drawn from where the box was before it was dragged,
## and a background fitted to its room ([member MDSEnvironmentEffect.fit_room]) keeps this much
## past the room when the room fits it again (see [method fit_to]).
@export var drag_offset := Vector2.ZERO:
	set(v):
		drag_offset = v
		_changed()

## In the game, the [member MDSParallaxLayer.collision] drawn on its layers is solid. Off in a room
## whose terrain was made from it (see [method MDSRoomPainter.make_parallax_terrain]).
@export var layers_solid := true:
	set(v):
		layers_solid = v
		_queue_rebuild()

## Where the camera is (local), instead of the middle of the view: for previews that can be zoomed
## and panned apart from it. Not finite: the view's middle. Not saved.
var camera_override := Vector2.INF
## Covers the whole view, following the camera, even in the editor (where it otherwise covers
## only its rectangle): for previews such as the Parallax tester. Not saved.
var cover_view := false

var _layer_mats: Array[ShaderMaterial] = []
var _layer_quads: Array[Polygon2D] = []
var _show_back := true ## see set_parts_visible
var _show_front := true

func _init() -> void:
	z_index = -100
	if layers.is_empty():
		layers = layers_of(preset)

func get_effect_id() -> String:
	return "parallax"

## Covers [param rect] (in its parent's coordinates), then moved by [member drag_offset]: a
## background dragged in the Room view stays where it was dragged to when its room fits it again.
func fit_to(rect: Rect2) -> void:
	super.fit_to(rect)
	position += drag_offset

## Shows or hides the background's layers ([param back]) and its foreground's ([param front])
## apart: the Room view's Parallax background and Parallax foreground layers. Not saved.
func set_parts_visible(back: bool, front: bool) -> void:
	_show_back = back
	_show_front = front
	_strength_changed(get_strength())

func _strength_changed(value: float) -> void:
	for i in _layer_quads.size():
		var q := _layer_quads[i]
		if is_instance_valid(q):
			q.visible = value > 0.0005 and (_show_front if is_foreground_index(i) else _show_back)

## Starts from [param p] (a preset id, see [constant PRESET_IDS]). Returns false for an
## unknown one.
func use_preset(id: String) -> bool:
	var i := PRESET_IDS.find(id.strip_edges().to_lower())
	if i <= 0:
		return false
	preset = i as Preset
	return true

## Adds [param texture] as the nearest layer, its bottom on the background's horizon.
func add_picture(texture: Texture2D, scroll := Vector2(0.4, 0.2)) -> MDSParallaxLayer:
	var l := MDSParallaxLayer.make(MDSParallaxLayer.Kind.PICTURE, {"picture": texture, "color": Color.WHITE, "scroll_scale": scroll, "horizon": 1.0, "haze": 0.0, "fill_below": false})
	var list := layers.duplicate()
	list.append(l)
	preset = Preset.CUSTOM
	layers = list
	return l

## The shader [param layer] is drawn with: added to what is behind it with
## [member MDSParallaxLayer.blend_add], else over it.
static func layer_shader(layer: MDSParallaxLayer) -> Shader:
	return shader("parallax_layer_add" if layer and layer.blend_add else "parallax_layer")

## Every layer: the background's (farthest first), then the foreground's (nearest last).
func all_layers() -> Array[MDSParallaxLayer]:
	var out: Array[MDSParallaxLayer] = layers.duplicate()
	out.append_array(foreground_layers)
	return out

## Whether layer [param index] of [method all_layers] is a foreground layer.
func is_foreground_index(index: int) -> bool:
	return index >= layers.size()

## The room the foreground layers' horizons are shares of: the rectangle without the margin MDS
## fits around a room's effects ([member MDSEnvironmentEffect.fit_room]), else the rectangle.
func room_rect() -> Rect2:
	var r := get_effect_rect()
	var m := MDSEnvironment.ROOM_MARGIN
	if fit_room and r.size.x > m * 2.0 and r.size.y > m * 2.0:
		return r.grow(-m)
	return r

func _build() -> void:
	_layer_mats.clear()
	_layer_quads.clear()
	var all := all_layers()
	for i in all.size():
		var front := is_foreground_index(i)
		var m := add_quad(layer_shader(all[i]), get_effect_rect(), FOREGROUND_Z + i if front else i, float(i) * 3.7, front)
		var q := _quads[_quads.size() - 1] as Polygon2D
		if front and Engine.is_editor_hint():
			q.modulate.a = EDITOR_FOREGROUND_ALPHA
		if not Engine.is_editor_hint():
			# Its MDS-SRP depth band (a Look without bands draws it with the world).
			MDSRenderLayers.set_band(q, MDSParallaxLayer.band_bit(all[i], front))
		_layer_mats.append(m)
		_layer_quads.append(q)
	_tick(0.0)
	if layers_solid and not cover_view and not Engine.is_editor_hint():
		var pieces := collision_pieces()
		if not pieces.is_empty():
			var body := StaticBody2D.new()
			body.name = "LayerCollision"
			for piece in pieces:
				var col := CollisionPolygon2D.new()
				col.polygon = piece.points
				col.one_way_collision = piece.one_way
				col.one_way_collision_margin = 16.0
				body.add_child(col)
			add_part(body)

## Where layer [param i]'s collision outlines are: from the layer's own coordinates
## ([member MDSParallaxLayer.collision]) to this node's, with the camera in the middle.
func layer_frame(i: int) -> Transform2D:
	var l := all_layers()[i]
	var y := layer_base_y(l, i)
	if l.kind != MDSParallaxLayer.Kind.PICTURE or not l.picture:
		return Transform2D(0.0, Vector2(0.0, y))
	var s := l.picture_scale
	var x := picture_left(l, room_rect() if is_foreground_index(i) else get_effect_rect())
	return Transform2D(0.0, Vector2(s, s), 0.0, Vector2(x, y if l.hang else y - l.picture.get_height() * s))

## How far apart the copies of layer [param l]'s collision are (0: only one).
static func collision_step(l: MDSParallaxLayer) -> float:
	if l.kind != MDSParallaxLayer.Kind.PICTURE or not l.picture or not l.repeat_x or l.is_varied():
		return 0.0
	return l.picture.get_width() * l.picture_scale

## The copies (0: as drawn) of an outline over [param box] (this node's coordinates) in the room.
func collision_copies(l: MDSParallaxLayer, box: Rect2) -> PackedInt32Array:
	var d := collision_step(l)
	var out: PackedInt32Array = [0]
	if d < 1.0:
		return out
	var room := room_rect()
	for k in range(ceili((room.position.x - box.end.x) / d), floori((room.end.x - box.position.x) / d) + 1):
		if k != 0:
			out.append(k)
	return out

## The outlines of [method collision_pieces].
func collision_shapes() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for piece in collision_pieces():
		out.append(piece.points)
	return out

## The collision of every layer in this node's coordinates, with the camera in the middle: closed
## outlines, each once, without those turned off: [code]{points, one_way}[/code].
func collision_pieces() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all := all_layers()
	for i in all.size():
		if not all[i] or all[i].collision.is_empty():
			continue
		var frame := layer_frame(i)
		for n in all[i].collision.size():
			var mode := all[i].collision_mode(n)
			if mode == MDSParallaxLayer.Collide.OFF:
				continue
			var one_way := mode == MDSParallaxLayer.Collide.ONE_WAY
			var poly := MDSGeometry.transformed(frame, all[i].collision[n])
			if poly.size() < 3 or not MDSGeometry.is_simple(poly):
				continue
			for k in collision_copies(all[i], MDSGeometry.bounds(poly)):
				var copy := MDSGeometry.transformed(Transform2D(0.0, Vector2(k * collision_step(all[i]), 0.0)), poly)
				# The same outline drawn on several layers is one piece of terrain (solid if any is).
				var found := false
				for o in out:
					if _same_outline(o.points, copy):
						o.one_way = o.one_way and one_way
						found = true
						break
				if not found:
					out.append({"points": copy, "one_way": one_way})
	return out

static func _same_outline(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i].distance_to(b[i]) > 0.5:
			return false
	return true

func _update_params() -> void:
	var r := get_effect_rect()
	var room := room_rect()
	var all := all_layers()
	var swapped := false
	for i in mini(all.size(), _layer_mats.size()):
		var l := all[i]
		var m := _layer_mats[i]
		if not l:
			m.set_shader_parameter("alpha", 0.0)
			continue
		# Additive or not: the other shader, same material (its parameters are set below).
		var sh := layer_shader(l)
		if m.shader != sh:
			m.shader = sh
			m.set_shader_parameter("rect_origin", get_effect_rect().position)
			m.set_shader_parameter("rect_size", get_effect_rect().size)
			m.set_shader_parameter("intensity", get_strength())
			swapped = true
		m.set_shader_parameter("kind", int(l.kind))
		m.set_shader_parameter("color", l.color)
		m.set_shader_parameter("color_top", l.color_top)
		m.set_shader_parameter("color_bottom", l.color_bottom)
		m.set_shader_parameter("base_y", layer_base_y(l, i))
		m.set_shader_parameter("height", l.height)
		m.set_shader_parameter("feature_size", l.feature_size)
		m.set_shader_parameter("roughness", l.roughness)
		m.set_shader_parameter("fill_below", l.fill_below)
		m.set_shader_parameter("haze", l.haze)
		m.set_shader_parameter("alpha", l.alpha)
		m.set_shader_parameter("autoscroll", l.autoscroll)
		m.set_shader_parameter("seed", float(seed_value) * 1.37 + float(l.seed_value) + i * 3.7)
		m.set_shader_parameter("picture", l.picture)
		m.set_shader_parameter("picture_size", Vector2(l.picture.get_size()) if l.picture else Vector2.ONE)
		m.set_shader_parameter("picture_scale", l.picture_scale)
		m.set_shader_parameter("repeat_x", l.repeat_x)
		m.set_shader_parameter("picture_x", picture_left(l, room if is_foreground_index(i) else r))
		m.set_shader_parameter("varied", l.is_varied())
		m.set_shader_parameter("picture_seed", float(l.seed_value))
		m.set_shader_parameter("vary_flip", l.vary_flip)
		m.set_shader_parameter("vary_gap", l.vary_gap)
		m.set_shader_parameter("vary_height", l.vary_height)
		m.set_shader_parameter("vary_size", l.vary_size)
		m.set_shader_parameter("vary_tint", l.vary_tint)
		m.set_shader_parameter("hang", l.hang)
	if swapped:
		_push_cave()
		_tick(0.0)

## Where layer [param l] (at [param i] in [method all_layers]) stands: the content y of its
## horizon (see [member horizon_from_view]).
func layer_base_y(l: MDSParallaxLayer, i: int) -> float:
	var room := room_rect()
	if not horizon_from_view or not follow_camera:
		var base := room if is_foreground_index(i) else get_effect_rect()
		return base.position.y + l.horizon * base.size.y
	var h := MDSEnvironmentEffect.screen_height()
	var c := get_effect_rect().get_center().y
	# The camera at its lowest: its view's bottom on the room's floor (in the middle, for a room
	# no taller than the view). A layer's content moves by (cam - c) * (1 - scroll) from there.
	var cam := maxf(c, room.end.y - h * 0.5)
	return cam - h * 0.5 + l.horizon * h - (cam - c) * (1.0 - l.scroll_scale.y)

## Where picture layer [param l]'s left edge is (content x): 0, or with
## [member MDSParallaxLayer.center_picture] its middle on [param base]'s middle (the effect
## rectangle by default).
func picture_left(l: MDSParallaxLayer, base := Rect2()) -> float:
	if not l or not l.center_picture or not l.picture:
		return 0.0
	var r := base if base.has_area() else get_effect_rect()
	return r.get_center().x - l.picture.get_width() * l.picture_scale * 0.5

## What the camera sees, in this node's coordinates (its rectangle when there is no viewport).
func view_rect() -> Rect2:
	var vp := get_viewport()
	if not vp or not is_inside_tree():
		return get_effect_rect()
	var inv := get_global_transform_with_canvas().affine_inverse()
	var seen := vp.get_visible_rect()
	var a := inv * seen.position
	var b := inv * seen.end
	return Rect2(a, b - a).abs()

## Each layer's offset for the camera at [param cam] (local): it moves by its share of the
## camera's movement from the background's middle, as it was before the box was dragged
## ([member drag_offset]), so the whole background moves with its box.
func layer_offset(layer: MDSParallaxLayer, cam: Vector2) -> Vector2:
	return (cam + drag_offset - get_effect_rect().get_center()) * (Vector2.ONE - layer.scroll_scale)

func _tick(_delta: float) -> void:
	if _layer_quads.is_empty():
		return
	var view := view_rect()
	# Not following, the layers lie still on the rectangle, as with the camera at its middle.
	var frame := view if follow_camera else get_effect_rect()
	if follow_camera and camera_override.is_finite():
		frame = Rect2(camera_override - frame.size * 0.5, frame.size)
	# Not following, nothing moves them on their rectangle: the camera as if in its middle (before
	# the box was dragged, see layer_offset).
	var cam := frame.get_center() if follow_camera else frame.get_center() - drag_offset
	# The sky's gradient spans the view as it was before the box was dragged, so it moves with
	# the box too.
	var sky := Rect2(frame.position + drag_offset, frame.size) if follow_camera else frame
	# In the game the layers cover the view, wherever the camera goes; in the editor only the
	# rectangle (they would cover the whole 2D view otherwise).
	var cover := view.grow(4.0) if follow_camera and (cover_view or not Engine.is_editor_hint()) else get_effect_rect()
	var poly := PackedVector2Array([cover.position, Vector2(cover.end.x, cover.position.y), cover.end, Vector2(cover.position.x, cover.end.y)])
	var all := all_layers()
	for i in mini(all.size(), _layer_quads.size()):
		var q := _layer_quads[i]
		if q.polygon != poly:
			q.polygon = poly
		var m := _layer_mats[i]
		m.set_shader_parameter("rect_origin", cover.position)
		m.set_shader_parameter("rect_size", cover.size)
		m.set_shader_parameter("view_rect", Vector4(sky.position.x, sky.position.y, sky.size.x, sky.size.y))
		if all[i]:
			m.set_shader_parameter("offset", layer_offset(all[i], cam))

## Starts the foreground from [param id] (see [constant FOREGROUND_IDS]). Returns false for an
## unknown one.
func use_foreground(id: String) -> bool:
	var i := FOREGROUND_IDS.find(id.strip_edges().to_lower())
	if i < 0:
		return false
	foreground = i as Foreground
	return true

## A Parallax field's [param value] (a preset id, a [code]parallax(...)[/code] spec, a scene, or
## empty) with the foreground [param fg] (a [constant FOREGROUND_IDS] id; "none" takes it away):
## [code]parallax(preset=misty_forest, foreground=foliage)[/code].
static func with_foreground(value: String, fg: String) -> String:
	var v := value.strip_edges()
	var want := fg.strip_edges().to_lower()
	var args: Array[String] = []
	var scene := ""
	if v.is_empty() or MDSEnvironment.is_none(v):
		args.append("preset=none")
	elif PRESET_IDS.has(v.to_lower().replace(" ", "_")):
		args.append("preset=" + v.to_lower().replace(" ", "_"))
	elif v.to_lower().begins_with("parallax(") and v.ends_with(")"):
		for a in MDSEnvironment.split_list(v.substr(9, v.length() - 10)):
			if not a.strip_edges().to_lower().begins_with("foreground="):
				args.append(a.strip_edges())
	else:
		scene = v
		args.append("preset=none")
	if want != "none":
		args.append("foreground=" + want)
	var spec := "parallax(%s)" % ", ".join(args)
	if args.size() == 1 and args[0].begins_with("preset="):
		# No foreground left: the plain preset id.
		spec = args[0].trim_prefix("preset=")
		if spec == "none" and not scene.is_empty():
			return scene
	return spec if scene.is_empty() else "%s, %s" % [scene, spec]

## The foreground id a Parallax field's [param value] asks for ("" when none).
static func foreground_of(value: String) -> String:
	var m := RegEx.create_from_string("foreground\\s*=\\s*([A-Za-z_]+)").search(value)
	return m.get_string(1).to_lower() if m else ""

## The foreground layers of [param f], farthest first (in front of the room: they scroll faster
## than it). Dark silhouettes along the room's bottom and top edges, or a mist band.
static func foreground_layers_of(f: Foreground) -> Array[MDSParallaxLayer]:
	var K := MDSParallaxLayer.Kind
	var out: Array[MDSParallaxLayer] = []
	match f:
		Foreground.FOLIAGE:
			out.append(MDSParallaxLayer.make(K.FOREST, {"color": Color("#0b140e"), "color_top": Color("#1c2c1f"), "color_bottom": Color("#0b140e"), "horizon": 1.02, "height": 150.0, "feature_size": 3400.0, "roughness": 0.1, "haze": 0.0, "scroll_scale": Vector2(1.3, 1.12), "seed_value": 2}))
			out.append(MDSParallaxLayer.make(K.FOREST, {"color": Color("#0b140e"), "color_top": Color("#1c2c1f"), "color_bottom": Color("#0b140e"), "horizon": -0.03, "height": 140.0, "feature_size": 2800.0, "roughness": 0.15, "haze": 0.0, "hang": true, "scroll_scale": Vector2(1.22, 1.1), "seed_value": 7}))
		Foreground.CAVE_ROCKS:
			out.append(MDSParallaxLayer.make(K.MOUNTAINS, {"color": Color("#07080a"), "color_top": Color("#07080a"), "color_bottom": Color("#07080a"), "horizon": 1.02, "height": 160.0, "feature_size": 340.0, "roughness": 0.9, "haze": 0.0, "scroll_scale": Vector2(1.28, 1.12), "seed_value": 4}))
			out.append(MDSParallaxLayer.make(K.MOUNTAINS, {"color": Color("#07080a"), "color_top": Color("#07080a"), "color_bottom": Color("#07080a"), "horizon": -0.03, "height": 210.0, "feature_size": 260.0, "roughness": 0.9, "haze": 0.0, "hang": true, "scroll_scale": Vector2(1.2, 1.1), "seed_value": 9}))
		Foreground.RUINS:
			out.append(MDSParallaxLayer.make(K.RUINS, {"color": Color("#0c0b10"), "color_top": Color("#0c0b10"), "color_bottom": Color("#0c0b10"), "horizon": 1.03, "height": 200.0, "feature_size": 1500.0, "haze": 0.0, "scroll_scale": Vector2(1.3, 1.12), "seed_value": 5}))
		Foreground.MIST:
			out.append(MDSParallaxLayer.make(K.FOG, {"color": Color("#d6dee2"), "horizon": 0.93, "height": 120.0, "feature_size": 650.0, "alpha": 0.32, "autoscroll": 14.0, "scroll_scale": Vector2(1.15, 1.05), "seed_value": 3}))
	return out

## The layers of [param p], farthest first.
static func layers_of(p: Preset) -> Array[MDSParallaxLayer]:
	var K := MDSParallaxLayer.Kind
	var out: Array[MDSParallaxLayer] = []
	match p:
		Preset.DUSK_MOUNTAINS:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#1d2340"), "color_bottom": Color("#c9785a"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.CLOUDS, {"color": Color("#7a4a5a"), "color_top": Color("#f0a880"), "horizon": 0.3, "height": 70.0, "feature_size": 700.0, "alpha": 0.45, "autoscroll": 6.0, "scroll_scale": Vector2(0.02, 0.01)}))
			out.append(MDSParallaxLayer.make(K.MOUNTAINS, {"color": Color("#4a3a62"), "color_top": Color("#e8c8d8"), "color_bottom": Color("#b06a68"), "horizon": 0.66, "height": 280.0, "feature_size": 620.0, "haze": 0.55, "scroll_scale": Vector2(0.05, 0.03)}))
			out.append(MDSParallaxLayer.make(K.MOUNTAINS, {"color": Color("#2c2442"), "color_top": Color("#c8a8c8"), "color_bottom": Color("#7a4a58"), "horizon": 0.76, "height": 210.0, "feature_size": 420.0, "haze": 0.4, "roughness": 0.65, "scroll_scale": Vector2(0.15, 0.07), "seed_value": 3}))
			out.append(MDSParallaxLayer.make(K.HILLS, {"color": Color("#17121f"), "color_top": Color("#3a2a3a"), "color_bottom": Color("#2a1a26"), "horizon": 0.9, "height": 110.0, "feature_size": 380.0, "haze": 0.15, "scroll_scale": Vector2(0.3, 0.15)}))
		Preset.MISTY_FOREST:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#93b2ae"), "color_bottom": Color("#e2ebe2"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.FOREST, {"color": Color("#8aa59f"), "color_bottom": Color("#d0ddd6"), "horizon": 0.7, "height": 170.0, "feature_size": 900.0, "haze": 0.5, "scroll_scale": Vector2(0.06, 0.03)}))
			out.append(MDSParallaxLayer.make(K.FOG, {"color": Color("#e4ece6"), "horizon": 0.72, "height": 90.0, "feature_size": 500.0, "alpha": 0.6, "autoscroll": 4.0, "scroll_scale": Vector2(0.1, 0.05)}))
			out.append(MDSParallaxLayer.make(K.FOREST, {"color": Color("#557069"), "color_bottom": Color("#a8bfb6"), "horizon": 0.8, "height": 230.0, "feature_size": 1100.0, "haze": 0.35, "scroll_scale": Vector2(0.18, 0.09), "seed_value": 5}))
			out.append(MDSParallaxLayer.make(K.FOREST, {"color": Color("#22322d"), "color_bottom": Color("#4a5f57"), "horizon": 0.93, "height": 300.0, "feature_size": 1500.0, "haze": 0.1, "roughness": 0.7, "scroll_scale": Vector2(0.35, 0.18), "seed_value": 9}))
		Preset.RUINED_CITY:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#0b0e20"), "color_bottom": Color("#323657"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.STARS, {"color": Color("#d8dcff"), "horizon": 0.6, "height": 400.0, "roughness": 0.3, "scroll_scale": Vector2(0.01, 0.0)}))
			out.append(MDSParallaxLayer.make(K.CITY, {"color": Color("#262a48"), "color_top": Color("#f2d07a"), "color_bottom": Color("#3c4066"), "horizon": 0.74, "height": 260.0, "feature_size": 700.0, "roughness": 0.35, "haze": 0.45, "scroll_scale": Vector2(0.07, 0.04)}))
			out.append(MDSParallaxLayer.make(K.FOG, {"color": Color("#454a72"), "horizon": 0.76, "height": 70.0, "alpha": 0.5, "autoscroll": 5.0, "scroll_scale": Vector2(0.12, 0.06)}))
			out.append(MDSParallaxLayer.make(K.RUINS, {"color": Color("#13152a"), "color_top": Color("#f2d07a"), "color_bottom": Color("#22254a"), "horizon": 0.9, "height": 240.0, "feature_size": 900.0, "haze": 0.15, "scroll_scale": Vector2(0.25, 0.12), "seed_value": 4}))
		Preset.DESERT_DUNES:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#e2b178"), "color_bottom": Color("#f6e2b8"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.DUNES, {"color": Color("#d9a56c"), "color_top": Color("#f2cf98"), "color_bottom": Color("#efd3a6"), "horizon": 0.72, "height": 120.0, "feature_size": 900.0, "haze": 0.5, "scroll_scale": Vector2(0.05, 0.03)}))
			out.append(MDSParallaxLayer.make(K.DUNES, {"color": Color("#c48a52"), "color_top": Color("#e8b77a"), "color_bottom": Color("#d9ab78"), "horizon": 0.82, "height": 150.0, "feature_size": 700.0, "haze": 0.3, "scroll_scale": Vector2(0.15, 0.07), "seed_value": 6}))
			out.append(MDSParallaxLayer.make(K.DUNES, {"color": Color("#a46a38"), "color_top": Color("#d29858"), "color_bottom": Color("#b88050"), "horizon": 0.94, "height": 170.0, "feature_size": 560.0, "haze": 0.1, "scroll_scale": Vector2(0.3, 0.15), "seed_value": 11}))
		Preset.DEEP_CAVERN:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#05070b"), "color_bottom": Color("#121a20"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.CAVE, {"color": Color("#18222a"), "color_bottom": Color("#24323a"), "horizon": 0.85, "height": 230.0, "feature_size": 900.0, "haze": 0.5, "scroll_scale": Vector2(0.1, 0.08)}))
			out.append(MDSParallaxLayer.make(K.STARS, {"color": Color("#6fe0c0"), "horizon": 1.0, "height": 2000.0, "roughness": 0.1, "scroll_scale": Vector2(0.15, 0.1), "seed_value": 2}))
			out.append(MDSParallaxLayer.make(K.CAVE, {"color": Color("#0b1115"), "color_bottom": Color("#141e24"), "horizon": 0.95, "height": 300.0, "feature_size": 700.0, "haze": 0.25, "scroll_scale": Vector2(0.28, 0.2), "seed_value": 7}))
		Preset.SNOWY_PEAKS:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#567cab"), "color_bottom": Color("#d7e6f2"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.MOUNTAINS, {"color": Color("#8ea6c4"), "color_top": Color("#ffffff"), "color_bottom": Color("#c8d8e8"), "horizon": 0.68, "height": 320.0, "feature_size": 700.0, "haze": 0.45, "roughness": 0.7, "scroll_scale": Vector2(0.05, 0.03)}))
			out.append(MDSParallaxLayer.make(K.CLOUDS, {"color": Color("#c8d6e6"), "color_top": Color("#ffffff"), "horizon": 0.62, "height": 60.0, "feature_size": 600.0, "alpha": 0.55, "autoscroll": 8.0, "scroll_scale": Vector2(0.08, 0.04)}))
			out.append(MDSParallaxLayer.make(K.MOUNTAINS, {"color": Color("#5f7896"), "color_top": Color("#eef4ff"), "color_bottom": Color("#8ea6c0"), "horizon": 0.8, "height": 230.0, "feature_size": 480.0, "haze": 0.3, "scroll_scale": Vector2(0.15, 0.08), "seed_value": 4}))
			out.append(MDSParallaxLayer.make(K.FOREST, {"color": Color("#2c3a4c"), "color_bottom": Color("#4a5c70"), "horizon": 0.95, "height": 180.0, "feature_size": 1200.0, "haze": 0.1, "scroll_scale": Vector2(0.3, 0.15), "seed_value": 8}))
		Preset.VOLCANIC:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#160604"), "color_bottom": Color("#6a1e0c"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.CLOUDS, {"color": Color("#2a1410"), "color_top": Color("#a0482a"), "horizon": 0.35, "height": 110.0, "feature_size": 800.0, "alpha": 0.7, "autoscroll": -10.0, "scroll_scale": Vector2(0.03, 0.02)}))
			out.append(MDSParallaxLayer.make(K.MOUNTAINS, {"color": Color("#2a0e0a"), "color_top": Color("#ff6a2a"), "color_bottom": Color("#7a2410"), "horizon": 0.72, "height": 300.0, "feature_size": 520.0, "haze": 0.5, "roughness": 0.8, "scroll_scale": Vector2(0.07, 0.04)}))
			out.append(MDSParallaxLayer.make(K.HILLS, {"color": Color("#140806"), "color_top": Color("#c4401a"), "color_bottom": Color("#3a120a"), "horizon": 0.92, "height": 120.0, "feature_size": 360.0, "haze": 0.2, "roughness": 0.9, "scroll_scale": Vector2(0.3, 0.15), "seed_value": 5}))
		Preset.NIGHT_SKY:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#04050d"), "color_bottom": Color("#1a1f3d"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.STARS, {"color": Color("#e8ecff"), "horizon": 0.9, "height": 2000.0, "roughness": 0.5, "scroll_scale": Vector2(0.01, 0.0)}))
			out.append(MDSParallaxLayer.make(K.MOUNTAINS, {"color": Color("#151a33"), "color_top": Color("#3a4478"), "color_bottom": Color("#1c2244"), "horizon": 0.76, "height": 240.0, "feature_size": 560.0, "haze": 0.35, "roughness": 0.6, "scroll_scale": Vector2(0.05, 0.03), "seed_value": 6}))
			out.append(MDSParallaxLayer.make(K.HILLS, {"color": Color("#0b0e1d"), "color_top": Color("#2a3260"), "color_bottom": Color("#141936"), "horizon": 0.86, "height": 140.0, "feature_size": 600.0, "haze": 0.2, "scroll_scale": Vector2(0.15, 0.08)}))
		Preset.SUNKEN_GARDEN:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#2c463a"), "color_bottom": Color("#88aa90"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.RUINS, {"color": Color("#46645a"), "color_bottom": Color("#7c9c8a"), "horizon": 0.72, "height": 230.0, "feature_size": 800.0, "haze": 0.5, "scroll_scale": Vector2(0.06, 0.03)}))
			out.append(MDSParallaxLayer.make(K.FOG, {"color": Color("#a6c6ae"), "horizon": 0.75, "height": 80.0, "alpha": 0.55, "autoscroll": 3.0, "scroll_scale": Vector2(0.1, 0.05)}))
			out.append(MDSParallaxLayer.make(K.FOREST, {"color": Color("#26392f"), "color_bottom": Color("#3e5446"), "horizon": 0.92, "height": 220.0, "feature_size": 1300.0, "haze": 0.15, "roughness": 0.8, "scroll_scale": Vector2(0.3, 0.15), "seed_value": 3}))
		Preset.DUSTY_WASTES:
			out.append(MDSParallaxLayer.make(K.SKY, {"color_top": Color("#1b2128"), "color_bottom": Color("#525b62"), "scroll_scale": Vector2.ZERO}))
			out.append(MDSParallaxLayer.make(K.RUINS, {"color": Color("#363f47"), "color_bottom": Color("#4c565e"), "horizon": 0.74, "height": 190.0, "feature_size": 1000.0, "haze": 0.55, "roughness": 0.3, "scroll_scale": Vector2(0.05, 0.03)}))
			out.append(MDSParallaxLayer.make(K.FOG, {"color": Color("#6c757c"), "horizon": 0.78, "height": 110.0, "feature_size": 700.0, "alpha": 0.5, "autoscroll": 25.0, "scroll_scale": Vector2(0.1, 0.05)}))
			out.append(MDSParallaxLayer.make(K.DUNES, {"color": Color("#232a31"), "color_top": Color("#3c454c"), "color_bottom": Color("#323a41"), "horizon": 0.93, "height": 140.0, "feature_size": 800.0, "haze": 0.2, "scroll_scale": Vector2(0.28, 0.14), "seed_value": 4}))
	return out
