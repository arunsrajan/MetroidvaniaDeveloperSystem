@tool
class_name MDS25DBiome
extends RefCounted
## The starter biomes of the 2.5D dock's gallery: complete looks for a place, each an
## [MDS25DRoomStyle] with a kit, made from built-in shapes only. [method make] makes one; the simple
## controls ([method density], [method ruins], [method haze], [method main_color], [method shuffle])
## read and change the one or two settings behind them. A place gets one with the value
## [constant MDS25DView.ROOM_STYLE_KEY]; [MDS25DBiomePlaces] does that and keeps the files.

const NAMES := ["sandstone", "castle", "temple", "forest", "cave", "ruins"]
const TITLES := {"sandstone": "Sandstone", "castle": "Castle", "temple": "Temple", "forest": "Forest", "cave": "Cave", "ruins": "Ruins"}
const ABOUT := {
	"sandstone": "Warm stone halls with arches behind, in a pale haze.",
	"castle": "Grey stone in a blue dusk.",
	"temple": "Sandstone with blue bands.",
	"forest": "Earth with grass on top, trees behind, bushes and mushrooms.",
	"cave": "Dark rock, stalagmites, glowing crystals.",
	"ruins": "Mossy stone, broken columns, fallen blocks.",
}
## On a style: the biome it was made from. The dock changes only styles that have it.
const META := &"mds25d_biome"
## The most pieces and ruins the simple controls go up to.
const MAX_DENSITY := 3.0
const MAX_RUINS := 24.0

const _STONE := ["stone_color", "top_color", "ledge_color", "rock_color", "inner_color", "arcade_color", "ruin_color"]
const _GREEN := ["top_color", "ledge_color"]
const _STONE_PROPS := ["rock", "pillar", "stalagmite", "arch"]
const _GREEN_PROPS := ["tree", "pine", "bush", "grass"]

## The biome called [param name] (one of [constant NAMES]), or null.
static func make(name: String) -> MDS25DRoomStyle:
	if not NAMES.has(name):
		return null
	var style := MDS25DRoomStyle.new()
	style.set_meta(META, name)
	style.kit = MDS25DRoomKit.preset(name)
	# Changing one thing leaves the others where they were.
	style.kit.separate_seeds = true
	match name:
		"forest":
			_forest(style.kit)
			# The trees stand on it, behind the way.
			style.depth_back = 9.0
		"cave":
			_cave(style.kit)
			style.depth_back = 8.0
		"ruins":
			_ruins(style.kit)
	return style

## The biome [param style] was made from ("" for one of your own, or null).
static func name_of(style: MDS25DRoomStyle) -> String:
	return str(style.get_meta(META, "")) if style else ""

## A copy of [param style] that shares nothing that the controls change with it, or with the files its
## kit and rules may be in.
static func copy(style: MDS25DRoomStyle) -> MDS25DRoomStyle:
	var out := style.duplicate() as MDS25DRoomStyle
	if style.kit:
		out.kit = style.kit.duplicate() as MDS25DRoomKit
		var rules: Array[MDS25DRule] = []
		for r in style.kit.rules:
			var one := r.duplicate() as MDS25DRule if r else null
			if one is MDS25DScatterRule:
				var pieces: Array[MDS25DScatterPiece] = []
				for p in (r as MDS25DScatterRule).pieces:
					pieces.append(p.duplicate() as MDS25DScatterPiece if p else null)
				(one as MDS25DScatterRule).pieces = pieces
			rules.append(one)
		out.kit.rules = rules
	return out

# --- The simple controls ------------------------------------------------------------------------------

## How much grows and lies about, next to what the biome was made with (1).
static func density(style: MDS25DRoomStyle) -> float:
	return style.kit.scatter_amount if style and style.kit else 0.0

## Whether [param style] scatters anything, so that [method density] matters.
static func has_pieces(style: MDS25DRoomStyle) -> bool:
	return style != null and style.kit != null and style.kit.rules.any(func(r: MDS25DRule) -> bool: return r is MDS25DScatterRule and r.enabled)

