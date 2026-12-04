# Move library and combat styles

The Fight editor and the MCP tools come with **101 ready-made moves** (`MDSMoveLibrary`) and
**20 combat styles** built from them (`MDSCombatStyles`). They are original patterns made from the
genre's usual attacks, with placeholder looks. Like the recipes, they are starting points: they have
been run by headless tests, not tuned by playing them.

## Combat styles

A style has two sizes from one name:

- **On an `MDSMoveEnemy`:** a light version. Its look and body, and `moves` set to a random pick of
  the style's first moves, built light (power 0), with a short rest after each.
- **On an `MDSMoveBoss`:** two to four phases, from full health down. Each later phase adds more of
  the style's moves and runs faster, and the last is built enraged (power 2). Each phase opens with a
  roar or an enrage, and a player who gets too close meets a reaction such as a hop back or a guard.
  `twin_blades` calls a partner in its own style at half health, or when it falls first.

Set `style` in the inspector (both classes list them), and the fighter takes it when the game runs,
if it has no fight of its own: a boss with no `phases` and no `recipe`, an enemy with no `moves`. In
the Fight editor such a fighter shows its style read-only until **Make editable** copies it in. Or
pick **Start from a combat style…** in the Fight editor's toolbar to replace a fight with one (one
undo step), and `mds_fight_edit` with `op: from_style` does the same.

`examples/combat_styles_demo/` has a gallery of all twenty enemies, then an arena for each boss.

| Id | Name | Look | Moves (the enemy uses the first few, the boss adds the rest) | Boss phases | What it is |
|---|---|---|---|---|---|
| `blade_dancer` | Blade dancer | Knight | quick_slash, triple_combo, lunge_thrust, riposte_guard, backstep_slash, fencer_flurry, spin_cleave | 3 | A fencer: quick cuts, lunges and a guard that answers back |
| `iron_juggernaut` | Iron juggernaut | Knight | heavy_overhead, bull_rush, stomp_chain, shockwave_slam, armor_up | 3 | A heavy knight: slow, crushing cuts, charges and stomps |
| `leaping_brute` | Leaping brute | Beetle | hop_toward, leap_slam, triple_hop, body_splash, center_quake | 3 | A brute that hops and leaps onto the player, shaking the ground |
| `sky_hunter` | Sky hunter | Bat | swoop_dive, dive_and_return, kamikaze_ram, plummet_slam, dive_rain | 3 | A flyer that swoops, dives and rams |
| `hive_queen` | Hive queen | Bat | call_flyers, ceiling_rain, hover_above, brood_burst, egg_sac, guarded_brood, reinforcements | 3 | A flyer that calls swarms of adds and drops rocks |
| `burrowing_wyrm` | Burrowing wyrm | Worm | burrow_ambush, pillar_eruption, burrow_arc, ground_wave, burrow_barrage | 3 | It hunts under the floor and bursts out, with columns and shockwaves |
| `spellweaver` | Spellweaver | Knight | homing_orbs, teleport_barrage, orbit_shield, rune_circles, nova_blast | 3 | A caster: homing orbs, teleports, circling orbs and blasts |
| `sentinel_turret` | Sentinel turret | Turret | aimed_volley, fan_spread, rapid_fire, sweeping_beam, laser_cross | 2 | It stands its ground: volleys, rapid fire and beams |
| `storm_herald` | Storm herald | Bat | lightning_strikes, wind_gust, sweeping_beam, ceiling_rain, desperation_storm | 4 | A flyer of bolts, gusts and sweeping beams |
| `thorn_matron` | Thorn matron | Worm | ceiling_perch, mine_field, thorn_walls, crushing_ceiling, drop_crawlers | 3 | It hangs from the ceiling: mines, thorn walls and crushing blocks |
| `pinball_roller` | Pinball roller | Beetle | rolling_ball, skid_charge, ricochet_charge, bouncing_bombs, bomb_juggle | 3 | It rolls and ricochets round the arena, throwing bombs |
| `phantom_assassin` | Phantom assassin | Knight | blink_strike, vanish_reposition, quick_slash, afterimage_dash, decoy_clone, needle_toss | 3 | It vanishes and strikes from behind, leaving decoys |
| `glaive_warden` | Glaive warden | Knight | boomerang_blade, uppercut, ground_sweep, twin_boomerang, needle_toss | 3 | A thrower of blades that come back |
| `tide_colossus` | Tide colossus | Knight | ground_wave, falling_crush, flood_floor, closing_walls, roar | 3 | Huge and slow: shockwaves, floods and walls that close in |
| `ember_dervish` | Ember dervish | Knight | spin_cleave, afterimage_dash, whirlwind_dash, pillar_chase, nova_blast | 3 | A whirling fighter that leaves fire behind |
| `crawler_swarm` | Crawler swarm | Crawler | hop_toward, quick_slash, retreat_hop, ambush_chargers, brood_burst | 2 | A small crawler that brings its swarm |
| `gunslinger` | Gunslinger | Knight | sniper_shot, rapid_fire, retreat_hop, lob_mortar, dash_beam | 3 | A shooter that keeps its distance: sniping, rapid fire and beams |
| `gravity_tyrant` | Gravity tyrant | Knight | vortex_pull, falling_crush, wind_gust, orb_ring_launch, center_quake | 3 | It pulls and pushes the player, and drops from above |
| `twin_blades` | Twin blades | Knight | stutter_dash, diagonal_dive, long_lash, call_partner | 2 | A pair: it calls a partner at half health |
| `void_sovereign` | Void sovereign | Knight | long_lash, burrow_ambush, orbit_dive, beam_fan, desperation_storm | 4 | A final fight: lashes, burrows, orbs, beams and a storm |

