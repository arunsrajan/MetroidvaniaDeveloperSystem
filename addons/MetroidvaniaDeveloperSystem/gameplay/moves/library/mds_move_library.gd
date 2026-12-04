@tool
class_name MDSMoveLibrary
extends RefCounted
## Ready-made moves, each a tuned attack to add to a fight as it is or to change: cuts, slams,
## dives, volleys, beams, summons, burrows and finishers, then the specials of a fighting game
## (acid spit, fireballs, harpoons, zig-zag slams, slide kicks, whirlwinds, geysers, combo strings),
## 150 of them, and [code]random_one[/code], which runs one move picked at random from those it holds. The Fight editor adds them from its
## Move library, and [MDSCombatStyles] builds whole fights from them.
##
## [method make] builds a fresh copy each time, at a power: 0 is a light version for an ordinary
## enemy, 1 the normal one, 2 an enraged one ([MDSMoveKit]).

## The groups of moves, in the order of [constant IDS]: ten moves each, then [code]random[/code].
const CATEGORIES: PackedStringArray = ["melee", "leaps", "charges", "flying", "projectiles", "thrown", "zones", "summons", "tricks", "combos", "specials", "rushes", "storm", "elements", "strings", "random"]
# l10n: text
const CATEGORY_NAMES: PackedStringArray = ["Melee", "Leaps and slams", "Charges and dashes", "Flying", "Projectiles", "Thrown and beams", "Zones and hazards", "Summons", "Tricks and movement", "Combos and finishers", "Ranged specials", "Rushes and kicks", "Wind and storm", "Earth, ice and fire", "Combo strings", "Random"]
## The id of the move that picks one of its moves at random.
const RANDOM_ONE := "random_one"

