@tool
class_name MDSHealthBar
extends Control
## A bar of health: one piece, not a mark for each point. [MDSHud] shows the player's health, mana and
## the boss's with it ([member MDSHud.health_look]), and it can stand anywhere else ([method show_value]).
##
## - A hit takes its piece off at once. The piece stays a moment in another color, then drains away,
##   so the player sees how much it cost.
## - Healing shows first how far it will go, then the bar flows up to there with a light running along.
## - With little left ([member low_share]) it changes color and beats.
## - A higher maximum makes it longer: the bar grows, it doesn't get finer.
##
## What it is made of comes from its [member look] ([MDSMenuTheme], its "In the game" part); without
## one it is plain, in the kit's colors.

enum Kind { HEALTH, MANA, BOSS }

const SHADER := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/ui/mds_bar.gdshader")
## How long (s) a piece just lost stays before it drains.
const HOLD := 0.45

@export var kind := Kind.HEALTH:
	set(value):
		kind = value
		_dress()
## The theme it wears. Null: the kit's own colors.
@export var look: MDSMenuTheme:
	set(value):
		look = value
		_dress()
## At this share of the maximum and under it beats, as little is left (0: never).
@export_range(0.0, 1.0, 0.01) var low_share := 0.3
## A small mark every so much health along its lower edge (0: none).
@export var mark_every := 0.0
## Marks across it at these shares (a boss's phases).
var marks: PackedFloat32Array = []:
	set(value):
		if marks != value:
			marks = value
			if _trim:
				_trim.queue_redraw()

var current := 0
var maximum := 0
var _shown := 0.0 ## the share filled now
var _trail := 0.0 ## up to where what was lost still shows
var _hold := 0.0
var _low := 0.0
var _flash := 0.0
var _gain := 0.0
var _jolt := 0.0
var _under: Control
var _face: Control
var _trim: Control

static var _plain: MDSMenuTheme

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_under = _layer(_draw_under)
	_face = _layer(_draw_face)
	_trim = _layer(_draw_trim)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	_face.material = m
	_dress()