## Effects

Every style has its own shader effects ([`MDSFightFX`](../addons/MetroidvaniaDeveloperSystem/gameplay/moves/mds_fight_fx.gd)), set on its fighter as `fight_fx`. Every move it does plays them, picked from the thirty [`MDSAttackFX`](../addons/MetroidvaniaDeveloperSystem/gameplay/combat/mds_attack_fx.gd) effects:

| Moment | Played by |
|---|---|
| **Swing** | a cut (`MDSMoveStrike`), an armed dash (`MDSMoveDash`) |
| **Dash** | a streak behind every dash and flight (`MDSMoveDash`, `MDSMoveFly`) |
| **Slam** (`heavy`) | a landing slam (`MDSMoveLeap`), a shockwave setting off (`MDSMoveWave`), bursting out of the floor (`MDSMoveBurrow`) |
| **Cast** | each shot fired (`MDSMoveShoot`), a blade thrown (`MDSMoveThrow`), orbs gathering (`MDSMoveOrbit`), a beam's warning (`MDSMoveBeam`), an add called (`MDSMoveSummon`), a gust (`MDSMoveWind`) |
| **Zone** | every zone, beam, wave and bomb blast it leaves, as it goes off (`MDSCombatZone`) |
| **Vanish** | vanishing and coming back, digging in and out (`MDSMoveVanish`, `MDSMoveBurrow`) |
| **Guard** | going on guard (`MDSMoveGuard`) |
| **Roar** | a cue, a roar, an enrage, a phase's opening (`MDSMoveCue`; its `play_fx` turns it off) |
| **Hit** | where its hits land, its touch included |

Its zones' warnings, marks and shots are drawn in its glow color (`tint_hazards`). All its effects use its colors and glow.
An attack's own `swing_fx` or `hit_fx` wins over the style's.
A fighter without `fight_fx` plays only its hits' effects, as before.
Set `fight_fx` on any `MDSEnemy` in the inspector to give a fighter of your own a look; each effect field lists the thirty effects.
The kit's `feel/attack_fx` setting turns them all off.