const IDS: PackedStringArray = [
	"quick_slash", "heavy_overhead", "triple_combo", "spin_cleave", "lunge_thrust", "long_lash", "uppercut", "ground_sweep", "riposte_guard", "backstep_slash",
	"hop_toward", "leap_slam", "triple_hop", "apex_dive", "center_quake", "wall_bounce_dive", "falling_crush", "shockwave_slam", "body_splash", "stomp_chain",
	"bull_rush", "ricochet_charge", "stutter_dash", "skid_charge", "diagonal_dive", "rolling_ball", "blink_strike", "afterimage_dash", "sprint_leap", "retreat_hop",
	"swoop_dive", "hover_above", "kamikaze_ram", "figure_eight", "ceiling_perch", "strafing_run", "dive_and_return", "buzz_jitter", "orbit_hover", "plummet_slam",
	"aimed_volley", "fan_spread", "rapid_fire", "lob_mortar", "radial_burst", "ring_volley", "sniper_shot", "bouncing_bombs", "ceiling_rain", "homing_orbs",
	"boomerang_blade", "needle_toss", "twin_boomerang", "sweeping_beam", "aimed_laser", "laser_cross", "beam_fan", "orbit_shield", "orb_ring_launch", "ground_wave",
	"pillar_eruption", "floor_spikes", "lightning_strikes", "nova_blast", "mine_field", "crushing_ceiling", "thorn_walls", "flood_floor", "rune_circles", "closing_walls",
	"call_flyers", "drop_crawlers", "spawn_turrets", "brood_burst", "call_partner", "ambush_chargers", "egg_sac", "decoy_clone", "guarded_brood", "reinforcements",
	"burrow_ambush", "burrow_arc", "vanish_reposition", "teleport_barrage", "wind_gust", "vortex_pull", "roar", "taunt_wait", "armor_up", "enrage",
	"fencer_flurry", "slam_and_shockwave", "dive_rain", "dash_beam", "orbit_dive", "bomb_juggle", "pillar_chase", "burrow_barrage", "whirlwind_dash", "desperation_storm",
	"acid_spit", "fireball_toss", "double_fireball", "frost_ball", "fire_breath", "harpoon_pull", "spark_lance", "venom_fan", "bouncing_skull", "frost_ray",
	"zig_zag_slam", "torpedo_launch", "shoulder_charge", "slide_kick", "drill_kick", "flying_knee", "wheel_kick_rush", "dive_stomp", "rising_flame_kick", "spiked_roll",
	"wind_swirl", "twin_tornadoes", "cyclone_spin", "gale_push", "thunder_clap", "rolling_thunder", "hail_storm", "chain_lightning", "air_dash_slash", "dust_devil",
	"spike_line", "rock_toss", "earth_wall", "quicksand", "frost_nova", "icicle_row", "lava_geyser", "fire_pillar_march", "meteor_fall", "ember_slide",
	"jab_jab_uppercut", "sweep_and_stomp", "teleport_uppercut", "spit_and_slide", "fireball_rush", "harpoon_and_cleave", "air_juggle", "freeze_and_shatter", "whirlwind_finisher", "brutal_flurry",
	"random_one",
]
# l10n: text
const NAMES: PackedStringArray = [
	"Quick slash", "Heavy overhead", "Triple combo", "Spin cleave", "Lunge thrust", "Long lash", "Uppercut", "Ground sweep", "Riposte guard", "Backstep slash",
	"Hop toward", "Leap slam", "Triple hop", "Apex dive", "Centre quake", "Wall bounce dive", "Falling crush", "Shockwave slam", "Body splash", "Stomp chain",
	"Bull rush", "Ricochet charge", "Stutter dash", "Skid charge", "Diagonal dive", "Rolling ball", "Blink strike", "Afterimage dash", "Sprint leap", "Retreat hop",
	"Swoop dive", "Hover above", "Kamikaze ram", "Figure eight", "Ceiling perch", "Strafing run", "Dive and return", "Buzz jitter", "Orbit hover", "Plummet slam",
	"Aimed volley", "Fan spread", "Rapid fire", "Lob mortar", "Radial burst", "Ring volley", "Sniper shot", "Bouncing bombs", "Ceiling rain", "Homing orbs",
	"Boomerang blade", "Needle toss", "Twin boomerang", "Sweeping beam", "Aimed laser", "Laser cross", "Beam fan", "Orbit shield", "Orb ring launch", "Ground wave",
	"Pillar eruption", "Floor spikes", "Lightning strikes", "Nova blast", "Mine field", "Crushing ceiling", "Thorn walls", "Flood floor", "Rune circles", "Closing walls",
	"Call flyers", "Drop crawlers", "Spawn turrets", "Brood burst", "Call partner", "Ambush chargers", "Egg sac", "Decoy clone", "Guarded brood", "Reinforcements",
	"Burrow ambush", "Burrow arc", "Vanish and reposition", "Teleport barrage", "Wind gust", "Vortex pull", "Roar", "Taunt", "Armour up", "Enrage",
	"Fencer flurry", "Slam and shockwave", "Dive rain", "Dash beam", "Orbit dive", "Bomb juggle", "Pillar chase", "Burrow barrage", "Whirlwind dash", "Desperation storm",
	"Acid spit", "Fireball toss", "Double fireball", "Frost ball", "Fire breath", "Harpoon pull", "Spark lance", "Venom fan", "Bouncing skull", "Frost ray",
	"Zig-zag slam", "Torpedo launch", "Shoulder charge", "Slide kick", "Drill kick", "Flying knee", "Wheel kick rush", "Dive stomp", "Rising flame kick", "Spiked roll",
	"Wind swirl", "Twin tornadoes", "Cyclone spin", "Gale push", "Thunder clap", "Rolling thunder", "Hail storm", "Chain lightning", "Air dash slash", "Dust devil",
	"Spike line", "Rock toss", "Earth wall", "Quicksand", "Frost nova", "Icicle row", "Lava geyser", "Fire pillar march", "Meteor fall", "Ember slide",
	"Jab, jab, uppercut", "Sweep and stomp", "Teleport uppercut", "Spit and slide", "Fireball rush", "Harpoon and cleave", "Air juggle", "Freeze and shatter", "Whirlwind finisher", "Brutal flurry",
	"Random one",
]
# l10n: text
const INFO: PackedStringArray = [
	"A fast, short-range cut",
	"A long windup, then a big cut and a camera shake",
	"Three cuts stepping forward; the last is bigger and stops if the player gets behind",
	"A cut all the way round itself",
	"A fast rush with a spear-length hit",
	"A very long, thin reach strike, like a whip or a tendril",
	"A tall cut above itself with a small hop",
	"A low, wide cut along the floor",
	"It guards, and answers a hit with a flurry",
	"It hops back, then lunges in",
	"A short hop toward the player",
	"A leap onto the player that lands with a slam",
	"Three hops in a row toward the player",
	"It leaps to the top of its jump, then dives at the player",
	"It leaps to the middle of the arena and slams, bringing rocks down from the ceiling",
	"It leaps to the far side, then dives across at the player",
	"It vanishes, comes back at the ceiling over the player behind a mark, and drops",
	"A leap slam that sends a shockwave along the floor both ways",
	"A very high leap with a huge landing slam",
	"Three stomps where it stands, each shaking down debris",
	"A charge after a long warning; hitting a wall shakes the room",
	"A charge that comes back off the walls",
	"Short dashes with pauses between them",
	"A rush at the player that skids along the floor",
	"An air dash at the player from the top of a jump",
	"A rolling charge that bounces off the walls and doesn't stop at them",
	"It vanishes, comes back behind the player and cuts",
	"A dash that leaves a trail of fire behind it",
	"A run that ends in a leap",
	"A quick dash away from the player, to dodge",
	"It rises over the player and dives, skidding out",
	"It follows the player from above for a while",
	"It flies straight into the player, following them",
	"It flies left, right, then back to the middle",
	"It flies to the ceiling and waits",
	"It flies across the arena dropping bombs",
	"It dives at the player, then flies back home",
	"Short, darting flights around the player",
	"It flies to the far side and fires a ring of shots",
	"It flies over the player, drops straight down and splashes",
	"Three shots at the player",
	"A fan of five shots",
	"Twelve quick shots at the player",
	"Shots that arc up and fall on the player",
	"Twelve shots all around",
	"Shots that gather in a ring around it, then fly at the player",
	"A long warning, then a very fast shot at where the player was",
	"Bombs that bounce, then go off in columns; they can be knocked away",
	"Marked shots falling from the ceiling",
	"Slow orbs that turn toward the player for a while",
	"A spinning blade that flies out and comes back",
	"A fast needle that hangs for a moment, then is pulled back",
	"Two returning blades at different heights",
	"A beam that sweeps from high up down to the floor",
	"A beam at the player after a long warning",
	"Two beams through where the player stands, across and down",
	"Three beams in turn, fanned around the player",
	"Orbs circle it, then fly at the player",
	"Orbs circle it, then fly outward all around",
	"A shockwave running along the floor both ways",
	"Tall columns burst from random spots on the floor",
	"A row of spikes all along the floor",
	"Bolts strike where the player stands, one after another",
	"A big blast all round itself",
	"Mines around the player that go off after a while",
	"Blocks drop from the ceiling all along the room",
	"Room-tall walls the player must cut down",
	"A wave over the whole floor after a long warning: jump it",
	"Circles that follow where the player was",
	"Walls that move in from both sides of the arena",
	"It calls two flyers",
	"Walkers drop from the ceiling",
	"Turrets come at both sides of the arena",
	"A swarm of flyers, and it waits for them to fall",
	"A partner that must fall too (an ordinary enemy calls a walker)",
	"Chargers appear behind the player",
	"A long mark at the player's feet, then a hatchling",
	"It vanishes, leaving a weak copy of itself, and comes back on the far side",
	"It guards while flyers come",
	"Three walkers, only when none it called is left",
	"It digs in, hunts the player under the floor, then bursts out",
	"It burrows, bursts out and leaps, throwing arcing shots",
	"It vanishes and comes back on the far side",
	"It teleports beside the player and fires, three times",
	"A gust that pushes the player away",
	"It pulls the player in, then blasts all round itself",
	"A roar that shakes the room and pushes the player back",
	"It faces the player and waits",
	"A long guard with no answer",
	"A roar that sets the flag \"enraged\", for a phase's opening",
	"Lunge, triple combo, then a hop back",
	"A leap slam with a shockwave, then a rest",
	"A swoop dive, then rocks falling from the ceiling",
	"It dashes back, then fires a beam at the player",
	"Orbs at the player, then a swoop dive",
	"It leaps up and throws bouncing bombs",
	"Bolts chase the player four times",
	"It bursts out of the floor, then fires all around",
	"A spinning rush off the walls that throws off shots",
	"Ceiling rain, a blast and a sweeping beam at once",
	"A glob of acid lobbed onto the player that leaves a burning pool where it lands",
	"A fast fireball thrown straight ahead",
	"A fireball straight ahead, then one at the player",
	"A slow ball of frost; its hit freezes everything for a moment",
	"A short, wide cone of flame breathed in front of it",
	"A spear on a chain thrown at the player, then a drag in and a cut",
	"A crackling bolt of lightning held straight out in front",
	"Three globs of venom spat in a fan of arcs",
	"A skull that bounces along the floor at the player",
	"A ray of frost along the floor, the length of the room: jump it",
	"Hops from side to side round the player, then a leap that slams down on them",
	"It launches itself flat across the room at the player",
	"A short charge that knocks the player far back",
	"A low slide along the floor at the player's feet",
	"It jumps, then drills down at an angle feet first",
	"A short jump forward knee first",
	"Kick after kick, stepping forward with each",
	"It jumps high, stomps down on the player and shakes the floor",
	"A flaming kick straight up that launches the player",
	"It curls up and rolls off the walls, leaving spikes behind",
	"A whirlwind runs along the floor while it pulls the player in",
	"Two whirlwinds come in from both walls",
	"It spins in place, cutting all round and pulling the player in",
	"A gust that blows the player back, then a rush at them",
	"A clap of thunder all round itself, then bolts at the player",
	"Bolts strike in a line from one side of the room to the other",
	"Marked hailstones fall from all over the ceiling",
	"Bolts chase the player, then a big one",
	"It jumps, then slashes across the air at the player",
	"A whirl of dust sent forward that comes back to it",
	"Spikes burst from the floor in a line running at the player",
	"A boulder lobbed onto the player that shatters where it lands",
	"A wall of rock rises in front of it, then bursts into shards",
	"Sinking sand under the player that drags them in",
	"A blast of ice all round itself that freezes on hit",
	"Icicles drop all along the ceiling",
	"Geysers of lava burst under the player, one after another",
	"Pillars of fire march out along the floor both ways",
	"A meteor falls on the player after a mark, and bursts",
	"A slide kick that leaves burning ground behind",
	"Two quick jabs, then an uppercut that launches",
	"A low sweep, then a stomp",
	"It vanishes, comes back in front of the player and uppercuts",
	"Acid spit, then a slide kick",
	"A fireball, and it rushes in behind it",
	"Harpoon pull, then a heavy overhead",
	"An uppercut, then it jumps after the player and spikes them down",
	"A frost ball, then a heavy overhead",
	"Wind swirl, then a cyclone spin",
	"A flurry of blows, then a crushing one that shakes the screen",
	"One of the moves it holds, picked at random each time, never the same twice in a row",
]