static func set_density(style: MDS25DRoomStyle, amount: float) -> void:
	style.kit.scatter_amount = clampf(amount, 0.0, MAX_DENSITY)

## Broken stone far behind, per 1000 px of room (0: none).
static func ruins(style: MDS25DRoomStyle) -> float:
	return style.kit.ruin_density if style and style.kit and style.kit.ruins else 0.0

static func set_ruins(style: MDS25DRoomStyle, amount: float) -> void:
	style.kit.ruins = amount > 0.0
	if amount > 0.0:
		style.kit.ruin_density = minf(amount, MAX_RUINS)

static func haze(style: MDS25DRoomStyle) -> float:
	return style.kit.haze if style and style.kit else 0.0

static func set_haze(style: MDS25DRoomStyle, amount: float) -> void:
	style.kit.haze = clampf(amount, 0.0, 1.0)

## The color the biome is known by: its stone, or a forest's green.
static func main_color(style: MDS25DRoomStyle) -> Color:
	return style.kit.get(_main(style)) if style and style.kit else Color.WHITE

## Sets [method main_color]; the biome's other shades of stone (a forest's: of green) go with it.
static func set_main_color(style: MDS25DRoomStyle, color: Color) -> void:
	# From the biome as it was made, so going back to a color gives the same shades again.
	var from := make(name_of(style))
	if not from:
		from = copy(style)
	var main := _main(style)
	var was: Color = from.kit.get(main)
	var green := main == "top_color"
	for key: String in (_GREEN if green else _STONE):
		style.kit.set(key, _shifted(from.kit.get(key), was, color))
	for i in mini(style.kit.rules.size(), from.kit.rules.size()):
		var rule := style.kit.rules[i] as MDS25DScatterRule
		var old := from.kit.rules[i] as MDS25DScatterRule
		if not rule or not old:
			continue
		for k in mini(rule.pieces.size(), old.pieces.size()):
			var p := rule.pieces[k]
			if p and old.pieces[k] and p.prop == old.pieces[k].prop and old.pieces[k].color.a > 0.0 and (_GREEN_PROPS if green else _STONE_PROPS).has(p.prop):
				p.color = _shifted(old.pieces[k].color, was, color)
	style.kit.set(main, Color(color, 1.0))

## Another room of the same kind: everything picked at random is picked again.
static func shuffle(style: MDS25DRoomStyle) -> void:
	var old := style.kit.seed
	while style.kit.seed == old:
		style.kit.seed = randi_range(1, 999999)

static func _main(style: MDS25DRoomStyle) -> String:
	return "top_color" if name_of(style) == "forest" else "stone_color"

static func _shifted(c: Color, was: Color, now: Color) -> Color:
	var out := c
	for i in 3:
		out[i] = clampf(c[i] * now[i] / maxf(was[i], 0.02), 0.0, 1.0)
	return out

# --- The biomes ---------------------------------------------------------------------------------------

static func _piece(prop: String, size: float, color: String, weight := 1.0) -> MDS25DScatterPiece:
	var p := MDS25DScatterPiece.new()
	p.prop = prop
	p.size = size
	p.color = Color(color)
	p.weight = weight
	return p

## A scatter rule; [param offset] sets it apart from the others on its surface.
static func _scatter(surface: MDS25DScatterRule.Surface, density_: float, spacing: float, pieces: Array[MDS25DScatterPiece], offset := 0) -> MDS25DScatterRule:
	var r := MDS25DScatterRule.new()
	r.surface = surface
	r.density = density_
	r.spacing = spacing
	r.pieces = pieces
	r.seed_offset = offset
	return r

