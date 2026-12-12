@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSDustMotes
extends GPUParticles2D
## Dust hanging in the air that only shows where light falls on it: motes drifting through a
## light shaft or around a lantern sparkle, the rest stay dark. Drawn on the Dust render layer
## ([constant MDSRenderLayers.DUST]), which an [MDSAtmospherePass] lights with the shafts and
## the light buffer; without one the motes aren't seen. Covers [member area] around itself.

## The box the motes drift in (px, centred on the node).
@export var area := Vector2(640, 360):
	set(v):
		area = v
		_configure()
## Size of a mote (px).
@export_range(0.5, 8.0) var mote_size := 1.6:
	set(v):
		mote_size = v
		_configure()
## Which way they drift (px per second); each mote wanders around it.
@export var drift := Vector2(4, -2):
	set(v):
		drift = v
		_configure()
## Color of a mote (the light it catches tints it too).
@export var color := Color(1.0, 0.95, 0.85):
	set(v):
		color = v
		_configure()

func _init() -> void:
	amount = 80
	lifetime = 10.0
	preprocess = 10.0
	local_coords = false
	_configure()

func _ready() -> void:
	MDSRenderLayers.mark_dust(self)
	_configure()

## Sets up the particles from the fields (also called when one changes).
func _configure() -> void:
	var m := process_material as ParticleProcessMaterial
	if m == null:
		m = ParticleProcessMaterial.new()
		process_material = m
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(area.x / 2.0, area.y / 2.0, 0.0)
	m.gravity = Vector3.ZERO
	var speed := drift.length()
	m.direction = Vector3(drift.x, drift.y, 0.0).normalized() if speed > 0.0 else Vector3.RIGHT
	m.spread = 60.0
	m.initial_velocity_min = speed * 0.5
	m.initial_velocity_max = speed * 1.5 + 2.0
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 2.0
	m.turbulence_noise_scale = 6.0
	m.scale_min = 0.6
	m.scale_max = 1.4
	m.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color.WHITE)
	fade.add_point(0.8, Color.WHITE)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	m.color_ramp = ramp
	texture = _dot(maxi(int(ceil(mote_size * 2.0)), 2))
	visibility_rect = Rect2(-area / 2.0 - Vector2(64, 64), area + Vector2(128, 128))

## A soft round dot [param px] across.
static func _dot(px: int) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = px
	t.height = px
	return t