## Whether [param id] is a move of the library.
static func has(id: String) -> bool:
	return IDS.has(id)

static func category_of(id: String) -> String:
	var i := IDS.find(id)
	if i < 0:
		return ""
	return CATEGORIES[mini(i / 10, CATEGORIES.size() - 1)]

## The ids of [param category] (empty: all).
static func ids_in(category: String) -> PackedStringArray:
	if category.is_empty():
		return IDS
	var out := PackedStringArray()
	for id in IDS:
		if category_of(id) == category:
			out.append(id)
	return out

static func name_of(id: String) -> String:
	var i := IDS.find(id)
	return NAMES[i] if i >= 0 else id

static func info_of(id: String) -> String:
	var i := IDS.find(id)
	return INFO[i] if i >= 0 else ""

## A new copy of the move [param id] at [param power] (0 light, 1 normal, 2 enraged), named by
## its id. [param look] is the [MDSMoveLook] preset it gets ([constant MDSMoveLook.PRESETS]):
## empty picks one from its element (fire moves look like fire), [code]"none"[/code] gives it no
## look (plain shapes). Null: no such move.
static func make(id: String, power := 1, look := "") -> MDSMove:
	var p := clampi(power, 0, 2)
	var move: MDSMove
	match category_of(id):
		"melee":
			move = MDSMovesMelee.make(id, p)
		"leaps":
			move = MDSMovesLeaps.make(id, p)
		"charges":
			move = MDSMovesCharges.make(id, p)
		"flying":
			move = MDSMovesFlying.make(id, p)
		"projectiles":
			move = MDSMovesProjectiles.make(id, p)
		"thrown":
			move = MDSMovesThrown.make(id, p)
		"zones":
			move = MDSMovesZones.make(id, p)
		"summons":
			move = MDSMovesSummons.make(id, p)
		"tricks":
			move = MDSMovesTricks.make(id, p)
		"combos":
			move = MDSMovesCombos.make(id, p)
		"specials":
			move = MDSMovesSpecials.make(id, p)
		"rushes":
			move = MDSMovesRushes.make(id, p)
		"storm":
			move = MDSMovesStorm.make(id, p)
		"elements":
			move = MDSMovesElements.make(id, p)
		"strings":
			move = MDSMovesStrings.make(id, p)
		"random":
			move = random_of([], p)
	if not move:
		push_warning("MDS: no move named %s in the library" % id)
		return null
	move.title = id
	if id != RANDOM_ONE:
		# One look, at the top: the moves it is made of (a combo's parts) wear it.
		for e in MDSMoveTree.walk(move):
			if e["res"] is MDSMove:
				(e["res"] as MDSMove).look = null
		move.look = null if look == "none" else MDSMoveLook.make(look if not look.is_empty() else MDSMoveLook.preset_for(id, move))
	return move

## [code]random_one[/code] holding the moves [param ids] at [param power]: each time it runs one of
## them, at random by their weights, never the same twice in a row.
static func random_of(ids: Array, power := 1) -> MDSMovePick:
	var list: Array[MDSMove] = []
	for id: Variant in ids:
		var m := make(String(id), power)
		if m:
			list.append(m)
	var pick := MDSMovePick.of(list, MDSMovePick.Mode.RANDOM)
	pick.no_repeat = true
	pick.title = RANDOM_ONE
	return pick
