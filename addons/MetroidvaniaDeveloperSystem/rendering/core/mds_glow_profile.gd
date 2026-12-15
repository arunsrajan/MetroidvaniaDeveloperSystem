@tool
class_name MDSGlowProfile
extends Resource
## How an [MDSGlow] makes one object glow: which parts shine and how strongly (the core), the soft
## halo around its outline (the aura), a slow pulse, and the light it throws on what is around it.
## A Look gives whole groups a profile ([member MDSPipelineAsset.glow_by_group]: the player, the
## enemies, the bosses); [method preset] makes the usual ones.

## The glow's colour (the aura's, and the core's where [member art_color] is below 1).
@export var color := Color(0.72, 0.95, 1.0)
## How strongly the glowing parts shine (1: as painted; higher blooms more).
@export_range(0.0, 16.0, 0.05) var strength := 3.0
## How much the glowing parts keep their own painted colour (1) instead of [member color] (0).
@export_range(0.0, 1.0, 0.01) var art_color := 1.0
## Without a glow mask, which pixels glow: those at least this bright (0: the whole object,
## 1: none). A mask (a copy of the sprite sheet keeping only the glowing parts, named like the
## sheet with "_glow" added) always wins.
@export_range(0.0, 1.0, 0.01) var bright_threshold := 0.75
@export_group("Aura")
## A soft halo around the object's outline, outside it (the object itself is not tinted): 0 none.
@export_range(0.0, 4.0, 0.01) var aura := 0.0
## How far the halo reaches beyond the outline, in pixels of the sprite.
@export_range(1.0, 32.0, 0.5) var aura_size := 6.0
@export_group("Pulse")
## A slow breathing of the glow (0 steady, 1 down to nothing).
@export_range(0.0, 1.0, 0.01) var pulse := 0.0
## Pulses a second.
@export_range(0.01, 10.0, 0.01) var pulse_speed := 0.5
@export_group("Light")
## The glowing parts are not darkened in dark places (they light themselves, with an
## [MDSLightPass]).
@export var self_lit := false
## A soft light that follows the object and lights what is around it (0: none), in pixels.
@export_range(0.0, 1024.0, 1.0) var light_radius := 0.0
## How bright that light is.
@export_range(0.0, 4.0, 0.01) var light_energy := 0.6
@export_group("Without a pipeline")
## When no pipeline runs (the Compatibility renderer, or a game without a Look) the glow is drawn
## straight over the picture, softer: no bloom, but still a glow.
@export var fallback := true
## How strong that drawn glow is.
@export_range(0.0, 2.0, 0.01) var fallback_strength := 0.35

## The preset profiles, by name.
const PRESETS := ["player", "enemy", "boss", "pickup", "environment"]

## A profile for [param kind]: "player" (bright eyes and a cyan halo, its own light), "enemy"
## (eyes and markings), "boss" (a strong but restrained violet aura), "pickup" (all of it glows,
## pulsing), "environment" (glowing plants and lamps light what is around them). Null for an
## unknown name.
static func preset(kind: String) -> MDSGlowProfile:
	var p := MDSGlowProfile.new()
	p.resource_name = kind
	match kind:
		"player":
			p.color = Color(0.72, 0.95, 1.0)
			p.strength = 3.0
			p.art_color = 0.5
			p.bright_threshold = 0.8
			p.aura = 0.3
			p.aura_size = 5.0
			p.light_radius = 140.0
			p.light_energy = 0.5
		"enemy":
			p.color = Color(0.55, 1.0, 0.45)
			p.strength = 2.2
			p.art_color = 1.0
			p.bright_threshold = 0.75
			p.aura = 0.06
			p.aura_size = 4.0
		"boss":
			# Present but not overpowering: a big sprite with a big halo floods the screen.
			p.color = Color(0.85, 0.5, 1.0)
			p.strength = 1.4
			p.art_color = 0.6
			p.bright_threshold = 0.75
			p.aura = 0.09
			p.aura_size = 7.0
			p.pulse = 0.2
			p.pulse_speed = 0.35
			p.light_radius = 120.0
			p.light_energy = 0.35
		"pickup":
			p.color = Color(1.0, 0.9, 0.5)
			p.strength = 1.5
			p.art_color = 1.0
			p.bright_threshold = 0.0
			p.aura = 0.4
			p.aura_size = 4.0
			p.pulse = 0.35
			p.pulse_speed = 1.0
			p.light_radius = 64.0
			p.light_energy = 0.4
			p.self_lit = true
		"environment":
			p.color = Color(0.6, 1.0, 0.95)
			p.strength = 1.7
			p.art_color = 1.0
			p.bright_threshold = 0.7
			p.self_lit = true
		_:
			return null
	return p

## The glow's brightness at [param time] seconds, with the pulse (1 at its brightest).
func intensity_at(time: float, phase := 0.0) -> float:
	if pulse <= 0.0:
		return 1.0
	return 1.0 - pulse * (0.5 - 0.5 * cos(TAU * time * pulse_speed + phase))