| Style | Colors | Swing | Slam | Cast | Zone | Vanish | Hit |
|---|---|---|---|---|---|---|---|
| `blade_dancer` | #f4f8ff / #7fa8ff | `slash_arc` | `shockwave_ring` | `crescent_wave` | `shockwave_ring` | `parry_flash` | `impact_star` |
| `iron_juggernaut` | #fff0d8 / #ff9a3a | `overhead_cleave` | `ground_slam` | `charge_burst` | `shockwave_ring` | `spark_burst` | `spark_burst` |
| `leaping_brute` | #f4e2c0 / #c08040 | `claw_rake` | `ground_slam` | `charge_burst` | `shockwave_ring` | `ink_splash` | `spark_burst` |
| `sky_hunter` | #ffffff / #a8ffd8 | `claw_rake` | `wind_cut` | `wind_cut` | `wind_cut` | `wind_cut` | `wind_cut` |
| `hive_queen` | #f4ffc8 / #c8b020 | `claw_rake` | `poison_cloud` | `poison_cloud` | `poison_cloud` | `poison_cloud` | `poison_cloud` |
| `burrowing_wyrm` | #f0dcb0 / #b07a3a | `claw_rake` | `ground_slam` | `charge_burst` | `ground_slam` | `ink_splash` | `spark_burst` |
| `spellweaver` | #fffbe8 / #ffd35a | `crescent_wave` | `holy_burst` | `charge_burst` | `holy_burst` | `holy_burst` | `holy_burst` |
| `sentinel_turret` | #e6fffb / #3fe8c8 | `thrust` | `shockwave_ring` | `charge_burst` | `crit_flash` | `spark_burst` | `spark_burst` |
| `storm_herald` | #f6f4ff / #8a7dff | `claw_rake` | `lightning_strike` | `lightning_strike` | `lightning_strike` | `lightning_strike` | `lightning_strike` |
| `thorn_matron` | #e8ffb0 / #5aa02c | `claw_rake` | `ground_slam` | `poison_cloud` | `poison_cloud` | `ink_splash` | `poison_cloud` |
| `pinball_roller` | #fff1a8 / #ffb02a | `spin_slash` | `ground_slam` | `charge_burst` | `fire_burst` | `spark_burst` | `spark_burst` |
| `phantom_assassin` | #ffd0d6 / #d0203c | `slash_arc` | `shadow_bite` | `thrust` | `shadow_bite` | `void_rift` | `shadow_bite` |
| `glaive_warden` | #fff4d0 / #e0b040 | `crescent_wave` | `uppercut_arc` | `crescent_wave` | `wind_cut` | `parry_flash` | `impact_star` |
| `tide_colossus` | #e8fbff / #3aa8ff | `overhead_cleave` | `water_splash` | `water_splash` | `water_splash` | `water_splash` | `water_splash` |
| `ember_dervish` | #fff1a8 / #ff6a1a | `spin_slash` | `fire_burst` | `fire_burst` | `fire_burst` | `fire_burst` | `fire_burst` |
| `crawler_swarm` | #ffe0d0 / #c04030 | `claw_rake` | `ink_splash` | `ink_splash` | `ink_splash` | `ink_splash` | `ink_splash` |
| `gunslinger` | #fff1a8 / #ff8a2a | `slash_arc` | `fire_burst` | `thrust` | `fire_burst` | `spark_burst` | `spark_burst` |
| `gravity_tyrant` | #ffd2ff / #9a3cff | `overhead_cleave` | `shockwave_ring` | `soul_drain` | `void_rift` | `void_rift` | `void_rift` |
| `twin_blades` | #fff0f6 / #ff7ab8 | `slash_arc` | `shockwave_ring` | `crescent_wave` | `wind_cut` | `parry_flash` | `impact_star` |
| `void_sovereign` | #e8d8ff / #6a1cff | `crescent_wave` | `void_rift` | `void_rift` | `void_rift` | `void_rift` | `void_rift` |

## The move library

Pick moves in the Fight editor's **Move library** section, by kind or with the filter, and press
**Add** to put them where "Add a move" says. Double-click adds one. Select two or more and press
**Add as random** for one `random_one` holding them all: each time it runs, it does one of them at
random, never the same one twice in a row. From code, `MDSMoveLibrary.make(id, power)` builds one
(power 0 light, 1 normal, 2 enraged) and `MDSMoveLibrary.random_of(ids, power)` a random one. Through
MCP, `mds_fight_edit`'s `add` takes `move: {library: id, power}` or `move: {random_of: [ids], power}`,
and `mds_catalog` lists `move_library` and `combat_styles`.

Every move is a new copy, titled with its id: change it as you like.

Eight new moves came with the library: `MDSMoveBeam` (a laser that aims or sweeps), `MDSMoveWave`
(a shockwave along the floor, or walls closing in), `MDSMoveThrow` with `MDSReturnShot` (a blade
that comes back), `MDSMoveOrbit` (shots that circle, then fly), `MDSMoveWind` (pushes or pulls the
player, never through a wall), `MDSMoveTrail` (leaves hazards along the path of the move it holds)
and `MDSMoveBurrow` (hunts under the floor, then bursts out). `MDSMoveShoot` can fire homing shots
(`homing`, `homing_seconds`).

### Melee (melee)