static func _forest(k: MDS25DRoomKit) -> void:
	k.rough_stone = true
	k.stone_color = Color("#6b5846")
	k.rock_color = Color("#5c4c3e")
	k.top_color = Color("#6f9a45")
	k.ledge_color = Color("#547d36")
	k.inner_color = Color("#4d4136")
	k.ruin_color = Color("#87907f")
	k.haze_color = Color("#a9c4b4")
	k.haze = 0.45
	k.border_width = 30.0
	k.ledge_blocks = false
	k.supports = false
	k.arcade = false
	k.ruins = false
	k.platform_height = 30.0
	k.rules = MDS25DRoomKit.built_in_rules()
	var trees := _scatter(MDS25DScatterRule.Surface.FLOOR, 14.0, 90.0, [_piece("tree", 4.6, "#5f8a3e", 1.0), _piece("pine", 5.4, "#3c6b45", 1.3)], 2)
	trees.depth_near = 3.2
	trees.depth_far = 9.0
	var bushes := _scatter(MDS25DScatterRule.Surface.FLOOR, 5.0, 90.0, [_piece("bush", 0.7, "#64933f", 2.0), _piece("rock", 0.5, "#7d7f78", 1.0), _piece("mushroom", 0.5, "#c9563f", 0.7)])
	var grass := _scatter(MDS25DScatterRule.Surface.FLOOR, 22.0, 26.0, [_piece("grass", 0.45, "#7dad4c")], 1)
	k.rules.append_array([trees, bushes, grass])

static func _cave(k: MDS25DRoomKit) -> void:
	k.rough_stone = true
	k.stone_color = Color("#6a6878")
	k.rock_color = Color("#565464")
	k.top_color = Color("#7d7b8c")
	k.ledge_color = Color("#4f4d5c")
	k.inner_color = Color("#3b3a47")
	k.ruin_color = Color("#4b5064")
	k.haze_color = Color("#252b3f")
	k.haze = 0.5
	k.border_width = 0.0
	k.ledges = false
	k.supports = false
	k.arcade = false
	k.ruins = false
	k.rules = MDS25DRoomKit.built_in_rules()
	var far := _scatter(MDS25DScatterRule.Surface.FLOOR, 9.0, 110.0, [_piece("stalagmite", 4.5, "#4c5068"), _piece("rock", 2.6, "#434659")], 2)
	far.depth_near = 3.2
	far.depth_far = 8.0
	far.sink = 24.0
	var floor_ := _scatter(MDS25DScatterRule.Surface.FLOOR, 7.0, 70.0, [_piece("stalagmite", 0.9, "#6d6a7a", 2.0), _piece("rock", 0.5, "#64626f", 2.0),
		_piece("crystal", 0.9, "#6fd0ff", 1.0), _piece("mushroom", 0.5, "#8a7bff", 1.0)])
	var hanging := _scatter(MDS25DScatterRule.Surface.CEILING, 8.0, 50.0, [_piece("stalagmite", 0.9, "#6d6a7a")])
	hanging.depth_far = 7.0
	hanging.scale_min = 0.5
	hanging.scale_max = 1.5
	k.rules.append_array([far, floor_, hanging])

static func _ruins(k: MDS25DRoomKit) -> void:
	k.stone_color = Color("#9a987f")
	k.top_color = Color("#a5ae82")
	k.ledge_color = Color("#75775f")
	k.rock_color = Color("#6d6a5a")
	k.inner_color = Color("#5b5a4b")
	k.arcade_color = Color("#8b8a74")
	k.ruin_color = Color("#aeb0a0")
	k.haze_color = Color("#b4bdb2")
	k.haze = 0.45
	k.ruin_density = 14.0
	k.pillars_above = false
	k.rules = MDS25DRoomKit.built_in_rules()
	var stones := _scatter(MDS25DScatterRule.Surface.FLOOR, 5.0, 90.0, [_piece("pillar", 1.7, "#a09e88", 1.0), _piece("rock", 0.6, "#8f8e7a", 2.0), _piece("bush", 0.5, "#6f8a4a", 1.0)])
	stones.lean = 14.0
	stones.sink = 6.0
	var grass := _scatter(MDS25DScatterRule.Surface.FLOOR, 12.0, 30.0, [_piece("grass", 0.4, "#86a058")], 1)
	k.rules.append_array([stones, grass])