func _layer(on_draw: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(on_draw)
	add_child(c, false, Node.INTERNAL_MODE_FRONT)
	return c

## The theme it is drawn with: its own, else one in the kit's colors.
func get_look() -> MDSMenuTheme:
	if look:
		return look
	if not _plain:
		_plain = MDSMenuTheme.new()
	return _plain

func _dress() -> void:
	if not _face:
		return
	var l := get_look()
	var m := _face.material as ShaderMaterial
	var colors: Array = [[l.health_deep, l.health], [l.mana_deep, l.mana], [l.boss_deep, l.boss]][kind]
	m.set_shader_parameter(&"surface", int(l.bar_surface))
	m.set_shader_parameter(&"empty", l.bar_empty)
	m.set_shader_parameter(&"deep", colors[0])
	m.set_shader_parameter(&"bright", colors[1])
	m.set_shader_parameter(&"lost", l.health_lost)
	m.set_shader_parameter(&"low_color", l.health_low)
	m.set_shader_parameter(&"motion", l.motion)
	_redraw()

func _redraw() -> void:
	for c: Control in [_under, _face, _trim]:
		if c:
			c.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_redraw()

## Shows [param now] of [param most]. What changed since is played: lost health drains, healing flows
## in ([param at_once]: neither, as when a game is loaded).
func show_value(now: int, most: int, at_once := false) -> void:
	var before := _share()
	var first := maximum <= 0
	current = now
	var same_most := maximum == most
	if not same_most and maximum > 0 and most > 0:
		# The bar is longer now: the same health is a smaller share of it.
		var k := float(maximum) / most
		_shown = minf(1.0, _shown * k)
		_trail = minf(1.0, _trail * k)
		before *= k
	maximum = most
	var share := _share()
	if at_once or first:
		_shown = share
		_trail = share
		_flash = 0.0
		_gain = 0.0
		_jolt = 0.0
	elif share < before - 0.0001:
		_trail = maxf(_trail, _shown)
		_hold = HOLD
		if kind != Kind.MANA:
			_flash = MDSOptions.flash
			_jolt = MDSOptions.shake
	elif share > before + 0.0001 and kind != Kind.MANA:
		_gain = 1.0
	_send()

func _share() -> float:
	return clampf(float(current) / maximum, 0.0, 1.0) if maximum > 0 else 0.0

## Whether something on it still moves.
func is_moving() -> bool:
	return absf(_shown - _share()) > 0.0005 or _trail - _share() > 0.0005 or _flash > 0.0 or _gain > 0.0 or _jolt > 0.0

## The share filled now, and up to where what was lost still shows (for tests).
func get_shown() -> Vector2:
	return Vector2(_shown, maxf(_trail, _shown))

## Whether it says that little is left.
func is_low() -> bool:
	return kind == Kind.HEALTH and current > 0 and _share() <= low_share + 0.0001

func _process(delta: float) -> void:
	var share := _share()
	if _shown > share:
		_shown = maxf(share, lerpf(_shown, share, 1.0 - exp(-26.0 * delta)) - delta * 0.12)
	elif _shown < share:
		_shown = minf(share, _shown + delta * maxf(0.32, (share - _shown) * 3.4))
	if _hold > 0.0:
		_hold -= delta
	elif _trail > _shown:
		_trail = maxf(_shown, _trail - delta * maxf(0.16, (_trail - _shown) * 3.2))
	_trail = maxf(_trail, _shown)
	_flash = maxf(0.0, _flash - delta * 7.0)
	_gain = maxf(0.0, _gain - delta * 1.25)
	_low = move_toward(_low, 1.0 if is_low() else 0.0, delta * 3.0)
	if _jolt > 0.0:
		_jolt = maxf(0.0, _jolt - delta * 4.0)
		var by := Vector2(sin(_jolt * 34.0) * 3.4 * _jolt, cos(_jolt * 27.0) * 1.8 * _jolt)
		for c: Control in [_under, _face, _trim]:
			c.position = by
	_send()

func _send() -> void:
	var m := _face.material as ShaderMaterial
	var least := 3.0 / maxf(size.x, 1.0) if current > 0 else 0.0 # the last bit of health still shows
	m.set_shader_parameter(&"amount", maxf(_shown, least))
	m.set_shader_parameter(&"trail", maxf(_trail, least))
	m.set_shader_parameter(&"coming", _share() if _shown < _share() else 0.0)
	m.set_shader_parameter(&"low", _low)
	m.set_shader_parameter(&"flash", _flash)
	m.set_shader_parameter(&"gain", _gain)
	m.set_shader_parameter(&"step_px", mark_every / maximum * size.x if maximum > 0 else 0.0)

# --- Drawing ----------------------------------------------------------------------------------------

func _points(grow := 0.0) -> PackedVector2Array:
	var l := get_look()
	var r := Rect2(Vector2.ZERO, size).grow(grow)
	var h := r.size.y
	# How far each frame's corners reach in, for a shape this low.
	var corner: float = {MDSMenuArt.Frame.HEX: h * 0.5, MDSMenuArt.Frame.SLANT: h * 0.6, MDSMenuArt.Frame.CUT: h * 0.5, MDSMenuArt.Frame.LEAF: h * 0.5, MDSMenuArt.Frame.PLATE: h * 0.28, MDSMenuArt.Frame.CONCAVE: h * 0.3, MDSMenuArt.Frame.PIXEL: 3.0}.get(l.bar_frame, h * 0.5)
	if l.bar_frame == MDSMenuArt.Frame.PIXEL and h < 14.0:
		return MDSMenuArt.frame_points(MDSMenuArt.Frame.PLATE, r, 2.0) # too low for its steps
	return MDSMenuArt.frame_points(l.bar_frame, r, corner)

func _draw_under() -> void:
	if size.x < 4.0:
		return
	var l := get_look()
	var rid := _under.get_canvas_item()
	# A dark rim, so that it stands before any background.
	MDSMenuArt.soft(rid, _points(1.0), Color(0, 0, 0, 0.16), 5.0, Vector2(0, 1.5))
	var body := _points(2.5)
	if l.depth > 0.0:
		MDSMenuArt.sides(rid, body, minf(3.0, l.depth * 0.4), Color(l.depth_color, 1.0))
	MDSMenuArt.fill(rid, body, Color(l.line.darkened(0.72), 0.95))

func _draw_face() -> void:
	(_face.material as ShaderMaterial).set_shader_parameter(&"area", size)
	if size.x >= 4.0:
		RenderingServer.canvas_item_add_polygon(_face.get_canvas_item(), _points(), PackedColorArray([Color.WHITE]))

func _draw_trim() -> void:
	if size.x < 4.0:
		return
	var l := get_look()
	var rid := _trim.get_canvas_item()
	for m in marks:
		var x := clampf(m, 0.0, 1.0) * size.x
		MDSMenuArt.stroke(rid, PackedVector2Array([Vector2(x, 0), Vector2(x, size.y)]), Color(l.line.darkened(0.72), 0.9), 3.0)
		MDSMenuArt.stroke(rid, PackedVector2Array([Vector2(x, 0), Vector2(x, size.y)]), Color(l.line, 0.95), 1.2)
	MDSMenuArt.line(rid, _points(1.0), Color(l.line, maxf(l.line.a, 0.9)), 1.4 if kind == Kind.MANA else 1.8)
	if kind == Kind.MANA:
		return
	_cap(rid, l, Vector2(size.x, size.y * 0.5), 1.0)
	if kind == Kind.BOSS:
		_cap(rid, l, Vector2(0.0, size.y * 0.5), -1.0)

## What the bar ends in, at [param to] ([param side]: 1 its right end, -1 its left one).
func _cap(rid: RID, l: MDSMenuTheme, to: Vector2, side: float) -> void:
	var h := size.y
	var c := l.ornament_color
	var rim := Color(l.line.darkened(0.72), 0.95)
	match l.ornament:
		MDSMenuArt.Ornament.DIAMONDS:
			var o := to + Vector2(side * h * 0.42, 0)
			var big := PackedVector2Array([o + Vector2(0, -h * 0.62), o + Vector2(h * 0.42, 0), o + Vector2(0, h * 0.62), o + Vector2(-h * 0.42, 0)])
			MDSMenuArt.line(rid, big, rim, 3.4)
			MDSMenuArt.fill(rid, big, c.lightened(0.2), c.darkened(0.25), true)
			MDSMenuArt.line(rid, big, Color(1, 1, 1, 0.5), 1.0)
		MDSMenuArt.Ornament.RIVETS:
			var plate := Rect2(to + Vector2(-h * 0.35 if side > 0.0 else -h * 0.25, -h * 0.75), Vector2(h * 0.6, h * 1.5))
			var pts := MDSMenuArt.frame_points(MDSMenuArt.Frame.PLATE, plate, 3.0)
			MDSMenuArt.line(rid, pts, rim, 3.0)
			MDSMenuArt.fill(rid, pts, l.line.lightened(0.25), l.line.darkened(0.3), true)
			MDSMenuArt.rivet(rid, plate.get_center() + Vector2(0, -h * 0.48), h * 0.13, c)
			MDSMenuArt.rivet(rid, plate.get_center() + Vector2(0, h * 0.48), h * 0.13, c)
		MDSMenuArt.Ornament.LEAVES:
			for k: Array in [[-0.55, 0.95], [0.35, 0.8], [-0.1, 1.1]]:
				var a: float = k[0]
				MDSMenuArt.leaf(rid, to + Vector2(-side * 2.0, 0), a if side > 0.0 else PI - a, h * float(k[1]), c.lerp(c.lightened(0.3), absf(a)))
		MDSMenuArt.Ornament.BRACKETS:
			var o := to + Vector2(side * 6.0, 0)
			for w: Array in [[5.0, rim], [2.4, c]]:
				MDSMenuArt.stroke(rid, PackedVector2Array([o + Vector2(-side * 6.0, -h * 0.5 - 4.0), o + Vector2(0, -h * 0.5 - 4.0), o + Vector2(0, h * 0.5 + 4.0), o + Vector2(-side * 6.0, h * 0.5 + 4.0)]), w[1], w[0])
		MDSMenuArt.Ornament.CORNERS:
			var o := to + Vector2(side * h * 0.5, 0)
			for lobe: Vector2 in [Vector2(0, -0.34), Vector2(side * 0.34, 0), Vector2(0, 0.34)]:
				MDSMenuArt.dot(rid, o + lobe * h, h * 0.30, rim)
			for lobe: Vector2 in [Vector2(0, -0.34), Vector2(side * 0.34, 0), Vector2(0, 0.34)]:
				MDSMenuArt.dot(rid, o + lobe * h, h * 0.20, c)
			MDSMenuArt.dot(rid, o, h * 0.15, l.health)
		MDSMenuArt.Ornament.TAPE:
			var o := to + Vector2(-side * 3.0, 0)
			var pts := Transform2D(side * 0.12, o) * PackedVector2Array([Vector2(-h * 0.32, -h * 0.85), Vector2(h * 0.32, -h * 0.85), Vector2(h * 0.32, h * 0.85), Vector2(-h * 0.32, h * 0.85)])
			MDSMenuArt.soft(rid, pts, Color(0, 0, 0, 0.12), 2.0, Vector2(0, 1))
			MDSMenuArt.fill(rid, pts, Color(c, 1.0))