| Id | Name | What it does |
|---|---|---|
| `quick_slash` | Quick slash | A fast, short-range cut |
| `heavy_overhead` | Heavy overhead | A long windup, then a big cut and a camera shake |
| `triple_combo` | Triple combo | Three cuts stepping forward; the last is bigger and stops if the player gets behind |
| `spin_cleave` | Spin cleave | A cut all the way round itself |
| `lunge_thrust` | Lunge thrust | A fast rush with a spear-length hit |
| `long_lash` | Long lash | A very long, thin reach strike, like a whip or a tendril |
| `uppercut` | Uppercut | A tall cut above itself with a small hop |
| `ground_sweep` | Ground sweep | A low, wide cut along the floor |
| `riposte_guard` | Riposte guard | It guards, and answers a hit with a flurry |
| `backstep_slash` | Backstep slash | It hops back, then lunges in |

### Leaps and slams (leaps)

| Id | Name | What it does |
|---|---|---|
| `hop_toward` | Hop toward | A short hop toward the player |
| `leap_slam` | Leap slam | A leap onto the player that lands with a slam |
| `triple_hop` | Triple hop | Three hops in a row toward the player |
| `apex_dive` | Apex dive | It leaps to the top of its jump, then dives at the player |
| `center_quake` | Centre quake | It leaps to the middle of the arena and slams, bringing rocks down from the ceiling |
| `wall_bounce_dive` | Wall bounce dive | It leaps to the far side, then dives across at the player |
| `falling_crush` | Falling crush | It vanishes, comes back at the ceiling over the player behind a mark, and drops |
| `shockwave_slam` | Shockwave slam | A leap slam that sends a shockwave along the floor both ways |
| `body_splash` | Body splash | A very high leap with a huge landing slam |
| `stomp_chain` | Stomp chain | Three stomps where it stands, each shaking down debris |

### Charges and dashes (charges)

| Id | Name | What it does |
|---|---|---|
| `bull_rush` | Bull rush | A charge after a long warning; hitting a wall shakes the room |
| `ricochet_charge` | Ricochet charge | A charge that comes back off the walls |
| `stutter_dash` | Stutter dash | Short dashes with pauses between them |
| `skid_charge` | Skid charge | A rush at the player that skids along the floor |
| `diagonal_dive` | Diagonal dive | An air dash at the player from the top of a jump |
| `rolling_ball` | Rolling ball | A rolling charge that bounces off the walls and doesn't stop at them |
| `blink_strike` | Blink strike | It vanishes, comes back behind the player and cuts |
| `afterimage_dash` | Afterimage dash | A dash that leaves a trail of fire behind it |
| `sprint_leap` | Sprint leap | A run that ends in a leap |
| `retreat_hop` | Retreat hop | A quick dash away from the player, to dodge |

### Flying (flying)

| Id | Name | What it does |
|---|---|---|
| `swoop_dive` | Swoop dive | It rises over the player and dives, skidding out |
| `hover_above` | Hover above | It follows the player from above for a while |
| `kamikaze_ram` | Kamikaze ram | It flies straight into the player, following them |
| `figure_eight` | Figure eight | It flies left, right, then back to the middle |
| `ceiling_perch` | Ceiling perch | It flies to the ceiling and waits |
| `strafing_run` | Strafing run | It flies across the arena dropping bombs |
| `dive_and_return` | Dive and return | It dives at the player, then flies back home |
| `buzz_jitter` | Buzz jitter | Short, darting flights around the player |
| `orbit_hover` | Orbit hover | It flies to the far side and fires a ring of shots |
| `plummet_slam` | Plummet slam | It flies over the player, drops straight down and splashes |

### Projectiles (projectiles)

| Id | Name | What it does |
|---|---|---|
| `aimed_volley` | Aimed volley | Three shots at the player |
| `fan_spread` | Fan spread | A fan of five shots |
| `rapid_fire` | Rapid fire | Twelve quick shots at the player |
| `lob_mortar` | Lob mortar | Shots that arc up and fall on the player |
| `radial_burst` | Radial burst | Twelve shots all around |
| `ring_volley` | Ring volley | Shots that gather in a ring around it, then fly at the player |
| `sniper_shot` | Sniper shot | A long warning, then a very fast shot at where the player was |
| `bouncing_bombs` | Bouncing bombs | Bombs that bounce, then go off in columns; they can be knocked away |
| `ceiling_rain` | Ceiling rain | Marked shots falling from the ceiling |
| `homing_orbs` | Homing orbs | Slow orbs that turn toward the player for a while |

### Thrown and beams (thrown)

