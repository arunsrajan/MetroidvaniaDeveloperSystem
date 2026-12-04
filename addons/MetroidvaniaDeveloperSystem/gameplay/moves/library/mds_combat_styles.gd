@tool
class_name MDSCombatStyles
extends RefCounted
## Twenty ways to fight, built from [MDSMoveLibrary]'s moves. Each comes in two sizes from the same
## list: an ordinary enemy ([MDSMoveEnemy]) gets a light version, a pick of a few moves at power 0;
## a boss ([MDSMoveBoss]) gets two to four phases that add moves and speed up as its health falls,
## with an opening for each phase and a reaction to a player too close.
##
## Like [MDSMoveRecipes] they are patterns with placeholder looks: your own art and tuning make them
## your own fighters. Name one in [member MDSMoveBoss.style] or [member MDSMoveEnemy.style], or start
## from one in the Fight editor to change it.

const STYLE_IDS: PackedStringArray = [
	"blade_dancer", "iron_juggernaut", "leaping_brute", "sky_hunter", "hive_queen",
	"burrowing_wyrm", "spellweaver", "sentinel_turret", "storm_herald", "thorn_matron",
	"pinball_roller", "phantom_assassin", "glaive_warden", "tide_colossus", "ember_dervish",
	"crawler_swarm", "gunslinger", "gravity_tyrant", "twin_blades", "void_sovereign",
]
## [constant STYLE_IDS] as a property hint ([code]style[/code] of a boss or an enemy).
const HINT := "blade_dancer,iron_juggernaut,leaping_brute,sky_hunter,hive_queen,burrowing_wyrm,spellweaver,sentinel_turret,storm_herald,thorn_matron,pinball_roller,phantom_assassin,glaive_warden,tide_colossus,ember_dervish,crawler_swarm,gunslinger,gravity_tyrant,twin_blades,void_sovereign"
# l10n: text
const NAMES: PackedStringArray = [
	"Blade dancer", "Iron juggernaut", "Leaping brute", "Sky hunter", "Hive queen",
	"Burrowing wyrm", "Spellweaver", "Sentinel turret", "Storm herald", "Thorn matron",
	"Pinball roller", "Phantom assassin", "Glaive warden", "Tide colossus", "Ember dervish",
	"Crawler swarm", "Gunslinger", "Gravity tyrant", "Twin blades", "Void sovereign",
]
# l10n: text
const INFO: PackedStringArray = [
	"A fencer: quick cuts, lunges and a guard that answers back",
	"A heavy knight: slow, crushing cuts, charges and stomps",
	"A brute that hops and leaps onto the player, shaking the ground",
	"A flyer that swoops, dives and rams",
	"A flyer that calls swarms of adds and drops rocks",
	"It hunts under the floor and bursts out, with columns and shockwaves",
	"A caster: homing orbs, teleports, circling orbs and blasts",
	"It stands its ground: volleys, rapid fire and beams",
	"A flyer of bolts, gusts and sweeping beams",
	"It hangs from the ceiling: mines, thorn walls and crushing blocks",
	"It rolls and ricochets round the arena, throwing bombs",
	"It vanishes and strikes from behind, leaving decoys",
	"A thrower of blades that come back",
	"Huge and slow: shockwaves, floods and walls that close in",
	"A whirling fighter that leaves fire behind",
	"A small crawler that brings its swarm",
	"A shooter that keeps its distance: sniping, rapid fire and beams",
	"It pulls and pushes the player, and drops from above",
	"A pair: it calls a partner at half health",
	"A final fight: lashes, burrows, orbs, beams and a storm",
]

