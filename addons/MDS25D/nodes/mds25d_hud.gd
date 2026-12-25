@tool
@icon("res://addons/MDS25D/icons/mds25d_hud.svg")
class_name MDS25DHud
extends MDSHud
## [MDSHud] with marks of health that fit the game: pictures of your own ([member full_mark],
## [member empty_mark]) or a shape drawn here ([member mark]), with a soft light behind the full
## ones. Everything else is MDSHud's. The size of a mark is [member MDSHud.mask_size].

enum Mark { MASK, SEED, LEAF, DROP, FLAME }

## A mark's shape while it has no picture. MASK: MDSHud's own.
@export var mark: Mark = Mark.SEED:
	set(v):
		mark = v
		queue_redraw()
## A picture for each point of health the player has, tinted with [member MDSHud.full_color].
@export var full_mark: Texture2D
## ...and for each it has lost, tinted with [member MDSHud.empty_color] (empty: the full one).
@export var empty_mark: Texture2D
## A soft light behind the full marks (its alpha is the strength; 0: none).
@export var glow_color := Color(1.0, 0.9, 0.6, 0.18)
## A darker mark behind each one, so it also reads before a bright sky (alpha 0: none).
@export var shade_color := Color(0.16, 0.08, 0.22, 0.6)

func _draw_mask(c: Vector2, full: bool) -> void:
	var s := mask_size * 0.5
	var color := full_color if full else empty_color
	if full and glow_color.a > 0.0:
		for i in 3:
			draw_circle(c, s * (1.9 - i * 0.3), Color(glow_color, glow_color.a * 0.4))
	if shade_color.a > 0.0 and mark != Mark.MASK:
		for o: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, 2)]:
			_draw_shape(c + o, s, shade_color, full)
	_draw_shape(c, s, color, full)

func _draw_shape(c: Vector2, s: float, color: Color, full: bool) -> void:
	var picture := full_mark if full or not empty_mark else empty_mark
	if picture:
		draw_texture_rect(picture, Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0), false, color)
		return
	match mark:
		Mark.SEED:
			_draw_seed(c, s, color)
		Mark.LEAF:
			draw_colored_polygon(_blade(c, s, 0.55), color)
			draw_line(c + Vector2(0, -s * 0.7), c + Vector2(0, s * 1.1), Color(color.darkened(0.35), color.a), maxf(1.0, s * 0.1), true)
		Mark.DROP:
			draw_colored_polygon(_drop(c, s, 1.0), color)
		Mark.FLAME:
			draw_colored_polygon(_drop(c, s, 0.8), color)
			draw_colored_polygon(_drop(c + Vector2(0, s * 0.3), s * 0.5, 0.8), Color(color.lightened(0.5), color.a))
		_:
			super._draw_mask(c, full)

## A seed on its parachute: a fan of fine hairs, a stem and the seed under it.
func _draw_seed(c: Vector2, s: float, color: Color) -> void:
	var top := c + Vector2(0, -s * 0.05)
	var width := maxf(1.0, s * 0.09)
	for i in 9:
		var a := deg_to_rad(-90.0 + (i - 4) * 21.0)
		var tip := top + Vector2(cos(a), sin(a)) * s * (0.98 - 0.02 * absf(i - 4))
		draw_line(top, tip, color, width, true)
		draw_circle(tip, s * 0.11, color)
	draw_line(top, c + Vector2(0, s * 0.6), color, width, true)
	draw_colored_polygon(_blade(c + Vector2(0, s * 0.72), s * 0.36, 0.5), color)

static func _blade(c: Vector2, s: float, wide: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		out.append(c + Vector2(sin(a) * absf(sin(a * 0.5)) * wide * s * 1.3, -cos(a) * s))
	return out

static func _drop(c: Vector2, s: float, wide: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		out.append(c + Vector2(sin(a) * pow(absf(sin(a * 0.5)), 1.4) * wide * s * 0.95, -cos(a) * s))
	return out