| Id | Name | What it does |
|---|---|---|
| `boomerang_blade` | Boomerang blade | A spinning blade that flies out and comes back |
| `needle_toss` | Needle toss | A fast needle that hangs for a moment, then is pulled back |
| `twin_boomerang` | Twin boomerang | Two returning blades at different heights |
| `sweeping_beam` | Sweeping beam | A beam that sweeps from high up down to the floor |
| `aimed_laser` | Aimed laser | A beam at the player after a long warning |
| `laser_cross` | Laser cross | Two beams through where the player stands, across and down |
| `beam_fan` | Beam fan | Three beams in turn, fanned around the player |
| `orbit_shield` | Orbit shield | Orbs circle it, then fly at the player |
| `orb_ring_launch` | Orb ring launch | Orbs circle it, then fly outward all around |
| `ground_wave` | Ground wave | A shockwave running along the floor both ways |

### Zones and hazards (zones)

| Id | Name | What it does |
|---|---|---|
| `pillar_eruption` | Pillar eruption | Tall columns burst from random spots on the floor |
| `floor_spikes` | Floor spikes | A row of spikes all along the floor |
| `lightning_strikes` | Lightning strikes | Bolts strike where the player stands, one after another |
| `nova_blast` | Nova blast | A big blast all round itself |
| `mine_field` | Mine field | Mines around the player that go off after a while |
| `crushing_ceiling` | Crushing ceiling | Blocks drop from the ceiling all along the room |
| `thorn_walls` | Thorn walls | Room-tall walls the player must cut down |
| `flood_floor` | Flood floor | A wave over the whole floor after a long warning: jump it |
| `rune_circles` | Rune circles | Circles that follow where the player was |
| `closing_walls` | Closing walls | Walls that move in from both sides of the arena |

### Summons (summons)

| Id | Name | What it does |
|---|---|---|
| `call_flyers` | Call flyers | It calls two flyers |
| `drop_crawlers` | Drop crawlers | Walkers drop from the ceiling |
| `spawn_turrets` | Spawn turrets | Turrets come at both sides of the arena |
| `brood_burst` | Brood burst | A swarm of flyers, and it waits for them to fall |
| `call_partner` | Call partner | A partner that must fall too (an ordinary enemy calls a walker) |
| `ambush_chargers` | Ambush chargers | Chargers appear behind the player |
| `egg_sac` | Egg sac | A long mark at the player's feet, then a hatchling |
| `decoy_clone` | Decoy clone | It vanishes, leaving a weak copy of itself, and comes back on the far side |
| `guarded_brood` | Guarded brood | It guards while flyers come |
| `reinforcements` | Reinforcements | Three walkers, only when none it called is left |

### Tricks and movement (tricks)

| Id | Name | What it does |
|---|---|---|
| `burrow_ambush` | Burrow ambush | It digs in, hunts the player under the floor, then bursts out |
| `burrow_arc` | Burrow arc | It burrows, bursts out and leaps, throwing arcing shots |
| `vanish_reposition` | Vanish and reposition | It vanishes and comes back on the far side |
| `teleport_barrage` | Teleport barrage | It teleports beside the player and fires, three times |
| `wind_gust` | Wind gust | A gust that pushes the player away |
| `vortex_pull` | Vortex pull | It pulls the player in, then blasts all round itself |
| `roar` | Roar | A roar that shakes the room and pushes the player back |
| `taunt_wait` | Taunt | It faces the player and waits |
| `armor_up` | Armour up | A long guard with no answer |
| `enrage` | Enrage | A roar that sets the flag "enraged", for a phase's opening |

### Combos and finishers (combos)

| Id | Name | What it does |
|---|---|---|
| `fencer_flurry` | Fencer flurry | Lunge, triple combo, then a hop back |
| `slam_and_shockwave` | Slam and shockwave | A leap slam with a shockwave, then a rest |
| `dive_rain` | Dive rain | A swoop dive, then rocks falling from the ceiling |
| `dash_beam` | Dash beam | It dashes back, then fires a beam at the player |
| `orbit_dive` | Orbit dive | Orbs at the player, then a swoop dive |
| `bomb_juggle` | Bomb juggle | It leaps up and throws bouncing bombs |
| `pillar_chase` | Pillar chase | Bolts chase the player four times |
| `burrow_barrage` | Burrow barrage | It bursts out of the floor, then fires all around |
| `whirlwind_dash` | Whirlwind dash | A spinning rush off the walls that throws off shots |
| `desperation_storm` | Desperation storm | Ceiling rain, a blast and a sweeping beam at once |

### Random (random)

| Id | Name | What it does |
|---|---|---|
| `random_one` | Random one | One of the moves it holds, picked at random each time, never the same twice in a row |