## How each is built: its look, and the library moves of its light version ("moves") and what
## each later phase of the boss adds ("more"), with "phases" health thresholds.
const SPECS := {
	"blade_dancer": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(44, 84), "color": Color(0.55, 0.6, 0.75), "stagger": 16,
		"moves": ["quick_slash", "triple_combo", "lunge_thrust", "riposte_guard", "backstep_slash"],
		"more": ["fencer_flurry", "spin_cleave"], "phases": [1.0, 0.6, 0.3], "react": "riposte_guard"},
	"iron_juggernaut": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(70, 110), "color": Color(0.45, 0.45, 0.5), "stagger": 22,
		"moves": ["heavy_overhead", "bull_rush", "stomp_chain"],
		"more": ["shockwave_slam", "armor_up"], "phases": [1.0, 0.6, 0.3], "react": "spin_cleave"},
	"leaping_brute": {"look": MDSEnemy.Look.BEETLE, "body": Vector2(80, 70), "color": Color(0.55, 0.45, 0.3), "stagger": 18,
		"moves": ["hop_toward", "leap_slam", "triple_hop"],
		"more": ["body_splash", "center_quake"], "phases": [1.0, 0.6, 0.3], "react": "retreat_hop"},
	"sky_hunter": {"look": MDSEnemy.Look.BAT, "body": Vector2(80, 56), "color": Color(0.4, 0.35, 0.55), "stagger": 12, "fly": true, "falls": true,
		"moves": ["swoop_dive", "dive_and_return", "kamikaze_ram"],
		"more": ["plummet_slam", "dive_rain"], "phases": [1.0, 0.6, 0.3]},
	"hive_queen": {"look": MDSEnemy.Look.BAT, "body": Vector2(110, 80), "color": Color(0.7, 0.6, 0.3), "stagger": 14, "fly": true, "falls": true,
		"moves": ["call_flyers", "ceiling_rain", "hover_above"],
		"more": ["brood_burst", "egg_sac", "guarded_brood", "reinforcements"], "phases": [1.0, 0.6, 0.3]},
	"burrowing_wyrm": {"look": MDSEnemy.Look.WORM, "body": Vector2(70, 100), "color": Color(0.6, 0.5, 0.4), "stagger": 15,
		"moves": ["burrow_ambush", "pillar_eruption"],
		"more": ["burrow_arc", "ground_wave", "burrow_barrage"], "phases": [1.0, 0.6, 0.3], "react": "burrow_ambush"},
	"spellweaver": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(44, 84), "color": Color(0.45, 0.4, 0.75), "stagger": 13, "fly": true,
		"moves": ["homing_orbs", "teleport_barrage"],
		"more": ["orbit_shield", "rune_circles", "nova_blast"], "phases": [1.0, 0.6, 0.3], "react": "vanish_reposition"},
	"sentinel_turret": {"look": MDSEnemy.Look.TURRET, "body": Vector2(70, 70), "color": Color(0.5, 0.55, 0.6), "stagger": 20,
		"moves": ["aimed_volley", "fan_spread", "rapid_fire"],
		"more": ["sweeping_beam", "laser_cross"], "phases": [1.0, 0.5], "react": "armor_up"},
	"storm_herald": {"look": MDSEnemy.Look.BAT, "body": Vector2(90, 60), "color": Color(0.5, 0.6, 0.8), "stagger": 14, "fly": true, "falls": true, "damage": "lightning",
		"moves": ["lightning_strikes", "wind_gust"],
		"more": ["sweeping_beam", "ceiling_rain", "desperation_storm"], "phases": [1.0, 0.7, 0.45, 0.2]},
	"thorn_matron": {"look": MDSEnemy.Look.WORM, "body": Vector2(70, 110), "color": Color(0.35, 0.55, 0.3), "stagger": 13, "fly": true, "falls": true, "damage": "poison",
		"moves": ["ceiling_perch", "mine_field"],
		"more": ["thorn_walls", "crushing_ceiling", "drop_crawlers"], "phases": [1.0, 0.6, 0.3]},
	"pinball_roller": {"look": MDSEnemy.Look.BEETLE, "body": Vector2(70, 60), "color": Color(0.7, 0.45, 0.3), "stagger": 16,
		"moves": ["rolling_ball", "skid_charge"],
		"more": ["ricochet_charge", "bouncing_bombs", "bomb_juggle"], "phases": [1.0, 0.6, 0.3], "react": "retreat_hop"},
	"phantom_assassin": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(40, 80), "color": Color(0.2, 0.2, 0.28), "stagger": 14, "damage": "shadow",
		"moves": ["blink_strike", "vanish_reposition", "quick_slash"],
		"more": ["afterimage_dash", "decoy_clone", "needle_toss"], "phases": [1.0, 0.6, 0.3], "react": "vanish_reposition"},
	"glaive_warden": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(48, 88), "color": Color(0.6, 0.55, 0.4), "stagger": 17,
		"moves": ["boomerang_blade", "uppercut", "ground_sweep"],
		"more": ["twin_boomerang", "needle_toss"], "phases": [1.0, 0.6, 0.3], "react": "retreat_hop"},
	"tide_colossus": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(90, 140), "color": Color(0.3, 0.45, 0.6), "stagger": 24, "damage": "water",
		"moves": ["ground_wave", "falling_crush"],
		"more": ["flood_floor", "closing_walls", "roar"], "phases": [1.0, 0.6, 0.3], "react": "spin_cleave"},
	"ember_dervish": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(50, 84), "color": Color(0.75, 0.35, 0.2), "stagger": 16, "damage": "fire",
		"moves": ["spin_cleave", "afterimage_dash"],
		"more": ["whirlwind_dash", "pillar_chase", "nova_blast"], "phases": [1.0, 0.6, 0.3], "react": "retreat_hop"},
	"crawler_swarm": {"look": MDSEnemy.Look.CRAWLER, "body": Vector2(60, 44), "color": Color(0.6, 0.35, 0.3), "stagger": 10,
		"moves": ["hop_toward", "quick_slash", "retreat_hop"],
		"more": ["ambush_chargers", "brood_burst"], "phases": [1.0, 0.5], "react": "retreat_hop"},
	"gunslinger": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(44, 84), "color": Color(0.55, 0.4, 0.3), "stagger": 14,
		"moves": ["sniper_shot", "rapid_fire", "retreat_hop"],
		"more": ["lob_mortar", "dash_beam"], "phases": [1.0, 0.6, 0.3], "react": "retreat_hop"},
	"gravity_tyrant": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(70, 110), "color": Color(0.4, 0.3, 0.5), "stagger": 20, "damage": "void",
		"moves": ["vortex_pull", "falling_crush"],
		"more": ["wind_gust", "orb_ring_launch", "center_quake"], "phases": [1.0, 0.6, 0.3], "react": "roar"},
	"twin_blades": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(44, 84), "color": Color(0.7, 0.6, 0.65), "stagger": 15,
		"moves": ["stutter_dash", "diagonal_dive", "long_lash"],
		"more": ["call_partner"], "phases": [1.0, 0.5], "react": "riposte_guard", "partner": "blade_dancer"},
	"void_sovereign": {"look": MDSEnemy.Look.KNIGHT, "body": Vector2(48, 92), "color": Color(0.13, 0.11, 0.18), "stagger": 20, "damage": "void",
		"moves": ["long_lash", "burrow_ambush"],
		"more": ["orbit_dive", "beam_fan", "desperation_storm"], "phases": [1.0, 0.7, 0.45, 0.2], "react": "riposte_guard", "opening": "enrage"},
}

static func has(id: String) -> bool:
	return SPECS.has(id)

static func name_of(id: String) -> String:
	var i := STYLE_IDS.find(id)
	return NAMES[i] if i >= 0 else id

static func info_of(id: String) -> String:
	var i := STYLE_IDS.find(id)
	return INFO[i] if i >= 0 else ""

## The ids of the library moves the style [param id] uses, light version first.
static func move_ids(id: String) -> PackedStringArray:
	var spec: Dictionary = SPECS.get(id, {})
	var out := PackedStringArray(spec.get("moves", []))
	out.append_array(PackedStringArray(spec.get("more", [])))
	return out

## Gives [param enemy] the light version of [param id]: its look and its moves.
## Each style's effects ([MDSFightFX]): what its swings, dashes, slams, casts, zones, vanishes,
## guards, roars and hits play ([constant MDSAttackFX.EFFECTS] ids), in its colors.
const FX := {
	"blade_dancer": {"color": "#f4f8ff", "glow": "#7fa8ff", "swing": "slash_arc", "dash": "dash_streak", "heavy": "shockwave_ring", "cast": "crescent_wave", "zone": "shockwave_ring", "vanish": "parry_flash", "guard": "parry_flash", "roar": "charge_burst", "hit": "impact_star"},
	"iron_juggernaut": {"color": "#fff0d8", "glow": "#ff9a3a", "swing": "overhead_cleave", "dash": "dash_streak", "heavy": "ground_slam", "cast": "charge_burst", "zone": "shockwave_ring", "vanish": "spark_burst", "guard": "shield_ripple", "roar": "shockwave_ring", "hit": "spark_burst", "intensity": 1.2},
	"leaping_brute": {"color": "#f4e2c0", "glow": "#c08040", "swing": "claw_rake", "dash": "dash_streak", "heavy": "ground_slam", "cast": "charge_burst", "zone": "shockwave_ring", "vanish": "ink_splash", "guard": "shield_ripple", "roar": "shockwave_ring", "hit": "spark_burst"},
	"sky_hunter": {"color": "#ffffff", "glow": "#a8ffd8", "swing": "claw_rake", "dash": "dash_streak", "heavy": "wind_cut", "cast": "wind_cut", "zone": "wind_cut", "vanish": "wind_cut", "guard": "shield_ripple", "roar": "shockwave_ring", "hit": "wind_cut"},
	"hive_queen": {"color": "#f4ffc8", "glow": "#c8b020", "swing": "claw_rake", "dash": "dash_streak", "heavy": "poison_cloud", "cast": "poison_cloud", "zone": "poison_cloud", "vanish": "poison_cloud", "guard": "shield_ripple", "roar": "charge_burst", "hit": "poison_cloud"},
	"burrowing_wyrm": {"color": "#f0dcb0", "glow": "#b07a3a", "swing": "claw_rake", "dash": "dash_streak", "heavy": "ground_slam", "cast": "charge_burst", "zone": "ground_slam", "vanish": "ink_splash", "guard": "shield_ripple", "roar": "shockwave_ring", "hit": "spark_burst"},
	"spellweaver": {"color": "#fffbe8", "glow": "#ffd35a", "swing": "crescent_wave", "dash": "dash_streak", "heavy": "holy_burst", "cast": "charge_burst", "zone": "holy_burst", "vanish": "holy_burst", "guard": "shield_ripple", "roar": "holy_burst", "hit": "holy_burst"},
	"sentinel_turret": {"color": "#e6fffb", "glow": "#3fe8c8", "swing": "thrust", "dash": "dash_streak", "heavy": "shockwave_ring", "cast": "charge_burst", "zone": "crit_flash", "vanish": "spark_burst", "guard": "shield_ripple", "roar": "charge_burst", "hit": "spark_burst"},
	"storm_herald": {"color": "#f6f4ff", "glow": "#8a7dff", "swing": "claw_rake", "dash": "dash_streak", "heavy": "lightning_strike", "cast": "lightning_strike", "zone": "lightning_strike", "vanish": "lightning_strike", "guard": "shield_ripple", "roar": "lightning_strike", "hit": "lightning_strike", "intensity": 1.2},
	"thorn_matron": {"color": "#e8ffb0", "glow": "#5aa02c", "swing": "claw_rake", "dash": "dash_streak", "heavy": "ground_slam", "cast": "poison_cloud", "zone": "poison_cloud", "vanish": "ink_splash", "guard": "shield_ripple", "roar": "poison_cloud", "hit": "poison_cloud"},
	"pinball_roller": {"color": "#fff1a8", "glow": "#ffb02a", "swing": "spin_slash", "dash": "dash_streak", "heavy": "ground_slam", "cast": "charge_burst", "zone": "fire_burst", "vanish": "spark_burst", "guard": "shield_ripple", "roar": "shockwave_ring", "hit": "spark_burst"},
	"phantom_assassin": {"color": "#ffd0d6", "glow": "#d0203c", "swing": "slash_arc", "dash": "dash_streak", "heavy": "shadow_bite", "cast": "thrust", "zone": "shadow_bite", "vanish": "void_rift", "guard": "parry_flash", "roar": "shadow_bite", "hit": "shadow_bite"},
	"glaive_warden": {"color": "#fff4d0", "glow": "#e0b040", "swing": "crescent_wave", "dash": "dash_streak", "heavy": "uppercut_arc", "cast": "crescent_wave", "zone": "wind_cut", "vanish": "parry_flash", "guard": "parry_flash", "roar": "charge_burst", "hit": "impact_star"},
	"tide_colossus": {"color": "#e8fbff", "glow": "#3aa8ff", "swing": "overhead_cleave", "dash": "dash_streak", "heavy": "water_splash", "cast": "water_splash", "zone": "water_splash", "vanish": "water_splash", "guard": "shield_ripple", "roar": "shockwave_ring", "hit": "water_splash", "intensity": 1.2},
	"ember_dervish": {"color": "#fff1a8", "glow": "#ff6a1a", "swing": "spin_slash", "dash": "dash_streak", "heavy": "fire_burst", "cast": "fire_burst", "zone": "fire_burst", "vanish": "fire_burst", "guard": "shield_ripple", "roar": "fire_burst", "hit": "fire_burst", "intensity": 1.2},
	"crawler_swarm": {"color": "#ffe0d0", "glow": "#c04030", "swing": "claw_rake", "dash": "dash_streak", "heavy": "ink_splash", "cast": "ink_splash", "zone": "ink_splash", "vanish": "ink_splash", "guard": "shield_ripple", "roar": "ink_splash", "hit": "ink_splash"},
	"gunslinger": {"color": "#fff1a8", "glow": "#ff8a2a", "swing": "slash_arc", "dash": "dash_streak", "heavy": "fire_burst", "cast": "thrust", "zone": "fire_burst", "vanish": "spark_burst", "guard": "shield_ripple", "roar": "charge_burst", "hit": "spark_burst"},
	"gravity_tyrant": {"color": "#ffd2ff", "glow": "#9a3cff", "swing": "overhead_cleave", "dash": "dash_streak", "heavy": "shockwave_ring", "cast": "soul_drain", "zone": "void_rift", "vanish": "void_rift", "guard": "shield_ripple", "roar": "shockwave_ring", "hit": "void_rift", "intensity": 1.2},
	"twin_blades": {"color": "#fff0f6", "glow": "#ff7ab8", "swing": "slash_arc", "dash": "dash_streak", "heavy": "shockwave_ring", "cast": "crescent_wave", "zone": "wind_cut", "vanish": "parry_flash", "guard": "parry_flash", "roar": "charge_burst", "hit": "impact_star"},
	"void_sovereign": {"color": "#e8d8ff", "glow": "#6a1cff", "swing": "crescent_wave", "dash": "dash_streak", "heavy": "void_rift", "cast": "void_rift", "zone": "void_rift", "vanish": "void_rift", "guard": "shield_ripple", "roar": "void_rift", "hit": "void_rift", "intensity": 1.4},
}

## The effects of style [param id], to set on a fighter ([member MDSEnemy.fight_fx]); null for
## none.
static func fx_of(id: String) -> MDSFightFX:
	if not FX.has(id):
		return null
	return MDSFightFX.of(FX[id])

static func setup_enemy(enemy: MDSMoveEnemy, id: String) -> void:
	if not SPECS.has(id):
		push_warning("MDS: no combat style named %s" % id)
		return
	_look(enemy, id)
	enemy.moves = enemy_moves(id)

## The moves of the light version of [param id]: one of its first moves at a time, then a rest.
static func enemy_moves(id: String) -> MDSMove:
	var spec: Dictionary = SPECS.get(id, {})
	var list: Array[MDSMove] = []
	for m: String in spec.get("moves", []):
		var move := MDSMoveLibrary.make(m, 0)
		if move:
			list.append(move)
	return MDSMoveKit.seq([MDSMoveKit.pick(list), MDSMoveWait.of(0.6, 0.5)], id)

## Gives [param boss] the whole fight of [param id]: its look, its phases and how it moves.
static func setup_boss(boss: MDSMoveBoss, id: String) -> void:
	if not SPECS.has(id):
		push_warning("MDS: no combat style named %s" % id)
		return
	var spec: Dictionary = SPECS[id]
	_look(boss, id)
	boss.stagger_hits = int(spec.get("stagger", 15))
	boss.stagger_time = 2.0
	boss.falls_when_staggered = bool(spec.get("falls", false))
	boss.phases = boss_phases(id)
	if spec.has("partner"):
		var last := MDSMoveSummon.of(MDSMoveBoss, 1, MDSMove.Anchor.CEILING_ABOVE_PLAYER)
		last.properties = {"style": spec["partner"], "respawn": MDSEnemy.Respawn.NEVER}
		last.partner = true
		boss.on_death = last
	else:
		boss.on_death = null

## The phases of the boss version of [param id]: each later phase adds more of its moves, at a
## higher speed, the last one enraged (power 2).
static func boss_phases(id: String) -> Array[MDSBossPhase]:
	var spec: Dictionary = SPECS.get(id, {})
	var base: Array = spec.get("moves", [])
	var more: Array = spec.get("more", [])
	var thresholds: Array = spec.get("phases", [1.0, 0.5])
	var count := thresholds.size()
	var out: Array[MDSBossPhase] = []
	for i in count:
		var power := 2 if i == count - 1 and count > 1 else 1
		var ids: Array = base.duplicate()
		if i > 0:
			ids.append_array(more.slice(0, ceili(more.size() * float(i) / float(count - 1))))
		var attacks: Array[MDSMove] = []
		for m: String in ids:
			var move := _boss_move(m, power, spec)
			if move:
				attacks.append(move)
		var rest := MDSMoveWait.of(0.35 if i == 0 else 0.25, 0.25)
		var moves := MDSMoveKit.seq([MDSMoveKit.pick(attacks), rest])
		var opening: MDSMove = MDSMoveCue.of(0.5, 4.0)
		if i > 0:
			opening = MDSMoveLibrary.make(String(spec.get("opening", "roar")), power)
		var reactions: Array[MDSMove] = []
		if spec.has("react"):
			var react := MDSMoveLibrary.make(String(spec["react"]), power)
			if react:
				react.when = [MDSMoveKit.near(120.0)]
				react.cooldown = 3.5
				reactions.append(react)
		out.append(MDSMovePhase.of(float(thresholds[i]), moves, 1.0 + 0.1 * i, opening, reactions))
	return out

static func _boss_move(m: String, power: int, spec: Dictionary) -> MDSMove:
	if m == "call_partner" and spec.has("partner"):
		return MDSMoveKit.titled(MDSMovesSummons.partner({"style": spec["partner"]}), m)
	return MDSMoveLibrary.make(m, power)

static func _look(fighter: MDSEnemy, id: String) -> void:
	var spec: Dictionary = SPECS[id]
	fighter.look = spec.get("look", MDSEnemy.Look.KNIGHT)
	fighter.body_size = spec.get("body", Vector2(44, 84))
	fighter.body_color = spec.get("color", Color(0.5, 0.5, 0.6))
	fighter.uses_gravity = not bool(spec.get("fly", false))
	fighter.damage_type = String(spec.get("damage", ""))
	fighter.fight_fx = fx_of(id)
